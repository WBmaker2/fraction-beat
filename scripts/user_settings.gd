extends Node
# SettingsData — 접근성·게임 환경 설정 (자동 로드)
# 볼륨·화면 설정은 SettingsManager(user://settings.cfg), 나머지는 user://fraction_beat_prefs.cfg에 저장한다.
# 항목: 움직임 줄이기, 고대비 테마, 글자 크기 3단계, 음소거, 오디오 지연 보정(ms)
# 선행 프로젝트 fractional-spire/scripts/user_settings.gd를 재사용·개조했다.

signal changed

const PREFS_PATH := "user://fraction_beat_prefs.cfg"
const TEXT_SCALES: Array[float] = [0.9, 1.0, 1.15]
const TEXT_SCALE_LABELS: Array[String] = ["작게", "보통", "크게"]
const DEFAULT_TEXT_LEVEL := 1
const OFFSET_MIN_MS := -150
const OFFSET_MAX_MS := 250
const OFFSET_STEP_MS := 5

var reduced_motion: bool = false
var high_contrast: bool = false
var text_scale_level: int = DEFAULT_TEXT_LEVEL
var muted: bool = false
var audio_offset_ms: int = 0
var _loaded: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_prefs()
	apply_mute()
	if has_node("/root/SettingsManager"):
		var manager := get_node("/root/SettingsManager")
		if manager.has_signal("setting_changed") and not manager.setting_changed.is_connected(_on_manager_changed):
			manager.setting_changed.connect(_on_manager_changed)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		# 텍스트 입력 중에는 가로채지 않는다
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return
		toggle_mute()
		get_viewport().set_input_as_handled()

func _on_manager_changed(section: String, _key: String, _value: Variant) -> void:
	if section == "audio":
		apply_mute()

func load_prefs() -> void:
	reduced_motion = false
	high_contrast = false
	text_scale_level = DEFAULT_TEXT_LEVEL
	muted = false
	audio_offset_ms = 0
	var cfg := ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		reduced_motion = bool(cfg.get_value("accessibility", "reduced_motion", false))
		high_contrast = bool(cfg.get_value("accessibility", "high_contrast", false))
		text_scale_level = clampi(int(cfg.get_value("accessibility", "text_scale_level", DEFAULT_TEXT_LEVEL)), 0, TEXT_SCALES.size() - 1)
		muted = bool(cfg.get_value("audio", "muted", false))
		var raw_ms := int(cfg.get_value("audio", "offset_ms", 0))
		audio_offset_ms = _clamp_offset(raw_ms)
	_loaded = true

func save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("accessibility", "reduced_motion", reduced_motion)
	cfg.set_value("accessibility", "high_contrast", high_contrast)
	cfg.set_value("accessibility", "text_scale_level", text_scale_level)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("audio", "offset_ms", audio_offset_ms)
	cfg.save(PREFS_PATH)

func _clamp_offset(ms: int) -> int:
	var v := clampi(ms, OFFSET_MIN_MS, OFFSET_MAX_MS)
	# 5ms 단위로 맞춘다
	var stepped := int(round(float(v) / float(OFFSET_STEP_MS))) * OFFSET_STEP_MS
	return clampi(stepped, OFFSET_MIN_MS, OFFSET_MAX_MS)

func get_text_scale() -> float:
	return float(TEXT_SCALES[clampi(text_scale_level, 0, TEXT_SCALES.size() - 1)])

func get_text_scale_label() -> String:
	return str(TEXT_SCALE_LABELS[clampi(text_scale_level, 0, TEXT_SCALE_LABELS.size() - 1)])

func set_reduced_motion(value: bool) -> void:
	if reduced_motion == value:
		return
	reduced_motion = value
	save_prefs()
	changed.emit()

func set_high_contrast(value: bool) -> void:
	if high_contrast == value:
		return
	high_contrast = value
	save_prefs()
	changed.emit()

func set_text_scale_level(level: int) -> void:
	var next := clampi(level, 0, TEXT_SCALES.size() - 1)
	if text_scale_level == next:
		return
	text_scale_level = next
	save_prefs()
	apply_text_scale()
	changed.emit()

func cycle_text_scale() -> int:
	set_text_scale_level((text_scale_level + 1) % TEXT_SCALES.size())
	return text_scale_level

## 오디오 지연 보정(ms). 양수 = 소리가 늦게 들리는 기기에서 판정을 그만큼 뒤(늦은 소리 기준)로 맞춘다.
func set_audio_offset_ms(ms: int) -> void:
	var next := _clamp_offset(ms)
	if audio_offset_ms == next:
		return
	audio_offset_ms = next
	save_prefs()
	changed.emit()

## 판정 시계가 빼야 할 보정값(초). SongClock.song_time = raw - latency_offset_seconds()
func latency_offset_seconds() -> float:
	return float(audio_offset_ms) / 1000.0

func toggle_mute() -> bool:
	muted = not muted
	apply_mute()
	save_prefs()
	changed.emit()
	return muted

func apply_mute() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx < 0:
		return
	var zero_volume := false
	if has_node("/root/SettingsManager"):
		zero_volume = float(get_node("/root/SettingsManager").get_volume("Master")) <= 0.0001
	AudioServer.set_bus_mute(idx, muted or zero_volume)

func apply_text_scale(root: Node = null) -> void:
	if root == null:
		if not is_inside_tree():
			return
		root = get_tree().current_scene
	if root == null:
		return
	_scale_node(root)

## 노드 트리의 Label·Button 등의 글자 크기를 배율에 맞춘다. 분수(FracView)는 자체 크기를 쓰므로 제외.
func _scale_node(node: Node) -> void:
	if node is Label or node is BaseButton or node is RichTextLabel:
		var control := node as Control
		if not control.has_meta("no_text_scale"):
			if not control.has_meta("_base_font_size"):
				control.set_meta("_base_font_size", control.get_theme_font_size("font_size"))
			var base := int(control.get_meta("_base_font_size"))
			control.add_theme_font_size_override("font_size", maxi(10, int(round(float(base) * get_text_scale()))))
	for child in node.get_children():
		_scale_node(child)

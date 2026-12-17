extends Control
# 설정 오버레이 — 소리(마스터·음악·효과음·음소거), 오디오 지연 보정(−150~+250ms, "두드려 보기" 테스트),
# 접근성(움직임 줄이기·고대비 테마·글자 크기 3단계), 화면(전체화면·VSync).
# 볼륨·화면은 SettingsManager(user://settings.cfg), 나머지는 SettingsData(user://fraction_beat_prefs.cfg)에 저장한다.

signal closed

const TEST_INTERVAL := 0.6
const TEST_WINDOW := 0.34

var _scroll: ScrollContainer
var _content: VBoxContainer
var _close_btn: Button
var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _mute_check: CheckButton
var _reduced_check: CheckButton
var _contrast_check: CheckButton
var _text_scale_label: Label
var _offset_slider: HSlider
var _offset_value_label: Label
var _test_btn: Button
var _test_tap_btn: Button
var _test_apply_btn: Button
var _test_status: Label
var _apply_btn_disabled: bool = true
var _fullscreen_check: CheckButton
var _vsync_check: CheckButton
var _btn_row: HBoxContainer
var _test_active: bool = false
var _test_elapsed: float = 0.0
var _click_times: Array = []
var _tap_deltas: Array = []
var _syncing: bool = false
var _built: bool = false

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	set_process(false)

func _build() -> void:
	if _built:
		return
	_built = true
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.13, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "SettingsCard"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -530.0
	panel.offset_right = 530.0
	panel.offset_top = -344.0
	panel.offset_bottom = 344.0
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 24, 24))
	add_child(panel)
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	panel.add_child(root_box)

	var title := UiKit.make_label("설정", 34, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	root_box.add_child(title)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_box.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.custom_minimum_size = Vector2(915, 0)
	_content.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content)

	_build_audio_section()
	_build_offset_section()
	_build_access_section()
	_build_display_section()

	_btn_row = HBoxContainer.new()
	_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_row.add_theme_constant_override("separation", 16)
	root_box.add_child(_btn_row)
	var defaults_btn := UiKit.make_button("기본값으로", false, 20, Vector2(180, 50))
	defaults_btn.name = "DefaultsButton"
	defaults_btn.pressed.connect(_on_defaults_pressed)
	_btn_row.add_child(defaults_btn)
	_close_btn = UiKit.make_button("닫기", true, 22, Vector2(200, 52))
	_close_btn.name = "CloseButton"
	_close_btn.pressed.connect(_close)
	_btn_row.add_child(_close_btn)
	UiKit.add_pulse(_close_btn)

func _section_header(text: String) -> Label:
	var l := UiKit.make_label(text, 23, UiKit.MINT)
	var sep := HSeparator.new()
	sep.modulate = Color(1.0, 0.81, 0.36, 0.35)
	_content.add_child(sep)
	_content.add_child(l)
	return l

func _build_audio_section() -> void:
	_section_header("소리")
	for entry in [["Master", "전체 소리"], ["Music", "음악"], ["SFX", "효과음"]]:
		var bus_name: String = str(entry[0])
		var label_text: String = str(entry[1])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_content.add_child(row)
		var lbl := UiKit.make_label(label_text, 20, UiKit.CREAM)
		lbl.custom_minimum_size = Vector2(150, 0)
		row.add_child(lbl)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 1.0
		slider.custom_minimum_size = Vector2(560, 36)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(_on_volume_changed.bind(bus_name))
		row.add_child(slider)
		_sliders[bus_name] = slider
		var val_lbl := UiKit.make_label("100%", 19, UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		val_lbl.custom_minimum_size = Vector2(70, 0)
		row.add_child(val_lbl)
		_value_labels[bus_name] = val_lbl
	_mute_check = _make_check("MuteCheck", "음소거 (M)")
	_mute_check.toggled.connect(_on_mute_toggled)
	_content.add_child(_mute_check)

func _build_offset_section() -> void:
	_section_header("오디오 지연 보정")
	var desc := UiKit.make_label("소리가 늦게 들리는 기기(태블릿·블루투스)라면 +값, 빠르게 느껴지면 −값으로 맞춰요. (−150 ~ +250ms, 5ms 단위)", 18, UiKit.SOFT_TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(890, 0)
	_content.add_child(desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_content.add_child(row)
	_offset_slider = HSlider.new()
	_offset_slider.min_value = SettingsData.OFFSET_MIN_MS
	_offset_slider.max_value = SettingsData.OFFSET_MAX_MS
	_offset_slider.step = SettingsData.OFFSET_STEP_MS
	_offset_slider.custom_minimum_size = Vector2(560, 36)
	_offset_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_offset_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_offset_slider.value_changed.connect(_on_offset_changed)
	row.add_child(_offset_slider)
	_offset_value_label = UiKit.make_label("0 ms", 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_offset_value_label.custom_minimum_size = Vector2(120, 0)
	row.add_child(_offset_value_label)

	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 12)
	_content.add_child(test_row)
	_test_btn = UiKit.make_button("두드려 보기 시작", false, 19, Vector2(200, 46))
	_test_btn.name = "TapTestButton"
	_test_btn.pressed.connect(_toggle_tap_test)
	test_row.add_child(_test_btn)
	_test_tap_btn = UiKit.make_button("지금 두드리기 (Space)", false, 19, Vector2(230, 46))
	_test_tap_btn.disabled = true
	_test_tap_btn.pressed.connect(_register_test_tap)
	test_row.add_child(_test_tap_btn)
	_test_apply_btn = UiKit.make_button("평균을 보정값으로", true, 19, Vector2(230, 46))
	_test_apply_btn.name = "ApplyAverageButton"
	_test_apply_btn.disabled = true
	_test_apply_btn.pressed.connect(_apply_average_offset)
	test_row.add_child(_test_apply_btn)
	_test_status = UiKit.make_label("두드려 보기를 시작하면 0.6초마다 클릭 소리가 나요. 소리에 맞춰 두드려 보세요.", 18, UiKit.MUTED)
	_test_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_test_status.custom_minimum_size = Vector2(890, 0)
	_content.add_child(_test_status)

func _build_access_section() -> void:
	_section_header("접근성")
	_reduced_check = _make_check("ReducedMotionCheck", "움직임 줄이기 — 화면 흔들림·파티클·별가루·별 반짝임을 끄고 판정 문구와 수치만 보여 줘요")
	_reduced_check.toggled.connect(_on_reduced_toggled)
	_content.add_child(_reduced_check)
	_contrast_check = _make_check("HighContrastCheck", "고대비 테마 — 글자와 분수 색 대비를 높여요")
	_contrast_check.toggled.connect(_on_contrast_toggled)
	_content.add_child(_contrast_check)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_content.add_child(row)
	var lbl := UiKit.make_label("글자 크기", 20, UiKit.CREAM)
	lbl.custom_minimum_size = Vector2(150, 0)
	row.add_child(lbl)
	_text_scale_label = UiKit.make_label("보통", 20, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_text_scale_label.custom_minimum_size = Vector2(140, 0)
	var prev_btn := UiKit.make_button("◀ 작게", false, 18, Vector2(110, 42))
	prev_btn.pressed.connect(_on_text_scale_step.bind(-1))
	row.add_child(prev_btn)
	row.add_child(_text_scale_label)
	var next_btn := UiKit.make_button("크게 ▶", false, 18, Vector2(110, 42))
	next_btn.pressed.connect(_on_text_scale_step.bind(1))
	row.add_child(next_btn)

func _build_display_section() -> void:
	_section_header("화면")
	_fullscreen_check = _make_check("FullscreenCheck", "전체화면")
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_content.add_child(_fullscreen_check)
	_vsync_check = _make_check("VSyncCheck", "수직 동기화 (VSync)")
	_vsync_check.toggled.connect(_on_vsync_toggled)
	_content.add_child(_vsync_check)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	_content.add_child(spacer)

func _make_check(node_name: String, text: String) -> CheckButton:
	var c := CheckButton.new()
	c.name = node_name
	c.text = text
	c.focus_mode = Control.FOCUS_ALL
	c.add_theme_font_size_override("font_size", 20)
	c.add_theme_color_override("font_color", UiKit.CREAM)
	c.add_theme_color_override("font_hover_color", UiKit.CREAM)
	c.add_theme_color_override("font_pressed_color", UiKit.GOLD)
	c.add_theme_color_override("font_focus_color", UiKit.CREAM)
	c.add_theme_color_override("font_hover_pressed_color", UiKit.GOLD)
	return c

# --- 열기/닫기 ---

func open() -> void:
	if not _built:
		_build()
	visible = true
	_sync_from_settings()
	_apply_text_scale()
	_close_btn.grab_focus.call_deferred()

func _sync_from_settings() -> void:
	_syncing = true
	for bus_name in _sliders.keys():
		var v: float = 100.0
		if has_node("/root/SettingsManager"):
			v = float(SettingsManager.get_volume(str(bus_name))) * 100.0
		(_sliders[bus_name] as HSlider).value = clampf(v, 0.0, 100.0)
		(_value_labels[bus_name] as Label).text = "%d%%" % int(round(v))
	_mute_check.button_pressed = SettingsData.muted
	_reduced_check.button_pressed = SettingsData.reduced_motion
	_contrast_check.button_pressed = SettingsData.high_contrast
	_text_scale_label.text = SettingsData.get_text_scale_label()
	_offset_slider.value = float(SettingsData.audio_offset_ms)
	_update_offset_label()
	if has_node("/root/SettingsManager"):
		_fullscreen_check.button_pressed = bool(SettingsManager.is_fullscreen())
		_vsync_check.button_pressed = bool(SettingsManager.is_vsync_enabled())
	_syncing = false

func _apply_text_scale() -> void:
	# 카드 전체(버튼·라벨)에 글자 배율 적용. 스크롤 내용 높이가 바뀌므로 레이아웃이 자동으로 맞춰진다.
	SettingsData.apply_text_scale(self)

func _update_offset_label() -> void:
	var ms: int = SettingsData.audio_offset_ms
	_offset_value_label.text = "%+d ms" % ms if ms != 0 else "0 ms"

# --- 소리 ---

func _on_volume_changed(value: float, bus_name: String) -> void:
	_value_labels[bus_name].text = "%d%%" % int(round(value))
	if _syncing:
		return
	if has_node("/root/SettingsManager"):
		SettingsManager.set_volume(bus_name, value / 100.0)
	SettingsData.apply_mute()

func _on_mute_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsData.muted = pressed
	SettingsData.apply_mute()
	SettingsData.save_prefs()
	SettingsData.changed.emit()

# --- 오디오 지연 보정 ---

func _on_offset_changed(value: float) -> void:
	if _syncing:
		return
	SettingsData.set_audio_offset_ms(int(round(value)))
	_update_offset_label()

func _toggle_tap_test() -> void:
	_test_active = not _test_active
	_test_elapsed = TEST_INTERVAL  # 시작하자마자 첫 클릭
	_click_times = []
	_tap_deltas = []
	_apply_btn_disabled = true
	_test_apply_btn.disabled = true
	_test_tap_btn.disabled = not _test_active
	_test_btn.text = "두드려 보기 멈추기" if _test_active else "두드려 보기 시작"
	set_process(_test_active)
	if _test_active:
		_test_status.text = "클릭 소리에 맞춰 Space 키를 누르거나 '지금 두드리기'를 눌러요. (3번 이상 두드리면 평균을 넣을 수 있어요)"
	else:
		_test_status.text = "두드려 보기를 멈췄어요."
	_update_test_summary()

func _process(delta: float) -> void:
	if not _test_active or not visible:
		return
	_test_elapsed += delta
	if _test_elapsed >= TEST_INTERVAL:
		_test_elapsed -= TEST_INTERVAL
		var now: float = float(Time.get_ticks_usec()) / 1_000_000.0
		_click_times.append(now)
		if _click_times.size() > 12:
			_click_times.pop_front()
		if has_node("/root/Feel"):
			Feel.play_sound(Feel.SFX_COUNT, 1.0, 0.7)
		# 3초 넘은 오래된 클릭은 정리
		while _click_times.size() > 0 and now - float(_click_times[0]) > 3.0:
			_click_times.pop_front()

func _input(event: InputEvent) -> void:
	if not visible or not _test_active:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		_register_test_tap()

func _register_test_tap() -> void:
	if not _test_active:
		return
	var now: float = float(Time.get_ticks_usec()) / 1_000_000.0
	var best_delta_ms: float = INF
	for ct in _click_times:
		var d: float = (now - float(ct)) * 1000.0
		if d >= -60.0 and d <= TEST_WINDOW * 1000.0 and absf(d) < absf(best_delta_ms):
			best_delta_ms = d
	if absf(best_delta_ms) == INF:
		_test_status.text = "방금 클릭 소리가 들리지 않았어요. 소리가 난 직후에 두드려 보세요."
		return
	_tap_deltas.append(best_delta_ms)
	if _tap_deltas.size() > 5:
		_tap_deltas.pop_front()
	if _tap_deltas.size() >= 3:
		_apply_btn_disabled = false
		_test_apply_btn.disabled = false
	if has_node("/root/Feel"):
		Feel.sfx(&"button_click", -8.0)
	_update_test_summary()

func _test_average() -> float:
	if _tap_deltas.is_empty():
		return 0.0
	var sum := 0.0
	for d in _tap_deltas:
		sum += float(d)
	return sum / float(_tap_deltas.size())

func _update_test_summary() -> void:
	if _tap_deltas.is_empty():
		return
	var avg: float = _test_average()
	var last: float = float(_tap_deltas[_tap_deltas.size() - 1])
	var text := "최근 오프셋 %+.0f ms · 평균 %+.0f ms (%d회)" % [last, avg, _tap_deltas.size()]
	if _tap_deltas.size() >= 3:
		text += " — '평균을 보정값으로'를 누르면 %+d ms로 맞춰요." % SettingsData._clamp_offset(int(round(avg)))
	_test_status.text = text

func _apply_average_offset() -> void:
	if _tap_deltas.size() < 3:
		return
	var avg: float = _test_average()
	SettingsData.set_audio_offset_ms(int(round(avg)))
	_syncing = true
	_offset_slider.value = float(SettingsData.audio_offset_ms)
	_syncing = false
	_update_offset_label()
	_test_status.text = "보정값을 %+d ms로 맞췄어요. 이제 판정이 소리에 맞춰져요!" % SettingsData.audio_offset_ms
	if has_node("/root/Feel"):
		Feel.sfx(&"toggle_on", -6.0)

# --- 접근성 ---

func _on_reduced_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsData.set_reduced_motion(pressed)

func _on_contrast_toggled(pressed: bool) -> void:
	if _syncing:
		return
	SettingsData.set_high_contrast(pressed)

func _on_text_scale_step(delta_level: int) -> void:
	SettingsData.set_text_scale_level(SettingsData.text_scale_level + delta_level)
	_text_scale_label.text = SettingsData.get_text_scale_label()
	_apply_text_scale()

# --- 화면 ---

func _on_fullscreen_toggled(pressed: bool) -> void:
	if _syncing:
		return
	if has_node("/root/SettingsManager"):
		SettingsManager.set_fullscreen(pressed)

func _on_vsync_toggled(pressed: bool) -> void:
	if _syncing:
		return
	if has_node("/root/SettingsManager"):
		SettingsManager.set_vsync(pressed)

# --- 기본값·닫기 ---

func _on_defaults_pressed() -> void:
	if _test_active:
		_toggle_tap_test()
	if has_node("/root/SettingsManager"):
		for entry in [["Master", "Master"], ["Music", "Music"], ["SFX", "SFX"]]:
			SettingsManager.set_volume(str(entry[0]), 1.0)
		SettingsManager.set_fullscreen(false)
		SettingsManager.set_vsync(true)
	SettingsData.set_reduced_motion(false)
	SettingsData.set_high_contrast(false)
	SettingsData.set_text_scale_level(SettingsData.DEFAULT_TEXT_LEVEL)
	SettingsData.set_audio_offset_ms(0)
	if SettingsData.muted:
		SettingsData.muted = false
		SettingsData.apply_mute()
		SettingsData.save_prefs()
		SettingsData.changed.emit()
	_sync_from_settings()
	_apply_text_scale()
	_test_status.text = "모든 설정을 기본값으로 되돌렸어요."

func _close() -> void:
	if not visible:
		return
	if _test_active:
		_toggle_tap_test()
	visible = false
	if has_node("/root/SettingsManager"):
		SettingsManager.save_settings()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

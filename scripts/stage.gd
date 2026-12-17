extends Control
# stage.gd — 리듬 무대(곡 세션) 컨트롤러
# 흐름: 곡 시작 배너 → 카운트인(1마디) → 연주(판정·연출) → 마무리 → 결과 오버레이.
# 판정 기준 시각은 반드시 SongClock(오디오 재생 위치 + 1€ 필터). Conductor는 카운트인·박자 연출용.
# 수직선(RulerView)·악보(RecipeView)는 어떤 연출로도 흔들지 않는다.

const STAGE_SCENE := "res://scenes/stage.tscn"
const SONG_SELECT_SCENE := "res://scenes/song_select.tscn"
const TITLE_SCENE := "res://scenes/title.tscn"
const COMPOSE_SCENE := "res://scenes/compose.tscn"
const SETTINGS_SCENE := preload("res://scenes/settings.tscn")
const TAP_KEYS: Array[int] = [KEY_SPACE, KEY_J, KEY_F, KEY_D, KEY_K]
const COUNT_WORDS: Array[String] = ["하나", "둘", "셋", "넷", "다섯", "여섯", "일곱", "여덟"]
const FRAME_W := 1280.0
const FRAME_H := 720.0
const PRACTICE_SPEED := 0.75
const CHALLENGE_SPEED := 1.25

var _db: ChartDB
var _song: Dictionary = {}
var _song_id: String = ""
var _song_index: int = 0
var _song_count: int = 4
var _next_song_id: String = ""
var _next_title: String = ""
var _mode: String = "normal"
var _practice: bool = false
var _challenge: bool = false
var _is_custom: bool = false
var _speed: float = 1.0
var _flow: SongFlow
var _clock: SongClock

var _state: String = "loading"     # banner | count_in | playing | paused | resuming | finished | result
var _state_before_pause: String = "playing"
var _song_time: float = 0.0
var _output_latency: float = 0.0
var _banner_timer: float = 0.0
var _finished_timer: float = 0.0
var _result_shown: bool = false
var _result: Dictionary = {}
var _save_summary: Dictionary = {}
var _current_measure: int = -1
var _tower_pulse: float = 0.0
# 일시정지 → 3클릭 재개
var _paused_stream_time: float = 0.0
var _resume_left: int = 0
var _resume_timer: float = 0.0
# 배너·문구 타이머
var _banner_hide_timer: float = 0.0
var _feedback_timer: float = 0.0
var _bubble_timer: float = 0.0
var _count_hide_timer: float = 0.0
var _count_tween: Tween

var _backdrop: Backdrop
var _frame: Control
var _ruler: RulerView
var _recipe: RecipeView
var _preview_panel: PanelContainer
var _preview_recipe: RecipeView
var _dore: Dore
var _drum: Drum
var _bubble_panel: PanelContainer
var _bubble_label: Label
var _song_label: Label
var _grid_chip: Label
var _measure_label: Label
var _accuracy_label: Label
var _combo_label: Label
var _pause_btn: Button
var _mute_btn: Button
var _mode_chip: Label
var _feedback_label: Label
var _banner_panel: PanelContainer
var _banner_label: Label
var _banner_badge: Label
var _count_label: Label
var _intro_layer: Control
var _intro_panel: PanelContainer
var _tap_area: Control
# 오버레이
var _pause_layer: Control
var _pause_resume_btn: Button
var _pause_title: Label
var _settings_panel: Control
var _result_panel: ResultPanel

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_db = ChartDB.load_from_file()
	_is_custom = not AppState.custom_song.is_empty()
	if _is_custom:
		# 오늘의 박자·악보 공방처럼 songs.json에 없는 곡은 AppState.custom_song으로 들어온다.
		_song = AppState.custom_song.duplicate(true)
	else:
		_song = _db.get_song(AppState.selected_song_id)
		if _song.is_empty():
			AppState.selected_song_id = "song-1"
			_song = _db.get_song("song-1")
	_song_id = str(_song.get("id", "song-1"))
	_song_index = _db.get_index(_song_id)
	_song_count = _db.songs.size()
	_next_song_id = "" if _is_custom else _db.next_song_id(_song_id)
	if not _next_song_id.is_empty():
		_next_title = str(_db.get_song(_next_song_id).get("title", ""))
	_mode = AppState.mode
	if _mode != "practice" and _mode != "challenge":
		_mode = "practice" if AppState.practice else "normal"
	_practice = _mode == "practice"
	_challenge = _mode == "challenge"
	_speed = PRACTICE_SPEED if _practice else (CHALLENGE_SPEED if _challenge else 1.0)
	_flow = SongFlow.new(_song, _practice, _mode)
	_clock = SongClock.new(float(_song.get("bar_seconds", 2.5)), SettingsData.latency_offset_seconds(), _speed)
	# 무대 배경 음악 정지 (타이틀 테마가 재생 중이면 부드럽게 끔)
	Audio.stop_music(0.25)
	_build_ui()
	_build_overlays()
	_connect_signals()
	SettingsData.apply_text_scale(self)
	_apply_static_info()
	# 시작: 배너 또는 바로 카운트인
	_enter_measure_preview()
	if AppState.skip_banner:
		AppState.skip_banner = false
		_begin_playback()
	else:
		_show_intro()

func _exit_tree() -> void:
	if has_node("/root/Conductor"):
		Conductor.stream_paused = false
		Conductor.stop()
	Feel.clear_pops()

func _connect_signals() -> void:
	if not Conductor.beat.is_connected(_on_conductor_beat):
		Conductor.beat.connect(_on_conductor_beat)
	if not Conductor.measure.is_connected(_on_conductor_measure):
		Conductor.measure.connect(_on_conductor_measure)
	if not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)

# ============================================================
# UI 구성
# ============================================================

func _build_ui() -> void:
	_backdrop = Backdrop.new()
	_backdrop.name = "Backdrop"
	_backdrop.variant = "stage"
	_backdrop.tower_glow = 0.55
	_backdrop.tower_x_ratio = 0.865
	_backdrop.floor_y_ratio = 0.80
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_frame = Control.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.anchor_left = 0.5
	_frame.anchor_top = 0.5
	_frame.anchor_right = 0.5
	_frame.anchor_bottom = 0.5
	_frame.offset_left = -FRAME_W * 0.5
	_frame.offset_top = -FRAME_H * 0.5
	_frame.offset_right = FRAME_W * 0.5
	_frame.offset_bottom = FRAME_H * 0.5
	add_child(_frame)

	# --- HUD (위쪽) ---
	_song_label = UiKit.make_label("", 26, UiKit.CREAM)
	_song_label.position = Vector2(22, 8)
	_song_label.size = Vector2(470, 34)
	_frame.add_child(_song_label)
	_grid_chip = UiKit.make_label("", 18, UiKit.SOFT_TEXT)
	_grid_chip.position = Vector2(24, 42)
	_grid_chip.size = Vector2(470, 24)
	_frame.add_child(_grid_chip)
	_measure_label = UiKit.make_label("", 27, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_measure_label.position = Vector2(480, 10)
	_measure_label.size = Vector2(300, 38)
	_frame.add_child(_measure_label)
	_accuracy_label = UiKit.make_label("정확도 100.0%", 24, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	_accuracy_label.position = Vector2(790, 10)
	_accuracy_label.size = Vector2(280, 30)
	_frame.add_child(_accuracy_label)
	_combo_label = UiKit.make_label("콤보 ×0", 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_combo_label.position = Vector2(790, 40)
	_combo_label.size = Vector2(280, 28)
	_frame.add_child(_combo_label)
	_mute_btn = UiKit.make_button("소리", false, 15, Vector2(76, 44))
	_mute_btn.name = "MuteButton"
	_mute_btn.position = Vector2(1078, 10)
	_mute_btn.size = Vector2(78, 44)
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.pressed.connect(_on_mute_pressed)
	_frame.add_child(_mute_btn)
	_pause_btn = UiKit.make_button("일시정지", false, 15, Vector2(96, 44))
	_pause_btn.name = "PauseButton"
	_pause_btn.position = Vector2(1164, 10)
	_pause_btn.size = Vector2(96, 44)
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.pressed.connect(_open_pause)
	_frame.add_child(_pause_btn)

	# --- 수직선 눈금자 ---
	_ruler = RulerView.new()
	_ruler.name = "Ruler"
	_ruler.position = Vector2(64, 96)
	_ruler.size = Vector2(1152, 122)
	_frame.add_child(_ruler)
	_ruler.configure(_song)

	# --- 리듬 요정 도레 + 말풍선 ---
	_dore = Dore.new()
	_dore.name = "Dore"
	_dore.position = Vector2(22, 214)
	_dore.size = Vector2(164, 164)
	_frame.add_child(_dore)
	_bubble_panel = PanelContainer.new()
	_bubble_panel.name = "Bubble"
	_bubble_panel.position = Vector2(186, 238)
	_bubble_panel.size = Vector2(238, 112)
	var bubble_sb := UiKit.panel_style(Color(0.13, 0.15, 0.32, 0.94), Color("7ef0c0"), 2, 16)
	bubble_sb.content_margin_left = 12
	bubble_sb.content_margin_right = 12
	bubble_sb.content_margin_top = 8
	bubble_sb.content_margin_bottom = 8
	_bubble_panel.add_theme_stylebox_override("panel", bubble_sb)
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_bubble_panel)
	_bubble_label = UiKit.make_label("", 18, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bubble_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bubble_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bubble_panel.add_child(_bubble_label)

	# --- 현재 마디 악보 ---
	var caption := UiKit.make_label("이번 마디 악보", 18, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	caption.position = Vector2(432, 232)
	caption.size = Vector2(570, 24)
	_frame.add_child(caption)
	_recipe = RecipeView.new()
	_recipe.name = "Recipe"
	_recipe.position = Vector2(424, 256)
	_recipe.size = Vector2(586, 100)
	_recipe.font_size = 40
	_frame.add_child(_recipe)

	# --- 다음 마디 미리보기 카드 (현재 마디 60% 이후 표시) ---
	_preview_panel = PanelContainer.new()
	_preview_panel.name = "NextPreview"
	_preview_panel.position = Vector2(1012, 236)
	_preview_panel.size = Vector2(244, 130)
	var prev_sb := UiKit.panel_style(Color(0.13, 0.16, 0.33, 0.94), Color("ffcf5c"), 2, 16)
	prev_sb.content_margin_left = 8
	prev_sb.content_margin_right = 8
	prev_sb.content_margin_top = 6
	prev_sb.content_margin_bottom = 6
	_preview_panel.add_theme_stylebox_override("panel", prev_sb)
	_preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_panel.visible = false
	_frame.add_child(_preview_panel)
	var prev_box := VBoxContainer.new()
	prev_box.add_theme_constant_override("separation", 2)
	prev_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_panel.add_child(prev_box)
	var prev_title := UiKit.make_label("다음 마디", 17, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	prev_box.add_child(prev_title)
	_preview_recipe = RecipeView.new()
	_preview_recipe.name = "PreviewRecipe"
	_preview_recipe.font_size = 18
	_preview_recipe.compact = true
	_preview_recipe.custom_minimum_size = Vector2(224, 62)
	_preview_recipe.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prev_box.add_child(_preview_recipe)

	# --- 별북 ---
	_drum = Drum.new()
	_drum.name = "Drum"
	_drum.position = Vector2(462, 448)
	_drum.size = Vector2(356, 266)
	_frame.add_child(_drum)

	# --- 두드리기 입력 영역 (화면 아래 약 42% — 별북 포함) ---
	_tap_area = Control.new()
	_tap_area.name = "TapArea"
	_tap_area.position = Vector2(0, 420)
	_tap_area.size = Vector2(FRAME_W, FRAME_H - 420.0)
	_tap_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_tap_area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tap_area.gui_input.connect(_on_tap_area_gui_input)
	_frame.add_child(_tap_area)

	# --- 입력 안내·모드 표시 ---
	# 입력 안내: Playful Inputs UI Kit 아이콘(스페이스 키·왼쪽 클릭) + 문구
	var hint_box := HBoxContainer.new()
	hint_box.name = "InputHint"
	hint_box.position = Vector2(22, 672)
	hint_box.size = Vector2(680, 34)
	hint_box.add_theme_constant_override("separation", 8)
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(hint_box)
	var space_tex := "res://art/inputs/space_key.svg"
	if ResourceLoader.exists(space_tex):
		var sp_icon := TextureRect.new()
		sp_icon.texture = load(space_tex)
		sp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp_icon.custom_minimum_size = Vector2(48, 30)
		sp_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sp_icon.modulate = Color(1, 1, 1, 0.92)
		sp_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint_box.add_child(sp_icon)
	var hint_lbl_a := UiKit.make_label("Space · J · F · D · K  또는", 18, UiKit.MUTED)
	hint_lbl_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_box.add_child(hint_lbl_a)
	var mouse_tex := "res://art/inputs/mouse_left_click.svg"
	if ResourceLoader.exists(mouse_tex):
		var ms_icon := TextureRect.new()
		ms_icon.texture = load(mouse_tex)
		ms_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ms_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ms_icon.custom_minimum_size = Vector2(28, 30)
		ms_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ms_icon.modulate = Color(1, 1, 1, 0.92)
		ms_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint_box.add_child(ms_icon)
	var hint_lbl_b := UiKit.make_label("화면 아래(별북)를 두드려요", 18, UiKit.MUTED)
	hint_lbl_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_box.add_child(hint_lbl_b)
	_mode_chip = UiKit.make_label("", 18, Color("c9b4ff"), HORIZONTAL_ALIGNMENT_RIGHT)
	_mode_chip.position = Vector2(650, 676)
	_mode_chip.size = Vector2(606, 28)
	_mode_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_mode_chip)

	# --- 판정 피드백 (HUD 텍스트 — 움직임 줄이기에서도 유지) ---
	_feedback_label = UiKit.make_label("", 40, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_feedback_label.position = Vector2(140, 360)
	_feedback_label.size = Vector2(1000, 52)
	_feedback_label.add_theme_constant_override("outline_size", 10)
	_feedback_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.13, 0.95))
	_feedback_label.modulate.a = 0.0
	_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_feedback_label)

	# --- 마디 완성 배너 ---
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "MeasureBanner"
	_banner_panel.position = Vector2(290, 410)
	_banner_panel.size = Vector2(700, 84)
	var bn_sb := UiKit.panel_style(Color(0.13, 0.15, 0.30, 0.95), Color("ffcf5c"), 3, 18)
	bn_sb.content_margin_left = 16
	bn_sb.content_margin_right = 16
	bn_sb.content_margin_top = 6
	bn_sb.content_margin_bottom = 6
	_banner_panel.add_theme_stylebox_override("panel", bn_sb)
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.visible = false
	_frame.add_child(_banner_panel)
	var bn_box := VBoxContainer.new()
	bn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bn_box.add_theme_constant_override("separation", 0)
	bn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(bn_box)
	_banner_label = UiKit.make_label("", 25, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bn_box.add_child(_banner_label)
	_banner_badge = UiKit.make_label("", 19, UiKit.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bn_box.add_child(_banner_badge)

	# --- 카운트인 큰 글씨 ---
	_count_label = UiKit.make_label("", 84, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_count_label.position = Vector2(440, 372)
	_count_label.size = Vector2(400, 112)
	_count_label.add_theme_constant_override("outline_size", 14)
	_count_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.13, 0.95))
	_count_label.modulate.a = 0.0
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_count_label)

	# --- 곡 시작 배너 레이어 ---
	_intro_layer = Control.new()
	_intro_layer.name = "IntroLayer"
	_intro_layer.position = Vector2.ZERO
	_intro_layer.size = Vector2(FRAME_W, FRAME_H)
	_intro_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_layer.visible = false
	_frame.add_child(_intro_layer)
	var intro_dim := ColorRect.new()
	intro_dim.color = Color(0.04, 0.05, 0.13, 0.62)
	intro_dim.position = Vector2(0, 56)
	intro_dim.size = Vector2(FRAME_W, FRAME_H - 56.0)
	intro_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_layer.add_child(intro_dim)
	_intro_panel = PanelContainer.new()
	_intro_panel.name = "IntroPanel"
	_intro_panel.position = Vector2(250, 150)
	_intro_panel.size = Vector2(780, 370)
	var intro_sb := UiKit.panel_style(Color(0.13, 0.15, 0.32, 0.97), Color("ffcf5c"), 3, 26)
	intro_sb.content_margin_left = 32
	intro_sb.content_margin_right = 32
	intro_sb.content_margin_top = 22
	intro_sb.content_margin_bottom = 20
	_intro_panel.add_theme_stylebox_override("panel", intro_sb)
	_intro_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_layer.add_child(_intro_panel)
	var intro_box := VBoxContainer.new()
	intro_box.alignment = BoxContainer.ALIGNMENT_CENTER
	intro_box.add_theme_constant_override("separation", 8)
	intro_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_panel.add_child(intro_box)
	var mode_suffix := ""
	if _practice:
		mode_suffix = "  ·  연습 모드"
	elif _challenge:
		mode_suffix = "  ·  도전 모드"
	var song_no := "%s%s" % [_song_heading(), mode_suffix]
	var no_lbl := UiKit.make_label(song_no, 24, Color("c9b4ff") if _practice else (Color("ffb37a") if _challenge else UiKit.GOLD), HORIZONTAL_ALIGNMENT_CENTER)
	intro_box.add_child(no_lbl)
	var t_lbl := UiKit.make_label(str(_song.get("title", "")), 58, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	intro_box.add_child(t_lbl)
	var s_lbl := UiKit.make_label(str(_song.get("subtitle", "")), 24, UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	intro_box.add_child(s_lbl)
	var chip_row := HBoxContainer.new()
	chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip_row.add_theme_constant_override("separation", 10)
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_box.add_child(chip_row)
	var grid_tag := UiKit.make_label(str(_song.get("grid_text", "")), 22, UiKit.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	chip_row.add_child(grid_tag)
	var concept_tag := UiKit.make_label("  ·  " + str(_song.get("concept", "")), 22, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	chip_row.add_child(concept_tag)
	var spacer_i := Control.new()
	spacer_i.custom_minimum_size = Vector2(0, 6)
	spacer_i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_box.add_child(spacer_i)
	var dore_line: String = str(_song.get("guide_line", "")) if _practice else str(_song.get("intro_line", ""))
	var line_lbl := UiKit.make_label("도레: \"" + dore_line + "\"", 25, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_lbl.custom_minimum_size = Vector2(700, 0)
	intro_box.add_child(line_lbl)
	var spacer_i2 := Control.new()
	spacer_i2.custom_minimum_size = Vector2(0, 4)
	spacer_i2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_box.add_child(spacer_i2)
	var hint_lbl := UiKit.make_label("Space · 화면 아래 클릭/탭으로 바로 시작", 19, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	intro_box.add_child(hint_lbl)

func _build_overlays() -> void:
	# --- 일시정지 오버레이 ---
	_pause_layer = Control.new()
	_pause_layer.name = "PauseOverlay"
	_pause_layer.visible = false
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.set_script(load("res://scripts/pause_overlay_input.gd"))
	add_child(_pause_layer)
	var p_dim := ColorRect.new()
	p_dim.color = Color(0.04, 0.05, 0.13, 0.80)
	p_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.add_child(p_dim)
	var p_panel := PanelContainer.new()
	p_panel.name = "PauseCard"
	p_panel.anchor_left = 0.5
	p_panel.anchor_right = 0.5
	p_panel.anchor_top = 0.5
	p_panel.anchor_bottom = 0.5
	p_panel.offset_left = -290.0
	p_panel.offset_right = 290.0
	p_panel.offset_top = -262.0
	p_panel.offset_bottom = 262.0
	p_panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 26, 26))
	_pause_layer.add_child(p_panel)
	var p_box := VBoxContainer.new()
	p_box.alignment = BoxContainer.ALIGNMENT_CENTER
	p_box.add_theme_constant_override("separation", 12)
	p_panel.add_child(p_box)
	_pause_title = UiKit.make_label("일시정지", 40, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	p_box.add_child(_pause_title)
	var p_sub := UiKit.make_label("%s  ·  %s" % [str(_song.get("title", "")), _mode_display_label()], 21, UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	p_box.add_child(p_sub)
	var sp_p := Control.new()
	sp_p.custom_minimum_size = Vector2(0, 6)
	p_box.add_child(sp_p)
	_pause_resume_btn = UiKit.make_button("계속하기 (3클릭 뒤 재개)", true, 22, Vector2(380, 56))
	_pause_resume_btn.name = "ResumeButton"
	_pause_resume_btn.pressed.connect(_on_pause_resume_pressed)
	p_box.add_child(_pause_resume_btn)
	UiKit.add_pulse(_pause_resume_btn)
	var p_retry := UiKit.make_button("다시 하기", false, 21, Vector2(380, 50))
	p_retry.pressed.connect(_on_retry_pressed)
	p_box.add_child(p_retry)
	var p_settings := UiKit.make_button("설정", false, 21, Vector2(380, 50))
	p_settings.pressed.connect(_on_pause_settings_pressed)
	p_box.add_child(p_settings)
	var p_select := UiKit.make_button("곡 선택", false, 21, Vector2(380, 50))
	p_select.pressed.connect(_on_select_pressed)
	p_box.add_child(p_select)
	var p_hint := UiKit.make_label("Esc: 계속하기  ·  M: 음소거", 18, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	p_box.add_child(p_hint)

	# --- 결과 오버레이 ---
	_result_panel = ResultPanel.new()
	_result_panel.name = "ResultPanel"
	add_child(_result_panel)
	_result_panel.retry_pressed.connect(_on_retry_pressed)
	_result_panel.next_pressed.connect(_on_next_pressed)
	_result_panel.select_pressed.connect(_on_select_pressed)

	# --- 설정 오버레이 (일시정지 위에 열림) ---
	_settings_panel = SETTINGS_SCENE.instantiate()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)
	_settings_panel.connect("closed", _on_settings_closed)

func _is_daily() -> bool:
	return _is_custom and AppState.origin == "daily"

func _is_compose() -> bool:
	return _is_custom and not _is_daily()

## 시작 배너의 곡 번호 자리: "5곡" | "오늘의 박자" | "악보 공방"
func _song_heading() -> String:
	if _is_daily():
		return "오늘의 박자"
	if _is_compose():
		return "악보 공방"
	return "%d곡" % (_song_index + 1)

func _mode_display_label() -> String:
	if _is_daily():
		return "오늘의 박자"
	if _is_compose():
		return "악보 공방"
	if _practice:
		return "연습 모드"
	if _challenge:
		return "도전 모드"
	return "일반 모드"

func _mode_note_text() -> String:
	if _is_daily():
		return "오늘의 박자 · 별·해금과 따로 기록돼요"
	if _is_compose():
		return "악보 공방 · 내가 만든 악보 · 별·해금·기록에 반영되지 않아요"
	if _practice:
		return "연습 모드 · 별·해금·기록에 반영되지 않아요"
	if _challenge:
		return "도전 모드 · 1.25배속 · 가이드 없음 · 도전 기록에만 반영돼요"
	return ""

func _apply_static_info() -> void:
	if _is_daily():
		_song_label.text = str(_song.get("title", "오늘의 박자"))
	elif _is_compose():
		_song_label.text = "악보 공방 · %s" % str(_song.get("title", "나의 악보"))
	else:
		_song_label.text = "%d곡 · %s" % [_song_index + 1, str(_song.get("title", ""))]
	var grid_txt: String = str(_song.get("grid_text", ""))
	if _practice:
		_grid_chip.text = "눈금: %s  ·  연습 모드 0.75배속 · 모든 경계 고스트" % grid_txt
	elif _challenge:
		_grid_chip.text = "눈금: %s  ·  도전 모드 1.25배속 · 가이드 없음" % grid_txt
	else:
		_grid_chip.text = "눈금: %s  ·  %s" % [grid_txt, str(_song.get("concept", ""))]
	_mode_chip.text = _mode_note_text()
	if _challenge:
		_mode_chip.add_theme_color_override("font_color", Color("ffb37a"))
	elif _practice:
		_mode_chip.add_theme_color_override("font_color", Color("c9b4ff"))
	else:
		_mode_chip.add_theme_color_override("font_color", Color("c9b4ff"))
	_accuracy_label.text = "정확도 100.0%"
	_combo_label.text = "콤보 ×0"
	_update_mute_label()
	_bubble_panel.visible = false
	_dore.set_base_state("idle")

func _update_mute_label() -> void:
	if _mute_btn != null:
		_mute_btn.text = "음소거" if SettingsData.muted else "소리"

# ============================================================
# 시작 배너 · 재생 시작
# ============================================================

func _show_intro() -> void:
	_state = "banner"
	_banner_timer = 2.0
	_intro_layer.visible = true
	_intro_layer.modulate.a = 1.0
	_dore.set_base_state("idle")
	_dore.react("cheer", 0.8)

func _skip_intro() -> void:
	if _state != "banner":
		return
	_intro_layer.visible = false
	_begin_playback()

func _begin_playback() -> void:
	_intro_layer.visible = false
	_state = "count_in"
	_flow.begin()
	_song_time = 0.0
	_current_measure = -1
	var stream: AudioStream = load(str(_song.get("audio", "")))
	if stream != null and bool(_song.get("loop_audio", false)) and stream is AudioStreamOggVorbis:
		# 오늘의 박자·악보 공방 반주는 루프로 재생한다(곡 끝에서 페이드아웃).
		(stream as AudioStreamOggVorbis).loop = true
	_output_latency = AudioServer.get_output_latency()
	var now: float = _now()
	var next_mix: float = AudioServer.get_time_to_next_mix()
	_conductor_start(stream)
	_clock.configure(float(_song.get("bar_seconds", 2.5)), float(_song.get("bar_seconds", 2.5)), SettingsData.latency_offset_seconds(), _speed)
	_clock.start(now, next_mix, _output_latency)
	_song_time = _clock.current_time()
	# 수직선·악보 1차 세팅 (카운트인 중에도 보인다)
	_switch_measure(0)
	_ruler.set_playhead(0.0, false)
	_preview_panel.visible = false
	_accuracy_label.text = "정확도 100.0%"
	_combo_label.text = "콤보 ×0"
	_backdrop.clock_progress = 0.0
	_backdrop.tower_glow = 0.55

func _conductor_start(stream: AudioStream) -> void:
	# Conductor(오토로드 AudioStreamPlayer)는 카운트인 클릭·박자 연출용. 판정은 SongClock이 담당한다.
	Conductor.stop()
	var bpm: float = float(_song.get("bpm", 96.0))
	var beats: int = maxi(1, int(_song.get("beats_per_measure", 4)))
	Conductor.stream_paused = false
	Conductor.set_song(stream, bpm, beats, 0.0)
	# 같은 스트림을 다시 재생할 때 set_song이 초기화를 건너뛰므로 상태를 직접 초기화한다
	Conductor.bpm = bpm
	Conductor.beats_per_measure = beats
	Conductor.first_beat_offset = 0.0
	Conductor.sec_per_beat = 60.0 / bpm
	Conductor.beat_per_sec = bpm / 60.0
	Conductor.song_position = 0.0
	Conductor.current_beat = 0.0
	Conductor.last_reported_beat = -1
	Conductor.last_reported_update = 0.0
	Conductor.last_reported_measure = -1
	Conductor.current_measure = 0
	Conductor.is_playing_offset = false
	Conductor.pitch_scale = _speed
	Conductor.bus = &"Music"
	Conductor.volume_db = -2.0
	Conductor.play(0.0)

func _now() -> float:
	return float(Time.get_ticks_usec()) / 1_000_000.0

# ============================================================
# 프레임 갱신
# ============================================================

func _process(delta: float) -> void:
	# 타이머 감소
	if _tower_pulse > 0.0:
		_tower_pulse = maxf(0.0, _tower_pulse - delta * 1.8)
	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0 and _feedback_label != null:
			_feedback_label.modulate.a = 0.0
	if _count_hide_timer > 0.0:
		_count_hide_timer -= delta
		if _count_hide_timer <= 0.0 and _count_label != null:
			_count_label.modulate.a = 0.0
	if _banner_hide_timer > 0.0:
		_banner_hide_timer -= delta
		if _banner_hide_timer <= 0.0 and _banner_panel != null:
			_banner_panel.visible = false
	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0 and _bubble_panel != null:
			_bubble_panel.visible = false
	if _backdrop != null:
		_backdrop.tower_glow = clampf(0.55 + 0.35 * float(_backdrop.clock_progress) + _tower_pulse * 0.3, 0.0, 1.0)

	match _state:
		"banner":
			_banner_timer -= delta
			if _banner_timer <= 0.0:
				_skip_intro()
		"paused":
			pass
		"resuming":
			_process_resume(delta)
		"result":
			pass
		_:
			_process_play(delta)

func _process_play(delta: float) -> void:
	var now: float = _now()
	if _clock.running:
		if Conductor.playing:
			var last_mix: float = AudioServer.get_time_since_last_mix()
			if last_mix > 1000.0 or last_mix < 0.0:
				last_mix = 0.0
			var audio_heard: float = Conductor.get_playback_position() + last_mix - _output_latency
			_song_time = _clock.feed(audio_heard, now, delta)
		else:
			_song_time = _clock.feed_extrapolated(now)
	var events: Array = _flow.update(_song_time, delta)
	for ev in events:
		_on_flow_event(ev as Dictionary)
	if _state == "finished" and not _result_shown:
		_finished_timer -= delta
		if _finished_timer <= 0.0:
			_show_result()
	_update_live_ui()

func _update_live_ui() -> void:
	if _flow == null or _ruler == null:
		return
	_accuracy_label.text = "정확도 %.1f%%" % _flow.running_accuracy()
	_combo_label.text = "콤보 ×%d" % _flow.combo
	_combo_label.add_theme_color_override("font_color", UiKit.GOLD if _flow.combo > 0 else UiKit.MUTED)
	if _state == "count_in" or _state == "playing":
		var loc: Dictionary = _clock.locate(_song_time)
		if _state == "playing" and not bool(loc["in_count_in"]):
			var m: int = clampi(int(loc["bar"]), 0, _flow.measure_count() - 1)
			var p: float = float(loc["p"])
			if m != _current_measure:
				_switch_measure(m)
			_ruler.set_playhead(p, true)
			# 다음 마디 미리보기: 현재 마디 60% 이후 (도전 모드는 미리보기도 끈다)
			var has_next: bool = m + 1 < _flow.measure_count()
			var show_prev: bool = has_next and p >= 0.6 and not _challenge
			if show_prev and not _preview_panel.visible:
				_preview_panel.visible = true
				_preview_recipe.show_measure(_flow.measure_state(m + 1), {"compact": true, "font_size": 18, "reveal_blank": false})
				SettingsData.apply_text_scale(_preview_panel)
			elif not show_prev and _preview_panel.visible:
				_preview_panel.visible = false
		else:
			_ruler.set_playhead(0.0, false)
	if _backdrop != null:
		var total_audio: float = float(_flow.measure_count() + 1) * _flow.bar_seconds
		_backdrop.clock_progress = clampf(_song_time / maxf(0.1, total_audio), 0.0, 1.0)

## 마디 전환: 눈금자·악보·미리보기·말풍선·HUD 마디 번호를 한 번에 바꾼다.
func _switch_measure(m: int) -> void:
	if m < 0 or m >= _flow.measure_count():
		return
	_current_measure = m
	var ms: Dictionary = _flow.measure_state(m)
	_ruler.set_measure(ms, _practice or m < _flow.teach_guide_bars)
	_recipe.show_measure(ms, {"reveal_blank": false, "font_size": 40})
	_enter_measure_visual(m)

func _enter_measure_visual(m: int) -> void:
	_current_measure = m
	var ms: Dictionary = _flow.measure_state(m)
	if ms.is_empty():
		return
	_measure_label.text = "마디 %d/%d" % [m + 1, _flow.measure_count()]
	# 말풍선 도움말 (도전 모드는 힌트를 끈다)
	if not _challenge:
		var tip := ""
		if int(ms.get("blank_index", -1)) >= 0:
			tip = str(_song.get("blank_hint", "?는 1에서 아는 조각을 뺀 것!"))
		elif m == 0:
			tip = str(_song.get("intro_line", ""))
		elif m == _flow.measure_count() - 1:
			tip = "마지막 마디! 시계탑 종을 울려요!"
		if not tip.is_empty():
			_show_bubble(tip, 3.6 if m > 0 else 4.5)
			if m > 0:
				_dore.react("think", 1.4)
	else:
		_bubble_panel.visible = false
	# 미리보기 숨김 (60% 이후 다시 표시)
	_preview_panel.visible = false
	if m + 1 < _flow.measure_count():
		_preview_recipe.show_measure(_flow.measure_state(m + 1), {"compact": true, "font_size": 18, "reveal_blank": false})
	else:
		_preview_recipe.show_measure({})

func _enter_measure_preview() -> void:
	# _ready 시점의 초기 화면 (배너 뒤): 0마디 악보와 눈금자 세팅
	_measure_label.text = "마디 1/%d" % _flow.measure_count()
	_ruler.configure(_song)
	_ruler.set_measure(_flow.measure_state(0), _practice or 0 < _flow.teach_guide_bars)
	_recipe.show_measure(_flow.measure_state(0), {"reveal_blank": false, "font_size": 40})
	_preview_panel.visible = false

func _show_bubble(text: String, duration: float = 3.5) -> void:
	_bubble_label.text = text
	_bubble_panel.visible = true
	_bubble_timer = duration
	SettingsData.apply_text_scale(_bubble_panel)

# ============================================================
# 흐름 이벤트 처리
# ============================================================

func _on_flow_event(ev: Dictionary) -> void:
	var type_name: String = str(ev.get("type", ""))
	match type_name:
		"count_tick":
			var n: int = int(ev.get("n", 1))
			var word: String = COUNT_WORDS[n - 1] if n - 1 >= 0 and n - 1 < COUNT_WORDS.size() else str(n)
			_flash_count_text(word)
			_dore.beat()
		"playing_started":
			_state = "playing"
			_flash_count_text("시작!")
			_dore.set_base_state("idle")
			_dore.react("cheer", 0.7)
			_switch_measure(0)
		"measure_start":
			var m: int = int(ev.get("measure", 0))
			if _state == "playing" and m != _current_measure:
				_switch_measure(m)
		"judge":
			_handle_judge(ev)
		"stray":
			_handle_stray(ev)
		"miss":
			_handle_miss(ev)
		"measure_complete":
			_handle_measure_complete(ev)
		"measure_failed":
			if _current_measure == int(ev.get("measure", -1)):
				_dore.react("worry", 0.9)
		"finished":
			_handle_finished()

func _handle_judge(ev: Dictionary) -> void:
	var grade: String = str(ev.get("grade", "perfect"))
	var m: int = int(ev.get("measure", 0))
	var bi: int = int(ev.get("boundary_index", 0))
	var label: String = str(ev.get("boundary_label", ""))
	var fill_text: String = str(ev.get("fill_text", ""))
	var main_text: String = "완벽!" if grade == "perfect" else "좋아요!"
	var col: Color = UiKit.GOLD if grade == "perfect" else UiKit.MINT
	var bx: float = 48.0 + (1152.0 - 96.0) * _frac_of_boundary(m, bi)
	var pos: Vector2 = _ruler.position + Vector2(bx, 4.0)
	# 경계가 끝나는 마디(m)의 눈금자에 채움을 그린다. 현재 마디가 아니면(늦은 탭으로 마디가 넘어간 뒤) 채움은 생략한다.
	if m == _current_measure:
		_ruler.fill_to(bi, grade)
	_drum.hit(grade)
	_dore.beat()
	if grade == "perfect":
		_dore.react("cheer", 0.55)
	# 떠오르는 문구는 수직선 바로 아래에서 시작해 HUD를 가리지 않게 한다
	_feel_boundary_hit(pos, grade, main_text, fill_text, _ruler.position + Vector2(bx, 150.0))
	_show_feedback(main_text, col, 0.7)
	_update_live_ui()

func _frac_of_boundary(m: int, bi: int) -> float:
	var ms: Dictionary = _flow.measure_state(m)
	var boundaries: Array = ms.get("boundaries", [])
	if bi < 0 or bi >= boundaries.size():
		return 0.0
	var b: Array = boundaries[bi]
	return Frac.to_float(int(b[0]), int(b[1]))

func _handle_stray(ev: Dictionary) -> void:
	var text: String = str(ev.get("text", "지금은 쉬는 곳!"))
	var bm: int = int(ev.get("boundary_measure", _current_measure))
	var bi: int = int(ev.get("boundary_index", -1))
	var t: float = float(ev.get("time", _song_time))
	if _current_measure >= 0:
		var cur_start: float = _flow.count_in_seconds + float(_current_measure) * _flow.bar_seconds
		var tap_p: float = clampf((t - cur_start) / _flow.bar_seconds, 0.0, 1.0)
		var target_p: float = 0.0
		if bi >= 0:
			var t_ms: Dictionary = _flow.measure_state(bm)
			var tbs: Array = t_ms.get("boundaries", [])
			if bi < tbs.size():
				var tb: Array = tbs[bi]
				var t_frac: float = Frac.to_float(int(tb[0]), int(tb[1]))
				target_p = clampf(float(bm - _current_measure) + t_frac, 0.0, 1.0)
		_ruler.mark_stray(tap_p, target_p)
	_dore.react("worry", 0.9)
	_show_feedback(text, Color("ffd0c2"), 1.7, 26)
	_feel_stray_feedback(_drum.position + Vector2(178, 70), text)
	_update_live_ui()

func _handle_miss(ev: Dictionary) -> void:
	var m: int = int(ev.get("measure", 0))
	var bi: int = int(ev.get("boundary_index", 0))
	var label: String = str(ev.get("boundary_label", ""))
	if m == _current_measure:
		_ruler.add_miss(bi)
		_drum.miss()
	_dore.react("worry", 0.8)
	var bx: float = 48.0 + (1152.0 - 96.0) * _frac_of_boundary(m, bi)
	var pos: Vector2 = _ruler.position + Vector2(bx, 4.0)
	_feel_miss_feedback(pos, "놓쳤어요!", _ruler.position + Vector2(bx, 150.0))
	_show_feedback("놓쳤어요! %s 경계를 놓쳤어요" % label, Color("ff9a8a"), 1.15)
	_update_live_ui()

func _handle_measure_complete(ev: Dictionary) -> void:
	var m: int = int(ev.get("measure", 0))
	var is_perfect: bool = bool(ev.get("perfect", false))
	var banner_text: String = str(ev.get("banner", "한 마디 완성!"))
	var blank_line: String = str(ev.get("blank_line", ""))
	var is_last: bool = m == _flow.measure_count() - 1
	# 배너 문구
	_banner_label.text = banner_text
	var badge_parts: Array[String] = []
	if is_perfect:
		badge_parts.append("완벽한 마디!")
	if not blank_line.is_empty():
		badge_parts.append(blank_line)
	_banner_badge.text = "  ·  ".join(badge_parts)
	_banner_badge.visible = not badge_parts.is_empty()
	_banner_panel.visible = true
	_banner_panel.modulate.a = 1.0
	_banner_hide_timer = 1.55
	if m == _current_measure and int(_flow.measure_state(m).get("blank_index", -1)) >= 0:
		_recipe.show_measure(_flow.measure_state(m), {"reveal_blank": true, "font_size": 40})
		SettingsData.apply_text_scale(_recipe)
	_drum.measure_complete()
	_dore.react("cheer", 1.1)
	var banner_center: Vector2 = Vector2(640, 432)
	var drum_top: Vector2 = _drum.position + Vector2(178, 60)
	_feel_measure_complete(banner_center, drum_top, banner_text)
	if is_perfect:
		_feel_perfect_measure(drum_top + Vector2(0, -18), "완벽한 마디!")
	if is_last:
		_feel_bell_finale(drum_top)
		_tower_pulse = 1.0

func _handle_finished() -> void:
	if _state == "finished" or _state == "result":
		return
	_state = "finished"
	_finished_timer = 0.45
	_ruler.set_playhead(0.0, false)
	_preview_panel.visible = false
	_result = _flow.result()
	# SaveGame이 연습 모드(practice=true)는 별·해금·도감·최고 기록에 반영하지 않고 연습 최고 정확도만 저장한다.
	# 도전 모드(challenge=true)는 songs[id].challenge에만 따로 기록한다.
	if _is_daily():
		_save_summary = SaveGame.record_daily(str(_song.get("date_key", "")), {
			"accuracy": float(_result.get("accuracy", 0.0)),
			"stars": int(_result.get("stars", 0)),
			"blank_first_try": _blank_success_count(_result),
		})
		_save_summary["daily"] = true
	elif _is_compose():
		_save_summary = {"compose": true, "saved": false, "new_unlock": "", "new_recipes": 0}
	else:
		_save_summary = SaveGame.record_result(_song_id, _result, _next_song_id)
	_flow.state = "finished"

## 오늘의 박자 기록용: 빈칸 마디 첫 도전 성공 개수
func _blank_success_count(res: Dictionary) -> int:
	var n := 0
	for b in (res.get("blank_first_try", []) as Array):
		if bool((b as Dictionary).get("first_try", false)):
			n += 1
	return n

## 오늘의 박자 결과 복사용 공유 문구(일반 곡이면 빈 문자열)
func _daily_share_text() -> String:
	if not _is_daily():
		return ""
	return DailyChart.share_text(str(_song.get("date_key", "")), _result, int(_save_summary.get("streak", 0)))

func _show_result() -> void:
	if _result_shown:
		return
	_result_shown = true
	_state = "result"
	_flow.state = "result"
	_banner_panel.visible = false
	_feedback_label.modulate.a = 0.0
	_bubble_panel.visible = false
	Feel.clear_pops()
	_result_panel.open(_result, {
		"song_index": _song_index,
		"total_songs": _song_count,
		"next_song_id": _next_song_id,
		"next_title": _next_title,
		"save_summary": _save_summary,
		"origin": AppState.origin,
		"custom_title": str(_song.get("title", "")),
		"share_text": _daily_share_text(),
	})
	SettingsData.apply_text_scale(_result_panel)
	if _practice:
		Feel.sfx(&"reward", -8.0)
	else:
		Feel.result_stinger(int(_result.get("stars", 0)))
	if int(_result.get("stars", 0)) >= 1 and _mode == "normal" and not _is_custom:
		_backdrop.tower_glow = 1.0
		_tower_pulse = 1.0
	_update_live_ui()

# ============================================================
# 입력
# ============================================================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = (event as InputEventKey).keycode
		if TAP_KEYS.has(key):
			get_viewport().set_input_as_handled()
			_on_tap()
		elif key == KEY_ESCAPE and (_state == "playing" or _state == "count_in"):
			get_viewport().set_input_as_handled()
			_open_pause()

func _on_tap_area_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_tap_area.accept_event()
			_on_tap()

func _on_tap() -> void:
	if _state == "banner":
		_skip_intro()
		return
	if _state != "playing" and _state != "count_in":
		return
	if not _clock.running:
		return
	var t: float = _clock.song_time(_now())
	var events: Array = _flow.tap(t)
	for ev in events:
		_on_flow_event(ev as Dictionary)
	_update_live_ui()

func _on_conductor_beat(_position: Variant) -> void:
	# 박자 연출: 도레·별북이 살짝 pulse (판정에는 관여하지 않는다)
	if _state == "playing" or _state == "count_in":
		if _dore != null:
			_dore.beat()
		if _drum != null:
			_drum.beat()

func _on_conductor_measure(position: Variant) -> void:
	# 마디 시작 연출: 시계탑 빛 pulse
	if _state == "playing" or _state == "count_in":
		_tower_pulse = 1.0
		if int(position) > 0 and _backdrop != null:
			_backdrop.tower_glow = clampf(_backdrop.tower_glow + 0.05, 0.0, 1.0)

# ============================================================
# 일시정지 · 재개 · 설정 · 이동
# ============================================================

func _open_pause() -> void:
	if _state != "playing" and _state != "count_in":
		return
	_state_before_pause = _state
	_state = "paused"
	if _clock.running:
		_paused_stream_time = _clock.pause()
		Conductor.stream_paused = true
	_pause_layer.visible = true
	_pause_title.text = "일시정지"
	SettingsData.apply_text_scale(_pause_layer)
	if _pause_resume_btn != null:
		_pause_resume_btn.grab_focus.call_deferred()

func can_resume_from_overlay() -> bool:
	if _state != "paused":
		return false
	if _settings_panel != null and _settings_panel.visible:
		return false
	if _result_panel != null and _result_panel.is_open():
		return false
	return true

func request_resume_from_overlay() -> void:
	_close_pause_and_resume()

func _on_pause_resume_pressed() -> void:
	_close_pause_and_resume()

func _close_pause_and_resume() -> void:
	if _state != "paused":
		return
	_pause_layer.visible = false
	if _settings_panel != null:
		_settings_panel.visible = false
	# 3클릭 카운트다운 뒤 재개
	_state = "resuming"
	_resume_left = 3
	_resume_timer = 0.5
	_flash_count_text("3")
	Feel.count_tick(3, true)

func _process_resume(delta: float) -> void:
	_resume_timer -= delta
	if _resume_timer > 0.0:
		return
	_resume_left -= 1
	if _resume_left > 0:
		_flash_count_text(str(_resume_left))
		Feel.count_tick(_resume_left, true)
		_resume_timer = 0.5
	else:
		_do_resume_audio()
		_flash_count_text("계속!")
		_state = _state_before_pause
		get_viewport().gui_release_focus()

func _do_resume_audio() -> void:
	Conductor.stream_paused = false
	var now: float = _now()
	_clock.resume(now, _paused_stream_time, AudioServer.get_time_to_next_mix(), _output_latency)

func _on_pause_settings_pressed() -> void:
	if _settings_panel != null:
		_settings_panel.open()

func _on_settings_closed() -> void:
	if _state == "paused" and _pause_layer.visible and _pause_resume_btn != null:
		_pause_resume_btn.grab_focus.call_deferred()

func _on_settings_changed() -> void:
	_update_mute_label()
	if _clock != null:
		_clock.calibration_offset = SettingsData.latency_offset_seconds()
	if _ruler != null:
		_ruler.queue_redraw()

func _on_mute_pressed() -> void:
	SettingsData.toggle_mute()
	_update_mute_label()
	_pause_btn.release_focus()
	_mute_btn.release_focus()

func _leave_stage() -> void:
	if has_node("/root/Conductor"):
		Conductor.stream_paused = false
		Conductor.stop()
	Feel.clear_pops()

func _on_retry_pressed() -> void:
	_leave_stage()
	if _is_custom:
		AppState.select_custom_song(_song, _mode, AppState.origin, true)
	else:
		AppState.select_song(_song_id, _practice, true, _mode)
	Transition.change_scene(STAGE_SCENE, 0.18)

func _on_next_pressed() -> void:
	if _next_song_id.is_empty():
		return
	_leave_stage()
	# 다음 곡은 항상 일반 모드로 시작한다(도전 모드는 곡별 개방이 필요하므로 결과 화면에 다음 곡 버튼이 없다).
	AppState.select_song(_next_song_id, false, false, "normal")
	Transition.change_scene(STAGE_SCENE, 0.32)

func _on_select_pressed() -> void:
	_leave_stage()
	if _is_daily():
		AppState.clear_custom()
		Transition.change_scene(TITLE_SCENE, 0.3)
	elif _is_compose():
		AppState.clear_custom()
		Transition.change_scene(COMPOSE_SCENE, 0.3)
	else:
		AppState.practice = _practice
		AppState.mode = _mode
		Transition.change_scene(SONG_SELECT_SCENE, 0.32)

# ============================================================
# 표시 도우미
# ============================================================

func _show_feedback(text: String, col: Color, hold: float = 0.9, font_size: int = 40) -> void:
	_feedback_label.text = text
	_feedback_label.add_theme_color_override("font_color", col)
	var base_fs: int = font_size
	_feedback_label.add_theme_font_size_override("font_size", base_fs)
	_feedback_label.set_meta("_base_font_size", base_fs)
	SettingsData.apply_text_scale(_frame)
	_feedback_label.modulate.a = 1.0
	_feedback_label.pivot_offset = _feedback_label.size * 0.5
	_feedback_label.scale = Vector2.ONE
	_feedback_timer = hold
	if not SettingsData.reduced_motion:
		_feedback_label.scale = Vector2(1.18, 1.18)
		var tw := create_tween()
		tw.tween_property(_feedback_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _flash_count_text(text: String) -> void:
	_count_label.text = text
	_count_label.modulate.a = 1.0
	_count_label.pivot_offset = _count_label.size * 0.5
	_count_label.scale = Vector2.ONE
	_count_hide_timer = 0.62
	if _count_tween != null and _count_tween.is_valid():
		_count_tween.kill()
	if not SettingsData.reduced_motion:
		_count_label.scale = Vector2(1.35, 1.35)
		_count_tween = create_tween()
		_count_tween.tween_property(_count_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# --- Feel 래퍼 호출 (플러그인 직접 호출은 feel.gd 안에서만) ---

func _feel_boundary_hit(pos: Vector2, grade: String, main_text: String, fill_text: String, pop_pos: Vector2 = Vector2.INF) -> void:
	if has_node("/root/Feel"):
		Feel.boundary_hit(pos, grade, main_text, fill_text, pop_pos)

func _feel_stray_feedback(pos: Vector2, text: String) -> void:
	if has_node("/root/Feel"):
		Feel.stray_feedback(pos, text)

func _feel_miss_feedback(pos: Vector2, text: String, pop_pos: Vector2 = Vector2.INF) -> void:
	if has_node("/root/Feel"):
		Feel.miss_feedback(pos, text, pop_pos)

func _feel_measure_complete(banner_center: Vector2, drum_top: Vector2, banner_text: String) -> void:
	if has_node("/root/Feel"):
		Feel.measure_complete(banner_center, drum_top, banner_text)

func _feel_perfect_measure(pos: Vector2, text: String) -> void:
	if has_node("/root/Feel"):
		Feel.perfect_measure(pos, text)

func _feel_bell_finale(pos: Vector2) -> void:
	if has_node("/root/Feel"):
		Feel.bell_finale(pos)

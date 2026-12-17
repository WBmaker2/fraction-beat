extends Control
# 타이틀 화면 — 밤하늘 별빛 시계탑, 제목, 도레, 시작(펄스)·마디 도감·설정·크레딧·업데이트 내역.
# 시작 → 곡 선택. 모달(도감·설정·크레딧·업데이트 내역)은 이 화면 위에 겹쳐 열린다.

const SONG_SELECT_SCENE := "res://scenes/song_select.tscn"
const STAGE_SCENE := "res://scenes/stage.tscn"
const COMPOSE_SCENE := "res://scenes/compose.tscn"
const SETTINGS_SCENE := preload("res://scenes/settings.tscn")
const CREDITS_SCENE := preload("res://scenes/credits.tscn")
const FRAME_W := 1280.0
const FRAME_H := 720.0
const DORE_LINES: Array[String] = [
	"별빛 북이 멈췄어! 함께 시계탑의 종을 울려 보자!",
	"조각이 끝나는 박자에 별북을 두드리는 거야!",
	"악보를 보고 어디서 칠지 계산해 보자!",
	"빈칸 ?는 1에서 아는 조각을 뺀 거야!",
]

var _backdrop: Backdrop
var _frame: Control
var _dore: Dore
var _bubble_label: Label
var _start_btn: Button
var _daily_btn: Button
var _compose_btn: Button
var _book_btn: Button
var _settings_btn: Button
var _credits_btn: Button
var _updates_btn: Button
var _summary_label: Label
var _stars_label: Label
var _daily_status_label: Label
var _settings_panel: Control
var _credits_panel: Control
var _recipe_book: RecipeBook
var _t: float = 0.0
var _dore_timer: float = 5.0
var _dore_line_idx: int = 0
var _last_trigger: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop = Backdrop.new()
	_backdrop.name = "Backdrop"
	_backdrop.variant = "title"
	_backdrop.tower_x_ratio = 0.855
	_backdrop.floor_y_ratio = 0.86
	_backdrop.clock_progress = 0.12
	_backdrop.tower_glow = 0.8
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
	_build_ui()
	# 모달 오버레이 (위에 겹침)
	_settings_panel = SETTINGS_SCENE.instantiate()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)
	_settings_panel.connect("closed", _on_modal_closed)
	_credits_panel = CREDITS_SCENE.instantiate()
	_credits_panel.name = "CreditsPanel"
	add_child(_credits_panel)
	_credits_panel.connect("closed", _on_modal_closed)
	_recipe_book = RecipeBook.new()
	_recipe_book.name = "RecipeBook"
	add_child(_recipe_book)
	_recipe_book.connect("closed", _on_modal_closed)
	# 신호·초기 상태
	if not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)
	SettingsData.apply_text_scale(self)
	_refresh_summary()
	Audio.play_music()
	_start_btn.grab_focus.call_deferred()
	if has_node("/root/Feel"):
		Feel.wire_buttons(_frame)

func _build_ui() -> void:
	# --- 왼쪽 제목 블록 ---
	var tag := UiKit.make_label("별빛 시계탑 리듬 게임", 23, UiKit.MINT)
	tag.position = Vector2(68, 66)
	tag.size = Vector2(560, 32)
	_frame.add_child(tag)
	var title_shadow := UiKit.make_label("분수 비트", 108, Color(0.04, 0.04, 0.12, 0.55))
	title_shadow.position = Vector2(72, 102)
	title_shadow.size = Vector2(720, 130)
	_frame.add_child(title_shadow)
	var title := UiKit.make_label("분수 비트", 108, UiKit.GOLD)
	title.position = Vector2(68, 98)
	title.size = Vector2(720, 130)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color("2a2340"))
	_frame.add_child(title)
	var sub := UiKit.make_label("박자 속 분수", 46, UiKit.CREAM)
	sub.position = Vector2(74, 222)
	sub.size = Vector2(560, 60)
	_frame.add_child(sub)
	var tagline := UiKit.make_label("마디(1)를 분수 악보로 채우고, 조각이 끝나는 박자에\n별북을 두드려 시계탑의 종을 다시 울려요!", 23, UiKit.SOFT_TEXT)
	tagline.position = Vector2(74, 290)
	tagline.size = Vector2(660, 66)
	tagline.add_theme_constant_override("line_spacing", 4)
	_frame.add_child(tagline)

	# --- 메뉴 버튼 ---
	_start_btn = UiKit.make_button("시작", true, 32, Vector2(360, 64))
	_start_btn.name = "StartButton"
	_start_btn.position = Vector2(74, 378)
	_start_btn.size = Vector2(360, 64)
	_start_btn.pressed.connect(_on_start_pressed)
	_frame.add_child(_start_btn)
	UiKit.add_pulse(_start_btn)

	# 오늘의 박자(데일리) — 매일 바뀌는 5마디 챌린지
	_daily_btn = UiKit.make_button("오늘의 박자  →", false, 23, Vector2(360, 52))
	_daily_btn.name = "DailyButton"
	_daily_btn.position = Vector2(74, 452)
	_daily_btn.size = Vector2(360, 52)
	_daily_btn.pressed.connect(_on_daily_pressed)
	_frame.add_child(_daily_btn)

	# 작은 메뉴 2줄 × 3칸 (악보 만들기·마디 도감·설정 / 크레딧·업데이트 내역)
	_compose_btn = UiKit.make_button("악보 만들기", false, 18, Vector2(150, 44))
	_compose_btn.name = "ComposeButton"
	_compose_btn.position = Vector2(74, 516)
	_compose_btn.size = Vector2(150, 44)
	_compose_btn.pressed.connect(_on_compose_pressed)
	_frame.add_child(_compose_btn)
	_book_btn = UiKit.make_button("마디 도감", false, 18, Vector2(150, 44))
	_book_btn.name = "RecipeBookButton"
	_book_btn.position = Vector2(232, 516)
	_book_btn.size = Vector2(150, 44)
	_book_btn.pressed.connect(_on_book_pressed)
	_frame.add_child(_book_btn)
	_settings_btn = UiKit.make_button("설정", false, 18, Vector2(150, 44))
	_settings_btn.name = "SettingsButton"
	_settings_btn.position = Vector2(390, 516)
	_settings_btn.size = Vector2(150, 44)
	_settings_btn.pressed.connect(_on_settings_pressed)
	_frame.add_child(_settings_btn)
	_credits_btn = UiKit.make_button("크레딧", false, 18, Vector2(150, 44))
	_credits_btn.name = "CreditsButton"
	_credits_btn.position = Vector2(74, 568)
	_credits_btn.size = Vector2(150, 44)
	_credits_btn.pressed.connect(_on_credits_pressed)
	_frame.add_child(_credits_btn)
	_updates_btn = UiKit.make_button("업데이트 내역", false, 17, Vector2(150, 44))
	_updates_btn.name = "UpdatesButton"
	_updates_btn.position = Vector2(232, 568)
	_updates_btn.size = Vector2(150, 44)
	_updates_btn.pressed.connect(_on_updates_pressed)
	_frame.add_child(_updates_btn)

	# --- 진행 요약 ---
	_stars_label = UiKit.make_label("", 22, UiKit.GOLD)
	_stars_label.position = Vector2(74, 620)
	_stars_label.size = Vector2(660, 30)
	_frame.add_child(_stars_label)
	_summary_label = UiKit.make_label("", 17, UiKit.SOFT_TEXT)
	_summary_label.position = Vector2(74, 648)
	_summary_label.size = Vector2(900, 24)
	_frame.add_child(_summary_label)
	_daily_status_label = UiKit.make_label("", 16, Color("c9b4ff"))
	_daily_status_label.name = "DailyStatusLabel"
	_daily_status_label.position = Vector2(74, 672)
	_daily_status_label.size = Vector2(1000, 24)
	_frame.add_child(_daily_status_label)

	# --- 도레 + 말풍선 ---
	_dore = Dore.new()
	_dore.name = "Dore"
	_dore.position = Vector2(566, 386)
	_dore.size = Vector2(190, 190)
	_frame.add_child(_dore)
	var bubble := PanelContainer.new()
	bubble.name = "Bubble"
	bubble.position = Vector2(742, 420)
	bubble.size = Vector2(244, 106)
	var bsb := UiKit.panel_style(Color(0.13, 0.15, 0.32, 0.94), Color("7ef0c0"), 2, 16)
	bsb.content_margin_left = 12
	bsb.content_margin_right = 12
	bsb.content_margin_top = 8
	bsb.content_margin_bottom = 8
	bubble.add_theme_stylebox_override("panel", bsb)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(bubble)
	_bubble_label = UiKit.make_label(DORE_LINES[0], 18, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.add_child(_bubble_label)

func _refresh_summary() -> void:
	var db := ChartDB.load_from_file()
	var total_stars := 0
	var max_stars := db.songs.size() * 3
	var cleared_songs := 0
	for song in db.songs:
		var entry: Dictionary = SaveGame.get_song(str(song["id"]))
		total_stars += int(entry.get("best_stars", 0))
		if int(entry.get("clears", 0)) > 0:
			cleared_songs += 1
	var total_found := SaveGame.mastered_count()
	var total_measures := db.total_measures()
	_stars_label.text = "모은 별  %s  (%d / %d)" % [UiKit.stars_text(total_stars, 3) if false else "%d개" % total_stars, total_stars, max_stars]
	_stars_label.text = "모은 별  %d / %d" % [total_stars, max_stars]
	_summary_label.text = "발견한 마디 %d / %d  ·  클리어한 곡 %d / %d  ·  기록은 이 기기에만 저장돼요" % [total_found, total_measures, cleared_songs, db.songs.size()]
	_backdrop.tower_glow = clampf(0.72 + 0.07 * float(cleared_songs) + 0.1 * (float(total_stars) / float(maxi(1, max_stars))), 0.0, 1.0)
	_refresh_daily_ui()

func _refresh_daily_ui() -> void:
	var today := DailyChart.today_key()
	var theme := DailyChart.theme_for(today)
	if _daily_btn != null:
		_daily_btn.text = "오늘의 박자 · %s  →" % theme
	if _daily_status_label == null:
		return
	var best: Dictionary = SaveGame.daily_best(today)
	var streak: int = int(SaveGame.current_streak(today))
	var today_txt := "아직 안 했어요"
	if not best.is_empty() and int(best.get("plays", 0)) > 0:
		var st := clampi(int(best.get("best_stars", 0)), 0, 3)
		today_txt = "%s %.1f%%" % [UiKit.stars_text(st), float(best.get("best_accuracy", 0.0))]
	_daily_status_label.text = "오늘의 박자 · %s · %s · 연속 %d일" % [DailyChart.display_date(today), today_txt, streak]

func _process(delta: float) -> void:
	_t += delta
	if SettingsData.reduced_motion:
		_backdrop.clock_progress = 0.18
		return
	# 시계 분침이 천천히 흐른다 (장식)
	_backdrop.clock_progress = 0.10 + fposmod(_t / 240.0, 1.0) * 0.5
	_dore_timer -= delta
	if _dore_timer <= 0.0:
		_dore_timer = 7.0
		_dore_line_idx = (_dore_line_idx + 1) % DORE_LINES.size()
		_bubble_label.text = DORE_LINES[_dore_line_idx]
		_dore.react("cheer", 1.0)
		SettingsData.apply_text_scale(_frame)

func _on_start_pressed() -> void:
	if has_node("/root/Feel"):
		Feel.sfx(&"button_click", -4.0)
	Transition.change_scene(SONG_SELECT_SCENE)

## 오늘의 박자: 오늘 날짜 시드로 만든 5마디를 바로 무대에서 시작한다(별·해금과 분리 기록).
func _on_daily_pressed() -> void:
	var song := DailyChart.build(DailyChart.today_key())
	if song.is_empty():
		return
	if has_node("/root/Feel"):
		Feel.sfx(&"button_click", -4.0)
	AppState.select_custom_song(song, "normal", "daily", false)
	Transition.change_scene(STAGE_SCENE, 0.34)

func _on_compose_pressed() -> void:
	if has_node("/root/Feel"):
		Feel.sfx(&"button_click", -4.0)
	AppState.clear_custom()
	Transition.change_scene(COMPOSE_SCENE, 0.3)

func _on_book_pressed() -> void:
	_last_trigger = _book_btn
	_recipe_book.open()

func _on_settings_pressed() -> void:
	_last_trigger = _settings_btn
	_settings_panel.open()

func _on_credits_pressed() -> void:
	_last_trigger = _credits_btn
	_credits_panel.open("credits")

func _on_updates_pressed() -> void:
	_last_trigger = _updates_btn
	_credits_panel.open("updates")

func _on_modal_closed() -> void:
	_refresh_summary()
	SettingsData.apply_text_scale(self)
	SettingsData.apply_text_scale(_frame)
	if _last_trigger != null and is_instance_valid(_last_trigger):
		_last_trigger.grab_focus.call_deferred()

func _on_settings_changed() -> void:
	_refresh_summary()

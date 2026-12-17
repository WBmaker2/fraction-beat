extends Control
# 곡 선택 화면 — 챕터 탭(1장·2장·3장 …) + 현재 챕터의 곡 카드 4장(제목·격자·최고 별·잠금·연습 모드 토글).
# 1장 첫 곡은 처음부터, 다음 곡들은 앞 곡을 일반 모드에서 별 1개 이상으로 클리어하면 열린다(requires 데이터 기준).
# 연습 모드(0.75배속·모든 경계 고스트)는 별·해금·기록에 반영하지 않는다.
# v2(2026-12-18): 12곡(3챕터×4곡) 확장을 위해 챕터 탭 구조로 변경. 카드 미리보기 마디는 songs.json의 sample_measure.

const TITLE_SCENE := "res://scenes/title.tscn"
const STAGE_SCENE := "res://scenes/stage.tscn"
const FRAME_W := 1280.0
const FRAME_H := 720.0
const CARD_W := 292.0
const CARD_H := 512.0
const CARD_GAP := 16.0
const TAB_W := 314.0
const TAB_H := 42.0

var _db: ChartDB
var _backdrop: Backdrop
var _frame: Control
var _cards: Array[Button] = []
var _card_songs: Array[Dictionary] = []
var _tab_buttons: Array[Button] = []
var _chapters: Array[Dictionary] = []
var _active_chapter: int = 0
var _chapter_info: Label
var _tabs_row: Control
var _normal_btn: Button
var _practice_btn: Button
var _challenge_btn: Button
var _mode_note: Label
var _toast: Label
var _toast_timer: float = 0.0
var _mode: String = "normal"
var _practice_mode: bool = false
var _toast_tween: Tween
var _dore: Dore

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_db = ChartDB.load_from_file()
	_mode = AppState.mode
	if _mode != "practice" and _mode != "challenge":
		_mode = "practice" if AppState.practice else "normal"
	_practice_mode = _mode == "practice"
	_build_chapters()
	_backdrop = Backdrop.new()
	_backdrop.name = "Backdrop"
	_backdrop.variant = "title"
	_backdrop.tower_x_ratio = 0.905
	_backdrop.floor_y_ratio = 0.86
	_backdrop.tower_glow = 0.85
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
	SettingsData.apply_text_scale(self)
	_refresh_mode_ui()
	Audio.play_music()
	if has_node("/root/Feel"):
		Feel.wire_buttons(_frame)
	# 처음 열 때: 지금 선택된 곡이 속한 챕터를 연다. 없으면 0장.
	_open_initial_chapter()

func _build_chapters() -> void:
	_chapters = []
	if _db.chapters.is_empty():
		_chapters.append({"id": "", "title": "모든 곡", "subtitle": "", "songs": _db.songs.duplicate()})
		return
	for ch in _db.chapters:
		var cid := str(ch["id"])
		var songs := _db.chapter_songs(cid)
		var copy := ch.duplicate(true)
		copy["songs"] = songs
		_chapters.append(copy)

func _open_initial_chapter() -> void:
	var initial_idx := 0
	var focus_song_id := ""
	# 지금 선택된 곡이 있으면 그 곡이 속한 챕터를 연다
	for ci in range(_chapters.size()):
		for s in (_chapters[ci]["songs"] as Array):
			if str(s["id"]) == AppState.selected_song_id:
				initial_idx = ci
				focus_song_id = AppState.selected_song_id
				break
		if not focus_song_id.is_empty():
			break
	# 선택된 곡 정보가 없으면: 처음엔 0장의 첫 해금 곡
	if focus_song_id.is_empty():
		for s in (_chapters[initial_idx]["songs"] as Array):
			if SaveGame.is_unlocked(str(s["id"])):
				focus_song_id = str(s["id"])
				break
	_select_chapter(initial_idx, focus_song_id, true)

func _build_ui() -> void:
	# --- 머리글 ---
	var back_btn := UiKit.make_button("← 타이틀", false, 19, Vector2(144, 46))
	back_btn.name = "BackButton"
	back_btn.position = Vector2(36, 18)
	back_btn.size = Vector2(144, 46)
	back_btn.pressed.connect(_go_title)
	_frame.add_child(back_btn)
	var title := UiKit.make_label("악보 선택", 42, UiKit.GOLD)
	title.position = Vector2(200, 14)
	title.size = Vector2(280, 54)
	_frame.add_child(title)
	var subtitle := UiKit.make_label("곡을 골라 별북을 두드려요!", 20, UiKit.SOFT_TEXT)
	subtitle.position = Vector2(430, 26)
	subtitle.size = Vector2(390, 30)
	_frame.add_child(subtitle)

	# --- 모드 토글 (일반 · 연습 · 도전) ---
	_normal_btn = UiKit.make_button("일반 모드", false, 19, Vector2(112, 46))
	_normal_btn.name = "NormalModeButton"
	_normal_btn.position = Vector2(748, 18)
	_normal_btn.size = Vector2(112, 46)
	_normal_btn.pressed.connect(_set_mode.bind("normal"))
	_frame.add_child(_normal_btn)
	_practice_btn = UiKit.make_button("연습 모드 (가이드)", false, 19, Vector2(188, 46))
	_practice_btn.name = "PracticeModeButton"
	_practice_btn.position = Vector2(868, 18)
	_practice_btn.size = Vector2(188, 46)
	_practice_btn.pressed.connect(_set_mode.bind("practice"))
	_frame.add_child(_practice_btn)
	_challenge_btn = UiKit.make_button("도전 모드", false, 19, Vector2(146, 46))
	_challenge_btn.name = "ChallengeModeButton"
	_challenge_btn.position = Vector2(1064, 18)
	_challenge_btn.size = Vector2(146, 46)
	_challenge_btn.pressed.connect(_set_mode.bind("challenge"))
	_frame.add_child(_challenge_btn)

	# --- 챕터 탭 ---
	_tabs_row = Control.new()
	_tabs_row.name = "ChapterTabs"
	_tabs_row.position = Vector2(38, 72)
	_tabs_row.size = Vector2(1204, TAB_H)
	_frame.add_child(_tabs_row)
	_tab_buttons = []
	for i in range(_chapters.size()):
		var tab := UiKit.make_button(str(_chapters[i]["title"]), false, 18, Vector2(TAB_W, TAB_H))
		tab.name = "ChapterTab%d" % i
		tab.focus_mode = Control.FOCUS_ALL
		tab.position = Vector2(float(i) * (TAB_W + 10.0), 0)
		tab.size = Vector2(TAB_W, TAB_H)
		tab.pressed.connect(_on_tab_pressed.bind(i))
		tab.focus_entered.connect(_on_tab_focus.bind(i))
		_tabs_row.add_child(tab)
		_tab_buttons.append(tab)
	_chapter_info = UiKit.make_label("", 17, UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_chapter_info.name = "ChapterInfo"
	_chapter_info.position = Vector2(1000, 10)
	_chapter_info.size = Vector2(242, 24)
	_tabs_row.add_child(_chapter_info)

	_mode_note = UiKit.make_label("연습 모드: 0.75배속 · 모든 경계 고스트 표시 · 별·해금·기록에 반영되지 않아요", 18, Color("c9b4ff"), HORIZONTAL_ALIGNMENT_RIGHT)
	_mode_note.position = Vector2(300, 118)
	_mode_note.size = Vector2(942, 24)
	_frame.add_child(_mode_note)

	# --- 카드 영역(현재 챕터 곡) ---
	# 카드는 _select_chapter에서 동적으로 만든다.

	# --- 아래 도움말·토스트 ---
	var hint := UiKit.make_label("←→: 곡 이동  ·  ↑: 챕터 탭  ·  Enter/클릭: 시작  ·  Esc: 타이틀  ·  잠긴 곡은 앞 곡을 별 1개 이상으로 클리어하면 열려요", 17, UiKit.MUTED)
	hint.position = Vector2(38, 674)
	hint.size = Vector2(1040, 26)
	_frame.add_child(hint)
	var updates_btn := UiKit.make_button("업데이트 내역", false, 17, Vector2(160, 40))
	updates_btn.name = "UpdatesButton"
	updates_btn.position = Vector2(1084, 666)
	updates_btn.size = Vector2(160, 40)
	updates_btn.pressed.connect(_on_updates_pressed)
	_frame.add_child(updates_btn)
	_toast = UiKit.make_label("", 21, Color("ffd0c2"), HORIZONTAL_ALIGNMENT_CENTER)
	_toast.position = Vector2(240, 119)
	_toast.size = Vector2(800, 28)
	_toast.modulate.a = 0.0
	_frame.add_child(_toast)

var _credits_panel: Control

func _on_updates_pressed() -> void:
	if _credits_panel == null:
		_credits_panel = load("res://scenes/credits.tscn").instantiate()
		add_child(_credits_panel)
	_credits_panel.open("updates")

func _mode_button_style(btn: Button, active: bool, font_size: int = 19) -> void:
	UiKit.style_button(btn, active, font_size)
	btn.add_theme_color_override("font_color", UiKit.INK if active else UiKit.CREAM)

## 일반·연습·도전 모드 전환(연습은 기존 _set_practice_mode(bool)도 하위 호환으로 유지).
func _set_mode(value: String) -> void:
	if value != "practice" and value != "challenge":
		value = "normal"
	if _mode == value:
		return
	_mode = value
	_practice_mode = _mode == "practice"
	AppState.mode = _mode
	AppState.practice = _practice_mode
	_refresh_mode_ui()
	# 카드의 버튼 문구·도전 잠금 안내를 모드에 맞게 다시 그린다
	_build_cards(_active_chapter, str(AppState.selected_song_id), false)
	if has_node("/root/Feel"):
		Feel.sfx(&"toggle_on" if _mode != "normal" else &"toggle_off", -6.0)

func _set_practice_mode(value: bool) -> void:
	_set_mode("practice" if value else "normal")

func _set_challenge_mode() -> void:
	_set_mode("challenge")

func _refresh_mode_ui() -> void:
	_mode_button_style(_normal_btn, _mode == "normal")
	_mode_button_style(_practice_btn, _mode == "practice", 18)
	_mode_button_style(_challenge_btn, _mode == "challenge", 18)
	if _mode == "practice":
		_mode_note.text = "연습 모드: 0.75배속 · 모든 경계 고스트 표시 · 별·해금·기록에 반영되지 않아요"
		_mode_note.add_theme_color_override("font_color", Color("c9b4ff"))
		_mode_note.visible = true
	elif _mode == "challenge":
		_mode_note.text = "도전 모드: 1.25배속 · 가이드·미리보기 없음 · 도전 기록에만 반영 (일반 모드 ★1 이상 클리어한 곡만 도전 가능)"
		_mode_note.add_theme_color_override("font_color", Color("ffb37a"))
		_mode_note.visible = true
	else:
		_mode_note.visible = false

# --- 챕터 ---

func _on_tab_pressed(idx: int) -> void:
	_select_chapter(idx, "", true)
	if has_node("/root/Feel"):
		Feel.sfx(&"button_click", -8.0)

func _on_tab_focus(idx: int) -> void:
	# 키보드로 탭을 옮기면 그 챕터를 바로 연다(포커스는 탭에 유지)
	if idx != _active_chapter and idx >= 0 and idx < _chapters.size():
		_select_chapter(idx, "", false)

func _select_chapter(idx: int, focus_song_id: String = "", grab_card_focus: bool = true) -> void:
	if idx < 0 or idx >= _chapters.size():
		return
	_active_chapter = idx
	_refresh_tab_styles()
	_build_cards(idx, focus_song_id, grab_card_focus)

func _refresh_tab_styles() -> void:
	for i in range(_tab_buttons.size()):
		var tab := _tab_buttons[i]
		var active := i == _active_chapter
		UiKit.style_button(tab, active, 18)
		tab.add_theme_color_override("font_color", UiKit.INK if active else UiKit.CREAM)
		tab.add_theme_color_override("font_focus_color", UiKit.CREAM)
	# 챕터 정보: 이 장의 별 진행 + 곡 수
	if _active_chapter >= 0 and _active_chapter < _chapters.size():
		var songs: Array = _chapters[_active_chapter]["songs"]
		var stars := 0
		for s in songs:
			stars += int(SaveGame.get_song(str(s["id"]))["best_stars"])
		_chapter_info.text = "이 장의 별 %d / %d  ·  %d곡" % [stars, songs.size() * 3, songs.size()]

func _build_cards(chapter_idx: int, focus_song_id: String = "", grab_focus: bool = true) -> void:
	for c in _cards:
		if is_instance_valid(c):
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			c.queue_free()
	_cards = []
	_card_songs = []
	var songs: Array = _chapters[chapter_idx]["songs"]
	var n := songs.size()
	var total_w := float(n) * CARD_W + float(maxi(0, n - 1)) * CARD_GAP
	var start_x := (FRAME_W - total_w) * 0.5
	var card_y := 144.0
	for i in range(n):
		var song: Dictionary = songs[i]
		_card_songs.append(song)
		var card := _make_card(song, i)
		card.position = Vector2(start_x + float(i) * (CARD_W + CARD_GAP), card_y)
		card.size = Vector2(CARD_W, CARD_H)
		_frame.add_child(card, true)
		_cards.append(card)
	# 좌우 포커스 순환 + 위로 올라가면 챕터 탭
	var active_tab_path := NodePath()
	if _active_chapter >= 0 and _active_chapter < _tab_buttons.size():
		active_tab_path = _tab_buttons[_active_chapter].get_path()
	for i in range(_cards.size()):
		var m := _cards.size()
		_cards[i].focus_neighbor_left = _cards[(i - 1 + m) % m].get_path()
		_cards[i].focus_neighbor_right = _cards[(i + 1) % m].get_path()
		if not active_tab_path.is_empty():
			_cards[i].focus_neighbor_top = active_tab_path
		_cards[i].focus_neighbor_bottom = _cards[i].get_path()
	# 탭의 아래 방향 = 첫 카드
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].focus_neighbor_left = _tab_buttons[(i - 1 + _tab_buttons.size()) % _tab_buttons.size()].get_path()
		_tab_buttons[i].focus_neighbor_right = _tab_buttons[(i + 1) % _tab_buttons.size()].get_path()
		_tab_buttons[i].focus_neighbor_top = _tab_buttons[i].get_path()
		if not _cards.is_empty():
			_tab_buttons[i].focus_neighbor_bottom = _cards[0].get_path()
	# 포커스: 지정 곡 → 첫 해금 곡 → 첫 카드
	var focus_idx := -1
	if not focus_song_id.is_empty():
		for i in range(_card_songs.size()):
			if str(_card_songs[i]["id"]) == focus_song_id:
				focus_idx = i
				break
	if focus_idx < 0:
		for i in range(_card_songs.size()):
			if SaveGame.is_unlocked(str(_card_songs[i]["id"])):
				focus_idx = i
				break
	if focus_idx < 0:
		focus_idx = 0
	if grab_focus:
		_focus_card.call_deferred(focus_idx)

func _make_card(song: Dictionary, idx: int) -> Button:
	var sid: String = str(song["id"])
	var unlocked: bool = SaveGame.is_unlocked(sid)
	var entry: Dictionary = SaveGame.get_song(sid)
	var song_no: int = _db.song_number(sid)
	var card := Button.new()
	card.name = "SongCard%d" % (idx + 1)
	card.focus_mode = Control.FOCUS_ALL
	card.clip_contents = false
	var normal_sb := UiKit.panel_style(Color(0.14, 0.17, 0.35, 0.96) if unlocked else Color(0.10, 0.12, 0.25, 0.94), Color("ffcf5c") if unlocked else Color("3a4170"), 2, 22)
	var hover_sb := UiKit.panel_style(Color(0.18, 0.21, 0.42, 0.98) if unlocked else Color(0.12, 0.14, 0.28, 0.96), UiKit.GOLD_SOFT if unlocked else Color("4a5188"), 3, 22)
	var focus_sb := UiKit.panel_style(Color(0.19, 0.22, 0.44, 0.99) if unlocked else Color(0.12, 0.14, 0.28, 0.96), UiKit.GOLD if unlocked else Color("6f76a0"), 4, 22)
	var press_sb := UiKit.panel_style(Color(0.16, 0.19, 0.38, 0.99), UiKit.GOLD, 3, 22)
	normal_sb.shadow_color = Color(0.02, 0.02, 0.08, 0.4)
	normal_sb.shadow_size = 8
	card.add_theme_stylebox_override("normal", normal_sb)
	card.add_theme_stylebox_override("hover", hover_sb)
	card.add_theme_stylebox_override("pressed", press_sb)
	card.add_theme_stylebox_override("focus", focus_sb)
	card.add_theme_stylebox_override("disabled", normal_sb)
	card.pressed.connect(_on_card_pressed.bind(idx))
	card.mouse_entered.connect(_on_card_hover.bind(card))

	var inner := Control.new()
	inner.name = "Content"
	inner.position = Vector2(0, 0)
	inner.size = Vector2(292, 510)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inner)

	# 1) 곡 번호 + 추천 배지
	var no_pill := PanelContainer.new()
	no_pill.position = Vector2(18, 14)
	no_pill.size = Vector2(84, 34)
	var pill_sb := UiKit.button_style(UiKit.GOLD if unlocked else UiKit.LOCKED, 12)
	pill_sb.content_margin_left = 8
	pill_sb.content_margin_right = 8
	pill_sb.content_margin_top = 2
	pill_sb.content_margin_bottom = 2
	no_pill.add_theme_stylebox_override("panel", pill_sb)
	no_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(no_pill)
	var no_lbl := UiKit.make_label("%d곡" % song_no, 19, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
	no_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	no_pill.add_child(no_lbl)
	if song_no == 1:
		var rec := UiKit.make_label("추천 시작", 16, UiKit.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
		rec.position = Vector2(150, 18)
		rec.size = Vector2(124, 24)
		rec.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(rec)

	# 2) 제목·부제
	var title := UiKit.make_label(str(song.get("title", "")), 31, UiKit.GOLD if unlocked else UiKit.LOCKED, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(8, 54)
	title.size = Vector2(276, 44)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(title)
	var sub := UiKit.make_label(str(song.get("subtitle", "")), 17, UiKit.SOFT_TEXT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(12, 98)
	sub.size = Vector2(268, 26)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sub)

	# 3) 격자·개념
	var grid_txt := UiKit.make_label(str(song.get("grid_text", "")), 19, UiKit.MINT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	grid_txt.position = Vector2(12, 130)
	grid_txt.size = Vector2(268, 26)
	grid_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(grid_txt)
	var concept := UiKit.make_label(str(song.get("concept", "")), 17, UiKit.SOFT_TEXT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	concept.position = Vector2(12, 158)
	concept.size = Vector2(268, 24)
	concept.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(concept)

	# 4) 대표 악보 미리보기
	var mini := PanelContainer.new()
	mini.position = Vector2(16, 190)
	mini.size = Vector2(260, 82)
	var mini_sb := UiKit.panel_style(Color(0.08, 0.10, 0.22, 0.72), Color("3f467a"), 1, 14)
	mini_sb.content_margin_left = 6
	mini_sb.content_margin_right = 6
	mini_sb.content_margin_top = 4
	mini_sb.content_margin_bottom = 4
	mini.add_theme_stylebox_override("panel", mini_sb)
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(mini)
	var mini_box := VBoxContainer.new()
	mini_box.add_theme_constant_override("separation", 0)
	mini_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.add_child(mini_box)
	var mini_cap := UiKit.make_label("이런 악보가 나와요", 15, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	mini_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_box.add_child(mini_cap)
	var rv := RecipeView.new()
	rv.font_size = 20
	rv.compact = true
	rv.custom_minimum_size = Vector2(244, 46)
	mini_box.add_child(rv)
	var sample_idx: int = int(song.get("sample_measure", 0))
	var measures: Array = song.get("measures", [])
	if sample_idx < 0 or sample_idx >= measures.size():
		sample_idx = 0
	if not measures.is_empty():
		var recipe: Array = (measures[sample_idx] as Dictionary).get("recipe", [])
		var info := JudgeRules.boundaries(recipe, int(song.get("grid_n", 4)))
		var solved: Array = info.get("solved", []) if bool(info.get("ok", false)) else []
		var blank_index: int = int(info.get("blank_index", -1)) if bool(info.get("ok", false)) else -1
		rv.show_measure({"recipe": recipe, "solved": solved, "blank_index": blank_index, "blank_answer_label": ""}, {"font_size": 20, "compact": true, "reveal_blank": false})
		rv.modulate.a = 1.0 if unlocked else 0.45

	# 5) 기록
	var stars_row := UiKit.make_label("", 38, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	stars_row.position = Vector2(10, 284)
	stars_row.size = Vector2(272, 44)
	stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(stars_row)
	var best_acc := UiKit.make_label("", 19, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	best_acc.position = Vector2(12, 332)
	best_acc.size = Vector2(268, 28)
	best_acc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(best_acc)
	var best_combo := UiKit.make_label("", 16, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	best_combo.position = Vector2(12, 360)
	best_combo.size = Vector2(268, 24)
	best_combo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(best_combo)
	var badge := UiKit.make_label("", 17, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	badge.position = Vector2(12, 386)
	badge.size = Vector2(268, 46)
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(badge)
	if unlocked:
		var best_stars: int = int(entry.get("best_stars", 0))
		stars_row.text = UiKit.stars_text(best_stars)
		stars_row.add_theme_color_override("font_color", UiKit.GOLD if best_stars > 0 else Color("566090"))
		if int(entry.get("plays", 0)) > 0:
			best_acc.text = "최고 정확도 %.1f%%" % float(entry.get("best_accuracy", 0.0))
			best_combo.text = "최대 콤보 %d  ·  클리어 %d회  ·  도전 %d회" % [int(entry.get("best_combo", 0)), int(entry.get("clears", 0)), int(entry.get("plays", 0))]
		else:
			best_acc.text = "아직 도전 기록이 없어요"
			best_acc.add_theme_color_override("font_color", UiKit.MUTED)
		var badges: Array[String] = []
		if bool(entry.get("full_combo", false)):
			badges.append("풀콤보 달성!")
		if float(entry.get("best_accuracy_practice", 0.0)) > 0.0:
			badges.append("연습 최고 %.1f%%" % float(entry.get("best_accuracy_practice", 0.0)))
		var ch_entry: Dictionary = entry.get("challenge", {})
		if int(ch_entry.get("best_stars", 0)) > 0:
			badges.append("도전 %s %.1f%%" % [UiKit.stars_text(int(ch_entry.get("best_stars", 0))), float(ch_entry.get("best_accuracy", 0.0))])
		badge.text = "  ·  ".join(badges)
		if not badges.is_empty() and not bool(entry.get("full_combo", false)):
			badge.add_theme_color_override("font_color", Color("c9b4ff"))
		if _mode == "challenge" and not SaveGame.is_challenge_unlocked(sid):
			badge.text = "도전 모드 잠금 — 일반 ★1 이상 필요"
			badge.add_theme_color_override("font_color", Color("c9a98a"))
	else:
		stars_row.text = "잠금"
		stars_row.add_theme_font_size_override("font_size", 26)
		stars_row.add_theme_color_override("font_color", UiKit.LOCKED)
		best_acc.text = "아직 열리지 않았어요"
		best_acc.add_theme_color_override("font_color", UiKit.MUTED)
		badge.text = ""

	# 6) 잠금 안내 / 시작 버튼 모양
	if unlocked:
		var cta := PanelContainer.new()
		cta.position = Vector2(22, 442)
		cta.size = Vector2(248, 50)
		var cta_sb := UiKit.button_style(UiKit.GOLD, 14)
		cta.add_theme_stylebox_override("panel", cta_sb)
		cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(cta)
		var cta_text := "시작하기  →"
		if _mode == "challenge":
			cta_text = "도전 시작  →"
		elif _mode == "practice":
			cta_text = "연습 시작  →"
		var cta_lbl := UiKit.make_label(cta_text, 22, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
		cta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cta.add_child(cta_lbl)
	else:
		var lock_tex_path := "res://art/icons/lock.svg"
		if ResourceLoader.exists(lock_tex_path):
			var lock_icon := TextureRect.new()
			lock_icon.texture = load(lock_tex_path)
			lock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lock_icon.position = Vector2(122, 396)
			lock_icon.size = Vector2(44, 44)
			lock_icon.modulate = Color(1, 1, 1, 0.75)
			lock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.add_child(lock_icon)
		var req_id: String = str(song.get("requires", ""))
		var req_title := "앞 곡"
		if not req_id.is_empty():
			req_title = "「%s」" % str(_db.get_song(req_id).get("title", "앞 곡"))
		var lock_lbl := UiKit.make_label("%s\n별 1개 이상으로 클리어하면 열려요" % req_title, 16, UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		lock_lbl.position = Vector2(14, 446)
		lock_lbl.size = Vector2(264, 48)
		lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(lock_lbl)
	return card

func _on_card_hover(card: Button) -> void:
	if card.has_focus():
		return
	if has_node("/root/Feel"):
		Feel.sfx(&"button_hover", -14.0)

func _on_card_pressed(idx: int) -> void:
	if idx < 0 or idx >= _card_songs.size():
		return
	var song: Dictionary = _card_songs[idx]
	var sid: String = str(song["id"])
	if not SaveGame.is_unlocked(sid):
		if has_node("/root/Feel"):
			Feel.sfx(&"error", -6.0)
		var req_id: String = str(song.get("requires", ""))
		var req_title := "앞 곡"
		if not req_id.is_empty():
			req_title = "「%s」" % str(_db.get_song(req_id).get("title", "앞 곡"))
		_show_toast("%s — 별 1개 이상으로 클리어하면 열려요!" % req_title)
		if not SettingsData.reduced_motion and idx < _cards.size():
			var base_pos: Vector2 = _cards[idx].position
			var tw := create_tween()
			tw.tween_property(_cards[idx], "position", base_pos + Vector2(8, 0), 0.04)
			tw.tween_property(_cards[idx], "position", base_pos - Vector2(7, 0), 0.05)
			tw.tween_property(_cards[idx], "position", base_pos + Vector2(4, 0), 0.05)
			tw.tween_property(_cards[idx], "position", base_pos, 0.05)
		return
	if _mode == "challenge" and not SaveGame.is_challenge_unlocked(sid):
		if has_node("/root/Feel"):
			Feel.sfx(&"error", -6.0)
		_show_toast("「%s」을(를) 일반 모드에서 별 1개 이상으로 클리어하면 도전 모드가 열려요!" % str(song.get("title", "")))
		if not SettingsData.reduced_motion and idx < _cards.size():
			var base_pos2: Vector2 = _cards[idx].position
			var tw2 := create_tween()
			tw2.tween_property(_cards[idx], "position", base_pos2 + Vector2(8, 0), 0.04)
			tw2.tween_property(_cards[idx], "position", base_pos2 - Vector2(7, 0), 0.05)
			tw2.tween_property(_cards[idx], "position", base_pos2 + Vector2(4, 0), 0.05)
			tw2.tween_property(_cards[idx], "position", base_pos2, 0.05)
		return
	if has_node("/root/Feel"):
		Feel.sfx(&"button_click", -4.0)
	AppState.clear_custom()
	AppState.select_song(sid, _mode == "practice", false, _mode)
	Transition.change_scene(STAGE_SCENE, 0.36)

func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	_toast_timer = 2.6

func _focus_card(idx: int) -> void:
	if idx >= 0 and idx < _cards.size() and is_instance_valid(_cards[idx]):
		_cards[idx].grab_focus()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast.modulate.a = 0.0
	if not SettingsData.reduced_motion:
		_backdrop.clock_progress = 0.2 + fposmod(Time.get_ticks_msec() / 1000.0 / 180.0, 1.0) * 0.4

func _go_title() -> void:
	if has_node("/root/Transition"):
		Transition.change_scene(TITLE_SCENE, 0.3)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ESCAPE:
			if _credits_panel != null and _credits_panel.visible:
				return
			get_viewport().set_input_as_handled()
			_go_title()
		elif key == KEY_Q or key == KEY_BRACKETLEFT:
			get_viewport().set_input_as_handled()
			_select_chapter((_active_chapter - 1 + _chapters.size()) % _chapters.size(), "", false)
			if _active_chapter >= 0 and _active_chapter < _tab_buttons.size():
				_tab_buttons[_active_chapter].grab_focus()
		elif key == KEY_E or key == KEY_BRACKETRIGHT:
			get_viewport().set_input_as_handled()
			_select_chapter((_active_chapter + 1) % _chapters.size(), "", false)
			if _active_chapter >= 0 and _active_chapter < _tab_buttons.size():
				_tab_buttons[_active_chapter].grab_focus()

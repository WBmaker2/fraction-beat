extends Control
# 곡 선택 화면 — 4곡 카드(제목·격자·최고 별·잠금·연습 모드 토글).
# 1곡은 처음부터, 2·3·4곡은 앞 곡을 일반 모드에서 별 1개 이상으로 클리어하면 열린다.
# 연습 모드(0.75배속·모든 경계 고스트)는 별·해금·기록에 반영하지 않는다.

const TITLE_SCENE := "res://scenes/title.tscn"
const STAGE_SCENE := "res://scenes/stage.tscn"
const FRAME_W := 1280.0
const FRAME_H := 720.0
const SAMPLE_MEASURE := {"song-1": 2, "song-2": 3, "song-3": 0, "song-4": 5}

var _db: ChartDB
var _backdrop: Backdrop
var _frame: Control
var _cards: Array[Button] = []
var _card_songs: Array[Dictionary] = []
var _normal_btn: Button
var _practice_btn: Button
var _mode_note: Label
var _toast: Label
var _toast_timer: float = 0.0
var _practice_mode: bool = false
var _toast_tween: Tween
var _dore: Dore

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_db = ChartDB.load_from_file()
	_practice_mode = AppState.practice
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
	_focus_card(0)

func _build_ui() -> void:
	# --- 머리글 ---
	var back_btn := UiKit.make_button("← 타이틀", false, 19, Vector2(144, 46))
	back_btn.name = "BackButton"
	back_btn.position = Vector2(36, 22)
	back_btn.size = Vector2(144, 46)
	back_btn.pressed.connect(_go_title)
	_frame.add_child(back_btn)
	var title := UiKit.make_label("악보 선택", 42, UiKit.GOLD)
	title.position = Vector2(200, 20)
	title.size = Vector2(280, 54)
	_frame.add_child(title)
	var subtitle := UiKit.make_label("곡을 골라 별북을 두드려요!", 20, UiKit.SOFT_TEXT)
	subtitle.position = Vector2(430, 32)
	subtitle.size = Vector2(390, 30)
	_frame.add_child(subtitle)

	# --- 모드 토글 ---
	_normal_btn = UiKit.make_button("일반 모드", false, 19, Vector2(130, 46))
	_normal_btn.name = "NormalModeButton"
	_normal_btn.position = Vector2(846, 22)
	_normal_btn.size = Vector2(130, 46)
	_normal_btn.pressed.connect(_set_practice_mode.bind(false))
	_frame.add_child(_normal_btn)
	_practice_btn = UiKit.make_button("연습 모드 (가이드)", false, 19, Vector2(210, 46))
	_practice_btn.name = "PracticeModeButton"
	_practice_btn.position = Vector2(984, 22)
	_practice_btn.size = Vector2(210, 46)
	_practice_btn.pressed.connect(_set_practice_mode.bind(true))
	_frame.add_child(_practice_btn)
	_mode_note = UiKit.make_label("연습 모드: 0.75배속 · 모든 경계 고스트 표시 · 별·해금·기록에 반영되지 않아요", 19, Color("c9b4ff"), HORIZONTAL_ALIGNMENT_RIGHT)
	_mode_note.position = Vector2(360, 80)
	_mode_note.size = Vector2(880, 26)
	_frame.add_child(_mode_note)

	# --- 4곡 카드 ---
	var start_x := 38.0
	var card_w := 292.0
	var gap := 16.0
	var card_y := 116.0
	var card_h := 520.0
	for i in range(_db.songs.size()):
		var song: Dictionary = _db.songs[i]
		_card_songs.append(song)
		var card := _make_card(song, i)
		card.position = Vector2(start_x + float(i) * (card_w + gap), card_y)
		card.size = Vector2(card_w, card_h)
		_frame.add_child(card)
		_cards.append(card)
	# 좌우 포커스 순환
	for i in range(_cards.size()):
		var n: int = _cards.size()
		_cards[i].focus_neighbor_left = _cards[(i - 1 + n) % n].get_path()
		_cards[i].focus_neighbor_right = _cards[(i + 1) % n].get_path()
		_cards[i].focus_neighbor_top = _cards[i].get_path()
		_cards[i].focus_neighbor_bottom = _cards[i].get_path()

	# --- 아래 도움말·토스트 ---
	var hint := UiKit.make_label("Enter/클릭: 시작  ·  Esc: 타이틀  ·  잠긴 곡은 앞 곡을 별 1개 이상으로 클리어하면 열려요", 18, UiKit.MUTED)
	hint.position = Vector2(38, 668)
	hint.size = Vector2(1000, 26)
	_frame.add_child(hint)
	var updates_btn := UiKit.make_button("업데이트 내역", false, 17, Vector2(160, 42))
	updates_btn.name = "UpdatesButton"
	updates_btn.position = Vector2(1090, 660)
	updates_btn.size = Vector2(160, 42)
	updates_btn.pressed.connect(_on_updates_pressed)
	_frame.add_child(updates_btn)
	_toast = UiKit.make_label("", 21, Color("ffd0c2"), HORIZONTAL_ALIGNMENT_CENTER)
	_toast.position = Vector2(240, 86)
	_toast.size = Vector2(800, 28)
	_toast.modulate.a = 0.0
	_frame.add_child(_toast)

var _credits_panel: Control

func _on_updates_pressed() -> void:
	if _credits_panel == null:
		_credits_panel = load("res://scenes/credits.tscn").instantiate()
		add_child(_credits_panel)
	_credits_panel.open("updates")

func _mode_button_style(btn: Button, active: bool) -> void:
	UiKit.style_button(btn, active, 19)
	btn.add_theme_color_override("font_color", UiKit.INK if active else UiKit.CREAM)

func _set_practice_mode(value: bool) -> void:
	_practice_mode = value
	AppState.practice = value
	_refresh_mode_ui()
	if has_node("/root/Feel"):
		Feel.sfx(&"toggle_on" if value else &"toggle_off", -6.0)

func _refresh_mode_ui() -> void:
	_mode_button_style(_normal_btn, not _practice_mode)
	_mode_button_style(_practice_btn, _practice_mode)
	_mode_note.visible = _practice_mode

func _make_card(song: Dictionary, idx: int) -> Button:
	var sid: String = str(song["id"])
	var unlocked: bool = SaveGame.is_unlocked(sid)
	var entry: Dictionary = SaveGame.get_song(sid)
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
	inner.size = Vector2(292, 520)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inner)

	# 1) 곡 번호 + 추천/연습 배지
	var no_pill := PanelContainer.new()
	no_pill.position = Vector2(18, 16)
	no_pill.size = Vector2(84, 34)
	var pill_sb := UiKit.button_style(UiKit.GOLD if unlocked else UiKit.LOCKED, 12)
	pill_sb.content_margin_left = 8
	pill_sb.content_margin_right = 8
	pill_sb.content_margin_top = 2
	pill_sb.content_margin_bottom = 2
	no_pill.add_theme_stylebox_override("panel", pill_sb)
	no_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(no_pill)
	var no_lbl := UiKit.make_label("%d곡" % (idx + 1), 19, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
	no_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	no_pill.add_child(no_lbl)
	if idx == 0:
		var rec := UiKit.make_label("추천 시작", 16, UiKit.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
		rec.position = Vector2(150, 20)
		rec.size = Vector2(124, 24)
		rec.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(rec)

	# 2) 제목·부제
	var title := UiKit.make_label(str(song.get("title", "")), 32, UiKit.GOLD if unlocked else UiKit.LOCKED, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(10, 58)
	title.size = Vector2(272, 44)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(title)
	var sub := UiKit.make_label(str(song.get("subtitle", "")), 18, UiKit.SOFT_TEXT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(14, 102)
	sub.size = Vector2(264, 26)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sub)

	# 3) 격자·개념
	var grid_txt := UiKit.make_label(str(song.get("grid_text", "")), 19, UiKit.MINT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	grid_txt.position = Vector2(12, 136)
	grid_txt.size = Vector2(268, 26)
	grid_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(grid_txt)
	var concept := UiKit.make_label(str(song.get("concept", "")), 17, UiKit.SOFT_TEXT if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	concept.position = Vector2(12, 164)
	concept.size = Vector2(268, 24)
	concept.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(concept)

	# 4) 대표 악보 미리보기
	var mini := PanelContainer.new()
	mini.position = Vector2(16, 198)
	mini.size = Vector2(260, 86)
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
	rv.custom_minimum_size = Vector2(244, 48)
	mini_box.add_child(rv)
	var sample_idx: int = int(SAMPLE_MEASURE.get(sid, 0))
	var measures: Array = song.get("measures", [])
	if sample_idx >= measures.size():
		sample_idx = 0
	if not measures.is_empty():
		var recipe: Array = (measures[sample_idx] as Dictionary).get("recipe", [])
		var info := JudgeRules.boundaries(recipe, int(song.get("grid_n", 4)))
		var solved: Array = info.get("solved", []) if bool(info.get("ok", false)) else []
		var blank_index: int = int(info.get("blank_index", -1)) if bool(info.get("ok", false)) else -1
		rv.show_measure({"recipe": recipe, "solved": solved, "blank_index": blank_index, "blank_answer_label": ""}, {"font_size": 20, "compact": true, "reveal_blank": false})
		rv.modulate.a = 1.0 if unlocked else 0.45

	# 5) 기록
	var stars_row := UiKit.make_label("", 40, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	stars_row.position = Vector2(10, 296)
	stars_row.size = Vector2(272, 46)
	stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(stars_row)
	var best_acc := UiKit.make_label("", 20, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	best_acc.position = Vector2(12, 346)
	best_acc.size = Vector2(268, 28)
	best_acc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(best_acc)
	var best_combo := UiKit.make_label("", 17, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	best_combo.position = Vector2(12, 376)
	best_combo.size = Vector2(268, 24)
	best_combo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(best_combo)
	var badge := UiKit.make_label("", 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	badge.position = Vector2(12, 404)
	badge.size = Vector2(268, 26)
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
		badge.text = "  ·  ".join(badges)
		if float(entry.get("best_accuracy_practice", 0.0)) > 0.0 and not bool(entry.get("full_combo", false)):
			badge.add_theme_color_override("font_color", Color("c9b4ff"))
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
		cta.position = Vector2(22, 448)
		cta.size = Vector2(248, 52)
		var cta_sb := UiKit.button_style(UiKit.GOLD, 14)
		cta.add_theme_stylebox_override("panel", cta_sb)
		cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(cta)
		var cta_lbl := UiKit.make_label("시작하기  →", 22, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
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
			lock_icon.position = Vector2(122, 410)
			lock_icon.size = Vector2(48, 48)
			lock_icon.modulate = Color(1, 1, 1, 0.75)
			lock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.add_child(lock_icon)
		var req_id: String = str(song.get("requires", ""))
		var req_title := "앞 곡"
		if not req_id.is_empty():
			req_title = "「%s」" % str(_db.get_song(req_id).get("title", "앞 곡"))
		var lock_lbl := UiKit.make_label("%s\n별 1개 이상으로 클리어하면 열려요" % req_title, 16, UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		lock_lbl.position = Vector2(14, 468)
		lock_lbl.size = Vector2(264, 44)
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
		if not SettingsData.reduced_motion:
			var base_pos: Vector2 = _cards[idx].position
			var tw := create_tween()
			tw.tween_property(_cards[idx], "position", base_pos + Vector2(8, 0), 0.04)
			tw.tween_property(_cards[idx], "position", base_pos - Vector2(7, 0), 0.05)
			tw.tween_property(_cards[idx], "position", base_pos + Vector2(4, 0), 0.05)
			tw.tween_property(_cards[idx], "position", base_pos, 0.05)
		return
	if has_node("/root/Feel"):
		Feel.sfx(&"button_click", -4.0)
	AppState.select_song(sid, _practice_mode, false)
	Transition.change_scene(STAGE_SCENE, 0.36)

func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	_toast_timer = 2.6

func _focus_card(idx: int) -> void:
	if idx >= 0 and idx < _cards.size():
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
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		if _credits_panel != null and _credits_panel.visible:
			return
		get_viewport().set_input_as_handled()
		_go_title()

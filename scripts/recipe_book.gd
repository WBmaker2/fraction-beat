class_name RecipeBook
extends Control
# 마디 도감 오버레이 — 12곡(192마디)의 모든 마디 악보를 발견/미발견 카드로 보여 준다.
# 일반 모드에서 "한 마디 완성"한 마디가 등록되며(연습 모드 미등록), 완벽한 마디는 배지가 붙는다.

signal closed

var _panel: PanelContainer
var _progress_label: Label
var _scroll: ScrollContainer
var _list_box: VBoxContainer
var _close_btn: Button
var _db: ChartDB
var _built: bool = false

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_db = ChartDB.load_from_file()
	_build()

func _build() -> void:
	if _built:
		return
	_built = true
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.13, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.name = "RecipeBookCard"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -570.0
	_panel.offset_right = 570.0
	_panel.offset_top = -340.0
	_panel.offset_bottom = 340.0
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 24, 22))
	add_child(_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_panel.add_child(outer)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	outer.add_child(head)
	var title := UiKit.make_label("마디 도감", 34, UiKit.GOLD)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_progress_label = UiKit.make_label("", 22, UiKit.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	_progress_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_progress_label)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.custom_minimum_size = Vector2(1060, 0)
	_list_box.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list_box)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	outer.add_child(bottom)
	_close_btn = UiKit.make_button("닫기", true, 20, Vector2(180, 48))
	_close_btn.name = "CloseButton"
	_close_btn.pressed.connect(_close)
	bottom.add_child(_close_btn)
	UiKit.add_pulse(_close_btn)

func open() -> void:
	if not _built:
		_build()
	visible = true
	_refresh()
	SettingsData.apply_text_scale(self)
	_close_btn.grab_focus.call_deferred()

func _refresh() -> void:
	for child in _list_box.get_children():
		_list_box.remove_child(child)
		child.queue_free()
	var total: int = _db.total_measures()
	var found: int = 0
	for song in _db.songs:
		var sid: String = str(song["id"])
		var measures: Array = song["measures"]
		var song_found := 0
		for m in range(measures.size()):
			if SaveGame.is_mastered(sid, m):
				song_found += 1
		found += song_found
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 12)
		_list_box.add_child(header)
		var s_lbl := UiKit.make_label("%s  ·  %s" % [str(song.get("title", "")), str(song.get("grid_text", ""))], 25, UiKit.GOLD)
		header.add_child(s_lbl)
		var s_sp := Control.new()
		s_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(s_sp)
		var c_lbl := UiKit.make_label("%d/%d 마디" % [song_found, measures.size()], 20, UiKit.MINT if song_found == measures.size() else UiKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		c_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(c_lbl)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		_list_box.add_child(grid)
		for m in range(measures.size()):
			grid.add_child(_make_measure_card(song, m, measures[m] as Dictionary))
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 6)
		_list_box.add_child(gap)
	_progress_label.text = "발견 %d / %d 마디" % [found, total]
	SettingsData.apply_text_scale(_list_box)

func _make_measure_card(song: Dictionary, m: int, measure: Dictionary) -> PanelContainer:
	var sid: String = str(song["id"])
	var mastered: bool = SaveGame.is_mastered(sid, m)
	var perfect: bool = SaveGame.is_perfect_measure_mastered(sid, m)
	var grid_n: int = int(song.get("grid_n", 4))
	var recipe: Array = measure.get("recipe", [])
	var solved_info := JudgeRules.boundaries(recipe, grid_n)
	var solved: Array = solved_info.get("solved", []) if bool(solved_info.get("ok", false)) else []
	var blank_index: int = int(solved_info.get("blank_index", -1)) if bool(solved_info.get("ok", false)) else -1
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(256, 104)
	var bg: Color = Color("2a3057") if mastered else Color("1b1f3d")
	var border: Color = UiKit.GOLD if perfect else (UiKit.MINT.darkened(0.2) if mastered else Color("343a68"))
	var sb := UiKit.panel_style(bg, border, 2, 14)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var num_lbl := UiKit.make_label("%d마디" % (m + 1), 16, UiKit.SOFT_TEXT if mastered else UiKit.MUTED)
	head.add_child(num_lbl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	if mastered:
		var badge_text := "완벽한 마디" if perfect else "완성"
		var badge := UiKit.make_label(badge_text, 15, UiKit.GOLD if perfect else UiKit.MINT)
		head.add_child(badge)
		var rv := RecipeView.new()
		rv.custom_minimum_size = Vector2(236, 46)
		rv.font_size = 17
		rv.compact = true
		box.add_child(rv)
		rv.show_measure({
			"recipe": recipe, "solved": solved, "blank_index": blank_index,
			"blank_answer_label": Frac.label(int((solved[blank_index] as Array)[0]), int((solved[blank_index] as Array)[1])) if blank_index >= 0 and blank_index < solved.size() else "",
			"complete": true,
		}, {"font_size": 17, "compact": true, "reveal_blank": true})
		if blank_index >= 0 and blank_index < solved.size():
			var ans: Array = solved[blank_index]
			var ans_lbl := UiKit.make_label("? = %s" % Frac.label(int(ans[0]), int(ans[1])), 16, Color("c9b4ff"))
			box.add_child(ans_lbl)
	else:
		var q := UiKit.make_label("?  아직 발견하지 못했어요", 17, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		q.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(q)
		var hint := UiKit.make_label("일반 모드에서 한 마디를 완성하면 열려요", 13, Color("6f76a0"), HORIZONTAL_ALIGNMENT_CENTER)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(hint)
	return card

func _close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_close()

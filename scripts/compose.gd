extends Control
# scripts/compose.gd — 악보 공방: 분수 조각을 더해 마디(1)를 직접 만들고 연주·저장·코드 공유하는 화면
# 왼쪽: 격자 선택 → 실시간 수직선 → 지금 마디 → 조각 팔레트 → 빈칸 ?·지우기·마디 추가
# 오른쪽: 제목·반주 선택·만든 마디 목록·연주하기·저장하기·코드 복사 / 보관함 오버레이(가져오기·연주·편집·삭제)
# 연주는 연습 성격(mode "practice")이라 캠페인 별·해금·도감 기록을 건드리지 않는다.

const TITLE_SCENE := "res://scenes/title.tscn"
const STAGE_SCENE := "res://scenes/stage.tscn"
const FRAME_W := 1280.0
const FRAME_H := 720.0
const PURPLE := Color("c9b4ff")
const DANGER_TEXT := Color("ff9a8a")

var _model: ComposeModel
var _custom_db: CustomChartDB
var _backdrop: Backdrop
var _frame: Control
var _ruler: ComposeRuler
var _current_row: HBoxContainer
var _status_label: Label
var _palette_grid: GridContainer
var _piece_buttons: Array[Button] = []
var _grid_buttons: Array[Dictionary] = []
var _loop_buttons: Array[Dictionary] = []
var _blank_btn: Button
var _undo_btn: Button
var _clear_btn: Button
var _commit_btn: Button
var _measures_status: Label
var _title_edit: LineEdit
var _grid_badge: Label
var _measures_heading: Label
var _measures_list: VBoxContainer
var _measures_scroll: ScrollContainer
var _play_btn: Button
var _save_btn: Button
var _copy_code_btn: Button
var _toast_label: Label
var _lib_btn: Button
var _chart_id: String = ""
var _loop_id: String = "march"
# 보관함 오버레이
var _lib_layer: Control
var _lib_list: VBoxContainer
var _lib_count_label: Label
var _lib_code_edit: LineEdit
var _lib_status: Label
var _lib_close_btn: Button
var _lib_import_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_model = ComposeModel.new(4)
	_custom_db = CustomChartDB.new()
	_custom_db.load_charts()
	_backdrop = Backdrop.new()
	_backdrop.name = "Backdrop"
	_backdrop.variant = "title"
	_backdrop.tower_x_ratio = 0.94
	_backdrop.floor_y_ratio = 0.9
	_backdrop.tower_glow = 0.7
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
	_build_library()
	SettingsData.apply_text_scale(self)
	if has_node("/root/Feel"):
		Feel.wire_buttons(_frame)
	# 무대에서 연주하고 돌아오면 그 악보를 다시 연다
	var reopen := AppState.compose_reopen_id
	AppState.compose_reopen_id = ""
	if not reopen.is_empty():
		var ch := _custom_db.get_chart(reopen)
		if not ch.is_empty():
			_load_chart_into_editor(ch, false)
	_refresh_all()
	_update_library_button()
	_set_status("조각을 눌러 첫 마디를 채워 보세요! 남은 양이 0이 되면 마디가 완성돼요.", UiKit.SOFT_TEXT)

# ============================================================
# UI 구성
# ============================================================

func _make_panel(pos: Vector2, sz: Vector2, border: Color) -> Control:
	var p := PanelContainer.new()
	p.position = pos
	p.size = sz
	var sb := UiKit.panel_style(Color(0.13, 0.15, 0.32, 0.96), border, 2, 22, 16)
	p.add_theme_stylebox_override("panel", sb)
	_frame.add_child(p)
	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	inner.custom_minimum_size = Vector2(sz.x - 32.0, sz.y - 32.0)
	p.add_child(inner)
	return inner

func _place(node: Control, pos: Vector2, sz: Vector2) -> void:
	node.position = pos
	node.size = sz
	node.custom_minimum_size = sz

func _build_ui() -> void:
	# --- 머리글 ---
	var back_btn := UiKit.make_button("← 타이틀", false, 19, Vector2(144, 46))
	back_btn.name = "BackButton"
	_place(back_btn, Vector2(36, 12), Vector2(144, 46))
	back_btn.pressed.connect(_on_back_pressed)
	_frame.add_child(back_btn)
	var title := UiKit.make_label("악보 공방", 40, UiKit.GOLD)
	title.position = Vector2(198, 8)
	title.size = Vector2(240, 52)
	_frame.add_child(title)
	var sub := UiKit.make_label("분수 조각을 더해 마디(1)를 직접 만들고 연주해 봐!", 19, UiKit.SOFT_TEXT)
	sub.position = Vector2(420, 22)
	sub.size = Vector2(520, 28)
	_frame.add_child(sub)
	_lib_btn = UiKit.make_button("보관함 (0)", false, 19, Vector2(168, 46))
	_lib_btn.name = "LibraryButton"
	_place(_lib_btn, Vector2(1076, 12), Vector2(168, 46))
	_lib_btn.pressed.connect(_open_library)
	_frame.add_child(_lib_btn)

	_build_left_panel()
	_build_right_panel()

func _build_left_panel() -> void:
	var box := _make_panel(Vector2(30, 72), Vector2(700, 628), UiKit.GOLD)
	# 격자 선택
	var g_lbl := UiKit.make_label("격자", 18, UiKit.MINT)
	g_lbl.position = Vector2(0, 2)
	g_lbl.size = Vector2(46, 34)
	box.add_child(g_lbl)
	for i in range(ComposeModel.GRID_OPTIONS.size()):
		var g: int = ComposeModel.GRID_OPTIONS[i]
		var b := UiKit.make_button("%d칸" % g, false, 17, Vector2(62, 36))
		b.name = "GridButton_%d" % g
		_place(b, Vector2(50.0 + float(i) * 68.0, 0), Vector2(62, 36))
		b.pressed.connect(_on_grid_selected.bind(g))
		box.add_child(b)
		_grid_buttons.append({"grid": g, "btn": b})
	var lock_hint := UiKit.make_label("마디를 만들면 격자가 잠겨요", 13, UiKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	lock_hint.position = Vector2(450, 8)
	lock_hint.size = Vector2(218, 22)
	box.add_child(lock_hint)
	# 실시간 수직선
	_ruler = ComposeRuler.new()
	_ruler.name = "ComposeRuler"
	_ruler.position = Vector2(0, 42)
	_ruler.size = Vector2(668, 140)
	box.add_child(_ruler)
	# 지금 마디
	var cur_lbl := UiKit.make_label("지금 마디", 19, UiKit.MINT)
	cur_lbl.position = Vector2(0, 190)
	cur_lbl.size = Vector2(92, 30)
	box.add_child(cur_lbl)
	_current_row = HBoxContainer.new()
	_current_row.name = "CurrentRow"
	_current_row.position = Vector2(98, 180)
	_current_row.size = Vector2(570, 64)
	_current_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_current_row.add_theme_constant_override("separation", 8)
	box.add_child(_current_row)
	# 상태 문구
	_status_label = UiKit.make_label("", 17, UiKit.SOFT_TEXT)
	_status_label.name = "StatusLabel"
	_status_label.position = Vector2(0, 250)
	_status_label.size = Vector2(668, 28)
	_status_label.clip_text = true
	box.add_child(_status_label)
	# 팔레트
	var pal_lbl := UiKit.make_label("조각 팔레트", 18, UiKit.GOLD)
	pal_lbl.position = Vector2(0, 286)
	pal_lbl.size = Vector2(160, 26)
	box.add_child(pal_lbl)
	var pal_hint := UiKit.make_label("남은 양보다 큰 조각은 고를 수 없어요", 14, UiKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	pal_hint.position = Vector2(330, 290)
	pal_hint.size = Vector2(338, 22)
	box.add_child(pal_hint)
	_palette_grid = GridContainer.new()
	_palette_grid.name = "Palette"
	_palette_grid.columns = 6
	_palette_grid.position = Vector2(0, 316)
	_palette_grid.size = Vector2(668, 160)
	_palette_grid.add_theme_constant_override("h_separation", 10)
	_palette_grid.add_theme_constant_override("v_separation", 8)
	box.add_child(_palette_grid)
	# 동작 버튼
	_blank_btn = UiKit.make_button("빈칸 ? 놓기", false, 18, Vector2(150, 46))
	_blank_btn.name = "BlankButton"
	_place(_blank_btn, Vector2(0, 490), Vector2(150, 46))
	_blank_btn.pressed.connect(_on_blank_pressed)
	box.add_child(_blank_btn)
	_undo_btn = UiKit.make_button("조각 지우기", false, 18, Vector2(140, 46))
	_undo_btn.name = "UndoButton"
	_place(_undo_btn, Vector2(158, 490), Vector2(140, 46))
	_undo_btn.pressed.connect(_on_undo_pressed)
	box.add_child(_undo_btn)
	_clear_btn = UiKit.make_button("비우기", false, 18, Vector2(96, 46))
	_clear_btn.name = "ClearButton"
	_place(_clear_btn, Vector2(306, 490), Vector2(96, 46))
	_clear_btn.pressed.connect(_on_clear_pressed)
	box.add_child(_clear_btn)
	_commit_btn = UiKit.make_button("마디 추가  →", true, 21, Vector2(252, 50))
	_commit_btn.name = "CommitButton"
	_place(_commit_btn, Vector2(416, 488), Vector2(252, 50))
	_commit_btn.pressed.connect(_on_commit_pressed)
	box.add_child(_commit_btn)
	UiKit.add_pulse(_commit_btn)
	# 만든 마디 요약 + 팁
	_measures_status = UiKit.make_label("", 17, UiKit.SOFT_TEXT)
	_measures_status.name = "MeasuresStatus"
	_measures_status.position = Vector2(0, 546)
	_measures_status.size = Vector2(668, 26)
	box.add_child(_measures_status)
	var tip := UiKit.make_label("Tip: 빈칸 ?을 놓으면 남은 양이 ?의 답이 돼요. 완성한 마디는 오른쪽 목록에서 지울 수 있어요.", 14, UiKit.MUTED)
	tip.position = Vector2(0, 574)
	tip.size = Vector2(668, 20)
	box.add_child(tip)

func _build_right_panel() -> void:
	var box := _make_panel(Vector2(744, 72), Vector2(506, 628), UiKit.MINT)
	var head := UiKit.make_label("내 악보", 24, UiKit.GOLD)
	head.position = Vector2(0, 0)
	head.size = Vector2(180, 34)
	box.add_child(head)
	_grid_badge = UiKit.make_label("", 17, UiKit.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	_grid_badge.name = "GridBadge"
	_grid_badge.position = Vector2(200, 4)
	_grid_badge.size = Vector2(274, 28)
	box.add_child(_grid_badge)
	# 제목
	var t_lbl := UiKit.make_label("제목", 18, UiKit.MINT)
	t_lbl.position = Vector2(0, 46)
	t_lbl.size = Vector2(48, 40)
	box.add_child(t_lbl)
	_title_edit = LineEdit.new()
	_title_edit.name = "TitleEdit"
	_title_edit.text = ComposeModel.DEFAULT_TITLE
	_title_edit.placeholder_text = "악보 제목 (최대 30자)"
	_title_edit.max_length = CustomChartDB.MAX_TITLE_LEN
	_title_edit.add_theme_font_size_override("font_size", 19)
	_title_edit.add_theme_color_override("font_color", UiKit.CREAM)
	_title_edit.add_theme_color_override("font_placeholder_color", UiKit.MUTED)
	_title_edit.add_theme_color_override("caret_color", UiKit.GOLD)
	_title_edit.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.08, 0.10, 0.22, 0.92), Color("3f467a"), 1, 10, 8))
	_title_edit.add_theme_stylebox_override("focus", UiKit.panel_style(Color(0.09, 0.11, 0.25, 0.98), UiKit.GOLD, 2, 10, 8))
	_place(_title_edit, Vector2(54, 44), Vector2(420, 42))
	box.add_child(_title_edit)
	# 반주 선택
	var l_lbl := UiKit.make_label("반주", 18, UiKit.MINT)
	l_lbl.position = Vector2(0, 98)
	l_lbl.size = Vector2(48, 36)
	box.add_child(l_lbl)
	for i in range(CustomChartDB.LOOPS.size()):
		var lp: Dictionary = CustomChartDB.LOOPS[i]
		var b := UiKit.make_button(str(lp["title"]), false, 17, Vector2(98, 38))
		b.name = "LoopButton_%s" % str(lp["id"])
		_place(b, Vector2(54.0 + float(i) * 106.0, 96), Vector2(98, 38))
		b.pressed.connect(_on_loop_selected.bind(str(lp["id"])))
		box.add_child(b)
		_loop_buttons.append({"id": str(lp["id"]), "btn": b})
	# 만든 마디 목록
	_measures_heading = UiKit.make_label("만든 마디 (0 / 8)", 19, UiKit.MINT)
	_measures_heading.position = Vector2(0, 148)
	_measures_heading.size = Vector2(474, 28)
	box.add_child(_measures_heading)
	_measures_scroll = ScrollContainer.new()
	_measures_scroll.name = "MeasuresScroll"
	_measures_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(_measures_scroll, Vector2(0, 180), Vector2(474, 286))
	box.add_child(_measures_scroll)
	_measures_list = VBoxContainer.new()
	_measures_list.name = "MeasuresList"
	_measures_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_measures_list.custom_minimum_size = Vector2(456, 0)
	_measures_list.add_theme_constant_override("separation", 6)
	_measures_scroll.add_child(_measures_list)
	# 아래 버튼
	_play_btn = UiKit.make_button("연주하기  →", true, 23, Vector2(224, 58))
	_play_btn.name = "PlayButton"
	_place(_play_btn, Vector2(0, 478), Vector2(224, 58))
	_play_btn.pressed.connect(_on_play_pressed)
	box.add_child(_play_btn)
	UiKit.add_pulse(_play_btn)
	_save_btn = UiKit.make_button("저장하기", false, 18, Vector2(116, 58))
	_save_btn.name = "SaveButton"
	_place(_save_btn, Vector2(232, 478), Vector2(116, 58))
	_save_btn.pressed.connect(_on_save_pressed)
	box.add_child(_save_btn)
	_copy_code_btn = UiKit.make_button("코드 복사", false, 18, Vector2(118, 58))
	_copy_code_btn.name = "CopyCodeButton"
	_place(_copy_code_btn, Vector2(356, 478), Vector2(118, 58))
	_copy_code_btn.pressed.connect(_on_copy_code_pressed)
	box.add_child(_copy_code_btn)
	_toast_label = UiKit.make_label("", 16, UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_label.name = "ToastLabel"
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.position = Vector2(0, 542)
	_toast_label.size = Vector2(474, 50)
	box.add_child(_toast_label)

func _build_library() -> void:
	_lib_layer = Control.new()
	_lib_layer.name = "LibraryOverlay"
	_lib_layer.visible = false
	_lib_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_lib_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lib_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_lib_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.13, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_lib_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "LibraryCard"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -490.0
	panel.offset_right = 490.0
	panel.offset_top = -312.0
	panel.offset_bottom = 312.0
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 24, 22))
	_lib_layer.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	outer.add_child(head)
	var title := UiKit.make_label("보관함", 34, UiKit.GOLD)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_lib_count_label = UiKit.make_label("", 20, UiKit.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	_lib_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_lib_count_label)
	# 코드로 가져오기
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 10)
	outer.add_child(code_row)
	_lib_code_edit = LineEdit.new()
	_lib_code_edit.name = "CodeEdit"
	_lib_code_edit.placeholder_text = "친구에게 받은 악보 코드(FB1-…)를 붙여넣어 보세요"
	_lib_code_edit.add_theme_font_size_override("font_size", 18)
	_lib_code_edit.add_theme_color_override("font_color", UiKit.CREAM)
	_lib_code_edit.add_theme_color_override("font_placeholder_color", UiKit.MUTED)
	_lib_code_edit.add_theme_color_override("caret_color", UiKit.GOLD)
	_lib_code_edit.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.08, 0.10, 0.22, 0.92), Color("3f467a"), 1, 10, 8))
	_lib_code_edit.add_theme_stylebox_override("focus", UiKit.panel_style(Color(0.09, 0.11, 0.25, 0.98), UiKit.GOLD, 2, 10, 8))
	_lib_code_edit.custom_minimum_size = Vector2(0, 44)
	_lib_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(_lib_code_edit)
	_lib_import_btn = UiKit.make_button("코드로 가져오기", false, 18, Vector2(180, 44))
	_lib_import_btn.name = "ImportButton"
	_lib_import_btn.pressed.connect(_on_import_code)
	code_row.add_child(_lib_import_btn)
	_lib_status = UiKit.make_label("", 17, UiKit.SOFT_TEXT)
	_lib_status.name = "LibraryStatus"
	_lib_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lib_status.custom_minimum_size = Vector2(900, 24)
	outer.add_child(_lib_status)
	var scroll := ScrollContainer.new()
	scroll.name = "LibraryScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_lib_list = VBoxContainer.new()
	_lib_list.name = "LibraryList"
	_lib_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lib_list.custom_minimum_size = Vector2(900, 0)
	_lib_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_lib_list)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	outer.add_child(bottom)
	_lib_close_btn = UiKit.make_button("닫기", true, 20, Vector2(180, 48))
	_lib_close_btn.name = "CloseButton"
	_lib_close_btn.pressed.connect(_close_library)
	bottom.add_child(_lib_close_btn)
	UiKit.add_pulse(_lib_close_btn)

# ============================================================
# 갱신
# ============================================================

func _style_toggle(btn: Button, active: bool, font_size: int) -> void:
	UiKit.style_button(btn, active, font_size)
	btn.add_theme_color_override("font_color", UiKit.INK if active else UiKit.CREAM)

func _refresh_all() -> void:
	_refresh_toggles()
	_ruler.configure(_model.grid_n)
	_ruler.set_state(_model.current, _model.is_current_complete())
	_refresh_current_row()
	_refresh_palette()
	_refresh_actions()
	_refresh_measures_side()
	SettingsData.apply_text_scale(_frame)

func _refresh_toggles() -> void:
	for gb in _grid_buttons:
		_style_toggle(gb["btn"] as Button, int(gb["grid"]) == _model.grid_n, 17)
	for lb in _loop_buttons:
		_style_toggle(lb["btn"] as Button, str(lb["id"]) == _loop_id, 17)

func _refresh_current_row() -> void:
	for c in _current_row.get_children():
		_current_row.remove_child(c)
		c.queue_free()
	var hc: bool = SettingsData.high_contrast
	if _model.current.is_empty():
		var hint := UiKit.make_label("조각을 눌러 마디를 채워 보세요 (마디 = 1)", 19, UiKit.MUTED)
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_current_row.add_child(hint)
		return
	for i in range(_model.current.size()):
		var entry: Variant = _model.current[i]
		if i > 0:
			var plus := UiKit.make_label("+", 20, UiKit.SOFT_TEXT)
			plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_current_row.add_child(plus)
		if entry == null:
			var q := UiKit.make_label("?", 34, PURPLE)
			q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_current_row.add_child(q)
		else:
			var num := int((entry as Array)[0])
			var den := int((entry as Array)[1])
			var fv := FracView.new()
			fv.font_size = 24
			fv.color = UiKit.piece_color(num, den, hc).lightened(0.2)
			fv.set_fraction(num, den)
			fv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_current_row.add_child(fv)
	if _model.has_blank():
		# 빈칸이 있으면 ?의 답은 1 − (알려진 합)이다
		var known := _model.known_sum()
		var blank_ans := Frac.sub_f(Frac.one(), known)
		var eq := UiKit.make_label("→  ? = %s" % Frac.text_f(blank_ans), 22, PURPLE)
		eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_current_row.add_child(eq)
	elif _model.is_current_complete():
		var eq2 := UiKit.make_label("= 1  완성!", 22, UiKit.GOLD)
		eq2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_current_row.add_child(eq2)
	else:
		var rem_lbl := UiKit.make_label("남은 양", 17, UiKit.MUTED)
		rem_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_current_row.add_child(rem_lbl)
		var rem := _model.remaining()
		var rv := FracView.new()
		rv.font_size = 24
		rv.color = UiKit.GOLD
		rv.set_fraction(int(rem["num"]), int(rem["den"]))
		rv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_current_row.add_child(rv)

func _make_piece_button(num: int, den: int) -> Button:
	var btn := Button.new()
	btn.name = "PieceButton_%d_%d" % [num, den]
	btn.custom_minimum_size = Vector2(102, 46)
	btn.focus_mode = Control.FOCUS_ALL
	UiKit.style_button(btn, false, 18)
	btn.pressed.connect(_on_piece_pressed.bind(num, den))
	var fv := FracView.new()
	fv.font_size = 20
	fv.color = UiKit.piece_color(num, den, false).lightened(0.25)
	fv.set_fraction(num, den)
	var fsz: Vector2 = fv.custom_minimum_size
	fv.position = Vector2(51.0 - fsz.x * 0.5, 23.0 - fsz.y * 0.5)
	btn.add_child(fv)
	return btn

func _refresh_palette() -> void:
	for c in _palette_grid.get_children():
		_palette_grid.remove_child(c)
		c.queue_free()
	_piece_buttons = []
	var rem := _model.remaining()
	var can_place: bool = (not _model.is_current_complete()) and _model.current.size() < ComposeModel.MAX_PIECES
	for pair in ComposeModel.palette_for(_model.grid_n):
		var num := int(pair[0])
		var den := int(pair[1])
		var btn := _make_piece_button(num, den)
		btn.disabled = (not can_place) or Frac.cmp_f(Frac.from_array(pair), rem) > 0
		_palette_grid.add_child(btn)
		_piece_buttons.append(btn)

func _export_ready() -> bool:
	return not _model.measures.is_empty() or _model.is_current_complete()

func _refresh_actions() -> void:
	_blank_btn.disabled = not _model.can_add_blank()
	_undo_btn.disabled = _model.current.is_empty()
	_clear_btn.disabled = _model.current.is_empty()
	_commit_btn.disabled = (not _model.is_current_complete()) or _model.measures.size() >= ComposeModel.MAX_MEASURES
	var ready := _export_ready()
	_play_btn.disabled = not ready
	_save_btn.disabled = not ready
	_copy_code_btn.disabled = not ready
	_grid_badge.text = "%d칸 · %d마디" % [_model.grid_n, _model.measures.size()]
	_measures_heading.text = "만든 마디 (%d / %d)" % [_model.measures.size(), ComposeModel.MAX_MEASURES]
	var extra := " · 남은 양을 조각으로 채워 보세요"
	if _model.measures.size() >= ComposeModel.MAX_MEASURES:
		extra = " · 가득 찼어요! 이제 연주하거나 저장해 보세요"
	elif _model.is_current_complete():
		extra = " · '마디 추가'를 눌러 목록에 넣어요"
	elif not _model.current.is_empty():
		extra = " · 남은 양 %s" % Frac.text_f(_model.remaining())
	_measures_status.text = "만든 마디 %d / %d%s" % [_model.measures.size(), ComposeModel.MAX_MEASURES, extra]

func _refresh_measures_side() -> void:
	for c in _measures_list.get_children():
		_measures_list.remove_child(c)
		c.queue_free()
	if _model.measures.is_empty():
		var empty := UiKit.make_label("아직 만든 마디가 없어요.\n왼쪽에서 조각을 눌러 첫 마디를 완성해 보세요!", 18, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(456, 110)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_measures_list.add_child(empty)
		return
	for i in range(_model.measures.size()):
		var m: Dictionary = _model.measures[i]
		var row := PanelContainer.new()
		row.name = "MeasureRow%d" % i
		row.custom_minimum_size = Vector2(456, 44)
		var sb := UiKit.panel_style(Color(0.08, 0.10, 0.22, 0.72), Color("3f467a"), 1, 12, 6)
		sb.content_margin_left = 10
		sb.content_margin_right = 8
		row.add_theme_stylebox_override("panel", sb)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)
		var no := UiKit.make_label("%d마디" % (i + 1), 15, UiKit.MUTED)
		no.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		no.custom_minimum_size = Vector2(48, 0)
		hb.add_child(no)
		var txt := UiKit.make_label(ComposeModel.measure_text(m, _model.grid_n), 16, UiKit.CREAM)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		txt.clip_text = true
		txt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hb.add_child(txt)
		var del := UiKit.make_button("삭제", false, 14, Vector2(52, 32))
		del.name = "MeasureDelete%d" % i
		del.pressed.connect(_on_measure_removed.bind(i))
		del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(del)
		_measures_list.add_child(row)

func _update_library_button() -> void:
	if _lib_btn != null:
		_lib_btn.text = "보관함 (%d)" % _custom_db.charts.size()

func _set_status(text: String, col: Color) -> void:
	if _status_label == null:
		return
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", col)

func _set_toast(text: String, col: Color) -> void:
	if _toast_label == null:
		return
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", col)

func _sfx(sound: StringName, db: float) -> void:
	if has_node("/root/Feel"):
		Feel.sfx(sound, db)

func _click_sfx() -> void:
	_sfx(&"button_click", -6.0)

# ============================================================
# 편집 동작
# ============================================================

func _on_grid_selected(grid_n: int) -> void:
	if grid_n == _model.grid_n:
		return
	if not _model.can_change_grid():
		_set_status("격자를 바꾸려면 먼저 만든 마디와 지금 마디를 모두 지워 주세요.", DANGER_TEXT)
		_sfx(&"error", -6.0)
		return
	_model.set_grid(grid_n)
	_click_sfx()
	_set_status("%d칸 격자로 시작해요! 이 격자에 맞는 조각이 아래에 나와요." % grid_n, UiKit.MINT)
	_refresh_all()

func _on_loop_selected(loop_id: String) -> void:
	_loop_id = loop_id
	_click_sfx()
	_set_toast("반주를 '%s'(으)로 바꿨어요." % CustomChartDB.loop_title(loop_id), UiKit.MINT)
	_refresh_all()

func _on_piece_pressed(num: int, den: int) -> void:
	var res := _model.add_piece(num, den)
	if not bool(res.get("ok", false)):
		_set_status(str(res.get("reason", "놓을 수 없어요.")), DANGER_TEXT)
		_sfx(&"error", -6.0)
		return
	_click_sfx()
	if _model.is_current_complete():
		_set_status("한 마디 완성! '마디 추가'를 눌러 목록에 넣어요.", UiKit.GOLD)
	else:
		_set_status("조각을 놓았어요 · 남은 양 %s" % Frac.text_f(_model.remaining()), UiKit.MINT)
	_refresh_all()

func _on_blank_pressed() -> void:
	var res := _model.add_blank()
	if not bool(res.get("ok", false)):
		_set_status(str(res.get("reason", "빈칸을 놓을 수 없어요.")), DANGER_TEXT)
		_sfx(&"error", -6.0)
		return
	_click_sfx()
	var ans: Dictionary = res.get("answer", {})
	_set_status("빈칸 ?을 놓았어요! ? = %s — '마디 추가'를 눌러 완성해요." % Frac.text_f(ans), PURPLE)
	_refresh_all()

func _on_undo_pressed() -> void:
	if _model.remove_last():
		_click_sfx()
		_set_status("마지막 조각을 지웠어요.", UiKit.SOFT_TEXT)
		_refresh_all()

func _on_clear_pressed() -> void:
	_model.clear_current()
	_click_sfx()
	_set_status("지금 마디를 비웠어요.", UiKit.SOFT_TEXT)
	_refresh_all()

func _on_commit_pressed() -> void:
	var res := _model.commit_measure()
	if not bool(res.get("ok", false)):
		_set_status(str(res.get("reason", "아직 마디가 완성되지 않았어요.")), DANGER_TEXT)
		_sfx(&"error", -6.0)
		return
	_click_sfx()
	if _model.measures.size() >= ComposeModel.MAX_MEASURES:
		_set_status("%d마디를 모두 만들었어요! 이제 연주하거나 저장해 보세요." % ComposeModel.MAX_MEASURES, UiKit.GOLD)
	else:
		_set_status("%d마디를 추가했어요. 다음 마디를 만들어 보세요!" % _model.measures.size(), UiKit.MINT)
	_refresh_all()

func _on_measure_removed(idx: int) -> void:
	if _model.remove_measure(idx):
		_click_sfx()
		_set_status("%d번째 마디를 지웠어요." % (idx + 1), UiKit.SOFT_TEXT)
		_refresh_all()

## 저장 가능한 악보를 만들고 보관함에 저장한다(연주·저장·코드 복사에서 공통으로 쓴다). 실패 시 {}.
func _export_chart() -> Dictionary:
	if _chart_id.is_empty():
		_chart_id = CustomChartDB.new_id()
	var chart := _model.build_chart(_chart_id, _title_edit.text, _loop_id)
	if chart.is_empty():
		_set_status("마디를 하나 이상 완성해 주세요. 만들고 있는 마디의 남은 양을 조각으로 채우면 돼요!", DANGER_TEXT)
		_sfx(&"error", -6.0)
		return {}
	_chart_id = str(chart["id"])
	var saved := _custom_db.upsert(chart)
	if saved.is_empty():
		_set_status("보관함이 가득 찼어요(최대 %d개). 보관함에서 필요 없는 악보를 지워 주세요." % CustomChartDB.MAX_CHARTS, DANGER_TEXT)
		_sfx(&"error", -6.0)
		return {}
	_custom_db.save_charts()
	_update_library_button()
	return saved

func _on_save_pressed() -> void:
	var chart := _export_chart()
	if chart.is_empty():
		return
	_click_sfx()
	_set_toast("「%s」을(를) 보관함에 저장했어요! (%d마디 · 반주 %s)" % [str(chart["title"]), (chart["measures"] as Array).size(), CustomChartDB.loop_title(str(chart["loop"]))], UiKit.MINT)
	_refresh_all()

func _on_copy_code_pressed() -> void:
	var chart := _export_chart()
	if chart.is_empty():
		return
	var code := ChartCodec.encode(chart)
	if code.is_empty():
		_set_toast("코드를 만들지 못했어요.", DANGER_TEXT)
		return
	_click_sfx()
	DisplayServer.clipboard_set(code)
	_set_toast("악보 코드를 복사했어요! 친구에게 붙여넣어 보내 보세요. (보관함에도 저장됨)", UiKit.MINT)
	_refresh_all()

func _on_play_pressed() -> void:
	var chart := _export_chart()
	if chart.is_empty():
		return
	var song := CustomChartDB.build_song(chart)
	if song.is_empty():
		_set_toast("이 악보는 연주용으로 바꿀 수 없어요.", DANGER_TEXT)
		return
	_click_sfx()
	AppState.compose_reopen_id = str(chart["id"])
	AppState.select_custom_song(song, "practice", "compose", false)
	Transition.change_scene(STAGE_SCENE, 0.3)

func _on_back_pressed() -> void:
	if _lib_layer != null and _lib_layer.visible:
		_close_library()
		return
	_click_sfx()
	AppState.clear_custom()
	Transition.change_scene(TITLE_SCENE, 0.3)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_on_back_pressed()

# ============================================================
# 보관함
# ============================================================

func _open_library() -> void:
	_refresh_library()
	_lib_status.text = ""
	_lib_code_edit.text = ""
	_lib_layer.visible = true
	_lib_close_btn.grab_focus.call_deferred()
	SettingsData.apply_text_scale(_lib_layer)

func _close_library() -> void:
	if _lib_layer == null or not _lib_layer.visible:
		return
	_lib_layer.visible = false
	if _lib_btn != null:
		_lib_btn.grab_focus.call_deferred()

func _refresh_library() -> void:
	for c in _lib_list.get_children():
		_lib_list.remove_child(c)
		c.queue_free()
	_lib_count_label.text = "%d / %d개" % [_custom_db.charts.size(), CustomChartDB.MAX_CHARTS]
	_update_library_button()
	if _custom_db.charts.is_empty():
		var empty := UiKit.make_label("아직 저장한 악보가 없어요.\n왼쪽에서 마디를 만들고 '저장하기'를 눌러 보세요!", 20, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(880, 140)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lib_list.add_child(empty)
		return
	for i in range(_custom_db.charts.size()):
		_lib_list.add_child(_make_library_row(_custom_db.charts[i], i))
	SettingsData.apply_text_scale(_lib_list)

func _make_library_row(chart: Dictionary, idx: int) -> PanelContainer:
	var cid := str(chart["id"])
	var row := PanelContainer.new()
	row.name = "LibraryRow%d" % idx
	row.custom_minimum_size = Vector2(900, 60)
	var sb := UiKit.panel_style(Color(0.14, 0.17, 0.35, 0.92), Color("3f467a"), 1, 12, 8)
	sb.content_margin_left = 14
	sb.content_margin_right = 10
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	row.add_child(hb)
	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 0)
	hb.add_child(info_box)
	var name_lbl := UiKit.make_label(str(chart["title"]), 20, UiKit.CREAM)
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_child(name_lbl)
	var meta_lbl := UiKit.make_label("%d칸 · %d마디 · 반주 %s" % [int(chart["grid_n"]), (chart["measures"] as Array).size(), CustomChartDB.loop_title(str(chart["loop"]))], 15, UiKit.MUTED)
	info_box.add_child(meta_lbl)
	var play_b := UiKit.make_button("연주", true, 17, Vector2(68, 40))
	play_b.name = "LibraryPlay%d" % idx
	play_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play_b.pressed.connect(_on_library_play.bind(cid))
	hb.add_child(play_b)
	var edit_b := UiKit.make_button("불러오기", false, 16, Vector2(88, 40))
	edit_b.name = "LibraryEdit%d" % idx
	edit_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	edit_b.pressed.connect(_on_library_edit.bind(cid))
	hb.add_child(edit_b)
	var copy_b := UiKit.make_button("코드 복사", false, 15, Vector2(86, 40))
	copy_b.name = "LibraryCopy%d" % idx
	copy_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy_b.pressed.connect(_on_library_copy.bind(cid))
	hb.add_child(copy_b)
	var del_b := UiKit.make_button("삭제", false, 16, Vector2(60, 40))
	del_b.name = "LibraryDelete%d" % idx
	del_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	del_b.pressed.connect(_on_library_delete.bind(cid))
	hb.add_child(del_b)
	return row

func _on_library_play(chart_id: String) -> void:
	var ch := _custom_db.get_chart(chart_id)
	if ch.is_empty():
		return
	var song := CustomChartDB.build_song(ch)
	if song.is_empty():
		_lib_status.text = "이 악보는 연주할 수 없어요."
		_lib_status.add_theme_color_override("font_color", DANGER_TEXT)
		return
	_click_sfx()
	AppState.compose_reopen_id = chart_id
	AppState.select_custom_song(song, "practice", "compose", false)
	Transition.change_scene(STAGE_SCENE, 0.3)

func _on_library_edit(chart_id: String) -> void:
	var ch := _custom_db.get_chart(chart_id)
	if ch.is_empty():
		return
	_click_sfx()
	_load_chart_into_editor(ch, true)

func _load_chart_into_editor(chart: Dictionary, announce: bool = true) -> void:
	_model.reset_all(int(chart["grid_n"]))
	_model.measures = (chart["measures"] as Array).duplicate(true)
	_chart_id = str(chart["id"])
	_loop_id = str(chart["loop"])
	_title_edit.text = str(chart["title"])
	_close_library()
	_refresh_all()
	_update_library_button()
	if announce:
		_set_status("「%s」을(를) 불러왔어요. 이어서 편집하거나 연주해 보세요!" % str(chart["title"]), UiKit.MINT)
		_set_toast("보관함에서 「%s」을(를) 열었어요." % str(chart["title"]), UiKit.MINT)

func _on_library_copy(chart_id: String) -> void:
	var ch := _custom_db.get_chart(chart_id)
	if ch.is_empty():
		return
	var code := ChartCodec.encode(ch)
	if code.is_empty():
		_lib_status.text = "코드를 만들지 못했어요."
		_lib_status.add_theme_color_override("font_color", DANGER_TEXT)
		return
	DisplayServer.clipboard_set(code)
	_click_sfx()
	_lib_status.text = "「%s」 악보 코드를 복사했어요! 친구에게 붙여넣어 보내 보세요." % str(ch["title"])
	_lib_status.add_theme_color_override("font_color", UiKit.MINT)

func _on_library_delete(chart_id: String) -> void:
	var ch := _custom_db.get_chart(chart_id)
	if ch.is_empty():
		return
	_custom_db.remove_chart(chart_id)
	_custom_db.save_charts()
	if _chart_id == chart_id:
		_chart_id = ""
	_click_sfx()
	_lib_status.text = "「%s」을(를) 보관함에서 지웠어요." % str(ch["title"])
	_lib_status.add_theme_color_override("font_color", UiKit.SOFT_TEXT)
	_refresh_library()
	_refresh_all()

func _on_import_code() -> void:
	var res := ChartCodec.decode(_lib_code_edit.text)
	if not bool(res.get("ok", false)):
		_lib_status.text = str(res.get("error", "가져오지 못했어요."))
		_lib_status.add_theme_color_override("font_color", DANGER_TEXT)
		_sfx(&"error", -6.0)
		return
	var chart: Dictionary = (res["chart"] as Dictionary).duplicate(true)
	chart["id"] = CustomChartDB.new_id()
	if _custom_db.upsert(chart).is_empty():
		_lib_status.text = "보관함이 가득 찼어요(최대 %d개). 필요 없는 악보를 지워 주세요." % CustomChartDB.MAX_CHARTS
		_lib_status.add_theme_color_override("font_color", DANGER_TEXT)
		return
	_custom_db.save_charts()
	_lib_code_edit.text = ""
	_click_sfx()
	_load_chart_into_editor(chart, false)
	_set_status("「%s」을(를) 코드로 가져왔어요! 이어서 편집하거나 연주해 보세요." % str(chart["title"]), UiKit.MINT)
	_set_toast("코드로 악보를 가져와 보관함에 저장했어요.", UiKit.MINT)

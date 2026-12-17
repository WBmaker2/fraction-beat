class_name RecipeView
extends Control
# 악보 식 표시 — 세로형 분수(분자/가로선/분모) + "+" + "= 1", 빈칸은 보라색 "?" 박스.
# 현재 마디(큰 글씨)와 다음 마디 미리보기(작은 글씨)에 같은 컴포넌트를 쓴다.
# 빈칸을 맞혀 마디를 완성하면(reveal_blank) "?"가 정답 분수로 바뀐다.

var _row: HBoxContainer
var _font: Font
var font_size: int = 42
var compact: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load(FracView.FONT_PATH) as Font
	if _font == null:
		_font = ThemeDB.fallback_font
	_row = HBoxContainer.new()
	_row.name = "Row"
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 10)
	add_child(_row)

## ms = flow.measure_state(m) (recipe·solved·blank_index·blank_answer_label 를 쓴다)
## opts: {"font_size": int, "compact": bool, "reveal_blank": bool}
func show_measure(ms: Dictionary, opts: Dictionary = {}) -> void:
	if _row == null:
		_ready()
	font_size = int(opts.get("font_size", font_size))
	compact = bool(opts.get("compact", compact))
	var reveal_blank: bool = bool(opts.get("reveal_blank", false))
	var hc: bool = SettingsData.high_contrast
	_row.add_theme_constant_override("separation", 6 if compact else 12)
	_clear()
	if ms.is_empty():
		return
	var recipe: Array = ms.get("recipe", [])
	var solved: Array = ms.get("solved", [])
	var blank_index: int = int(ms.get("blank_index", -1))
	var solved_all: bool = reveal_blank or (int(ms.get("blank_index", -1)) >= 0 and bool(ms.get("complete", false)))
	for i in range(recipe.size()):
		if i > 0:
			_row.add_child(_make_symbol("+", int(float(font_size) * 0.78), Color(UiKit.CREAM.r, UiKit.CREAM.g, UiKit.CREAM.b, 0.92)))
		var entry: Variant = recipe[i]
		if entry == null and not solved_all:
			_row.add_child(_make_question_box())
		elif entry == null and solved_all and i < solved.size():
			var sp: Array = solved[i]
			_row.add_child(_make_frac(int(sp[0]), int(sp[1]), UiKit.DEN_COLORS_HIGH[6] if hc else Color("c9b4ff"), true))
		elif typeof(entry) == TYPE_ARRAY and (entry as Array).size() == 2:
			var num: int = int((entry as Array)[0])
			var den: int = int((entry as Array)[1])
			var col: Color = UiKit.piece_color(num, den, hc)
			if not hc:
				col = col.lightened(0.18)
			_row.add_child(_make_frac(num, den, col, false))
	# = 1
	_row.add_child(_make_symbol("=", int(float(font_size) * 0.78), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.98)))
	var one := Label.new()
	one.text = "1"
	one.add_theme_font_size_override("font_size", font_size)
	one.add_theme_color_override("font_color", UiKit.GOLD)
	one.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	one.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(one)
	# 빈칸 정답 배지 (빈칸이 있고 정답을 드러낼 때)
	if solved_all and blank_index >= 0:
		var ans: String = str(ms.get("blank_answer_label", ""))
		if not ans.is_empty() and not compact:
			var tag := Label.new()
			tag.text = "  ? = %s" % ans
			tag.add_theme_font_size_override("font_size", int(float(font_size) * 0.55))
			tag.add_theme_color_override("font_color", Color("d9c8ff"))
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_row.add_child(tag)
	# 글자 크기 설정을 새로 만든 라벨에도 적용 (트리에 들어간 뒤에만 오토로드 접근 가능)
	if is_inside_tree() and get_node_or_null("/root/SettingsData") != null:
		SettingsData.apply_text_scale(self)

func _clear() -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()

func _make_frac(num: int, den: int, col: Color, highlight: bool) -> FracView:
	var fv := FracView.new()
	fv.font_size = font_size
	fv.color = col
	fv.set_fraction(num, den)
	fv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if highlight:
		fv.set_bar_tint(Color("c9b4ff"))
	return fv

func _make_symbol(text: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _make_question_box() -> PanelContainer:
	var fsz: int = int(float(font_size) * 0.86)
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("3a2f6b")
	sb.border_color = Color("b79bff") if not SettingsData.high_contrast else Color("e4d9ff")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	var m: int = 6 if compact else 12
	sb.content_margin_left = m
	sb.content_margin_right = m
	sb.content_margin_top = 2 if compact else 6
	sb.content_margin_bottom = 2 if compact else 6
	box.add_theme_stylebox_override("panel", sb)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.custom_minimum_size = Vector2(float(fsz) * 1.15, float(fsz) * 1.5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var q := Label.new()
	q.text = "?"
	q.add_theme_font_size_override("font_size", fsz)
	q.add_theme_color_override("font_color", Color("f0e8ff"))
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(q)
	return box

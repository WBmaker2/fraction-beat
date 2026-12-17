class_name FracView
extends Control
# frac_view.gd — 세로형(분자/가로선/분모) 분수 표시 컴포넌트
# 악보 식·수직선 라벨·결과·도감에서 공통으로 쓴다. 분수선과 숫자가 크고 또렷하게 보이도록
# 직접 그린다(_draw). 정수(분모 1)는 숫자만 그린다.

const FONT_PATH := "res://assets/fonts/NotoSansKR-Regular.ttf"

var num: int = 1
var den: int = 2
var font_size: int = 32
var color: Color = Color("fff4d6")
var dim_color: Color = Color(1.0, 0.957, 0.839, 0.35)
var dimmed: bool = false
var bar_color: Color = Color(0, 0, 0, 0)
var use_bar_color: bool = false
var _font: Font

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load(FONT_PATH) as Font
	if _font == null:
		_font = ThemeDB.fallback_font

func _ready() -> void:
	if _font == null:
		_font = load(FONT_PATH) as Font
		if _font == null:
			_font = ThemeDB.fallback_font
	_recalc_size()

func set_fraction(n: int, d: int) -> void:
	var f := Frac.simplify(n, d)
	num = int(f["num"])
	den = int(f["den"])
	_recalc_size()
	queue_redraw()

func set_style(new_font_size: int, new_color: Color, new_dimmed: bool = false) -> void:
	font_size = maxi(8, new_font_size)
	color = new_color
	dimmed = new_dimmed
	_recalc_size()
	queue_redraw()

func set_bar_tint(c: Color) -> void:
	use_bar_color = true
	bar_color = c
	queue_redraw()

func _text_width(text: String, fs: int) -> float:
	if _font == null:
		return float(text.length()) * float(fs) * 0.6
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

func _recalc_size() -> void:
	if _font == null:
		_font = load(FONT_PATH) as Font
		if _font == null:
			_font = ThemeDB.fallback_font
	var text := str(num) if den == 1 else str(maxi(num, den))
	var w: float = _text_width(text, font_size) + float(font_size) * 0.5
	var h: float = float(font_size) * (1.15 if den == 1 else 2.25)
	var min_size := Vector2(maxf(w, float(font_size) * 1.1), h)
	custom_minimum_size = min_size
	if size.x < min_size.x or size.y < min_size.y:
		size = min_size
	queue_redraw()

func _draw() -> void:
	if _font == null:
		return
	var col: Color = dim_color if dimmed else color
	if den == 1:
		var whole := str(num)
		var tw := _font.get_string_size(whole, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var asc := _font.get_ascent(font_size)
		var desc := _font.get_descent(font_size)
		var baseline := (size.y - (asc + desc)) * 0.5 + asc
		draw_string(_font, Vector2((size.x - tw) * 0.5, baseline), whole, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
		return
	# 분자
	var ns := str(num)
	var nw := _font.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var top_h := size.y * 0.5
	var n_asc := _font.get_ascent(font_size)
	var n_desc := _font.get_descent(font_size)
	var n_base := (top_h - (n_asc + n_desc)) * 0.5 + n_asc
	draw_string(_font, Vector2((size.x - nw) * 0.5, n_base), ns, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
	# 가로선
	var line_col: Color = bar_color if use_bar_color else col
	var line_w := maxf(2.0, float(font_size) * 0.085)
	var line_y := size.y * 0.5
	var pad := float(font_size) * 0.16
	draw_line(Vector2(pad, line_y), Vector2(size.x - pad, line_y), line_col, line_w, true)
	# 분모
	var ds := str(den)
	var dw := _font.get_string_size(ds, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var d_base := top_h + (top_h - (n_asc + n_desc)) * 0.5 + n_asc
	draw_string(_font, Vector2((size.x - dw) * 0.5, d_base), ds, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)

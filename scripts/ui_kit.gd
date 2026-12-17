class_name UiKit
# 공통 UI 팔레트·스타일·버튼·아이콘 도우미 (분수 비트)
# 밤하늘 남보라·따뜻한 금색·크림 UI·주홍 별북·민트 파문. 선행 프로젝트 fraction-gems/scripts/ui_kit.gd를 재사용했다.

const BG_COLOR := Color("171a35")
const BG_DEEP := Color("10122a")
const PANEL_BG := Color("232849")
const PANEL_DARK := Color("161b35")
const CARD_BG := Color("2a3057")
const CREAM := Color("fff4d6")
const INK := Color("2a2340")
const GOLD := Color("ffcf5c")
const GOLD_SOFT := Color("ffe08a")
const MINT := Color("7ef0c0")
const MINT_DARK := Color("1f7a5c")
const CORAL := Color("d9594c")
const DANGER := Color("ef6b6b")
const ROSE := Color("ff8fa3")
const MUTED := Color("9aa0c0")
const SOFT_TEXT := Color("cfd3ea")
const LOCKED := Color("6f76a0")

# 분모별 조각 색 (디자인 브리프: 1/4 하늘, 1/3 초록, 1/6 보라, 1/8 주황 + 1/2 장미, 1 황금)
# 크림색 수직선과 남보라 악보 양쪽에서 잘 보이도록 진한 파스텔 톤을 쓴다.
const DEN_COLORS := {
	1: Color("e0a12f"),
	2: Color("e8657c"),
	3: Color("2fa86b"),
	4: Color("3f93e8"),
	6: Color("7f63e0"),
	8: Color("f08a3c"),
}
const DEN_COLORS_HIGH := {
	1: Color("ffd24d"),
	2: Color("ff7b93"),
	3: Color("36d68b"),
	4: Color("4fb0ff"),
	6: Color("a78bff"),
	8: Color("ffab5c"),
}

static func piece_color(num: int, den: int, high_contrast: bool = false) -> Color:
	var f := Frac.simplify(num, den)
	var d: int = int(f["den"])
	var table: Dictionary = DEN_COLORS_HIGH if high_contrast else DEN_COLORS
	if table.has(d):
		return table[d]
	# 분모가 격자에 맞는 합성 분수(예: 3/8은 약분하면 3/8 → 8)는 위 표에 있다.
	# 1/12 같은 값은 가장 가까운 표 색으로 대체한다.
	return Color("b7c4ff") if not high_contrast else Color("dfe6ff")

static func panel_style(bg: Color, border: Color = GOLD, border_width: int = 3, radius: int = 20, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	return sb

static func button_style(bg: Color, radius: int = 12, border: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func style_button(button: Button, primary: bool = false, font_size: int = 19) -> void:
	button.add_theme_font_size_override("font_size", font_size)
	if primary:
		button.add_theme_stylebox_override("normal", button_style(GOLD, 14))
		button.add_theme_stylebox_override("hover", button_style(GOLD_SOFT, 14))
		button.add_theme_stylebox_override("pressed", button_style(Color("e0b24a"), 14))
		button.add_theme_stylebox_override("focus", button_style(Color("ffe9ad"), 14, Color.WHITE, 3))
		button.add_theme_stylebox_override("disabled", button_style(Color("6b6f8c"), 14))
		button.add_theme_color_override("font_color", INK)
		button.add_theme_color_override("font_hover_color", INK)
		button.add_theme_color_override("font_pressed_color", INK)
		button.add_theme_color_override("font_focus_color", INK)
		button.add_theme_color_override("font_disabled_color", Color("2a2d45"))
	else:
		button.add_theme_stylebox_override("normal", button_style(Color("2a2340"), 14))
		button.add_theme_stylebox_override("hover", button_style(Color("3b3560"), 14))
		button.add_theme_stylebox_override("pressed", button_style(CARD_BG, 14, GOLD, 2))
		button.add_theme_stylebox_override("focus", button_style(Color("3b3560"), 14, GOLD, 2))
		button.add_theme_stylebox_override("disabled", button_style(Color("252a4a"), 14))
		button.add_theme_color_override("font_color", CREAM)
		button.add_theme_color_override("font_hover_color", CREAM)
		button.add_theme_color_override("font_pressed_color", GOLD)
		button.add_theme_color_override("font_focus_color", CREAM)
		button.add_theme_color_override("font_disabled_color", Color("7f86aa"))

static func make_button(text: String, primary: bool = false, font_size: int = 19, min_size: Vector2 = Vector2(0, 48)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	style_button(b, primary, font_size)
	return b

static func apply_icon(button: Button, icon_name: String, max_width: int = 24) -> void:
	var path := "res://art/icons/%s.svg" % icon_name
	if ResourceLoader.exists(path):
		button.icon = load(path)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", max_width)

static func make_label(text: String, font_size: int, color: Color = CREAM, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l

static func add_pulse(button: Button) -> void:
	for child in button.get_children():
		if child.name == "PulseRing":
			return
	var ring := Control.new()
	ring.name = "PulseRing"
	ring.set_script(load("res://scripts/pulse_ring.gd"))
	button.add_child(ring)
	# 버튼 모서리 밖으로 링이 보이도록 클리핑을 끈다
	ring.clip_contents = false

static func add_backdrop(root: Control, name: String = "Backdrop", alpha: float = 0.88) -> ColorRect:
	var bg := ColorRect.new()
	bg.name = name
	bg.color = Color(0.055, 0.071, 0.157, alpha)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(bg)
	return bg

## 별 모양 그리기 도우미 (스타일박스·버튼 아이콘 대신 코드 벡터 별)
static func star_points(center: Vector2, radius: float, inner_ratio: float = 0.45, points: int = 5, rot: float = -PI / 2.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(points * 2):
		var r: float = radius if i % 2 == 0 else radius * inner_ratio
		var a: float = rot + float(i) * PI / float(points)
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts

## 별 3개 표시 문자열 (도감·곡 선택 카드)
static func stars_text(stars: int, max_stars: int = 3) -> String:
	var s := clampi(stars, 0, max_stars)
	return "★".repeat(s) + "☆".repeat(max_stars - s)

## 문자열을 폭에 맞춰 줄인다 (긴 문구 넘침 방지용 — 실제 표시는 Label.autowrap 사용)
static func format_float_1(value: float) -> String:
	return "%.1f" % value

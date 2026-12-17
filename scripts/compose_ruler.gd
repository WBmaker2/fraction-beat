class_name ComposeRuler
extends Control
# scripts/compose_ruler.gd — 악보 공방 실시간 수직선(0~1): 칸 눈금 + 놓은 조각 채움 + 빈칸 ? 표시.
# 악보를 만드는 동안 "지금 1(마디) 중 얼마를 채웠는지"를 한눈에 보여 준다.

const TRACK_LEFT := 22.0
const TRACK_RIGHT_PAD := 22.0
const TRACK_TOP := 54.0
const TRACK_H := 56.0
const TICK_TEXT := Color("cfd3ea")

var grid_n: int = 4
var pieces: Array = []                       # [num, den] | null(빈칸)
var complete: bool = false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configure(p_grid_n: int) -> void:
	grid_n = maxi(2, p_grid_n)
	queue_redraw()

func set_state(p_pieces: Array, p_complete: bool) -> void:
	pieces = p_pieces.duplicate(true)
	complete = p_complete
	queue_redraw()

static func piece_color(den: int) -> Color:
	var table := {1: Color("e0a12f"), 2: Color("e8657c"), 3: Color("2fa86b"), 4: Color("3f93e8"),
		5: Color("39b3a6"), 6: Color("7f63e0"), 8: Color("f08a3c"), 10: Color("d977c9"), 12: Color("5b8def")}
	if table.has(den):
		return table[den]
	return Color("8fa7ff")

func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if grid_n < 2:
		return
	var x0 := TRACK_LEFT
	var x1 := maxf(x0 + 40.0, size.x - TRACK_RIGHT_PAD)
	var w := x1 - x0
	# 트랙 배경(크림)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("fff4d6")
	bg.set_corner_radius_all(14)
	draw_style_box(bg, Rect2(x0, TRACK_TOP, w, TRACK_H))
	# 조각 채움
	var cum := 0.0
	var reached_end := false
	for p in pieces:
		if p == null:
			# 빈칸: 남은 부분 전체를 보라색으로
			var rem_w := x1 - (x0 + cum * w)
			if rem_w > 1.0:
				var qb := StyleBoxFlat.new()
				qb.bg_color = Color("7f63e0")
				qb.set_corner_radius_all(10)
				draw_style_box(qb, Rect2(x0 + cum * w + 2.0, TRACK_TOP + 3.0, rem_w - 4.0, TRACK_H - 6.0))
				var qs := "?"
				var qw := font.get_string_size(qs, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
				var qasc := font.get_ascent(26)
				var qdesc := font.get_descent(26)
				draw_string(font, Vector2(x0 + cum * w + (rem_w - qw) * 0.5, TRACK_TOP + TRACK_H * 0.5 + (qasc - qdesc) * 0.5), qs, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("fff4d6"))
			cum = 1.0
			reached_end = true
			break
		if typeof(p) != TYPE_ARRAY or (p as Array).size() < 2:
			continue
		var num := int((p as Array)[0])
		var den := int((p as Array)[1])
		if den < 1 or num < 1:
			continue
		var frac := clampf(float(num) / float(den), 0.0, 1.0)
		var seg_l := x0 + cum * w
		var seg_w := frac * w
		var sb := StyleBoxFlat.new()
		sb.bg_color = piece_color(den)
		sb.set_corner_radius_all(10)
		if seg_w > 5.0:
			draw_style_box(sb, Rect2(seg_l + 2.0, TRACK_TOP + 3.0, maxf(2.0, seg_w - 4.0), TRACK_H - 6.0))
		cum += frac
		if cum >= 0.9999:
			reached_end = true
			break
	# 아직 안 채운 부분(점선 느낌의 옅은 표시)
	if not reached_end and not complete and cum < 0.9999:
		var rem_l := x0 + cum * w
		var rem_w2 := x1 - rem_l
		if rem_w2 > 4.0:
			draw_rect(Rect2(rem_l + 4.0, TRACK_TOP + TRACK_H * 0.5 - 1.0, rem_w2 - 8.0, 2.0), Color(0.16, 0.14, 0.25, 0.25))
	# 칸 눈금 + 라벨(0, 1/2, 1)
	for k in range(grid_n + 1):
		var x := x0 + w * float(k) / float(grid_n)
		var major: bool = k == 0 or k == grid_n or k * 2 == grid_n
		draw_line(Vector2(x, TRACK_TOP - (8.0 if major else 4.0)), Vector2(x, TRACK_TOP), Color(0.16, 0.14, 0.25, 0.55 if major else 0.3), 2.0)
		draw_line(Vector2(x, TRACK_TOP + TRACK_H), Vector2(x, TRACK_TOP + TRACK_H + (8.0 if major else 4.0)), Color(0.16, 0.14, 0.25, 0.55 if major else 0.3), 2.0)
	var labels := [[0, "0"], [int(grid_n * 0.5), "1/2"], [grid_n, "1"]]
	for item in labels:
		var tick: int = int(item[0])
		var txt: String = str(item[1])
		var lx := x0 + w * float(tick) / float(grid_n)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var asc := font.get_ascent(17)
		var lpos_x := clampf(lx - tw * 0.5, 0.0, size.x - tw)
		draw_string(font, Vector2(lpos_x, TRACK_TOP + TRACK_H + 26.0 + asc * 0.6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, TICK_TEXT)

class_name Dore
extends Control
# 리듬 요정 도레 — 지휘봉을 든 작은 음표·반딧불 정령 (코드 벡터)
# 상태: idle(박자에 맞춰 둥둥) · think(갸웃) · cheer(지휘봉 번쩍·점프) · worry(식은땀·작아짐)

const COL_BODY := Color("fff4d6")
const COL_BODY_SHADE := Color("ffe2a8")
const COL_INK := Color("2a2340")
const COL_GOLD := Color("ffcf5c")
const COL_MINT := Color("7ef0c0")
const COL_BLUSH := Color("ff9aa8")
const COL_SWEAT := Color("9fdcff")

var base_state: String = "idle"
var mood: String = "idle"
var _react_left: float = 0.0
var _t: float = 0.0
var _jump: float = 0.0
var _beat_pop: float = 0.0
var _speaking: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(170, 170)
	set_process(true)
	queue_redraw()

func set_base_state(state: String) -> void:
	base_state = state
	if _react_left <= 0.0:
		mood = state
		queue_redraw()

func set_mood(state: String) -> void:
	mood = state
	_react_left = 0.0
	queue_redraw()

## 잠깐 반응했다가 base_state로 돌아간다.
func react(state: String, duration: float = 0.9) -> void:
	mood = state
	_react_left = duration
	if state == "cheer":
		_jump = 1.0
	queue_redraw()

func beat() -> void:
	_beat_pop = 1.0

func _process(delta: float) -> void:
	_t += delta
	if _react_left > 0.0:
		_react_left -= delta
		if _react_left <= 0.0:
			mood = base_state
	_jump = maxf(0.0, _jump - delta * 2.6)
	_beat_pop = maxf(0.0, _beat_pop - delta * 4.0)
	queue_redraw()

func _arc_points(c: Vector2, rx: float, ry: float, count: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(count):
		var a: float = float(i) / float(count) * TAU
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 8.0 or h < 8.0:
		return
	var motion_on: bool = not SettingsData.reduced_motion
	var c := Vector2(w * 0.5, h * 0.54)
	var bob: float = 0.0
	if motion_on:
		bob = sin(_t * TAU / 1.25) * 4.5
	# Reacting 상태별 변형
	var squish: float = 1.0
	var tilt: float = 0.0
	if mood == "worry":
		squish = 0.9
	elif mood == "think":
		tilt = 0.12
	elif mood == "cheer":
		bob += _jump * 14.0
	# 박자 펄스(작게)
	var s: float = (1.0 + 0.035 * _beat_pop) * squish
	c += Vector2(0, bob)
	# 1) 반딧불 빛무리
	var glow_a: float = 0.10 + 0.04 * sin(_t * 2.2) if motion_on else 0.11
	if mood == "cheer":
		glow_a += 0.08
	draw_circle(c, 74.0 * s, Color(0.49, 0.94, 0.75, glow_a * 0.6))
	draw_circle(c, 56.0 * s, Color(1.0, 0.81, 0.36, glow_a))
	# 2) 날개 (반투명 민트) — 살랑살랑
	var flap: float = sin(_t * 9.0) * 0.16 if motion_on else 0.0
	for side in [-1.0, 1.0]:
		var wing := PackedVector2Array()
		var rot: float = -0.55 - flap
		var rot_c: float = cos(rot)
		var rot_s: float = sin(rot)
		for i in range(22):
			var a: float = float(i) / 22.0 * TAU
			var px: float = cos(a) * 25.0 * s
			var py: float = sin(a) * 13.0 * s
			var rx: float = px * rot_c - py * rot_s
			var ry: float = px * rot_s + py * rot_c
			wing.append(c + Vector2(side * (26.0 * s) + side * rx, -20.0 * s + ry))
		draw_colored_polygon(wing, Color(0.49, 0.94, 0.75, 0.40))
		wing.append(wing[0])
		draw_polyline(wing, Color(0.49, 0.94, 0.75, 0.72), 1.6, true)
	# 3) 몸통 (둥근 물방울)
	draw_circle(c + Vector2(0, 6.0 * s), 38.0 * s, COL_BODY)
	draw_circle(c + Vector2(0, 18.0 * s), 25.0 * s, Color(COL_BODY_SHADE.r, COL_BODY_SHADE.g, COL_BODY_SHADE.b, 0.55))
	draw_arc(c + Vector2(0, 6.0 * s), 38.0 * s, 0.0, TAU, 48, Color(1.0, 0.81, 0.36, 0.85), 2.4, true)
	# 4) 머리 위 음표 싹
	var note_base := c + Vector2(4.0 * s + tilt * 24.0, -44.0 * s)
	draw_line(note_base + Vector2(0, 14.0 * s), note_base + Vector2(0, -8.0 * s), COL_GOLD, 4.0 * s, true)
	draw_line(note_base + Vector2(0, -8.0 * s), note_base + Vector2(13.0 * s, -2.0 * s), COL_GOLD, 4.0 * s, true)
	draw_circle(note_base + Vector2(-5.0 * s, 15.0 * s), 7.5 * s, COL_GOLD)
	# 5) 얼굴 (tilt: think면 오른쪽으로 갸웃)
	var fc := c + Vector2(tilt * 30.0 * s, -2.0 * s)
	var eye_l := fc + Vector2(-13.0 * s, -3.0 * s)
	var eye_r := fc + Vector2(13.0 * s, -3.0 * s)
	if mood == "cheer":
		# 웃는 눈 (^ ^)
		for ec in [eye_l, eye_r]:
			draw_arc(ec + Vector2(0, 3.0 * s), 6.5 * s, PI * 1.1, PI * 1.9, 10, COL_INK, 3.0, true)
		# 벌린 웃음
		draw_circle(fc + Vector2(0, 13.0 * s), 7.0 * s, COL_INK)
		draw_circle(fc + Vector2(0, 15.0 * s), 4.0 * s, Color("ff8fa3"))
	elif mood == "worry":
		for ec in [eye_l, eye_r]:
			draw_circle(ec, 4.2 * s, COL_INK)
			draw_circle(ec + Vector2(-1.4 * s, -1.4 * s), 1.5 * s, Color.WHITE)
		# 걱정스러운 눈썹 (안쪽이 살짝 올라감)
		draw_line(eye_l + Vector2(-7.0 * s, -5.0 * s), eye_l + Vector2(6.0 * s, -9.0 * s), COL_INK, 2.4, true)
		draw_line(eye_r + Vector2(7.0 * s, -5.0 * s), eye_r + Vector2(-6.0 * s, -9.0 * s), COL_INK, 2.4, true)
		draw_arc(fc + Vector2(0, 16.0 * s), 6.0 * s, PI * 1.15, PI * 1.85, 10, COL_INK, 2.6, true)
		# 식은땀
		var sw := fc + Vector2(24.0 * s, -18.0 * s)
		draw_circle(sw, 5.0 * s, COL_SWEAT)
		draw_colored_polygon(PackedVector2Array([sw + Vector2(-4.4 * s, -1.0 * s), sw + Vector2(0, -11.0 * s), sw + Vector2(4.4 * s, -1.0 * s)]), COL_SWEAT)
	elif mood == "think":
		draw_circle(eye_l, 4.2 * s, COL_INK)
		draw_line(eye_r + Vector2(-6.0 * s, 0), eye_r + Vector2(6.0 * s, 0), COL_INK, 3.0, true)
		draw_circle(fc + Vector2(2.0 * s, 14.0 * s), 3.4 * s, COL_INK)
	else:
		for ec in [eye_l, eye_r]:
			draw_circle(ec, 4.8 * s, COL_INK)
			draw_circle(ec + Vector2(-1.6 * s, -1.6 * s), 1.7 * s, Color.WHITE)
		draw_arc(fc + Vector2(0, 9.0 * s), 7.5 * s, PI * 0.18, PI * 0.82, 12, COL_INK, 2.8, true)
	# 볼터치
	draw_circle(fc + Vector2(-24.0 * s, 8.0 * s), 6.0 * s, Color(COL_BLUSH.r, COL_BLUSH.g, COL_BLUSH.b, 0.45))
	draw_circle(fc + Vector2(24.0 * s, 8.0 * s), 6.0 * s, Color(COL_BLUSH.r, COL_BLUSH.g, COL_BLUSH.b, 0.45))
	# 6) 지휘봉 (손 + 별 끝)
	var hand := c + Vector2(30.0 * s, 14.0 * s)
	var tip := c + Vector2(56.0 * s, -16.0 * s)
	if mood == "cheer":
		tip = c + Vector2(46.0 * s, -52.0 * s + 4.0 * sin(_t * 14.0))
	elif mood == "think":
		tip = c + Vector2(48.0 * s, 4.0 * s)
	elif mood == "worry":
		tip = c + Vector2(42.0 * s, 24.0 * s)
	draw_line(hand, tip, COL_GOLD, 4.5, true)
	draw_colored_polygon(UiKit.star_points(tip, 11.0, 0.45, 5), Color("ffe08a"))
	draw_circle(tip, 12.0, Color(1.0, 0.81, 0.36, 0.22))
	draw_circle(hand, 8.5 * s, COL_BODY)
	draw_arc(hand, 8.5 * s, 0.0, TAU, 20, Color(1.0, 0.81, 0.36, 0.8), 2.0, true)
	# 반짝임 (cheer)
	if mood == "cheer":
		for i in range(3):
			var a: float = _t * 5.0 + float(i) * TAU / 3.0
			var sp := tip + Vector2(cos(a), sin(a)) * (24.0 + 5.0 * sin(_t * 9.0 + float(i)))
			draw_line(sp + Vector2(-5, 0), sp + Vector2(5, 0), Color(1.0, 0.88, 0.5, 0.9), 2.0, true)
			draw_line(sp + Vector2(0, -5), sp + Vector2(0, 5), Color(1.0, 0.88, 0.5, 0.9), 2.0, true)

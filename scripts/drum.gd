class_name Drum
extends Control
# 별북 — 화면 아래 커다란 북 (코드 벡터)
# 가죽 면(주홍)·금색 테두리·별 문양. 두드리면 꾹 눌림 + 금색/민트 파문, 놓치면 어두워지고,
# 마디 완성 때 별가루가 터진다. 움직임 줄이기면 파문·별가루를 줄이고 눌림만 남긴다.

const COL_FACE_DARK := Color("b5453b")
const COL_FACE := Color("d9594c")
const COL_FACE_LIGHT := Color("ee8676")
const COL_RIM := Color("ffcf5c")
const COL_RIM_DARK := Color("c9973a")
const COL_MINT := Color("7ef0c0")

var _press: float = 0.0
var _dim: float = 0.0
var _t: float = 0.0
var _idle_breath: float = 0.0
var _ripples: Array = []
var _sparkles: Array = []
var _glow: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(300, 250)
	set_process(true)
	queue_redraw()

## 두드림: quality = "perfect" | "good" (파문 색·크기가 다르다)
func hit(quality: String = "perfect") -> void:
	_press = 1.0
	_glow = 1.0
	if SettingsData.reduced_motion:
		return
	var col: Color = COL_RIM if quality == "perfect" else COL_MINT
	_ripples.append({"r": 104.0, "max_r": 190.0 if quality == "perfect" else 160.0, "alpha": 0.9, "col": col, "w": 7.0})
	if quality == "perfect":
		_ripples.append({"r": 100.0, "max_r": 140.0, "alpha": 0.6, "col": Color.WHITE, "w": 3.0})

func miss() -> void:
	_dim = 1.0

func measure_complete() -> void:
	_glow = 1.0
	if SettingsData.reduced_motion:
		return
	_ripples.append({"r": 104.0, "max_r": 215.0, "alpha": 0.8, "col": COL_RIM, "w": 6.0})
	for i in range(12):
		var a: float = TAU * float(i) / 12.0 + 0.3
		var sp: float = 90.0 + 45.0 * float(i % 3)
		_sparkles.append({
			"pos": Vector2(0, -8),
			"vel": Vector2(cos(a), sin(a) * 0.8 - 0.25) * sp,
			"life": 0.75, "age": 0.0,
			"size": 7.0 + float(i % 3) * 2.0,
			"col": COL_RIM if i % 3 != 0 else COL_MINT,
		})

func beat() -> void:
	_glow = maxf(_glow, 0.45)

func _process(delta: float) -> void:
	_t += delta
	_press = maxf(0.0, _press - delta * 4.6)
	_dim = maxf(0.0, _dim - delta * 1.4)
	_glow = maxf(0.0, _glow - delta * 2.2)
	_idle_breath += delta
	var motion_on: bool = not SettingsData.reduced_motion
	for i in range(_ripples.size() - 1, -1, -1):
		var rp: Dictionary = _ripples[i]
		rp["age"] = float(rp.get("age", 0.0)) + delta
		var speed: float = 150.0 if motion_on else 0.0
		rp["r"] = float(rp["r"]) + speed * delta * (1.0 - 0.45 * float(rp["age"]))
		rp["alpha"] = float(rp["alpha"]) - delta * 1.9
		if float(rp["alpha"]) <= 0.0 or float(rp["r"]) >= float(rp["max_r"]):
			_ripples.remove_at(i)
	for i in range(_sparkles.size() - 1, -1, -1):
		var sp: Dictionary = _sparkles[i]
		sp["age"] = float(sp["age"]) + delta
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
		sp["vel"] = (sp["vel"] as Vector2) + Vector2(0, 210.0) * delta
		if float(sp["age"]) >= float(sp["life"]):
			_sparkles.remove_at(i)
	queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 20.0 or h < 20.0:
		return
	var motion_on: bool = not SettingsData.reduced_motion
	var c := Vector2(w * 0.5, h * 0.50)
	var breath: float = sin(_idle_breath * 2.2) * 1.5 if motion_on else 0.0
	var base_r: float = minf(w * 0.34, h * 0.43)
	var face_scale: float = 1.0 - 0.05 * _press + 0.008 * sin(_idle_breath * 2.2) if motion_on else 1.0 - 0.05 * _press
	var face_r: float = base_r * 0.86 * face_scale
	var rim_r: float = base_r * 0.95
	# 0) 그림자
	var shadow := PackedVector2Array()
	for i in range(28):
		var a: float = float(i) / 28.0 * TAU
		shadow.append(Vector2(c.x + cos(a) * rim_r * 1.05, c.y + rim_r * 0.95 + sin(a) * 18.0))
	draw_colored_polygon(shadow, Color(0.02, 0.02, 0.08, 0.45))
	# 1) 받침대(나무 테두리)
	draw_circle(c + Vector2(0, rim_r * 0.16), rim_r * 1.0, COL_RIM_DARK.darkened(0.35))
	draw_circle(c + Vector2(0, rim_r * 0.08), rim_r * 1.0, COL_RIM_DARK)
	# 2) 북통(주홍)
	draw_circle(c + Vector2(0, breath * 0.5), rim_r, COL_FACE_DARK)
	draw_arc(c, rim_r, 0.0, TAU, 64, Color("2a2340"), 3.0, true)
	# 3) 가죽 면 — 중심이 밝은 원형 그라데이션
	var face_c := c + Vector2(0, 4.0 + breath * 0.5 + (1.0 - face_scale) * 10.0)
	var layers := 7
	for i in range(layers, 0, -1):
		var f: float = float(i) / float(layers)
		var col: Color = COL_FACE_LIGHT.lerp(COL_FACE, 1.0 - f * 0.9).lerp(COL_FACE_DARK, pow(1.0 - f, 2.0) * 0.35)
		draw_circle(face_c, face_r * f, col)
	# 4) 금색 테두리 (굵은 링 + 하이라이트)
	draw_arc(c, rim_r * 0.90, 0.0, TAU, 64, COL_RIM, rim_r * 0.10, true)
	draw_arc(c, rim_r * 0.955, PI * 1.05, PI * 1.55, 24, Color(1.0, 0.94, 0.72, 0.85), rim_r * 0.035, true)
	draw_arc(c, rim_r * 0.845, 0.0, TAU, 64, Color(0.36, 0.24, 0.12, 0.5), 2.4, true)
	# 5) 금색 못 장식 8개
	for i in range(8):
		var a: float = float(i) / 8.0 * TAU + PI * 0.125
		var dp := c + Vector2(cos(a), sin(a)) * rim_r * 0.90
		draw_circle(dp, rim_r * 0.040, COL_RIM_DARK)
		draw_circle(dp + Vector2(-1, -1), rim_r * 0.026, Color("ffe9a8"))
	# 6) 가죽 박음질 (점선 원)
	for i in range(28):
		var a0: float = float(i) / 28.0 * TAU
		var a1: float = a0 + TAU / 56.0
		draw_arc(face_c, face_r * 0.86, a0, a1, 4, Color(1.0, 0.95, 0.85, 0.28), 2.2, true)
	# 7) 별 문양 (8각 별 + 가운데 별)
	var star_c := face_c + Vector2(0, -2.0)
	var star_col := Color(1.0, 0.81, 0.36, 0.88)
	draw_colored_polygon(UiKit.star_points(star_c, face_r * 0.44, 0.42, 8, -PI * 0.5), star_col)
	draw_colored_polygon(UiKit.star_points(star_c, face_r * 0.24, 0.45, 4, -PI * 0.5), Color("fff4d6"))
	# 8) 눌림·놓침·빛
	if _dim > 0.0:
		draw_circle(c + Vector2(0, 6.0), rim_r * 1.02, Color(0.05, 0.05, 0.13, 0.5 * _dim))
	if _glow > 0.0:
		draw_arc(c, rim_r * 1.03, 0.0, TAU, 64, Color(1.0, 0.88, 0.5, 0.5 * _glow), 5.0, true)
	# 9) 파문 (금색/민트 링)
	for rp in _ripples:
		var col2: Color = rp["col"]
		col2.a = clampf(float(rp["alpha"]), 0.0, 1.0)
		draw_arc(c + Vector2(0, 4.0), float(rp["r"]), 0.0, TAU, 64, col2, float(rp["w"]), true)
	# 10) 별가루
	for sp in _sparkles:
		var t: float = float(sp["age"]) / float(sp["life"])
		var col3: Color = sp["col"]
		col3.a = clampf(1.0 - t, 0.0, 1.0)
		var p: Vector2 = c + Vector2(0, -4.0) + (sp["pos"] as Vector2)
		draw_colored_polygon(UiKit.star_points(p, float(sp["size"]) * (1.0 - 0.4 * t), 0.42, 4), col3)

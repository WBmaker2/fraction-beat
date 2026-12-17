class_name Backdrop
extends Control
# 밤하늘 + 별빛 시계탑 + 광장 배경 (코드 벡터). 타이틀("title")과 무대("stage")가 함께 쓴다.
# 움직임 줄이기면 별 반짝임·시계 초침·시계탑 빛 맥동을 멈춘다. (배경만 움직이고 수직선·악보는 고정)

var variant: String = "stage"
var clock_progress: float = 0.0   # 0..1 — 분침 위치 (곡 진행에 따라)
var tower_glow: float = 0.55      # 0..1 — 종·별빛 밝기 (곡 진행/클리어)
var tower_x_ratio: float = 0.845
var floor_y_ratio: float = 0.80
var _stars: Array = []
var _t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_stars()
	set_process(not SettingsData.reduced_motion)
	if not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)
	if not resized.is_connected(queue_redraw):
		resized.connect(queue_redraw)
	queue_redraw()

func _on_settings_changed() -> void:
	set_process(not SettingsData.reduced_motion)
	queue_redraw()

func _build_stars() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	for i in range(86):
		_stars.append({
			"x": rng.randf_range(0.01, 0.99),
			"y": rng.randf_range(0.02, 0.72),
			"r": rng.randf_range(0.9, 2.5),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.6, 1.9),
			"kind": i % 5,
			"big": i % 11 == 0,
		})

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _sky_color_at(y_ratio: float) -> Color:
	var top := Color("0f1229")
	var mid := Color("171a35")
	var bot := Color("232a5e")
	if y_ratio < 0.55:
		return top.lerp(mid, clampf(y_ratio / 0.55, 0.0, 1.0))
	return mid.lerp(bot, clampf((y_ratio - 0.55) / 0.45, 0.0, 1.0))

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 4.0 or h < 4.0:
		return
	var motion_on: bool = not SettingsData.reduced_motion
	# 1) 하늘 그라데이션 (띠 14개)
	var bands := 14
	for i in range(bands):
		var y0: float = h * float(i) / float(bands)
		var y1: float = h * float(i + 1) / float(bands) + 1.0
		var c: Color = _sky_color_at(float(i) / float(bands - 1))
		draw_rect(Rect2(0, y0, w, y1 - y0), c)
	# 2) 달 (왼쪽 위 초승달)
	var moon_c := Vector2(w * 0.115, h * 0.135)
	var moon_r: float = clampf(h * 0.05, 28.0, 46.0)
	draw_circle(moon_c, moon_r * 2.1, Color(1.0, 0.81, 0.36, 0.055))
	draw_circle(moon_c, moon_r * 1.45, Color(1.0, 0.81, 0.36, 0.06))
	draw_circle(moon_c, moon_r, Color("fff1c4"))
	draw_circle(moon_c + Vector2(moon_r * 0.42, -moon_r * 0.22), moon_r * 0.88, _sky_color_at(0.14))
	# 3) 별
	for star in _stars:
		var sx: float = float(star["x"]) * w
		var sy: float = float(star["y"]) * h
		if variant == "stage" and sy > h * 0.55:
			continue
		var sr: float = float(star["r"])
		var tw: float = 0.65
		if motion_on:
			tw = 0.45 + 0.55 * (0.5 + 0.5 * sin(_t * float(star["speed"]) + float(star["phase"])))
		var col: Color = Color("fff4d6")
		match int(star["kind"]):
			1: col = Color("ffe3a3")
			2: col = Color("bfe9ff")
			3: col = Color("7ef0c0")
			4: col = Color("d7c8ff")
		col.a = 0.35 + 0.55 * tw
		draw_circle(Vector2(sx, sy), sr, col)
		if bool(star["big"]):
			var arm: float = sr * 3.6
			var c2 := Color(col.r, col.g, col.b, col.a * 0.55)
			draw_line(Vector2(sx - arm, sy), Vector2(sx + arm, sy), c2, 1.2, true)
			draw_line(Vector2(sx, sy - arm), Vector2(sx, sy + arm), c2, 1.2, true)
	# 4) 구름 띠 (아주 옅게)
	for i in range(3):
		var cx: float = w * (0.18 + 0.31 * float(i)) + (sin(_t * 0.07 + float(i)) * 14.0 if motion_on else 0.0)
		var cy: float = h * (0.27 + 0.05 * float(i))
		draw_circle(Vector2(cx, cy), 46.0, Color(0.55, 0.6, 0.9, 0.035))
		draw_circle(Vector2(cx + 44.0, cy + 6.0), 34.0, Color(0.55, 0.6, 0.9, 0.03))
		draw_circle(Vector2(cx - 40.0, cy + 8.0), 30.0, Color(0.55, 0.6, 0.9, 0.03))
	# 5) 별빛 시계탑
	var tower_scale: float = 1.55 if variant == "title" else 1.22
	var base_y: float = h * (floor_y_ratio - 0.01)
	if variant == "title":
		base_y = h * 0.86
	_draw_clock_tower(Vector2(w * tower_x_ratio, base_y), tower_scale, motion_on)
	# 6) 광장 바닥
	var floor_y: float = h * (floor_y_ratio if variant == "stage" else 0.86)
	var floor_top := Color("232a55")
	var floor_bot := Color("12142b")
	for i in range(5):
		var y0f: float = floor_y + (h - floor_y) * float(i) / 5.0
		var y1f: float = floor_y + (h - floor_y) * float(i + 1) / 5.0 + 1.0
		draw_rect(Rect2(0, y0f, w, y1f - y0f), floor_top.lerp(floor_bot, float(i) / 4.0))
	draw_line(Vector2(0, floor_y), Vector2(w, floor_y), Color(1.0, 0.81, 0.36, 0.22), 2.0)
	# 광장 타일 결
	for i in range(1, 9):
		var tx: float = w * float(i) / 9.0
		draw_line(Vector2(tx, floor_y + 6.0), Vector2(tx + (tx - w * 0.5) * 0.10, h), Color(1.0, 0.95, 0.85, 0.035), 1.5)
	# 무대 중앙 은은한 원형 빛
	if variant == "stage":
		var stage_c := Vector2(w * 0.5, h * 0.585)
		draw_circle(stage_c, minf(w, h) * 0.46, Color(1.0, 0.81, 0.36, 0.03))
		draw_arc(stage_c, minf(w, h) * 0.40, 0.0, TAU, 64, Color(1.0, 0.81, 0.36, 0.05), 2.0, true)

func _draw_clock_tower(base: Vector2, ts: float, motion_on: bool) -> void:
	var body_w_top: float = 64.0 * ts
	var body_w_bot: float = 86.0 * ts
	var body_h: float = 250.0 * ts
	var top_y: float = base.y - body_h
	# 뒤쪽 빛무리
	var glow_a: float = 0.05 + 0.10 * clampf(tower_glow, 0.0, 1.0)
	if motion_on:
		glow_a += 0.025 * sin(_t * 1.6)
	draw_circle(Vector2(base.x, top_y + 64.0 * ts), 150.0 * ts, Color(1.0, 0.81, 0.36, glow_a))
	# 탑 몸통 (아래가 넓은 사각형)
	var body_col := Color("1b1f45")
	var edge_col := Color("2d3470")
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - body_w_top * 0.5, top_y),
		Vector2(base.x + body_w_top * 0.5, top_y),
		Vector2(base.x + body_w_bot * 0.5, base.y),
		Vector2(base.x - body_w_bot * 0.5, base.y),
	]), body_col)
	draw_line(Vector2(base.x - body_w_top * 0.5, top_y), Vector2(base.x - body_w_bot * 0.5, base.y), edge_col, 2.0 * ts)
	draw_line(Vector2(base.x + body_w_top * 0.5, top_y), Vector2(base.x + body_w_bot * 0.5, base.y), edge_col, 2.0 * ts)
	# 처마 장식
	draw_rect(Rect2(base.x - body_w_top * 0.5 - 10.0 * ts, top_y - 8.0 * ts, body_w_top + 20.0 * ts, 10.0 * ts), Color("2a3168"))
	# 지붕 뾰족탑
	var roof_tip := Vector2(base.x, top_y - 96.0 * ts)
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - body_w_top * 0.5 - 14.0 * ts, top_y - 6.0 * ts),
		roof_tip,
		Vector2(base.x + body_w_top * 0.5 + 14.0 * ts, top_y - 6.0 * ts),
	]), Color("262a5e"))
	draw_line(Vector2(base.x, top_y - 10.0 * ts), roof_tip, Color("3a418c"), 2.0 * ts)
	# 꼭대기 별 (tower_glow에 따라 밝아짐)
	var tip_star_c := roof_tip + Vector2(0, -10.0 * ts)
	var star_col := Color(1.0, 0.81, 0.36, 0.45 + 0.55 * clampf(tower_glow, 0.0, 1.0))
	draw_circle(tip_star_c, 16.0 * ts, Color(1.0, 0.81, 0.36, 0.10 + 0.14 * tower_glow))
	draw_colored_polygon(UiKit.star_points(tip_star_c, 11.0 * ts, 0.45, 5), star_col)
	# 시계 문자판
	var face_c := Vector2(base.x, top_y + 62.0 * ts)
	var face_r: float = 46.0 * ts
	draw_circle(face_c, face_r + 8.0 * ts, Color("2c326b"))
	draw_circle(face_c, face_r + 4.0 * ts, Color("ffcf5c"))
	draw_circle(face_c, face_r, Color("fff4d6"))
	# 12눈금
	for i in range(12):
		var ang: float = float(i) / 12.0 * TAU - PI * 0.5
		var dir_v := Vector2(cos(ang), sin(ang))
		var inner: float = face_r * (0.74 if i % 3 != 0 else 0.66)
		draw_line(face_c + dir_v * inner, face_c + dir_v * (face_r * 0.92), Color("2a2340"), (2.6 if i % 3 == 0 else 1.4) * ts, true)
	# 시계 바늘: 분침은 곡 진행(clock_progress), 시침은 12시간 비율
	var prog: float = fposmod(clock_progress, 1.0)
	var minute_ang: float = prog * TAU - PI * 0.5
	var hour_ang: float = (prog * 12.0) * TAU / 12.0 - PI * 0.5 + PI * 0.5
	draw_line(face_c, face_c + Vector2(cos(minute_ang), sin(minute_ang)) * face_r * 0.78, Color("2a2340"), 4.0 * ts, true)
	draw_line(face_c, face_c + Vector2(cos(hour_ang), sin(hour_ang)) * face_r * 0.46, Color("d9594c"), 5.0 * ts, true)
	draw_circle(face_c, 5.0 * ts, Color("ffcf5c"))
	# 종 아치 (시계 아래)
	var bell_c := Vector2(base.x, top_y + 142.0 * ts)
	var bell_col := Color(1.0, 0.81, 0.36, 0.35 + 0.6 * clampf(tower_glow, 0.0, 1.0))
	draw_arc(bell_c, 22.0 * ts, PI, TAU, 20, Color("2c326b"), 6.0 * ts, true)
	draw_colored_polygon(PackedVector2Array([
		bell_c + Vector2(-11.0 * ts, 14.0 * ts),
		bell_c + Vector2(-7.0 * ts, -6.0 * ts),
		bell_c + Vector2(0.0, -12.0 * ts),
		bell_c + Vector2(7.0 * ts, -6.0 * ts),
		bell_c + Vector2(11.0 * ts, 14.0 * ts),
	]), bell_col)
	draw_circle(bell_c + Vector2(0, 17.0 * ts), 4.0 * ts, bell_col)
	# 아치 창문들
	var win_col := Color(1.0, 0.86, 0.55, 0.22 + 0.5 * clampf(tower_glow, 0.0, 1.0))
	for i in range(2):
		var wy: float = top_y + (190.0 + 38.0 * float(i)) * ts
		var ww: float = 12.0 * ts
		draw_rect(Rect2(base.x - ww * 0.5, wy, ww, 22.0 * ts), win_col)
		draw_arc(Vector2(base.x, wy), ww * 0.5, PI, TAU, 12, win_col, 2.0 * ts, true)
	# 좌우 작은 탑
	for side in [-1.0, 1.0]:
		var sx: float = base.x + side * (body_w_bot * 0.5 + 28.0 * ts)
		var sh: float = 150.0 * ts
		draw_rect(Rect2(sx - 20.0 * ts, base.y - sh, 40.0 * ts, sh), Color("191d40"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx - 26.0 * ts, base.y - sh),
			Vector2(sx, base.y - sh - 54.0 * ts),
			Vector2(sx + 26.0 * ts, base.y - sh),
		]), Color("222655"))
		draw_rect(Rect2(sx - 6.0 * ts, base.y - sh + 28.0 * ts, 12.0 * ts, 20.0 * ts), Color(1.0, 0.86, 0.55, 0.18 + 0.35 * clampf(tower_glow, 0.0, 1.0)))
	# 계단
	for i in range(4):
		var sw: float = body_w_bot + 36.0 * ts + float(i) * 46.0 * ts
		draw_rect(Rect2(base.x - sw * 0.5, base.y - 4.0 * ts + float(i) * 7.0 * ts, sw, 7.0 * ts), Color("20254f").lightened(0.03 * float(i)))

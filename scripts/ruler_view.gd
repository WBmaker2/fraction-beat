class_name RulerView
extends Control
# 수직선(0~1) 눈금자 — 크림색 패널 + 곡별 격자 눈금·라벨(세로형 분수) + 흐르는 재생헤드
# + 통과한 조각 채움 + 경계 히트 반짝임 + 놓친 경계 고스트 + 헛탭 위치 표시.
# 원칙: 경계는 치기 전에 그리지 않는다. (연습 모드·Teach 가이드 마디에서만 반투명 고스트)
# 이 컨트롤은 어떤 연출로도 흔들리지 않는다 (판정선 고정).

const FONT_PATH := "res://assets/fonts/NotoSansKR-Regular.ttf"
const COL_PANEL := Color("fff4d6")
const COL_PANEL_EDGE := Color("ffcf5c")
const COL_INK := Color("2a2340")
const COL_TRACK := Color("e3d2ab")
const COL_PROGRESS := Color("cdb98d")
const COL_PLAYHEAD := Color("e0a12f")
const COL_MISS := Color("d9534f")
const COL_STRAY := Color("e8657c")

const PAD_X := 48.0
const TRACK_Y := 44.0
const TRACK_W := 14.0

var grid_n: int = 4
var show_ticks: bool = true
var tick_labels: Dictionary = {}
var _font: Font

# 현재 마디 상태
var boundaries: Array = []        # [[n,d], ...]
var boundary_fracs: Array = []    # [float, ...] 0..1
var boundary_ticks: Array = []    # [int, ...]
var piece_colors: Array = []      # [Color, ...] 경계 i에서 끝나는 조각의 색
var filled_count: int = 0         # 앞에서부터 채워진 조각 수
var guide_on: bool = false
var _flashes: Array = []          # {"idx": int, "age": float, "col": Color}
var _miss_marks: Array = []       # [int boundary_index]
var _stray: Dictionary = {}       # {"tap_p": float, "target_p": float, "age": float, "ticks": int}
var _playhead_p: float = 0.0
var _playhead_active: bool = false
var _t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load(FONT_PATH) as Font
	if _font == null:
		_font = ThemeDB.fallback_font
	if not SettingsData.changed.is_connected(queue_redraw):
		SettingsData.changed.connect(queue_redraw)
	set_process(true)
	queue_redraw()

func configure(song: Dictionary) -> void:
	grid_n = maxi(2, int(song.get("grid_n", 4)))
	show_ticks = bool(song.get("show_ticks", true))
	tick_labels = {}
	var raw: Variant = song.get("tick_labels", [])
	if typeof(raw) == TYPE_ARRAY:
		for item in (raw as Array):
			if typeof(item) == TYPE_DICTIONARY:
				tick_labels[int((item as Dictionary).get("tick", -1))] = str((item as Dictionary).get("text", ""))
	_clear_measure()
	queue_redraw()

func _clear_measure() -> void:
	boundaries = []
	boundary_fracs = []
	boundary_ticks = []
	piece_colors = []
	filled_count = 0
	_flashes = []
	_miss_marks = []
	_stray = {}
	_playhead_p = 0.0
	_playhead_active = false

## 현재 마디 상태(flow.measure_state)로 눈금자를 새로 세팅한다.
func set_measure(ms: Dictionary, guide: bool) -> void:
	_clear_measure()
	if ms.is_empty():
		queue_redraw()
		return
	boundaries = (ms.get("boundaries", []) as Array).duplicate(true)
	var solved: Array = ms.get("solved", [])
	var hc: bool = SettingsData.high_contrast
	for i in range(boundaries.size()):
		var b: Array = boundaries[i]
		boundary_fracs.append(Frac.to_float(int(b[0]), int(b[1])))
		boundary_ticks.append(JudgeRules.boundary_tick(b, grid_n))
		# 경계 i에서 끝나는 조각 = solved[i]
		if i < solved.size():
			var p: Array = solved[i]
			piece_colors.append(UiKit.piece_color(int(p[0]), int(p[1]), hc))
		else:
			piece_colors.append(UiKit.piece_color(1, 1, hc))
	guide_on = guide
	queue_redraw()

func set_playhead(p: float, active: bool) -> void:
	_playhead_p = clampf(p, 0.0, 1.0)
	_playhead_active = active
	queue_redraw()

func fill_to(boundary_index: int, grade: String) -> void:
	if boundary_index < 0:
		return
	if boundary_index + 1 > filled_count:
		filled_count = boundary_index + 1
	if boundary_index < piece_colors.size():
		var col: Color = piece_colors[boundary_index]
		if grade == "good":
			col = col.lightened(0.15)
		if not SettingsData.reduced_motion:
			_flashes.append({"idx": boundary_index, "age": 0.0, "col": col})
	queue_redraw()

func add_miss(boundary_index: int) -> void:
	if boundary_index >= 0 and not _miss_marks.has(boundary_index):
		_miss_marks.append(boundary_index)
	queue_redraw()

## 헛탭 표시: tap_p = 두드린 마디 로컬 위치(0..1, 현재 마디 기준), target_p = 대상 경계 위치(0..1, 현재 마디 기준으로 환산)
func mark_stray(tap_p: float, target_frac: float) -> void:
	_stray = {"tap_p": clampf(tap_p, 0.0, 1.0), "target_p": clampf(target_frac, 0.0, 1.0), "age": 0.0}
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	var changed := false
	for i in range(_flashes.size() - 1, -1, -1):
		(_flashes[i] as Dictionary)["age"] = float((_flashes[i] as Dictionary)["age"]) + delta
		if float((_flashes[i] as Dictionary)["age"]) > 0.55:
			_flashes.remove_at(i)
		changed = true
	if not _stray.is_empty():
		_stray["age"] = float(_stray["age"]) + delta
		if float(_stray["age"]) > 1.6:
			_stray = {}
		changed = true
	if changed or (guide_on and not SettingsData.reduced_motion):
		queue_redraw()

func _x_of(frac: float, x0: float, x1: float) -> float:
	return x0 + (x1 - x0) * clampf(frac, 0.0, 1.0)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 80.0 or h < 40.0 or _font == null:
		return
	var x0: float = PAD_X
	var x1: float = w - PAD_X
	var ty: float = TRACK_Y
	var hc: bool = SettingsData.high_contrast
	# 패널 그림자 + 크림 눈금자 + 금색 테두리
	var sb_shadow := StyleBoxFlat.new()
	sb_shadow.bg_color = Color(0.02, 0.02, 0.08, 0.35)
	sb_shadow.set_corner_radius_all(24)
	draw_style_box(sb_shadow, Rect2(0, 6, w, h))
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.border_color = COL_PANEL_EDGE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	draw_style_box(sb, Rect2(0, 0, w, h))
	# 안쪽 위 하이라이트
	draw_line(Vector2(24, 5), Vector2(w - 24, 5), Color(1, 1, 1, 0.65), 2.0, true)
	# 트랙(눈금자 홈)
	draw_line(Vector2(x0, ty), Vector2(x1, ty), COL_TRACK, TRACK_W, true)
	draw_circle(Vector2(x0, ty), TRACK_W * 0.5, COL_TRACK)
	draw_circle(Vector2(x1, ty), TRACK_W * 0.5, COL_TRACK)
	# 재생 진행 막대(흐르는 정도만 — 경계 정보 없음)
	if _playhead_active and _playhead_p > 0.0:
		var px: float = _x_of(_playhead_p, x0, x1)
		draw_line(Vector2(x0, ty), Vector2(px, ty), COL_PROGRESS, TRACK_W, true)
	# 통과한 조각 채움 (경계별 색)
	for i in range(mini(filled_count, boundaries.size())):
		var start_frac: float = 0.0 if i == 0 else float(boundary_fracs[i - 1])
		var end_frac: float = float(boundary_fracs[i])
		var sx: float = _x_of(start_frac, x0, x1)
		var ex: float = _x_of(end_frac, x0, x1)
		var col: Color = piece_colors[i]
		draw_line(Vector2(sx, ty), Vector2(ex, ty), col, TRACK_W, true)
		draw_circle(Vector2(sx, ty), TRACK_W * 0.5, col)
		draw_circle(Vector2(ex, ty), TRACK_W * 0.5, col)
		draw_circle(Vector2(ex, ty), 8.5, col.darkened(0.25))
		draw_circle(Vector2(ex, ty), 5.5, Color.WHITE)
	# 눈금
	for k in range(grid_n + 1):
		var is_end: bool = k == 0 or k == grid_n
		if not show_ticks and not is_end:
			continue
		var tx: float = x0 + (x1 - x0) * float(k) / float(grid_n)
		var has_label: bool = tick_labels.has(k)
		var tick_top: float = ty - (21.0 if has_label else 10.0)
		var tick_bot: float = ty + (21.0 if has_label else 10.0)
		var tick_col: Color = Color(COL_INK.r, COL_INK.g, COL_INK.b, 0.85 if has_label else 0.38)
		draw_line(Vector2(tx, tick_top), Vector2(tx, tick_bot), tick_col, 2.6 if has_label else 1.8, true)
	# 라벨 (세로형 분수 또는 숫자)
	for k in tick_labels.keys():
		var kk: int = int(k)
		if kk < 0 or kk > grid_n:
			continue
		if not show_ticks and kk != 0 and kk != grid_n:
			continue
		var lx: float = x0 + (x1 - x0) * float(kk) / float(grid_n)
		_draw_tick_label(lx, ty + 27.0, str(tick_labels[k]), hc)
	# 가이드 고스트 (연습 모드·Teach 가이드 마디에서만)
	if guide_on:
		var pulse: float = 0.55
		if not SettingsData.reduced_motion:
			pulse = 0.45 + 0.25 * (0.5 + 0.5 * sin(_t * 5.0))
		for i in range(boundaries.size()):
			if i < filled_count or _miss_marks.has(i):
				continue
			var gx: float = _x_of(float(boundary_fracs[i]), x0, x1)
			var gcol: Color = piece_colors[i]
			gcol.a = pulse
			_dashed_vline(Vector2(gx, ty - 30.0), Vector2(gx, ty + 24.0), gcol, 3.0, 6.0)
			draw_circle(Vector2(gx, ty), 8.0, COL_PANEL)
			draw_arc(Vector2(gx, ty), 8.0, 0.0, TAU, 20, Color(gcol.r, gcol.g, gcol.b, 0.95), 3.0, true)
	# 놓친 경계 고스트 (그 마디 동안 유지)
	for mi in _miss_marks:
		var idx: int = int(mi)
		if idx < 0 or idx >= boundary_fracs.size():
			continue
		var mx: float = _x_of(float(boundary_fracs[idx]), x0, x1)
		_dashed_vline(Vector2(mx, ty - 32.0), Vector2(mx, ty + 24.0), COL_MISS, 3.0, 5.0)
		draw_circle(Vector2(mx, ty), 9.0, COL_PANEL)
		draw_arc(Vector2(mx, ty), 9.0, 0.0, TAU, 22, COL_MISS, 3.2, true)
		var cs: float = 5.5
		draw_line(Vector2(mx - cs, ty - 27.0 - cs), Vector2(mx + cs, ty - 27.0 + cs), COL_MISS, 3.0, true)
		draw_line(Vector2(mx - cs, ty - 27.0 + cs), Vector2(mx + cs, ty - 27.0 - cs), COL_MISS, 3.0, true)
	# 헛탭 표시 (두드린 위치 + 대상 경계)
	if not _stray.is_empty():
		var age: float = float(_stray["age"])
		var a: float = clampf(1.0 - (age - 1.0) / 0.6, 0.0, 1.0)
		var tap_x: float = _x_of(float(_stray["tap_p"]), x0, x1)
		var tgt_x: float = _x_of(float(_stray["target_p"]), x0, x1)
		var scol := Color(COL_STRAY.r, COL_STRAY.g, COL_STRAY.b, a)
		# 두드린 위치: 위쪽 삼각형 + 짧은 선
		draw_colored_polygon(PackedVector2Array([
			Vector2(tap_x, ty - 16.0), Vector2(tap_x - 7.0, ty - 29.0), Vector2(tap_x + 7.0, ty - 29.0),
		]), scol)
		draw_line(Vector2(tap_x, ty - 16.0), Vector2(tap_x, ty), scol, 2.6, true)
		# 대상 경계까지 점선
		if absf(tgt_x - tap_x) > 2.0:
			_dashed_hline(Vector2(minf(tap_x, tgt_x), ty + 26.0), Vector2(maxf(tap_x, tgt_x), ty + 26.0), scol, 2.2, 5.0)
	# 경계 히트 반짝임
	for fl in _flashes:
		var idx2: int = int(fl["idx"])
		if idx2 < 0 or idx2 >= boundary_fracs.size():
			continue
		var age2: float = float(fl["age"])
		var t: float = clampf(age2 / 0.55, 0.0, 1.0)
		var fx: float = _x_of(float(boundary_fracs[idx2]), x0, x1)
		var fcol: Color = fl["col"]
		fcol.a = (1.0 - t) * 0.9
		draw_arc(Vector2(fx, ty), 10.0 + 26.0 * t, 0.0, TAU, 28, fcol, 4.0 * (1.0 - t) + 1.0, true)
	# 재생헤드 (금색 세로선 + 손잡이)
	if _playhead_active:
		var phx: float = _x_of(_playhead_p, x0, x1)
		draw_line(Vector2(phx, 13.0), Vector2(phx, h - 12.0), Color(COL_PLAYHEAD.r, COL_PLAYHEAD.g, COL_PLAYHEAD.b, 0.30), 8.0, true)
		draw_line(Vector2(phx, ty - 33.0), Vector2(phx, ty + 25.0), COL_PLAYHEAD, 4.0, true)
		draw_circle(Vector2(phx, ty), 11.0, COL_PLAYHEAD)
		draw_circle(Vector2(phx, ty), 5.0, Color("fff4d6"))

func _draw_tick_label(cx: float, top: float, text: String, hc: bool) -> void:
	var col: Color = COL_INK if not hc else Color("111122")
	if text.contains("/"):
		var parts := text.split("/")
		if parts.size() != 2:
			return
		var fs := 18
		var nw: float = _font.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var dw: float = _font.get_string_size(parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var asc: float = _font.get_ascent(fs)
		var num_y: float = top + asc - 1.0
		draw_string(_font, Vector2(cx - nw * 0.5, num_y), parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		var line_y: float = top + 22.0
		draw_line(Vector2(cx - 14.0, line_y), Vector2(cx + 14.0, line_y), col, 2.2, true)
		draw_string(_font, Vector2(cx - dw * 0.5, line_y + asc + 2.0), parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	else:
		var fs2 := 22
		var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var asc2: float = _font.get_ascent(fs2)
		draw_string(_font, Vector2(cx - tw * 0.5, top + asc2 + 8.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, col)

func _dashed_vline(a: Vector2, b: Vector2, col: Color, width: float, dash: float) -> void:
	var total: float = b.y - a.y
	if total <= 0.0:
		return
	var pos := 0.0
	while pos < total:
		var seg: float = minf(dash, total - pos)
		draw_line(Vector2(a.x, a.y + pos), Vector2(a.x, a.y + pos + seg), col, width, true)
		pos += dash * 2.0

func _dashed_hline(a: Vector2, b: Vector2, col: Color, width: float, dash: float) -> void:
	var total: float = b.x - a.x
	if total <= 0.0:
		return
	var pos := 0.0
	while pos < total:
		var seg: float = minf(dash, total - pos)
		draw_line(Vector2(a.x + pos, a.y), Vector2(a.x + pos + seg, a.y), col, width, true)
		pos += dash * 2.0

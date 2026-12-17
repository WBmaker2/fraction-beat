extends Node
# Feel — 게임 필 래퍼 (자동 로드)
# Spark·GodotxLabelUp·Juice·PulseLiteUI API는 이 파일 안에서만 직접 호출한다.
# 다른 스크립트는 Feel.*만 호출한다. 움직임 줄이기(SettingsData.reduced_motion)이면
# 파티클·흔들림·플래시·플로팅 텍스트를 끄고 소리와 HUD 텍스트만 남긴다.
# 선행 프로젝트 fraction-gems/scripts/feel.gd·fractional-spire/scripts/feel.gd 패턴을 재사용했다.
# 원칙: 수직선(판정선)·악보 레이어는 어떤 연출로도 흔들지 않는다.

const FONT_PATH := "res://assets/fonts/NotoSansKR-Regular.ttf"
const SFX_DRUM := "res://sounds/drum_hit.ogg"
const SFX_COUNT := "res://sounds/count_click.ogg"
const SFX_MISS := "res://sounds/miss_tok.ogg"
const SFX_COMPLETE := "res://sounds/measure_complete.ogg"
const SFX_BELL := "res://sounds/bell_chime.ogg"
const SFX_STRAY := "res://sounds/stray_bonk.ogg"

const COL_MINT := Color("7ef0c0")
const COL_GOLD := Color("ffcf5c")
const COL_CREAM := Color("fff4d6")
const COL_CORAL := Color("ff8f7a")
const COL_PURPLE := Color("b7a4ff")

var _style_perfect: GodotxLabelUpStyle
var _style_good: GodotxLabelUpStyle
var _style_miss: GodotxLabelUpStyle
var _style_fill: GodotxLabelUpStyle
var _style_big: GodotxLabelUpStyle
var _style_error: GodotxLabelUpStyle
var _style_info: GodotxLabelUpStyle

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if has_node("/root/PulseLiteUI"):
		var pulse := get_node("/root/PulseLiteUI")
		if "bus" in pulse:
			pulse.set("bus", &"SFX")
	_build_styles()

func _make_style(font_size: int, color: Color, outline: int, duration: float = 0.95, distance: float = 58.0) -> GodotxLabelUpStyle:
	var s := GodotxLabelUpStyle.new()
	var res: Resource = load(FONT_PATH)
	if res is Font:
		s.font = res as Font
	s.font_size = font_size
	s.font_color = color
	s.outline_size = outline
	s.outline_color = Color(0.06, 0.05, 0.14, 0.95)
	s.duration = duration
	s.distance = distance
	s.appear_animation = GodotxLabelUpEnums.AppearAnimation.SCALE_IN
	s.exit_animation = GodotxLabelUpEnums.ExitAnimation.FADE_OUT
	return s

func _build_styles() -> void:
	_style_perfect = _make_style(34, COL_GOLD, 5, 0.72, 34.0)
	_style_good = _make_style(31, COL_MINT, 4, 0.72, 32.0)
	_style_miss = _make_style(26, COL_CORAL, 4, 0.9, 28.0)
	_style_fill = _make_style(19, COL_CREAM, 3, 0.62, 22.0)
	_style_big = _make_style(42, COL_GOLD, 6, 1.2, 50.0)
	_style_error = _make_style(21, Color("ffd9c9"), 3, 1.0, 28.0)
	_style_info = _make_style(20, COL_PURPLE, 3, 0.8, 26.0)

func effects_on() -> bool:
	return not SettingsData.reduced_motion

# --- PulseLite UI / Audio ---

func wire_buttons(root: Node) -> void:
	if root != null and has_node("/root/PulseLiteUI"):
		PulseLiteUI.wire_buttons(root)

func sfx(event: StringName, volume_offset_db: float = 0.0) -> void:
	if has_node("/root/PulseLiteUI"):
		PulseLiteUI.play(event, volume_offset_db)

func play_sound(path: String, pitch: float = 1.0, volume: float = 0.8) -> void:
	if has_node("/root/Audio"):
		Audio.play(path, true, pitch, volume)

# --- 기본 효과 (모두 이 파일 안에서만 플러그인 호출) ---

func burst(pos: Vector2, preset_or_cfg: Variant = "spark", overrides: Dictionary = {}) -> void:
	if not effects_on():
		return
	if typeof(preset_or_cfg) == TYPE_DICTIONARY:
		Spark.burst(pos, (preset_or_cfg as Dictionary).duplicate())
		return
	var preset: String = str(preset_or_cfg)
	if overrides.is_empty():
		Spark.burst(pos, preset)
	else:
		var cfg: Dictionary = Spark.base.duplicate()
		var preset_value: Variant = Spark.presets.get(preset, {})
		if typeof(preset_value) == TYPE_DICTIONARY:
			cfg.merge(preset_value as Dictionary, true)
		cfg.merge(overrides, true)
		Spark.burst(pos, cfg)

func confetti_at(pos: Vector2, spread_x: float = 0.0) -> void:
	if not effects_on():
		return
	Spark.burst(pos + Vector2(-spread_x, 0.0), "confetti")
	if spread_x > 0.0:
		Spark.burst(pos + Vector2(spread_x, 0.0), "confetti")

func flash(node: CanvasItem, color: Color = Color(2.2, 2.0, 1.6, 1)) -> void:
	if not effects_on() or node == null:
		return
	Juice.flash(node, color)

func pop(node: Node, scale_mult: float = 1.18) -> void:
	if not effects_on() or node == null:
		return
	Juice.pop(node, scale_mult)

func trail_dash(node: CanvasItem, color: Color = Color(1.0, 0.81, 0.36, 0.5)) -> void:
	if not effects_on() or node == null:
		return
	if has_node("/root/Trail"):
		Trail.dash(node, 5, {"color": color, "lifetime": 0.28, "scale_end": 0.7})

func _pop(pos: Vector2, text: String, style: GodotxLabelUpStyle) -> void:
	if not effects_on() or style == null:
		return
	GodotxLabelUp.show(pos, text, style)

## 떠 있는 플로팅 텍스트를 모두 지운다 (결과 오버레이가 열릴 때 겹침 방지)
func clear_pops() -> void:
	if has_node("/root/GodotxLabelUp"):
		GodotxLabelUp.clear_all()

func pop_text(pos: Vector2, text: String, kind: String = "info") -> void:
	var style: GodotxLabelUpStyle = _style_info
	match kind:
		"perfect": style = _style_perfect
		"good": style = _style_good
		"miss": style = _style_miss
		"fill": style = _style_fill
		"big": style = _style_big
		"error": style = _style_error
	_pop(pos, text, style)

# --- 게임 순간별 연출 ---

## 카운트인 클릭 (n = 1..4, 마지막은 조금 높게)
func count_tick(n: int, is_resume: bool = false) -> void:
	play_sound(SFX_COUNT, 0.88 + 0.06 * float(clampi(n, 1, 4)), 0.7)

## 경계 히트: 별북 소리 + 판정 문구 + 작은 반짝임
## pop_pos = 판정 문구가 떠오를 기준점(수직선 아래쪽), burst_pos = 반짝임 위치(수직선 경계)
func boundary_hit(burst_pos: Vector2, kind: String, main_text: String, fill_text: String = "", pop_pos: Vector2 = Vector2.INF) -> void:
	var pitch := 1.0 if kind == "perfect" else 0.88
	play_sound(SFX_DRUM, pitch, 0.78 if kind == "perfect" else 0.66)
	if kind == "perfect":
		sfx(&"coin_pickup", -12.0)
		burst(burst_pos, "pickup", {"color": COL_GOLD, "color2": Color(1.0, 0.85, 0.4, 0.0), "amount": 18, "speed": 170.0})
	else:
		burst(burst_pos, "pickup", {"color": COL_MINT, "color2": Color(0.5, 0.95, 0.75, 0.0), "amount": 10, "speed": 130.0})
	var anchor: Vector2 = burst_pos if pop_pos == Vector2.INF else pop_pos
	_pop(anchor, main_text, _style_perfect if kind == "perfect" else _style_good)
	if not fill_text.is_empty():
		_pop(anchor + Vector2(0, 24), fill_text, _style_fill)

## 마디 완성: 별가루 + 딸깍 소리 (문구는 무대의 배너 패널 하나가 맡는다 — 글자 겹침 방지)
func measure_complete(banner_center: Vector2, confetti_pos: Vector2, _title_text: String = "") -> void:
	play_sound(SFX_COMPLETE, 1.0, 0.8)
	sfx(&"reward", -10.0)
	confetti_at(confetti_pos, 150.0)
	confetti_at(banner_center, 190.0)

## 완벽한 마디: 해금 음 + 종소리 + 별가루 폭발 (배지 문구는 배너 패널이 표시)
func perfect_measure(pos: Vector2, _text: String = "완벽한 마디!") -> void:
	sfx(&"level_up", -6.0)
	play_sound(SFX_BELL, 1.25, 0.42)
	burst(pos, "explode", {"amount": 30, "color": COL_GOLD, "color2": Color(1.0, 0.6, 0.25, 0.0), "speed": 360.0, "lifetime": 0.65})

## 빈칸 `?` 해결 문구 (첫 등장 안내·정답 확정)
func blank_solved(pos: Vector2, text: String) -> void:
	sfx(&"notification", -8.0)
	burst(pos, "pickup", {"color": COL_PURPLE, "color2": Color(0.65, 0.55, 1.0, 0.0), "amount": 12})
	_pop(pos, text, _style_info)

## 놓침: 낮은 톡 + 어긋난 위치 문구 (수직선 고스트는 RulerView가 그린다)
func miss_feedback(boundary_pos: Vector2, text: String, pop_pos: Vector2 = Vector2.INF) -> void:
	play_sound(SFX_MISS, 0.95, 0.62)
	burst(boundary_pos, "hit", {"amount": 8, "color": COL_CORAL, "color2": Color(0.55, 0.2, 0.2, 0.0)})
	var anchor: Vector2 = boundary_pos if pop_pos == Vector2.INF else pop_pos
	_pop(anchor, text, _style_miss)

## 헛탭: 봉크 소리 + 작은 충격 (자세한 위치 문구는 HUD 텍스트와 수직선 표시가 맡는다)
func stray_feedback(pos: Vector2, _text: String = "") -> void:
	play_sound(SFX_STRAY, 1.0, 0.55)
	sfx(&"error", -10.0)
	burst(pos, "hit", {"amount": 6, "color": COL_CORAL, "color2": Color(0.6, 0.25, 0.3, 0.0), "speed": 90.0, "lifetime": 0.35})

## 곡 마지막 경계(1): 시계탑 종소리 + 큰 별가루
func bell_finale(pos: Vector2) -> void:
	play_sound(SFX_BELL, 1.0, 0.7)
	confetti_at(pos, 220.0)
	burst(pos, "explode", {"amount": 30, "color": COL_GOLD, "color2": Color(1.0, 0.75, 0.3, 0.0), "speed": 330.0, "lifetime": 0.8})

## 결과: 별 0~3에 따른 마무리 음
func result_stinger(stars: int) -> void:
	if stars >= 1:
		sfx(&"reward", -3.0)
		sfx(&"level_up", -8.0)
		play_sound(SFX_BELL, 1.0 + 0.1 * float(stars - 1), 0.5)
	else:
		sfx(&"error", -8.0)

# scripts/judge_rules.gd — 판정 순수 함수 (class_name JudgeRules)
# 경계·빈칸 계산, 판정 창, 격자 칸 오차, 정확도·별, 마디 완성, 어긋난 박자 요약.
# 모든 비교·합은 정수 분수(Frac)로만 한다. 부동소수는 표시·시간(초/ms) 변환에만 쓴다.
class_name JudgeRules
extends RefCounted

const PERFECT_MS := 55.0
const GOOD_MS := 120.0
const PERFECT_SCORE := 100
const GOOD_SCORE := 70
# 헛탭 가중치. 설계 초기값은 20이었으나 Phase 3 우회 실측에서 "모든 눈금 두드리기"가
# 1~3곡에서 70% 이상(91.2%·82.7%·79.7%)으로 통과하는 문제가 발견되어 80으로 조정했다.
# (docs/phase3-gate.md·UPDATELOG 참고: 공식 구조는 그대로, 조정 가능한 계수만 변경)
const STRAY_PENALTY := 80
const STAR_1 := 70.0
const STAR_2 := 85.0
const STAR_3 := 95.0

# --- 5.1 경계·빈칸 계산 ---

## recipe: [[num,den] | null, ...] → {
##   "ok": bool, "error": String,
##   "solved": [[num,den], ...],      # 빈칸을 채운 조각 목록 (기약분수, 빈칸 없으면 원래 조각)
##   "boundaries": [[num,den], ...],  # 누적 경계 (기약분수, 마지막은 항상 1/1)
##   "blank_index": int               # 빈칸 위치 (없으면 -1)
## }
## 예: [1/2, 1/4, 1/4] → 경계 1/2, 3/4, 1
##     [1/4, null, 1/8] → ? = 5/8, 경계 1/4, 7/8, 1
static func boundaries(recipe: Array, grid_n: int) -> Dictionary:
	var fail := {"ok": false, "error": "", "solved": [], "boundaries": [], "blank_index": -1}
	if grid_n < 2:
		fail["error"] = "격자 grid_n은 2 이상이어야 합니다"
		return fail
	if recipe.is_empty():
		fail["error"] = "레시피가 비어 있습니다"
		return fail
	var solved: Array = []
	var blank_index := -1
	var known_sum := Frac.zero()
	for i in range(recipe.size()):
		var entry: Variant = recipe[i]
		if entry == null:
			if blank_index >= 0:
				fail["error"] = "빈칸 ?은 한 마디에 최대 1개입니다"
				return fail
			blank_index = i
			solved.append(null)
			continue
		if typeof(entry) != TYPE_ARRAY or (entry as Array).size() != 2:
			fail["error"] = "조각 [%d]이 [분자, 분모] 형식이 아닙니다" % i
			return fail
		var pair: Array = entry
		if typeof(pair[0]) != TYPE_INT and typeof(pair[0]) != TYPE_FLOAT:
			fail["error"] = "조각 [%d]의 분자가 정수가 아닙니다" % i
			return fail
		if typeof(pair[1]) != TYPE_INT and typeof(pair[1]) != TYPE_FLOAT:
			fail["error"] = "조각 [%d]의 분모가 정수가 아닙니다" % i
			return fail
		var num: int = int(pair[0])
		var den: int = int(pair[1])
		if den <= 0 or num <= 0:
			fail["error"] = "조각 [%d]은 양수 분수여야 합니다" % i
			return fail
		if grid_n % den != 0:
			fail["error"] = "조각 [%d]의 분모 %d가 격자 %d의 약수가 아닙니다" % [i, den, grid_n]
			return fail
		var f := Frac.simplify(num, den)
		if Frac.cmp_f(f, Frac.one()) > 0:
			fail["error"] = "조각 [%d]은 1 이하여야 합니다" % i
			return fail
		if grid_n % int(f["den"]) != 0:
			fail["error"] = "조각 [%d]의 약분한 분모가 격자 %d의 약수가 아닙니다" % [i, int(f["den"]), grid_n]
			return fail
		solved.append([int(f["num"]), int(f["den"])])
		known_sum = Frac.add_f(known_sum, f)

	if blank_index >= 0:
		if Frac.cmp_f(known_sum, Frac.one()) >= 0:
			fail["error"] = "빈칸을 남기려면 알려진 조각의 합이 1보다 작아야 합니다"
			return fail
		var missing := Frac.sub_f(Frac.one(), known_sum)
		if not Frac.is_positive(missing):
			fail["error"] = "빈칸의 해가 양수가 아닙니다"
			return fail
		if grid_n % int(missing["den"]) != 0:
			fail["error"] = "빈칸의 해 %s의 분모가 격자 %d의 약수가 아닙니다" % [Frac.text_f(missing), grid_n]
			return fail
		solved[blank_index] = [int(missing["num"]), int(missing["den"])]
	else:
		if not Frac.eq_f(known_sum, Frac.one()):
			fail["error"] = "조각의 합이 1이 아닙니다 (%s)" % Frac.text_f(known_sum, true)
			return fail

	var boundaries_out: Array = []
	var acc := Frac.zero()
	for piece in solved:
		var p: Array = piece
		acc = Frac.add_f(acc, Frac.make(int(p[0]), int(p[1])))
		boundaries_out.append([int(acc["num"]), int(acc["den"])])
	return {"ok": true, "error": "", "solved": solved, "boundaries": boundaries_out, "blank_index": blank_index}

## 경계([num,den])의 마디 로컬 시각(초) = (num/den) * bar_seconds — 표시·판정용 float 변환은 여기서만.
static func boundary_time_seconds(boundary: Array, bar_seconds: float) -> float:
	return Frac.to_float(int(boundary[0]), int(boundary[1])) * bar_seconds

## 경계([num,den])의 마디 로컬 시각(ms)
static func boundary_time_ms(boundary: Array, bar_seconds: float) -> float:
	return boundary_time_seconds(boundary, bar_seconds) * 1000.0

## 경계의 격자 인덱스 (num * grid_n / den). 검증된 경계는 정확히 나누어떨어진다.
static func boundary_tick(boundary: Array, grid_n: int) -> int:
	var num: int = int(boundary[0])
	var den: int = int(boundary[1])
	if den <= 0:
		return 0
	return int(round(float(num * grid_n) / float(den)))

## 격자 칸 인덱스 → 기약분수 라벨 (tick 18 / 24 → "3/4", tick 6 / 8 → "3/4")
static func tick_label(tick: int, grid_n: int) -> String:
	if grid_n <= 0:
		return str(tick)
	return Frac.label(clampi(tick, 0, grid_n), grid_n)

# --- 5.2 판정 ---

## 오차(ms)와 창(상수)으로 판정 등급: "perfect" | "good" | "none"
static func judge_delta(delta_ms: float) -> String:
	var a := absf(delta_ms)
	if a <= PERFECT_MS:
		return "perfect"
	if a <= GOOD_MS:
		return "good"
	return "none"

## 두드린 마디 로컬 위치 p(0..1)를 가장 가까운 격자 칸으로: tap_tick = round(p * grid_n)
static func tap_tick(p: float, grid_n: int) -> int:
	if grid_n <= 0:
		return 0
	return clampi(int(round(p * float(grid_n))), 0, grid_n)

## 격자 칸 오차(양수=늦음, 음수=이름). 예: 3/8 경계(tick 3)를 1/4(tick 2)에서 → -1칸
static func tick_error(tap_tick_value: int, target_tick: int) -> int:
	return tap_tick_value - target_tick

## 가장 가까운 경계 시각(ms)의 인덱스. 후보가 없으면 -1.
static func nearest_index(times_ms: Array, t_ms: float) -> int:
	var best := -1
	var best_dist: float = INF
	for i in range(times_ms.size()):
		var d: float = absf(float(times_ms[i]) - t_ms)
		if d < best_dist:
			best_dist = d
			best = i
	return best

# --- 5.3 정확도·별 ---

## 정확도(%) = max(0, (100×완벽 + 70×좋아요 − 80×헛탭) / (100×전체 경계 수)) × 100, 소수 첫째 자리
static func accuracy_percent(perfect: int, good: int, stray: int, total_boundaries: int) -> float:
	if total_boundaries <= 0:
		return 0.0
	var p: int = maxi(0, perfect)
	var g: int = maxi(0, good)
	var s: int = maxi(0, stray)
	var v := float(PERFECT_SCORE * p + GOOD_SCORE * g - STRAY_PENALTY * s) / float(PERFECT_SCORE * total_boundaries) * 100.0
	return maxf(0.0, snappedf(v, 0.1))

## 별 개수: <70 → 0, ≥70 → 1, ≥85 → 2, ≥95 → 3
static func stars_for(accuracy: float) -> int:
	if accuracy >= STAR_3:
		return 3
	if accuracy >= STAR_2:
		return 2
	if accuracy >= STAR_1:
		return 1
	return 0

## 마디 완성: 그 마디의 모든 경계가 perfect/good (놓침·헛탭 없음)
static func measure_complete(results: Array) -> bool:
	if results.is_empty():
		return false
	for r in results:
		if r != "perfect" and r != "good":
			return false
	return true

## 완벽한 마디: 그 마디의 모든 경계가 perfect
static func perfect_measure(results: Array) -> bool:
	if results.is_empty():
		return false
	for r in results:
		if r != "perfect":
			return false
	return true

## 풀콤보: 모든 경계가 perfect/good이고 헛탭 0
static func full_combo(perfect: int, good: int, stray: int, total_boundaries: int) -> bool:
	if total_boundaries <= 0 or stray > 0:
		return false
	return maxi(0, perfect) + maxi(0, good) == total_boundaries

# --- 오차 문구·요약 ---

## 헛탭(또는 일찍/늦게 친 입력) 문구: "3/8 경계보다 1칸(1/8) 일찍!"
## direction: "early" | "late", ticks: 두드린 칸과 대상 경계 칸의 차이(절댓값, 1 이상)
static func tap_error_text(boundary_label: String, direction: String, ticks: int, grid_n: int) -> String:
	var steps: int = maxi(1, absi(ticks))
	var unit_label := tick_label(steps, grid_n)
	var word := "일찍" if direction == "early" else "늦게"
	return "%s 경계보다 %d칸(%s) %s!" % [boundary_label, steps, unit_label, word]

## 결과 요약용 문구: "3/8 경계에서 1칸(1/8) 이르게 — 3회"
static func tap_error_summary_text(boundary_label: String, direction: String, ticks: int, grid_n: int, count: int) -> String:
	var steps: int = maxi(1, absi(ticks))
	var unit_label := tick_label(steps, grid_n)
	var word := "이르게" if direction == "early" else "늦게"
	return "%s 경계에서 %d칸(%s) %s — %d회" % [boundary_label, steps, unit_label, word, maxi(1, count)]

## 어긋난 박자 집계: 입력은 [{"boundary_label": String, "direction": "early"|"late", "ticks": int}, ...]
## 반환: 횟수 내림차순 상위 top_n개 [{"boundary_label", "direction", "ticks", "count", "unit_label", "text"}]
static func error_summary(strays: Array, grid_n: int, top_n: int = 2) -> Array:
	var counts: Dictionary = {}
	for raw in strays:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var rec: Dictionary = raw
		var label_text: String = str(rec.get("boundary_label", "")).strip_edges()
		if label_text.is_empty():
			continue
		var direction: String = str(rec.get("direction", "early"))
		if direction != "early" and direction != "late":
			direction = "early"
		var ticks: int = absi(int(rec.get("ticks", 0)))
		if ticks <= 0:
			continue
		var key := "%s|%s|%d" % [label_text, direction, ticks]
		if counts.has(key):
			(counts[key] as Dictionary)["count"] = int((counts[key] as Dictionary)["count"]) + 1
		else:
			counts[key] = {"boundary_label": label_text, "direction": direction, "ticks": ticks, "count": 1}
	var list: Array = []
	for key in counts.keys():
		var entry: Dictionary = counts[key]
		var ticks: int = int(entry["ticks"])
		var count: int = int(entry["count"])
		list.append({
			"boundary_label": str(entry["boundary_label"]),
			"direction": str(entry["direction"]),
			"ticks": ticks,
			"count": count,
			"unit_label": tick_label(ticks, grid_n),
			"text": tap_error_summary_text(str(entry["boundary_label"]), str(entry["direction"]), ticks, grid_n, count),
		})
	list.sort_custom(func(a, b):
		if int(a["count"]) != int(b["count"]):
			return int(a["count"]) > int(b["count"])
		if int(a["ticks"]) != int(b["ticks"]):
			return int(a["ticks"]) < int(b["ticks"])
		return str(a["boundary_label"]) < str(b["boundary_label"])
	)
	if top_n > 0 and list.size() > top_n:
		list = list.slice(0, top_n)
	return list

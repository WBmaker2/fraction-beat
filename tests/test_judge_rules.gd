# tests/test_judge_rules.gd — 판정·경계·빈칸·정확도·별·오차 요약 테스트 (Phase 2 Step 2.2)
# 실행: Godot --headless --path . -s res://tests/test_judge_rules.gd
extends SceneTree

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func pair_key(p: Variant) -> String:
	if typeof(p) == TYPE_ARRAY and (p as Array).size() == 2:
		return "%d/%d" % [int(p[0]), int(p[1])]
	return str(p)

func pairs_text(list: Array) -> String:
	var parts: Array[String] = []
	for p in list:
		parts.append(pair_key(p))
	return ",".join(parts)

func check_boundaries(recipe: Array, grid_n: int, want_boundaries: String, want_solved: String, want_blank: int, msg: String) -> void:
	var res := JudgeRules.boundaries(recipe, grid_n)
	check(bool(res.get("ok", false)), "%s — ok" % msg)
	check_eq(pairs_text(res.get("boundaries", [])), want_boundaries, "%s — 경계" % msg)
	check_eq(pairs_text(res.get("solved", [])), want_solved, "%s — 해" % msg)
	check_eq(int(res.get("blank_index", -99)), want_blank, "%s — blank_index" % msg)

func check_eq(actual: Variant, expected: Variant, msg: String) -> void:
	check(actual == expected, "%s (got %s, want %s)" % [msg, str(actual), str(expected)])

func _init() -> void:
	# 1. 경계·빈칸 계산
	check_boundaries([[1, 2], [1, 4], [1, 4]], 4, "1/2,3/4,1/1", "1/2,1/4,1/4", -1, "1/2+1/4+1/4")
	check_boundaries([[1, 4], [1, 4], [1, 2]], 4, "1/4,1/2,1/1", "1/4,1/4,1/2", -1, "1/4+1/4+1/2")
	check_boundaries([[1, 2], [1, 2]], 4, "1/2,1/1", "1/2,1/2", -1, "1/2+1/2")
	check_boundaries([[1, 4], [1, 4], [1, 4], [1, 4]], 4, "1/4,1/2,3/4,1/1", "1/4,1/4,1/4,1/4", -1, "1/4×4")
	check_boundaries([[1, 2], [1, 3], [1, 6]], 6, "1/2,5/6,1/1", "1/2,1/3,1/6", -1, "1/2+1/3+1/6")
	check_boundaries([[1, 3], [1, 6], [1, 2]], 6, "1/3,1/2,1/1", "1/3,1/6,1/2", -1, "1/3+1/6+1/2")
	check_boundaries([[1, 3], [1, 3], [1, 3]], 6, "1/3,2/3,1/1", "1/3,1/3,1/3", -1, "1/3×3")
	check_boundaries([[3, 8], [1, 8], [1, 4], [1, 4]], 8, "3/8,1/2,3/4,1/1", "3/8,1/8,1/4,1/4", -1, "3/8+1/8+1/4+1/4")
	check_boundaries([[1, 8], [3, 8], [1, 4], [1, 4]], 8, "1/8,1/2,3/4,1/1", "1/8,3/8,1/4,1/4", -1, "1/8+3/8+1/4+1/4")
	check_boundaries([[3, 8], [3, 8], [1, 4]], 8, "3/8,3/4,1/1", "3/8,3/8,1/4", -1, "3/8+3/8+1/4")
	check_boundaries([[1, 2], [1, 3], [1, 6]], 24, "1/2,5/6,1/1", "1/2,1/3,1/6", -1, "24격자 1/2+1/3+1/6")
	check_boundaries([[1, 2], null], 4, "1/2,1/1", "1/2,1/2", 1, "1/2+? → ?=1/2")
	check_boundaries([[1, 4], null, [1, 8]], 24, "1/4,7/8,1/1", "1/4,5/8,1/8", 1, "1/4+?+1/8 → ?=5/8")
	check_boundaries([null, [1, 3], [1, 3]], 24, "1/3,2/3,1/1", "1/3,1/3,1/3", 0, "?+1/3+1/3 → ?=1/3")
	check_boundaries([[1, 3], null, [1, 2]], 24, "1/3,1/2,1/1", "1/3,1/6,1/2", 1, "1/3+?+1/2 → ?=1/6")
	check_boundaries([null, [1, 6], [1, 3]], 24, "1/2,2/3,1/1", "1/2,1/6,1/3", 0, "?+1/6+1/3 → ?=1/2")
	check_boundaries([[1, 2], [1, 4], [1, 8], [1, 8]], 24, "1/2,3/4,7/8,1/1", "1/2,1/4,1/8,1/8", -1, "24격자 1/2+1/4+1/8+1/8")
	# 동치분수 입력은 약분해서 해에 넣는다
	var eq_res := JudgeRules.boundaries([[2, 4], [2, 4]], 4)
	check(bool(eq_res.get("ok", false)), "2/4 + 2/4는 유효")
	check_eq(pairs_text(eq_res.get("boundaries", [])), "1/2,1/1", "2/4 + 2/4 → 경계 1/2, 1 (약분)")

	# 잘못된 입력
	check(not bool(JudgeRules.boundaries([[1, 3], [1, 3]], 4).get("ok", true)), "합 2/3는 거부")
	check(not bool(JudgeRules.boundaries([[1, 2], [1, 2], [1, 4]], 4).get("ok", true)), "합 5/4는 거부")
	check(not bool(JudgeRules.boundaries([null, null], 4).get("ok", true)), "빈칸 2개 거부")
	check(not bool(JudgeRules.boundaries([[1, 1], null], 4).get("ok", true)), "알려진 합이 1인 빈칸 거부")
	check(not bool(JudgeRules.boundaries([[1, 5], [1, 5], [1, 5], [1, 5], [1, 5]], 4).get("ok", true)), "분모 5가 격자 4의 약수 아님 → 거부")
	check(not bool(JudgeRules.boundaries([], 4).get("ok", true)), "빈 레시피 거부")
	check(not bool(JudgeRules.boundaries([[1, 2], [1, 2]], 1).get("ok", true)), "grid_n 1 거부")
	check(not bool(JudgeRules.boundaries([[0, 2], [1, 1]], 4).get("ok", true)), "분자 0 거부")
	check(not bool(JudgeRules.boundaries([[3, 2], [-1, 4]], 4).get("ok", true)), "음수 분수 거부")
	check(not bool(JudgeRules.boundaries([[1, 3], null], 4).get("ok", true)), "빈칸 해 2/3가 격자 4와 안 맞음 → 거부")
	check(not bool(JudgeRules.boundaries([[5, 4], [-1, 4]], 4).get("ok", true)), "1보다 큰 조각 거부")
	var err_res := JudgeRules.boundaries([[1, 3], [1, 3]], 4)
	check(not str(err_res.get("error", "")).is_empty(), "거부 시 error 문구가 있다")

	# 2. 경계 시각·격자 인덱스
	check(absf(JudgeRules.boundary_time_seconds([1, 2], 2.5) - 1.25) < 0.0001, "1/2 경계 시각 = 1.25초")
	check(absf(JudgeRules.boundary_time_seconds([3, 4], 2.5) - 1.875) < 0.0001, "3/4 경계 시각 = 1.875초")
	check(absf(JudgeRules.boundary_time_ms([7, 8], 2.5) - 2187.5) < 0.001, "7/8 경계 시각 = 2187.5ms")
	check(absf(JudgeRules.boundary_time_ms([5, 6], 2.5) - 2083.3333) < 0.01, "5/6 경계 시각 ≈ 2083.33ms")
	check(absf(JudgeRules.boundary_time_seconds([1, 1], 2.5) - 2.5) < 0.0001, "1 경계 시각 = 2.5초")
	check_eq(JudgeRules.boundary_tick([3, 4], 8), 6, "3/4 경계 tick(8칸) = 6")
	check_eq(JudgeRules.boundary_tick([3, 8], 8), 3, "3/8 경계 tick(8칸) = 3")
	check_eq(JudgeRules.boundary_tick([5, 6], 6), 5, "5/6 경계 tick(6칸) = 5")
	check_eq(JudgeRules.boundary_tick([5, 6], 24), 20, "5/6 경계 tick(24칸) = 20")
	check_eq(JudgeRules.boundary_tick([7, 8], 24), 21, "7/8 경계 tick(24칸) = 21")
	check_eq(JudgeRules.boundary_tick([1, 2], 6), 3, "1/2 경계 tick(6칸) = 3")
	check_eq(JudgeRules.boundary_tick([1, 3], 24), 8, "1/3 경계 tick(24칸) = 8")
	check_eq(JudgeRules.boundary_tick([1, 1], 4), 4, "1 경계 tick(4칸) = 4")
	check_eq(JudgeRules.tick_label(18, 24), "3/4", "tick_label(18, 24) = 3/4")
	check_eq(JudgeRules.tick_label(21, 24), "7/8", "tick_label(21, 24) = 7/8")
	check_eq(JudgeRules.tick_label(20, 24), "5/6", "tick_label(20, 24) = 5/6")
	check_eq(JudgeRules.tick_label(3, 8), "3/8", "tick_label(3, 8) = 3/8")
	check_eq(JudgeRules.tick_label(2, 4), "1/2", "tick_label(2, 4) = 1/2")
	check_eq(JudgeRules.tick_label(24, 24), "1", "tick_label(24, 24) = 1")
	check_eq(JudgeRules.tick_label(0, 24), "0", "tick_label(0, 24) = 0")

	# 3. 판정 창 경계값
	check_eq(JudgeRules.judge_delta(0.0), "perfect", "0ms → perfect")
	check_eq(JudgeRules.judge_delta(55.0), "perfect", "+55ms → perfect")
	check_eq(JudgeRules.judge_delta(-55.0), "perfect", "-55ms → perfect")
	check_eq(JudgeRules.judge_delta(55.01), "good", "+55.01ms → good")
	check_eq(JudgeRules.judge_delta(-55.01), "good", "-55.01ms → good")
	check_eq(JudgeRules.judge_delta(120.0), "good", "+120ms → good")
	check_eq(JudgeRules.judge_delta(-120.0), "good", "-120ms → good")
	check_eq(JudgeRules.judge_delta(120.01), "none", "+120.01ms → none")
	check_eq(JudgeRules.judge_delta(-120.01), "none", "-120.01ms → none")
	check_eq(JudgeRules.judge_delta(400.0), "none", "+400ms → none")
	check_eq(JudgeRules.PERFECT_MS, 55.0, "PERFECT_MS = 55")
	check_eq(JudgeRules.GOOD_MS, 120.0, "GOOD_MS = 120")

	# 4. tap_tick · tick_error
	check_eq(JudgeRules.tap_tick(0.0, 8), 0, "tap_tick(0, 8) = 0")
	check_eq(JudgeRules.tap_tick(1.0, 8), 8, "tap_tick(1, 8) = 8")
	check_eq(JudgeRules.tap_tick(0.5, 8), 4, "tap_tick(0.5, 8) = 4")
	check_eq(JudgeRules.tap_tick(0.48, 8), 4, "tap_tick(0.48, 8) = 4")
	check_eq(JudgeRules.tap_tick(0.43, 8), 3, "tap_tick(0.43, 8) = 3")
	check_eq(JudgeRules.tap_tick(0.0625, 24), 2, "tap_tick(1.5칸, 24) = 2 (반올림)")
	check_eq(JudgeRules.tap_tick(-0.2, 8), 0, "tap_tick(-0.2, 8) = 0 (하한)")
	check_eq(JudgeRules.tap_tick(1.3, 8), 8, "tap_tick(1.3, 8) = 8 (상한)")
	check_eq(JudgeRules.tap_tick(0.5, 0), 0, "tap_tick grid 0 = 0 (방어)")
	check_eq(JudgeRules.tick_error(5, 6), -1, "3/4(tick 6)을 5/8(tick 5)에서 → -1칸")
	check_eq(JudgeRules.tick_error(2, 3), -1, "3/8 경계(tick 3)를 1/4(tick 2)에서 → -1칸")
	check_eq(JudgeRules.tick_error(7, 6), 1, "3/4(tick 6)을 7/8(tick 7)에서 → +1칸")
	check_eq(JudgeRules.tick_error(4, 4), 0, "같은 칸 → 0")
	check_eq(JudgeRules.tick_error(18, 21), -3, "7/8(tick 21)을 3/4(tick 18)에서 → -3칸(1/8 이르게)")
	check_eq(JudgeRules.nearest_index([625.0, 1250.0, 2500.0], 1200.0), 1, "nearest_index → 1")
	check_eq(JudgeRules.nearest_index([625.0, 1250.0, 2500.0], 2000.0), 2, "nearest_index → 2")
	check_eq(JudgeRules.nearest_index([], 10.0), -1, "nearest_index 빈 배열 → -1")

	# 5. 정확도·별
	check(absf(JudgeRules.accuracy_percent(10, 0, 0, 10) - 100.0) < 0.001, "완벽 10/10 → 100.0%")
	check(absf(JudgeRules.accuracy_percent(0, 10, 0, 10) - 70.0) < 0.001, "좋아요 10/10 → 70.0%")
	check(absf(JudgeRules.accuracy_percent(0, 0, 0, 0) - 0.0) < 0.001, "경계 0개 → 0.0%")
	check(absf(JudgeRules.accuracy_percent(3, 1, 0, 4) - 92.5) < 0.001, "완벽3+좋아요1/4 → 92.5%")
	check_eq(JudgeRules.STRAY_PENALTY, 80, "STRAY_PENALTY = 80 (Phase 3 우회 실측으로 조정)")
	check(absf(JudgeRules.accuracy_percent(4, 0, 1, 4) - 80.0) < 0.001, "완벽4+헛탭1/4 → 80.0% (헛탭 가중 80)")
	check(absf(JudgeRules.accuracy_percent(4, 0, 2, 4) - 60.0) < 0.001, "완벽4+헛탭2/4 → 60.0% (헛탭 가중 80)")
	check(absf(JudgeRules.accuracy_percent(0, 0, 5, 4) - 0.0) < 0.001, "정확도 0 미만은 0으로 클램프")
	check(absf(JudgeRules.accuracy_percent(1, 0, 0, 3) - 33.3) < 0.001, "1/3 → 33.3% (소수 첫째 자리)")
	check(absf(JudgeRules.accuracy_percent(2, 0, 0, 3) - 66.7) < 0.001, "2/3 → 66.7%")
	check(absf(JudgeRules.accuracy_percent(1, 1, 0, 3) - 56.7) < 0.001, "(완벽1+좋아요1)/3 → 56.7%")
	check(absf(JudgeRules.accuracy_percent(-2, 0, 0, 4)) < 0.001, "음수 입력은 0으로 방어")
	check_eq(JudgeRules.stars_for(0.0), 0, "별 0% → 0")
	check_eq(JudgeRules.stars_for(69.9), 0, "별 69.9% → 0")
	check_eq(JudgeRules.stars_for(70.0), 1, "별 70.0% → 1")
	check_eq(JudgeRules.stars_for(84.9), 1, "별 84.9% → 1")
	check_eq(JudgeRules.stars_for(85.0), 2, "별 85.0% → 2")
	check_eq(JudgeRules.stars_for(94.9), 2, "별 94.9% → 2")
	check_eq(JudgeRules.stars_for(95.0), 3, "별 95.0% → 3")
	check_eq(JudgeRules.stars_for(100.0), 3, "별 100% → 3")
	# 1곡 전체(경계 수) 계산: 1곡 = 2+2+3+3+2+4+3+3+2+4+3+3 = 34 경계
	var song1_total := 34
	check(absf(JudgeRules.accuracy_percent(34, 0, 0, song1_total) - 100.0) < 0.001, "1곡 34경계 전부 완벽 → 100%")
	check(absf(JudgeRules.accuracy_percent(30, 4, 0, song1_total) - 96.5) < 0.001, "1곡 완벽30+좋아요4 → 96.5% (별 3)")
	check(absf(JudgeRules.accuracy_percent(17, 17, 0, song1_total) - 85.0) < 0.001, "1곡 완벽17+좋아요17 → 85.0% (별 2 경계)")
	check(absf(JudgeRules.accuracy_percent(0, 34, 0, song1_total) - 70.0) < 0.001, "1곡 전부 좋아요 → 70.0% (별 1 경계)")
	check(absf(JudgeRules.accuracy_percent(0, 34, 1, song1_total) - 67.6) < 0.001, "1곡 전부 좋아요+헛탭1 → 67.6% (별 0)")
	check(absf(JudgeRules.accuracy_percent(34, 0, 1, song1_total) - 97.6) < 0.001, "1곡 완벽34+헛탭1 → 97.6% (별 3)")
	check(absf(JudgeRules.accuracy_percent(34, 0, 15, song1_total) - 64.7) < 0.001, "1곡 완벽34+헛탭15(모든 눈금 두드리기) → 64.7% (별 0·클리어 불가)")

	# 6. 마디 완성·완벽한 마디·풀콤보
	check(JudgeRules.measure_complete(["perfect", "good"]), "perfect+good → 마디 완성")
	check(JudgeRules.measure_complete(["good", "good", "good"]), "good만 → 마디 완성")
	check(not JudgeRules.measure_complete(["perfect", "miss"]), "miss 포함 → 마디 완성 아님")
	check(not JudgeRules.measure_complete(["perfect", "stray"]), "stray 포함 → 마디 완성 아님")
	check(not JudgeRules.measure_complete([]), "빈 결과 → 마디 완성 아님")
	check(JudgeRules.perfect_measure(["perfect", "perfect"]), "모두 perfect → 완벽한 마디")
	check(not JudgeRules.perfect_measure(["perfect", "good"]), "good 포함 → 완벽한 마디 아님")
	check(not JudgeRules.perfect_measure([]), "빈 결과 → 완벽한 마디 아님")
	check(JudgeRules.full_combo(10, 0, 0, 10), "풀콤보: 모두 perfect")
	check(JudgeRules.full_combo(8, 2, 0, 10), "풀콤보: perfect+good, 헛탭 0")
	check(not JudgeRules.full_combo(10, 0, 1, 10), "헛탭 1 → 풀콤보 아님")
	check(not JudgeRules.full_combo(9, 0, 0, 10), "놓침 있음 → 풀콤보 아님")
	check(not JudgeRules.full_combo(0, 0, 0, 0), "경계 0 → 풀콤보 아님")

	# 7. 오차 문구·요약
	check_eq(JudgeRules.tap_error_text("3/8", "early", 1, 8), "3/8 경계보다 1칸(1/8) 일찍!", "3/8보다 1칸(1/8) 일찍")
	check_eq(JudgeRules.tap_error_text("5/6", "early", 1, 6), "5/6 경계보다 1칸(1/6) 일찍!", "5/6보다 1칸(1/6) 일찍")
	check_eq(JudgeRules.tap_error_text("3/4", "early", 1, 8), "3/4 경계보다 1칸(1/8) 일찍!", "3/4보다 1칸(1/8) 일찍 (8격자)")
	check_eq(JudgeRules.tap_error_text("7/8", "early", 3, 24), "7/8 경계보다 3칸(1/8) 일찍!", "7/8보다 3칸(1/8) 일찍 (24격자)")
	check_eq(JudgeRules.tap_error_text("7/8", "late", 1, 24), "7/8 경계보다 1칸(1/24) 늦게!", "7/8보다 1칸(1/24) 늦게 (24격자)")
	check_eq(JudgeRules.tap_error_text("1/4", "late", 1, 4), "1/4 경계보다 1칸(1/4) 늦게!", "1/4보다 1칸(1/4) 늦게")
	check_eq(JudgeRules.tap_error_summary_text("3/8", "early", 1, 8, 3), "3/8 경계에서 1칸(1/8) 이르게 — 3회", "요약 문구: 3/8 이르게 3회")
	check_eq(JudgeRules.tap_error_summary_text("3/4", "late", 1, 8, 1), "3/4 경계에서 1칸(1/8) 늦게 — 1회", "요약 문구: 3/4 늦게 1회")
	var strays: Array = [
		{"boundary_label": "3/8", "direction": "early", "ticks": 1},
		{"boundary_label": "3/4", "direction": "late", "ticks": 1},
		{"boundary_label": "3/8", "direction": "early", "ticks": 1},
		{"boundary_label": "1/2", "direction": "early", "ticks": 1},
		{"boundary_label": "3/4", "direction": "late", "ticks": 1},
		{"boundary_label": "3/8", "direction": "early", "ticks": 1},
	]
	var summary := JudgeRules.error_summary(strays, 8, 2)
	check_eq(summary.size(), 2, "error_summary 상위 2개")
	check_eq(str(summary[0]["boundary_label"]), "3/8", "가장 많이 어긋난 박자 1위 = 3/8")
	check_eq(int(summary[0]["count"]), 3, "3/8 횟수 = 3")
	check_eq(str(summary[0]["direction"]), "early", "3/8 방향 = early")
	check_eq(str(summary[0]["text"]), "3/8 경계에서 1칸(1/8) 이르게 — 3회", "3/8 요약 문구")
	check_eq(str(summary[1]["boundary_label"]), "3/4", "2위 = 3/4 (동률 2회, ticks 같으면 라벨 순)")
	check_eq(str(summary[1]["unit_label"]), "1/8", "3/4 요약 단위 라벨 = 1/8")
	var summary_all := JudgeRules.error_summary(strays, 8, 5)
	check_eq(summary_all.size(), 3, "top_n 5면 3종 모두")
	check_eq(JudgeRules.error_summary([], 8, 2).size(), 0, "헛탭 없으면 빈 요약")
	check_eq(JudgeRules.error_summary([{"boundary_label": "3/8", "direction": "early", "ticks": 0}], 8, 2).size(), 0, "ticks 0은 무시")
	check_eq(int(JudgeRules.error_summary([{"boundary_label": "5/6", "direction": "late", "ticks": -2}], 6, 2)[0]["ticks"]), 2, "음수 ticks는 절댓값")

	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

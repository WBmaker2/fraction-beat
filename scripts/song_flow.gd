# scripts/song_flow.gd — 한 곡 세션의 상태·판정·집계 (class_name SongFlow, 순수 로직·테스트 대상)
# 상태: ready → count_in → playing → finished → result
# 무대(stage.gd)는 SongClock의 곡 시각으로 update()/tap()을 호출하고 돌려받은 이벤트로 연출한다.
# 판정 규칙(learning-loop-contract §3.2):
#   - 입력 순간의 곡 시각으로 아직 판정되지 않은 경계 중 |오차| 최소를 찾는다.
#   - |오차| ≤ 120ms → 완벽(≤55ms)/좋아요. 콤보 +1. 경계는 한 번만 판정.
#   - 창 안에 경계 없음 → 헛탭: 콤보 0, 헛탭 +1, 가장 가까운 경계와 "N칸 이르게/늦게" 안내.
#   - 경계 시각 +120ms까지 입력 없음 → 놓침: 콤보 0, 놓침 +1.
#   - 마디 완성 = 그 마디의 모든 경계가 perfect/good이고 헛탭 0. 완벽한 마디 = 모두 perfect.
class_name SongFlow
extends RefCounted

const GOOD_SECONDS := 0.12

var song: Dictionary = {}
var practice: bool = false
var challenge: bool = false
var mode: String = "normal"
var state: String = "ready"

var song_id: String = ""
var title: String = ""
var grid_n: int = 4
var bar_seconds: float = 2.5
var count_in_seconds: float = 2.5
var count_in_beats: int = 4
var speed: float = 1.0
var teach_guide_bars: int = 0

var measures: Array = []        # 마디 상태 배열 (measure_state)
var flat: Array = []            # 모든 경계의 평탄한 목록 (시간순)
var total_boundaries: int = 0
var tail_seconds: float = 0.625

var perfect_count: int = 0
var good_count: int = 0
var miss_count: int = 0
var stray_count: int = 0
var combo: int = 0
var max_combo: int = 0
var measures_completed: int = 0
var perfect_measures: int = 0
var strays: Array = []          # 오차 요약용 헛탭 기록

var _measure_flat: Array = []   # measure index → flat index 배열
var _next_count_tick: int = 0
var _started_measure: int = -1
var _all_resolved_seen: bool = false
var _pending_events: Array = []

## p_mode: "normal" | "practice" | "challenge". 비워 두면 p_practice로 normal/practice를 고른다(하위 호환).
func _init(p_song: Dictionary, p_practice: bool = false, p_mode: String = "") -> void:
	song = p_song
	mode = p_mode
	if mode != "practice" and mode != "challenge":
		mode = "practice" if p_practice else "normal"
	practice = mode == "practice"
	challenge = mode == "challenge"
	_build()

func _build() -> void:
	song_id = str(song.get("id", ""))
	title = str(song.get("title", ""))
	grid_n = int(song.get("grid_n", 4))
	bar_seconds = float(song.get("bar_seconds", 2.5))
	count_in_seconds = bar_seconds
	count_in_beats = maxi(1, int(song.get("count_in_beats", 4)))
	speed = 0.75 if practice else (1.25 if challenge else 1.0)
	# 도전 모드는 Teach 고스트 가이드도 끈다(가이드 없이 경계를 스스로 계산).
	teach_guide_bars = 0 if challenge else int(song.get("teach_guide_bars", 0))
	tail_seconds = bar_seconds * 0.25
	measures = []
	flat = []
	_measure_flat = []
	strays = []
	var raw_measures: Array = song.get("measures", [])
	for m in range(raw_measures.size()):
		var recipe_raw: Array = (raw_measures[m] as Dictionary).get("recipe", [])
		var solved_info := JudgeRules.boundaries(recipe_raw, grid_n)
		var recipe: Array = recipe_raw.duplicate(true)
		var solved: Array = []
		var boundaries: Array = []
		var blank_index := -1
		if bool(solved_info.get("ok", false)):
			solved = (solved_info["solved"] as Array).duplicate(true)
			boundaries = (solved_info["boundaries"] as Array).duplicate(true)
			blank_index = int(solved_info["blank_index"])
		else:
			push_warning("SongFlow: %s#%d 악보가 올바르지 않습니다: %s" % [song_id, m, str(solved_info.get("error", ""))])
		var results: Array = []
		for i in range(boundaries.size()):
			results.append("")
		var ticks: Array = []
		var times: Array = []
		var labels: Array = []
		var bar_start: float = count_in_seconds + float(m) * bar_seconds
		var flat_indices: Array = []
		for i in range(boundaries.size()):
			var b: Array = boundaries[i]
			var frac_time: float = JudgeRules.boundary_time_seconds(b, bar_seconds)
			var tick: int = JudgeRules.boundary_tick(b, grid_n)
			var label: String = Frac.label(int(b[0]), int(b[1]))
			ticks.append(tick)
			times.append(bar_start + frac_time)
			labels.append(label)
			flat_indices.append(flat.size())
			flat.append({
				"measure": m,
				"index": i,
				"boundary": b,
				"time": bar_start + frac_time,
				"frac_time": frac_time,
				"tick": tick,
				"label": label,
				"resolved": false,
				"result": "",
			})
		_measure_flat.append(flat_indices)
		var recipe_text := ChartDB.recipe_text(recipe)
		var recipe_solved_text := ChartDB.recipe_text(recipe, true, solved) if blank_index >= 0 else recipe_text
		var blank_answer_label := ""
		var blank_answer: Variant = null
		if blank_index >= 0 and blank_index < solved.size():
			var ans: Array = solved[blank_index]
			blank_answer = ans
			blank_answer_label = Frac.label(int(ans[0]), int(ans[1]))
		measures.append({
			"index": m,
			"recipe": recipe,
			"solved": solved,
			"boundaries": boundaries,
			"boundary_ticks": ticks,
			"boundary_times": times,
			"boundary_labels": labels,
			"results": results,
			"stray_count": 0,
			"blank_index": blank_index,
			"blank_answer": blank_answer,
			"blank_answer_label": blank_answer_label,
			"first_tap_seen": false,
			"blank_first_try": false,
			"complete": false,
			"perfect_measure": false,
			"mastered": false,
			"finalized": false,
			"recipe_text": recipe_text,
			"recipe_solved_text": recipe_solved_text,
			"recipe_spaced": ChartDB.recipe_spaced_text(solved),
			"recipe_solved_spaced": ChartDB.recipe_spaced_text(recipe, true, solved) if blank_index >= 0 else ChartDB.recipe_spaced_text(recipe),
		})
	total_boundaries = flat.size()

func measure_count() -> int:
	return measures.size()

## 카운트인 시작 상태로 만든다.
func begin() -> void:
	state = "count_in"

## 카운트인 클릭 시각(곡 시각, 초) — i는 0부터
func count_tick_time(i: int) -> float:
	@warning_ignore("integer_division")
	return float(i) * count_in_seconds / float(count_in_beats)

## 곡 시각(초) → 현재 마디 인덱스 (카운트인이면 -1, 끝나면 마지막 마디로 클램프)
func measure_index_at(song_time_value: float) -> int:
	if measures.is_empty():
		return -1
	if song_time_value < count_in_seconds:
		return -1
	@warning_ignore("integer_division")
	var m: int = int(floor((song_time_value - count_in_seconds) / bar_seconds))
	return clampi(m, 0, measures.size() - 1)

## 마지막 경계의 곡 시각(초)
func last_boundary_time() -> float:
	if flat.is_empty():
		return count_in_seconds
	return float(flat[flat.size() - 1]["time"])

func _emit(ev: Dictionary) -> Dictionary:
	_pending_events.append(ev)
	return ev

func _take_events() -> Array:
	var out := _pending_events.duplicate()
	_pending_events = []
	return out

# --- 프레임 갱신 ---

## 곡 시각·프레임 간격으로 갱신하고 이번 호출에서 생긴 이벤트 목록을 돌려준다.
func update(song_time_value: float, _delta: float = 0.0) -> Array:
	if state == "ready":
		state = "count_in"
	if state == "finished" or state == "result":
		return _take_events()
	# 카운트인 클릭
	if state == "count_in":
		while _next_count_tick < count_in_beats and song_time_value >= count_tick_time(_next_count_tick):
			_emit({"type": "count_tick", "n": _next_count_tick + 1})
			_next_count_tick += 1
		if song_time_value >= count_in_seconds:
			_enter_playing()
	if state == "playing":
		var m_now := measure_index_at(song_time_value)
		if m_now > _started_measure:
			for m in range(_started_measure + 1, m_now + 1):
				_started_measure = m
				_emit({"type": "measure_start", "measure": m})
		_process_misses(song_time_value)
		_check_finish(song_time_value)
	return _take_events()

func _enter_playing() -> void:
	state = "playing"
	_emit({"type": "playing_started"})
	if measures.size() > 0 and _started_measure < 0:
		_started_measure = 0
		_emit({"type": "measure_start", "measure": 0})

func _process_misses(song_time_value: float) -> void:
	for k in range(flat.size()):
		var fb: Dictionary = flat[k]
		if bool(fb["resolved"]):
			continue
		if song_time_value > float(fb["time"]) + GOOD_SECONDS:
			_miss_boundary(k)
		else:
			break

func _miss_boundary(k: int) -> void:
	var fb: Dictionary = flat[k]
	if bool(fb["resolved"]):
		return
	fb["resolved"] = true
	fb["result"] = "miss"
	var ms: Dictionary = measures[int(fb["measure"])]
	(ms["results"] as Array)[int(fb["index"])] = "miss"
	miss_count += 1
	combo = 0
	# 빈칸 마디: 첫 경계를 두드리지 못하고 놓치면 첫 도전 실패
	if int(ms["blank_index"]) >= 0 and int(fb["index"]) == 0 and not bool(ms["first_tap_seen"]):
		ms["first_tap_seen"] = true
		ms["blank_first_try"] = false
	_emit({
		"type": "miss",
		"measure": int(fb["measure"]),
		"boundary_index": int(fb["index"]),
		"boundary": fb["boundary"],
		"boundary_label": str(fb["label"]),
		"tick": int(fb["tick"]),
		"time": float(fb["time"]),
	})
	_finalize_measure_if_done(ms)

func _all_resolved() -> bool:
	for fb in flat:
		if not bool((fb as Dictionary)["resolved"]):
			return false
	return true

func _check_finish(song_time_value: float) -> void:
	if flat.is_empty():
		if song_time_value >= count_in_seconds + tail_seconds:
			state = "finished"
			_emit({"type": "finished"})
		return
	if not _all_resolved():
		return
	_all_resolved_seen = true
	if song_time_value >= last_boundary_time() + tail_seconds:
		state = "finished"
		_emit({"type": "finished"})

# --- 입력 판정 ---

## 두드림 입력. song_time_value = 입력 순간의 곡 시각(초). 이번 호출에서 생긴 이벤트 목록을 돌려준다.
func tap(song_time_value: float) -> Array:
	if state == "finished" or state == "result":
		_emit({"type": "ignored", "reason": "finished"})
		return _take_events()
	if song_time_value < count_in_seconds:
		# 카운트인 중 두드림은 판정하지 않는다(헛탭 아님)
		_emit({"type": "ignored", "reason": "count_in"})
		return _take_events()
	if state == "ready" or state == "count_in":
		# update가 아직 playing으로 넘어가지 않았어도 카운트인이 끝났으면 재생 중으로 본다
		if _next_count_tick < count_in_beats:
			while _next_count_tick < count_in_beats and song_time_value >= count_tick_time(_next_count_tick):
				_emit({"type": "count_tick", "n": _next_count_tick + 1})
				_next_count_tick += 1
		_enter_playing()
	# 1) 이 시각까지 마감된 경계는 놓침 처리
	_process_misses(song_time_value)
	# 2) 창 안의 미판정 경계 중 |오차| 최소
	var best := -1
	var best_abs := INF
	for k in range(flat.size()):
		var fb: Dictionary = flat[k]
		if bool(fb["resolved"]):
			continue
		var err_ms: float = (song_time_value - float(fb["time"])) * 1000.0
		if absf(err_ms) <= JudgeRules.GOOD_MS and absf(err_ms) < best_abs:
			best_abs = absf(err_ms)
			best = k
	if best >= 0:
		var fb2: Dictionary = flat[best]
		var delta_ms: float = (song_time_value - float(fb2["time"])) * 1000.0
		var grade := JudgeRules.judge_delta(delta_ms)
		if grade == "none":
			grade = "good"
		_judge_boundary(best, grade, delta_ms)
		_check_finish(song_time_value)
		return _take_events()
	# 3) 헛탭
	_stray(song_time_value)
	return _take_events()

func _judge_boundary(k: int, grade: String, delta_ms: float) -> void:
	var fb: Dictionary = flat[k]
	fb["resolved"] = true
	fb["result"] = grade
	var ms: Dictionary = measures[int(fb["measure"])]
	var bi: int = int(fb["index"])
	(ms["results"] as Array)[bi] = grade
	if grade == "perfect":
		perfect_count += 1
	else:
		good_count += 1
	combo += 1
	max_combo = maxi(max_combo, combo)
	var blank_label := ""
	# 빈칸 마디의 첫 입력이 첫 경계를 맞히면 첫 도전 성공
	if int(ms["blank_index"]) >= 0 and bi == 0 and not bool(ms["first_tap_seen"]):
		ms["first_tap_seen"] = true
		ms["blank_first_try"] = true
	if int(ms["blank_index"]) >= 0:
		blank_label = str(ms["blank_answer_label"])
	var fill_text := "%s 채움!" % str(fb["label"])
	_emit({
		"type": "judge",
		"grade": grade,
		"delta_ms": delta_ms,
		"measure": int(fb["measure"]),
		"boundary_index": bi,
		"boundary": fb["boundary"],
		"boundary_label": str(fb["label"]),
		"tick": int(fb["tick"]),
		"time": float(fb["time"]),
		"combo": combo,
		"fill_text": fill_text,
		"blank_answer": blank_label,
	})
	_finalize_measure_if_done(ms)

func _stray(song_time_value: float) -> void:
	stray_count += 1
	combo = 0
	var loc := SongClock.locate_at(song_time_value, count_in_seconds, bar_seconds)
	var cur_m: int = clampi(int(loc["bar"]), 0, maxi(0, measures.size() - 1))
	# 가장 가까운 '아직 판정되지 않은' 경계 (없으면 전체에서 가장 가까운 경계)
	var target_k := -1
	var target_abs := INF
	for k in range(flat.size()):
		var fb: Dictionary = flat[k]
		if bool(fb["resolved"]):
			continue
		var err_ms: float = absf(song_time_value - float(fb["time"]))
		if err_ms < target_abs:
			target_abs = err_ms
			target_k = k
	if target_k < 0:
		for k in range(flat.size()):
			var fb2: Dictionary = flat[k]
			var err_ms2: float = absf(song_time_value - float(fb2["time"]))
			if err_ms2 < target_abs:
				target_abs = err_ms2
				target_k = k
	if target_k < 0:
		_emit({"type": "stray", "measure": cur_m, "text": "지금은 쉬는 곳!", "ticks": 0, "direction": "early", "boundary_label": "", "boundary_index": -1, "boundary_measure": cur_m, "time": song_time_value})
		_take_events()
		return
	var tfb: Dictionary = flat[target_k]
	var t_time: float = float(tfb["time"])
	var diff: float = song_time_value - t_time
	var direction: String = "early" if diff < 0.0 else "late"
	# 격자 칸 차이: 경계 시각과의 차이를 격자 한 칸 길이로 나눠 반올림 (최소 1칸)
	var tick_len: float = bar_seconds / float(grid_n)
	var raw_ticks: float = absf(diff) / tick_len
	var ticks: int = maxi(1, int(round(raw_ticks)))
	if raw_ticks < 0.5:
		ticks = 1
	var target_label: String = str(tfb["label"])
	var t_measure: int = int(tfb["measure"])
	# 헛탭이 난 마디에 빈칸이 있고 아직 아무 입력도 없었다면 빈칸 첫 도전 실패
	var cur_ms: Dictionary = measures[cur_m]
	if int(cur_ms["blank_index"]) >= 0 and not bool(cur_ms["first_tap_seen"]):
		cur_ms["first_tap_seen"] = true
		cur_ms["blank_first_try"] = false
	cur_ms["stray_count"] = int(cur_ms["stray_count"]) + 1
	# 헛탭이 마디 완성 판정 전에 난 경우 그 마디는 완성 불가: results에 표시하지 않고 stray_count로만 막는다.
	# 이미 마디가 끝난 뒤(다음 마디에서) 난 헛탭은 다음 마디의 stray_count에 들어간다.
	var text := "지금은 쉬는 곳! " + JudgeRules.tap_error_text(target_label, direction, ticks, grid_n)
	var rec := {"boundary_label": target_label, "direction": direction, "ticks": ticks}
	strays.append(rec)
	_emit({
		"type": "stray",
		"measure": cur_m,
		"boundary_measure": t_measure,
		"boundary_index": int(tfb["index"]),
		"boundary": tfb["boundary"],
		"boundary_label": target_label,
		"direction": direction,
		"ticks": ticks,
		"text": text,
		"tap_tick": _tap_tick_abs(song_time_value),
		"target_tick": JudgeRules.boundary_tick(tfb["boundary"], grid_n) + _measure_start_tick(t_measure),
		"time": song_time_value,
	})
	# 헛탭이 난 마디가 이미 모든 경계를 판정했지만 아직 완성 처리되지 않았다면(있을 수 없지만) 안전하게 처리
	_finalize_measure_if_done(cur_ms)

## 곡 전체 기준 격자 칸(표시용): 경과한 마디 수 * grid_n + 마디 로컬 칸
func _tap_tick_abs(song_time_value: float) -> int:
	var loc := SongClock.locate_at(song_time_value, count_in_seconds, bar_seconds)
	if bool(loc["in_count_in"]):
		return 0
	return int(loc["bar"]) * grid_n + JudgeRules.tap_tick(float(loc["p"]), grid_n)

func _measure_start_tick(m: int) -> int:
	return m * grid_n

func _finalize_measure_if_done(ms: Dictionary) -> void:
	if bool(ms["finalized"]):
		return
	var results: Array = ms["results"]
	for r in results:
		if str(r) == "":
			return
	ms["finalized"] = true
	var m: int = int(ms["index"])
	var all_tapped: bool = JudgeRules.measure_complete(results)
	var stray_in_measure: int = int(ms["stray_count"])
	var completed: bool = all_tapped and stray_in_measure == 0
	if completed:
		var is_perfect: bool = JudgeRules.perfect_measure(results)
		ms["complete"] = true
		ms["mastered"] = true
		ms["perfect_measure"] = is_perfect
		measures_completed += 1
		if is_perfect:
			perfect_measures += 1
		var banner := "한 마디 완성! " + str(ms["recipe_spaced"])
		var blank_line := ""
		if int(ms["blank_index"]) >= 0:
			banner = "한 마디 완성! " + str(ms["recipe_solved_spaced"])
			blank_line = "? = %s" % str(ms["blank_answer_label"])
		_emit({
			"type": "measure_complete",
			"measure": m,
			"perfect": is_perfect,
			"recipe_text": str(ms["recipe_solved_text"]),
			"recipe_spaced": str(ms["recipe_solved_spaced"]),
			"banner": banner,
			"blank_line": blank_line,
			"blank_answer": str(ms["blank_answer_label"]),
			"time": float(ms["boundary_times"][(ms["boundary_times"] as Array).size() - 1]) if not (ms["boundary_times"] as Array).is_empty() else 0.0,
		})
	else:
		_emit({
			"type": "measure_failed",
			"measure": m,
			"miss": _count_result(results, "miss"),
			"stray": stray_in_measure,
			"time": float(ms["boundary_times"][(ms["boundary_times"] as Array).size() - 1]) if not (ms["boundary_times"] as Array).is_empty() else 0.0,
		})
	# 빈칸 마디인데 첫 시도 결과가 아직 없으면(예: 첫 입력이 없었는데 완성?) 안전하게 false
	if int(ms["blank_index"]) >= 0 and not bool(ms["first_tap_seen"]):
		ms["first_tap_seen"] = true
		ms["blank_first_try"] = false

func _count_result(results: Array, value: String) -> int:
	var n := 0
	for r in results:
		if str(r) == value:
			n += 1
	return n

# --- 조회·결과 ---

func accuracy() -> float:
	return JudgeRules.accuracy_percent(perfect_count, good_count, stray_count, total_boundaries)

## 연주 중 HUD용 정확도(%): 지금까지 판정한 경계를 기준으로 계산한다 (판정 전에는 100.0).
## 곡이 끝나면 accuracy()와 같아진다.
func running_accuracy() -> float:
	var judged: int = perfect_count + good_count + miss_count
	if judged <= 0:
		return 100.0 if stray_count == 0 else 0.0
	return JudgeRules.accuracy_percent(perfect_count, good_count, stray_count, judged)

func stars() -> int:
	return JudgeRules.stars_for(accuracy())

func is_full_combo() -> bool:
	return JudgeRules.full_combo(perfect_count, good_count, stray_count, total_boundaries)

func judged_count() -> int:
	return perfect_count + good_count + miss_count

## 다음(아직 판정 안 된) 경계의 flat 인덱스. 없으면 -1. (가이드 표시용 — 일반 모드에서는 치기 전에 그리지 않는다)
func next_unresolved_index() -> int:
	for k in range(flat.size()):
		if not bool((flat[k] as Dictionary)["resolved"]):
			return k
	return -1

func measure_state(m: int) -> Dictionary:
	if m < 0 or m >= measures.size():
		return {}
	return measures[m]

func flat_boundary(k: int) -> Dictionary:
	if k < 0 or k >= flat.size():
		return {}
	return flat[k]

## 결과 요약 (state가 finished/result일 때 의미 있음; 언제 호출해도 현재 집계로 계산)
func result() -> Dictionary:
	var mastered_list: Array = []
	var blank_first_list: Array = []
	var blank_answers: Array = []
	for m in range(measures.size()):
		var ms: Dictionary = measures[m]
		if bool(ms["mastered"]):
			mastered_list.append({
				"index": m,
				"recipe": str(ms["recipe_solved_text"]),
				"perfect_measure": bool(ms["perfect_measure"]),
			})
		if int(ms["blank_index"]) >= 0:
			blank_first_list.append({"index": m, "first_try": bool(ms["blank_first_try"])})
			blank_answers.append({
				"measure": m,
				"answer": str(ms["blank_answer_label"]),
				"recipe_spaced": str(ms["recipe_solved_spaced"]),
				"first_try": bool(ms["blank_first_try"]),
			})
	var acc := accuracy()
	var st := stars()
	return {
		"song_id": song_id,
		"title": title,
		"practice": practice,
		"challenge": challenge,
		"mode": mode,
		"accuracy": acc,
		"stars": st,
		"cleared": acc >= JudgeRules.STAR_1,
		"perfect": perfect_count,
		"good": good_count,
		"miss": miss_count,
		"stray": stray_count,
		"total_boundaries": total_boundaries,
		"max_combo": max_combo,
		"full_combo": is_full_combo(),
		"measures_completed": measures_completed,
		"measures_total": measures.size(),
		"perfect_measures": perfect_measures,
		"error_summary": JudgeRules.error_summary(strays, grid_n, 2),
		"mastered": mastered_list,
		"blank_first_try": blank_first_list,
		"blank_answers": blank_answers,
		"speed": speed,
	}

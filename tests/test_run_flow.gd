# tests/test_run_flow.gd — 곡 세션 상태 전이·판정·마디 완성·빈칸·오차 요약 테스트 (Phase 3 Step 3.5)
# 실행: Godot --headless --path . -s res://tests/test_run_flow.gd
extends SceneTree

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func check_eq(actual: Variant, expected: Variant, msg: String) -> void:
	check(actual == expected, "%s (got %s, want %s)" % [msg, str(actual), str(expected)])

func check_near(actual: float, expected: float, tol: float, msg: String) -> void:
	check(absf(actual - expected) <= tol, "%s (got %.4f, want %.4f ± %.4f)" % [msg, actual, expected, tol])

func count_type(events: Array, type_name: String) -> int:
	var n := 0
	for e in events:
		if str((e as Dictionary).get("type", "")) == type_name:
			n += 1
	return n

func find_events(events: Array, type_name: String) -> Array:
	var out: Array = []
	for e in events:
		if str((e as Dictionary).get("type", "")) == type_name:
			out.append(e)
	return out

func key_of(measure: int, index: int) -> String:
	return "%d#%d" % [measure, index]

## 곡을 처음부터 끝까지 시뮬레이션한다.
## tap_offsets: { "m#i": 초(기본 0.0) }, skip: { "m#i": true } → 그 경계는 두드리지 않음(놓침)
## stray_taps: [{"time": 초, "boundary_label": "...", "direction": "early"}...] → 추가 헛탭 (time만 사용)
## 반환: {"flow": SongFlow, "events": Array}
func simulate(song: Dictionary, practice: bool, tap_offsets: Dictionary = {}, skip: Dictionary = {}, stray_taps: Array = [], fps: float = 60.0) -> Dictionary:
	var flow := SongFlow.new(song, practice)
	flow.begin()
	var events: Array = []
	var taps: Array = []
	for fb in flow.flat:
		var k := key_of(int(fb["measure"]), int(fb["index"]))
		if skip.has(k):
			continue
		var off: float = float(tap_offsets.get(k, 0.0))
		taps.append({"time": float(fb["time"]) + off})
	for st in stray_taps:
		taps.append({"time": float((st as Dictionary)["time"])})
	taps.sort_custom(func(a, b): return float(a["time"]) < float(b["time"]))
	var ti := 0
	var t := 0.0
	var step := 1.0 / fps
	var limit := float(song["bar_seconds"]) * float((song["measures"] as Array).size() + 2) + 3.0
	var guard := 0
	while flow.state != "finished" and t < limit and guard < 20000:
		guard += 1
		while ti < taps.size() and float(taps[ti]["time"]) <= t:
			events.append_array(flow.tap(float(taps[ti]["time"])))
			ti += 1
		events.append_array(flow.update(t, step))
		t += step
	# 남은 탭(마지막 경계 뒤)이 있으면 처리
	while ti < taps.size():
		events.append_array(flow.tap(float(taps[ti]["time"])))
		ti += 1
	return {"flow": flow, "events": events}

func _init() -> void:
	var db := ChartDB.load_from_file()
	var s1 := db.get_song("song-1")
	var s2 := db.get_song("song-2")
	var s3 := db.get_song("song-3")
	var s4 := db.get_song("song-4")

	# 1. 상태 전이: ready → count_in → playing → finished
	var f := SongFlow.new(s1)
	check_eq(f.state, "ready", "초기 상태 ready")
	check_eq(f.total_boundaries, 34, "1곡 전체 경계 34개")
	check_eq(f.measure_count(), 12, "1곡 마디 12개")
	check_eq(f.speed, 1.0, "일반 모드 speed 1.0")
	check(absf(f.count_in_seconds - 2.5) < 0.0001, "카운트인 2.5초(1마디)")
	f.begin()
	check_eq(f.state, "count_in", "begin() → count_in")
	var ev0 := f.update(0.0, 0.016)
	check_eq(ev0.size(), 1, "t=0에서 count_tick 1개")
	check_eq(str(ev0[0]["type"]), "count_tick", "첫 이벤트는 count_tick")
	check_eq(int(ev0[0]["n"]), 1, "첫 클릭 n=1")
	var ig := f.tap(1.0)
	check_eq(str(ig[0]["type"]), "ignored", "카운트인 중 두드림은 ignored")
	check_eq(f.stray_count, 0, "카운트인 중 두드림은 헛탭 아님")
	check_eq(count_type(f.update(0.625, 0.016), "count_tick"), 1, "0.625초에 두 번째 클릭")
	check_eq(count_type(f.update(1.25, 0.016), "count_tick"), 1, "1.25초에 세 번째 클릭")
	check_eq(count_type(f.update(1.875, 0.016), "count_tick"), 1, "1.875초에 네 번째 클릭")
	var evp := f.update(2.5, 0.016)
	check_eq(f.state, "playing", "2.5초에 playing 시작")
	check_eq(count_type(evp, "playing_started"), 1, "playing_started 이벤트")
	var ms0 := find_events(evp, "measure_start")
	check_eq(ms0.size(), 1, "measure_start 0 이벤트")
	check_eq(int(ms0[0]["measure"]), 0, "첫 마디는 0")
	check_eq(f.measure_index_at(1.0), -1, "measure_index_at(카운트인) = -1")
	check_eq(f.measure_index_at(2.5), 0, "measure_index_at(2.5) = 0")
	check_eq(f.measure_index_at(3.75), 0, "measure_index_at(3.75) = 0")
	check_eq(f.measure_index_at(5.0), 1, "measure_index_at(5.0) = 1")
	check_eq(f.measure_index_at(32.5), 11, "measure_index_at(곡 끝) = 11로 클램프")

	# 2. 1곡 완벽 플레이
	var r1 := simulate(s1, false)
	var f1: SongFlow = r1["flow"]
	var ev1: Array = r1["events"]
	check_eq(f1.state, "finished", "완벽 플레이 후 state=finished")
	var res1 := f1.result()
	check_near(float(res1["accuracy"]), 100.0, 0.001, "전부 완벽 → 정확도 100.0")
	check_eq(int(res1["stars"]), 3, "전부 완벽 → 별 3")
	check_eq(int(res1["perfect"]), 34, "perfect 34")
	check_eq(int(res1["good"]), 0, "good 0")
	check_eq(int(res1["miss"]), 0, "miss 0")
	check_eq(int(res1["stray"]), 0, "stray 0")
	check_eq(int(res1["max_combo"]), 34, "max_combo 34")
	check(bool(res1["full_combo"]), "full_combo true")
	check(bool(res1["cleared"]), "cleared true")
	check_eq(int(res1["measures_completed"]), 12, "마디 완성 12")
	check_eq(int(res1["perfect_measures"]), 12, "완벽한 마디 12")
	check_eq((res1["mastered"] as Array).size(), 12, "도감 등록 후보 12")
	check_eq((res1["error_summary"] as Array).size(), 0, "오차 요약 없음")
	check_eq((res1["blank_first_try"] as Array).size(), 0, "1곡 빈칸 목록 없음")
	check_eq(count_type(ev1, "count_tick"), 4, "카운트인 클릭 4")
	check_eq(count_type(ev1, "playing_started"), 1, "playing_started 1")
	check_eq(count_type(ev1, "measure_start"), 12, "measure_start 12")
	check_eq(count_type(ev1, "judge"), 34, "judge 이벤트 34")
	check_eq(count_type(ev1, "measure_complete"), 12, "measure_complete 12")
	check_eq(count_type(ev1, "measure_failed"), 0, "measure_failed 0")
	check_eq(count_type(ev1, "miss"), 0, "miss 이벤트 0")
	check_eq(count_type(ev1, "stray"), 0, "stray 이벤트 0")
	check_eq(count_type(ev1, "finished"), 1, "finished 이벤트 1")
	var comps1 := find_events(ev1, "measure_complete")
	var comp0: Dictionary = comps1[0]
	check_eq(str(comp0["banner"]), "한 마디 완성! 1/2 + 1/2 = 1", "0마디 완성 배너")
	check(bool(comp0["perfect"]), "0마디 완벽한 마디")
	check_eq(str(comp0["recipe_text"]), "1/2+1/2=1", "0마디 레시피 문자열")
	var comp2: Dictionary = comps1[2]
	check_eq(str(comp2["banner"]), "한 마디 완성! 1/2 + 1/4 + 1/4 = 1", "2마디 완성 배너")
	# judge 이벤트 순서·내용
	var judges1 := find_events(ev1, "judge")
	var j_first: Dictionary = judges1[0]
	check_eq(str(j_first["grade"]), "perfect", "첫 판정 perfect")
	check_eq(str(j_first["boundary_label"]), "1/2", "첫 경계 라벨 1/2")
	check_eq(int(j_first["measure"]), 0, "첫 판정 마디 0")
	check_eq(str(j_first["fill_text"]), "1/2 채움!", "첫 채움 문구")
	check_eq(int(j_first["combo"]), 1, "첫 콤보 1")
	check(absf(float(j_first["time"]) - 3.75) < 0.0001, "첫 경계 시각 3.75초 (2.5 + 1.25)")
	check_eq(str(judges1[1]["boundary_label"]), "1", "0마디 두 번째 경계 라벨 1")
	check(absf(float(judges1[1]["time"]) - 5.0) < 0.0001, "0마디 끝 경계 시각 5.0초")
	check_eq(int(judges1[4]["measure"]), 2, "세 번째 마디 첫 판정 measure=2")
	check_eq(str(judges1[4]["boundary_label"]), "1/2", "2마디 첫 경계 1/2")
	check_eq(str(judges1[5]["boundary_label"]), "3/4", "2마디 두 번째 경계 3/4")
	check(absf(float(judges1[5]["time"]) - 9.375) < 0.0001, "3/4 경계 시각 9.375초 (2.5+2*2.5+1.875)")
	# finished는 마지막 경계 + 여운(0.625초) 뒤
	check(absf(f1.last_boundary_time() - 32.5) < 0.0001, "마지막 경계 시각 32.5초")
	var fin_events := find_events(ev1, "finished")
	check_eq(fin_events.size(), 1, "finished 이벤트 1개")

	# 3. 모두 '좋아요'(+90ms) 플레이: 정확도 70.0, 별 1, 풀콤보 유지, 완벽한 마디 0
	var off_good := {}
	for m in range(12):
		var ms_state: Dictionary = f1.measure_state(m)
		for i in range((ms_state["boundaries"] as Array).size()):
			off_good[key_of(m, i)] = 0.09
	var r2 := simulate(s1, false, off_good)
	var f2: SongFlow = r2["flow"]
	var res2 := f2.result()
	check_eq(int(res2["good"]), 34, "전부 좋아요 → good 34")
	check_eq(int(res2["perfect"]), 0, "전부 좋아요 → perfect 0")
	check_near(float(res2["accuracy"]), 70.0, 0.001, "전부 좋아요 → 정확도 70.0")
	check_eq(int(res2["stars"]), 1, "정확도 70.0 → 별 1")
	check(bool(res2["full_combo"]), "좋아요만이어도 풀콤보")
	check_eq(int(res2["measures_completed"]), 12, "좋아요만이어도 마디 완성 12")
	check_eq(int(res2["perfect_measures"]), 0, "완벽한 마디 0")
	var j2: Array = find_events(r2["events"], "judge")
	check_eq(str(j2[0]["grade"]), "good", "+90ms는 good")
	check(absf(float(j2[0]["delta_ms"]) - 90.0) < 0.01, "delta_ms ≈ +90")
	# 이른 -50ms는 완벽
	var r2b := simulate(s1, false, {key_of(0, 0): -0.05, key_of(0, 1): -0.11})
	var j2b: Array = find_events(r2b["events"], "judge")
	check_eq(str(j2b[0]["grade"]), "perfect", "-50ms는 perfect")
	check(absf(float(j2b[0]["delta_ms"]) + 50.0) < 0.01, "delta_ms ≈ -50")
	check_eq(str(j2b[1]["grade"]), "good", "-110ms는 good")

	# 4. 한 경계 놓침(skip): 정확도·별·콤보·마디 완성·도감
	var r3 := simulate(s1, false, {}, {key_of(0, 0): true})
	var f3: SongFlow = r3["flow"]
	var res3 := f3.result()
	check_eq(int(res3["miss"]), 1, "놓침 1")
	check_eq(int(res3["perfect"]), 33, "놓침 1이면 perfect 33")
	check_near(float(res3["accuracy"]), 97.1, 0.001, "33/34 완벽 → 97.1%")
	check_eq(int(res3["stars"]), 3, "97.1% → 별 3")
	check(not bool(res3["full_combo"]), "놓침 있으면 풀콤보 아님")
	check_eq(int(res3["measures_completed"]), 11, "마디 완성 11 (0마디 실패)")
	var mastered3: Array = res3["mastered"]
	check_eq(mastered3.size(), 11, "도감 후보 11개")
	var has_m0 := false
	for mm in mastered3:
		if int((mm as Dictionary)["index"]) == 0:
			has_m0 = true
	check(not has_m0, "실패한 0마디는 도감에 없다")
	check_eq(count_type(r3["events"], "measure_failed"), 1, "measure_failed 1")
	check_eq(count_type(r3["events"], "measure_complete"), 11, "measure_complete 11")
	var miss_events := find_events(r3["events"], "miss")
	check_eq(miss_events.size(), 1, "miss 이벤트 1개")
	check_eq(str(miss_events[0]["boundary_label"]), "1/2", "놓친 경계 라벨 1/2")
	check(absf(float(miss_events[0]["time"]) - 3.75) < 0.0001, "놓친 경계 시각 3.75초")
	# 놓침 후 콤보가 0에서 다시 시작하는지: 첫 judge는 combo 1
	var j3: Array = find_events(r3["events"], "judge")
	check_eq(int(j3[0]["combo"]), 1, "놓침 뒤 첫 성공 콤보 1")
	check_eq(int(res3["max_combo"]), 33, "max_combo 33 (마지막 경계까지 연속)")

	# 5. 헛탭(stray): 콤보 0·정확도 −20%p·문구·요약
	var r4 := simulate(s1, false, {}, {}, [{"time": 2.5 + 0.3}])
	var f4: SongFlow = r4["flow"]
	var res4 := f4.result()
	check_eq(int(res4["stray"]), 1, "헛탭 1")
	check_eq(int(res4["perfect"]), 34, "헛탭이 있어도 경계는 모두 완벽")
	check_near(float(res4["accuracy"]), 97.6, 0.001, "완벽 34 + 헛탭 1 → 97.6% (헛탭 가중 80)")
	check_eq(int(res4["stars"]), 3, "97.6% → 별 3")
	check(not bool(res4["full_combo"]), "헛탭 있으면 풀콤보 아님")
	check_eq(int(res4["measures_completed"]), 11, "헛탭이 난 0마디는 완성 아님 → 11")
	check_eq(int(res4["max_combo"]), 34, "헛탭 뒤 콤보는 0부터지만 최대 콤보 34")
	var stray_events := find_events(r4["events"], "stray")
	check_eq(stray_events.size(), 1, "stray 이벤트 1개")
	var se: Dictionary = stray_events[0]
	check_eq(int(se["measure"]), 0, "헛탭이 난 마디 0")
	check_eq(str(se["boundary_label"]), "1/2", "가장 가까운 경계 라벨 1/2")
	check_eq(str(se["direction"]), "early", "0.3초(1/2 경계 0.95초 전) → early")
	check_eq(int(se["ticks"]), 2, "0.95초 / 0.625초 = 1.52 → 2칸")
	check_eq(str(se["text"]), "지금은 쉬는 곳! 1/2 경계보다 2칸(1/2) 일찍!", "헛탭 문구")
	var err4: Array = res4["error_summary"]
	check_eq(err4.size(), 1, "오차 요약 1개")
	check_eq(str(err4[0]["text"]), "1/2 경계에서 2칸(1/2) 이르게 — 1회", "오차 요약 문구")
	# 헛탭 직후 콤보 0 확인 (이벤트 순서: stray 다음 judge의 combo가 1)
	var combo_after_stray := -1
	var seen_stray := false
	for e in r4["events"]:
		if str(e["type"]) == "stray":
			seen_stray = true
		elif seen_stray and str(e["type"]) == "judge":
			combo_after_stray = int(e["combo"])
			break
	check_eq(combo_after_stray, 1, "헛탭 뒤 첫 성공 콤보 = 1")

	# 6. 3곡: 3/8 경계를 1/4(한 칸 일찍)에서 치면 헛탭 문구
	# 3곡 6번째 마디(인덱스 5): 3/8+1/8+1/4+1/4, 마디 시작 2.5+12.5=15.0, 3/8 경계 0.9375초 → 15.9375
	# 1/4 지점(마디 로컬 0.625초) = 15.625초에 두드림 → 1칸(1/8) 이르게
	var stray3 := [{"time": 15.625}]
	var r5 := simulate(s3, false, {}, {}, stray3)
	var st5 := find_events(r5["events"], "stray")
	check_eq(st5.size(), 1, "3곡 헛탭 1개")
	if st5.size() > 0:
		check_eq(str(st5[0]["boundary_label"]), "3/8", "3곡: 3/8 경계")
		check_eq(str(st5[0]["direction"]), "early", "3곡: 일찍")
		check_eq(int(st5[0]["ticks"]), 1, "3곡: 1칸")
		check_eq(str(st5[0]["text"]), "지금은 쉬는 곳! 3/8 경계보다 1칸(1/8) 일찍!", "3곡 헛탭 문구")
		check_eq(int(st5[0]["boundary_measure"]), 5, "3곡: 대상 마디 5")
	var f5: SongFlow = r5["flow"]
	check_eq(int(f5.result()["measures_completed"]), 15, "3곡 헛탭 1 → 마디 완성 15/16")
	check_eq(int(f5.measure_state(5)["stray_count"]), 1, "3곡 5마디 stray_count 1")
	check_eq(str(f5.measure_state(5)["boundary_labels"][0]), "3/8", "3곡 5마디 첫 경계 3/8")
	check_eq(int(f5.measure_state(5)["boundary_ticks"][0]), 3, "3곡 5마디 3/8 tick = 3")
	check_eq((f5.measure_state(5)["boundary_times"] as Array).size(), 4, "3곡 5마디 경계 4개")

	# 7. 4곡 빈칸 마디: 정답·첫 도전 성공·배너·도감 레시피
	var r6 := simulate(s4, false)
	var f6: SongFlow = r6["flow"]
	var res6 := f6.result()
	check_eq(f6.state, "finished", "4곡 완주")
	check_near(float(res6["accuracy"]), 100.0, 0.001, "4곡 전부 완벽 → 100.0")
	check_eq(int(res6["stars"]), 3, "4곡 별 3")
	var blanks: Array = res6["blank_answers"]
	check_eq(blanks.size(), 5, "4곡 빈칸 마디 5개")
	var expected_answers := {4: "1/2", 5: "5/8", 7: "1/3", 10: "1/6", 12: "1/2"}
	var all_first_try := true
	for b in blanks:
		var m: int = int((b as Dictionary)["measure"])
		check_eq(str((b as Dictionary)["answer"]), str(expected_answers[m]), "4곡 %d마디 ?의 답 = %s" % [m, str(expected_answers[m])])
		if not bool((b as Dictionary)["first_try"]):
			all_first_try = false
	check(all_first_try, "4곡 빈칸 5개 모두 첫 도전 성공")
	var bft: Array = res6["blank_first_try"]
	check_eq(bft.size(), 5, "blank_first_try 5개")
	# measure 5: 1/4 + ? + 1/8
	var m5: Dictionary = f6.measure_state(5)
	check_eq(int(m5["blank_index"]), 1, "5마디 blank_index = 1")
	check_eq(str(m5["blank_answer_label"]), "5/8", "5마디 ?의 답 5/8")
	check_eq((m5["boundaries"] as Array).size(), 3, "5마디 경계 3개 (1/4, 7/8, 1)")
	check_eq(str(m5["boundary_labels"][0]), "1/4", "5마디 경계0 = 1/4")
	check_eq(str(m5["boundary_labels"][1]), "7/8", "5마디 경계1 = 7/8")
	check_eq(str(m5["boundary_labels"][2]), "1", "5마디 경계2 = 1")
	check_eq(int(m5["boundary_ticks"][1]), 21, "5마디 7/8 tick(24) = 21")
	var comps6 := find_events(r6["events"], "measure_complete")
	var comp_m5: Dictionary = {}
	for c in comps6:
		if int((c as Dictionary)["measure"]) == 5:
			comp_m5 = c
	check(not comp_m5.is_empty(), "5마디 measure_complete 이벤트 있음")
	if not comp_m5.is_empty():
		check_eq(str(comp_m5["banner"]), "한 마디 완성! 1/4 + 5/8 + 1/8 = 1", "5마디 완성 배너(빈칸 해 포함)")
		check_eq(str(comp_m5["blank_line"]), "? = 5/8", "5마디 ? = 5/8 한 줄")
		check_eq(str(comp_m5["recipe_text"]), "1/4+5/8+1/8=1", "5마디 도감 레시피")
	var mastered6: Array = res6["mastered"]
	var rec5 := ""
	for mm in mastered6:
		if int((mm as Dictionary)["index"]) == 5:
			rec5 = str((mm as Dictionary)["recipe"])
	check_eq(rec5, "1/4+5/8+1/8=1", "도감 등록 레시피(5마디) = 1/4+5/8+1/8=1")
	# 5마디 judge 이벤트 fill_text
	var judges6 := find_events(r6["events"], "judge")
	var m5_fills: Array = []
	for j in judges6:
		if int((j as Dictionary)["measure"]) == 5:
			m5_fills.append(str((j as Dictionary)["fill_text"]))
	check_eq(m5_fills, ["1/4 채움!", "7/8 채움!", "1 채움!"], "5마디 채움 문구")
	# 4곡 총 경계 수 = 3+3+4+5+2+3+4+3+4+4+3+4+3+4+4+3 = 56
	check_eq(f6.total_boundaries, 56, "4곡 전체 경계 56개")

	# 8. 4곡 빈칸 첫 도전 실패: 5마디 첫 경계(1/4)를 놓치면 그 마디 first_try=false, 나머지는 true
	var r7 := simulate(s4, false, {}, {key_of(5, 0): true})
	var res7: SongFlow = r7["flow"]
	var res7d := res7.result()
	var ft7 := {}
	for b in res7d["blank_first_try"]:
		ft7[int((b as Dictionary)["index"])] = bool((b as Dictionary)["first_try"])
	check_eq(ft7.get(5, true), false, "5마디 첫 경계 놓침 → first_try false")
	check_eq(ft7.get(4, false), true, "4마디 first_try true")
	check_eq(ft7.get(7, false), true, "7마디 first_try true")
	check_eq(ft7.get(10, false), true, "10마디 first_try true")
	check_eq(ft7.get(12, false), true, "12마디 first_try true")
	# 8b. 빈칸 마디(7번: ? + 1/3 + 1/3, 마디 시작 20.0초, 첫 경계 1/3=20.8333초)에서 헛탭 → first_try false
	var r8 := simulate(s4, false, {}, {}, [{"time": 20.3}])
	var res8 := (r8["flow"] as SongFlow).result()
	var ft8 := {}
	for b in res8["blank_first_try"]:
		ft8[int((b as Dictionary)["index"])] = bool((b as Dictionary)["first_try"])
	check_eq(ft8.get(7, true), false, "7마디 헛탭 → first_try false")
	check_eq(ft8.get(5, false), true, "5마디는 그대로 true")
	var st8 := find_events(r8["events"], "stray")
	check_eq(st8.size(), 1, "4곡 헛탭 1개")
	if st8.size() > 0:
		# 20.8333 - 20.3 = 0.5333초, 한 칸(24격자) = 0.10417초 → 5.12칸 → 5칸, 5/24
		check_eq(str(st8[0]["boundary_label"]), "1/3", "4곡 헛탭 대상 1/3 경계")
		check_eq(int(st8[0]["ticks"]), 5, "4곡 헛탭 5칸")
		check_eq(int(st8[0]["boundary_measure"]), 7, "4곡 헛탭 대상 마디 7")
		var stray_text8 := str(st8[0]["text"])
		check(stray_text8.begins_with("지금은 쉬는 곳! 1/3 경계보다 5칸("), "4곡 헛탭 문구 시작")

	# 9. 경계 직후 늦은 탭(마디를 넘어가도 이전 마디 마지막 경계로 판정)
	# 1곡 0마디 마지막 경계(5.0초)를 +80ms에 침 → good, 마디 0 완성
	var r9 := simulate(s1, false, {key_of(0, 1): 0.08})
	var j9: Array = find_events(r9["events"], "judge")
	var j9_m0_b1: Dictionary = {}
	for j in j9:
		if int((j as Dictionary)["measure"]) == 0 and int((j as Dictionary)["boundary_index"]) == 1:
			j9_m0_b1 = j
	check(not j9_m0_b1.is_empty(), "늦은 탭도 0마디 마지막 경계로 판정")
	if not j9_m0_b1.is_empty():
		check_eq(str(j9_m0_b1["grade"]), "good", "늦은 탭(+80ms) grade = good")
	check_eq(int((r9["flow"] as SongFlow).result()["measures_completed"]), 12, "늦은 탭이어도 마디 완성 12 (모두 good/perfect)")
	# 9b. 경계 +150ms는 놓침 뒤 헛탭이 된다
	var r9b := simulate(s1, false, {}, {}, [{"time": 2.5 + 1.25 + 0.15}])
	var st9b := find_events(r9b["events"], "stray")
	check_eq(st9b.size(), 1, "경계 +150ms 입력은 헛탭")
	var f9b: SongFlow = r9b["flow"]
	# 경계는 모두 정상으로 쳤고 +150ms 추가 입력만 헛탭 → 완벽 34 + 헛탭 1 = 97.6%
	check_eq(f9b.perfect_count, 34, "늦은 추가 입력이 있어도 경계 34개는 모두 판정")
	check_eq(f9b.stray_count, 1, "추가 입력은 헛탭 1")
	check_near(float(f9b.accuracy()), 97.6, 0.001, "완벽 34 + 헛탭 1 → 97.6% (헛탭 가중 80)")
	check_eq(int(f9b.result()["stars"]), 3, "97.6% → 별 3")
	check(not bool(f9b.result()["full_combo"]), "헛탭이 있으면 풀콤보 아님")

	# 10. 연습 모드: speed 0.75, practice 표시, 판정 로직 동일
	var f10 := SongFlow.new(s1, true)
	check_eq(f10.speed, 0.75, "연습 모드 speed 0.75")
	var r10 := simulate(s1, true)
	var res10: SongFlow = r10["flow"]
	var res10d := res10.result()
	check(bool(res10d["practice"]), "연습 결과 practice = true")
	check_near(float(res10d["speed"]), 0.75, 0.0001, "연습 결과 speed 0.75")
	check_near(float(res10d["accuracy"]), 100.0, 0.001, "연습 모드도 판정 로직 동일 (100%)")
	# 일반 모드 결과는 practice=false
	check(not bool(res1["practice"]), "일반 결과 practice = false")

	# 11. 결과: 별 0 (아쉬워요) — 1곡에서 절반 놓침
	var skip_many := {}
	for m in range(12):
		for i in range((f1.measure_state(m)["boundaries"] as Array).size()):
			if (m + i) % 2 == 0:
				skip_many[key_of(m, i)] = true
	var r11 := simulate(s1, false, {}, skip_many)
	var res11: SongFlow = r11["flow"]
	var res11d := res11.result()
	check(float(res11d["accuracy"]) < 70.0, "절반 놓침 → 정확도 70% 미만")
	check_eq(int(res11d["stars"]), 0, "정확도 70% 미만 → 별 0")
	check(not bool(res11d["cleared"]), "별 0 → cleared false")

	# 12. 다음 경계 접근: next_unresolved_index·judged_count
	var f12 := SongFlow.new(s1)
	f12.begin()
	f12.update(0.0, 0.016)
	f12.update(2.5, 0.016)
	f12.update(3.6, 0.016)
	check_eq(f12.judged_count(), 0, "아직 판정 전")
	check_eq(f12.next_unresolved_index(), 0, "첫 미판정 경계 인덱스 0")
	var t0: Array = f12.tap(3.75)
	check_eq(str(t0[0]["type"]), "judge", "3.75초 탭 → judge")
	check_eq(f12.next_unresolved_index(), 1, "판정 뒤 다음 경계 인덱스 1")
	check_eq(f12.judged_count(), 1, "judged_count 1")
	# 같은 경계를 두 번 칠 수 없다: 3.76초에 또 치면 헛탭
	var t1: Array = f12.tap(3.76)
	var has_stray := false
	for e in t1:
		if str((e as Dictionary)["type"]) == "stray":
			has_stray = true
	check(has_stray, "이미 판정한 경계는 다시 판정되지 않고 헛탭")
	check_eq(f12.perfect_count, 1, "경계는 한 번만 판정")
	check_eq(f12.stray_count, 1, "두 번째 입력은 헛탭 1")

	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

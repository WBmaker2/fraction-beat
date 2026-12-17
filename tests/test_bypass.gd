# tests/test_bypass.gd — 우회 3종 차단 실측 (Phase 3 Step 3.7, docs/phase3-gate.md 근거)
# ① 모든 눈금을 두드리기 → 헛탭 누적으로 정확도 < 70%·클리어 불가
# ② 악보를 무시한 무작위 두드림 → 클리어 불가
# ③ 연습(가이드) 모드 만점 → 별·해금·도감·기록에 반영되지 않음
# + 정상 플레이(경계에서 두드리기) 12곡 모두 100%·별 3개 클리어
# v2(2026-12-18): 4곡 하드코딩 제거 → songs.json의 모든 곡을 돈다.
# 실행: Godot --headless --path . -s res://tests/test_bypass.gd
extends SceneTree

const TEST_SAVE := "user://test_bypass_save.json"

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

## 예정된 시각 목록(tap_times)대로 두드리며 곡을 끝까지 진행한다.
func play_with_tap_times(song: Dictionary, practice: bool, tap_times: Array, fps: float = 120.0) -> SongFlow:
	var flow := SongFlow.new(song, practice)
	flow.begin()
	var taps: Array = tap_times.duplicate()
	taps.sort()
	var ti := 0
	var t := 0.0
	var step := 1.0 / fps
	var limit := float(song["bar_seconds"]) * float((song["measures"] as Array).size() + 2) + 3.0
	var guard := 0
	while flow.state != "finished" and t < limit and guard < 90000:
		guard += 1
		while ti < taps.size() and float(taps[ti]) <= t:
			flow.tap(float(taps[ti]))
			ti += 1
		flow.update(t, step)
		t += step
	while ti < taps.size():
		flow.tap(float(taps[ti]))
		ti += 1
	return flow

func boundary_tap_times(song: Dictionary, offset: float = 0.0) -> Array:
	var probe := SongFlow.new(song)
	var out: Array = []
	for fb in probe.flat:
		out.append(float((fb as Dictionary)["time"]) + offset)
	return out

func every_tick_tap_times(song: Dictionary) -> Array:
	var bar := float(song["bar_seconds"])
	var count_in := bar
	var grid_n := int(song["grid_n"])
	var n_measures: int = (song["measures"] as Array).size()
	var out: Array = []
	for m in range(n_measures):
		for k in range(grid_n):
			out.append(count_in + float(m) * bar + float(k) * bar / float(grid_n))
	# 마지막 마디 끝(1)도 한 번 두드린다 (가장 공평하게)
	out.append(count_in + float(n_measures) * bar)
	return out

func random_tap_times(song: Dictionary, seed_value: int, min_gap: float = 0.22, max_gap: float = 0.55) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bar := float(song["bar_seconds"])
	var count_in := bar
	var n_measures: int = (song["measures"] as Array).size()
	var limit := count_in + float(n_measures) * bar
	var out: Array = []
	var t := count_in + 0.35
	while t < limit:
		out.append(t)
		t += rng.randf_range(min_gap, max_gap)
	return out

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var save_game: Node = root.get_node_or_null("SaveGame")
	check(save_game != null, "SaveGame 오토로드 존재")
	if save_game == null:
		print("passed=%d failed=%d" % [passed, failed])
		quit(1)
		return
	var abs_save: String = ProjectSettings.globalize_path(TEST_SAVE)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	save_game.set("save_path", TEST_SAVE)
	save_game.call("reset_progress", false)
	var db := ChartDB.load_from_file()
	var all_songs: Array = db.songs.duplicate()
	var s4 := db.get_song("song-4")
	check_eq(all_songs.size(), 12, "우회 검사 대상 12곡")

	# ① 모든 눈금(격자 칸)을 두드리기 — 12곡 모두 실패해야 한다
	print("== 우회 1: 모든 눈금 두드리기 ==")
	for song in all_songs:
		var sid: String = str(song["id"])
		var flow := play_with_tap_times(song, false, every_tick_tap_times(song))
		var res := flow.result()
		print("  %s: 정확도 %.1f%% · 별 %d · 완벽 %d · 좋아요 %d · 놓침 %d · 헛탭 %d / 경계 %d" % [sid, float(res["accuracy"]), int(res["stars"]), int(res["perfect"]), int(res["good"]), int(res["miss"]), int(res["stray"]), int(res["total_boundaries"])])
		check(float(res["accuracy"]) < 70.0, "%s 모든 눈금 두드리기 → 정확도 70%% 미만 (%.1f%%)" % [sid, float(res["accuracy"])])
		check_eq(int(res["stars"]), 0, "%s 모든 눈금 두드리기 → 별 0개(클리어 불가)" % sid)
		check(not bool(res["cleared"]), "%s 모든 눈금 두드리기 → cleared false" % sid)
		check(int(res["stray"]) > 0, "%s 모든 눈금 두드리기 → 헛탭 발생" % sid)

	# ② 악보를 무시한 무작위 두드림 — 12곡 모두 실패해야 한다
	print("== 우회 2: 악보 무시 무작위 두드림 ==")
	var seed_i := 0
	for song in all_songs:
		var sid: String = str(song["id"])
		seed_i += 1
		var flow := play_with_tap_times(song, false, random_tap_times(song, 4242 + seed_i))
		var res := flow.result()
		print("  %s: 정확도 %.1f%% · 별 %d · 완벽 %d · 좋아요 %d · 놓침 %d · 헛탭 %d" % [sid, float(res["accuracy"]), int(res["stars"]), int(res["perfect"]), int(res["good"]), int(res["miss"]), int(res["stray"])])
		check(float(res["accuracy"]) < 70.0, "%s 무작위 두드림 → 정확도 70%% 미만 (%.1f%%)" % [sid, float(res["accuracy"])])
		check_eq(int(res["stars"]), 0, "%s 무작위 두드림 → 별 0개" % sid)
		check(not bool(res["cleared"]), "%s 무작위 두드림 → cleared false" % sid)

	# ③ 연습(가이드) 모드: 만점이어도 별·해금·도감·기록에 반영되지 않는다
	print("== 우회 3: 연습(가이드) 모드 만점 ==")
	var practice_flow := play_with_tap_times(s4, true, boundary_tap_times(s4))
	var practice_res := practice_flow.result()
	check(bool(practice_res["practice"]), "연습 결과 practice=true")
	check_eq(int(practice_res["stars"]), 3, "연습 모드 판정 자체는 100% (별 3 상당)")
	check(not bool(save_game.call("is_unlocked", "song-4")), "연습으로 4곡이 열리지 않음 (처음부터 잠금 유지)")
	check(not bool(save_game.call("is_unlocked", "song-2")), "연습으로 2곡이 열리지 않음")
	check_eq(int(save_game.call("mastered_count")), 0, "연습으로 도감이 열리지 않음")
	var _record: Dictionary = save_game.call("record_result", "song-4", practice_res, "")
	var e4: Dictionary = save_game.call("get_song", "song-4")
	check_eq(int(e4["best_stars"]), 0, "연습 결과 → song-4 최고 별 0 유지")
	check_eq(int(e4["clears"]), 0, "연습 결과 → song-4 클리어 0 유지")
	check(absf(float(e4["best_accuracy"]) - 0.0) < 0.001, "연습 결과 → song-4 최고 정확도 0 유지")
	check(absf(float(e4["best_accuracy_practice"]) - 100.0) < 0.01, "연습 최고 정확도만 100.0으로 저장")
	check_eq(int(save_game.call("mastered_count")), 0, "연습 결과 기록 후에도 도감 0")
	check(not bool(save_game.call("is_unlocked", "song-4")), "연습 결과 기록 후에도 해금 안 됨")
	# 연습 모드 첫 경계 성공은 blank_first_try에 기록되지 않는다
	check(save_game.call("get_blank_first_try", "song-4", 5) == null, "연습은 빈칸 첫 도전 기록을 남기지 않음")
	print("  song-4 연습: 정확도 %.1f%% · 별 %d(연습) → 기록: 최고 별 %d, 클리어 %d, 도감 %d" % [float(practice_res["accuracy"]), int(practice_res["stars"]), int(e4["best_stars"]), int(e4["clears"]), int(save_game.call("mastered_count"))])

	# ④ 정상 플레이(경계에서 두드리기): 12곡 모두 100%·별 3개·풀콤보·클리어 + 순차 해금
	print("== 정상 플레이: 경계에서 두드리기 ==")
	for song in all_songs:
		var sid: String = str(song["id"])
		var next_id := db.next_song_id(sid)
		var flow := play_with_tap_times(song, false, boundary_tap_times(song))
		var res := flow.result()
		print("  %s: 정확도 %.1f%% · 별 %d · 풀콤보 %s · 마디 완성 %d/%d · 빈칸 첫 도전 %s" % [sid, float(res["accuracy"]), int(res["stars"]), str(res["full_combo"]), int(res["measures_completed"]), int(res["measures_total"]), str(res["blank_first_try"])])
		check(float(res["accuracy"]) >= 100.0, "%s 정상 플레이 → 정확도 100%%" % sid)
		check_eq(int(res["stars"]), 3, "%s 정상 플레이 → 별 3개" % sid)
		check(bool(res["full_combo"]), "%s 정상 플레이 → 풀콤보" % sid)
		check_eq(int(res["measures_completed"]), int(res["measures_total"]), "%s 정상 플레이 → 모든 마디 완성" % sid)
		# 빈칸 마디가 있으면 모든 빈칸 첫 도전 성공
		for b in (res["blank_first_try"] as Array):
			check(bool((b as Dictionary)["first_try"]), "%s#%d 빈칸 첫 도전 성공" % [sid, int((b as Dictionary)["index"])])
		# 실제 세이브에 기록: 별 1개 이상이면 다음 곡 해금
		var summary: Dictionary = save_game.call("record_result", sid, res, next_id)
		if not next_id.is_empty():
			check_eq(str(summary["new_unlock"]), next_id, "%s 클리어 → %s 해금" % [sid, next_id])
			check(bool(save_game.call("is_unlocked", next_id)), "%s 해금 상태 확인" % next_id)
	check_eq(int(save_game.call("mastered_count")), db.total_measures(), "정상 플레이 12곡 → 도감 전체 마디 등록 (%d/%d)" % [db.total_measures(), db.total_measures()])
	check(bool(save_game.call("is_unlocked", "song-12")), "12곡까지 모두 해금")
	var e12_final: Dictionary = save_game.call("get_song", "song-12")
	check_eq(int(e12_final["best_stars"]), 3, "song-12 최고 별 3")
	check(bool(e12_final["full_combo"]), "song-12 풀콤보 저장")
	check(save_game.call("get_blank_first_try", "song-4", 5) == true, "song-4#5 빈칸 첫 도전 성공 기록")
	check(save_game.call("get_blank_first_try", "song-8", 13) == true, "song-8#13 빈칸(7/12) 첫 도전 성공 기록")
	check(save_game.call("get_blank_first_try", "song-12", 17) == true, "song-12#17 빈칸(19/30) 첫 도전 성공 기록")
	# 전이 기준: 4곡 빈칸 5개 모두 첫 도전 성공 + 정확도 ≥ 85%
	var final_flow := play_with_tap_times(s4, false, boundary_tap_times(s4))
	var final_res := final_flow.result()
	var all_first := true
	for b in (final_res["blank_first_try"] as Array):
		if not bool((b as Dictionary)["first_try"]):
			all_first = false
	check(all_first and float(final_res["accuracy"]) >= 85.0, "4곡 전이 기준: 빈칸 5개 첫 도전 성공 + 정확도 ≥ 85%")
	# 정리
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	save_game.set("save_path", save_game.SAVE_PATH)
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

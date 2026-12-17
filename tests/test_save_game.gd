# tests/test_save_game.gd — 세이브(기록·해금·도감·빈칸 첫 성공) 저장·복원·손상 복구 테스트 (Phase 3 Step 3.5)
# 실행: Godot --headless --path . -s res://tests/test_save_game.gd
extends SceneTree

const TEST_PATH := "user://test_fb_save.json"
const SaveGameScript := preload("res://scripts/save_game.gd")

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

func write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _init() -> void:
	var path_abs := ProjectSettings.globalize_path(TEST_PATH)
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(path_abs)
	# 헤드리스 -s 스크립트에서는 오토로드 식별자를 쓸 수 없어 스크립트를 직접 인스턴스화한다
	var sg := SaveGameScript.new()
	root.add_child(sg)
	sg.save_path = TEST_PATH

	# 1. 기본값
	sg.reset_progress(false)
	check(not sg.load_progress(), "세이브 파일이 없으면 load false")
	check_near(float(sg.get_song("song-1")["best_stars"]), 0.0, 0.0001, "기본 best_stars 0")
	var entry := sg.get_song("song-1")
	check_eq(int(entry["best_stars"]), 0, "기본 최고 별 0")
	check_eq(int(entry["best_combo"]), 0, "기본 최고 콤보 0")
	check_eq(int(entry["clears"]), 0, "기본 클리어 0")
	check_eq(int(entry["plays"]), 0, "기본 플레이 0")
	check(not bool(entry["full_combo"]), "기본 풀콤보 false")
	check_near(float(entry["best_accuracy"]), 0.0, 0.0001, "기본 최고 정확도 0")
	check_near(float(entry["best_accuracy_practice"]), 0.0, 0.0001, "기본 연습 최고 정확도 0")
	check(sg.is_unlocked("song-1"), "1곡은 처음부터 해금")
	check(not sg.is_unlocked("song-2"), "2곡은 처음에 잠금")
	check(not sg.is_unlocked("song-3"), "3곡은 처음에 잠금")
	check(not sg.is_unlocked("song-4"), "4곡은 처음에 잠금")
	check_eq(sg.mastered_count(), 0, "도감 0")
	check_eq(sg.get_blank_first_try("song-4", 5), null, "빈칸 첫 성공 기록 없음")

	# 2. 일반 모드 별 3 클리어 → 기록·해금·도감·빈칸 첫 성공
	var summary := {
		"practice": false,
		"accuracy": 98.4,
		"stars": 3,
		"max_combo": 34,
		"full_combo": true,
		"mastered": [
			{"index": 2, "recipe": "1/2+1/4+1/4=1", "perfect_measure": false},
			{"index": 3, "recipe": "1/4+1/4+1/2=1", "perfect_measure": true},
		],
		"blank_first_try": [],
	}
	var res := sg.record_result("song-1", summary, "song-2")
	check(bool(res["saved"]), "기록 저장 성공")
	check_eq(str(res["new_unlock"]), "song-2", "별 3 클리어 → song-2 해금")
	check(bool(res["new_best_stars"]), "새 최고 별")
	check_eq(int(res["new_recipes"]), 2, "새 도감 2개")
	check(sg.is_unlocked("song-2"), "2곡 해금됨")
	check(not sg.is_unlocked("song-3"), "3곡은 아직 잠금")
	var e1 := sg.get_song("song-1")
	check_eq(int(e1["best_stars"]), 3, "song-1 최고 별 3")
	check_near(float(e1["best_accuracy"]), 98.4, 0.001, "song-1 최고 정확도 98.4")
	check_eq(int(e1["best_combo"]), 34, "song-1 최고 콤보 34")
	check(bool(e1["full_combo"]), "song-1 풀콤보 true")
	check_eq(int(e1["clears"]), 1, "song-1 클리어 1")
	check_eq(int(e1["plays"]), 1, "song-1 플레이 1")
	check(sg.is_mastered("song-1", 2), "song-1#2 도감 등록")
	check(not sg.is_perfect_measure_mastered("song-1", 2), "song-1#2 완벽 마디 false")
	check(sg.is_perfect_measure_mastered("song-1", 3), "song-1#3 완벽 마디 true")
	check_eq(str(sg.get_mastered("song-1", 2)["recipe"]), "1/2+1/4+1/4=1", "도감 레시피 문자열")
	check_eq(sg.mastered_count(), 2, "도감 2개")
	check(FileAccess.file_exists(TEST_PATH), "세이브 파일 생성됨")

	# 3. 더 낮은 기록으로 재도전: 최고 기록 유지, clears/plays 증가, 도감 중복 등록 없음·완벽 마디 승격
	var summary2 := {
		"practice": false,
		"accuracy": 80.0,
		"stars": 1,
		"max_combo": 12,
		"full_combo": false,
		"mastered": [
			{"index": 2, "recipe": "1/2+1/4+1/4=1", "perfect_measure": true},
		],
		"blank_first_try": [],
	}
	var res2 := sg.record_result("song-1", summary2, "song-2")
	check(not bool(res2["new_best_stars"]), "더 낮은 별 → new_best_stars false")
	check(not bool(res2["new_best_accuracy"]), "더 낮은 정확도 → new_best_accuracy false")
	check_eq(int(res2["new_recipes"]), 0, "이미 등록한 도감 → new_recipes 0")
	check_eq(str(res2["new_unlock"]), "", "이미 해금한 곡 → 새 해금 없음")
	var e2 := sg.get_song("song-1")
	check_eq(int(e2["best_stars"]), 3, "최고 별 유지 3")
	check_near(float(e2["best_accuracy"]), 98.4, 0.001, "최고 정확도 유지 98.4")
	check_eq(int(e2["best_combo"]), 34, "최고 콤보 유지 34")
	check(bool(e2["full_combo"]), "풀콤보 유지 true")
	check_eq(int(e2["clears"]), 2, "클리어 2")
	check_eq(int(e2["plays"]), 2, "플레이 2")
	check(sg.is_perfect_measure_mastered("song-1", 2), "song-1#2 완벽 마디로 승격")
	check_eq(sg.mastered_count(), 2, "도감 수 유지 2")

	# 4. 별 0 결과: 클리어 수·해금 없음
	var res3 := sg.record_result("song-2", {"practice": false, "accuracy": 55.0, "stars": 0, "max_combo": 4, "full_combo": false, "mastered": [], "blank_first_try": []}, "song-3")
	check(not sg.is_unlocked("song-3"), "별 0 → 다음 곡 잠금 유지")
	check_eq(str(res3["new_unlock"]), "", "별 0 → new_unlock 없음")
	var e3 := sg.get_song("song-2")
	check_eq(int(e3["clears"]), 0, "별 0 → clears 0")
	check_eq(int(e3["best_stars"]), 0, "별 0 → best_stars 0")
	check_eq(int(e3["plays"]), 1, "별 0이어도 plays 1")
	# 별 1이면 해금
	var res4 := sg.record_result("song-2", {"practice": false, "accuracy": 72.5, "stars": 1, "max_combo": 20, "full_combo": false, "mastered": [{"index": 3, "recipe": "1/2+1/3+1/6=1", "perfect_measure": true}], "blank_first_try": []}, "song-3")
	check_eq(str(res4["new_unlock"]), "song-3", "별 1 클리어 → song-3 해금")
	check(sg.is_unlocked("song-3"), "3곡 해금됨")
	var e4 := sg.get_song("song-2")
	check_eq(int(e4["best_stars"]), 1, "song-2 최고 별 1")
	check_near(float(e4["best_accuracy"]), 72.5, 0.001, "song-2 최고 정확도 72.5")
	check_eq(int(e4["clears"]), 1, "song-2 클리어 1")
	check_eq(int(e4["plays"]), 2, "song-2 플레이 2")
	check(sg.is_mastered("song-2", 3), "song-2#3 도감 등록")
	check_eq(sg.mastered_count(), 3, "도감 3개")

	# 5. 빈칸 첫 성공: 처음 기록만 남고 이후 시도는 덮어쓰지 않는다
	var blank_summary := {
		"practice": false, "accuracy": 90.0, "stars": 2, "max_combo": 30, "full_combo": false,
		"mastered": [{"index": 5, "recipe": "1/4+5/8+1/8=1", "perfect_measure": false}],
		"blank_first_try": [{"index": 5, "first_try": false}, {"index": 7, "first_try": true}],
	}
	sg.record_result("song-4", blank_summary, "")
	check_eq(sg.get_blank_first_try("song-4", 5), false, "song-4#5 빈칸 첫 도전 false 기록")
	check_eq(sg.get_blank_first_try("song-4", 7), true, "song-4#7 빈칸 첫 도전 true 기록")
	check(sg.is_mastered("song-4", 5), "빈칸 마디도 도감 등록")
	check_eq(str(sg.get_mastered("song-4", 5)["recipe"]), "1/4+5/8+1/8=1", "빈칸 마디 도감 레시피")
	var blank_summary2 := blank_summary.duplicate(true)
	blank_summary2["blank_first_try"] = [{"index": 5, "first_try": true}, {"index": 7, "first_try": false}]
	sg.record_result("song-4", blank_summary2, "")
	check_eq(sg.get_blank_first_try("song-4", 5), false, "이후 성공해도 첫 도전 기록(false)은 유지")
	check_eq(sg.get_blank_first_try("song-4", 7), true, "이후 실패해도 첫 도전 기록(true)은 유지")

	# 6. 연습 모드: 별·해금·도감·빈칸 첫 성공·최고 기록에 반영하지 않는다
	var before_practice := sg.get_song("song-3").duplicate(true)
	var before_count := sg.mastered_count()
	var before_unlocked := sg.unlocked.duplicate()
	var practice_summary := {
		"practice": true, "accuracy": 100.0, "stars": 3, "max_combo": 58, "full_combo": true,
		"mastered": [{"index": 0, "recipe": "1/2+1/4+1/8+1/8=1", "perfect_measure": true}],
		"blank_first_try": [{"index": 9, "first_try": false}],
	}
	var res_p := sg.record_result("song-3", practice_summary, "song-4")
	check(bool(res_p["practice"]), "연습 결과 practice=true")
	check_eq(str(res_p["new_unlock"]), "", "연습은 해금하지 않음")
	check_eq(int(res_p["new_recipes"]), 0, "연습은 도감에 등록하지 않음")
	check_eq(sg.mastered_count(), before_count, "연습 후 도감 수 그대로")
	check_eq(sg.unlocked, before_unlocked, "연습 후 해금 목록 그대로")
	check(not sg.is_unlocked("song-4"), "연습으로 4곡이 열리지 않음")
	check(not sg.is_mastered("song-3", 0), "연습으로 song-3#0 도감 등록 안 됨")
	check_eq(sg.get_blank_first_try("song-3", 9), null, "연습은 빈칸 첫 성공을 기록하지 않음")
	var after_practice := sg.get_song("song-3")
	check_eq(int(after_practice["best_stars"]), int(before_practice["best_stars"]), "연습은 최고 별 미반영")
	check_near(float(after_practice["best_accuracy"]), float(before_practice["best_accuracy"]), 0.0001, "연습은 최고 정확도 미반영")
	check_eq(int(after_practice["clears"]), int(before_practice["clears"]), "연습은 클리어 수 미반영")
	check_eq(int(after_practice["best_combo"]), int(before_practice["best_combo"]), "연습은 최고 콤보 미반영")
	check(not bool(after_practice["full_combo"]), "연습은 풀콤보 미반영")
	check_near(float(after_practice["best_accuracy_practice"]), 100.0, 0.001, "연습 최고 정확도 100.0 저장")
	check_eq(int(after_practice["plays"]), int(before_practice["plays"]) + 1, "연습도 플레이 수 +1")

	# 7. 저장 → 초기화 → 불러오기 라운드트립
	var snapshot_songs := sg.songs.duplicate(true)
	var snapshot_unlocked := sg.unlocked.duplicate()
	var snapshot_mastered := sg.mastered_recipes.duplicate(true)
	var snapshot_blank := sg.blank_first_try.duplicate(true)
	check(sg.save_progress(), "save_progress 성공")
	sg._reset_progress_fields()
	check_eq(sg.mastered_count(), 0, "초기화 후 도감 0")
	check(sg.load_progress(), "load_progress 성공")
	check_eq(sg.songs, snapshot_songs, "songs 라운드트립 일치")
	check_eq(sg.unlocked, snapshot_unlocked, "unlocked 라운드트립 일치")
	check_eq(sg.mastered_recipes, snapshot_mastered, "mastered_recipes 라운드트립 일치")
	check_eq(sg.blank_first_try, snapshot_blank, "blank_first_try 라운드트립 일치")
	check(sg.is_unlocked("song-3"), "복원 후 song-3 해금 유지")
	check(sg.is_mastered("song-4", 5), "복원 후 song-4#5 도감 유지")
	check_eq(sg.get_blank_first_try("song-4", 7), true, "복원 후 빈칸 첫 성공 유지")

	# 7b. 도전 모드 기록: songs[id].challenge에만 분리 저장, 일반 기록·해금·도감 불변
	check(not sg.is_challenge_unlocked("song-3"), "도전 모드: 일반 ★1 미만이면 잠금")
	check(sg.is_challenge_unlocked("song-2"), "도전 모드: 일반 ★1 클리어한 song-2는 개방")
	check(not sg.get_song("song-2")["challenge"].is_empty(), "challenge 기본 항목 존재")
	check_eq(int(sg.get_challenge("song-2")["best_stars"]), 0, "도전 기본 최고 별 0")
	var before_normal_s2 := sg.get_song("song-2").duplicate(true)
	var before_mastered_n := sg.mastered_count()
	var before_unlocked_c := sg.unlocked.duplicate()
	var ch_summary := {
		"mode": "challenge", "accuracy": 100.0, "stars": 3, "max_combo": 60, "full_combo": true,
		"mastered": [{"index": 0, "recipe": "1/3+1/3+1/3=1", "perfect_measure": true}],
		"blank_first_try": [{"index": 1, "first_try": true}],
	}
	var res_c := sg.record_result("song-2", ch_summary, "song-3")
	check(bool(res_c["challenge"]), "도전 결과 challenge=true")
	check(not bool(res_c["practice"]), "도전 결과 practice=false")
	check_eq(str(res_c["new_unlock"]), "", "도전 결과는 해금하지 않음(일반 해금만)")
	check_eq(int(res_c["new_recipes"]), 0, "도전 결과는 도감에 등록하지 않음")
	check(bool(res_c["new_best_stars"]), "도전 새 최고 별")
	var after_c_s2 := sg.get_song("song-2")
	check_eq(int(after_c_s2["challenge"]["best_stars"]), 3, "challenge 최고 별 3")
	check_near(float(after_c_s2["challenge"]["best_accuracy"]), 100.0, 0.001, "challenge 최고 정확도 100.0")
	check_eq(int(after_c_s2["challenge"]["best_combo"]), 60, "challenge 최고 콤보 60")
	check(bool(after_c_s2["challenge"]["full_combo"]), "challenge 풀콤보 true")
	check_eq(int(after_c_s2["challenge"]["clears"]), 1, "challenge 클리어 1")
	check_eq(int(after_c_s2["best_stars"]), int(before_normal_s2["best_stars"]), "도전은 일반 최고 별 불변")
	check_near(float(after_c_s2["best_accuracy"]), float(before_normal_s2["best_accuracy"]), 0.0001, "도전은 일반 최고 정확도 불변")
	check_eq(int(after_c_s2["clears"]), int(before_normal_s2["clears"]), "도전은 일반 클리어 수 불변")
	check_eq(int(after_c_s2["plays"]), int(before_normal_s2["plays"]) + 1, "도전도 전체 플레이 수 +1")
	check_near(float(after_c_s2["best_accuracy_practice"]), float(before_normal_s2["best_accuracy_practice"]), 0.0001, "도전은 연습 최고 정확도 불변")
	check_eq(sg.mastered_count(), before_mastered_n, "도전은 도감 수 불변")
	check_eq(sg.unlocked, before_unlocked_c, "도전은 해금 목록 불변")
	check(not sg.is_mastered("song-2", 0), "도전으로 도감 등록 안 됨")
	check_eq(sg.get_blank_first_try("song-2", 1), null, "도전은 빈칸 첫 도전 기록을 남기지 않음")
	# 도전 재도전: 낮은 기록은 유지, clears만 증가
	var ch_low := {"mode": "challenge", "accuracy": 70.0, "stars": 1, "max_combo": 12, "full_combo": false}
	var res_c2 := sg.record_result("song-2", ch_low, "song-3")
	check(not bool(res_c2["new_best_stars"]), "도전 낮은 별 → 새 최고 아님")
	check(not bool(res_c2["new_best_accuracy"]), "도전 낮은 정확도 → 새 최고 아님")
	var after_c2 := sg.get_challenge("song-2")
	check_eq(int(after_c2["best_stars"]), 3, "도전 최고 별 유지 3")
	check_near(float(after_c2["best_accuracy"]), 100.0, 0.001, "도전 최고 정확도 유지 100.0")
	check_eq(int(after_c2["best_combo"]), 60, "도전 최고 콤보 유지 60")
	check(bool(after_c2["full_combo"]), "도전 풀콤보 유지")
	check_eq(int(after_c2["clears"]), 2, "도전 클리어 2 (별 1 이상)")
	# 요약에 challenge=true만 있어도 도전 모드로 처리
	var res_c3 := sg.record_result("song-2", {"challenge": true, "accuracy": 50.0, "stars": 0, "max_combo": 1, "full_combo": false}, "")
	check(bool(res_c3["challenge"]), "summary.challenge=true → 도전 모드")
	check_eq(int(sg.get_challenge("song-2")["clears"]), 2, "도전 별 0은 클리어 수 미증가")

	# 7c. 오늘의 박자: 날짜별 최고 기록·연속 일수·캠페인 기록과 완전 분리
	check_eq(SaveGameScript.date_key_to_day_number("2026-12-18") - SaveGameScript.date_key_to_day_number("2026-12-17"), 1, "날짜 키 → 일 수 차이 1")
	check_eq(SaveGameScript.date_key_to_day_number("2026-13-01"), -1, "잘못된 월 → -1")
	check_eq(SaveGameScript.date_key_to_day_number("oops"), -1, "잘못된 날짜 형식 → -1")
	check_eq(sg.current_streak("2026-12-18"), 0, "기록 없으면 연속 0")
	var songs_before_daily := sg.songs.duplicate(true)
	var unlocked_before_daily := sg.unlocked.duplicate()
	var mastered_before_daily := sg.mastered_count()
	var blank_before_daily := sg.blank_first_try.duplicate(true)
	var d1 := sg.record_daily("2026-12-17", {"accuracy": 80.0, "stars": 1, "blank_first_try": 0})
	check(bool(d1["saved"]), "오늘의 박자 첫 기록 저장")
	check(bool(d1["new_best"]), "오늘의 박자 첫 기록은 new_best")
	check_eq(int(d1["streak"]), 1, "첫 날 연속 1")
	check_eq(int(sg.current_streak("2026-12-17")), 1, "당일 연속 1 표시")
	check_eq(int(sg.current_streak("2026-12-18")), 1, "다음 날(어제 기록)도 연속 1 표시")
	check_eq(int(sg.current_streak("2026-12-19")), 0, "이틀 뒤엔 연속 0 표시")
	var d2 := sg.record_daily("2026-12-18", {"accuracy": 72.0, "stars": 1, "blank_first_try": 1})
	check_eq(int(d2["streak"]), 2, "연속 이틀 → streak 2")
	var d3 := sg.record_daily("2026-12-18", {"accuracy": 90.0, "stars": 2, "blank_first_try": 2})
	check(bool(d3["new_best"]), "같은 날 더 높은 정확도 → new_best")
	check_eq(int(d3["streak"]), 2, "같은 날 재도전 → streak 유지 2")
	var db18 := sg.daily_best("2026-12-18")
	check_near(float(db18["best_accuracy"]), 90.0, 0.001, "날짜별 최고 정확도 90.0")
	check_eq(int(db18["best_stars"]), 2, "날짜별 최고 별 2")
	check_eq(int(db18["blank_first_try"]), 2, "날짜별 빈칸 성공 최고 2")
	check_eq(int(db18["plays"]), 2, "날짜별 플레이 2")
	check(bool(db18["cleared"]), "날짜별 클리어 true")
	var d4 := sg.record_daily("2026-12-18", {"accuracy": 60.0, "stars": 1, "blank_first_try": 0})
	check(not bool(d4["new_best"]), "같은 날 낮은 기록 → new_best false")
	check_near(float(sg.daily_best("2026-12-18")["best_accuracy"]), 90.0, 0.001, "낮은 기록은 최고치 유지")
	var d5 := sg.record_daily("2026-12-18", {"accuracy": 60.0, "stars": 1, "blank_first_try": 0})
	check_eq(int(d5["streak"]), 2, "같은 날 여러 번도 streak 유지")
	# 하루 건너뛰면 1로 초기화
	var d6 := sg.record_daily("2026-12-20", {"accuracy": 75.0, "stars": 1, "blank_first_try": 0})
	check_eq(int(d6["streak"]), 1, "하루 건너뜀 → streak 1로 초기화")
	# 과거 날짜 기록은 최고 기록만 갱신, last_date/streak는 줄이지 않음
	var d7 := sg.record_daily("2026-12-17", {"accuracy": 95.0, "stars": 3, "blank_first_try": 1})
	check(bool(d7["new_best"]), "과거 날짜 최고 기록 갱신")
	check_eq(str(sg.daily["last_date"]), "2026-12-20", "과거 날짜 기록이 last_date를 되돌리지 않음")
	check_eq(int(sg.daily["streak"]), 1, "과거 날짜 기록이 streak를 바꾸지 않음")
	check_eq(sg.daily_total_days(), 3, "기록한 날짜 수 3")
	check_eq(sg.songs, songs_before_daily, "오늘의 박자는 곡 기록(songs) 불변")
	check_eq(sg.unlocked, unlocked_before_daily, "오늘의 박자는 해금 불변")
	check_eq(sg.mastered_count(), mastered_before_daily, "오늘의 박자는 도감 불변")
	check_eq(sg.blank_first_try, blank_before_daily, "오늘의 박자는 빈칸 첫 도전 기록 불변")
	var d_bad := sg.record_daily("bad-date", {"accuracy": 100.0, "stars": 3, "blank_first_try": 0})
	check(not bool(d_bad["saved"]), "잘못된 날짜 키는 저장하지 않음")
	# v2 라운드트립에 challenge·daily 포함
	var snap2_daily := sg.daily.duplicate(true)
	var snap2_songs := sg.songs.duplicate(true)
	check(sg.save_progress(), "v2 save_progress")
	check(sg.load_progress(), "v2 load_progress")
	check(not sg.migrated_from_v1, "v2 파일은 마이그레이션 플래그 false")
	check_eq(sg.daily, snap2_daily, "daily 라운드트립 일치")
	check_eq(sg.songs, snap2_songs, "challenge 포함 songs 라운드트립 일치")
	var file_txt := FileAccess.get_file_as_string(TEST_PATH)
	var parsed_v2: Variant = JSON.parse_string(file_txt)
	check(int((parsed_v2 as Dictionary).get("version", 0)) == 2, "저장 파일 version 2")

	# 7d. 세이브 v1 → v2 자동 마이그레이션: 기존 기록 보존 + 새 필드 기본값 + 파일 갱신
	var v1_fixture := {
		"version": 1,
		"songs": {
			"song-1": {"best_stars": 3, "best_accuracy": 96.2, "best_combo": 30, "full_combo": true, "clears": 4, "plays": 6, "best_accuracy_practice": 88.0},
			"song-2": {"best_stars": 1, "best_accuracy": 74.0, "best_combo": 18, "full_combo": false, "clears": 1, "plays": 2},
		},
		"unlocked": ["song-1", "song-2", "song-3"],
		"mastered_recipes": {"song-1#2": {"recipe": "1/2+1/4+1/4=1", "perfect_measure": true}},
		"blank_first_try": {"song-4#5": true},
	}
	write_text(TEST_PATH, JSON.stringify(v1_fixture))
	check(sg.load_progress(), "v1 세이브 불러오기 성공")
	check(sg.migrated_from_v1, "v1 세이브 → migrated_from_v1 true")
	check_eq(int(sg.get_song("song-1")["best_stars"]), 3, "v1 마이그레이션: song-1 별 3 유지")
	check_near(float(sg.get_song("song-1")["best_accuracy"]), 96.2, 0.001, "v1 마이그레이션: song-1 정확도 유지")
	check(bool(sg.get_song("song-1")["full_combo"]), "v1 마이그레이션: 풀콤보 유지")
	check_eq(int(sg.get_song("song-1")["plays"]), 6, "v1 마이그레이션: 플레이 수 유지")
	check_near(float(sg.get_song("song-1")["best_accuracy_practice"]), 88.0, 0.001, "v1 마이그레이션: 연습 정확도 유지")
	check_eq(int(sg.get_song("song-2")["clears"]), 1, "v1 마이그레이션: song-2 클리어 유지")
	check_eq(sg.unlocked, ["song-1", "song-2", "song-3"] as Array[String], "v1 마이그레이션: 해금 목록 유지")
	check(sg.is_mastered("song-1", 2), "v1 마이그레이션: 도감 유지")
	check(sg.is_perfect_measure_mastered("song-1", 2), "v1 마이그레이션: 완벽 마디 유지")
	check_eq(sg.get_blank_first_try("song-4", 5), true, "v1 마이그레이션: 빈칸 첫 성공 유지")
	check_eq(sg.get_song("song-1")["challenge"], sg.default_challenge_entry(), "v1 마이그레이션: challenge 기본값")
	check_eq(sg.daily, sg.default_daily_entry(), "v1 마이그레이션: daily 기본값")
	check(sg.is_challenge_unlocked("song-1"), "v1 마이그레이션: ★3 곡은 도전 모드 개방")
	check(sg.is_challenge_unlocked("song-2"), "v1 마이그레이션: song-2(★1)도 도전 모드 개방")
	check(not sg.is_challenge_unlocked("song-3"), "v1 마이그레이션: 기록 없는 song-3은 도전 모드 잠금")
	var migrated_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_PATH))
	check(int((migrated_parsed as Dictionary).get("version", 0)) == 2, "v1 → v2: 파일이 version 2로 다시 저장됨")
	check((migrated_parsed as Dictionary).has("daily"), "v1 → v2: 파일에 daily 항목 생성")
	check(sg.load_progress(), "마이그레이션 후 다시 불러오기")
	check(not sg.migrated_from_v1, "v2로 저장된 파일은 마이그레이션 플래그 false")
	check_eq(int(sg.get_song("song-1")["best_stars"]), 3, "마이그레이션 2회차에도 기록 유지")

	# 8. 손상 JSON 복구
	write_text(TEST_PATH, "{ broken json !!!")
	check(not sg.load_progress(), "깨진 JSON → load false")
	check_near(float(sg.get_song("song-1")["best_stars"]), 0.0, 0.0001, "깨진 JSON → 기본값 복구")
	check_eq(sg.unlocked, ["song-1"] as Array[String], "깨진 JSON → 해금 기본값")
	check_eq(sg.mastered_count(), 0, "깨진 JSON → 도감 기본값")
	write_text(TEST_PATH, "[1, 2, 3]")
	check(not sg.load_progress(), "최상위 배열 → load false")
	write_text(TEST_PATH, JSON.stringify({"version": 99, "songs": {}}))
	check(not sg.load_progress(), "지원하지 않는 버전 → load false")
	# 일부 값 손상: 범위 초과·타입 오류는 보정/기본값
	var partial := {
		"version": 1,
		"songs": {
			"song-1": {"best_stars": 99, "best_accuracy": "oops", "best_combo": -5, "full_combo": "yes", "clears": 3, "plays": null, "best_accuracy_practice": 120.0},
			"song-2": "not a dict",
		},
		"unlocked": "song-2",
		"mastered_recipes": {
			"song-1#2": {"recipe": "1/2+1/4+1/4=1", "perfect_measure": true},
			"song-1#3": {"recipe": 123, "perfect_measure": "bad"},
			"bad": 5,
		},
		"blank_first_try": {"song-4#5": true, "song-4#6": "oops", "": true},
	}
	write_text(TEST_PATH, JSON.stringify(partial))
	check(sg.load_progress(), "부분 손상 세이브는 불러오기 성공(보정)")
	var ps1 := sg.get_song("song-1")
	check_eq(int(ps1["best_stars"]), 3, "best_stars 99 → 3으로 클램프")
	check_near(float(ps1["best_accuracy"]), 0.0, 0.001, "best_accuracy 문자열 → 0.0 복구")
	check_eq(int(ps1["best_combo"]), 0, "best_combo -5 → 0으로 클램프")
	check(not bool(ps1["full_combo"]), "full_combo 문자열 → false 복구")
	check_eq(int(ps1["clears"]), 3, "clears 3 유지")
	check_eq(int(ps1["plays"]), 0, "plays null → 0 복구")
	check_near(float(ps1["best_accuracy_practice"]), 100.0, 0.001, "연습 정확도 120 → 100으로 클램프")
	check_eq(int(sg.get_song("song-2")["best_stars"]), 0, "song-2 손상 항목 → 기본값")
	check(not sg.is_unlocked("song-2"), "unlocked 손상 → 기본 해금만")
	check(sg.is_mastered("song-1", 2), "정상 도감 항목 유지")
	check(sg.is_perfect_measure_mastered("song-1", 2), "정상 완벽 마디 유지")
	check(not sg.is_mastered("song-1", 3), "잘못된 도감 항목(recipe 숫자)은 건너뜀")
	check_eq(sg.mastered_count(), 1, "유효한 도감 항목 1개만 유지")
	check_eq(sg.get_blank_first_try("song-4", 5), true, "정상 빈칸 기록 유지")
	check_eq(sg.get_blank_first_try("song-4", 6), null, "잘못된 빈칸 값은 건너뜀")

	# 9. reset_progress
	sg.reset_progress()
	var e_after := sg.get_song("song-1")
	check_eq(int(e_after["best_stars"]), 0, "reset 후 최고 별 0")
	check_eq(sg.unlocked, ["song-1"] as Array[String], "reset 후 해금 song-1만")
	check_eq(sg.mastered_count(), 0, "reset 후 도감 0")
	check_eq(sg.blank_first_try.size(), 0, "reset 후 빈칸 기록 0")
	check(sg.load_progress(), "reset이 저장한 파일을 다시 불러옴")
	check_eq(int(sg.get_song("song-1")["best_stars"]), 0, "reset 저장 확인")

	# 정리: 테스트 파일 삭제 + 기본 경로 복원
	DirAccess.remove_absolute(path_abs)
	sg.save_path = sg.SAVE_PATH
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(path_abs)

	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

# tests/test_daily.gd — 오늘의 박자(데일리): 날짜 시드 결정성·유효성·연속 일수·무대/결과·분리 기록 테스트
# 실행: Godot --headless --path . -s res://tests/test_daily.gd
extends SceneTree

const TEST_SAVE := "user://test_daily_save.json"
const TEST_PREFS := "user://test_daily_prefs.cfg"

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

func _collect(node: Node, type_name: String, out: Array) -> void:
	if node.is_class(type_name):
		out.append(node)
	for c in node.get_children():
		_collect(c, type_name, out)

func _labels_text(node: Node) -> String:
	var arr: Array = []
	_collect(node, "Label", arr)
	var s := ""
	for l in arr:
		s += (l as Label).text + "|"
	return s

func _recipes_signature(recipes: Array) -> String:
	var parts: Array[String] = []
	for r in recipes:
		var toks: Array[String] = []
		for p in (r as Array):
			toks.append("?" if p == null else "%d/%d" % [int((p as Array)[0]), int((p as Array)[1])])
		parts.append("+".join(toks))
	return "|".join(parts)

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var save_game: Node = root.get_node("SaveGame")
	var app_state: Node = root.get_node("AppState")
	var settings: Node = root.get_node("SettingsData")
	var transition: Node = root.get_node("Transition")
	var abs_save: String = ProjectSettings.globalize_path(TEST_SAVE)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	save_game.set("save_path", TEST_SAVE)
	save_game.call("reset_progress", false)
	settings.set("reduced_motion", false)
	settings.set("audio_offset_ms", 0)

	# 1) 날짜·요일·주제
	check_eq(DailyChart.day_number("1970-01-01"), 0, "1970-01-01 = 0일")
	check_eq(DailyChart.day_number("1970-01-02"), 1, "1970-01-02 = 1일")
	check_eq(DailyChart.weekday_of("1970-01-01"), 4, "1970-01-01은 목요일(4)")
	check_eq(DailyChart.weekday_of("2026-12-18"), 5, "2026-12-18은 금요일(5)")
	check_eq(DailyChart.theme_for("2026-12-18"), "빈칸 도전", "금요일 주제 = 빈칸 도전")
	check_eq(str(DailyChart.display_date("2026-12-18")), "12월 18일 (금)", "날짜 표시 '12월 18일 (금)'")
	check_eq(DailyChart.day_number("2026-13-01"), -1, "잘못된 월 → -1")
	check_eq(DailyChart.day_number("oops"), -1, "잘못된 형식 → -1")
	check_eq(DailyChart.weekday_of("oops"), -1, "잘못된 날짜 요일 → -1")
	check_eq(DailyChart.theme_for("oops"), "", "잘못된 날짜 주제 → 빈 문자열")
	check_eq(DailyChart.recipes_for("oops").size(), 0, "잘못된 날짜 레시피 없음")
	check(DailyChart.build("oops").is_empty(), "잘못된 날짜 build → {}")
	var today_k := DailyChart.today_key()
	check(DailyChart.day_number(today_k) >= 0, "today_key()는 올바른 날짜 키")

	# 2) 결정성: 같은 날짜 → 항상 같은 5마디
	var sig1 := _recipes_signature(DailyChart.recipes_for("2026-12-18"))
	var sig2 := _recipes_signature(DailyChart.recipes_for("2026-12-18"))
	check_eq(sig1, sig2, "같은 날짜 → 같은 레시피(결정적)")
	check_eq(DailyChart.recipes_for("2026-12-18").size(), 5, "하루 5마디")
	# 7일 연속: 날짜마다 다른 문제 + 요일별 빈칸 규칙
	var sigs: Dictionary = {}
	var dates: Array[String] = []
	for i in range(7):
		var dn: int = DailyChart.day_number("2026-12-14") + i  # 2026-12-14(월)부터 7일
		var dt := Time.get_datetime_dict_from_unix_time(float(dn) * 86400.0 + 43200.0)
		var key := "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]
		dates.append(key)
		sigs[_recipes_signature(DailyChart.recipes_for(key))] = true
	check(dates.size() == 7 and DailyChart.weekday_of(dates[0]) == 1, "테스트 기준일 = 월요일")
	check(sigs.size() >= 6, "7일 연속 문제가 날짜마다 다양함 (%d가지)" % sigs.size())
	check_eq(DailyChart.theme_for(dates[0]), "반달 기초", "월요일 주제")
	check_eq(DailyChart.theme_for(dates[4]), "빈칸 도전", "금요일 주제(빈칸)")
	# 날짜별 유효성·빈칸 수·메타
	for key in dates:
		var song := DailyChart.build(key)
		check(not song.is_empty(), "%s 곡 생성" % key)
		if song.is_empty():
			continue
		var recheck := ChartDB.validate_song(song, 2.5)
		check(bool(recheck.get("ok", false)), "%s ChartDB.validate_song 통과" % key)
		check_eq((song["measures"] as Array).size(), 5, "%s 5마디" % key)
		check_eq(int(song["grid_n"]), 24, "%s grid 24" % key)
		check(absf(float(song["bar_seconds"]) - 2.5) < 0.0001, "%s 마디 2.5초" % key)
		check(absf(float(song["bpm"]) - 96.0) < 0.0001, "%s 96 BPM" % key)
		check_eq(int(song["beats_per_measure"]), 4, "%s 4박" % key)
		check_eq(int(song["count_in_beats"]), 4, "%s 카운트인 4" % key)
		check_eq(bool(song["show_ticks"]), false, "%s 눈금 숨김" % key)
		check_eq(int(song["teach_guide_bars"]), 0, "%s Teach 없음" % key)
		check(bool(song.get("loop_audio", false)), "%s loop_audio=true" % key)
		check_eq(str(song.get("custom_kind", "")), "daily", "%s custom_kind=daily" % key)
		check_eq(str(song.get("date_key", "")), key, "%s date_key" % key)
		check(str(song["title"]).contains("오늘의 박자"), "%s 제목에 오늘의 박자" % key)
		check_eq(str(song.get("audio", "")), DailyChart.LOOP_AUDIO, "%s 반주 루프 경로" % key)
		var wd := DailyChart.weekday_of(key)
		var blanks := DailyChart.blank_count(song)
		if wd == 5:
			check_eq(blanks, 3, "%s 금요일 → 빈칸 정확히 3마디" % key)
		elif wd != 0:
			check_eq(blanks, 0, "%s 월~토(금 제외) → 빈칸 0" % key)
		# 모든 마디가 합=1·격자 약수·빈칸 해 유효
		for mi in range((song["measures"] as Array).size()):
			var recipe: Array = ((song["measures"] as Array)[mi] as Dictionary)["recipe"]
			var info := JudgeRules.boundaries(recipe, 24)
			check(bool(info.get("ok", false)), "%s#%d 경계 계산 유효" % [key, mi])
	# 12/18(금)은 정확히 빈칸 3개
	check_eq(DailyChart.blank_count(DailyChart.build("2026-12-18")), 3, "2026-12-18(금) 빈칸 3개")
	# 12/19(토)·12/20(일)도 유효
	check(not DailyChart.build("2026-12-19").is_empty() and not DailyChart.build("2026-12-20").is_empty(), "토·일 문제 생성")

	# 3) 공유 문구
	var share := DailyChart.share_text("2026-12-18", {"stars": 3, "accuracy": 97.4, "blank_first_try": [{"first_try": true}, {"first_try": false}, {"first_try": true}]}, 3)
	check(share.contains("분수 비트 오늘의 박자 12월 18일 (금)"), "공유 문구: 날짜")
	check(share.contains("★★★ 97.4%"), "공유 문구: 별·정확도")
	check(share.contains("빈칸 2/3"), "공유 문구: 빈칸 성공 수")
	check(share.contains("연속 3일"), "공유 문구: 연속 일수")
	var share0 := DailyChart.share_text("2026-12-18", {"stars": 0, "accuracy": 52.3, "blank_first_try": []}, 0)
	check(share0.contains("☆☆☆ 52.3%") and not share0.contains("빈칸") and not share0.contains("연속"), "공유 문구: 별 0·빈칸 없음·연속 0")

	# 4) 타이틀: 오늘의 박자 버튼·상태 라벨
	var title: Control = load("res://scenes/title.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await process_frame
	await process_frame
	var daily_btn: Button = title.get("_daily_btn")
	check(daily_btn != null and daily_btn.name == "DailyButton", "타이틀 오늘의 박자 버튼 존재")
	check(daily_btn.text.contains("오늘의 박자") and daily_btn.text.contains(DailyChart.theme_for(today_k)), "타이틀 버튼에 오늘 주제 표시: %s" % daily_btn.text)
	var status_lbl: Label = title.get("_daily_status_label")
	check(status_lbl != null and status_lbl.text.contains("아직 안 했어요") and status_lbl.text.contains("연속 0일"), "타이틀 오늘의 박자 상태 라벨(초기): %s" % (status_lbl.text if status_lbl != null else "null"))
	transition.set("_busy", true)
	title.call("_on_daily_pressed")
	transition.set("_busy", false)
	check(not (app_state.get("custom_song") as Dictionary).is_empty(), "타이틀 오늘의 박자 → AppState.custom_song 설정")
	check_eq(str(app_state.get("origin")), "daily", "타이틀 오늘의 박자 → origin daily")
	check_eq(str(app_state.get("mode")), "normal", "오늘의 박자는 일반 규칙(별·고스트 없음)")
	check(not bool(app_state.get("skip_banner")), "오늘의 박자는 시작 배너 표시")
	title.queue_free()
	await process_frame

	# 5) 무대: 오늘의 박자 5마디 완주 → daily 기록만 남고 캠페인 기록은 그대로
	var songs_before: Dictionary = (save_game.get("songs") as Dictionary).duplicate(true)
	var unlocked_before: Array = (save_game.get("unlocked") as Array).duplicate()
	var mastered_before: int = int(save_game.call("mastered_count"))
	var song := DailyChart.build(today_k)
	app_state.call("select_custom_song", song, "normal", "daily", true)
	var stage: Control = load("res://scenes/stage.tscn").instantiate()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	await process_frame
	check(bool(stage.get("_is_custom")), "무대: 커스텀(데일리) 곡")
	check(bool(stage.call("_is_daily")), "무대: _is_daily() true")
	check_eq(str(stage.call("_song_heading")), "오늘의 박자", "무대 배너 제목: 오늘의 박자")
	check((stage.get("_song_label") as Label).text.contains("오늘의 박자"), "무대 HUD 곡 라벨")
	check((stage.get("_mode_chip") as Label).text.contains("오늘의 박자"), "무대 모드 칩: 오늘의 박자 안내")
	var flow: SongFlow = stage.get("_flow")
	check_eq(flow.measure_count(), 5, "무대: 5마디")
	check_eq(flow.teach_guide_bars, 0, "무대: Teach 없음")
	check_eq(str(stage.get("_next_song_id")), "", "오늘의 박자는 다음 곡 없음")
	check(stage.get("_ruler") != null, "무대 눈금자 존재")
	# 경계 시각에 두드려 100%로 끝까지 진행
	var probe := SongFlow.new(song, false, "normal")
	for fb in probe.flat:
		flow.tap(float((fb as Dictionary)["time"]))
	var last_t := float(flow.flat[flow.flat.size() - 1]["time"]) + flow.tail_seconds + 0.1
	flow.update(last_t, 0.016)
	check_eq(flow.state, "finished", "경계 두드림 → 흐름 finished")
	stage.call("_handle_finished")
	var best: Dictionary = save_game.call("daily_best", today_k)
	check(not best.is_empty(), "오늘의 박자 기록 생성")
	check_near(float(best.get("best_accuracy", 0.0)), 100.0, 0.001, "오늘의 박자 최고 정확도 100.0")
	check_eq(int(best.get("best_stars", 0)), 3, "오늘의 박자 별 3")
	check_eq(int(best.get("blank_first_try", -1)), DailyChart.blank_count(song), "오늘의 박자 빈칸 첫 도전 성공 수")
	check_eq(int(best.get("plays", 0)), 1, "오늘의 박자 플레이 1")
	check(bool((stage.get("_save_summary") as Dictionary).get("daily", false)), "저장 요약 daily=true")
	check_eq(int((stage.get("_save_summary") as Dictionary).get("streak", 0)), 1, "연속 일수 1")
	check_eq((save_game.get("songs") as Dictionary), songs_before, "오늘의 박자는 곡 기록(songs)을 바꾸지 않음")
	check_eq((save_game.get("unlocked") as Array), unlocked_before, "오늘의 박자는 해금 목록을 바꾸지 않음")
	check_eq(int(save_game.call("mastered_count")), mastered_before, "오늘의 박자는 도감을 바꾸지 않음")
	# 결과 패널: 오늘의 박자 문구·버튼(타이틀로/다시 하기/결과 복사), 다음 곡 없음
	stage.call("_show_result")
	await process_frame
	await process_frame
	check_eq(str(stage.get("_state")), "result", "결과 표시 → result")
	var rp = stage.get("_result_panel")
	check(rp != null and rp.visible, "결과 패널 열림")
	var joined := _labels_text(rp)
	check(joined.contains("오늘의 박자 완료!"), "결과 제목 '오늘의 박자 완료!'")
	check(joined.contains("연속 1일"), "결과 안내에 연속 일수 표시")
	check(joined.contains("오늘의 박자 성공!"), "결과 한 줄 평")
	var btns: Array = []
	_collect(rp, "Button", btns)
	var btn_names: Dictionary = {}
	for b in btns:
		btn_names[str((b as Button).name)] = (b as Button).text
	check(btn_names.has("CopyButton"), "결과 버튼: 결과 복사")
	check(btn_names.has("RetryButton") and btn_names.has("SelectButton"), "결과 버튼: 다시 하기·타이틀로")
	check(str(btn_names.get("SelectButton", "")) == "타이틀로", "오늘의 박자 결과의 선택 버튼 문구 = 타이틀로")
	check(not btn_names.has("NextButton"), "오늘의 박자 결과: 다음 곡 버튼 없음")
	# 결과 복사 버튼 눌러도 오류 없음(헤드리스에서는 클립보드가 무시될 수 있음)
	for b in btns:
		if (b as Button).name == "CopyButton":
			(b as Button).pressed.emit()
	await process_frame
	# 다시 하기: 오늘의 박자를 배너 없이 같은 곡으로 유지
	transition.set("_busy", true)
	stage.call("_on_retry_pressed")
	transition.set("_busy", false)
	check(not (app_state.get("custom_song") as Dictionary).is_empty(), "다시 하기 → custom_song 유지")
	check_eq(str(app_state.get("origin")), "daily", "다시 하기 → origin daily 유지")
	check(bool(app_state.get("skip_banner")), "다시 하기 → 배너 건너뜀")
	# 결과의 '타이틀로': custom_song 정리
	transition.set("_busy", true)
	stage.call("_on_select_pressed")
	transition.set("_busy", false)
	check((app_state.get("custom_song") as Dictionary).is_empty(), "타이틀로 → custom_song 정리")
	check_eq(str(app_state.get("origin")), "", "타이틀로 → origin 정리")
	stage.queue_free()
	await process_frame
	# 타이틀 상태 라벨이 오늘 기록을 반영하는지 (오늘 날짜에 기록이 있으므로)
	title = load("res://scenes/title.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await process_frame
	await process_frame
	status_lbl = title.get("_daily_status_label")
	check(status_lbl.text.contains("★★★") and status_lbl.text.contains("연속 1일"), "타이틀 오늘 기록 반영(별 3·연속 1일): %s" % status_lbl.text)
	title.queue_free()
	await process_frame

	# 정리
	save_game.set("save_path", save_game.SAVE_PATH)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	if FileAccess.file_exists(TEST_PREFS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PREFS))
	app_state.call("select_song", "song-1", false, false, "normal")
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

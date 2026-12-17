# tests/test_challenge.gd — 도전 모드(1.25배속·가이드/미리보기 없음·별도 기록) 회귀 테스트
# 실행: Godot --headless --path . -s res://tests/test_challenge.gd
extends SceneTree

const TEST_SAVE := "user://test_challenge_save.json"
const TEST_PREFS := "user://test_challenge_prefs.cfg"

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

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var save_game: Node = root.get_node("SaveGame")
	var app_state: Node = root.get_node("AppState")
	var settings: Node = root.get_node("SettingsData")
	var transition: Node = root.get_node("Transition")
	check(save_game != null and app_state != null and settings != null, "오토로드 존재")
	var abs_save: String = ProjectSettings.globalize_path(TEST_SAVE)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	save_game.set("save_path", TEST_SAVE)
	save_game.call("reset_progress", false)
	settings.set("reduced_motion", false)
	settings.set("audio_offset_ms", 0)
	var db := ChartDB.load_from_file()

	# 1) SongFlow 도전 모드 규칙
	var s1 := db.get_song("song-1")
	var flow_n := SongFlow.new(s1, false)
	check_eq(flow_n.mode, "normal", "기본 SongFlow는 일반 모드")
	check(not flow_n.challenge and not flow_n.practice, "일반 모드: challenge/practice false")
	check(absf(flow_n.speed - 1.0) < 0.0001, "일반 모드 속도 1.0")
	check_eq(flow_n.teach_guide_bars, 2, "일반 모드 song-1 Teach 2마디")
	var flow_p := SongFlow.new(s1, true)
	check(flow_p.practice and flow_p.mode == "practice", "연습 모드 practice=true")
	check(absf(flow_p.speed - 0.75) < 0.0001, "연습 모드 속도 0.75")
	check_eq(flow_p.teach_guide_bars, 2, "연습 모드 Teach 2마디 유지(연습은 전체 고스트)")
	var flow_c := SongFlow.new(s1, false, "challenge")
	check(flow_c.challenge and not flow_c.practice, "도전 모드 challenge=true, practice=false")
	check_eq(flow_c.mode, "challenge", "도전 모드 mode=challenge")
	check(absf(flow_c.speed - 1.25) < 0.0001, "도전 모드 속도 1.25배")
	check_eq(flow_c.teach_guide_bars, 0, "도전 모드는 Teach 고스트 0마디")
	check_eq(flow_c.measure_count(), 12, "도전 모드도 같은 12마디")
	# 도전 모드 완주 시 결과에 mode/challenge 포함, 판정 자체는 동일(경계 시각 그대로)
	var flow_c2 := SongFlow.new(s1, false, "challenge")
	flow_c2.begin()
	var probe := SongFlow.new(s1)
	for fb in probe.flat:
		flow_c2.tap(float((fb as Dictionary)["time"]))
	var res_c := flow_c2.result()
	check_eq(str(res_c.get("mode", "")), "challenge", "도전 결과 mode=challenge")
	check(bool(res_c.get("challenge", false)), "도전 결과 challenge=true")
	check(not bool(res_c.get("practice", true)), "도전 결과 practice=false")
	check(absf(float(res_c["accuracy"]) - 100.0) < 0.001, "도전 모드 경계 입력 → 정확도 100%")
	check_eq(int(res_c["stars"]), 3, "도전 모드 별 3")
	# 연습 모드 결과에는 challenge=false
	check(not bool(SongFlow.new(s1, true).result().get("challenge", false)), "연습 결과 challenge=false")
	# 다른 곡도 도전 모드 teach 0
	var s6 := db.get_song("song-6")
	check_eq(SongFlow.new(s6, false, "challenge").teach_guide_bars, 0, "6곡 도전 모드 Teach 0")
	check(absf(SongFlow.new(db.get_song("song-5"), false, "challenge").speed - 1.25) < 0.0001, "5곡(120BPM) 도전 모드 속도 1.25")

	# 2) 도전 기록 저장: 일반 기록과 분리(아직 일반 ★1 없음 → 도전 잠금)
	check(not bool(save_game.call("is_challenge_unlocked", "song-1")), "일반 기록 없는 song-1은 도전 잠금")
	var res_save_c: Dictionary = save_game.call("record_result", "song-1", res_c, "song-2")
	check(bool(res_save_c["challenge"]), "record_result: 도전 결과 challenge=true")
	check_eq(str(res_save_c["new_unlock"]), "", "도전만으로는 다음 곡이 열리지 않음")
	check(not bool(save_game.call("is_unlocked", "song-2")), "도전 결과 → song-2 잠금 유지")
	check_eq(int(save_game.call("get_song", "song-1")["best_stars"]), 0, "도전 결과 → 일반 최고 별 0 유지")
	check_eq(int(save_game.call("get_challenge", "song-1")["best_stars"]), 3, "도전 기록 최고 별 3 저장")
	check_eq(int(save_game.call("mastered_count")), 0, "도전 결과 → 도감 0 유지")
	check(not bool(save_game.call("is_challenge_unlocked", "song-1")), "일반 클리어 전에는 도전 잠금 유지")
	# 일반 ★1 클리어 → 도전 개방 + 일반 기록은 일반대로
	var normal_res := {"mode": "normal", "accuracy": 82.0, "stars": 1, "max_combo": 20, "full_combo": false, "mastered": [{"index": 0, "recipe": "1/2+1/2=1", "perfect_measure": false}], "blank_first_try": []}
	save_game.call("record_result", "song-1", normal_res, "song-2")
	check(bool(save_game.call("is_challenge_unlocked", "song-1")), "일반 ★1 클리어 → 도전 모드 개방")
	check(not bool(save_game.call("is_challenge_unlocked", "song-2")), "song-2는 아직 도전 잠금")
	check_eq(int(save_game.call("get_song", "song-1")["best_stars"]), 1, "일반 최고 별 1(도전 ★3과 분리)")
	check_eq(int(save_game.call("get_challenge", "song-1")["best_stars"]), 3, "도전 최고 별 3 유지")
	check_eq(int(save_game.call("get_challenge", "song-1")["clears"]), 1, "도전 클리어 1 유지")
	save_game.call("save_progress")
	check(bool(save_game.call("load_progress")), "도전 기록 포함 세이브 라운드트립")
	check_eq(int(save_game.call("get_challenge", "song-1")["best_stars"]), 3, "라운드트립 후 도전 별 3")
	check_eq(int(save_game.call("get_song", "song-1")["best_stars"]), 1, "라운드트립 후 일반 별 1")

	# 3) 곡 선택: 3단 모드 토글 + 도전 잠금 안내
	app_state.call("select_song", "song-1", false, false, "normal")
	var select: Control = load("res://scenes/song_select.tscn").instantiate()
	root.add_child(select)
	current_scene = select
	await process_frame
	await process_frame
	var cbtn: Button = select.get("_challenge_btn")
	check(cbtn != null and cbtn.name == "ChallengeModeButton" and cbtn.text == "도전 모드", "도전 모드 버튼 존재")
	select.call("_set_challenge_mode")
	await process_frame
	check_eq(str(select.get("_mode")), "challenge", "도전 모드 토글 → _mode challenge")
	check_eq(str(app_state.get("mode")), "challenge", "도전 모드 토글 → AppState.mode challenge")
	check(not bool(app_state.get("practice")), "도전 모드는 practice=false")
	var note: Label = select.get("_mode_note")
	check(note.visible and note.text.contains("1.25배속") and note.text.contains("도전 기록"), "도전 모드 안내 문구 표시")
	select.call("_set_mode", "normal")
	await process_frame
	check(not note.visible, "일반 모드 복귀 → 안내 숨김")
	# 2장은 통째로 잠금, 1장 song-2는 일반 해금(★0)이지만 도전 잠금
	select.call("_set_challenge_mode")
	await process_frame
	select.call("_select_chapter", 1, "", false)
	await process_frame
	select.call("_set_mode", "normal")
	await process_frame
	select.call("_set_challenge_mode")
	await process_frame
	select.call("_on_card_pressed", 0)
	await process_frame
	var toast_locked: Label = select.get("_toast")
	check(toast_locked.modulate.a > 0.9 and toast_locked.text.contains("별 1개 이상"), "2장 잠긴 곡: 일반 잠금 토스트")
	# 1장 song-2(일반 해금, ★0) → 도전 모드 잠금 안내
	select.call("_select_chapter", 0, "", false)
	await process_frame
	select.call("_on_card_pressed", 1)
	await process_frame
	var toast: Label = select.get("_toast")
	check(toast.modulate.a > 0.9 and toast.text.contains("도전 모드가 열려요"), "일반 클리어 전 곡: 도전 모드 잠금 토스트")
	check_eq(str(app_state.get("selected_song_id")), "song-1", "도전 잠긴 곡은 선택되지 않음")
	# 1장에서 song-1은 도전 개방(일반 ★1) → 도전 시작
	select.call("_select_chapter", 0, "", false)
	await process_frame
	var ch1_cards_songs: Array = select.get("_card_songs")
	check_eq(str(ch1_cards_songs[0]["id"]), "song-1", "1장 첫 카드 song-1")
	transition.set("_busy", true)
	app_state.set("selected_song_id", "song-2")
	select.call("_on_card_pressed", 0)
	check_eq(str(app_state.get("selected_song_id")), "song-1", "도전 개방 곡(song-1) 선택됨")
	check_eq(str(app_state.get("mode")), "challenge", "곡 선택 → AppState.mode challenge")
	check(not bool(app_state.get("practice")), "곡 선택 도전 → practice=false")
	transition.set("_busy", false)
	select.queue_free()
	await process_frame

	# 4) 무대: 도전 모드 1.25배속 · 고스트 없음 · 미리보기 없음 · 힌트 말풍선 없음
	app_state.call("select_song", "song-1", false, true, "challenge")
	var stage: Control = load("res://scenes/stage.tscn").instantiate()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	await process_frame
	check(bool(stage.get("_challenge")), "무대 _challenge=true")
	check(not bool(stage.get("_practice")), "무대 _practice=false")
	check(absf(float(stage.get("_speed")) - 1.25) < 0.0001, "무대 _speed=1.25")
	var flow: SongFlow = stage.get("_flow")
	check(flow.challenge and flow.mode == "challenge", "무대 SongFlow 도전 모드")
	check_eq(flow.teach_guide_bars, 0, "무대 도전 SongFlow Teach 0")
	var ruler = stage.get("_ruler")
	check(not ruler.guide_on, "도전 모드 1마디: Teach 고스트 꺼짐")
	check((stage.get("_mode_chip") as Label).text.contains("도전 모드"), "무대 모드 칩에 도전 모드 안내")
	check((stage.get("_grid_chip") as Label).text.contains("1.25배속"), "무대 눈금 칩에 1.25배속 표시")
	check((stage.get("_song_label") as Label).text == "1곡 · 반달 행진", "무대 HUD 곡 이름 유지")
	# 마디 전환에도 고스트 없음 + 말풍선 힌트 없음
	stage.call("_switch_measure", 1)
	check(not ruler.guide_on, "도전 모드 2마디(Teach 2마디 곡): 고스트 없음")
	check(not (stage.get("_bubble_panel") as Control).visible, "도전 모드: 말풍선 힌트 없음")
	# 미리보기: 60% 이후에도 표시되지 않음
	var clock: SongClock = stage.get("_clock")
	clock.configure(2.5, 2.5, 0.0, 1.25)
	stage.set("_state", "playing")
	stage.set("_song_time", 2.5 + 0.0 * 2.5 + 2.5 * 0.75)
	stage.call("_update_live_ui")
	check(not (stage.get("_preview_panel") as Control).visible, "도전 모드: 다음 마디 미리보기 숨김")
	# 일반 모드에서는 같은 시점에 미리보기 표시
	stage.queue_free()
	await process_frame
	app_state.call("select_song", "song-1", false, true, "normal")
	var stage_n: Control = load("res://scenes/stage.tscn").instantiate()
	root.add_child(stage_n)
	current_scene = stage_n
	await process_frame
	await process_frame
	var ruler_n = stage_n.get("_ruler")
	check(ruler_n != null and bool(ruler_n.guide_on), "일반 모드 1마디: Teach 고스트 켜짐")
	check(absf(float(stage_n.get("_speed")) - 1.0) < 0.0001, "일반 모드 속도 1.0")
	var clock_n: SongClock = stage_n.get("_clock")
	clock_n.configure(2.5, 2.5, 0.0, 1.0)
	stage_n.set("_state", "playing")
	stage_n.set("_song_time", 2.5 + 2.5 * 0.75)
	stage_n.call("_update_live_ui")
	check((stage_n.get("_preview_panel") as Control).visible, "일반 모드: 60% 이후 다음 마디 미리보기 표시")
	stage_n.queue_free()
	await process_frame

	# 5) 결과 패널: 도전 완료 문구·별 표시·다음 곡 버튼 없음
	var rp = load("res://scripts/result_panel.gd").new()
	root.add_child(rp)
	await process_frame
	var ch_result := {
		"title": "반달 행진", "practice": false, "challenge": true, "mode": "challenge",
		"accuracy": 91.2, "stars": 2, "cleared": true,
		"perfect": 28, "good": 6, "miss": 0, "stray": 0, "max_combo": 34, "full_combo": true,
		"measures_completed": 12, "measures_total": 12, "perfect_measures": 8,
		"error_summary": [], "blank_answers": [], "mastered": [], "blank_first_try": [],
	}
	rp.open(ch_result, {"next_song_id": "song-2", "next_title": "셋잇단 별빛", "save_summary": {"new_best_stars": true, "new_unlock": "", "new_recipes": 0}})
	await process_frame
	await process_frame
	var joined := _labels_text(rp)
	check(joined.contains("도전 완료!"), "도전 결과 제목 '도전 완료!'")
	check(joined.contains("도전 모드 결과 — 1.25배속"), "도전 결과 안내 문구")
	check(joined.contains("도전 최고 기록을 세웠어요!"), "도전 신기록 문구")
	var rp_stars: Array = rp.get("_star_labels")
	var rp_filled := 0
	for st in rp_stars:
		if bool((st as Dictionary).get("filled", false)):
			rp_filled += 1
	check_eq(rp_filled, 2, "도전 결과 별 2개 표시(채워진 별 2개)")
	check_eq(rp_stars.size(), 3, "도전 결과 별 칸 3개")
	var btns: Array = []
	_collect(rp, "Button", btns)
	var has_next := false
	for b in btns:
		if (b as Button).name == "NextButton":
			has_next = true
	check(not has_next, "도전 결과: 다음 곡 버튼 없음")
	check(rp.get("_retry_btn") != null and rp.get("_select_btn") != null, "도전 결과: 다시 하기·곡 선택 버튼 존재")
	# 도전 실패(별 0) 문구
	var ch_fail := ch_result.duplicate(true)
	ch_fail["stars"] = 0
	ch_fail["accuracy"] = 60.0
	ch_fail["cleared"] = false
	ch_fail["full_combo"] = false
	rp.open(ch_fail, {"next_song_id": "song-2", "next_title": "셋잇단 별빛", "save_summary": {"new_best_stars": false}})
	await process_frame
	await process_frame
	check(_labels_text(rp).contains("정확도 70% 이상이면 도전 성공"), "도전 실패 문구")
	rp.call("close")
	rp.queue_free()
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

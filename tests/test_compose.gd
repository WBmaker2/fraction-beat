# tests/test_compose.gd — 악보 공방: 편집 모델·검증·보관함·코드·화면·연주(연습) 통합 테스트
# 실행: Godot --headless --path . -s res://tests/test_compose.gd
extends SceneTree

const TEST_SAVE := "user://test_compose_save.json"
const TEST_CUSTOM := "user://test_compose_custom.json"
const TEST_PREFS := "user://test_compose_prefs.cfg"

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

func _remove_file(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var save_game: Node = root.get_node("SaveGame")
	var app_state: Node = root.get_node("AppState")
	var settings: Node = root.get_node("SettingsData")
	var transition: Node = root.get_node("Transition")
	_remove_file(TEST_SAVE)
	_remove_file(TEST_CUSTOM)
	save_game.set("save_path", TEST_SAVE)
	save_game.call("reset_progress", false)
	settings.set("reduced_motion", false)
	settings.set("audio_offset_ms", 0)

	# =========================================================
	# 1) ComposeModel: 조각 추가·초과 차단·빈칸·마디 확정
	# =========================================================
	for g in ComposeModel.GRID_OPTIONS:
		var pal := ComposeModel.palette_for(g)
		check(pal.size() >= 3, "격자 %d 팔레트 3개 이상" % g)
		var pal_ok := true
		for p in pal:
			var n := int((p as Array)[0])
			var d := int((p as Array)[1])
			if d < 2 or n < 1 or n >= d or g % d != 0:
				pal_ok = false
		check(pal_ok, "격자 %d 팔레트 조각은 모두 1 미만·분모가 격자 약수" % g)
	var m := ComposeModel.new(4)
	check_eq(m.grid_n, 4, "기본 격자 4칸")
	check(m.can_change_grid(), "처음에는 격자 변경 가능")
	check_eq(int(m.remaining()["num"]) * 1, 1, "처음 남은 양 1")
	var r_add := m.add_piece(1, 2)
	check(bool(r_add["ok"]) and not bool(r_add["complete"]), "1/2 추가 → 미완성")
	check(not m.can_change_grid(), "조각을 놓으면 격자 잠금")
	check_eq(int(m.remaining()["num"]), 1, "1/2 후 남은 양 분자 1")
	check_eq(int(m.remaining()["den"]), 2, "1/2 후 남은 양 분모 2")
	r_add = m.add_piece(1, 2)
	check(bool(r_add["ok"]) and bool(r_add["complete"]), "1/2 + 1/2 → 완성")
	check(m.is_current_complete(), "is_current_complete() true")
	var r_over := m.add_piece(1, 4)
	check(not bool(r_over["ok"]) and str(r_over["reason"]).contains("이미 완성된 마디"), "완성된 마디에는 더 못 놓음")
	m.remove_last()
	check(not m.is_current_complete(), "되돌리기 → 미완성")
	check(bool(m.add_piece(1, 4)["ok"]), "1/2 + 1/4 추가")
	var r_big := m.add_piece(1, 2)
	check(not bool(r_big["ok"]) and str(r_big["reason"]).contains("남은 양보다 커요"), "남은 양(1/4)보다 큰 1/2은 거부")
	check(not bool(m.add_piece(1, 3)["ok"]), "격자에 맞지 않는 분모 3은 거부")
	check(not bool(m.add_piece(0, 4)["ok"]), "분자 0 거부")
	check(not bool(m.add_piece(5, 4)["ok"]), "1보다 큰 분수 거부")
	check(bool(m.add_piece(1, 4)["ok"]) and m.is_current_complete(), "1/2 + 1/4 + 1/4 → 완성")
	var r_commit_bad := ComposeModel.new(4).commit_measure()
	check(not bool(r_commit_bad["ok"]), "빈 마디는 확정 불가")
	check(bool(m.commit_measure()["ok"]), "마디 확정 성공")
	check_eq(m.measures.size(), 1, "확정된 마디 1개")
	check_eq(((m.measures[0] as Dictionary)["recipe"] as Array).size(), 3, "확정 마디 조각 3개")
	check_eq(str(ComposeModel.measure_text(m.measures[0], 4)), "1/2 + 1/4 + 1/4 = 1", "마디 요약 문자열")
	check(m.current.is_empty(), "확정 후 지금 마디는 비어 있음")
	# 빈칸 ?: 남은 양이 ?의 답이 되고 마디 완성
	var mb := ComposeModel.new(8)
	check(not bool(mb.add_blank()["ok"]), "조각 없이 빈칸만 놓을 수 없음")
	check(bool(mb.add_piece(1, 4)["ok"]), "blank 준비: 1/4")
	check(bool(mb.add_piece(1, 8)["ok"]), "blank 준비: +1/8")
	check(mb.can_add_blank(), "남은 양 5/8 → 빈칸 놓기 가능")
	var r_blank := mb.add_blank()
	check(bool(r_blank["ok"]) and bool(r_blank["complete"]), "빈칸 놓기 → 완성")
	check_eq(int((r_blank["answer"] as Dictionary)["num"]), 5, "빈칸 정답 분자 5")
	check_eq(int((r_blank["answer"] as Dictionary)["den"]), 8, "빈칸 정답 분모 8")
	check(mb.current.has(null), "current에 null(빈칸) 포함")
	check(not mb.can_add_blank(), "이미 빈칸이 있으면 더 못 놓음")
	check_eq(str(ComposeModel.measure_text({"recipe": mb.current}, 8)), "1/4 + 1/8 + 5/8 = 1   (? = 5/8)", "빈칸 마디 요약")
	mb.remove_last()
	check(not mb.has_blank() and not mb.is_current_complete(), "빈칸 되돌리기 → 미완성")
	# 최대 조각 8개
	var m8 := ComposeModel.new(24)
	for i in range(8):
		check(bool(m8.add_piece(1, 24)["ok"]), "grid 24에 1/24 %d번째 추가" % (i + 1))
	var r9 := m8.add_piece(1, 24)
	check(not bool(r9["ok"]) and str(r9["reason"]).contains("8개"), "조각 9개째 거부")
	check(not m8.can_add_blank(), "조각 8개면 빈칸도 못 놓음")
	# 최대 마디 8개
	var m_many := ComposeModel.new(4)
	for i in range(8):
		m_many.add_piece(1, 2)
		m_many.add_piece(1, 2)
		check(bool(m_many.commit_measure()["ok"]), "%d번째 마디 확정" % (i + 1))
	m_many.add_piece(1, 2)
	m_many.add_piece(1, 2)
	var r_m9 := m_many.commit_measure()
	check(not bool(r_m9["ok"]) and str(r_m9["reason"]).contains("8개"), "마디 9개째 거부")
	check(m_many.remove_measure(3), "만든 마디 삭제")
	check_eq(m_many.measures.size(), 7, "삭제 후 7마디")
	check(not m_many.remove_measure(99), "범위 밖 마디 삭제 false")
	# build_chart: 완성된 현재 마디 자동 확정 · 미완성 현재 마디는 제외 · 빈 악보 {}
	var mc := ComposeModel.new(6)
	check(mc.build_chart("", "빈 악보", "clock").is_empty(), "아무 마디도 없으면 빈 악보")
	mc.add_piece(1, 3)
	mc.add_piece(1, 6)
	check(mc.build_chart("", "미완성", "clock").is_empty(), "미완성 마디만 있으면 빈 악보")
	mc.add_piece(1, 2)
	var chart_auto := mc.build_chart("cid-1", "  자동 저장  ", "clock")
	check(not chart_auto.is_empty(), "완성된 현재 마디는 자동 확정되어 저장 가능")
	check_eq(str(chart_auto["title"]), "자동 저장", "제목 앞뒤 공백 제거")
	check_eq(str(chart_auto["loop"]), "clock", "반주 값 보존")
	check_eq((chart_auto["measures"] as Array).size(), 1, "자동 확정 마디 1개")
	var mc2 := ComposeModel.new(4)
	mc2.add_piece(1, 2); mc2.add_piece(1, 2); mc2.commit_measure()
	mc2.add_piece(1, 4)  # 미완성 현재 마디
	var chart_ignore := mc2.build_chart("cid-2", "", "march")
	check(not chart_ignore.is_empty(), "미완성 현재 마디가 있어도 확정 마디가 있으면 저장 가능")
	check_eq((chart_ignore["measures"] as Array).size(), 1, "미완성 현재 마디는 이번 악보에서 제외")
	check_eq(str(chart_ignore["title"]), "나의 악보", "빈 제목 → 기본 제목")
	check_eq(mc2.current.size(), 1, "저장해도 만들던 마디는 그대로 남음")
	var mc3 := ComposeModel.new(4)
	mc3.add_piece(1, 2); mc3.add_piece(1, 2); mc3.commit_measure()
	var long_title := "가나다라마바사아자차카타파하가나다라마바사아자차카타파하가나다라마바사"
	mc3.add_piece(1, 2); mc3.add_piece(1, 2)
	var long_chart := mc3.build_chart("cid-3", long_title, "march")
	check_eq(str(long_chart["title"]).length(), 30, "제목 30자 제한")
	# reset_all
	mc3.reset_all(12)
	check_eq(mc3.grid_n, 12, "reset_all로 격자 변경")
	check(mc3.measures.is_empty() and mc3.current.is_empty(), "reset_all 후 비어 있음")

	# =========================================================
	# 2) CustomChartDB: 검증·보관함 파일·연주용 곡 변환
	# =========================================================
	var good_chart := {"id": "c-test-1", "title": "테스트 악보", "grid_n": 8, "loop": "clock", "measures": [{"recipe": [[1, 4], [1, 8], null]}, {"recipe": [[1, 2], [1, 2]]}]}
	var clean := CustomChartDB.validate_chart_dict(good_chart)
	check(not clean.is_empty(), "유효 악보 검증 통과")
	check_eq(str(clean["title"]), "테스트 악보", "검증: 제목 유지")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 7, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 2]]}]}).is_empty(), "허용되지 않은 격자 7 거부")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "nope", "measures": [{"recipe": [[1, 2], [1, 2]]}]}).is_empty(), "없는 반주 id 거부")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": []}).is_empty(), "마디 0개 거부")
	var nine: Array = []
	for i in range(9):
		nine.append({"recipe": [[1, 2], [1, 2]]})
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": nine}).is_empty(), "마디 9개 거부")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 4]]}]}).is_empty(), "합이 1이 아닌 악보 거부")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [null, null]}]}).is_empty(), "빈칸 2개 거부")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 4], null, [1, 4]]}]}).is_empty() == false, "1/4 + ? + 1/4 (해 1/2) 허용")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 3], null]}]}).is_empty(), "격자에 맞지 않는 빈칸 해 거부")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 4], [1, 4], [1, 4], [1, 4], [1, 4], [1, 4], [1, 4], [1, 4], [1, 4]]}]}).is_empty(), "조각 9개 거부")
	check(CustomChartDB.validate_chart_dict({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [["a", 2]]}]}).is_empty(), "이상한 조각 항목 거부")
	check(CustomChartDB.validate_chart_dict("not a dict").is_empty(), "딕셔너리 아님 거부")
	# 보관함 CRUD + 파일 라운드트립
	var cdb := CustomChartDB.new()
	cdb.path = TEST_CUSTOM
	check(not cdb.load_charts(), "보관함 파일 없으면 load false")
	check(not cdb.upsert(clean).is_empty(), "upsert 새 악보")
	check_eq(cdb.charts.size(), 1, "보관함 1개")
	check_eq(str(cdb.get_chart("c-test-1")["title"]), "테스트 악보", "id로 조회")
	check_eq(str(cdb.upsert(clean)["id"]), "c-test-1", "같은 id upsert는 교체")
	check_eq(cdb.charts.size(), 1, "upsert 교체 후 개수 유지")
	check(cdb.upsert({"id": "", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 2]]}]}).is_empty(), "id 빈 악보 upsert 거부")
	check(cdb.save_charts(), "보관함 저장")
	var cdb2 := CustomChartDB.new()
	cdb2.path = TEST_CUSTOM
	check(cdb2.load_charts(), "보관함 다시 불러오기")
	check(cdb2.last_load_ok, "보관함 정상 로드")
	check_eq(cdb2.charts.size(), 1, "라운드트립 후 1개")
	check_eq(cdb2.get_chart("c-test-1"), clean, "라운드트립 후 내용 일치")
	# 손상 파일
	var f := FileAccess.open(TEST_CUSTOM, FileAccess.WRITE)
	f.store_string("{ broken !!!")
	f.close()
	var cdb3 := CustomChartDB.new()
	cdb3.path = TEST_CUSTOM
	check(not cdb3.load_charts(), "손상 보관함 파일 → load false")
	check(not cdb3.last_load_ok and cdb3.charts.is_empty(), "손상 보관함 → 빈 보관함")
	# 잘못된 항목 섞인 파일은 정상 항목만 유지
	var mixed := {"version": 1, "charts": [clean, {"id": "bad", "title": "x", "grid_n": 7, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 2]]}]}, {"id": "c-test-2", "title": "둘째", "grid_n": 4, "loop": "star", "measures": [{"recipe": [[1, 2], [1, 2]]}]}]}
	f = FileAccess.open(TEST_CUSTOM, FileAccess.WRITE)
	f.store_string(JSON.stringify(mixed))
	f.close()
	var cdb4 := CustomChartDB.new()
	cdb4.path = TEST_CUSTOM
	check(cdb4.load_charts(), "일부 손상 보관함 → 정상 항목 로드")
	check_eq(cdb4.charts.size(), 2, "잘못된 항목은 건너뜀")
	check(not cdb4.last_load_ok, "일부 손상 → last_load_ok false")
	check(cdb4.remove_chart("c-test-1") and not cdb4.remove_chart("c-test-1"), "악보 삭제")
	# 최대 30개 제한
	cdb4.charts.clear()
	for i in range(CustomChartDB.MAX_CHARTS):
		check(not cdb4.upsert({"id": "c-%d" % i, "title": "악보 %d" % i, "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 2]]}]}).is_empty(), "보관함 %d번째 추가" % (i + 1))
	check(cdb4.is_full(), "보관함 30개 가득 참")
	check(cdb4.upsert({"id": "c-over", "title": "넘침", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 2]]}]}).is_empty(), "가득 차면 새 악보 거부")
	check(not cdb4.upsert({"id": "c-0", "title": "교체", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 2]]}]}).is_empty(), "가득 차도 기존 악보 교체는 가능")
	# 연주용 곡 변환
	var song := CustomChartDB.build_song(clean)
	check(not song.is_empty(), "악보 → 연주용 곡 변환")
	check_eq(int(song["grid_n"]), 8, "곡 격자 8")
	check_eq((song["measures"] as Array).size(), 2, "곡 마디 2")
	check(absf(float(song["bar_seconds"]) - 2.5) < 0.0001, "곡 마디 2.5초")
	check(absf(float(song["bpm"]) - 96.0) < 0.0001, "곡 96 BPM")
	check(bool(song.get("loop_audio", false)), "곡 loop_audio true")
	check_eq(str(song.get("custom_kind", "")), "compose", "곡 custom_kind compose")
	check_eq(str(song.get("custom_id", "")), "c-test-1", "곡 custom_id")
	check_eq(str(song.get("audio", "")), "res://sounds/loop_clock.ogg", "곡 반주 경로(시계)")
	check((song["tick_labels"] as Array).size() == 3, "곡 눈금 라벨 3개(0·1/2·1)")
	check(bool(ChartDB.validate_song(song, 2.5).get("ok", false)), "연주용 곡도 ChartDB 검증 통과")
	check(CustomChartDB.build_song({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 4]]}]}).is_empty(), "잘못된 악보 → 빈 곡")

	# =========================================================
	# 3) ChartCodec: 코드 인코딩·디코딩·불량 코드 거부
	# =========================================================
	var code := ChartCodec.encode(clean)
	check(code.begins_with("FB1-"), "코드는 FB1-로 시작")
	check(not code.contains("+") and not code.contains("/") and not code.contains("="), "코드는 base64url(+, /, = 없음)")
	var dec := ChartCodec.decode(code)
	check(bool(dec["ok"]), "코드 디코딩 성공")
	if bool(dec["ok"]):
		var dch: Dictionary = dec["chart"]
		check_eq(str(dch.get("title", "")), "테스트 악보", "디코딩 제목 일치")
		check_eq(int(dch.get("grid_n", 0)), 8, "디코딩 격자 일치")
		check_eq(str(dch.get("loop", "")), "clock", "디코딩 반주 일치")
		check_eq((dch.get("measures", []) as Array).size(), 2, "디코딩 마디 수 일치")
		check_eq(str(dch.get("id", "x")), "", "디코딩 악보 id는 비어 있음(가져올 때 새 id)")
		check(((dch["measures"] as Array)[0] as Dictionary)["recipe"] == [[1, 4], [1, 8], null], "디코딩 빈칸 조각 유지")
	check(ChartCodec.encode({"id": "x", "title": "t", "grid_n": 4, "loop": "march", "measures": [{"recipe": [[1, 2], [1, 4]]}]}).is_empty(), "잘못된 악보는 코드를 만들지 않음")
	var d_empty := ChartCodec.decode("")
	check(not bool(d_empty["ok"]) and str(d_empty["error"]).contains("붙여넣어"), "빈 코드 거부")
	var d_prefix := ChartCodec.decode("HELLO-abc")
	check(not bool(d_prefix["ok"]) and str(d_prefix["error"]).contains("FB1-"), "다른 접두사 거부")
	var d_trunc := ChartCodec.decode(code.substr(0, code.length() - 12))
	check(not bool(d_trunc["ok"]), "잘린 코드 거부")
	# v2(지원하지 않는 버전) 코드 직접 만들기
	var v2_bytes := JSON.stringify({"v": 2, "t": "미래", "g": 4, "l": "march", "m": [[[1, 2], [1, 2]]]}).to_utf8_buffer()
	var v2_code := "FB1-" + Marshalls.raw_to_base64(v2_bytes).replace("+", "-").replace("/", "_").replace("=", "")
	var d_v2 := ChartCodec.decode(v2_code)
	check(not bool(d_v2["ok"]) and str(d_v2["error"]).contains("버전"), "지원하지 않는 코드 버전 거부")
	# 규칙 위반 악보가 담긴 코드(합이 1이 아님)
	var bad_bytes := JSON.stringify({"v": 1, "t": "나쁜 악보", "g": 4, "l": "march", "m": [[[1, 2], [1, 4]]]}).to_utf8_buffer()
	var bad_code := "FB1-" + Marshalls.raw_to_base64(bad_bytes).replace("+", "-").replace("/", "_").replace("=", "")
	var d_bad := ChartCodec.decode(bad_code)
	check(not bool(d_bad["ok"]) and str(d_bad["error"]).contains("악보 규칙"), "규칙 위반 악보 코드 거부")
	var d_garbage := ChartCodec.decode("FB1-!!!notbase64!!!")
	check(not bool(d_garbage["ok"]), "쓰레기 코드 거부")

	# =========================================================
	# 4) 타이틀 → 악보 공방 버튼
	# =========================================================
	var title: Control = load("res://scenes/title.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await process_frame
	await process_frame
	var compose_btn: Button = title.get("_compose_btn")
	check(compose_btn != null and compose_btn.name == "ComposeButton" and compose_btn.text == "악보 만들기", "타이틀 '악보 만들기' 버튼 존재")
	transition.set("_busy", true)
	title.call("_on_compose_pressed")
	transition.set("_busy", false)
	check((app_state.get("custom_song") as Dictionary).is_empty(), "악보 공방 버튼 → custom_song 비움")
	title.queue_free()
	await process_frame

	# =========================================================
	# 5) 악보 공방 화면: 조각 놓기·빈칸·격자 잠금·마디 추가·저장·코드·보관함
	# =========================================================
	app_state.set("compose_reopen_id", "")
	var compose: Control = load("res://scenes/compose.tscn").instantiate()
	root.add_child(compose)
	current_scene = compose
	await process_frame
	await process_frame
	# 테스트용 보관함으로 교체(실제 사용자 보관함 파일을 건드리지 않는다)
	var test_db := CustomChartDB.new()
	test_db.path = TEST_CUSTOM
	compose.set("_custom_db", test_db)
	compose.call("_refresh_library")
	compose.call("_refresh_all")
	compose.call("_update_library_button")
	check(compose.get("_model") != null, "악보 공방 모델 존재")
	check_eq(int((compose.get("_model") as ComposeModel).grid_n), 4, "악보 공방 기본 격자 4칸")
	check_eq((compose.get("_grid_buttons") as Array).size(), 6, "격자 버튼 6개")
	check_eq((compose.get("_piece_buttons") as Array).size(), 3, "4칸 팔레트 조각 3개")
	check((compose.get("_commit_btn") as Button).disabled, "처음에는 마디 추가 비활성")
	check((compose.get("_blank_btn") as Button).disabled, "처음에는 빈칸 버튼 비활성")
	check((compose.get("_play_btn") as Button).disabled and (compose.get("_save_btn") as Button).disabled, "처음에는 연주·저장 비활성")
	# 조각 두 번 → 마디 완성 → 마디 추가
	compose.call("_on_piece_pressed", 1, 2)
	compose.call("_on_piece_pressed", 1, 2)
	var model: ComposeModel = compose.get("_model")
	check(model.is_current_complete(), "1/2+1/2 → 지금 마디 완성")
	check(not (compose.get("_commit_btn") as Button).disabled, "완성 → 마디 추가 버튼 활성")
	compose.call("_on_commit_pressed")
	check_eq(model.measures.size(), 1, "마디 추가 → 확정 마디 1개")
	check((compose.get("_measures_list") as VBoxContainer).get_child_count() == 1, "오른쪽 목록에 마디 1개 표시")
	check((compose.get("_measures_status") as Label).text.contains("만든 마디 1 / 8"), "만든 마디 상태 1 / 8")
	check(not (compose.get("_play_btn") as Button).disabled and not (compose.get("_save_btn") as Button).disabled, "마디 1개 → 연주·저장 활성")
	# 만든 마디가 있으면 격자 변경 잠금
	compose.call("_on_grid_selected", 8)
	check_eq(model.grid_n, 4, "마디가 있으면 격자 변경 거부")
	check((compose.get("_status_label") as Label).text.contains("격자를 바꾸려면"), "격자 잠금 안내 문구")
	check_eq((compose.get("_piece_buttons") as Array).size(), 3, "격자 유지 → 팔레트 그대로 3개")
	# 마디 삭제 → 격자 8칸으로 변경
	compose.call("_on_measure_removed", 0)
	check_eq(model.measures.size(), 0, "마디 삭제 후 0개")
	compose.call("_on_grid_selected", 8)
	check_eq(model.grid_n, 8, "격자 8칸으로 변경")
	check_eq((compose.get("_piece_buttons") as Array).size(), 7, "8칸 팔레트 조각 7개")
	# 8칸: 1/4 + 1/8 + 빈칸 ? → ? = 5/8
	compose.call("_on_piece_pressed", 1, 4)
	compose.call("_on_piece_pressed", 1, 8)
	check(not (compose.get("_blank_btn") as Button).disabled, "남은 양 5/8 → 빈칸 버튼 활성")
	compose.call("_on_blank_pressed")
	check(model.has_blank() and model.is_current_complete(), "빈칸 놓기 → 완성")
	check((compose.get("_status_label") as Label).text.contains("? = 5/8"), "빈칸 정답 ? = 5/8 안내")
	compose.call("_on_commit_pressed")
	check_eq(model.measures.size(), 1, "빈칸 마디 확정")
	check(((model.measures[0] as Dictionary)["recipe"] as Array)[2] == null, "확정 마디에 null(빈칸) 포함")
	# 제목·반주 선택·저장
	(compose.get("_title_edit") as LineEdit).text = "테스트 악보"
	compose.call("_on_loop_selected", "clock")
	compose.call("_on_save_pressed")
	check(FileAccess.file_exists(TEST_CUSTOM), "저장하기 → 보관함 파일 생성")
	check_eq(test_db.charts.size(), 1, "저장하기 → 보관함 1개")
	var saved_chart: Dictionary = test_db.get_chart(str(test_db.charts[0]["id"]))
	check_eq(str(saved_chart["title"]), "테스트 악보", "저장된 제목")
	check_eq(int(saved_chart["grid_n"]), 8, "저장된 격자 8")
	check_eq(str(saved_chart["loop"]), "clock", "저장된 반주 clock")
	check(((compose.get("_toast_label") as Label).text).contains("저장했어요"), "저장 토스트 문구")
	check(((compose.get("_lib_btn") as Button).text) == "보관함 (1)", "보관함 버튼 개수 갱신")
	# 코드 복사
	compose.call("_on_copy_code_pressed")
	check(((compose.get("_toast_label") as Label).text).contains("코드"), "코드 복사 토스트")
	# 연주하기: 연습 모드·compose origin·custom_song 설정·보관함 저장
	var compose_id := str(saved_chart["id"])
	transition.set("_busy", true)
	compose.call("_on_play_pressed")
	check(not (app_state.get("custom_song") as Dictionary).is_empty(), "연주하기 → AppState.custom_song 설정")
	check_eq(str(app_state.get("origin")), "compose", "연주하기 → origin compose")
	check_eq(str(app_state.get("mode")), "practice", "연주하기 → 연습 모드(practice)")
	check(bool(app_state.get("practice")), "연주하기 → AppState.practice true")
	check_eq(str(app_state.get("compose_reopen_id")), compose_id, "연주하기 → 돌아올 악보 id 저장")
	var play_song: Dictionary = (app_state.get("custom_song") as Dictionary).duplicate(true)
	check_eq(str(play_song.get("custom_kind", "")), "compose", "연주 곡 custom_kind compose")
	check_eq(int(play_song["grid_n"]), 8, "연주 곡 격자 8")
	check_eq((play_song["measures"] as Array).size(), 1, "연주 곡 마디 1개")
	# 보관함: 목록·코드 가져오기·편집 불러오기·삭제
	compose.call("_open_library")
	await process_frame
	var lib_layer: Control = compose.get("_lib_layer")
	check(lib_layer.visible, "보관함 열림")
	var lib_list: VBoxContainer = compose.get("_lib_list")
	check_eq(lib_list.get_child_count(), 1, "보관함 목록 1개")
	check(((compose.get("_lib_count_label") as Label).text).contains("1 / 30"), "보관함 개수 라벨 1 / 30")
	# 잘못된 코드 가져오기 → 오류 안내, 개수 유지
	(compose.get("_lib_code_edit") as LineEdit).text = "NOT-A-CODE"
	compose.call("_on_import_code")
	check(((compose.get("_lib_status") as Label).text).contains("FB1-"), "잘못된 코드 → 오류 안내")
	check_eq(test_db.charts.size(), 1, "잘못된 코드 → 보관함 개수 유지")
	# 올바른 코드 가져오기 → 새 id로 보관함에 추가 + 편집기로 불러옴
	(compose.get("_lib_code_edit") as LineEdit).text = ChartCodec.encode(saved_chart)
	compose.call("_on_import_code")
	check_eq(test_db.charts.size(), 2, "코드 가져오기 → 보관함 2개")
	check(not lib_layer.visible, "코드 가져오기 후 편집기로 복귀(보관함 닫힘)")
	check_eq(model.measures.size(), 1, "가져온 악보가 편집기에 로드됨(마디 1)")
	check_eq((compose.get("_title_edit") as LineEdit).text, "테스트 악보", "가져온 악보 제목이 편집기에 로드됨")
	check(((compose.get("_status_label") as Label).text).contains("코드로 가져왔어요"), "코드 가져오기 안내")
	# 불러오기(편집)와 삭제
	var imported_id := ""
	for c in test_db.charts:
		if str(c["id"]) != compose_id:
			imported_id = str(c["id"])
	compose.call("_open_library")
	await process_frame
	compose.call("_on_library_edit", compose_id)
	await process_frame
	check(not lib_layer.visible, "불러오기 → 보관함 닫힘")
	check_eq(str(compose.get("_chart_id")), compose_id, "불러오기 → 편집 중인 악보 id")
	compose.call("_open_library")
	await process_frame
	compose.call("_on_library_delete", imported_id)
	check_eq(test_db.charts.size(), 1, "보관함에서 삭제 → 1개")
	check(((compose.get("_lib_status") as Label).text).contains("지웠어요"), "삭제 안내 문구")
	compose.call("_close_library")
	await process_frame
	check(not lib_layer.visible, "보관함 닫기")
	# 돌아가기: 타이틀로
	transition.set("_busy", true)
	compose.call("_on_back_pressed")
	transition.set("_busy", false)
	compose.queue_free()
	await process_frame

	# =========================================================
	# 6) 악보 공방 연주: 연습 성격(캠페인 기록 불변) · 결과 패널 · 다시 연주
	# =========================================================
	var songs_before: Dictionary = (save_game.get("songs") as Dictionary).duplicate(true)
	var unlocked_before: Array = (save_game.get("unlocked") as Array).duplicate()
	var mastered_before: int = int(save_game.call("mastered_count"))
	app_state.call("select_custom_song", play_song, "practice", "compose", true)
	var stage: Control = load("res://scenes/stage.tscn").instantiate()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	await process_frame
	check(bool(stage.call("_is_compose")), "무대: _is_compose() true")
	check_eq(str(stage.call("_song_heading")), "악보 공방", "무대 배너 제목: 악보 공방")
	check((stage.get("_song_label") as Label).text.contains("악보 공방"), "무대 HUD 라벨: 악보 공방")
	check((stage.get("_mode_chip") as Label).text.contains("악보 공방"), "무대 모드 칩: 악보 공방 안내")
	var flow: SongFlow = stage.get("_flow")
	check_eq(flow.measure_count(), 1, "무대: 마디 1개")
	check(flow.practice, "무대: 연습 모드")
	check_eq(str(stage.get("_next_song_id")), "", "악보 공방: 다음 곡 없음")
	var ruler0 = stage.get("_ruler")
	check(ruler0 != null, "무대 눈금자 존재")
	check(bool(ruler0.guide_on), "악보 공방 연주: 경계 고스트(가이드) 켜짐(연습 성격)")
	# 경계에서 100%로 완주
	var probe := SongFlow.new(play_song, true, "practice")
	for fb in probe.flat:
		flow.tap(float((fb as Dictionary)["time"]))
	var last_t := float(flow.flat[flow.flat.size() - 1]["time"]) + flow.tail_seconds + 0.1
	flow.update(last_t, 0.016)
	check_eq(flow.state, "finished", "경계 두드림 → finished")
	stage.call("_handle_finished")
	check(bool((stage.get("_save_summary") as Dictionary).get("compose", false)), "저장 요약 compose=true")
	check_eq((save_game.get("songs") as Dictionary), songs_before, "악보 공방 연주는 캠페인 곡 기록 불변")
	check_eq((save_game.get("unlocked") as Array), unlocked_before, "악보 공방 연주는 해금 불변")
	check_eq(int(save_game.call("mastered_count")), mastered_before, "악보 공방 연주는 도감 불변")
	stage.call("_show_result")
	await process_frame
	await process_frame
	var rp = stage.get("_result_panel")
	check(rp != null and rp.visible, "악보 공방 결과 패널 열림")
	var joined := _labels_text(rp)
	check(joined.contains("악보 공방 완료!"), "결과 제목 '악보 공방 완료!'")
	check(joined.contains("내가 만든 악보예요"), "결과 안내 문구")
	var btns: Array = []
	_collect(rp, "Button", btns)
	var names: Dictionary = {}
	for b in btns:
		names[str((b as Button).name)] = (b as Button).text
	check(not names.has("NextButton"), "악보 공방 결과: 다음 곡 버튼 없음")
	check(str(names.get("SelectButton", "")) == "악보 공방으로", "선택 버튼 문구 = 악보 공방으로")
	check(str(names.get("RetryButton", "")) == "다시 연주하기", "다시 하기 버튼 문구 = 다시 연주하기")
	# 다시 연주하기: 연습 모드·compose 유지
	transition.set("_busy", true)
	stage.call("_on_retry_pressed")
	transition.set("_busy", false)
	check(not (app_state.get("custom_song") as Dictionary).is_empty(), "다시 연주하기 → custom_song 유지")
	check_eq(str(app_state.get("origin")), "compose", "다시 연주하기 → origin compose 유지")
	check_eq(str(app_state.get("mode")), "practice", "다시 연주하기 → practice 유지")
	check(bool(app_state.get("skip_banner")), "다시 연주하기 → 배너 건너뜀")
	# '악보 공방으로' → custom_song 정리 후 compose로 복귀
	transition.set("_busy", true)
	stage.call("_on_select_pressed")
	transition.set("_busy", false)
	check((app_state.get("custom_song") as Dictionary).is_empty(), "악보 공방으로 → custom_song 정리")
	check_eq(str(app_state.get("origin")), "", "악보 공방으로 → origin 정리")
	stage.queue_free()
	await process_frame

	# 정리
	save_game.set("save_path", save_game.SAVE_PATH)
	_remove_file(TEST_SAVE)
	_remove_file(TEST_CUSTOM)
	_remove_file(TEST_PREFS)
	app_state.set("compose_reopen_id", "")
	app_state.call("select_song", "song-1", false, false, "normal")
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

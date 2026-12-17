# tests/test_chart_db.gd — songs.json 로더·검증 테스트 (Phase 1 Step 1.5)
# 실행: Godot --headless --path . -s res://tests/test_chart_db.gd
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

func pair_key(p: Variant) -> String:
	if p == null:
		return "null"
	if typeof(p) == TYPE_ARRAY and (p as Array).size() == 2:
		if int(p[1]) == 1:
			return str(int(p[0]))
		return "%d/%d" % [int(p[0]), int(p[1])]
	if typeof(p) == TYPE_DICTIONARY:
		return "%d/%d" % [int(p["num"]), int(p["den"])]
	return str(p)

func pairs_text(list: Array) -> String:
	var parts: Array[String] = []
	for p in list:
		parts.append(pair_key(p))
	return ",".join(parts)

func check_boundaries(db: ChartDB, song_id: String, measure_index: int, expected: String, msg: String) -> void:
	var song := db.get_song(song_id)
	var recipe: Array = ((song["measures"] as Array)[measure_index] as Dictionary)["recipe"]
	var res := JudgeRules.boundaries(recipe, int(song["grid_n"]))
	var got := pairs_text(res.get("boundaries", []))
	check(bool(res.get("ok", false)) and got == expected, "%s (ok=%s, got %s, want %s, err=%s)" % [msg, str(res.get("ok")), got, expected, str(res.get("error"))])

func _init() -> void:
	var db := ChartDB.load_from_file()
	# 1. 4곡 로드
	check(db.errors.is_empty(), "기본 songs.json 오류 없음 (%s)" % str(db.errors))
	check_eq(db.songs.size(), 4, "곡 4개")
	check_eq(db.ids(), ["song-1", "song-2", "song-3", "song-4"] as Array[String], "곡 id 순서")
	check(absf(db.bar_seconds - 2.5) < 0.0001, "전역 bar_seconds = 2.5")
	check_eq(db.total_measures(), 60, "전체 마디 60 (12+16+16+16)")
	check_eq(db.next_song_id("song-1"), "song-2", "next_song_id(song-1)")
	check_eq(db.next_song_id("song-4"), "", "next_song_id(song-4)는 없음")
	check_eq(db.prev_song_id("song-2"), "song-1", "prev_song_id(song-2)")
	check_eq(db.prev_song_id("song-1"), "", "prev_song_id(song-1)는 없음")
	check_eq(db.get_index("song-3"), 2, "get_index(song-3) = 2")
	check(db.has_song("song-4") and not db.has_song("song-9"), "has_song")
	check(db.get_song("song-9").is_empty(), "없는 곡은 빈 Dictionary")

	# 2. 곡별 기본 정보
	var expected := [
		{"id": "song-1", "title": "반달 행진", "grid_n": 4, "measures": 12, "bpm": 96.0, "beats": 4, "count_in": 4, "labels": 5, "ticks": true, "teach": 2, "requires": ""},
		{"id": "song-2", "title": "셋잇단 별빛", "grid_n": 6, "measures": 16, "bpm": 144.0, "beats": 6, "count_in": 6, "labels": 3, "ticks": true, "teach": 1, "requires": "song-1"},
		{"id": "song-3", "title": "여덟 조각 시계", "grid_n": 8, "measures": 16, "bpm": 192.0, "beats": 8, "count_in": 8, "labels": 3, "ticks": true, "teach": 1, "requires": "song-2"},
		{"id": "song-4", "title": "리듬 대행진", "grid_n": 24, "measures": 16, "bpm": 96.0, "beats": 4, "count_in": 4, "labels": 2, "ticks": false, "teach": 0, "requires": "song-3"},
	]
	for exp in expected:
		var sid: String = exp["id"]
		var s := db.get_song(sid)
		check_eq(str(s.get("title", "")), str(exp["title"]), "%s 제목" % sid)
		check_eq(int(s.get("grid_n", 0)), int(exp["grid_n"]), "%s grid_n" % sid)
		check_eq((s.get("measures", []) as Array).size(), int(exp["measures"]), "%s 마디 수" % sid)
		check(absf(float(s.get("bpm", 0.0)) - float(exp["bpm"])) < 0.001, "%s bpm" % sid)
		check(absf(float(s.get("bar_seconds", 0.0)) - 2.5) < 0.0001, "%s bar_seconds = 2.5" % sid)
		check_eq(int(s.get("beats_per_measure", 0)), int(exp["beats"]), "%s beats_per_measure" % sid)
		check_eq(int(s.get("count_in_beats", 0)), int(exp["count_in"]), "%s count_in_beats" % sid)
		check_eq((s.get("tick_labels", []) as Array).size(), int(exp["labels"]), "%s tick_labels 수" % sid)
		check_eq(bool(s.get("show_ticks", false)), bool(exp["ticks"]), "%s show_ticks" % sid)
		check_eq(int(s.get("teach_guide_bars", 0)), int(exp["teach"]), "%s teach_guide_bars" % sid)
		check_eq(str(s.get("requires", "")), str(exp["requires"]), "%s requires" % sid)
		check_eq(str(s.get("audio", "")), "res://sounds/%s.ogg" % sid.replace("song-", "song"), "%s audio 경로" % sid)

	# 눈금 라벨 내용
	var labels1: Array = db.get_song("song-1")["tick_labels"]
	check_eq([int(labels1[0]["tick"]), str(labels1[0]["text"])], [0, "0"], "song-1 라벨 0")
	check_eq([int(labels1[1]["tick"]), str(labels1[1]["text"])], [1, "1/4"], "song-1 라벨 1/4")
	check_eq([int(labels1[2]["tick"]), str(labels1[2]["text"])], [2, "1/2"], "song-1 라벨 1/2")
	check_eq([int(labels1[3]["tick"]), str(labels1[3]["text"])], [3, "3/4"], "song-1 라벨 3/4")
	check_eq([int(labels1[4]["tick"]), str(labels1[4]["text"])], [4, "1"], "song-1 라벨 1")
	var labels2: Array = db.get_song("song-2")["tick_labels"]
	check_eq([int(labels2[1]["tick"]), str(labels2[1]["text"])], [3, "1/2"], "song-2 라벨은 0, 1/2(3), 1")
	var labels3: Array = db.get_song("song-3")["tick_labels"]
	check_eq([int(labels3[1]["tick"]), str(labels3[1]["text"])], [4, "1/2"], "song-3 라벨은 0, 1/2(4), 1")
	var labels4: Array = db.get_song("song-4")["tick_labels"]
	check_eq([int(labels4[0]["tick"]), str(labels4[0]["text"]), int(labels4[1]["tick"]), str(labels4[1]["text"])], [0, "0", 24, "1"], "song-4 라벨은 0, 1만")

	# 3. 모든 레시피 합 = 1, 분모가 grid_n의 약수, 경계 마지막 = 1
	var all_ok := true
	var blank_total := 0
	for song in db.songs:
		var grid_n: int = int(song["grid_n"])
		var m_idx := 0
		for m in (song["measures"] as Array):
			var recipe: Array = (m as Dictionary)["recipe"]
			var res := JudgeRules.boundaries(recipe, grid_n)
			if not bool(res.get("ok", false)):
				all_ok = false
				push_error("FAIL: %s#%d boundaries 실패: %s" % [str(song["id"]), m_idx, str(res.get("error"))])
			else:
				var b: Array = res["boundaries"]
				var last: Array = b[b.size() - 1]
				if int(last[0]) != 1 or int(last[1]) != 1:
					all_ok = false
				if int(res["blank_index"]) >= 0:
					blank_total += 1
			# 분모가 grid_n의 약수인지
			for entry in recipe:
				if entry == null:
					continue
				var den: int = int((entry as Array)[1])
				if grid_n % den != 0:
					all_ok = false
			m_idx += 1
	check(all_ok, "모든 곡·마디: 합=1, 경계 마지막 1, 분모가 grid_n의 약수")
	check_eq(blank_total, 5, "빈칸 마디는 4곡에 5개")

	# 4. 빈칸 마디 해와 경계 (level-plan §3.4)
	var s4 := db.get_song("song-4")
	var blank_expected := {4: "1/2", 5: "5/8", 7: "1/3", 10: "1/6", 12: "1/2"}
	for idx in blank_expected.keys():
		var recipe: Array = ((s4["measures"] as Array)[int(idx)] as Dictionary)["recipe"]
		var res := JudgeRules.boundaries(recipe, 24)
		var blank_idx: int = int(res.get("blank_index", -1))
		var solved_piece: Array = (res.get("solved", []) as Array)[blank_idx]
		check_eq(pair_key(solved_piece), str(blank_expected[idx]), "song-4#%d ?의 답 = %s" % [int(idx), str(blank_expected[idx])])
	check_boundaries(db, "song-4", 4, "1/2,1", "1/2 + ? → 경계 1/2, 1")
	check_boundaries(db, "song-4", 5, "1/4,7/8,1", "1/4 + ? + 1/8 → 경계 1/4, 7/8, 1")
	check_boundaries(db, "song-4", 7, "1/3,2/3,1", "? + 1/3 + 1/3 → 경계 1/3, 2/3, 1")
	check_boundaries(db, "song-4", 10, "1/3,1/2,1", "1/3 + ? + 1/2 → 경계 1/3, 1/2, 1")
	check_boundaries(db, "song-4", 12, "1/2,2/3,1", "? + 1/6 + 1/3 → 경계 1/2, 2/3, 1")
	# 빈칸이 아닌 4곡 마디에는 ?가 없다
	var any_blank_elsewhere := false
	for sid in ["song-1", "song-2", "song-3"]:
		for m in (db.get_song(sid)["measures"] as Array):
			if ((m as Dictionary)["recipe"] as Array).has(null):
				any_blank_elsewhere = true
	check(not any_blank_elsewhere, "1~3곡에는 빈칸 없음")

	# 5. 곡별 대표 경계 (level-plan §3 표 검증)
	check_boundaries(db, "song-1", 0, "1/2,1", "1곡 1마디 1/2+1/2 → 1/2,1")
	check_boundaries(db, "song-1", 2, "1/2,3/4,1", "1곡 3마디 1/2+1/4+1/4 → 1/2,3/4,1")
	check_boundaries(db, "song-1", 3, "1/4,1/2,1", "1곡 4마디 1/4+1/4+1/2 → 1/4,1/2,1")
	check_boundaries(db, "song-1", 5, "1/4,1/2,3/4,1", "1곡 6마디 1/4×4 → 1/4,1/2,3/4,1")
	check_boundaries(db, "song-1", 11, "1/4,1/2,1", "1곡 12마디 → 1/4,1/2,1")
	check_boundaries(db, "song-2", 0, "1/3,2/3,1", "2곡 1마디 1/3×3 → 1/3,2/3,1")
	check_boundaries(db, "song-2", 2, "1/2,1", "2곡 3마디 1/2+1/2 → 1/2,1")
	check_boundaries(db, "song-2", 3, "1/2,5/6,1", "2곡 4마디 1/2+1/3+1/6 → 1/2,5/6,1")
	check_boundaries(db, "song-2", 4, "1/3,1/2,1", "2곡 5마디 1/3+1/6+1/2 → 1/3,1/2,1")
	check_boundaries(db, "song-2", 5, "1/6,1/2,2/3,1", "2곡 6마디 → 1/6,1/2,2/3,1")
	check_boundaries(db, "song-2", 6, "1/3,2/3,5/6,1", "2곡 7마디 → 1/3,2/3,5/6,1")
	check_boundaries(db, "song-2", 12, "1/2,2/3,5/6,1", "2곡 13마디 → 1/2,2/3,5/6,1")
	check_boundaries(db, "song-3", 0, "1/2,3/4,7/8,1", "3곡 1마디 → 1/2,3/4,7/8,1")
	check_boundaries(db, "song-3", 2, "1/8,1/4,1/2,1", "3곡 3마디 → 1/8,1/4,1/2,1")
	check_boundaries(db, "song-3", 3, "1/4,3/8,1/2,1", "3곡 4마디 → 1/4,3/8,1/2,1")
	check_boundaries(db, "song-3", 4, "1/8,1/4,3/8,1/2,1", "3곡 5마디 → 1/8,1/4,3/8,1/2,1")
	check_boundaries(db, "song-3", 5, "3/8,1/2,3/4,1", "3곡 6마디 3/8+1/8+1/4+1/4 → 3/8,1/2,3/4,1")
	check_boundaries(db, "song-3", 6, "1/4,5/8,1", "3곡 7마디 1/4+3/8+3/8 → 1/4,5/8,1")
	check_boundaries(db, "song-3", 7, "1/2,7/8,1", "3곡 8마디 1/2+3/8+1/8 → 1/2,7/8,1")
	check_boundaries(db, "song-3", 8, "1/8,1/4,3/8,1/2,3/4,1", "3곡 9마디 → 1/8,1/4,3/8,1/2,3/4,1")
	check_boundaries(db, "song-3", 10, "3/8,3/4,1", "3곡 11마디 3/8+3/8+1/4 → 3/8,3/4,1")
	check_boundaries(db, "song-3", 11, "1/2,5/8,3/4,1", "3곡 12마디 → 1/2,5/8,3/4,1")
	check_boundaries(db, "song-4", 0, "1/2,5/6,1", "4곡 1마디 1/2+1/3+1/6 → 1/2,5/6,1")
	check_boundaries(db, "song-4", 2, "1/4,1/2,5/6,1", "4곡 3마디 → 1/4,1/2,5/6,1")
	check_boundaries(db, "song-4", 3, "1/3,1/2,5/8,3/4,1", "4곡 4마디 → 1/3,1/2,5/8,3/4,1")
	check_boundaries(db, "song-4", 8, "3/8,1/2,3/4,1", "4곡 9마디 → 3/8,1/2,3/4,1")
	check_boundaries(db, "song-4", 10, "1/3,1/2,1", "4곡 11마디 → 1/3,1/2,1")
	check_boundaries(db, "song-4", 15, "1/2,5/6,1", "4곡 16마디 → 1/2,5/6,1")

	# 6. 잘못된 곡 검증 (일부러 망가뜨린 입력)
	var base := {
		"id": "bad", "title": "나쁜 곡", "grid_n": 4, "bar_seconds": 2.5, "bpm": 96,
		"beats_per_measure": 4, "count_in_beats": 4, "teach_guide_bars": 0,
		"tick_labels": [{"tick": 0, "text": "0"}, {"tick": 4, "text": "1"}],
		"measures": [{"recipe": [[1, 2], [1, 2]]}],
	}
	check(bool(ChartDB.validate_song(base).get("ok", false)), "기본 유효 곡 통과")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[1, 3], [1, 3]]}])).get("ok", true)), "합이 1이 아닌 레시피(2/3) 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[1, 2], [1, 2], [1, 4]]}])).get("ok", true)), "합이 5/4인 레시피 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[1, 5], [1, 5], [1, 5], [1, 5], [1, 5]]}])).get("ok", true)), "분모 5가 격자 4의 약수가 아님 → 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [null, null]}])).get("ok", true)), "빈칸 2개 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [null]}])).get("ok", true)), "전부 빈칸인 마디 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[1, 3], null]}])).get("ok", true)), "빈칸 해 2/3의 분모 3이 격자 4의 약수가 아님 → 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[1, 1], null]}])).get("ok", true)), "알려진 합이 1이면 빈칸 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[1, 4], [1, 4], [1, 4], [1, 4], [1, 4], [1, 4], [1, 4], [1, 4], [1, 4]]}])).get("ok", true)), "조각 9개(최대 8개 초과) 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [])).get("ok", true)), "마디 없음 거부")
	check(not bool(ChartDB.validate_song(_with(base, "grid_n", 1)).get("ok", true)), "grid_n 1 거부")
	check(not bool(ChartDB.validate_song(_with(base, "bpm", 0)).get("ok", true)), "bpm 0 거부")
	check(not bool(ChartDB.validate_song(_with(base, "id", "")).get("ok", true)), "빈 id 거부")
	check(not bool(ChartDB.validate_song(_with(base, "tick_labels", [{"tick": 9, "text": "1"}])).get("ok", true)), "tick 범위 초과 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[3, 2], [1, 4]]}])).get("ok", true)), "1보다 큰 조각 거부")
	var ok_blank := ChartDB.validate_song(_with(base, "measures", [{"recipe": [[1, 4], null, [1, 4]]}]))
	check(bool(ok_blank.get("ok", false)), "1/4 + ? + 1/4 (해 1/2)는 유효")
	check(bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[2, 4], [2, 4]]}])).get("ok", false)), "2/4처럼 격자에 맞는 동치분수 허용")

	# 7. 파일 오류 처리 (없는 파일·깨진 JSON·중복 id)
	var bad_db := ChartDB.load_from_file("res://data/does_not_exist.json")
	check_eq(bad_db.songs.size(), 0, "없는 파일 → 빈 DB")
	check_eq(bad_db.errors.size(), 1, "없는 파일 → 오류 1개")
	var tmp_path := "user://test_chart_db_tmp.json"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string("{ this is not json ")
	f.close()
	var broken_db := ChartDB.load_from_file(tmp_path)
	check_eq(broken_db.songs.size(), 0, "깨진 JSON → 빈 DB")
	check(broken_db.errors.size() >= 1, "깨진 JSON → 오류 기록")
	var dup_data := {"version": 1, "bar_seconds": 2.5, "songs": [base, base]}
	f = FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(dup_data))
	f.close()
	var dup_db := ChartDB.load_from_file(tmp_path)
	check_eq(dup_db.songs.size(), 1, "중복 id는 첫 곡만 로드")
	check_eq(dup_db.errors.size(), 1, "중복 id 오류 기록")
	var good_data := {"version": 1, "bar_seconds": 2.5, "songs": [base, _with(base, "id", "bad-2")]}
	f = FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(good_data))
	f.close()
	var file_db := ChartDB.load_from_file(tmp_path)
	check_eq(file_db.songs.size(), 2, "임시 파일에서 2곡 로드")
	check(file_db.errors.is_empty(), "임시 파일 오류 없음")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	# 8. 레시피 문자열 도우미
	check_eq(ChartDB.recipe_text([[1, 2], [1, 4], [1, 4]]), "1/2+1/4+1/4=1", "recipe_text(1/2+1/4+1/4)")
	check_eq(ChartDB.recipe_text([[1, 4], null, [1, 8]]), "1/4+?+1/8=1", "recipe_text(빈칸)")
	check_eq(ChartDB.recipe_text([[1, 4], null, [1, 8]], true, [[1, 4], [5, 8], [1, 8]]), "1/4+5/8+1/8=1", "recipe_text(빈칸 해 채움)")
	check_eq(ChartDB.recipe_spaced_text([[1, 2], [1, 2]]), "1/2 + 1/2 = 1", "recipe_spaced_text")
	check_eq(ChartDB.recipe_text([[1, 2], [1, 2]]), "1/2+1/2=1", "recipe_text(1/2+1/2)")
	check_eq(ChartDB.piece_text(null), "?", "piece_text(null) = ?")
	check_eq(ChartDB.piece_text([3, 8]), "3/8", "piece_text([3,8]) = 3/8")
	check_eq(ChartDB.piece_text([2, 4]), "1/2", "piece_text([2,4]) = 1/2 (약분)")

	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _with(base: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy := base.duplicate(true)
	copy[key] = value
	return copy

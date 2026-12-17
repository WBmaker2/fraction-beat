# tests/test_chart_db.gd — songs.json 로더·검증 테스트 (v2: 12곡·챕터·격자/템포 정합성)
# 실행: Godot --headless --path . -s res://tests/test_chart_db.gd
extends SceneTree

var passed := 0
var failed := 0

# 12곡 기대표 — id, 제목, 격자, 마디 수, BPM, 박, 카운트인, 라벨 수, 눈금 표시, Teach, requires, chapter, style, 빈칸 수, bar_seconds
const EXPECTED := [
	{"id": "song-1", "title": "반달 행진", "grid_n": 4, "measures": 12, "bpm": 96.0, "beats": 4, "count_in": 4, "labels": 5, "ticks": true, "teach": 2, "requires": "", "chapter": "ch-1", "style": "march_c", "blanks": 0, "bar": 2.5},
	{"id": "song-2", "title": "셋잇단 별빛", "grid_n": 6, "measures": 16, "bpm": 144.0, "beats": 6, "count_in": 6, "labels": 3, "ticks": true, "teach": 1, "requires": "song-1", "chapter": "ch-1", "style": "waltz_am", "blanks": 0, "bar": 2.5},
	{"id": "song-3", "title": "여덟 조각 시계", "grid_n": 8, "measures": 16, "bpm": 192.0, "beats": 8, "count_in": 8, "labels": 3, "ticks": true, "teach": 1, "requires": "song-2", "chapter": "ch-1", "style": "clock_d", "blanks": 0, "bar": 2.5},
	{"id": "song-4", "title": "리듬 대행진", "grid_n": 24, "measures": 16, "bpm": 96.0, "beats": 4, "count_in": 4, "labels": 2, "ticks": false, "teach": 0, "requires": "song-3", "chapter": "ch-1", "style": "march_mix", "blanks": 5, "bar": 2.5},
	{"id": "song-5", "title": "질주하는 반달", "grid_n": 4, "measures": 16, "bpm": 120.0, "beats": 4, "count_in": 4, "labels": 5, "ticks": true, "teach": 1, "requires": "song-4", "chapter": "ch-2", "style": "drive_f", "blanks": 0, "bar": 2.0},
	{"id": "song-6", "title": "여섯 조각 왈츠", "grid_n": 6, "measures": 16, "bpm": 75.0, "beats": 3, "count_in": 3, "labels": 3, "ticks": true, "teach": 1, "requires": "song-5", "chapter": "ch-2", "style": "waltz_g", "blanks": 1, "bar": 2.4},
	{"id": "song-7", "title": "촘촘한 여덟 조각", "grid_n": 8, "measures": 20, "bpm": 106.66666666666667, "beats": 4, "count_in": 8, "labels": 3, "ticks": true, "teach": 1, "requires": "song-6", "chapter": "ch-2", "style": "clock_fast", "blanks": 0, "bar": 2.25},
	{"id": "song-8", "title": "빈칸 대행진", "grid_n": 24, "measures": 16, "bpm": 100.0, "beats": 4, "count_in": 4, "labels": 2, "ticks": false, "teach": 0, "requires": "song-7", "chapter": "ch-2", "style": "blanks_g", "blanks": 7, "bar": 2.4},
	{"id": "song-9", "title": "다섯 조각 별자리", "grid_n": 10, "measures": 12, "bpm": 96.0, "beats": 4, "count_in": 4, "labels": 3, "ticks": true, "teach": 1, "requires": "song-8", "chapter": "ch-3", "style": "five_star", "blanks": 0, "bar": 2.5},
	{"id": "song-10", "title": "스무 조각 시계", "grid_n": 20, "measures": 16, "bpm": 100.0, "beats": 4, "count_in": 4, "labels": 3, "ticks": true, "teach": 1, "requires": "song-9", "chapter": "ch-3", "style": "twenty_clock", "blanks": 2, "bar": 2.4},
	{"id": "song-11", "title": "열두 조각 성당", "grid_n": 12, "measures": 16, "bpm": 100.0, "beats": 4, "count_in": 6, "labels": 3, "ticks": true, "teach": 1, "requires": "song-10", "chapter": "ch-3", "style": "twelve_cathedral", "blanks": 3, "bar": 2.4},
	{"id": "song-12", "title": "시계탑의 마지막 종", "grid_n": 60, "measures": 20, "bpm": 109.0909090909091, "beats": 4, "count_in": 4, "labels": 2, "ticks": false, "teach": 0, "requires": "song-11", "chapter": "ch-3", "style": "finale_c", "blanks": 6, "bar": 2.2},
]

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
	# 1. 곡 로드·기본 메타
	check(db.errors.is_empty(), "기본 songs.json 오류 없음 (%s)" % str(db.errors))
	check_eq(db.songs.size(), EXPECTED.size(), "곡 수 = EXPECTED")
	var ids: Array[String] = []
	for exp in EXPECTED:
		ids.append(str(exp["id"]))
	check_eq(db.ids(), ids, "곡 id 순서")
	check(absf(db.bar_seconds - 2.5) < 0.0001, "전역 bar_seconds = 2.5")
	var total_measures := 0
	for exp in EXPECTED:
		total_measures += int(exp["measures"])
	check_eq(db.total_measures(), total_measures, "전체 마디 합")
	check_eq(db.first_song_id(), str(EXPECTED[0]["id"]), "first_song_id는 첫 곡")
	check_eq(db.song_number("song-1"), 1, "song_number(song-1) = 1")
	check_eq(db.song_number("song-4"), 4, "song_number(song-4) = 4")
	check_eq(db.song_number("nope"), 0, "없는 곡 song_number = 0")
	var n_songs: int = EXPECTED.size()
	check_eq(db.next_song_id(str(EXPECTED[0]["id"])), str(EXPECTED[1]["id"]), "next_song_id(첫 곡)")
	check_eq(db.next_song_id(str(EXPECTED[n_songs - 1]["id"])), "", "next_song_id(마지막 곡)는 없음")
	check_eq(db.prev_song_id(str(EXPECTED[1]["id"])), str(EXPECTED[0]["id"]), "prev_song_id(두 번째 곡)")
	check_eq(db.prev_song_id(str(EXPECTED[0]["id"])), "", "prev_song_id(첫 곡)는 없음")
	check_eq(db.get_index("song-3"), 2, "get_index(song-3) = 2")
	check(db.has_song("song-4") and not db.has_song("song-99"), "has_song")
	check(db.get_song("song-99").is_empty(), "없는 곡은 빈 Dictionary")

	# 2. 곡별 기본 정보 (표 기반)
	for exp in EXPECTED:
		var sid: String = str(exp["id"])
		var s := db.get_song(sid)
		check_eq(str(s.get("title", "")), str(exp["title"]), "%s 제목" % sid)
		check_eq(int(s.get("grid_n", 0)), int(exp["grid_n"]), "%s grid_n" % sid)
		check_eq((s.get("measures", []) as Array).size(), int(exp["measures"]), "%s 마디 수" % sid)
		check(absf(float(s.get("bpm", 0.0)) - float(exp["bpm"])) < 0.001, "%s bpm" % sid)
		check(absf(float(s.get("bar_seconds", 0.0)) - float(exp["bar"])) < 0.0001, "%s bar_seconds" % sid)
		check_eq(int(s.get("beats_per_measure", 0)), int(exp["beats"]), "%s beats_per_measure" % sid)
		check_eq(int(s.get("count_in_beats", 0)), int(exp["count_in"]), "%s count_in_beats" % sid)
		check_eq((s.get("tick_labels", []) as Array).size(), int(exp["labels"]), "%s tick_labels 수" % sid)
		check_eq(bool(s.get("show_ticks", false)), bool(exp["ticks"]), "%s show_ticks" % sid)
		check_eq(int(s.get("teach_guide_bars", 0)), int(exp["teach"]), "%s teach_guide_bars" % sid)
		check_eq(str(s.get("requires", "")), str(exp["requires"]), "%s requires" % sid)
		check_eq(str(s.get("chapter", "")), str(exp["chapter"]), "%s chapter" % sid)
		check_eq(str(s.get("style", "")), str(exp["style"]), "%s style" % sid)
		check_eq(str(s.get("audio", "")), "res://sounds/song%s.ogg" % sid.trim_prefix("song-"), "%s audio 경로" % sid)
		check(int(s.get("sample_measure", -1)) >= 0 and int(s.get("sample_measure", 0)) < (s.get("measures", []) as Array).size(), "%s sample_measure 범위" % sid)
		# bpm·박·마디 길이 정합성 (검증기와 별개로 테스트에서도 확인)
		check(absf(float(s["bar_seconds"]) - 60.0 / float(s["bpm"]) * float(s["beats_per_measure"])) <= 0.03, "%s bar_seconds = 60/bpm×박" % sid)

	# 눈금 라벨 내용 (1~4곡)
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

	# 3. 모든 레시피 합 = 1, 분모가 grid_n의 약수, 경계 마지막 = 1, 빈칸 수
	var all_ok := true
	var blank_total := 0
	var blank_by_song := {}
	for song in db.songs:
		var sid := str(song["id"])
		var grid_n: int = int(song["grid_n"])
		var m_idx := 0
		var blanks_here := 0
		for m in (song["measures"] as Array):
			var recipe: Array = (m as Dictionary)["recipe"]
			# ?는 마디당 최대 1개
			var q_count := 0
			for entry in recipe:
				if entry == null:
					q_count += 1
					continue
				var den: int = int((entry as Array)[1])
				if grid_n % den != 0:
					all_ok = false
			if q_count > 1:
				all_ok = false
			var res := JudgeRules.boundaries(recipe, grid_n)
			if not bool(res.get("ok", false)):
				all_ok = false
				push_error("FAIL: %s#%d boundaries 실패: %s" % [sid, m_idx, str(res.get("error"))])
			else:
				var b: Array = res["boundaries"]
				var last: Array = b[b.size() - 1]
				if int(last[0]) != 1 or int(last[1]) != 1:
					all_ok = false
				if int(res["blank_index"]) >= 0:
					blank_total += 1
					blanks_here += 1
				# 모든 경계는 격자 칸에 정확히 떨어져야 한다
				for frac in b:
					if (int(frac[0]) * grid_n) % int(frac[1]) != 0:
						all_ok = false
			m_idx += 1
		blank_by_song[sid] = blanks_here
	check(all_ok, "모든 곡·마디: 합=1, 경계 마지막 1, 분모가 grid_n의 약수, 빈칸 ≤1, 경계가 격자에 정렬")
	var expected_blanks := 0
	for exp in EXPECTED:
		expected_blanks += int(exp["blanks"])
		check_eq(int(blank_by_song.get(str(exp["id"]), -1)), int(exp["blanks"]), "%s 빈칸 마디 수" % str(exp["id"]))
	check_eq(blank_total, expected_blanks, "빈칸 마디 총 수 = EXPECTED 합")

	# 4. 빈칸 마디 해와 경계 (song-4)
	var s4 := db.get_song("song-4")
	var blank_expected := {4: "1/2", 5: "5/8", 7: "1/3", 10: "1/6", 12: "1/2"}
	for idx in blank_expected.keys():
		var recipe: Array = ((s4["measures"] as Array)[int(idx)] as Dictionary)["recipe"]
		var res := JudgeRules.boundaries(recipe, int(s4["grid_n"]))
		var blank_idx: int = int(res.get("blank_index", -1))
		var solved_piece: Array = (res.get("solved", []) as Array)[blank_idx]
		check_eq(pair_key(solved_piece), str(blank_expected[idx]), "song-4#%d ?의 답 = %s" % [int(idx), str(blank_expected[idx])])
	check_boundaries(db, "song-4", 4, "1/2,1", "1/2 + ? → 경계 1/2, 1")
	check_boundaries(db, "song-4", 5, "1/4,7/8,1", "1/4 + ? + 1/8 → 경계 1/4, 7/8, 1")
	check_boundaries(db, "song-4", 7, "1/3,2/3,1", "? + 1/3 + 1/3 → 경계 1/3, 2/3, 1")
	check_boundaries(db, "song-4", 10, "1/3,1/2,1", "1/3 + ? + 1/2 → 경계 1/3, 1/2, 1")
	check_boundaries(db, "song-4", 12, "1/2,2/3,1", "? + 1/6 + 1/3 → 경계 1/2, 2/3, 1")
	var any_blank_elsewhere := false
	for sid in ["song-1", "song-2", "song-3"]:
		for m in (db.get_song(sid)["measures"] as Array):
			if ((m as Dictionary)["recipe"] as Array).has(null):
				any_blank_elsewhere = true
	check(not any_blank_elsewhere, "1~3곡에는 빈칸 없음")

	# 5. 곡별 대표 경계 (level-plan 표 검증 — 1~4곡)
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

	# 5b. 챕터 도우미
	check_eq(db.chapters.size(), 3, "챕터 3개")
	check_eq(db.chapter_ids(), ["ch-1", "ch-2", "ch-3"] as Array[String], "챕터 id 순서")
	check_eq(str(db.get_chapter("ch-1").get("title", "")), "1장 · 첫 걸음", "ch-1 제목")
	check(db.get_chapter("nope").is_empty(), "없는 챕터는 빈 Dictionary")
	check_eq(db.chapter_index("ch-2"), 1, "chapter_index(ch-2) = 1")
	check_eq(db.chapter_index("nope"), -1, "chapter_index(없음) = -1")
	check_eq(db.chapter_songs("ch-1").size(), 4, "ch-1은 4곡")
	check_eq(db.chapter_songs("ch-2").size(), 4, "ch-2는 4곡")
	check_eq(db.chapter_songs("ch-3").size(), 4, "ch-3은 4곡")
	check_eq(str((db.chapter_songs("ch-2")[0] as Dictionary)["id"]), "song-5", "ch-2 첫 곡 = song-5")
	check_eq(str((db.chapter_songs("ch-3")[3] as Dictionary)["id"]), "song-12", "ch-3 마지막 곡 = song-12")
	check_eq(db.songs_of("song-1").size(), 4, "songs_of(song-1)은 ch-1 4곡")
	check_eq(db.songs_of("song-8").size(), 4, "songs_of(song-8)은 ch-2 4곡")
	check_eq(db.songs_of("nope").size(), 0, "songs_of(없는 곡)는 빈 배열")
	check_eq(db.total_measures(), 192, "전체 마디 192 (60 + 132)")
	check_eq(blank_total, 24, "전체 빈칸 마디 24 (5 + 19)")

	# 5c. 2·3장 대표 경계·빈칸 답 (새 격자 10·12·20·60 포함)
	check_boundaries(db, "song-5", 6, "1/4,3/4,1", "5곡 7마디 1/4+1/2+1/4 → 1/4,3/4,1")
	check_boundaries(db, "song-6", 3, "1/2,5/6,1", "6곡 4마디 1/2+1/3+1/6 → 1/2,5/6,1")
	check_eq(pair_key((JudgeRules.boundaries(((db.get_song("song-6")["measures"] as Array)[6] as Dictionary)["recipe"], 6)["solved"] as Array)[1]), "1/2", "6곡 7마디 ?의 답 = 1/2")
	check_boundaries(db, "song-6", 6, "1/2,1", "6곡 7마디 1/2+? → 1/2,1")
	check_boundaries(db, "song-7", 9, "1/4,7/8,1", "7곡 10마디 1/4+5/8+1/8 → 1/4,7/8,1")
	check_boundaries(db, "song-7", 13, "1/4,3/8,3/4,1", "7곡 14마디 1/4+1/8+3/8+1/4 → 1/4,3/8,3/4,1")
	check_boundaries(db, "song-7", 15, "3/8,1/2,5/8,1", "7곡 16마디 3/8+1/8+1/8+3/8 → 3/8,1/2,5/8,1")
	var s8_blank_expected := {1: "5/8", 3: "1/2", 5: "1/3", 7: "1/2", 9: "5/8", 11: "2/3", 13: "7/12"}
	for idx in s8_blank_expected.keys():
		var r8: Array = ((db.get_song("song-8")["measures"] as Array)[int(idx)] as Dictionary)["recipe"]
		var res8 := JudgeRules.boundaries(r8, 24)
		var bi8: int = int(res8.get("blank_index", -1))
		check_eq(pair_key((res8.get("solved", []) as Array)[bi8]), str(s8_blank_expected[idx]), "song-8#%d ?의 답 = %s" % [int(idx), str(s8_blank_expected[idx])])
	check_boundaries(db, "song-8", 1, "1/4,7/8,1", "8곡 2마디 1/4+?+1/8 → 1/4,7/8,1")
	check_boundaries(db, "song-8", 5, "1/3,2/3,1", "8곡 6마디 1/3+1/3+? → 1/3,2/3,1")
	check_boundaries(db, "song-8", 13, "1/4,5/6,1", "8곡 14마디 1/4+?+1/6(해 7/12) → 1/4,5/6,1")
	check_boundaries(db, "song-9", 1, "1/2,7/10,4/5,1", "9곡 2마디 1/2+1/5+1/10+1/5 → 1/2,7/10,4/5,1")
	check_boundaries(db, "song-9", 6, "1/5,2/5,7/10,1", "9곡 7마디 1/5+1/5+3/10+3/10 → 1/5,2/5,7/10,1")
	check_boundaries(db, "song-10", 0, "1/4,9/20,1/2,1", "10곡 1마디 1/4+1/5+1/20+1/2 → 1/4,9/20,1/2,1")
	check_eq(pair_key((JudgeRules.boundaries(((db.get_song("song-10")["measures"] as Array)[5] as Dictionary)["recipe"], 20)["solved"] as Array)[1]), "3/10", "10곡 6마디 ?의 답 = 3/10")
	check_boundaries(db, "song-10", 5, "1/2,4/5,1", "10곡 6마디 1/2+?+1/5 → 1/2,4/5,1")
	check_boundaries(db, "song-10", 14, "1/20,1/10,1/5,2/5,1/2,1", "10곡 15마디 → 1/20,1/10,1/5,2/5,1/2,1")
	check_boundaries(db, "song-11", 0, "1/3,7/12,3/4,1", "11곡 1마디 1/3+1/4+1/6+1/4 → 1/3,7/12,3/4,1")
	var s11_blank_expected := {6: "5/12", 9: "7/12", 13: "5/12"}
	for idx in s11_blank_expected.keys():
		var r11: Array = ((db.get_song("song-11")["measures"] as Array)[int(idx)] as Dictionary)["recipe"]
		var res11 := JudgeRules.boundaries(r11, 12)
		var bi11: int = int(res11.get("blank_index", -1))
		check_eq(pair_key((res11.get("solved", []) as Array)[bi11]), str(s11_blank_expected[idx]), "song-11#%d ?의 답 = %s" % [int(idx), str(s11_blank_expected[idx])])
	check_boundaries(db, "song-11", 6, "1/4,2/3,1", "11곡 7마디 1/4+?+1/3 → 1/4,2/3,1")
	check_boundaries(db, "song-11", 9, "1/6,3/4,1", "11곡 10마디 1/6+?+1/4 → 1/6,3/4,1")
	check_boundaries(db, "song-11", 13, "5/12,3/4,1", "11곡 14마디 ?+1/3+1/4 → 5/12,3/4,1")
	check_boundaries(db, "song-12", 12, "1/2,5/6,14/15,1", "12곡 13마디 1/2+1/3+1/10+1/15 → 1/2,5/6,14/15,1")
	var s12_blank_expected := {4: "1/2", 6: "11/20", 10: "5/12", 13: "3/10", 17: "19/30", 18: "5/12"}
	for idx in s12_blank_expected.keys():
		var r12: Array = ((db.get_song("song-12")["measures"] as Array)[int(idx)] as Dictionary)["recipe"]
		var res12 := JudgeRules.boundaries(r12, 60)
		var bi12: int = int(res12.get("blank_index", -1))
		check_eq(pair_key((res12.get("solved", []) as Array)[bi12]), str(s12_blank_expected[idx]), "song-12#%d ?의 답 = %s" % [int(idx), str(s12_blank_expected[idx])])
	check_boundaries(db, "song-12", 6, "1/4,4/5,1", "12곡 7마디 1/4+?+1/5 → 1/4,4/5,1")
	check_boundaries(db, "song-12", 13, "3/5,9/10,1", "12곡 14마디 3/5+?+1/10 → 3/5,9/10,1")
	check_boundaries(db, "song-12", 17, "1/6,4/5,1", "12곡 18마디 1/6+?+1/5 → 1/6,4/5,1")
	check_boundaries(db, "song-12", 19, "1/2,5/6,1", "12곡 20마디 1/2+1/3+1/6 → 1/2,5/6,1")

	# 6. 잘못된 곡 검증 (일부러 망가뜨린 입력)
	var base := {
		"id": "bad", "title": "나쁜 곡", "grid_n": 4, "bar_seconds": 2.5, "bpm": 96,
		"beats_per_measure": 4, "count_in_beats": 4, "teach_guide_bars": 0,
		"style": "march_c", "sample_measure": 0, "audio": "res://sounds/bad.ogg",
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
	check(not bool(ChartDB.validate_song(_with(base, "grid_n", 7)).get("ok", true)), "허용 목록에 없는 grid_n 7 거부")
	check(not bool(ChartDB.validate_song(_with(base, "bpm", 0)).get("ok", true)), "bpm 0 거부")
	check(not bool(ChartDB.validate_song(_with(base, "id", "")).get("ok", true)), "빈 id 거부")
	check(not bool(ChartDB.validate_song(_with(base, "tick_labels", [{"tick": 9, "text": "1"}])).get("ok", true)), "tick 범위 초과 거부")
	check(not bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[3, 2], [1, 4]]}])).get("ok", true)), "1보다 큰 조각 거부")
	# v2 추가 검증
	check(not bool(ChartDB.validate_song(_with(base, "bpm", 120)).get("ok", true)), "bpm 120인데 bar_seconds 2.5(정합성 위반) 거부")
	check(not bool(ChartDB.validate_song(_with(base, "bar_seconds", 1.5)).get("ok", true)), "bar_seconds 1.5(범위 미만) 거부")
	check(not bool(ChartDB.validate_song(_with(base, "bar_seconds", 3.2)).get("ok", true)), "bar_seconds 3.2(범위 초과) 거부")
	check(not bool(ChartDB.validate_song(_with(base, "count_in_beats", 0)).get("ok", true)), "count_in_beats 0 거부")
	check(not bool(ChartDB.validate_song(_with(base, "count_in_beats", 9)).get("ok", true)), "count_in_beats 9(최대 8 초과) 거부")
	check(not bool(ChartDB.validate_song(_with(base, "style", "")).get("ok", true)), "style 빈 문자열 거부")
	check(not bool(ChartDB.validate_song(_with(base, "audio", "")).get("ok", true)), "audio 빈 경로 거부")
	check(not bool(ChartDB.validate_song(_with(base, "sample_measure", -1)).get("ok", true)), "sample_measure -1 거부")
	var ok_blank := ChartDB.validate_song(_with(base, "measures", [{"recipe": [[1, 4], null, [1, 4]]}]))
	check(bool(ok_blank.get("ok", false)), "1/4 + ? + 1/4 (해 1/2)는 유효")
	check(bool(ChartDB.validate_song(_with(base, "measures", [{"recipe": [[2, 4], [2, 4]]}])).get("ok", false)), "2/4처럼 격자에 맞는 동치분수 허용")
	# 새 격자·템포 유효 사례 (Phase B 확장 대비)
	var grid10 := _with(base, "grid_n", 10)
	grid10 = _with(grid10, "measures", [{"recipe": [[1, 5], [1, 5], [1, 5], [1, 5], [1, 5]]}, {"recipe": [[1, 2], [1, 5], [1, 10], [1, 5]]}])
	check(bool(ChartDB.validate_song(grid10).get("ok", false)), "grid 10: 1/5×5, 1/2+1/5+1/10+1/5 유효")
	var grid12 := _with(base, "grid_n", 12)
	grid12 = _with(grid12, "measures", [{"recipe": [[1, 3], [1, 4], [1, 6], [1, 4]]}, {"recipe": [[1, 3], null, [1, 6]]}])
	check(bool(ChartDB.validate_song(grid12).get("ok", false)), "grid 12: 1/3+1/4+1/6+1/4, 1/3+?+1/6(해 1/2) 유효")
	var grid20 := _with(base, "grid_n", 20)
	grid20 = _with(grid20, "measures", [{"recipe": [[1, 4], [1, 5], [1, 20], [1, 2]]}])
	check(bool(ChartDB.validate_song(grid20).get("ok", false)), "grid 20: 1/4+1/5+1/20+1/2 유효")
	var grid60 := _with(base, "grid_n", 60)
	grid60 = _with(grid60, "measures", [{"recipe": [[1, 2], [1, 3], [1, 10], [1, 20], [1, 60]]}])
	check(bool(ChartDB.validate_song(grid60).get("ok", false)), "grid 60: 1/2+1/3+1/10+1/20+1/60 유효")
	var fast_bar := _with(_with(base, "bar_seconds", 2.0), "bpm", 120)
	check(bool(ChartDB.validate_song(fast_bar).get("ok", false)), "bar 2.0초·120 BPM 4박 유효")
	var waltz3 := _with(_with(_with(base, "bar_seconds", 2.4), "bpm", 75), "beats_per_measure", 3)
	waltz3 = _with(_with(waltz3, "grid_n", 6), "measures", [{"recipe": [[1, 3], [1, 3], [1, 3]]}])
	check(bool(ChartDB.validate_song(waltz3).get("ok", false)), "3박 왈츠(75 BPM·2.4초·grid 6) 유효")
	check(not bool(ChartDB.validate_song(_with(waltz3, "bar_seconds", 2.5)).get("ok", true)), "3박 75 BPM인데 bar 2.5초면 거부")

	# 7. 파일 오류 처리 (없는 파일·깨진 JSON·중복 id·챕터/requires 검증)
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
	var dup_data := {"version": 2, "bar_seconds": 2.5, "songs": [base, base]}
	f = FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(dup_data))
	f.close()
	var dup_db := ChartDB.load_from_file(tmp_path)
	check_eq(dup_db.songs.size(), 1, "중복 id는 첫 곡만 로드")
	check_eq(dup_db.errors.size(), 1, "중복 id 오류 기록")
	var good_data := {"version": 2, "bar_seconds": 2.5, "songs": [base, _with(base, "id", "bad-2")]}
	f = FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(good_data))
	f.close()
	var file_db := ChartDB.load_from_file(tmp_path)
	check_eq(file_db.songs.size(), 2, "임시 파일에서 2곡 로드")
	check(file_db.errors.is_empty(), "임시 파일 오류 없음")
	# chapters가 있으면 모든 곡이 정의된 챕터에 속해야 한다
	var ch_data := {"version": 2, "bar_seconds": 2.5, "chapters": [{"id": "ch-1", "title": "1장"}], "songs": [_with(base, "chapter", "ch-1"), _with(_with(base, "id", "bad-2"), "chapter", "ch-9")]}
	f = FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(ch_data))
	f.close()
	var ch_db := ChartDB.load_from_file(tmp_path)
	check_eq(ch_db.songs.size(), 1, "정의되지 않은 chapter의 곡은 건너뜀")
	check_eq(ch_db.errors.size(), 1, "chapter 오류 기록")
	check_eq(ch_db.chapters.size(), 1, "챕터 1개 로드")
	# requires가 앞선 곡이 아니면 거부
	var req_data := {"version": 2, "bar_seconds": 2.5, "songs": [_with(base, "id", "a"), _with(base, "id", "b"), _with(_with(base, "id", "c"), "requires", "b"), _with(_with(base, "id", "d"), "requires", "zzz")]}
	f = FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(req_data))
	f.close()
	var req_db := ChartDB.load_from_file(tmp_path)
	check_eq(req_db.songs.size(), 3, "requires가 앞선 곡이 아니거나 없는 곡은 건너뜀")
	check_eq(req_db.errors.size(), 1, "requires 오류 기록 1")
	check_eq(req_db.ids(), ["a", "b", "c"] as Array[String], "남은 곡 id 순서")
	# 첫 곡 requires 비어 있지 않으면 거부
	var first_req := {"version": 2, "bar_seconds": 2.5, "songs": [_with(base, "requires", "x")]}
	f = FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(first_req))
	f.close()
	var first_req_db := ChartDB.load_from_file(tmp_path)
	check_eq(first_req_db.songs.size(), 0, "첫 곡의 requires가 비어 있지 않으면 거부")
	check_eq(first_req_db.errors.size(), 1, "첫 곡 requires 오류 기록")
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

class_name DailyChart
extends RefCounted
# scripts/daily_chart.gd — 오늘의 박자(데일리 챌린지) 생성기 (순수 함수, 테스트 대상)
# 날짜 키("YYYY-MM-DD")를 시드로 매일 같은 5마디 악보를 만든다. 서버 없음 — 모든 기기가 같은 문제를 푼다.
# 고정: grid 24(분모 2·3·4·6·8·12), 마디 2.5초·96 BPM 4박, 5마디, Teach 없음, 반주 루프 daily_loop.ogg.
# 요일별 주제(월 기초 → 화 셋잇단 → 수 여덟 조각 → 목 혼합 → 금 빈칸 3개 → 토 도전 → 일 복습).

const GRID_N := 24
const BAR_SECONDS := 2.5
const BPM := 96.0
const BEATS := 4
const COUNT_IN := 4
const MEASURE_COUNT := 5
const LOOP_AUDIO := "res://sounds/daily_loop.ogg"
const WEEKDAY_KO: Array[String] = ["일", "월", "화", "수", "목", "금", "토"]
const THEME_NAMES: Array[String] = ["복습", "반달 기초", "셋잇단 별빛", "여덟 조각", "섞인 분모", "빈칸 도전", "도전 대행진"]

# --- 큐레이션 마디 풀 (모두 grid 24에서 합=1·약수 분모·빈칸 1개 이하 검증된 레시피) ---
const POOL_MON := [
	[[1, 2], [1, 2]],
	[[1, 2], [1, 4], [1, 4]],
	[[1, 4], [1, 4], [1, 2]],
	[[1, 4], [1, 4], [1, 4], [1, 4]],
	[[1, 4], [1, 2], [1, 4]],
]
const POOL_TUE := [
	[[1, 3], [1, 3], [1, 3]],
	[[1, 2], [1, 2]],
	[[1, 2], [1, 3], [1, 6]],
	[[1, 3], [1, 6], [1, 2]],
	[[1, 6], [1, 3], [1, 6], [1, 3]],
	[[1, 3], [1, 3], [1, 6], [1, 6]],
	[[1, 2], [1, 6], [1, 3]],
	[[1, 6], [1, 6], [1, 3], [1, 3]],
]
const POOL_WED := [
	[[1, 2], [1, 4], [1, 8], [1, 8]],
	[[1, 4], [1, 8], [1, 8], [1, 2]],
	[[1, 8], [1, 8], [1, 4], [1, 2]],
	[[1, 4], [3, 8], [3, 8]],
	[[3, 8], [1, 8], [1, 4], [1, 4]],
	[[1, 2], [3, 8], [1, 8]],
	[[1, 4], [5, 8], [1, 8]],
	[[3, 8], [3, 8], [1, 4]],
	[[1, 8], [1, 8], [3, 8], [3, 8]],
	[[1, 4], [1, 8], [3, 8], [1, 4]],
]
const POOL_THU := [
	[[1, 2], [1, 3], [1, 6]],
	[[1, 4], [1, 4], [1, 3], [1, 6]],
	[[1, 3], [1, 6], [1, 8], [1, 8], [1, 4]],
	[[1, 6], [1, 6], [1, 3], [1, 3]],
	[[3, 8], [1, 8], [1, 4], [1, 4]],
	[[1, 2], [1, 4], [1, 8], [1, 8]],
	[[1, 3], [1, 3], [1, 6], [1, 6]],
	[[1, 4], [1, 4], [1, 4], [1, 4]],
	[[1, 2], [1, 6], [1, 3]],
	[[1, 8], [1, 8], [1, 4], [1, 2]],
]
const POOL_FRI_WARMUP := [
	[[1, 2], [1, 2]],
	[[1, 2], [1, 3], [1, 6]],
	[[1, 4], [1, 4], [1, 2]],
]
const POOL_FRI_BLANKS := [
	[[1, 2], null],
	[[1, 4], null, [1, 8]],
	[null, [1, 4], [1, 4]],
	[[1, 3], null, [1, 2]],
	[[1, 6], null, [1, 3]],
	[[1, 3], [1, 3], null],
	[[1, 4], null, [1, 6]],
	[null, [1, 8], [1, 4]],
	[[1, 4], null, [1, 3]],
	[[1, 6], null, [1, 4]],
	[null, [1, 3], [1, 4]],
]
const POOL_SAT := [
	[[1, 3], [1, 6], [1, 8], [1, 8], [1, 4]],
	[[1, 8], [1, 8], [1, 8], [1, 8], [1, 4], [1, 4]],
	[[1, 4], [1, 8], [1, 8], [1, 4], [1, 4]],
	[[1, 4], [3, 8], [1, 8], [1, 4]],
	[[3, 8], [1, 8], [3, 8], [1, 8]],
	[[1, 2], [1, 8], [1, 8], [1, 8], [1, 8]],
	[[1, 6], [1, 6], [1, 6], [1, 6], [1, 3]],
	[[1, 2], [1, 6], [1, 6], [1, 6]],
	[[1, 3], [1, 4], [1, 6], [1, 4]],
	[[1, 4], [1, 4], [1, 3], [1, 6]],
]

## "YYYY-MM-DD" → 1970-01-01부터의 일 수. 잘못된 형식이면 -1.
static func day_number(date_key: String) -> int:
	var parts := date_key.split("-")
	if parts.size() != 3:
		return -1
	for p in parts:
		if p.is_empty() or not p.is_valid_int():
			return -1
	var y := int(parts[0])
	var m := int(parts[1])
	var d := int(parts[2])
	if y < 1970 or m < 1 or m > 12 or d < 1 or d > 31:
		return -1
	var unix := Time.get_unix_time_from_datetime_string("%04d-%02d-%02dT00:00:00" % [y, m, d])
	return int(floor(unix / 86400.0 + 0.0001))

## 오늘 날짜(시스템 로컬) → "YYYY-MM-DD"
static func today_key() -> String:
	var dt := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]

## 요일(0=일 … 6=토). 잘못된 날짜는 -1.
static func weekday_of(date_key: String) -> int:
	var dn := day_number(date_key)
	if dn < 0:
		return -1
	# 1970-01-01은 목요일(4)
	return (dn + 4) % 7

static func theme_for(date_key: String) -> String:
	var wd := weekday_of(date_key)
	if wd < 0:
		return ""
	return THEME_NAMES[wd]

## "12월 18일 (금)" 표시용
static func display_date(date_key: String) -> String:
	var parts := date_key.split("-")
	var wd := weekday_of(date_key)
	if parts.size() != 3 or wd < 0:
		return date_key
	return "%d월 %d일 (%s)" % [int(parts[1]), int(parts[2]), WEEKDAY_KO[wd]]

static func _shuffle_take(pool: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var idxs: Array[int] = []
	for i in range(pool.size()):
		idxs.append(i)
	for i in range(idxs.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := idxs[i]
		idxs[i] = idxs[j]
		idxs[j] = tmp
	var out: Array = []
	for k in range(mini(count, idxs.size())):
		out.append((pool[idxs[k]] as Array).duplicate(true))
	return out

static func _pool_for_weekday(wd: int) -> Array:
	match wd:
		1:
			return POOL_MON
		2:
			return POOL_TUE
		3:
			return POOL_WED
		4:
			return POOL_THU
		5:
			return POOL_FRI_WARMUP + POOL_FRI_BLANKS
		6:
			return POOL_SAT
		_:
			# 일요일 복습: 모든 풀을 합친다(빈칸 포함)
			return POOL_MON + POOL_TUE + POOL_WED + POOL_THU + POOL_FRI_WARMUP + POOL_FRI_BLANKS + POOL_SAT

## 날짜 시드로 그날의 5마디 레시피 목록을 고른다(같은 날짜 → 항상 같은 결과).
static func recipes_for(date_key: String) -> Array:
	var dn := day_number(date_key)
	if dn < 0:
		return []
	var wd := (dn + 4) % 7
	var rng := RandomNumberGenerator.new()
	rng.seed = dn * 7919 + 104729
	var picked: Array = []
	if wd == 5:
		# 금요일: 워밍업 2마디 + 빈칸 3마디
		picked.append_array(_shuffle_take(POOL_FRI_WARMUP, 2, rng))
		picked.append_array(_shuffle_take(POOL_FRI_BLANKS, MEASURE_COUNT - 2, rng))
	else:
		picked = _shuffle_take(_pool_for_weekday(wd), MEASURE_COUNT, rng)
	return picked

## 오늘의 박자 곡 Dictionary(ChartDB.validate_song 통과본 + 데일리 메타). 잘못된 날짜면 {}.
static func build(date_key: String) -> Dictionary:
	var recipes := recipes_for(date_key)
	if recipes.is_empty():
		return {}
	var wd := weekday_of(date_key)
	var theme := THEME_NAMES[wd]
	var measures: Array = []
	for r in recipes:
		measures.append({"recipe": r})
	var raw := {
		"id": "daily-%s" % date_key.replace("-", ""),
		"title": "오늘의 박자 · %s" % display_date(date_key),
		"subtitle": "요일 주제: %s" % theme,
		"concept": "매일 바뀌는 5마디 · %s" % theme,
		"chapter": "",
		"style": "daily_loop",
		"sample_measure": 0,
		"grid_n": GRID_N,
		"bar_seconds": BAR_SECONDS,
		"bpm": BPM,
		"beats_per_measure": BEATS,
		"count_in_beats": COUNT_IN,
		"tick_labels": [{"tick": 0, "text": "0"}, {"tick": GRID_N, "text": "1"}],
		"show_ticks": false,
		"teach_guide_bars": 0,
		"requires": "",
		"grid_text": "0·1만 · 24칸 · 오늘의 박자",
		"intro_line": "매일 바뀌는 5마디! 오늘의 주제는 '%s'!" % theme,
		"guide_line": "오늘의 박자에는 연습 모드가 없어요",
		"blank_hint": "?는 1에서 아는 조각을 뺀 것!",
		"audio": LOOP_AUDIO,
		"measures": measures,
	}
	var res := ChartDB.validate_song(raw, BAR_SECONDS)
	if not bool(res.get("ok", false)):
		push_warning("DailyChart: %s 곡 검증 실패: %s" % [date_key, str(res.get("errors", []))])
		return {}
	var song: Dictionary = res["song"]
	song["date_key"] = date_key
	song["theme"] = theme
	song["weekday"] = wd
	song["loop_audio"] = true
	song["custom_kind"] = "daily"
	return song

## 빈칸 개수(오늘의 박자 결과 표시용)
static func blank_count(song: Dictionary) -> int:
	var n := 0
	for m in (song.get("measures", []) as Array):
		if ((m as Dictionary).get("recipe", []) as Array).has(null):
			n += 1
	return n

## 결과 공유 문구: "분수 비트 오늘의 박자 12월 18일 (금) — ★★★ 97.4% · 빈칸 2/3 · 연속 3일"
static func share_text(date_key: String, result: Dictionary, streak: int = 0) -> String:
	var stars: int = clampi(int(result.get("stars", 0)), 0, 3)
	var star_txt := "★".repeat(stars) + "☆".repeat(3 - stars)
	var accuracy: float = float(result.get("accuracy", 0.0))
	var blanks: Array = result.get("blank_first_try", [])
	var ok := 0
	for b in blanks:
		if bool((b as Dictionary).get("first_try", false)):
			ok += 1
	var line := "분수 비트 오늘의 박자 %s — %s %.1f%%" % [display_date(date_key), star_txt, accuracy]
	if not blanks.is_empty():
		line += " · 빈칸 %d/%d" % [ok, blanks.size()]
	if streak > 0:
		line += " · 연속 %d일" % streak
	return line

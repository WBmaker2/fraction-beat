# scripts/save_game.gd — 기록·해금·마디 도감·빈칸 첫 성공·도전 기록·오늘의 박자 로컬 JSON 저장·복원 (자동 로드 SaveGame)
# 파일: user://fraction_beat_save.json — 서버·계정 없음, 기기 로컬에만 저장
# v2(2026-12-18): songs[id].challenge(도전 모드 별도 기록), daily(오늘의 박자 기록·연속 일수) 추가.
#   세이브 버전 1 파일은 읽을 때 자동으로 v2로 마이그레이션한다(기존 기록 보존).
# 선행 프로젝트 fractional-spire/scripts/save_game.gd의 검증·손상 복구 패턴을 재사용했다.
extends Node

const SAVE_PATH := "user://fraction_beat_save.json"
const SAVE_VERSION := 2
const MIN_SAVE_VERSION := 1
const MAX_STARS := 3
const MAX_COUNT := 1_000_000
const MAX_CHALLENGE_STARS := 3

var songs: Dictionary = {}
var unlocked: Array[String] = ["song-1"]
var mastered_recipes: Dictionary = {}
var blank_first_try: Dictionary = {}
var daily: Dictionary = {}
var last_save_ok: bool = true
var migrated_from_v1: bool = false
var save_path: String = SAVE_PATH
var _first_song_id_cache: String = ""

func _ready() -> void:
	load_progress()

## 첫 곡(항상 해금) id는 songs.json의 첫 곡에서 읽는다(하드코딩 제거).
func first_song_id() -> String:
	if _first_song_id_cache.is_empty():
		var db := ChartDB.load_from_file()
		_first_song_id_cache = db.first_song_id()
		if _first_song_id_cache.is_empty():
			_first_song_id_cache = "song-1"
	return _first_song_id_cache

func default_challenge_entry() -> Dictionary:
	return {
		"best_stars": 0,
		"best_accuracy": 0.0,
		"best_combo": 0,
		"full_combo": false,
		"clears": 0,
	}

func default_song_entry() -> Dictionary:
	return {
		"best_stars": 0,
		"best_accuracy": 0.0,
		"best_combo": 0,
		"full_combo": false,
		"clears": 0,
		"plays": 0,
		"best_accuracy_practice": 0.0,
		"challenge": default_challenge_entry(),
	}

func default_daily_day_entry() -> Dictionary:
	return {
		"best_stars": 0,
		"best_accuracy": 0.0,
		"cleared": false,
		"blank_first_try": 0,
		"plays": 0,
	}

func default_daily_entry() -> Dictionary:
	return {
		"best": {},
		"last_date": "",
		"streak": 0,
	}

func _reset_progress_fields() -> void:
	songs = {}
	unlocked = ["song-1"]
	mastered_recipes = {}
	blank_first_try = {}
	daily = default_daily_entry()

func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT

func _read_int(value: Variant, fallback: int, lo: int, hi: int, label: String) -> int:
	if not _is_number(value):
		push_warning("SaveGame: %s 값이 올바르지 않아 %d로 복구합니다." % [label, fallback])
		return fallback
	if typeof(value) == TYPE_FLOAT:
		var f: float = float(value)
		if is_nan(f) or is_inf(f):
			push_warning("SaveGame: %s 값이 올바르지 않아 %d로 복구합니다." % [label, fallback])
			return fallback
	return clampi(int(value), lo, hi)

func _read_float(value: Variant, fallback: float, lo: float, hi: float, label: String) -> float:
	if not _is_number(value):
		push_warning("SaveGame: %s 값이 올바르지 않아 %.1f로 복구합니다." % [label, fallback])
		return fallback
	var f: float = float(value)
	if is_nan(f) or is_inf(f):
		push_warning("SaveGame: %s 값이 올바르지 않아 %.1f로 복구합니다." % [label, fallback])
		return fallback
	return clampf(f, lo, hi)

func _read_bool(value: Variant, fallback: bool, label: String) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	if value == null:
		return fallback
	push_warning("SaveGame: %s 값이 올바르지 않아 %s로 복구합니다." % [label, str(fallback)])
	return fallback

func _sanitize_key(raw: Variant) -> String:
	if typeof(raw) != TYPE_STRING and typeof(raw) != TYPE_STRING_NAME:
		return ""
	return str(raw).strip_edges()

func _read_challenge_entry(raw: Variant, label: String) -> Dictionary:
	var out := default_challenge_entry()
	if typeof(raw) != TYPE_DICTIONARY:
		if raw != null:
			push_warning("SaveGame: %s 항목이 손상되어 기본값으로 복구합니다." % label)
		return out
	var d: Dictionary = raw
	out["best_stars"] = _read_int(d.get("best_stars", 0), 0, 0, MAX_CHALLENGE_STARS, "%s.best_stars" % label)
	out["best_accuracy"] = _read_float(d.get("best_accuracy", 0.0), 0.0, 0.0, 100.0, "%s.best_accuracy" % label)
	out["best_combo"] = _read_int(d.get("best_combo", 0), 0, 0, MAX_COUNT, "%s.best_combo" % label)
	out["full_combo"] = _read_bool(d.get("full_combo", false), false, "%s.full_combo" % label)
	out["clears"] = _read_int(d.get("clears", 0), 0, 0, MAX_COUNT, "%s.clears" % label)
	return out

func _read_song_entry(raw: Variant, label: String) -> Dictionary:
	var out := default_song_entry()
	if typeof(raw) != TYPE_DICTIONARY:
		if raw != null:
			push_warning("SaveGame: %s 항목이 손상되어 기본값으로 복구합니다." % label)
		return out
	var d: Dictionary = raw
	out["best_stars"] = _read_int(d.get("best_stars", 0), 0, 0, MAX_STARS, "%s.best_stars" % label)
	out["best_accuracy"] = _read_float(d.get("best_accuracy", 0.0), 0.0, 0.0, 100.0, "%s.best_accuracy" % label)
	out["best_combo"] = _read_int(d.get("best_combo", 0), 0, 0, MAX_COUNT, "%s.best_combo" % label)
	out["full_combo"] = _read_bool(d.get("full_combo", false), false, "%s.full_combo" % label)
	out["clears"] = _read_int(d.get("clears", 0), 0, 0, MAX_COUNT, "%s.clears" % label)
	out["plays"] = _read_int(d.get("plays", 0), 0, 0, MAX_COUNT, "%s.plays" % label)
	out["best_accuracy_practice"] = _read_float(d.get("best_accuracy_practice", 0.0), 0.0, 0.0, 100.0, "%s.best_accuracy_practice" % label)
	out["challenge"] = _read_challenge_entry(d.get("challenge", null), "%s.challenge" % label)
	return out

func _read_daily_entry(raw: Variant) -> Dictionary:
	var out := default_daily_entry()
	if typeof(raw) != TYPE_DICTIONARY:
		if raw != null:
			push_warning("SaveGame: daily 항목이 손상되어 기본값으로 복구합니다.")
		return out
	var d: Dictionary = raw
	var raw_best: Variant = d.get("best", {})
	if typeof(raw_best) == TYPE_DICTIONARY:
		for raw_key in (raw_best as Dictionary).keys():
			var key := _sanitize_key(raw_key)
			if key.is_empty():
				continue
			var v: Variant = (raw_best as Dictionary)[raw_key]
			if typeof(v) != TYPE_DICTIONARY:
				push_warning("SaveGame: daily.best.%s 항목이 손상되어 건너뜁니다." % key)
				continue
			var e: Dictionary = v
			out["best"][key] = {
				"best_stars": _read_int(e.get("best_stars", 0), 0, 0, MAX_STARS, "daily.best.%s.best_stars" % key),
				"best_accuracy": _read_float(e.get("best_accuracy", 0.0), 0.0, 0.0, 100.0, "daily.best.%s.best_accuracy" % key),
				"cleared": _read_bool(e.get("cleared", false), false, "daily.best.%s.cleared" % key),
				"blank_first_try": _read_int(e.get("blank_first_try", 0), 0, 0, MAX_COUNT, "daily.best.%s.blank_first_try" % key),
				"plays": _read_int(e.get("plays", 0), 0, 0, MAX_COUNT, "daily.best.%s.plays" % key),
			}
	else:
		push_warning("SaveGame: daily.best 항목이 손상되어 빈 기록으로 복구합니다.")
	var last_v: Variant = d.get("last_date", "")
	if typeof(last_v) == TYPE_STRING or typeof(last_v) == TYPE_STRING_NAME:
		out["last_date"] = _sanitize_key(last_v)
	elif last_v != null:
		push_warning("SaveGame: daily.last_date 값이 손상되어 빈 문자열로 복구합니다.")
	out["streak"] = _read_int(d.get("streak", 0), 0, 0, MAX_COUNT, "daily.streak")
	return out

func load_progress(path: String = "") -> bool:
	var target: String = save_path if path.is_empty() else path
	_reset_progress_fields()
	if not FileAccess.file_exists(target):
		return false
	var file := FileAccess.open(target, FileAccess.READ)
	if file == null:
		push_warning("SaveGame: 세이브 파일을 열 수 없습니다 (오류 %d). 기본값으로 시작합니다." % FileAccess.get_open_error())
		return false
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		push_warning("SaveGame: 세이브 파일이 손상되었습니다 (%s, %d행). 기본값으로 복구합니다." % [json.get_error_message(), json.get_error_line()])
		return false
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveGame: 세이브 파일이 손상되었습니다 (최상위가 객체가 아님). 기본값으로 복구합니다.")
		return false
	var data: Dictionary = parsed
	var raw_version: Variant = data.get("version", SAVE_VERSION)
	if not _is_number(raw_version) or int(raw_version) < MIN_SAVE_VERSION or int(raw_version) > SAVE_VERSION:
		push_warning("SaveGame: 지원하지 않는 세이브 버전 '%s'입니다. 기본값으로 복구합니다." % str(raw_version))
		return false
	migrated_from_v1 = int(raw_version) < SAVE_VERSION

	var raw_songs: Variant = data.get("songs", {})
	if typeof(raw_songs) == TYPE_DICTIONARY:
		for raw_key in (raw_songs as Dictionary).keys():
			var sid := _sanitize_key(raw_key)
			if sid.is_empty():
				push_warning("SaveGame: songs의 잘못된 곡 키를 건너뜁니다.")
				continue
			songs[sid] = _read_song_entry((raw_songs as Dictionary)[raw_key], "songs.%s" % sid)
	else:
		push_warning("SaveGame: songs 항목이 손상되어 기본값으로 복구합니다.")

	var raw_unlocked: Variant = data.get("unlocked", ["song-1"])
	unlocked = ["song-1"]
	if typeof(raw_unlocked) == TYPE_ARRAY:
		for item in (raw_unlocked as Array):
			var sid := _sanitize_key(item)
			if not sid.is_empty() and not unlocked.has(sid):
				unlocked.append(sid)
	else:
		push_warning("SaveGame: unlocked 항목이 손상되어 기본 해금으로 복구합니다.")

	var raw_mastered: Variant = data.get("mastered_recipes", {})
	if typeof(raw_mastered) == TYPE_DICTIONARY:
		for raw_key in (raw_mastered as Dictionary).keys():
			var key := _sanitize_key(raw_key)
			var entry_v: Variant = (raw_mastered as Dictionary)[raw_key]
			if key.is_empty() or typeof(entry_v) != TYPE_DICTIONARY:
				push_warning("SaveGame: mastered_recipes의 잘못된 항목을 건너뜁니다.")
				continue
			var e: Dictionary = entry_v
			var recipe_v: Variant = e.get("recipe", "")
			if typeof(recipe_v) != TYPE_STRING:
				push_warning("SaveGame: mastered_recipes.%s.recipe 값이 손상되어 항목을 건너뜁니다." % key)
				continue
			mastered_recipes[key] = {
				"recipe": str(recipe_v),
				"perfect_measure": _read_bool(e.get("perfect_measure", false), false, "mastered_recipes.%s.perfect_measure" % key),
			}
	else:
		push_warning("SaveGame: mastered_recipes 항목이 손상되어 빈 도감으로 복구합니다.")

	var raw_blank: Variant = data.get("blank_first_try", {})
	if typeof(raw_blank) == TYPE_DICTIONARY:
		for raw_key in (raw_blank as Dictionary).keys():
			var key := _sanitize_key(raw_key)
			var v: Variant = (raw_blank as Dictionary)[raw_key]
			if key.is_empty():
				continue
			if typeof(v) == TYPE_BOOL:
				blank_first_try[key] = bool(v)
			else:
				push_warning("SaveGame: blank_first_try.%s 값을 건너뜁니다." % key)
	else:
		push_warning("SaveGame: blank_first_try 항목이 손상되어 빈 기록으로 복구합니다.")

	daily = _read_daily_entry(data.get("daily", null))
	if migrated_from_v1:
		push_warning("SaveGame: 세이브 v1을 v2로 마이그레이션했습니다(기존 기록 보존).")
		save_progress(target)
	return true

func save_progress(path: String = "") -> bool:
	var target: String = save_path if path.is_empty() else path
	var data := {
		"version": SAVE_VERSION,
		"songs": songs,
		"unlocked": unlocked,
		"mastered_recipes": mastered_recipes,
		"blank_first_try": blank_first_try,
		"daily": daily,
	}
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		last_save_ok = false
		push_warning("SaveGame: 세이브 파일을 저장할 수 없습니다 (오류 %d)." % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data, "\t") + "\n")
	file.close()
	last_save_ok = true
	return true

func reset_progress(save_now: bool = true) -> void:
	_reset_progress_fields()
	if save_now:
		save_progress()

# --- 조회 ---

func get_song(song_id: String) -> Dictionary:
	var v: Variant = songs.get(song_id, null)
	if typeof(v) == TYPE_DICTIONARY:
		var out := default_song_entry()
		out.merge((v as Dictionary).duplicate(true), true)
		return out
	return default_song_entry()

func is_unlocked(song_id: String) -> bool:
	var sid := song_id.strip_edges()
	if sid == first_song_id():
		return true
	return unlocked.has(sid)

func unlock(song_id: String) -> bool:
	var clean := song_id.strip_edges()
	if clean.is_empty() or unlocked.has(clean):
		return false
	unlocked.append(clean)
	return true

func mastered_key(song_id: String, measure_index: int) -> String:
	return "%s#%d" % [song_id, measure_index]

func is_mastered(song_id: String, measure_index: int) -> bool:
	return mastered_recipes.has(mastered_key(song_id, measure_index))

func get_mastered(song_id: String, measure_index: int) -> Dictionary:
	var v: Variant = mastered_recipes.get(mastered_key(song_id, measure_index), null)
	if typeof(v) == TYPE_DICTIONARY:
		return (v as Dictionary).duplicate(true)
	return {}

func mastered_count() -> int:
	return mastered_recipes.size()

func is_perfect_measure_mastered(song_id: String, measure_index: int) -> bool:
	return bool(get_mastered(song_id, measure_index).get("perfect_measure", false))

func get_blank_first_try(song_id: String, measure_index: int) -> Variant:
	var key := mastered_key(song_id, measure_index)
	if blank_first_try.has(key):
		return bool(blank_first_try[key])
	return null

# --- 기록 ---

## 일반 모드에서 "한 마디 완성"한 마디를 도감에 등록한다. 새로 등록되면 true.
func register_mastered_recipe(song_id: String, measure_index: int, recipe_text: String, perfect_measure: bool) -> bool:
	var key := mastered_key(song_id, measure_index)
	if mastered_recipes.has(key):
		if perfect_measure and not bool((mastered_recipes[key] as Dictionary).get("perfect_measure", false)):
			(mastered_recipes[key] as Dictionary)["perfect_measure"] = true
			return false
		return false
	mastered_recipes[key] = {"recipe": recipe_text, "perfect_measure": perfect_measure}
	return true

## 도전 모드 개방 여부: 그 곡을 일반 모드에서 별 1개 이상으로 클리어했는가.
func is_challenge_unlocked(song_id: String) -> bool:
	return int(get_song(song_id).get("best_stars", 0)) >= 1

## 곡별 도전 모드 기록(사본)을 돌려준다.
func get_challenge(song_id: String) -> Dictionary:
	var v: Variant = get_song(song_id).get("challenge", null)
	if typeof(v) == TYPE_DICTIONARY:
		return (v as Dictionary).duplicate(true)
	return default_challenge_entry()

## "YYYY-MM-DD" → 1970-01-01부터의 일 수. 형식이 잘못되면 -1.
static func date_key_to_day_number(date_key: String) -> int:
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

## 오늘의 박자: 그 날짜의 최고 기록(사본). 없으면 빈 Dictionary.
func daily_best(date_key: String) -> Dictionary:
	var best: Dictionary = daily.get("best", {})
	var v: Variant = best.get(date_key, null)
	if typeof(v) == TYPE_DICTIONARY:
		return (v as Dictionary).duplicate(true)
	return {}

## 오늘의 박자 기록. 날짜별 최고 기록(별·정확도·빈칸 성공)과 연속 일수를 갱신한다.
## summary = {"accuracy": float, "stars": int, "blank_first_try": int}
## 일반 모드 별·해금·도감·빈칸 첫 기록과는 완전히 분리된다.
func record_daily(date_key: String, summary: Dictionary) -> Dictionary:
	var key := date_key.strip_edges()
	var out := {"new_best": false, "streak": int(daily.get("streak", 0)), "saved": false}
	if key.is_empty() or date_key_to_day_number(key) < 0:
		return out
	var accuracy: float = clampf(float(summary.get("accuracy", 0.0)), 0.0, 100.0)
	var stars: int = clampi(int(summary.get("stars", 0)), 0, MAX_STARS)
	var blank: int = maxi(0, int(summary.get("blank_first_try", 0)))
	var best: Dictionary = daily.get("best", {})
	var prev: Dictionary = default_daily_day_entry()
	if typeof(best.get(key, null)) == TYPE_DICTIONARY:
		prev = (best[key] as Dictionary).duplicate(true)
	var cur := prev.duplicate(true)
	cur["plays"] = int(prev.get("plays", 0)) + 1
	cur["best_stars"] = maxi(int(prev.get("best_stars", 0)), stars)
	cur["best_accuracy"] = maxf(float(prev.get("best_accuracy", 0.0)), accuracy)
	cur["cleared"] = bool(prev.get("cleared", false)) or stars >= 1
	cur["blank_first_try"] = maxi(int(prev.get("blank_first_try", 0)), blank)
	out["new_best"] = accuracy > float(prev.get("best_accuracy", 0.0)) or stars > int(prev.get("best_stars", 0)) or blank > int(prev.get("blank_first_try", 0))
	best[key] = cur
	daily["best"] = best
	# 연속 일수: 오늘 날짜가 마지막 기록일보다 뒤일 때만 갱신한다.
	var last_date: String = str(daily.get("last_date", ""))
	if last_date.is_empty() or key > last_date:
		var day_num := date_key_to_day_number(key)
		var last_num := date_key_to_day_number(last_date)
		if not last_date.is_empty() and last_num >= 0 and day_num - last_num == 1:
			daily["streak"] = int(daily.get("streak", 0)) + 1
		else:
			daily["streak"] = 1
		daily["last_date"] = key
	out["streak"] = int(daily.get("streak", 0))
	out["saved"] = save_progress()
	return out

## today_key 기준으로 표시할 연속 일수(오늘 또는 어제까지 이어졌을 때만 인정).
func current_streak(today_key: String) -> int:
	var last_date := str(daily.get("last_date", ""))
	if last_date.is_empty():
		return 0
	var t := date_key_to_day_number(today_key)
	var l := date_key_to_day_number(last_date)
	if t < 0 or l < 0:
		return 0
	var diff := t - l
	if diff == 0 or diff == 1:
		return int(daily.get("streak", 0))
	return 0

func daily_total_days() -> int:
	return (daily.get("best", {}) as Dictionary).size()

## 곡 결과를 기록한다.
## summary = {
##   "practice": bool, "mode": "normal"|"practice"|"challenge" (선택),
##   "accuracy": float, "stars": int, "max_combo": int, "full_combo": bool,
##   "mastered": [{"index": int, "recipe": String, "perfect_measure": bool}, ...],
##   "blank_first_try": [{"index": int, "first_try": bool}, ...]
## }
## 연습 모드(practice=true)는 별·해금·도감·빈칸 첫 성공·최고 기록에 반영하지 않는다.
## 도전 모드(mode="challenge")는 songs[id].challenge에 별도 기록만 남기고 일반 별·해금·도감을 건드리지 않는다.
func record_result(song_id: String, summary: Dictionary, next_song_id: String = "") -> Dictionary:
	var sid := song_id.strip_edges()
	var mode: String = str(summary.get("mode", ""))
	if mode.is_empty():
		if bool(summary.get("practice", false)):
			mode = "practice"
		elif bool(summary.get("challenge", false)):
			mode = "challenge"
		else:
			mode = "normal"
	if mode != "practice" and mode != "challenge":
		mode = "normal"
	var out := {
		"practice": mode == "practice",
		"challenge": mode == "challenge",
		"mode": mode,
		"new_unlock": "",
		"new_best_stars": false,
		"new_best_accuracy": false,
		"new_recipes": 0,
		"saved": false,
	}
	if sid.is_empty():
		return out
	var entry: Dictionary = get_song(sid)
	entry["plays"] = int(entry.get("plays", 0)) + 1
	var accuracy: float = clampf(float(summary.get("accuracy", 0.0)), 0.0, 100.0)
	if mode == "practice":
		entry["best_accuracy_practice"] = maxf(float(entry.get("best_accuracy_practice", 0.0)), accuracy)
		songs[sid] = entry
		out["saved"] = save_progress()
		return out
	if mode == "challenge":
		var ch: Dictionary = entry.get("challenge", default_challenge_entry())
		var c_stars: int = clampi(int(summary.get("stars", 0)), 0, MAX_CHALLENGE_STARS)
		var c_combo: int = maxi(0, int(summary.get("max_combo", 0)))
		if c_stars > int(ch.get("best_stars", 0)):
			ch["best_stars"] = c_stars
			out["new_best_stars"] = true
		if accuracy > float(ch.get("best_accuracy", 0.0)):
			ch["best_accuracy"] = accuracy
			out["new_best_accuracy"] = true
		ch["best_combo"] = maxi(int(ch.get("best_combo", 0)), c_combo)
		if bool(summary.get("full_combo", false)):
			ch["full_combo"] = true
		if c_stars >= 1:
			ch["clears"] = int(ch.get("clears", 0)) + 1
		entry["challenge"] = ch
		songs[sid] = entry
		out["saved"] = save_progress()
		return out

	var stars: int = clampi(int(summary.get("stars", 0)), 0, MAX_STARS)
	var combo: int = maxi(0, int(summary.get("max_combo", 0)))
	if stars > int(entry.get("best_stars", 0)):
		entry["best_stars"] = stars
		out["new_best_stars"] = true
	if accuracy > float(entry.get("best_accuracy", 0.0)):
		entry["best_accuracy"] = accuracy
		out["new_best_accuracy"] = true
	entry["best_combo"] = maxi(int(entry.get("best_combo", 0)), combo)
	if bool(summary.get("full_combo", false)):
		entry["full_combo"] = true
	if stars >= 1:
		entry["clears"] = int(entry.get("clears", 0)) + 1
		var next_id := next_song_id.strip_edges()
		if not next_id.is_empty() and unlock(next_id):
			out["new_unlock"] = next_id
	songs[sid] = entry

	var mastered_list: Variant = summary.get("mastered", [])
	if typeof(mastered_list) == TYPE_ARRAY:
		for raw in (mastered_list as Array):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var m: Dictionary = raw
			var idx: int = int(m.get("index", -1))
			if idx < 0:
				continue
			if register_mastered_recipe(sid, idx, str(m.get("recipe", "")), bool(m.get("perfect_measure", false))):
				out["new_recipes"] = int(out["new_recipes"]) + 1

	var blank_list: Variant = summary.get("blank_first_try", [])
	if typeof(blank_list) == TYPE_ARRAY:
		for raw in (blank_list as Array):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var b: Dictionary = raw
			var idx: int = int(b.get("index", -1))
			if idx < 0:
				continue
			var key := mastered_key(sid, idx)
			# 빈칸 마디의 첫 도전 결과만 기록한다 (이후 시도는 덮어쓰지 않음)
			if not blank_first_try.has(key):
				blank_first_try[key] = bool(b.get("first_try", false))

	out["saved"] = save_progress()
	return out

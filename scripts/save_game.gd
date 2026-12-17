# scripts/save_game.gd — 기록·해금·마디 도감·빈칸 첫 성공 로컬 JSON 저장·복원 (자동 로드 SaveGame)
# 파일: user://fraction_beat_save.json — 서버·계정 없음, 기기 로컬에만 저장
# 선행 프로젝트 fractional-spire/scripts/save_game.gd의 검증·손상 복구 패턴을 재사용했다.
extends Node

const SAVE_PATH := "user://fraction_beat_save.json"
const SAVE_VERSION := 1
const MAX_STARS := 3
const MAX_COUNT := 1_000_000

var songs: Dictionary = {}
var unlocked: Array[String] = ["song-1"]
var mastered_recipes: Dictionary = {}
var blank_first_try: Dictionary = {}
var last_save_ok: bool = true
var save_path: String = SAVE_PATH

func _ready() -> void:
	load_progress()

func default_song_entry() -> Dictionary:
	return {
		"best_stars": 0,
		"best_accuracy": 0.0,
		"best_combo": 0,
		"full_combo": false,
		"clears": 0,
		"plays": 0,
		"best_accuracy_practice": 0.0,
	}

func _reset_progress_fields() -> void:
	songs = {}
	unlocked = ["song-1"]
	mastered_recipes = {}
	blank_first_try = {}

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
	if not _is_number(raw_version) or int(raw_version) != SAVE_VERSION:
		push_warning("SaveGame: 지원하지 않는 세이브 버전 '%s'입니다. 기본값으로 복구합니다." % str(raw_version))
		return false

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
	return true

func save_progress(path: String = "") -> bool:
	var target: String = save_path if path.is_empty() else path
	var data := {
		"version": SAVE_VERSION,
		"songs": songs,
		"unlocked": unlocked,
		"mastered_recipes": mastered_recipes,
		"blank_first_try": blank_first_try,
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
	if song_id == "song-1":
		return true
	return unlocked.has(song_id)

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

## 곡 결과를 기록한다.
## summary = {
##   "practice": bool, "accuracy": float, "stars": int, "max_combo": int, "full_combo": bool,
##   "mastered": [{"index": int, "recipe": String, "perfect_measure": bool}, ...],
##   "blank_first_try": [{"index": int, "first_try": bool}, ...]
## }
## 연습 모드(practice=true)는 별·해금·도감·빈칸 첫 성공·최고 기록에 반영하지 않는다.
func record_result(song_id: String, summary: Dictionary, next_song_id: String = "") -> Dictionary:
	var sid := song_id.strip_edges()
	var out := {
		"practice": bool(summary.get("practice", false)),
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
	if out["practice"]:
		entry["best_accuracy_practice"] = maxf(float(entry.get("best_accuracy_practice", 0.0)), accuracy)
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

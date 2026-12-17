# scripts/chart_db.gd — songs.json 로더·검증기 (class_name ChartDB)
# 4곡 악보(레시피·빈칸 ?·격자·눈금 라벨)를 읽고, 합=1·분모가 grid_n의 약수·? 1개 이하·
# 빈칸의 해가 양수이고 격자에 맞는지 검증한다. 불량 곡은 push_warning 후 건너뛴다.
class_name ChartDB
extends RefCounted

const DEFAULT_PATH := "res://data/songs.json"
const MIN_PIECES := 1
const MAX_PIECES := 8

var version: int = 1
var bar_seconds: float = 2.5
var songs: Array[Dictionary] = []
var errors: Array[String] = []

static func load_from_file(path: String = DEFAULT_PATH) -> ChartDB:
	var db := ChartDB.new()
	db._load_file(path)
	return db

func _load_file(path: String) -> void:
	errors = []
	songs = []
	if not FileAccess.file_exists(path):
		_record_error("파일이 없습니다: %s" % path)
		return
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		_record_error("JSON 구문 오류 (%s, %d행)" % [json.get_error_message(), json.get_error_line()])
		return
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		_record_error("최상위가 객체가 아닙니다")
		return
	var data: Dictionary = parsed
	version = int(data.get("version", 1))
	bar_seconds = float(data.get("bar_seconds", 2.5))
	var raw_songs: Variant = data.get("songs", [])
	if typeof(raw_songs) != TYPE_ARRAY:
		_record_error("songs 항목이 배열이 아닙니다")
		return
	var seen_ids: Dictionary = {}
	for raw in (raw_songs as Array):
		if typeof(raw) != TYPE_DICTIONARY:
			_record_error("곡 항목이 객체가 아닙니다")
			continue
		var result := validate_song(raw as Dictionary, bar_seconds)
		if not bool(result.get("ok", false)):
			for e in (result.get("errors", []) as Array):
				_record_error("%s: %s" % [str((raw as Dictionary).get("id", "?")), str(e)])
			continue
		var song: Dictionary = result["song"]
		var sid: String = str(song["id"])
		if seen_ids.has(sid):
			_record_error("%s: 곡 id가 중복됩니다" % sid)
			continue
		seen_ids[sid] = true
		songs.append(song)

func _record_error(message: String) -> void:
	errors.append(message)
	push_warning("ChartDB: " + message)

# --- 검증 ---

## 원시 곡 Dictionary를 검증하고 정규화된 곡 Dictionary를 돌려준다.
## 반환: {"ok": bool, "errors": Array[String], "song": Dictionary}
static func validate_song(raw: Dictionary, bar_default: float = 2.5) -> Dictionary:
	var errs: Array[String] = []
	var song_id: String = str(raw.get("id", "")).strip_edges()
	if song_id.is_empty():
		errs.append("id가 비어 있습니다")
	var title: String = str(raw.get("title", "")).strip_edges()
	if title.is_empty():
		errs.append("title이 비어 있습니다")

	var grid_n: int = _as_int(raw.get("grid_n", 0), 0)
	if grid_n < 2:
		errs.append("grid_n은 2 이상이어야 합니다 (현재 %d)" % grid_n)

	var bar: float = _as_float(raw.get("bar_seconds", bar_default), -1.0)
	if bar <= 0.0:
		errs.append("bar_seconds는 양수여야 합니다")

	var bpm: float = _as_float(raw.get("bpm", 0.0), 0.0)
	if bpm <= 0.0:
		errs.append("bpm은 양수여야 합니다")

	var beats_per_measure: int = _as_int(raw.get("beats_per_measure", 4), 0)
	if beats_per_measure < 1:
		errs.append("beats_per_measure는 1 이상이어야 합니다")

	var count_in_beats: int = _as_int(raw.get("count_in_beats", 4), 0)
	if count_in_beats < 0:
		errs.append("count_in_beats는 0 이상이어야 합니다")

	var teach_guide_bars: int = _as_int(raw.get("teach_guide_bars", 0), 0)
	if teach_guide_bars < 0:
		errs.append("teach_guide_bars는 0 이상이어야 합니다")

	var show_ticks: bool = bool(raw.get("show_ticks", true))
	var tick_labels: Array = []
	var raw_labels: Variant = raw.get("tick_labels", [])
	if typeof(raw_labels) != TYPE_ARRAY:
		errs.append("tick_labels가 배열이 아닙니다")
	else:
		var seen_ticks: Dictionary = {}
		for item in (raw_labels as Array):
			if typeof(item) != TYPE_DICTIONARY:
				errs.append("tick_labels 항목이 객체가 아닙니다")
				continue
			var d: Dictionary = item
			var tick: int = _as_int(d.get("tick", -1), -1)
			var label_text: String = str(d.get("text", "")).strip_edges()
			if tick < 0 or tick > grid_n:
				errs.append("tick_labels의 tick %d가 0..%d 범위를 벗어났습니다" % [tick, grid_n])
				continue
			if label_text.is_empty():
				errs.append("tick_labels의 text가 비어 있습니다 (tick %d)" % tick)
				continue
			if seen_ticks.has(tick):
				errs.append("tick_labels의 tick %d가 중복됩니다" % tick)
				continue
			seen_ticks[tick] = true
			tick_labels.append({"tick": tick, "text": label_text})
		tick_labels.sort_custom(func(a, b): return int(a["tick"]) < int(b["tick"]))

	var measures: Array = []
	var raw_measures: Variant = raw.get("measures", [])
	if typeof(raw_measures) != TYPE_ARRAY or (raw_measures as Array).is_empty():
		errs.append("measures가 비어 있습니다")
	else:
		var m_idx := 0
		for raw_measure in (raw_measures as Array):
			var m_errs: Array[String] = []
			var normalized := _validate_measure(raw_measure, grid_n, m_idx, m_errs)
			if not m_errs.is_empty():
				for e in m_errs:
					errs.append("measure[%d]: %s" % [m_idx, e])
			measures.append(normalized)
			m_idx += 1

	if not errs.is_empty():
		return {"ok": false, "errors": errs, "song": {}}

	var song := {
		"id": song_id,
		"title": title,
		"subtitle": str(raw.get("subtitle", "")),
		"concept": str(raw.get("concept", "")),
		"grid_n": grid_n,
		"bar_seconds": bar,
		"bpm": bpm,
		"beats_per_measure": beats_per_measure,
		"count_in_beats": count_in_beats,
		"tick_labels": tick_labels,
		"show_ticks": show_ticks,
		"teach_guide_bars": mini(teach_guide_bars, measures.size()),
		"requires": str(raw.get("requires", "")),
		"grid_text": str(raw.get("grid_text", "")),
		"intro_line": str(raw.get("intro_line", "")),
		"guide_line": str(raw.get("guide_line", "")),
		"blank_hint": str(raw.get("blank_hint", "?는 1에서 아는 조각을 뺀 것!")),
		"audio": str(raw.get("audio", "")),
		"measures": measures,
	}
	return {"ok": true, "errors": [], "song": song}

static func _validate_measure(raw_measure: Variant, grid_n: int, measure_index: int, errs: Array[String]) -> Dictionary:
	if typeof(raw_measure) != TYPE_DICTIONARY:
		errs.append("마디 항목이 객체가 아닙니다")
		return {"recipe": []}
	var d: Dictionary = raw_measure
	var raw_recipe: Variant = d.get("recipe", null)
	if typeof(raw_recipe) != TYPE_ARRAY:
		errs.append("recipe가 배열이 아닙니다")
		return {"recipe": []}
	var recipe_raw: Array = raw_recipe
	if recipe_raw.size() < MIN_PIECES or recipe_raw.size() > MAX_PIECES:
		errs.append("조각 수가 %d~%d 범위를 벗어났습니다 (%d개)" % [MIN_PIECES, MAX_PIECES, recipe_raw.size()])
		return {"recipe": []}
	var blank_count := 0
	var recipe: Array = []
	var known_sum := Frac.zero()
	for entry in recipe_raw:
		if entry == null:
			blank_count += 1
			recipe.append(null)
			continue
		if typeof(entry) != TYPE_ARRAY or (entry as Array).size() != 2:
			errs.append("조각은 [분자, 분모] 두 정수여야 합니다")
			continue
		var pair: Array = entry
		if not _is_int_like(pair[0]) or not _is_int_like(pair[1]):
			errs.append("분자·분모는 정수여야 합니다")
			continue
		var num: int = int(pair[0])
		var den: int = int(pair[1])
		if num <= 0:
			errs.append("분자는 양수여야 합니다 (%d/%d)" % [num, den])
			continue
		if den < 1:
			errs.append("분모는 1 이상이어야 합니다 (%d/%d)" % [num, den])
			continue
		var simplified := Frac.simplify(num, den)
		var sn: int = int(simplified["num"])
		var sd: int = int(simplified["den"])
		if sn > sd:
			errs.append("조각은 1 이하여야 합니다 (%d/%d)" % [num, den])
			continue
		if grid_n % den != 0:
			errs.append("분모 %d가 격자 %d의 약수가 아닙니다" % [den, grid_n])
			continue
		if grid_n % sd != 0:
			errs.append("약분한 분모 %d가 격자 %d의 약수가 아닙니다" % [sd, grid_n])
			continue
		recipe.append([num, den])
		known_sum = Frac.add_f(known_sum, simplified)
	if blank_count > 1:
		errs.append("빈칸 ?은 한 마디에 최대 1개입니다 (%d개)" % blank_count)
	if blank_count == recipe_raw.size():
		errs.append("모든 조각이 빈칸일 수 없습니다")
	if not errs.is_empty():
		return {"recipe": recipe}
	if blank_count == 0:
		if not Frac.eq_f(known_sum, Frac.one()):
			errs.append("레시피 합이 1이 아닙니다 (%s)" % Frac.text_f(known_sum, true))
	else:
		if Frac.cmp_f(known_sum, Frac.one()) >= 0:
			errs.append("빈칸을 남기려면 알려진 조각 합이 1보다 작아야 합니다 (%s)" % Frac.text_f(known_sum, true))
		else:
			var missing := Frac.sub_f(Frac.one(), known_sum)
			var m_num: int = int(missing["num"])
			var m_den: int = int(missing["den"])
			if m_num <= 0:
				errs.append("빈칸의 해가 양수가 아닙니다")
			elif grid_n % m_den != 0:
				errs.append("빈칸의 해 %d/%d의 분모가 격자 %d의 약수가 아닙니다" % [m_num, m_den, grid_n])
	return {"recipe": recipe}

static func _is_int_like(v: Variant) -> bool:
	if typeof(v) == TYPE_INT:
		return true
	if typeof(v) == TYPE_FLOAT:
		var f: float = float(v)
		return not (is_nan(f) or is_inf(f)) and absf(f - round(f)) < 0.0001
	return false

static func _as_int(v: Variant, fallback: int) -> int:
	if _is_int_like(v):
		return int(v)
	return fallback

static func _as_float(v: Variant, fallback: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		var f: float = float(v)
		if not (is_nan(f) or is_inf(f)):
			return f
	return fallback

# --- 조회 ---

func get_song(song_id: String) -> Dictionary:
	for song in songs:
		if str(song["id"]) == song_id:
			return song
	return {}

func has_song(song_id: String) -> bool:
	return not get_song(song_id).is_empty()

func get_index(song_id: String) -> int:
	for i in range(songs.size()):
		if str(songs[i]["id"]) == song_id:
			return i
	return -1

func ids() -> Array[String]:
	var out: Array[String] = []
	for song in songs:
		out.append(str(song["id"]))
	return out

func next_song_id(song_id: String) -> String:
	var idx := get_index(song_id)
	if idx >= 0 and idx + 1 < songs.size():
		return str(songs[idx + 1]["id"])
	return ""

func prev_song_id(song_id: String) -> String:
	var idx := get_index(song_id)
	if idx > 0:
		return str(songs[idx - 1]["id"])
	return ""

func total_measures() -> int:
	var total := 0
	for song in songs:
		total += (song["measures"] as Array).size()
	return total

# --- 표시 도우미 ---

## 조각 하나를 문자열로: null → "?", [n,d] → "n/d" (정수는 "1")
static func piece_text(entry: Variant) -> String:
	if entry == null:
		return "?"
	if typeof(entry) == TYPE_ARRAY and (entry as Array).size() == 2:
		return Frac.label(int(entry[0]), int(entry[1]))
	if typeof(entry) == TYPE_DICTIONARY:
		return Frac.label(int(entry.get("num", 0)), int(entry.get("den", 1)))
	return "?"

## 레시피 문자열: "1/2+1/4+1/4=1" (빈칸은 기본 "?", use_solution=true면 solved 조각으로 채움)
static func recipe_text(recipe: Array, use_solution: bool = false, solved: Array = []) -> String:
	var parts: Array[String] = []
	for i in range(recipe.size()):
		var entry: Variant = recipe[i]
		if entry == null and use_solution and i < solved.size():
			parts.append(piece_text(solved[i]))
		else:
			parts.append(piece_text(entry))
	return "+".join(parts) + "=1"

## 화면용 띄어 쓴 레시피: "1/2 + 1/4 + 1/4 = 1"
static func recipe_spaced_text(recipe: Array, use_solution: bool = false, solved: Array = []) -> String:
	var parts: Array[String] = []
	for i in range(recipe.size()):
		var entry: Variant = recipe[i]
		if entry == null and use_solution and i < solved.size():
			parts.append(piece_text(solved[i]))
		else:
			parts.append(piece_text(entry))
	return " + ".join(parts) + " = 1"

class_name CustomChartDB
extends RefCounted
# scripts/custom_chart_db.gd — 악보 공방 '내 악보 보관함' (로컬 JSON user://fraction_beat_custom.json)
# 캠페인 세이브(user://fraction_beat_save.json)와 분리된 파일이라 손상돼도 캠페인 기록에 영향이 없다.
# 저장 형식: {"version": 1, "charts": [{"id","title","grid_n","loop","measures":[{"recipe":[...]}]}]}
# 모든 악보는 ChartDB.validate_song 기준(합=1·분모가 격자 약수·빈칸 1개 이하·조각 1~8개·마디 1~8개)으로 검증한다.

const DEFAULT_PATH := "user://fraction_beat_custom.json"
const VERSION := 1
const MAX_MEASURES := 8
const MAX_TITLE_LEN := 30
const MAX_CHARTS := 30
const BAR_SECONDS := 2.5
const BPM := 96.0
const BEATS := 4
const COUNT_IN := 4
const ALLOWED_GRIDS: Array[int] = [4, 6, 8, 10, 12, 24]
const LOOPS := [
	{"id": "march", "title": "행진", "audio": "res://sounds/loop_march.ogg"},
	{"id": "clock", "title": "시계", "audio": "res://sounds/loop_clock.ogg"},
	{"id": "star", "title": "별빛", "audio": "res://sounds/loop_star.ogg"},
	{"id": "bell", "title": "종소리", "audio": "res://sounds/loop_bell.ogg"},
]

var path: String = DEFAULT_PATH
var charts: Array[Dictionary] = []
var last_load_ok: bool = true

# --- 정적 도우미 ---

static func loop_info(loop_id: String) -> Dictionary:
	for l in LOOPS:
		if str(l["id"]) == loop_id:
			return l
	return LOOPS[0]

static func loop_ids() -> Array[String]:
	var out: Array[String] = []
	for l in LOOPS:
		out.append(str(l["id"]))
	return out

static func loop_title(loop_id: String) -> String:
	return str(loop_info(loop_id)["title"])

static func new_id() -> String:
	return "c-%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 1000000]

## 저장·공유용 악보 Dictionary 검증·정규화. 잘못됐으면 빈 Dictionary.
static func validate_chart_dict(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	var cid := str(d.get("id", "")).strip_edges()
	var title := str(d.get("title", "")).strip_edges()
	if title.is_empty():
		title = "나의 악보"
	if title.length() > MAX_TITLE_LEN:
		title = title.substr(0, MAX_TITLE_LEN)
	var raw_grid: Variant = d.get("grid_n", 0)
	if typeof(raw_grid) != TYPE_INT and typeof(raw_grid) != TYPE_FLOAT:
		return {}
	var grid_n := int(raw_grid)
	if not ALLOWED_GRIDS.has(grid_n):
		return {}
	var loop_id := str(d.get("loop", "march"))
	if not loop_ids().has(loop_id):
		return {}
	var raw_measures: Variant = d.get("measures", [])
	if typeof(raw_measures) != TYPE_ARRAY:
		return {}
	var raw_list: Array = raw_measures
	if raw_list.is_empty() or raw_list.size() > MAX_MEASURES:
		return {}
	var measures: Array = []
	for m in raw_list:
		var rec: Variant = null
		if typeof(m) == TYPE_DICTIONARY:
			rec = (m as Dictionary).get("recipe", null)
		elif typeof(m) == TYPE_ARRAY:
			rec = m
		if typeof(rec) != TYPE_ARRAY:
			return {}
		var pieces: Array = []
		for entry in (rec as Array):
			if entry == null:
				pieces.append(null)
			elif typeof(entry) == TYPE_ARRAY and (entry as Array).size() == 2:
				pieces.append([int((entry as Array)[0]), int((entry as Array)[1])])
			else:
				return {}
		measures.append({"recipe": pieces})
	var probe := _raw_song(cid if not cid.is_empty() else "custom-probe", title, grid_n, loop_id, measures)
	var res := ChartDB.validate_song(probe, BAR_SECONDS)
	if not bool(res.get("ok", false)):
		return {}
	return {"id": cid, "title": title, "grid_n": grid_n, "loop": loop_id, "measures": measures}

static func _raw_song(cid: String, title: String, grid_n: int, loop_id: String, measures: Array) -> Dictionary:
	var li := loop_info(loop_id)
	return {
		"id": cid, "title": title, "subtitle": "악보 공방에서 만든 악보", "concept": "내가 만든 악보 · %d칸" % grid_n,
		"chapter": "", "style": "compose", "sample_measure": 0,
		"grid_n": grid_n, "bar_seconds": BAR_SECONDS, "bpm": BPM, "beats_per_measure": BEATS, "count_in_beats": COUNT_IN,
		"tick_labels": [{"tick": 0, "text": "0"}, {"tick": int(grid_n * 0.5), "text": "1/2"}, {"tick": grid_n, "text": "1"}],
		"show_ticks": true, "teach_guide_bars": 0, "requires": "",
		"grid_text": "%d칸 눈금 · 내 악보" % grid_n,
		"intro_line": "내가 만든 악보를 연주해 봐!",
		"guide_line": "반투명 경계를 보며 천천히 연주해요",
		"blank_hint": "?는 1에서 아는 조각을 뺀 것!",
		"audio": str(li["audio"]),
		"measures": measures,
	}

## 검증된 악보 → 무대(stage.gd)에서 연주할 곡 Dictionary (연습 성격: mode "practice"로 띄운다)
static func build_song(chart: Dictionary) -> Dictionary:
	var clean := validate_chart_dict(chart)
	if clean.is_empty():
		return {}
	var raw := _raw_song(str(clean["id"]), str(clean["title"]), int(clean["grid_n"]), str(clean["loop"]), clean["measures"])
	var res := ChartDB.validate_song(raw, BAR_SECONDS)
	if not bool(res.get("ok", false)):
		return {}
	var song: Dictionary = res["song"]
	song["loop_audio"] = true
	song["custom_kind"] = "compose"
	song["custom_id"] = str(clean["id"])
	song["loop_id"] = str(clean["loop"])
	return song

# --- 보관함 파일 ---

func is_full() -> bool:
	return charts.size() >= MAX_CHARTS

func load_charts(target: String = "") -> bool:
	var p := path if target.is_empty() else target
	charts = []
	last_load_ok = true
	if not FileAccess.file_exists(p):
		return false
	var text := FileAccess.get_file_as_string(p)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("CustomChartDB: 보관함 파일이 손상되어 빈 보관함으로 시작합니다.")
		last_load_ok = false
		return false
	var data: Dictionary = parsed
	var raw_list: Variant = data.get("charts", [])
	if typeof(raw_list) != TYPE_ARRAY:
		push_warning("CustomChartDB: charts 항목이 손상되어 빈 보관함으로 시작합니다.")
		last_load_ok = false
		return false
	for raw in (raw_list as Array):
		var clean := validate_chart_dict(raw)
		if clean.is_empty() or str(clean["id"]).is_empty():
			push_warning("CustomChartDB: 잘못된 악보 항목을 건너뜁니다.")
			last_load_ok = false
			continue
		if get_chart(str(clean["id"])).is_empty():
			charts.append(clean)
	return true

func save_charts(target: String = "") -> bool:
	var p := path if target.is_empty() else target
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		push_warning("CustomChartDB: 보관함 파일을 저장할 수 없습니다 (오류 %d)." % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": VERSION, "charts": charts}, "\t") + "\n")
	f.close()
	return true

func get_chart(chart_id: String) -> Dictionary:
	for c in charts:
		if str(c["id"]) == chart_id:
			return (c as Dictionary).duplicate(true)
	return {}

## 같은 id가 있으면 바꾸고, 없으면 새로 추가한다(최대 30개). 실패하면 빈 Dictionary.
func upsert(chart: Dictionary) -> Dictionary:
	var clean := validate_chart_dict(chart)
	if clean.is_empty() or str(clean["id"]).is_empty():
		return {}
	for i in range(charts.size()):
		if str(charts[i]["id"]) == str(clean["id"]):
			charts[i] = clean
			return (clean as Dictionary).duplicate(true)
	if is_full():
		return {}
	charts.append(clean)
	return (clean as Dictionary).duplicate(true)

func remove_chart(chart_id: String) -> bool:
	for i in range(charts.size()):
		if str(charts[i]["id"]) == chart_id:
			charts.remove_at(i)
			return true
	return false

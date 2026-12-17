class_name ChartCodec
extends RefCounted
# scripts/chart_codec.gd — 악보 공방 공유 코드(순수 함수, 테스트 대상)
# 형식: "FB1-" + base64url(JSON {"v":1,"t":제목,"g":격자,"l":반주,"m":[[[분자,분모] | null, ...], ...]})
# 서버 없이 복사·붙여넣기로 악보를 주고받는다. 가져오는 쪽에서 반드시 CustomChartDB.validate_chart_dict로 검증한다.

const PREFIX := "FB1-"
const MAX_CODE_LEN := 6000

static func encode(chart: Dictionary) -> String:
	var clean := CustomChartDB.validate_chart_dict(chart)
	if clean.is_empty():
		return ""
	var payload := {"v": 1, "t": str(clean["title"]), "g": int(clean["grid_n"]), "l": str(clean["loop"]), "m": []}
	for m in (clean["measures"] as Array):
		(payload["m"] as Array).append((m as Dictionary)["recipe"])
	var json := JSON.stringify(payload)
	var b64 := Marshalls.raw_to_base64(json.to_utf8_buffer())
	b64 = b64.replace("+", "-").replace("/", "_").replace("=", "")
	return PREFIX + b64

## 반환: {"ok": bool, "chart": Dictionary, "error": String} — chart.id는 비어 있다(가져오는 쪽에서 새 id 부여).
static func decode(code: String) -> Dictionary:
	var text := code.strip_edges()
	if text.is_empty():
		return {"ok": false, "chart": {}, "error": "코드를 붙여넣어 주세요."}
	if text.length() > MAX_CODE_LEN:
		return {"ok": false, "chart": {}, "error": "코드가 너무 길어요."}
	if not text.begins_with(PREFIX):
		return {"ok": false, "chart": {}, "error": "악보 코드가 아니에요. FB1-로 시작하는 코드를 붙여넣어 주세요."}
	var body := text.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	while body.length() % 4 != 0:
		body += "="
	var bytes := Marshalls.base64_to_raw(body)
	if bytes.is_empty():
		return {"ok": false, "chart": {}, "error": "코드를 읽을 수 없어요. 복사한 코드가 잘리지 않았는지 확인해 주세요."}
	var json_text := bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "chart": {}, "error": "코드 내용이 손상되었어요."}
	var d: Dictionary = parsed
	if int(d.get("v", 0)) != 1:
		return {"ok": false, "chart": {}, "error": "지원하지 않는 악보 코드 버전이에요."}
	var raw := {
		"id": "",
		"title": str(d.get("t", "가져온 악보")),
		"grid_n": d.get("g", 0),
		"loop": str(d.get("l", "march")),
		"measures": d.get("m", []),
	}
	var clean := CustomChartDB.validate_chart_dict(raw)
	if clean.is_empty():
		return {"ok": false, "chart": {}, "error": "악보 규칙(합=1, 격자에 맞는 분수, 빈칸 1개 이하)에 맞지 않는 코드예요."}
	return {"ok": true, "chart": clean, "error": ""}

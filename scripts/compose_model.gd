class_name ComposeModel
extends RefCounted
# scripts/compose_model.gd — 악보 공방 편집 모델(순수 로직, 테스트 대상)
# 격자 선택 → 조각 팔레트로 마디(합=1) 만들기 → 빈칸 ? 확정 → 마디 확정(최대 8마디).
# 모든 분수 계산은 Frac(정수 연산)만 쓴다.

const GRID_OPTIONS: Array[int] = [4, 6, 8, 10, 12, 24]
const MAX_MEASURES := 8
const MAX_PIECES := 8
const DEFAULT_TITLE := "나의 악보"

# 격자별 조각 팔레트(모두 분모가 격자의 약수이고 1 이하)
const PALETTES := {
	4: [[1, 2], [1, 4], [3, 4]],
	6: [[1, 2], [1, 3], [2, 3], [1, 6], [5, 6]],
	8: [[1, 2], [1, 4], [3, 4], [1, 8], [3, 8], [5, 8], [7, 8]],
	10: [[1, 2], [1, 5], [2, 5], [3, 5], [4, 5], [1, 10], [3, 10], [7, 10], [9, 10]],
	12: [[1, 2], [1, 3], [2, 3], [1, 4], [3, 4], [1, 6], [5, 6], [1, 12], [5, 12], [7, 12], [11, 12]],
	24: [[1, 2], [1, 3], [2, 3], [1, 4], [3, 4], [1, 6], [5, 6], [1, 8], [3, 8], [5, 8], [7, 8], [1, 12], [5, 12], [7, 12], [11, 12]],
}

var grid_n: int = 4
var current: Array = []      # 만들고 있는 마디: [num, den] 조각들 + (빈칸 확정 시) null
var measures: Array = []     # 확정된 마디: [{"recipe": [...]}, ...]

func _init(p_grid_n: int = 4) -> void:
	set_grid(p_grid_n)

func set_grid(p_grid_n: int) -> bool:
	if not GRID_OPTIONS.has(p_grid_n):
		return false
	grid_n = p_grid_n
	current = []
	measures = []
	return true

## 격자를 바꿀 수 있는가: 만들던/확정된 마디가 없을 때만
func can_change_grid() -> bool:
	return current.is_empty() and measures.is_empty()

func reset_all(p_grid_n: int) -> void:
	current = []
	measures = []
	if GRID_OPTIONS.has(p_grid_n):
		grid_n = p_grid_n

static func palette_for(p_grid_n: int) -> Array:
	return PALETTES.get(p_grid_n, [])

## 현재 마디의 알려진 조각 합
func known_sum() -> Dictionary:
	var s := Frac.zero()
	for p in current:
		if p != null:
			s = Frac.add_f(s, Frac.from_array(p))
	return s

## 남은 양 = 1 − 알려진 합 (빈칸을 확정했으면 0)
func remaining() -> Dictionary:
	if has_blank():
		return Frac.zero()
	return Frac.sub_f(Frac.one(), known_sum())

func has_blank() -> bool:
	return current.has(null)

## 현재 마디가 완성됐는가: 합이 1이거나 빈칸을 확정했을 때
func is_current_complete() -> bool:
	if current.is_empty():
		return false
	if has_blank():
		return true
	return Frac.eq_f(known_sum(), Frac.one())

## 빈칸 ?의 정답(남은 양). 빈칸을 놓을 수 없으면 빈 Dictionary.
func blank_answer() -> Dictionary:
	if is_current_complete() or current.is_empty():
		return {}
	var rem := remaining()
	if not Frac.is_positive(rem):
		return {}
	if grid_n % int(rem["den"]) != 0:
		return {}
	return rem

func can_add_blank() -> bool:
	return not blank_answer().is_empty() and current.size() < MAX_PIECES

## 조각 하나 놓기. 반환: {"ok": bool, "reason": String, "complete": bool}
func add_piece(num: int, den: int) -> Dictionary:
	if is_current_complete():
		return {"ok": false, "reason": "이미 완성된 마디예요. '마디 추가'를 누르거나 조각을 지워 보세요.", "complete": true}
	if current.size() >= MAX_PIECES:
		return {"ok": false, "reason": "조각은 한 마디에 %d개까지 놓을 수 있어요." % MAX_PIECES, "complete": false}
	if den < 1 or num < 1 or num > den:
		return {"ok": false, "reason": "1 이하의 분수만 놓을 수 있어요.", "complete": false}
	if grid_n % den != 0:
		return {"ok": false, "reason": "이 격자(%d칸)에는 분모 %d를 쓸 수 없어요." % [grid_n, den], "complete": false}
	var simplified := Frac.simplify(num, den)
	if grid_n % int(simplified["den"]) != 0:
		return {"ok": false, "reason": "약분한 분모가 격자에 맞지 않아요.", "complete": false}
	var rem := remaining()
	var piece := Frac.from_array([num, den])
	if Frac.cmp_f(piece, rem) > 0:
		return {"ok": false, "reason": "남은 양보다 커요! 남은 양은 %s예요." % Frac.text_f(rem), "complete": false}
	current.append([num, den])
	return {"ok": true, "reason": "", "complete": is_current_complete()}

## 빈칸 ? 놓기: 남은 양이 ?의 답이 되고 마디가 완성된다
func add_blank() -> Dictionary:
	if is_current_complete():
		return {"ok": false, "reason": "이미 완성된 마디예요."}
	if current.is_empty():
		return {"ok": false, "reason": "빈칸 ? 앞에는 아는 조각이 하나 이상 있어야 해요."}
	if current.size() >= MAX_PIECES:
		return {"ok": false, "reason": "조각은 한 마디에 %d개까지 놓을 수 있어요." % MAX_PIECES}
	var ans := blank_answer()
	if ans.is_empty():
		return {"ok": false, "reason": "남은 양(%s)이 이 격자에 맞지 않아 ?로 놓을 수 없어요." % Frac.text_f(remaining())}
	current.append(null)
	return {"ok": true, "reason": "", "answer": ans, "complete": true}

## 마지막 조각(또는 빈칸) 되돌리기
func remove_last() -> bool:
	if current.is_empty():
		return false
	current.pop_back()
	return true

func clear_current() -> void:
	current = []

## 완성된 현재 마디를 목록에 추가
func commit_measure() -> Dictionary:
	if not is_current_complete():
		return {"ok": false, "reason": "아직 마디가 완성되지 않았어요. 남은 양 %s를 채워 보세요!" % Frac.text_f(remaining())}
	if measures.size() >= MAX_MEASURES:
		return {"ok": false, "reason": "마디는 최대 %d개까지 만들 수 있어요." % MAX_MEASURES}
	measures.append({"recipe": current.duplicate(true)})
	current = []
	return {"ok": true, "reason": ""}

func remove_measure(idx: int) -> bool:
	if idx < 0 or idx >= measures.size():
		return false
	measures.remove_at(idx)
	return true

func measure_count() -> int:
	return measures.size()

## 저장 가능한 악보 Dictionary를 만든다. 완성된 현재 마디는 자동 확정하고,
## 아직 만들고 있는(미완성) 마디는 이번 악보에서 제외한다. 확정된 마디도 없고 완성된 마디도 없으면 {}.
func build_chart(id: String, title: String, loop_id: String = "march") -> Dictionary:
	if not current.is_empty() and is_current_complete():
		var c := commit_measure()
		if not bool(c.get("ok", false)):
			return {}
	if measures.is_empty():
		return {}
	var clean_title := title.strip_edges()
	if clean_title.is_empty():
		clean_title = DEFAULT_TITLE
	if clean_title.length() > CustomChartDB.MAX_TITLE_LEN:
		clean_title = clean_title.substr(0, CustomChartDB.MAX_TITLE_LEN)
	var raw := {"id": id, "title": clean_title, "grid_n": grid_n, "loop": loop_id, "measures": measures.duplicate(true)}
	return CustomChartDB.validate_chart_dict(raw)

## 마디 요약 문자열: "1/2 + 1/4 + ? = 1   (? = 1/4)"
static func measure_text(measure: Dictionary, p_grid_n: int) -> String:
	var recipe: Array = measure.get("recipe", [])
	var info := JudgeRules.boundaries(recipe, p_grid_n)
	var solved: Array = info.get("solved", []) if bool(info.get("ok", false)) else []
	var spaced := ChartDB.recipe_spaced_text(recipe, true, solved)
	var bi := int(info.get("blank_index", -1)) if bool(info.get("ok", false)) else -1
	if bi >= 0 and bi < solved.size():
		var ans: Array = solved[bi]
		return "%s   (? = %s)" % [spaced, Frac.label(int(ans[0]), int(ans[1]))]
	return spaced

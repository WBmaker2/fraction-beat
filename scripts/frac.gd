# scripts/frac.gd — 분수 연산 순수 함수 (정수 (분자, 분모) 쌍, 부동소수 비교 금지)
# 선행 프로젝트 fraction-gems/scripts/frac.gd의 gcd·eq와 fractional-spire/scripts/frac.gd를
# 바탕으로 분수 비트에 맞게 확장했다. 모든 판정·비교는 정수 교차곱으로만 한다.
class_name Frac

## 두 정수의 최대공약수 (둘 다 0이면 1을 돌려줌)
static func gcd(a: int, b: int) -> int:
	a = abs(a)
	b = abs(b)
	while b != 0:
		var t := b
		b = a % b
		a = t
	return a if a != 0 else 1

## 두 분수의 값이 같은가? — 정수 교차곱 사용
static func eq(a_num: int, a_den: int, b_num: int, b_den: int) -> bool:
	return a_num * b_den == b_num * a_den

## a와 b의 크기 비교: a < b → -1, a == b → 0, a > b → 1
static func cmp(a_num: int, a_den: int, b_num: int, b_den: int) -> int:
	var l := a_num * b_den
	var r := b_num * a_den
	if l == r:
		return 0
	return 1 if l > r else -1

## 기약분수로 정규화 (분모는 항상 양수). 분모가 0이면 오류를 남기고 0/1.
static func simplify(num: int, den: int) -> Dictionary:
	if den == 0:
		push_error("Frac.simplify: 분모가 0입니다")
		return {"num": 0, "den": 1}
	if den < 0:
		num = -num
		den = -den
	if num == 0:
		return {"num": 0, "den": 1}
	var g := gcd(num, den)
	@warning_ignore("integer_division")
	return {"num": num / g, "den": den / g}

## 분수 덧셈 — 통분 후 약분
static func add(a_num: int, a_den: int, b_num: int, b_den: int) -> Dictionary:
	var n := a_num * b_den + b_num * a_den
	var d := a_den * b_den
	return simplify(n, d)

## 분수 뺄셈 — 통분 후 약분
static func sub(a_num: int, a_den: int, b_num: int, b_den: int) -> Dictionary:
	var n := a_num * b_den - b_num * a_den
	var d := a_den * b_den
	return simplify(n, d)

## 분수 × 정수 k
static func mul(a_num: int, a_den: int, k: int) -> Dictionary:
	return simplify(a_num * k, a_den)

## 분수 ÷ 정수 k (0이면 0/1로 복구)
static func div(a_num: int, a_den: int, k: int) -> Dictionary:
	if k == 0:
		push_error("Frac.div: 0으로 나눌 수 없습니다")
		return {"num": 0, "den": 1}
	return simplify(a_num, a_den * k)

## 대분수 구성 요소: {"sign", "whole", "rem", "den", "num", "is_integer", "is_mixed"}
static func to_mixed_parts(num: int, den: int) -> Dictionary:
	var f := simplify(num, den)
	var n: int = int(f["num"])
	var d: int = int(f["den"])
	var sign: int = -1 if n < 0 else 1
	var an: int = absi(n)
	@warning_ignore("integer_division")
	var whole: int = an / d
	var rem: int = an % d
	return {
		"sign": sign,
		"whole": whole,
		"rem": rem,
		"den": d,
		"num": n,
		"is_integer": rem == 0,
		"is_mixed": whole > 0 and rem > 0,
	}

## 표시용 문자열: 진분수 "1/2", 가분수는 대분수 "1과 1/4", 정수는 "2".
## improper_hint=true이면 대분수 뒤에 가분수를 괄호로 병기: "1과 1/4 (5/4)"
static func to_text(num: int, den: int, improper_hint: bool = false) -> String:
	var f := simplify(num, den)
	var n: int = int(f["num"])
	var d: int = int(f["den"])
	var sign: String = "-" if n < 0 else ""
	var an: int = absi(n)
	@warning_ignore("integer_division")
	var whole: int = an / d
	var rem: int = an % d
	if rem == 0:
		return "%s%d" % [sign, whole]
	if whole == 0:
		return "%s%d/%d" % [sign, an, d]
	var text := "%s%d과 %d/%d" % [sign, whole, rem, d]
	if improper_hint:
		text += " (%s%d/%d)" % [sign, an, d]
	return text

## 가분수 표기(정수는 정수로): 5/4 → "5/4", 3/1 → "3"
static func improper_text(num: int, den: int) -> String:
	var f := simplify(num, den)
	if int(f["den"]) == 1:
		return str(int(f["num"]))
	return "%d/%d" % [int(f["num"]), int(f["den"])]

## 기약분수 키: 항상 "분자/분모" (정수도 "1/2"처럼) — 도감·중복 검사용
static func key(num: int, den: int) -> String:
	var f := simplify(num, den)
	return "%d/%d" % [int(f["num"]), int(f["den"])]

## 표시용 짧은 분수 라벨: 1/1 → "1", 5/4 → "5/4" (가분수 그대로)
static func label(num: int, den: int) -> String:
	return improper_text(num, den)

## 분수를 0~1 진행률(표시용 float)로. 판정 비교에는 쓰지 않는다.
static func to_float(num: int, den: int) -> float:
	if den == 0:
		return 0.0
	return float(num) / float(den)

## 진분수(0 < 값 < 1)인가?
static func is_proper(num: int, den: int) -> bool:
	return den > 0 and num > 0 and num < den

# --- Dictionary 편의 함수: {"num": int, "den": int} ---

static func make(num: int, den: int = 1) -> Dictionary:
	return simplify(num, den)

static func zero() -> Dictionary:
	return {"num": 0, "den": 1}

static func one() -> Dictionary:
	return {"num": 1, "den": 1}

static func add_f(a: Dictionary, b: Dictionary) -> Dictionary:
	return add(int(a["num"]), int(a["den"]), int(b["num"]), int(b["den"]))

static func sub_f(a: Dictionary, b: Dictionary) -> Dictionary:
	return sub(int(a["num"]), int(a["den"]), int(b["num"]), int(b["den"]))

static func mul_f(a: Dictionary, k: int) -> Dictionary:
	return mul(int(a["num"]), int(a["den"]), k)

static func cmp_f(a: Dictionary, b: Dictionary) -> int:
	return cmp(int(a["num"]), int(a["den"]), int(b["num"]), int(b["den"]))

static func eq_f(a: Dictionary, b: Dictionary) -> bool:
	return eq(int(a["num"]), int(a["den"]), int(b["num"]), int(b["den"]))

static func key_f(a: Dictionary) -> String:
	return key(int(a["num"]), int(a["den"]))

static func text_f(a: Dictionary, improper_hint: bool = false) -> String:
	return to_text(int(a["num"]), int(a["den"]), improper_hint)

static func from_array(arr: Array) -> Dictionary:
	if arr.size() < 2:
		return zero()
	return simplify(int(arr[0]), int(arr[1]))

static func to_array(a: Dictionary) -> Array:
	return [int(a["num"]), int(a["den"])]

static func is_positive(a: Dictionary) -> bool:
	return int(a.get("num", 0)) > 0

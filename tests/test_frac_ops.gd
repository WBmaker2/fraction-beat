# tests/test_frac_ops.gd — Frac 순수 함수 헤드리스 테스트 (Phase 0 Step 0.4)
# 실행: Godot --headless --path . -s res://tests/test_frac_ops.gd
extends SceneTree

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func check_frac(actual: Dictionary, num: int, den: int, msg: String) -> void:
	@warning_ignore("integer_division")
	check(int(actual.get("num", 999)) == num and int(actual.get("den", 999)) == den, "%s (got %s/%s, want %d/%d)" % [msg, str(actual.get("num")), str(actual.get("den")), num, den])

func _init() -> void:
	# gcd
	check(Frac.gcd(12, 18) == 6, "gcd(12, 18) == 6")
	check(Frac.gcd(7, 0) == 7, "gcd(7, 0) == 7")
	check(Frac.gcd(0, 0) == 1, "gcd(0, 0) == 1")
	check(Frac.gcd(-12, 18) == 6, "gcd(-12, 18) == 6")
	check(Frac.gcd(8, 24) == 8, "gcd(8, 24) == 8")

	# eq
	check(Frac.eq(1, 2, 2, 4), "1/2 == 2/4")
	check(Frac.eq(3, 4, 9, 12), "3/4 == 9/12")
	check(Frac.eq(1, 2, 3, 6), "1/2 == 3/6")
	check(not Frac.eq(2, 3, 3, 4), "2/3 != 3/4")
	check(Frac.eq(0, 5, 0, 7), "0/5 == 0/7")

	# cmp
	check(Frac.cmp(3, 4, 5, 6) == -1, "3/4 < 5/6")
	check(Frac.cmp(1, 2, 2, 4) == 0, "1/2 == 2/4 (cmp 0)")
	check(Frac.cmp(5, 4, 1, 1) == 1, "5/4 > 1")
	check(Frac.cmp(1, 2, 3, 4) == -1, "1/2 < 3/4")
	check(Frac.cmp(3, 8, 1, 2) == -1, "3/8 < 1/2")
	check(Frac.cmp(5, 8, 1, 2) == 1, "5/8 > 1/2")
	check(Frac.cmp(5, 6, 1, 1) == -1, "5/6 < 1")

	# simplify
	check_frac(Frac.simplify(10, 12), 5, 6, "simplify(10, 12) = 5/6")
	check_frac(Frac.simplify(6, 8), 3, 4, "simplify(6, 8) = 3/4")
	check_frac(Frac.simplify(-6, 8), -3, 4, "simplify(-6, 8) = -3/4")
	check_frac(Frac.simplify(6, -8), -3, 4, "simplify(6, -8) = -3/4")
	check_frac(Frac.simplify(0, 5), 0, 1, "simplify(0, 5) = 0/1")
	check_frac(Frac.simplify(4, 2), 2, 1, "simplify(4, 2) = 2/1")
	check_frac(Frac.simplify(3, 6), 1, 2, "simplify(3, 6) = 1/2")

	# add
	check_frac(Frac.add(1, 2, 1, 3), 5, 6, "1/2 + 1/3 = 5/6")
	check_frac(Frac.add(1, 2, 1, 2), 1, 1, "1/2 + 1/2 = 1")
	check_frac(Frac.add(1, 2, 1, 4), 3, 4, "1/2 + 1/4 = 3/4")
	check_frac(Frac.add(3, 4, 1, 4), 1, 1, "3/4 + 1/4 = 1")
	check_frac(Frac.add(1, 4, 1, 8), 3, 8, "1/4 + 1/8 = 3/8")
	check_frac(Frac.add(5, 6, 1, 6), 1, 1, "5/6 + 1/6 = 1")
	check_frac(Frac.add(3, 8, 1, 8), 1, 2, "3/8 + 1/8 = 1/2")
	check_frac(Frac.add(0, 1, 1, 4), 1, 4, "0 + 1/4 = 1/4")
	check_frac(Frac.add(1, 6, 1, 3), 1, 2, "1/6 + 1/3 = 1/2")

	# sub
	check_frac(Frac.sub(5, 6, 3, 4), 1, 12, "5/6 - 3/4 = 1/12")
	check_frac(Frac.sub(5, 4, 1, 2), 3, 4, "5/4 - 1/2 = 3/4")
	check_frac(Frac.sub(1, 2, 3, 4), -1, 4, "1/2 - 3/4 = -1/4")
	check_frac(Frac.sub(3, 4, 3, 4), 0, 1, "3/4 - 3/4 = 0/1")
	check_frac(Frac.sub(1, 1, 1, 8), 7, 8, "1 - 1/8 = 7/8")
	check_frac(Frac.sub(1, 1, 5, 6), 1, 6, "1 - 5/6 = 1/6")
	check_frac(Frac.sub(1, 1, 3, 8), 5, 8, "1 - 1/4 - 1/8 = 5/8 (1 - 3/8)")
	check_frac(Frac.sub(1, 1, 2, 3), 1, 3, "1 - 1/3 - 1/3 = 1/3 (1 - 2/3)")

	# mul / div
	check_frac(Frac.mul(1, 6, 3), 1, 2, "1/6 × 3 = 1/2")
	check_frac(Frac.mul(1, 4, 3), 3, 4, "1/4 × 3 = 3/4")
	check_frac(Frac.mul(1, 4, 2), 1, 2, "1/4 × 2 = 1/2")
	check_frac(Frac.mul(5, 4, 2), 5, 2, "5/4 × 2 = 5/2")
	check_frac(Frac.mul(2, 3, 0), 0, 1, "2/3 × 0 = 0/1")
	check_frac(Frac.div(3, 4, 3), 1, 4, "3/4 ÷ 3 = 1/4")
	check_frac(Frac.div(1, 2, 2), 1, 4, "1/2 ÷ 2 = 1/4")
	check_frac(Frac.div(5, 6, 0), 0, 1, "5/6 ÷ 0 = 0/1 (오류 복구)")

	# to_text
	check(Frac.to_text(1, 1) == "1", "to_text(1, 1) = 1")
	check(Frac.to_text(5, 4) == "1과 1/4", "to_text(5, 4) = 1과 1/4")
	check(Frac.to_text(5, 4, true) == "1과 1/4 (5/4)", "to_text(5, 4, true) = 1과 1/4 (5/4)")
	check(Frac.to_text(1, 2) == "1/2", "to_text(1, 2) = 1/2")
	check(Frac.to_text(3, 4) == "3/4", "to_text(3, 4) = 3/4 (진분수)")
	check(Frac.to_text(4, 2) == "2", "to_text(4, 2) = 2 (정수)")
	check(Frac.to_text(7, 6) == "1과 1/6", "to_text(7, 6) = 1과 1/6")
	check(Frac.to_text(7, 6, true) == "1과 1/6 (7/6)", "to_text(7, 6, true) = 1과 1/6 (7/6)")
	check(Frac.to_text(0, 5) == "0", "to_text(0, 5) = 0")
	check(Frac.to_text(4, 3, true) == "1과 1/3 (4/3)", "to_text(4, 3, true) = 1과 1/3 (4/3)")
	check(Frac.to_text(-5, 4) == "-1과 1/4", "to_text(-5, 4) = -1과 1/4")
	check(Frac.to_text(-1, 2) == "-1/2", "to_text(-1, 2) = -1/2")
	check(Frac.to_text(2, 4) == "1/2", "to_text(2, 4) = 1/2 (약분)")
	check(Frac.to_text(9, 8, true) == "1과 1/8 (9/8)", "to_text(9, 8, true) = 1과 1/8 (9/8)")

	# to_mixed_parts
	var p1 := Frac.to_mixed_parts(5, 4)
	check(int(p1.whole) == 1 and int(p1.rem) == 1 and int(p1.den) == 4 and bool(p1.is_mixed) and not bool(p1.is_integer), "to_mixed_parts(5, 4) = 1와 1/4")
	var p2 := Frac.to_mixed_parts(3, 4)
	check(int(p2.whole) == 0 and int(p2.rem) == 3 and not bool(p2.is_mixed), "to_mixed_parts(3, 4) = 진분수")
	var p3 := Frac.to_mixed_parts(6, 3)
	check(int(p3.whole) == 2 and int(p3.rem) == 0 and bool(p3.is_integer) and not bool(p3.is_mixed), "to_mixed_parts(6, 3) = 정수 2")
	var p4 := Frac.to_mixed_parts(10, 4)
	check(int(p4.whole) == 2 and int(p4.rem) == 1 and int(p4.den) == 2, "to_mixed_parts(10, 4)는 약분 후 2와 1/2")

	# 키·가분수 표기·Dictionary 편의 함수
	check(Frac.key(10, 4) == "5/2", "key(10, 4) = 5/2")
	check(Frac.label(6, 8) == "3/4", "label(6, 8) = 3/4")
	check(Frac.label(1, 1) == "1", "label(1, 1) = 1")
	check(Frac.improper_text(5, 4) == "5/4", "improper_text(5, 4) = 5/4")
	check(Frac.improper_text(2, 1) == "2", "improper_text(2, 1) = 2")
	var acc := Frac.zero()
	for pair in [[1, 2], [1, 2], [1, 4]]:
		acc = Frac.add_f(acc, Frac.make(pair[0], pair[1]))
	check_frac(acc, 5, 4, "1/2 + 1/2 + 1/4 = 5/4")
	check(Frac.cmp_f(Frac.make(5, 4), Frac.make(1, 1)) == 1, "cmp_f(5/4, 1) = 1")
	check(Frac.eq_f(Frac.make(6, 8), Frac.make(3, 4)), "eq_f(6/8, 3/4)")
	check_frac(Frac.from_array([7, 6]), 7, 6, "from_array([7, 6]) = 7/6")
	check(Frac.key_f(Frac.make(2, 4)) == "1/2", "key_f(2/4) = 1/2")
	check(Frac.text_f(Frac.make(5, 4), true) == "1과 1/4 (5/4)", "text_f(5/4, true)")
	check(Frac.to_array(Frac.make(2, 6)) == [1, 3], "to_array(2/6) = [1, 3]")
	check(Frac.is_positive(Frac.make(5, 8)), "is_positive(5/8)")
	check(not Frac.is_positive(Frac.zero()), "is_positive(0) == false")
	check(Frac.one() == {"num": 1, "den": 1}, "Frac.one() = 1/1")

	# 소수 변환·진분수 판정
	check(absf(Frac.to_float(1, 2) - 0.5) < 0.0001, "to_float(1/2) = 0.5")
	check(absf(Frac.to_float(7, 8) - 0.875) < 0.0001, "to_float(7/8) = 0.875")
	check(Frac.to_float(1, 0) == 0.0, "to_float(1/0) = 0.0 (0으로 나누기 방어)")
	check(Frac.is_proper(3, 8), "3/8은 진분수")
	check(not Frac.is_proper(1, 1), "1/1은 진분수 아님")
	check(not Frac.is_proper(0, 4), "0/4는 진분수 아님")
	check(not Frac.is_proper(5, 4), "5/4는 진분수 아님")
	check(Frac.sub_f(Frac.one(), Frac.add(1, 4, 1, 8)) == {"num": 5, "den": 8}, "1 - (1/4 + 1/8) = 5/8")

	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

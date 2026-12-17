# tests/test_song_clock.gd — SongClock(오디오 시계 + 1€ 필터) 순수 계산 테스트 (Phase 2 Step 2.3)
# 오디오 없이 가짜 재생 위치·타임스탬프를 주입해 평활·단조 증가·보정 offset·카운트인 오프셋을 검증한다.
# 실행: Godot --headless --path . -s res://tests/test_song_clock.gd
extends SceneTree

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func check_near(actual: float, expected: float, tol: float, msg: String) -> void:
	check(absf(actual - expected) <= tol, "%s (got %.5f, want %.5f ± %.5f)" % [msg, actual, expected, tol])

func _init() -> void:
	# 1. OneEuroFilter 기본 동작
	var f := SongClock.OneEuroFilter.new(0.1, 5.0, 0.1)
	check_near(f.filter(5.0, 1.0 / 60.0), 5.0, 0.0001, "1€ 필터 첫 값은 그대로")
	check(f.initialized, "1€ 필터 초기화됨")
	var out_after := 0.0
	for i in range(600):
		out_after = f.filter(5.0, 1.0 / 60.0)
	check_near(out_after, 5.0, 0.001, "1€ 필터 상수 입력은 상수 유지")

	# 1b. 1€ 필터가 지터를 줄인다 (진실 5.0, 샘플 ±20ms 왕복)
	var jf := SongClock.OneEuroFilter.new(0.1, 5.0, 0.1)
	var pattern := [0.02, -0.02, 0.015, -0.015, 0.01, -0.01, 0.0, -0.005]
	var raw_max := 0.0
	var filt_max := 0.0
	for i in range(900):
		var noise: float = float(pattern[i % pattern.size()])
		var sample := 5.0 + noise
		var y := jf.filter(sample, 1.0 / 60.0)
		if i > 300:
			raw_max = maxf(raw_max, absf(sample - 5.0))
			filt_max = maxf(filt_max, absf(y - 5.0))
	check_near(jf.filter(5.0, 1.0 / 60.0), 5.0, 0.002, "1€ 필터 지터 평균은 5.0 근처")
	check(filt_max < raw_max * 0.5, "1€ 필터가 지터 폭을 절반 미만으로 줄인다 (raw %.4f, filt %.4f)" % [raw_max, filt_max])
	check(filt_max < 0.01, "1€ 필터 출력 흔들림 < 10ms (%.5f)" % filt_max)

	# 2. start: lead(다음 mix + 출력 지연) 만큼 시스템 시계가 음수에서 시작
	var c := SongClock.new(2.5, 0.0, 1.0)
	c.configure(2.5, 2.5, 0.0, 1.0)
	check_near(c.current_time(), 0.0, 0.0001, "reset 직후 current_time = 0")
	check_near(c.song_time(123.0), 0.0, 0.0001, "시작 전 song_time = 0")
	var lead := 0.01 + 0.02
	var t0 := 10.0
	c.start(t0, 0.01, 0.02)
	check(c.running, "start 후 running")
	# lead 직후: 시스템 시계 0, 오디오 0 → 출력 0
	var o0 := c.feed(0.0, t0 + lead, 1.0 / 60.0)
	check_near(o0, 0.0, 0.0005, "lead 직후 출력 = 0")
	check_near(c.raw_system_time, 0.0, 0.0005, "lead 직후 시스템 시계 = 0")
	# 0.5초 뒤
	var o1 := c.feed(0.5, t0 + lead + 0.5, 1.0 / 60.0)
	check_near(o1, 0.5, 0.0005, "0.5초 뒤 출력 = 0.5")
	var o2 := c.feed(1.25, t0 + lead + 1.25, 1.0 / 60.0)
	check_near(o2, 1.25, 0.0005, "1.25초 뒤 출력 = 1.25")

	# 3. 60fps 스트림 + 지터: 추종 정확도·단조 증가·지터 감소
	var c2 := SongClock.new(2.5, 0.0, 1.0)
	c2.configure(2.5, 2.5, 0.0, 1.0)
	var lead2 := 0.03
	var base := 100.0
	c2.start(base, 0.01, 0.02)
	var prev := -INF
	var monotonic := true
	var start_i := 0
	for i in range(900):
		var elapsed: float = float(i) / 60.0
		var now: float = base + lead2 + elapsed
		var noise := 0.0
		if i % 3 == 0:
			noise = 0.006
		elif i % 3 == 1:
			noise = -0.006
		var audio := maxf(0.0, elapsed + noise)
		var y := c2.feed(audio, now, 1.0 / 60.0)
		if y < prev - 0.000001:
			monotonic = false
		prev = y
		start_i = i
	check(monotonic, "900프레임 동안 단조 증가 (뒤로 가지 않음)")
	var elapsed_end: float = float(start_i) / 60.0
	check_near(prev, elapsed_end, 0.012, "지터가 있어도 실제 시각과 ±12ms 이내 추종")
	# 필터 출력 자체의 프레임 간 흔들림이 오디오 원본보다 작다
	var c3 := SongClock.new(2.5, 0.0, 1.0)
	c3.configure(2.5, 2.5, 0.0, 1.0)
	c3.start(base, 0.01, 0.02)
	var raw_errors_max := 0.0
	var filt_errors_max := 0.0
	for i in range(600):
		var elapsed3: float = float(i) / 60.0
		var now3: float = base + lead2 + elapsed3
		var noise3: float = 0.02 if i % 2 == 0 else -0.02
		var audio3 := maxf(0.0, elapsed3 + noise3)
		var y3 := c3.feed(audio3, now3, 1.0 / 60.0)
		if i > 400:
			raw_errors_max = maxf(raw_errors_max, absf(audio3 - elapsed3))
			filt_errors_max = maxf(filt_errors_max, absf(y3 - elapsed3))
	check(filt_errors_max < raw_errors_max * 0.5, "±20ms 지터에서 필터 오차가 원본의 절반 미만 (raw %.4f, filt %.4f)" % [raw_errors_max, filt_errors_max])

	# 4. 뒤로 가는 오디오 글리치에도 시각이 감소하지 않는다
	var c4 := SongClock.new(2.5, 0.0, 1.0)
	c4.configure(2.5, 2.5, 0.0, 1.0)
	c4.start(0.0, 0.0, 0.0)
	var y_a := c4.feed(5.0, 5.0, 1.0 / 60.0)
	var y_b := c4.feed(4.2, 5.1, 1.0 / 60.0)
	check(y_b >= y_a - 0.000001, "오디오가 0.8초 뒤로 튀어도 출력은 감소하지 않음 (%.4f → %.4f)" % [y_a, y_b])
	# ±2초를 넘는 비정상 샘플은 무시하고 시스템 시계로 외삽
	var y_c := c4.feed(-50.0, 5.2, 1.0 / 60.0)
	check(y_c >= y_b, "비정상 샘플(-50초)에도 출력이 뒤로 가지 않음")
	check_near(y_c, 5.2, 0.01, "비정상 샘플은 무시하고 시스템 시계로 외삽")

	# 5. 오디오 지연 보정(calibration offset)
	var c5 := SongClock.new(2.5, 0.12, 1.0)
	c5.configure(2.5, 2.5, 0.12, 1.0)
	c5.start(0.0, 0.0, 0.0)
	var y5 := c5.feed(5.0, 5.0, 1.0 / 60.0)
	check_near(y5, 4.88, 0.0005, "보정 +120ms: 들리는 5.0초 → 판정 시각 4.88초")
	check_near(c5.current_stream_time(), 5.0, 0.0005, "현재 스트림 시각은 보정 전 5.0초")
	var y5b := c5.feed(5.1, 5.1, 1.0 / 60.0)
	check_near(y5b, 4.98, 0.0005, "보정 +120ms 유지: 5.1 → 4.98초")
	var c5n := SongClock.new(2.5, -0.05, 1.0)
	c5n.configure(2.5, 2.5, -0.05, 1.0)
	c5n.start(0.0, 0.0, 0.0)
	var y5n := c5n.feed(5.0, 5.0, 1.0 / 60.0)
	check_near(y5n, 5.05, 0.0005, "보정 -50ms: 들리는 5.0초 → 판정 시각 5.05초")
	check_near(c5n.calibration_offset, -0.05, 0.00001, "음수 보정 저장")

	# 6. song_time(now) — 입력 순간 외삽
	var c6 := SongClock.new(2.5, 0.0, 1.0)
	c6.configure(2.5, 2.5, 0.0, 1.0)
	c6.start(0.0, 0.0, 0.0)
	c6.feed(5.0, 5.0, 1.0 / 60.0)
	check_near(c6.song_time(5.0), 5.0, 0.0005, "song_time(현재) = 5.0")
	check_near(c6.song_time(5.1), 5.1, 0.0005, "song_time(0.1초 뒤 외삽) = 5.1")
	check_near(c6.song_time(5.0 + 0.025), 5.025, 0.0005, "song_time(25ms 뒤 외삽) = 5.025")
	check_near(c6.song_time(4.0), 5.0, 0.0005, "song_time(과거)은 마지막 출력보다 작아지지 않음")

	# 7. locate_at — 카운트인·마디·로컬 위치
	var l0 := SongClock.locate_at(0.0, 2.5, 2.5)
	check(bool(l0["in_count_in"]) and int(l0["bar"]) == -1, "곡 0초는 카운트인 구간 (bar=-1)")
	check_near(float(l0["t"]), -2.5, 0.0001, "카운트인 로컬 t = -2.5")
	var l1 := SongClock.locate_at(1.25, 2.5, 2.5)
	check(bool(l1["in_count_in"]) and int(l1["bar"]) == -1, "1.25초도 카운트인")
	var l2 := SongClock.locate_at(2.5, 2.5, 2.5)
	check(not bool(l2["in_count_in"]) and int(l2["bar"]) == 0 and absf(float(l2["p"])) < 0.0001, "2.5초 = 0마디 시작")
	var l3 := SongClock.locate_at(3.75, 2.5, 2.5)
	check(int(l3["bar"]) == 0 and absf(float(l3["p"]) - 0.5) < 0.0001, "3.75초 = 0마디 50%")
	var l4 := SongClock.locate_at(11.875, 2.5, 2.5)
	check(int(l4["bar"]) == 3 and absf(float(l4["p"]) - 0.75) < 0.0001, "11.875초 = 3마디 75% (3/4)")
	check_near(float(l4["t"]), 1.875, 0.0001, "3마디 로컬 t = 1.875초")
	var l5 := SongClock.locate_at(32.5, 2.5, 2.5)
	check(int(l5["bar"]) == 12 and absf(float(l5["p"])) < 0.0001, "32.5초 = 12마디 시작 (1곡 끝)")
	var l6 := SongClock.locate_at(33.25, 2.5, 2.5)
	check(int(l6["bar"]) == 12 and absf(float(l6["p"]) - 0.3) < 0.0001, "33.25초 = 12마디 30%")
	var lneg := SongClock.locate_at(-0.5, 2.5, 2.5)
	check(bool(lneg["in_count_in"]) and int(lneg["bar"]) == -1, "음수 시각도 카운트인으로 안전 처리")
	check_near(SongClock.song_time_at_bar_pos(0, 0.5, 2.5, 2.5), 3.75, 0.0001, "0마디 1/2 → 3.75초")
	check_near(SongClock.song_time_at_bar_pos(3, 0.75, 2.5, 2.5), 11.875, 0.0001, "3마디 3/4 → 11.875초")
	check_near(SongClock.song_time_at_bar_pos(11, 1.0, 2.5, 2.5), 32.5, 0.0001, "11마디 끝 → 32.5초")
	var ci := SongClock.new(2.5)
	ci.configure(2.5, 2.5, 0.0, 1.0)
	var lc := ci.locate(5.0)
	check(int(lc["bar"]) == 1 and absf(float(lc["p"])) < 0.0001, "인스턴스 locate(5.0) = 1마디 시작")

	# 8. 일시정지 → 재개
	var cp := SongClock.new(2.5, 0.1, 1.0)
	cp.configure(2.5, 2.5, 0.1, 1.0)
	cp.start(0.0, 0.0, 0.0)
	cp.feed(3.1, 3.1, 1.0 / 60.0)
	check_near(cp.current_time(), 3.0, 0.0005, "일시정지 전 보정된 시각 3.0")
	var stream_at_pause := cp.pause()
	check(not cp.running, "pause 후 running=false")
	check_near(stream_at_pause, 3.1, 0.0005, "pause()는 보정 전 스트림 시각 3.1을 돌려준다")
	var frozen := cp.feed(9.0, 9.5, 1.0 / 60.0)
	check_near(frozen, 3.0, 0.0005, "일시정지 중에는 시각이 흐르지 않는다")
	# 재개: 20.0초에 다시 시작, 다음 mix 0.01 + 출력 지연 0.02 뒤부터 이어짐
	cp.resume(20.0, stream_at_pause, 0.01, 0.02)
	check(cp.running, "resume 후 running=true")
	var r0 := cp.feed(3.1, 20.0 + 0.03, 1.0 / 60.0)
	check_near(r0, 3.0, 0.0005, "재개 직후 이어지는 시각 = 3.0 (보정 적용)")
	var r1 := cp.feed(3.2, 20.0 + 0.03 + 0.1, 1.0 / 60.0)
	check_near(r1, 3.1, 0.0005, "재개 0.1초 뒤 = 3.1")
	var r2 := cp.feed(3.4, 20.0 + 0.03 + 0.3, 1.0 / 60.0)
	check_near(r2, 3.3, 0.0005, "재개 0.3초 뒤 = 3.3")

	# 9. 연습 모드 0.75배속 (pitch_scale)
	var cs := SongClock.new(2.5, 0.0, 0.75)
	cs.configure(2.5, 2.5, 0.0, 0.75)
	cs.start(0.0, 0.0, 0.0)
	var ys := cs.feed(0.75, 1.0, 1.0 / 60.0)
	check_near(ys, 0.75, 0.0005, "0.75배속: 실제 1초 → 곡 시각 0.75초")
	check_near(cs.song_time(2.0), 1.5, 0.0005, "0.75배속: 실제 2초 외삽 → 1.5초")
	check_near(SongClock.expected_stream_time(1.0, 0.0, 0.75), 0.75, 0.00001, "expected_stream_time 도우미")

	# 10. reset
	cp.reset()
	check(not cp.running, "reset 후 running=false")
	check_near(cp.current_time(), 0.0, 0.0001, "reset 후 current_time=0")
	check_near(cp.feed(1.0, 1.0, 1.0 / 60.0), 0.0, 0.0001, "정지 상태 feed는 마지막 값 유지")

	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

# scripts/song_clock.gd — 오디오 재생 위치 기반 곡 시계 (class_name SongClock)
# 프레임 delta 누적 금지. 오디오 재생 위치(지터 있음)를 시스템 시계와 섞어 1€ 필터(One Euro Filter)로
# 평활해 "부드럽지만 항상 실제 들리는 소리에 맞는" 시각을 만든다.
# 출처: Godot 공식 Rhythm Game Demo (MIT, Godot Foundation) game_state/conductor.gd·globals/one_euro_filter.gd
#       — 시스템 시계와 오디오 시계의 차이(delta)를 1€ 필터로 거른 뒤 시스템 시계에 더하는 방식을 그대로 참고했다.
#       (OneEuroFilter 원 구현: Patryk Kalinowski, MIT, godot-xr-kit)
#       Audio BPM Sync Demo (MIT) 의 get_playback_position()+get_time_since_last_mix()-get_output_latency 식도 참고.
# 순수 계산부(feed/start/resume/locate)는 오디오 없이 가짜 값 주입으로 테스트한다 (tests/test_song_clock.gd).
class_name SongClock
extends RefCounted

const DEFAULT_MIN_CUTOFF := 0.1   # allowed_jitter (Hz) — 공식 데모 기본값
const DEFAULT_BETA := 5.0         # lag_reduction — 공식 데모 기본값
const DEFAULT_D_CUTOFF := 0.1     # 미분(delta) 필터 차단 주파수 — 공식 데모와 동일
const FILTER_DELTA_MIN := 1.0 / 240.0
const FILTER_DELTA_MAX := 0.2
const MONOTONIC_EPS := 0.00005

## 1€ 필터 (One Euro Filter) — 값의 떨림은 줄이고 빠른 변화에는 민감하게 따라간다.
class OneEuroFilter:
	var min_cutoff: float
	var beta: float
	var d_cutoff: float
	var x_lp: float = 0.0
	var dx_lp: float = 0.0
	var initialized: bool = false

	func _init(p_min_cutoff: float = DEFAULT_MIN_CUTOFF, p_beta: float = DEFAULT_BETA, p_d_cutoff: float = DEFAULT_D_CUTOFF) -> void:
		min_cutoff = maxf(0.0001, p_min_cutoff)
		beta = maxf(0.0, p_beta)
		d_cutoff = maxf(0.0001, p_d_cutoff)

	func reset(value: float = 0.0) -> void:
		x_lp = value
		dx_lp = 0.0
		initialized = true

	static func _alpha(rate: float, cutoff: float) -> float:
		var tau: float = 1.0 / (2.0 * PI * cutoff)
		var te: float = 1.0 / maxf(rate, 0.0001)
		return 1.0 / (1.0 + tau / te)

	func filter(value: float, delta: float) -> float:
		var dt: float = clampf(delta, FILTER_DELTA_MIN, FILTER_DELTA_MAX)
		if not initialized:
			reset(value)
			return value
		var rate: float = 1.0 / dt
		var dx: float = (value - x_lp) * rate
		var a_d: float = _alpha(rate, d_cutoff)
		dx_lp = a_d * dx + (1.0 - a_d) * dx_lp
		var cutoff: float = min_cutoff + beta * absf(dx_lp)
		var a_x: float = _alpha(rate, cutoff)
		x_lp = a_x * value + (1.0 - a_x) * x_lp
		return x_lp

# --- 설정 ---
var bar_seconds: float = 2.5
var count_in_seconds: float = 2.5
var calibration_offset: float = 0.0   # 초. 양수 = 소리가 늦게 들리는 기기에서 판정을 그만큼 뒤로(빼기)
var pitch_scale: float = 1.0          # 연습 모드 0.75배속이면 0.75
var filter_min_cutoff: float = DEFAULT_MIN_CUTOFF
var filter_beta: float = DEFAULT_BETA
var filter_d_cutoff: float = DEFAULT_D_CUTOFF

# --- 상태 (읽기용으로 공개) ---
var raw_audio_time: float = 0.0
var raw_system_time: float = 0.0
var filtered_delta: float = 0.0
var running: bool = false

var _filter: OneEuroFilter
var _filter_ready: bool = false
var _sys_begin: float = 0.0
var _last_output: float = 0.0
var _has_output: bool = false

func _init(p_bar_seconds: float = 2.5, p_calibration_offset: float = 0.0, p_pitch_scale: float = 1.0) -> void:
	bar_seconds = maxf(0.1, p_bar_seconds)
	count_in_seconds = bar_seconds
	calibration_offset = p_calibration_offset
	pitch_scale = maxf(0.1, p_pitch_scale)
	_filter = OneEuroFilter.new(filter_min_cutoff, filter_beta, filter_d_cutoff)

func configure(p_bar_seconds: float, p_count_in_seconds: float = -1.0, p_calibration_offset: float = 0.0, p_pitch_scale: float = 1.0) -> void:
	bar_seconds = maxf(0.1, p_bar_seconds)
	count_in_seconds = bar_seconds if p_count_in_seconds < 0.0 else maxf(0.0, p_count_in_seconds)
	calibration_offset = p_calibration_offset
	pitch_scale = maxf(0.1, p_pitch_scale)
	reset()

func reset() -> void:
	running = false
	_filter_ready = false
	_filter = OneEuroFilter.new(filter_min_cutoff, filter_beta, filter_d_cutoff)
	_sys_begin = 0.0
	_last_output = 0.0
	_has_output = false
	filtered_delta = 0.0
	raw_audio_time = 0.0
	raw_system_time = 0.0

## 곡 재생 시작. now = 현재 시스템 시각(초), time_to_next_mix·output_latency = 오디오 지연 보정(초).
## 시스템 기준 시각이 -lead(아직 소리가 나기 전)에서 0으로 가도록 기준점을 잡는다.
func start(now: float, time_to_next_mix: float = 0.0, output_latency: float = 0.0) -> void:
	reset()
	_sys_begin = now + maxf(0.0, time_to_next_mix) + maxf(0.0, output_latency)
	running = true

## 오디오 샘플을 넣고 평활된 곡 시각(초, 보정 적용)을 돌려준다.
## audio_heard_time = player.get_playback_position() + get_time_since_last_mix() - output_latency (보정 전, 들리는 위치)
## now = 시스템 시각(초), delta = 이번 프레임 간격(초).
func feed(audio_heard_time: float, now: float, delta: float) -> float:
	if not running:
		return _last_output
	var sys_time: float = _system_time(now)
	raw_audio_time = audio_heard_time
	raw_system_time = sys_time
	# 오디오 스레드 순간 오류(웹에서 아주 큰 값)와 0.5초 넘게 튀는 글리치 샘플 방어
	# — 시스템 시계는 벽시계 기반이라 게임이 잠깐 멈춰도 diff가 커지지 않는다.
	#   큰 diff는 탐색(seek)·오디오 글리치이므로 필터를 더럽히지 않고 시스템 시계로 외삽한다.
	var diff: float = audio_heard_time - sys_time
	var outlier: bool = absf(diff) > 2.0
	if not outlier and _filter_ready and absf(diff - filtered_delta) > 0.5:
		outlier = true
	if outlier:
		# 신뢰할 수 없는 샘플: 시스템 시계만으로 외삽하고 필터는 건드리지 않는다
		var t_bad: float = sys_time + filtered_delta - calibration_offset
		return _commit(t_bad)
	if not _filter_ready:
		_filter.reset(diff)
		filtered_delta = diff
		_filter_ready = true
	else:
		filtered_delta = _filter.filter(diff, clampf(delta, FILTER_DELTA_MIN, FILTER_DELTA_MAX))
	var t: float = sys_time + filtered_delta - calibration_offset
	return _commit(t)

## 오디오가 끝난 뒤(여운 구간) 시스템 시계만으로 곡 시각을 이어 간다.
func feed_extrapolated(now: float) -> float:
	if not running:
		return _last_output
	var t: float = _system_time(now) + filtered_delta - calibration_offset
	return _commit(t)

func _commit(t: float) -> float:
	# 단조 증가 보장: 오디오 지터로 시각이 뒤로 가지 않게 한다
	if _has_output and t < _last_output:
		t = _last_output
	_last_output = t
	_has_output = true
	return t

func _system_time(now: float) -> float:
	return (now - _sys_begin) * pitch_scale

## 입력(판정) 순간의 곡 시각(초). 마지막 프레임의 평활 delta로 시스템 시계를 외삽한다.
func song_time(now: float) -> float:
	if not _has_output:
		return 0.0
	var t: float = _system_time(now) + filtered_delta - calibration_offset
	if t < _last_output:
		t = _last_output
	return t

## 오디오 정지 없이 기준점만 옮긴다 (일시정지 → 재개). resume_stream_time = 멈춘 순간의 (보정 전) 곡 시각.
## now에 소리를 다시 시작하면 now + time_to_next_mix + output_latency 뒤부터 이어지는 것으로 기준을 잡는다.
func resume(now: float, resume_stream_time: float, time_to_next_mix: float = 0.0, output_latency: float = 0.0) -> void:
	_sys_begin = now + maxf(0.0, time_to_next_mix) + maxf(0.0, output_latency) - resume_stream_time / pitch_scale
	_filter_ready = false
	_filter = OneEuroFilter.new(filter_min_cutoff, filter_beta, filter_d_cutoff)
	# filtered_delta는 0으로 두되, 기준점이 이미 resume_stream_time을 포함하므로 출력은 그 지점에서 이어진다.
	filtered_delta = 0.0
	_last_output = maxf(_last_output, resume_stream_time - calibration_offset) if _has_output else (resume_stream_time - calibration_offset)
	_has_output = true
	running = true

## 일시정지: 시계를 멈춘다 (마지막 출력값 유지). 돌려주는 값은 (보정 전) 이어서 재개할 곡 시각.
func pause() -> float:
	running = false
	return _last_output + calibration_offset

func current_time() -> float:
	return _last_output

func current_stream_time() -> float:
	return _last_output + calibration_offset

## 현재 마디 위치: {"in_count_in": bool, "bar": int, "p": float(마디 로컬 0~1), "t": float(마디 로컬 초)}
func locate(song_time_value: float) -> Dictionary:
	return SongClock.locate_at(song_time_value, count_in_seconds, bar_seconds)

## 순수 함수: 곡 시각(초) → 마디·마디 로컬 위치. count-in 구간이면 bar=-1, in_count_in=true.
static func locate_at(song_time_value: float, p_count_in_seconds: float, p_bar_seconds: float) -> Dictionary:
	if p_bar_seconds <= 0.0:
		return {"in_count_in": false, "bar": 0, "p": 0.0, "t": 0.0}
	var t: float = song_time_value - p_count_in_seconds
	if t < 0.0:
		return {"in_count_in": true, "bar": -1, "p": 0.0, "t": t}
	var bar: int = int(floor(t / p_bar_seconds))
	var local: float = t - float(bar) * p_bar_seconds
	return {"in_count_in": false, "bar": bar, "p": clampf(local / p_bar_seconds, 0.0, 1.0), "t": local}

## 순수 함수: 마디 로컬 위치(0~1) → 곡 시각(초) (count-in 포함)
static func song_time_at_bar_pos(bar_index: int, p: float, p_count_in_seconds: float, p_bar_seconds: float) -> float:
	return p_count_in_seconds + (float(bar_index) + p) * p_bar_seconds

## 순수 함수: 시작 이후 경과한 실제(벽시계) 시간에서 곡 시각 기대값 (테스트 도우미)
static func expected_stream_time(elapsed_since_start: float, lead: float, p_pitch_scale: float = 1.0) -> float:
	return (elapsed_since_start - lead) * p_pitch_scale

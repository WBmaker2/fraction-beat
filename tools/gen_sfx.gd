# tools/gen_sfx.gd — gdfxr(SFXRGenerator)로 분수 비트 효과음 6종 생성 (헤드리스 도구)
# 실행: Godot --headless --path . -s res://tools/gen_sfx.gd
# 결과: sounds/wav_tmp/*.wav  → (tools/convert_sfx_ogg.py로 OGG 변환 후 wav_tmp 삭제)
# gdfxr는 편집기 전용 플러그인/원본이므로 웹 빌드에는 변환된 OGG만 포함한다.
extends SceneTree

const ConfigScript := preload("res://addons/gdfxr/SFXRConfig.gd")
const GenScript := preload("res://addons/gdfxr/SFXRGenerator.gd")
const OUT_DIR := "res://sounds/wav_tmp"

func make_cfg(wave_type: int, params: Dictionary) -> Variant:
	var c = ConfigScript.new()
	c.wave_type = wave_type
	for key in params.keys():
		c.set(key, params[key])
	return c

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var gen = GenScript.new()
	var specs := {
		# 별북 두드림 — 낮게 떨어지는 네모파 '둥'
		"drum_hit": make_cfg(ConfigScript.WaveType.SQUARE_WAVE, {
			"p_base_freq": 0.26, "p_freq_ramp": -0.22, "p_duty": 0.5, "p_duty_ramp": 0.0,
			"p_env_attack": 0.0, "p_env_sustain": 0.045, "p_env_punch": 0.55, "p_env_decay": 0.26, "sound_vol": 0.55,
			"p_lpf_freq": 1.0, "p_lpf_resonance": 0.0, "p_hpf_freq": 0.0,
		}),
		# 카운트인 클릭 — 짧고 또렷한 높은 틱
		"count_click": make_cfg(ConfigScript.WaveType.SQUARE_WAVE, {
			"p_base_freq": 0.62, "p_freq_ramp": 0.0, "p_duty": 0.25, "p_duty_ramp": 0.0,
			"p_env_attack": 0.0, "p_env_sustain": 0.025, "p_env_punch": 0.35, "p_env_decay": 0.09, "sound_vol": 0.5,
		}),
		# 놓침 — 낮게 꺼지는 톡
		"miss_tok": make_cfg(ConfigScript.WaveType.SQUARE_WAVE, {
			"p_base_freq": 0.17, "p_freq_ramp": -0.16, "p_duty": 0.5, "p_duty_ramp": 0.0,
			"p_env_attack": 0.0, "p_env_sustain": 0.05, "p_env_punch": 0.15, "p_env_decay": 0.2, "sound_vol": 0.45,
		}),
		# 마디 완성 — 딸깍 + 짧게 올라가는 두 음 아르페지오
		"measure_complete": make_cfg(ConfigScript.WaveType.SQUARE_WAVE, {
			"p_base_freq": 0.34, "p_freq_ramp": 0.05, "p_duty": 0.35, "p_duty_ramp": 0.0,
			"p_arp_mod": -0.42, "p_arp_speed": 0.55,
			"p_env_attack": 0.0, "p_env_sustain": 0.12, "p_env_punch": 0.3, "p_env_decay": 0.3, "sound_vol": 0.5,
		}),
		# 시계탑 종소리 — 길게 울리는 사인파 종
		"bell_chime": make_cfg(ConfigScript.WaveType.SINE_WAVE, {
			"p_base_freq": 0.5, "p_freq_ramp": -0.02, "p_duty": 0.0, "p_duty_ramp": 0.0,
			"p_arp_mod": -0.18, "p_arp_speed": 0.3, "p_pha_offset": 0.1, "p_pha_ramp": 0.0,
			"p_env_attack": 0.0, "p_env_sustain": 0.22, "p_env_punch": 0.25, "p_env_decay": 0.75, "sound_vol": 0.55,
		}),
		# 헛탭 — 봉크(짧게 내려가는 네모파)
		"stray_bonk": make_cfg(ConfigScript.WaveType.SQUARE_WAVE, {
			"p_base_freq": 0.3, "p_freq_ramp": -0.38, "p_duty": 0.5, "p_duty_ramp": 0.0,
			"p_env_attack": 0.0, "p_env_sustain": 0.04, "p_env_punch": 0.45, "p_env_decay": 0.16, "sound_vol": 0.48,
		}),
	}
	var ok := true
	for key in specs.keys():
		var stream: AudioStreamWAV = gen.generate_audio_stream(specs[key], GenScript.WavBits.WAV_BITS_16, GenScript.WavFreq.WAV_FREQ_44100)
		var path := "%s/%s.wav" % [OUT_DIR, str(key)]
		var err := stream.save_to_wav(ProjectSettings.globalize_path(path))
		if err != OK:
			ok = false
			push_error("gdfxr SFX 저장 실패: %s (오류 %d)" % [path, err])
		else:
			print("gdfxr SFX: %s (%.2fs)" % [path, stream.get_length()])
	print("gen_sfx: %s" % ("완료" if ok else "일부 실패"))
	quit(0 if ok else 1)

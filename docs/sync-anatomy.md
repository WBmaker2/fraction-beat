# 오디오 동기화 해부 — 참고 데모 연구 · Conductor · ChiptunePlayer 결정 (Phase 1)

> 작성일: 2026-12-17 · 대상: Godot 4.8 stable / GL Compatibility(WebGL2, 스레드 없음)
> 참고 데모 3종은 `_ref/`에 압축만 풀어 **연구용**으로만 두었고 게임·웹 빌드에는 넣지 않는다(`_ref/.gdignore`, `tools/build_web.py` 제외 목록).

---

## 1. 공식 참고 데모 3종에서 가져온 것

### 1.1 Rhythm Game Demo (Godot Foundation, MIT) — 오디오 클럭 + 1€ 필터

`_ref/rhythm_game/`에서 확인한 줄 번호:

| 파일:줄 | 내용 | 우리 구현에 반영한 곳 |
| --- | --- | --- |
| `globals/one_euro_filter.gd:22-26` | `alpha(rate, cutoff)`: `tau = 1/(2π·cutoff)`, `te = 1/rate`, `α = 1/(1+tau/te)` | `scripts/song_clock.gd` `OneEuroFilter._alpha` |
| `globals/one_euro_filter.gd:29-35` | `dx = (value-last)*rate`, 미분 저역통과 `dx_filter`, `cutoff = min_cutoff + beta·abs(edx)`, 저역통과 `x_filter` | `OneEuroFilter.filter` (초기값은 0 대신 첫 샘플로 리셋해 시작 튐 제거) |
| `globals/one_euro_filter.gd:38-49` | `LowPassFilter.filter`: `α·value + (1-α)·last` | `OneEuroFilter` 내부 `x_lp`/`dx_lp` |
| `game_state/conductor.gd:65-67` | 웹에서 `AudioServer.get_time_since_last_mix()`가 아주 큰 값(언더플로)을 돌려주는 버그 방어 `if last_mix > 1000: last_mix = 0` | `stage.gd _process_play`에서 `last_mix > 1000.0 or last_mix < 0.0 → 0.0` |
| `game_state/conductor.gd:71-82` | 오디오 기준 시각 = `player.get_playback_position() - first_beat_offset + last_mix - output_latency` | `stage.gd`의 `audio_heard` 샘플 → `SongClock.feed()` |
| `game_state/conductor.gd:87-88` | 시스템 기준 시각 = `(ticks_usec/1e6 - begin) * pitch_scale` | `SongClock._system_time` |
| `game_state/conductor.gd:109-110` | **필터는 시각 자체가 아니라 (오디오 시각 − 시스템 시각) 차이에 건다**: `delta = audio - system; filtered = filter(delta, dt); time = system + filtered` | `SongClock.feed` (같은 구조) |
| `game_state/conductor.gd:117-139` | `play()`: 필터를 새로 만들고 `begin = ticks + first_beat_offset + time_to_next_mix + output_latency` | `SongClock.start(now, time_to_next_mix, output_latency)` |
| `game_state/conductor.gd:29-31` | 필터 기본값 `allowed_jitter = 0.1`(cutoff Hz), `lag_reduction = 5`(beta) | `SongClock.DEFAULT_MIN_CUTOFF = 0.1`, `DEFAULT_BETA = 5.0`, `DEFAULT_D_CUTOFF = 0.1` |

### 1.2 Audio BPM Sync Demo (Godot Foundation, MIT)

| 파일:줄 | 내용 | 반영 |
| --- | --- | --- |
| `_ref/bpm_sync/bpm_sync.gd:33` | 사운드 클럭 `pos + get_time_since_last_mix() - get_output_latency() + (1/60)·2프레임` | `stage.gd`의 `audio_heard = get_playback_position() + last_mix - output_latency` (추가 2프레임 보정은 Rhythm 데모식 1€ 필터가 흡수하므로 넣지 않음) |
| `_ref/bpm_sync/bpm_sync.gd:42-47` | 시스템 클럭 시작 보정 `time_delay = time_to_next_mix + output_latency` | `SongClock.start`의 `sys_begin = now + time_to_next_mix + output_latency` |
| `_ref/bpm_sync/bpm_sync.gd:22-30` | 시스템 클럭은 `Time.get_ticks_usec()` 기반 | `stage.gd _now()`가 `Time.get_ticks_usec()/1e6` 주입 |

### 1.3 Guitarrada (Sendo Estúdio, MIT) — 판정·레이턴시 구조 참고

| 파일:줄 | 내용 | 반영 |
| --- | --- | --- |
| `_ref/guitarrada/scripts/manager.gd:44-50` | 오디오/비디오 지연 보정을 별도 값으로 저장(ms 단위, ±한도) | 설정의 `audio_offset_ms`(−150~+250ms, 5ms 단위)로 단순화 |
| `_ref/guitarrada/scripts/settings.gd:11-12, 27-40` | 지연 보정 값을 UI에서 직접 입력·저장 | 설정의 "지연 보정" 슬라이더 + "두드려 보기" 테스트로 대체(자동 측정은 스트레치) |
| `_ref/guitarrada/scripts/latency_assist_control.*` | 클릭-탭으로 지연을 재는 보조 씬 | 설정 패널의 "두드려 보기"(0.6초 간격 클릭 → Space/버튼 탭 → 최근 5회 평균) |

---

## 2. Conductor (스토어 v1.1.4, MIT) 실제 코드 확인

설치 위치: `addons/conductor/` (파일명이 `condcutor.gd`인 것은 원본 그대로). 플러그인을 켜는 대신 `project.godot`의 `[autoload]`에 직접 등록했다:
`Conductor="*res://addons/conductor/condcutor.gd"`. (플러그인 `plugin.gd`는 `add_autoload_singleton`만 한다.)

| 기능 | 실제 코드 (`condcutor.gd`) | 비고 |
| --- | --- | --- |
| 곡 설정 | `set_song(stream, bpm, beats_per_measure, first_beat_offset)` (24-40행) | **`if stream != _stream:`일 때만 초기화**한다. 같은 스트림 객체로 "다시 하기"를 하면 bpm·last_reported_beat 등이 초기화되지 않으므로 `stage.gd _conductor_start()`에서 필드를 직접 초기화한다. |
| 재생 | `play_song_from_beat(beat)` (42행) `play(sec_per_beat*beat)` | 우리는 `Conductor.play(0.0)` 사용 |
| 박 계산 | `_physics_process` (57-67행): `song_position = get_playback_position() + get_time_since_last_mix() + first_beat_offset - output_latency`, `current_beat = song_position/sec_per_beat` | **60Hz 물리 프레임**에서만 갱신. 웹 `last_mix` 언더플로 방어 없음(Rhythm 데모 65-67행과 차이). |
| 신호 | `beat(floori(current_beat))` (70-77행), `beat % beats_per_measure == 0`이면 `measure(current_measure)` (80-87행), `update` (89-93행) | `measure(0)` = 카운트인 마디 시작, `measure(1)` = 첫 연주 마디. |
| 부가 노드 | `ConductedTimer`, `ConductedAnimationPlayer` | 사용하지 않는다. |

### 역할 분담 결정

- **판정(경계 히트 시각)은 `SongClock`이 단독으로 담당**한다. `SongClock.song_time()`은 `_process`에서 1€ 필터로 갱신된 값을 입력 순간에 시스템 시계로 외삽한다. Conductor의 `beat`/`measure`는 **연출 전용**이다:
  - `Conductor.beat` → `stage._on_conductor_beat`: 도레·별북이 박자에 맞춰 살짝 pulse.
  - `Conductor.measure` → `stage._on_conductor_measure`: 시계탑 빛 pulse.
  - 카운트인 클릭 소리 자체는 음원(OGG)의 첫 1마디에 심어 두었다. 화면의 "하나·둘·셋…" 표시와 정지/재개는 `SongFlow.update()`의 `count_tick` 이벤트가 맡는다(둘 다 같은 곡 시각을 보므로 어긋나지 않는다).
- 곡별 Conductor 설정: 1곡 `bpm=96, beats_per_measure=4` · 2곡 `bpm=144, beats_per_measure=6` · 3곡 `bpm=192, beats_per_measure=8` · 4곡 `bpm=96, beats_per_measure=4`(카운트인·연출용). **4곡의 격자 `grid_n=24`는 판정용 계산에만 쓰고 Conductor에는 넘기지 않는다.**
- 연습 모드(0.75배속)는 `Conductor.pitch_scale = 0.75`와 `SongClock.pitch_scale = 0.75`를 함께 써서 박 신호·시계·음원이 같은 비율로 느려진다.

---

## 3. ChiptunePlayer (스토어 v2.0, MIT·AI 고지) 검토와 결정

### 3.1 설치·확인

- zip 안 폴더 이름이 `addons/Reproductor8Bits/`이고 `ChiptuneConfig.MOTOR_PATH`, `plugin_main.gd`의 `preload`, `.tscn`들이 모두 `res://addons/Reproductor8Bits/...` 경로를 하드코딩한다. 그래서 폴더 이름을 바꾸지 않고 `addons/Reproductor8Bits/`로 두었다(이름을 바꾸면 모든 preload가 깨진다).
- 구성: Furnace 트래커 텍스트를 `_parse_furnace_text()`로 읽어 Pulse1·Pulse2·Triangle·Noise·DPCM 5채널을 100% GDScript로 합성(`Scripts/chiptune_player.gd`). 편집기 관리 패널(`ChiptunePanel.tscn`)과 `ChiptuneCore` 오토로드(`Escenas/ChiptunePlayer.tscn`), `res://Partituras/*.tres` 카탈로그가 필요하다.
- 웹에서는 라이브 합성이 막혀 있어(`synth_channel.gd`의 web 분기) **런타임에 전 곡을 RAM으로 베이크**한다(`generar_sonidos()` web 분기 → `_hornear_matematica_a_stream_wav`).

### 3.2 마디 길이 정확도 분석 (코드 근거)

- `_generar_buffer_audio` (229-234행): `local_time_per_step = ticks / fps`, **`frames_per_step = int(local_time_per_step * 44100)`** — 행마다 샘플 수를 `int`로 **버림**한다. `mix_rate = 44100.0` 고정, 스테레오 16-bit 출력.
- 마디 = 2.5초 = 110250 샘플이어야 한다. 16행/마디로 맞추려면 `ticks/fps = 0.15625`가 필요하다.
  - `fps=60`에서는 `ticks=9.375`가 정수가 아니어서 불가능(9/60=0.15 → 0.15625와 −4% 어긋남, 마디당 −100ms).
  - `fps=64, ticks=10`이면 이론상 정확하지만 `int(0.15625×44100)=int(6890.625)=6890` → 마디당 `16×6890=110240` 샘플(정답 110250보다 **−10샘플 = −0.227ms**). 16마디 곡이면 −3.6ms, 게다가 44100Hz 스테레오라 용량도 크다(40초 곡 ≈ 7MB WAV 상당).
- 게임 음악은 **모든 곡이 정확히 같은 2.5초 마디**여야 하고, 노래가 30/40초로 끝날 때 마지막 경계(1)와 음원 끝이 샘플 단위로 맞아야 판정이 깔끔하다. 또 한 곡을 2.5초×N마디로 짧게 만들므로 트래커 16행 표기를 4곡 씩이나 손으로 쓸 필요도 없다.

### 3.3 결정: **채널 구성을 참고해 오프라인 합성(OGG)으로 대체** (asset-guide가 허용한 대체안)

- `tools/gen_music.py`가 ChiptunePlayer와 같은 4채널 음색(Pulse 50% 리드 · Pulse 25% 아르페지오 · Triangle 베이스 · Noise 드럼)을 Python+numpy로 합성한다. 44100Hz에서 정확히 `110250 샘플/마디`로 만들고, FFT로 11kHz 위를 잘라 22050Hz로 절반 다운샘플한 뒤 libsndfile(soundfile)로 OGG Vorbis로 저장한다.
- 리드 멜로디의 음 시작 시각을 `data/songs.json`의 각 마디 **경계(분수 누적합)** 에 정확히 맞춘다 — 음악을 들으면 경계 리듬이 들린다.
- 결과 (`sounds/`):

| 파일 | 재생 시간 | 샘플레이트 | 크기 | 구성 |
| --- | ---: | ---: | ---: | --- |
| `song1.ogg` | **32.500s** (2.5 + 12×2.5) | 22050Hz 모노 | 138.5 KB | 카운트인 4클릭 + 12마디 |
| `song2.ogg` | **42.500s** (2.5 + 16×2.5) | 22050Hz 모노 | 177.8 KB | 카운트인 6클릭(1/6) + 16마디 |
| `song3.ogg` | **42.500s** (2.5 + 16×2.5) | 22050Hz 모노 | 183.7 KB | 카운트인 8클릭(1/8) + 16마디 |
| `song4.ogg` | **42.500s** (2.5 + 16×2.5) | 22050Hz 모노 | 180.1 KB | 카운트인 4클릭 + 16마디 |
| `title_theme.ogg` | 24.000s (8마디 루프) | 22050Hz 모노 | 97.4 KB | 타이틀·곡 선택 배경 |

- **첫 소리(카운트인 1번 클릭) = 0.000s**, 첫 연주 마디 시작(다운비트) = **2.500s**, 마지막 경계(1) = 32.500s/42.500s. `ffprobe`로 5개 파일 길이가 모두 정확히 맞는 것을 확인했고 `tests`의 ChartDB 기대값(32.5/42.5)과도 일치한다.
- `addons/Reproductor8Bits/`는 프로젝트에 **참고용으로만** 남기고 `project.godot`의 `[editor_plugins]`·`[autoload]`에는 넣지 않았으며, `tools/build_web.py`의 `ADDON_IGNORE`로 웹 빌드에서 제외한다. (ChiptunePlayer 크레딧은 `CREDITS.md`·크레딧 화면에 기록)
- 효과음도 같은 방식으로 `addons/gdfxr`의 `SFXRGenerator`를 헤드리스 도구(`tools/gen_sfx.gd`)로 실행해 6종(`drum_hit`, `count_click`, `miss_tok`, `measure_complete`, `bell_chime`, `stray_bonk`)을 WAV로 뽑고 OGG로 변환했다(`tools/convert_sfx_ogg.py`). gdfxr 애드온은 웹 빌드에서 제외된다.

---

## 4. 최종 시계 구조 (구현 요약)

```
[매 프레임 _process]
Conductor.playing ? (get_playback_position() + last_mix - output_latency) : 오디오 끝
   → SongClock.feed(audio_heard, now=ticks_usec/1e6, delta)
        sys  = (now - sys_begin) * pitch_scale            # sys_begin = 시작시각 + time_to_next_mix + output_latency
        diff = audio_heard - sys                           # ±2초 초과 또는 필터값과 0.5초 이상 차이 → 이상 샘플로 무시하고 외삽
        filtered_delta = 1€ 필터(diff, dt)                 # min_cutoff 0.1, beta 5.0, d_cutoff 0.1
        t = sys + filtered_delta - calibration_offset      # calibration_offset = SettingsData.audio_offset_ms/1000
        t = max(t, last_t)                                 # 단조 증가 보장
   → SongFlow.update(t, delta) → 카운트인 클릭·놓침·마디 완성·종료 이벤트
[입력 순간]
   t = SongClock.song_time(now) → SongFlow.tap(t) → 판정(완벽 ±55ms · 좋아요 ±120ms · 헛탭 · 놓침)
[일시정지]
   Conductor.stream_paused = true, paused_stream_time = SongClock.pause()
   재개: 3클릭 카운트다운 → Conductor.stream_paused = false → SongClock.resume(now, paused_stream_time, time_to_next_mix, output_latency)
```

- **지연 보정 부호 규약**: `audio_offset_ms`가 양수(+)이면 소리가 늦게 들리는 기기로 보고 판정 시계에서 그만큼 **뺀다**(`t = raw − offset`). 설정의 "두드려 보기"는 클릭 후 두드린 지연의 평균을 그대로 보정값(+)으로 넣는다.
- 단위 테스트: `tests/test_song_clock.gd`(56개) — 1€ 필터 지터 감소·±20ms 지터에서 오차 절반 이하, 단조 증가, 이상 샘플 무시, 보정 +120ms/−50ms, 0.75배속, 카운트인 위치(`locate_at`), 일시정지→재개 이어짐.
- 웹 빌드에서 추가 확인: `stage.gd`가 매 프레임 `Conductor.playing`을 확인해 오디오가 끝난 뒤(여운 0.625초)에는 `SongClock.feed_extrapolated(now)`로 시스템 시계만으로 이어 간다. 브라우저에서 1곡을 끝까지 진행시켜 결과 화면(정확도·별·다시 하기)이 정상 표시되는 것을 확인했다(`docs/final-evidence.md`).

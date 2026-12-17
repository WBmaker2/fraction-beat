# 기술 설계 — 분수 비트: 박자 속 분수 (Fraction Beat)

> 대상: Godot 4.8 stable (GL Compatibility) / PC 웹 + 태블릿 가로 / GDScript
> 코어 에셋: **Conductor**(음악 동기화) · **ChiptunePlayer**(8비트 작곡) · **gdfxr**(효과음) · **Playful Inputs UI Kit**(입력 안내) + 공식 참고 데모 **Rhythm Game Demo / Audio BPM Sync Demo / Guitarrada**
> 선행 프로젝트(둘 다 구현·배포 완료): `/Volumes/ External Drive 256G/Dev2/godot/fraction-gems/` · `/Volumes/ External Drive 256G/Dev2/opencode/fractional-spire/` — `feel.gd`·`user_settings.gd`·`scene_transition.gd`·`orientation_guard.gd`·`ui_kit.gd`·`tools/build_web.py`·`tests/*.gd` 패턴을 복사·개조해 재사용
> 작성일: 2026-12-17 · 상태: 설계 완료, 구현 전

---

## 1. 기술 목표

| 항목 | 목표 |
| --- | --- |
| 엔진 | Godot 4.8 stable (`/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot`) |
| 렌더러 | GL Compatibility (WebGL2, 스레드 없음) |
| 해상도 | 기준 1280×720, stretch `canvas_items` + `expand`. 가로 전용(세로는 `OrientationGuard` 재사용 회전 안내) |
| 프레임 | 태블릿 웹 60fps 목표, 최소 30fps. 판정선(수직선)은 프레임과 무관하게 오디오 시계 기반 |
| 빌드 크기 | 원본 PCK 3MB 이하, gzip 전체 10.5MB 이하(wasm gzip 약 9MB 포함) 목표 |
| 오디오 지연 보정 | 설정에서 −150ms ~ +250ms 슬라이더, `user://` 저장. 기본 0ms |
| 입력 | 키보드 `Space`·`J`·`F`·`D`·`K`(두드리기), 마우스 클릭(별북), 터치(별북 영역), `Esc` 일시정지, `M` 음소거. 메뉴: 클릭/탭/←→+Enter |
| 언어 | 한국어. 한글은 Noto Sans KR 서브셋(`tools/build_web.py` 재사용) |
| 저장 | `user://fraction_beat_save.json`(기록·해금·도감) + `user://fraction_beat_prefs.cfg`(접근성·지연 보정) + `user://settings.cfg`(Settings Menu Lite) |
| 네트워크 | 없음. 계정·광고·분석·외부 링크 없음 |
| 금지 기술 | C#/.NET, GDExtension, Forward+ 전용 효과(Lit·3D 컴포지터), WAV 대용량 음악 번들 |

---

## 2. 프로젝트 구조 (목표)

```
fraction-beat/
├─ project.godot
├─ export_presets.cfg            # Web (threads off)
├─ README.md · CHANGELOG.md · CREDITS.md
├─ docs/                         # 설계·계획·기록 (이 폴더)
├─ addons/
│  ├─ conductor/                  # Conductor (MIT, 11KB) — 오토로드 Conductor
│  ├─ chiptune_player/            # ChiptunePlayer (MIT, 41KB, AI 고지) — 4곡 작곡
│  ├─ gdfxr/                      # gdfxr (MIT) — 효과음 생성(편집기 전용, 빌드 제외 가능)
│  ├─ saltmire_spark/ · saltmire_juice/ · (선택) saltmire_trail/
│  ├─ godotx_label_up/ · pulselite_ui/ · settings_menu/
│  └─ (선택) fancy_styleboxes/
├─ art/
│  ├─ icons/                      # @icons에서 고른 SVG(별·설정·일시정지·잠금 등)
│  └─ inputs/                     # Playful Inputs UI Kit에서 고른 입력 아이콘(스페이스·터치 등) 몇 장
├─ data/
│  ├─ songs.json                  # 4곡: grid_n·bpm·beats·bar_seconds·눈금 라벨·teach_guide_bars·measures[]
│  ├─ updates.json                # 업데이트 내역(기존 프로젝트 패턴)
│  └─ recipes_master.json         # 마디 도감 표시용 메타(선택; songs.json에서 파생 가능)
├─ sounds/
│  ├─ song1~4.(ogg|wav)           # ChiptunePlayer(또는 직접 합성) 오리지널 4곡
│  └─ sfx_*.sfxr / *.ogg          # gdfxr 생성 효과음 + 대화/블립
├─ shaders/universal_transition.gdshader
├─ scenes/
│  ├─ main.tscn                   # 진입(타이틀) 또는 라우터
│  ├─ title.tscn                  # 타이틀(시작·악보 선택·마디 도감·설정·크레딧·업데이트 내역)
│  ├─ song_select.tscn            # 4곡 카드(제목·격자·최고 별·잠금·연습/도전)
│  ├─ stage.tscn                  # 리듬 무대(수직선·악보·별북·도레·HUD·판정·오버레이)
│  ├─ settings.tscn · credits.tscn
│  └─ overlays/                   # pause, result, recipe_book(마디 도감)
├─ scripts/
│  ├─ frac.gd                     # class_name Frac — gcd·eq·cmp·add·sub·mul·simplify·to_text(세로형 표시 문자열)
│  ├─ judge_rules.gd              # class_name JudgeRules — 경계 계산·빈칸 풀이·판정 창·헛탭·정확도·별·격자 오차
│  ├─ chart_db.gd                 # class_name ChartDB — songs.json 로더·검증(합=1, grid_n 약수, ? 1개 이하 등)
│  ├─ song_clock.gd               # class_name SongClock — 오디오 재생 위치 기반 곡 시각(+1€ 필터 평활)
│  ├─ song_flow.gd                # 곡 세션 상태: ready → count_in → playing → finished → result
│  ├─ stage.gd                    # 무대 컨트롤러(입력·판정·마디 진행·연출 호출)
│  ├─ ruler_view.gd               # 수직선(0~1) 눈금·재생헤드·조각 채움·경계 고스트/탭 오차 표시
│  ├─ recipe_view.gd              # 악보 식 표시(분수 세로형·? 박스·현재/다음 마디 하이라이트)
│  ├─ drum.gd                     # 별북(코드 벡터·누름/파문·히트 이펙트)
│  ├─ dore.gd                     # 리듬 요정 도레(코드 벡터: idle·think·cheer·worry)
│  ├─ backdrop.gd                 # 별빛 시계탑·광장 배경(별·시계 바늘·종)
│  ├─ feel.gd                     # Spark·GodotxLabelUp·Juice·PulseLiteUI 유일 호출 지점(선행 프로젝트 패턴)
│  ├─ audio.gd                    # BGM/SFX 버스·첫 입력 언락·곡 재생(오디오 스트림)
│  ├─ title.gd · song_select.gd · result_panel.gd · recipe_book.gd
│  ├─ user_settings.gd            # SettingsData(움직임 줄이기·글자 크기·음소거·지연 보정·고대비)
│  ├─ save_game.gd                # class_name SaveGame — 기록·해금·도감 저장/복원
│  ├─ scene_transition.gd · ui_kit.gd · pulse_ring.gd · orientation_guard.gd · credits_panel.gd
│  └─ (선택) high_contrast_overlay.gd
├─ tests/
│  ├─ test_frac_ops.gd · test_chart_db.gd · test_judge_rules.gd · test_song_clock.gd
│  └─ test_save_game.gd · test_run_flow.gd · (선택) test_ui_regression.gd
├─ tools/build_web.py · deploy_pages.sh · qa_smoke.sh   # 선행 프로젝트 복사·개조
└─ build/web/
```

---

## 3. 화면 흐름

```
title.tscn ──(시작)──▶ song_select.tscn ──(곡 선택: 일반/연습)──▶ stage.tscn
   │                        │                                      │
   ├─ 마디 도감 모달           ├─ 잠금 곡(앞 곡 ★1 필요)              ├─ (일시정지) Esc → 계속·다시 하기·설정·곡 선택
   ├─ settings.tscn          └─ 뒤로 → title.tscn                 ├─ (곡 종료) 결과 오버레이: 별·정확도·어긋난 박자
   ├─ credits.tscn                                              │        ├─ 다시 하기(2초) → stage 재시작
   └─ 업데이트 내역 모달                                           │        ├─ 다음 곡(해금 시) → stage
                                                                  │        └─ 곡 선택 → song_select
                                                                  └─ (일시정지 해제) 3클릭 카운트다운 후 재개
```

- 1곡은 타이틀 "시작"에서 곡 선택 없이 바로 1곡으로 보내도 되고, 곡 선택에서 고르게 해도 된다(권장: 시작 → 곡 선택, 1곡 카드에 포커스).
- `stage.tscn` 하나를 곡 데이터(`ChartDB.get_song(id)`)로 재사용. 곡 전환은 `scene_transition.gd`+`universal_transition.gdshader`(선행 프로젝트 복사).
- 결과·일시정지는 `stage.tscn`의 CanvasLayer 오버레이로 두어 재시작이 2초 안에 끝나게 한다.

---

## 4. 데이터 모델

### 4.1 분수 (`scripts/frac.gd`, class_name `Frac`)

선행 프로젝트 `frac.gd`를 확장한다(정수 연산만, 부동소수 비교 금지).

```gdscript
class_name Frac

static func gcd(a: int, b: int) -> int:
    a = abs(a); b = abs(b)
    while b != 0:
        var t := b; b = a % b; a = t
    return a if a != 0 else 1

static func simplify(num: int, den: int) -> Dictionary:
    var g := gcd(num, den)
    return {"num": num / g, "den": den / g}

static func add(a_num: int, a_den: int, b_num: int, b_den: int) -> Dictionary:
    var n := a_num * b_den + b_num * a_den
    var d := a_den * b_den
    var g := gcd(n, d)
    return {"num": n / g, "den": d / g}

static func sub(a_num: int, a_den: int, b_num: int, b_den: int) -> Dictionary:
    var n := a_num * b_den - b_num * a_den
    var d := a_den * b_den
    var g := gcd(abs(n), d)
    return {"num": n / g, "den": d / g}

static func cmp(a_num: int, a_den: int, b_num: int, b_den: int) -> int:
    var lhs := a_num * b_den
    var rhs := b_num * a_den
    return 0 if lhs == rhs else (1 if lhs > rhs else -1)

static func eq(a_num: int, a_den: int, b_num: int, b_den: int) -> bool:
    return a_num * b_den == b_num * a_den

# 표시: 1/1 → "1", 5/4 → "1과 1/4" (improper_hint면 "1과 1/4 (5/4)")
static func to_text(num: int, den: int, improper_hint: bool = false) -> String:
    if den == 1: return str(num)
    var whole := num / den
    var rem := num % den
    if whole > 0 and rem > 0:
        var s := "%d와 %d/%d" % [whole, rem, den]
        if improper_hint:
            s += " (%d/%d)" % [num, den]
        return s
    return "%d/%d" % [num, den]
```

> UI의 세로형 분수 표시는 `frac_view.gd`(분자/가로선/분모를 세로 배치로 그리는 작은 컴포넌트)로 그린다. 문자열 `to_text`는 결과·피드백·도감 문구용.

### 4.2 곡 데이터 (`data/songs.json`)

```json
{
  "version": 1,
  "bar_seconds": 2.5,
  "songs": [
    {
      "id": "song-1",
      "title": "반달 행진",
      "subtitle": "1/2와 1/4의 행진",
      "grid_n": 4,
      "bar_seconds": 2.5,
      "bpm": 96,
      "beats_per_measure": 4,
      "count_in_beats": 4,
      "tick_labels": [{"tick": 0, "text": "0"}, {"tick": 1, "text": "1/4"}, {"tick": 2, "text": "1/2"},
                      {"tick": 3, "text": "3/4"}, {"tick": 4, "text": "1"}],
      "show_ticks": true,
      "teach_guide_bars": 2,
      "audio": "res://sounds/song1.ogg",
      "measures": [
        {"recipe": [[1, 2], [1, 2]]},
        {"recipe": [[1, 2], [1, 2]]},
        {"recipe": [[1, 2], [1, 4], [1, 4]]},
        {"recipe": [[1, 4], [1, 4], [1, 2]]}
      ]
    }
  ]
}
```

- `recipe` 항목: `[num, den]` 또는 `null`(빈칸 `?`, 마디당 최대 1개).
- `grid_n`: 곡 격자 칸 수(= 분모들의 LCM). `grid_n=4, 6, 8, 24` (1~4곡). `tick_labels`: 라벨을 붙일 눈금 인덱스(0..grid_n). `show_ticks=false`면 0·1 외 눈금을 그리지 않는다.
- `teach_guide_bars`: 앞에서 몇 마디까지 고스트 경계 가이드를 보여 줄지(1곡 2, 2·3곡 1, 4곡 0).
- `bpm`·`beats_per_measure`는 카운트인·Conductor용. 곡 4는 `bpm=96, beats_per_measure=4`(카운트인 4박)에 `grid_n=24`(악보 계산용 격자).
- `ChartDB` 검증(로더에서 `push_warning` 후 불량 곡은 로드 거부 또는 기본값): 레시피 합 = 1(정확히 `Frac.add` 누적 결과 1/1), 모든 분모가 `grid_n`의 약수, `?` 1개 이하, 조각 수 1~8, `null`만으로 된 마디 금지, 빈칸의 해(`1 − 합`)가 양수이고 분모가 `grid_n`의 약수, `grid_n`이 2 이상.

### 4.3 세이브

```json
{
  "version": 1,
  "songs": {
    "song-1": {"best_stars": 3, "best_accuracy": 98.4, "best_combo": 31, "full_combo": true, "clears": 4, "best_accuracy_practice": 0.0},
    "song-2": {"best_stars": 1, "best_accuracy": 76.2, "best_combo": 14, "full_combo": false, "clears": 1}
  },
  "unlocked": ["song-1", "song-2"],
  "mastered_recipes": {
    "song-1#2": {"recipe": "1/2+1/4+1/4=1", "perfect_measure": false},
    "song-2#3": {"recipe": "1/2+1/3+1/6=1", "perfect_measure": true}
  },
  "blank_first_try": {"song-4#5": true}
}
```

- `mastered_recipes` 키 = `"song-id#measure-index"`(0-based). 일반 모드에서 그 마디를 "한 마디 완성"하면 등록. 도감 화면은 곡별 악보 목록에 발견/미발견 표시.
- `blank_first_try`: 4곡 빈칸 마디를 첫 도전에서 정확히 쳤는지(전이 측정).
- 저장 시점: 곡 결과 직후, 도감 등록 직후, 설정 변경 직후.
- 손상 JSON은 `push_warning` 후 기본값 복구(선행 프로젝트 `save_game.gd` 패턴 복사).

---

## 5. 핵심 알고리즘 (`scripts/judge_rules.gd`, class_name `JudgeRules` — 순수 함수, 테스트 대상)

### 5.1 경계·빈칸 계산

```gdscript
# recipe: [[num,den] | null, ...]  → 반환: {"ok": bool, "error": String,
#   "solved": [[num,den], ...], "boundaries": [[num,den], ...], "blank_index": int}
# boundaries[i] = f1 + ... + f_{i+1} (기약분수). 마지막은 항상 1/1.
static func boundaries(recipe: Array, grid_n: int) -> Dictionary:
    ...
# null이 있으면 missing = 1 - sum(known); 양수·격자 약수 검사.
```

경계 → 시각(초, 마디 로컬): `t = (num / den) * bar_seconds` (표시·판정용 float 변환은 여기서만; 비교는 정수 분수로).

### 5.2 판정

```gdscript
# 오차(ms)와 창(상수)으로 판정 등급
const PERFECT_MS := 55.0
const GOOD_MS := 120.0

static func judge_delta(delta_ms: float) -> String:
    var a := absf(delta_ms)
    if a <= PERFECT_MS: return "perfect"
    if a <= GOOD_MS: return "good"
    return "none"

# 두드린 마디 로컬 시각 p(0..1)을 가장 가까운 격자 칸으로: tap_tick = round(p * grid_n)
static func tap_tick(p: float, grid_n: int) -> int:
    return clampi(int(round(p * grid_n)), 0, grid_n)

# 격자 칸 오차(양수=늦음, 음수=이름). 예: 3/8 경계(tick 3)를 1/4(tick 2)에서 → -1칸
static func tick_error(tap_tick: int, target_tick: int) -> int:
    return tap_tick - target_tick
```

- 경계의 격자 인덱스: `boundary_tick = num * grid_n / den` (정확히 나누어떨어짐; 검증됨).
- 한 마디 판정 상태(무대에서 관리): `next_index`(아직 판정하지 않은 경계 중 가장 앞), 경계별 결과 배열.
- 입력 시: 후보 = 아직 판정 안 된 경계 중 오차 최소. `|delta| ≤ GOOD_MS` → perfect/good. 아니면 **헛탭**: 가장 가까운 경계(또는 다음 경계)와 `tap_tick − target_tick`으로 "N칸 이르게/늦게" 문구 생성.
- 시간 경과: 다음 경계 시각 + `GOOD_MS`를 넘기면 **놓침** 처리(그 경계 인덱스로 고스트 표시).

### 5.3 정확도·별

```gdscript
# (2026-12-17 구현 조정: STRAY_PENALTY = 20 → 80. 우회 1 실측 근거는 docs/phase3-gate.md §1)
static func accuracy_percent(perfect: int, good: int, stray: int, total_boundaries: int) -> float:
    if total_boundaries <= 0: return 0.0
    var v := float(100 * perfect + 70 * good - 20 * stray) / float(100 * total_boundaries) * 100.0
    return maxf(0.0, snappedf(v, 0.1))

static func stars_for(accuracy: float) -> int:
    if accuracy >= 95.0: return 3
    if accuracy >= 85.0: return 2
    if accuracy >= 70.0: return 1
    return 0
```

- "마디 완성" = 그 마디의 모든 경계가 perfect/good. "완벽한 마디" = 모두 perfect.
- 풀콤보 = 곡의 모든 경계가 perfect/good, 헛탭 0.

### 5.4 곡 시계 (`scripts/song_clock.gd`, class_name `SongClock`)

- **기준:** 오디오 재생 위치. `AudioStreamPlayer`의 `get_playback_position()` + `AudioServer.get_time_since_last_mix()` − `AudioServer.get_output_latency()` − `calibration_offset` − `first_beat_offset` + `start_offset`.
- **지터 평활:** 공식 **Rhythm Game Demo**(Godot Foundation, MIT, Compatibility)가 쓰는 **1€ 필터(One Euro Filter)** 방식을 참고해 구현(`song_clock.gd`). 프레임 사이는 직전 속도(1.0배)로 외삽하고, 오디오 위치 샘플로 보정. 단조 증가 보장(`max(prev, value - epsilon)`).
- **시각 → 마디/로컬 위치:** `t = song_time - count_in_seconds - bar_index * bar_seconds`; `p = t / bar_seconds`. 판정은 입력 이벤트 순간의 `SongClock.song_time()`으로 계산.
- **일시정지:** `AudioStreamPlayer.stream_paused = true`, `SongClock` 정지. 재개 시 3클릭 카운트다운 뒤 오디오·시계 재동기(간단히 `seek` 불필요 — 일시정지 위치에서 재생).
- **Conductor 사용:** `Conductor.set_song(stream, bpm, beats_per_measure, first_beat_offset)`으로 박·마디 신호를 받아 **카운트인 클릭·마디 시작 연출·배경 박자 펄스**에 사용. 곡 4처럼 격자가 24인 경우 Conductor는 4박(96 BPM) 기준으로 두고, **경계 판정은 SongClock**이 담당. Conductor의 신호 정밀도가 60fps에서 충분한지 Phase 1에서 확인하고, 박자 연출은 `SongClock`의 마디 경계 계산으로 대체해도 된다(결정 내용을 `docs/sync-anatomy.md`에 기록).
- **입력 지연 보정:** 설정 `audio_offset_ms`를 `SongClock` 보정값에 반영(양수 = 소리가 늦게 들리는 기기에서 판정을 뒤로). 설정 화면에서 "두드려 보기" 테스트로 감 잡기(자동 보정은 스트레치).

### 5.5 곡 세션 흐름 (`song_flow.gd` / `stage.gd`)

```
ready(곡 데이터 로드·오디오 준비·첫 입력 언락)
 → count_in (1마디 4클릭, 도레 "준비!")
 → playing (마디 0..N-1: 수직선 진행, 입력 판정, 마디 완성/실패 피드백)
      ├─ 일시정지(Esc): 정지 → 계속(3클릭 후 재개)/다시 하기/설정/곡 선택
      └─ 마지막 마디 종료 + 여운 0.6초 → finished
 → result (별·정확도·콤보·어긋난 박자 요약·도감 등록·세이브)
      ├─ 다시 하기 → stage 재시작(같은 곡)
      ├─ 다음 곡(★1 이상 & 다음 곡 존재) → 다음 곡 stage
      └─ 곡 선택 → song_select
```

- **헛탭/놓침 카운트:** `stray_total`, `miss_total`, 경계별 결과(perfect/good/miss). 결과 요약의 "가장 많이 어긋난 박자"는 (경계 분수 라벨, 방향, 칸 수)별 횟수를 집계해 상위 1~2개.
- **곡 종료:** 마지막 경계(마지막 마디의 1)가 판정(또는 놓침)된 뒤 `bar_seconds*0.25` 여운을 두고 결과.

---

## 6. 에셋 연결 지점 (상세 사용법은 [asset-guide.md](asset-guide.md))

| 시점 | 호출(예) | 에셋 |
| --- | --- | --- |
| 곡 시작·카운트인·박 신호 | `Conductor.set_song(stream, bpm, 4, 0)`, 박/마디 신호 연결 | Conductor |
| 곡 음원 | `ChiptunePlayer`로 합성한 4곡(또는 직접 합성 OGG)을 `AudioStreamPlayer`로 재생 | ChiptunePlayer |
| 경계 완성·판정 문구 | `GodotxLabelUp.show(수직선 위 좌표, "완벽!", 스타일)`, `"1/2 채움!"`, `"3/8보다 1/8 일찍!"`, `"콤보 ×12"` | GodotX Label Up |
| 경계 히트·마디 완성 | `Spark.at(경계_노드, "pickup")`, 마디 완성 `confetti` | Saltmire Spark |
| 놓침·헛탭 | 작은 흔들림(배경/별북만), 별북 어두워짐, `Spark` 미사용 | Saltmire Juice |
| 풀콤보·마디 완성 카메라 펄스 | 배경/별북만 살짝 줌(수직선·판정선은 고정, 움직임 줄이기면 끔) | JuiceCam(선택) |
| 완벽 마디 잔상(선택) | "완벽한 마디!" 별가루에만 소량 | Saltmire Trail(선택) |
| 버튼·보상·해금 | `PulseLiteUI.wire_buttons(self)`, `play("coin_pickup" / "reward" / "level_up" / "button_click")` | PulseLite UI Sounds |
| 효과음(두드림·카운트 클릭·놓침·종소리) | gdfxr로 만든 `.sfxr`/추출음 | gdfxr |
| 타이틀·곡 선택·무대 전환 | ColorRect + `shaders/universal_transition.gdshader`(선행 프로젝트 복사) | Universal Transition Shader |
| 입력 안내(스페이스·터치)·설정 아이콘 | `art/inputs/`에 고른 입력 아이콘, `art/icons/`에 @icons SVG | Playful Inputs UI Kit, @icons |
| 설정 | `SettingsManager`(볼륨·전체화면·VSync) + `user_settings.gd`(움직임 줄이기·글자 크기·음소거·지연 보정) | Settings Menu Lite |
| 결과 패널(선택) | Fancy StyleBoxes | Fancy StyleBoxes |
| 웹 내보내기 | `tools/build_web.py`(런타임만 클린 복사·Noto Sans KR 서브셋) + (선택) Greenlight·Web Export Optimizer·Web Export Doctor | 웹 도구 4종(선택) |

```gdscript
# scripts/feel.gd (선행 프로젝트 패턴 — 플러그인 API를 직접 부르는 유일한 파일)
extends Node

func judge_pop(world_pos: Vector2, text: String, perfect: bool = true) -> void:
    GodotxLabelUp.show(world_pos, text, null)
    if not SettingsData.reduced_motion:
        Spark.burst(world_pos)

func measure_complete(world_pos: Vector2) -> void:
    if not SettingsData.reduced_motion:
        Spark.burst(world_pos)
        # Juice 실제 함수명은 설치 후 확인해 이 래퍼에서만 호출
```

---

## 7. 접근성·입력·설정

| 항목 | 구현 |
| --- | --- |
| 키보드 | `Space`·`J`·`F`·`D`·`K`: 두드리기, `Esc`: 일시정지, `M`: 음소거, 곡 선택 ←→+Enter |
| 마우스/터치 | 별북 영역(화면 하단 약 35%, 최소 300×180px) 클릭·탭 = 두드리기. 버튼 44~48px↑ |
| 오디오 지연 보정 | 설정 슬라이더 −150~+250ms(5ms 단위, 기본 0). "두드려 보기" 테스트 UI. 저장·복원 |
| 색각 | 판정은 문구+아이콘+색(완벽 금색, 좋아요 민트, 놓침 주홍) 병기. 수직선 경계는 색+고스트 표시 |
| 움직임 줄이기 | 배경 흔들림·파티클·카메라 펄스·트레일·별가루 끔. 판정 문구·수직선 채움은 유지 |
| 글자 크기 | UI 배율 3단계(0.9/1.0/1.15). 악보 분수·수직선 라벨은 최소 28px 유지 |
| 소리 | Master/Music/SFX 볼륨, 음소거 토글, 설정 저장 |
| 일시정지 | 언제든 Esc/버튼. 재개 시 3클릭 카운트다운 |
| 한글 텍스트 | 가장 긴 문구: "7/8 경계보다 1/8 늦게 치려 했어요 — ? = 5/8!" 줄바꿈·폭 테스트 |
| 광과민 | 번쩍임은 초당 3회 미만·부드러운 파문 위주. 움직임 줄이기에서 확실히 제거 |

---

## 8. 웹 빌드 설정

- Export Preset: **Web** · Variant `web_nothreads`(스레드 끔) · Export Path `build/web/index.html`.
- 선행 프로젝트의 `tools/build_web.py`를 복사·개조: 런타임만 클린 복사, 테스트·문서·개발 도구(godot_ai 등)·에디터 전용(gdfxr 편집기 패널 등) 제외, **Noto Sans KR 글자 서브셋**, `index.html lang="ko"`, 크기 리포트. 선행 프로젝트에서 PCK 1.1~1.2MB·gzip 전체 10.1~10.2MB를 달성한 방식을 따른다.
- 오디오: 곡 4개는 OGG(또는 ChiptunePlayer 웹 사전 베이크 결과물)로 총 0.5~1MB 이내. WAV·대용량 음악 팩 금지.
- 확인: `cd build/web && python3 -m http.server 8765 --bind 127.0.0.1` → 브라우저(ego-browser)에서 오디오 언락·재생·판정 확인.
- (선택) Greenlight로 웹 프리셋 점검, Web Export Optimizer로 용량 분석, Web Export Doctor로 200/500MB 제한 검사.
- 웹 오디오 지연: 브라우저·기기마다 `AudioServer.get_output_latency()`가 다르므로 설정의 지연 보정 안내 문구를 넣는다.

---

## 9. 테스트 전략

**규칙 단위 테스트 (`tests/*.gd`, headless SceneTree 스크립트):**

- `test_frac_ops.gd`: `add/sub/cmp/eq/mul/simplify/to_text` — `add(1,2,1,3)=5/6`, `sub(1,1,1,8)=7/8`, `to_text(5,4)="1과 1/4"` 등 40개 이상.
- `test_chart_db.gd`: 4곡 로드, 곡별 마디 수(12/16/16/16), 모든 레시피 합=1, 분모가 grid_n 약수, `?` 마디 해(1곡 —, 2곡 —, 3곡 —, 4곡 `1/2, 5/8, 1/3, 1/6, 1/2`)와 경계 목록이 [level-plan.md](level-plan.md) 표와 일치, 눈금 라벨·teach_guide_bars 값.
- `test_judge_rules.gd`: `judge_delta` 경계(±55/±120ms), `boundaries` (`1/2+1/4+1/4`→1/2,3/4,1 / `1/4+null+1/8`→해 5/8·경계 1/4,7/8,1 / `?+1/3+1/3`→1/3,2/3,1), `tap_tick`·`tick_error`(8칸 격자에서 3/4 경계 tick 6을 5/8 tick 5에서 쳤다면 −1칸 = 1/8 이르게), `accuracy_percent`·`stars_for` 경계값(69.9→0, 70→1, 85→2, 95→3), 헛탭 −20%p, 0 미만 클램프.
- `test_song_clock.gd`: 주입한 가짜 재생 위치 배열로 평활·단조 증가·보정 offset·카운트인 오프셋 검증(오디오 없이 순수 함수부 분리).
- `test_save_game.gd`: 라운드트립, 별·해금·도감·빈칸 첫 성공 저장, 손상 JSON 복구, 연습 결과는 기록 미반영.
- `test_run_flow.gd`: 곡 세션 상태 전이(count_in→playing→finished→result), 마디 완성 판정(perfect/good만), 빈칸 마디 정답 표시, 결과 "가장 많이 어긋난 박자" 집계, 해금 규칙(★1).
- (선택) `test_ui_regression.gd`: 선행 프로젝트처럼 실제 무대 노드의 주요 라벨·버튼·상태를 검증.
- 실행 예:
  ```bash
  "/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_judge_rules.gd
  ```
- **수동 QA:** [playtest-script.md](playtest-script.md) — 시작→1곡 카운트인→첫 경계 완벽→마디 완성→헛탭/놓침 피드백→2곡 1/3→3곡 3/8→4곡 빈칸→결과 별·해금→일시정지→음소거→reduced motion→지연 보정→새로고침 후 기록 유지.

---

## 10. 알려진 위험과 확인 필요 항목

| 위험/미확인 | 대응 |
| --- | --- |
| 웹 오디오 재생 위치 지터(판정 흔들림) | 공식 **Rhythm Game Demo**의 1€ 필터·`AudioServer` 기반 클럭 참고. `SongClock` 단위 테스트 + Phase 2에서 실제 브라우저 판정 로그로 확인. 프레임 delta 누적 금지 |
| Conductor·ChiptunePlayer 4.8/웹 동작 | 둘 다 4.0–4.x 표기. Phase 1에서 설치·합성·박 신호·웹 사전 베이크 확인. ChiptunePlayer가 원하는 BPM·마디 정렬을 못 하면 **직접 합성한 OGG 4곡**으로 대체(선행 프로젝트 `audio.gd` 방식)하고 이유 기록 |
| 곡 4의 24격자와 Conductor 박 불일치 | Conductor는 4박(96 BPM) 카운트인·연출용, 판정·경계는 `SongClock`+`grid_n=24`. Phase 1 `docs/sync-anatomy.md`에 결정 기록 |
| 판정 창이 너무 빡빡/느슨 | ±55/120ms에서 시작, 플레이테스트로 조정(웹·태블릿 지연 고려). 결과에 완벽/좋아요/놓침 분포 |
| "분수 없이도 리듬으로 풀리는 것 아닌가" | 경계 사전 표시 없음·헛탭 페널티·연습 모드 분리(계약 §4). Phase 6에서 "악보를 안 보고 친 경우" 정확도 관찰 |
| 헛탭 페널티로 좌절 | 곡 도중 강제 실패 없음. 결과 요약에 "가장 많이 어긋난 박자"와 정답 경계 표시. 연습 모드 제공. −20%p는 조정 가능 |
| 태블릿 터치 지연·멀티터치 | 단일 탭만 사용, 별북 영역 크게. 터치 지연은 설정 보정으로 흡수 |
| 한글 글꼴·분수 세로 표시 | Noto Sans KR 서브셋 + `frac_view.gd` 커스텀 드로잉(숫자·가로선). 웹 캡처로 확인 |
| Playful Inputs UI Kit 25.68MB | 통째로 넣지 않고 필요한 SVG 몇 장만 `art/inputs/`에 복사. CC0 |
| gdfxr 산출물 형식 | `.sfxr`(약 100바이트)는 런타임 리소스로 못 쓸 수 있음 → 편집기에서 생성한 소리를 WAV로 저장·OGG 변환 후 빌드 포함, gdfxr 자체는 빌드 제외 가능 |
| AI 고지 에셋 | ChiptunePlayer, Saltmire Spark/Juice/Trail, GodotX Label Up, PulseLite, Settings Menu Lite, gdfxr(아니오) 등 — `CREDITS.md`·크레딧 화면에 기록. PulseLite 소리 CC BY 4.0 문구 필수 |
| 웹 자동재생 정책 | "시작" 입력에서 오디오 언락(선행 프로젝트 `audio.gd` 패턴) |
| 4.8에서 Guitarrada 템플릿 | 참고용(4.5+). 직접 실행해 구조만 연구하고 우리 프로젝트에 통째로 넣지 않는다 |

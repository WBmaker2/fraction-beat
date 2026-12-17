# 에셋 가이드 — 분수 비트: 박자 속 분수

> 이 게임에서 쓰는 에셋 스토어 에셋의 **역할·설치·사용법·라이선스**를 한곳에 정리한 문서입니다.
> 스토어 정보는 2026-12-15 카탈로그 스냅샷 기준([카탈로그 README](../../../godot/godot-asset-store/README.md)). 정확한 함수 인자는 **설치 후 각 애드온의 README/스크립트에서 한 번 더 확인**합니다.
> 작성일: 2026-12-17

---

## 0. 공통 설치 절차 (모든 플러그인 공통)

1. 스토어 페이지에서 **Download** → zip 저장 → 풀기.
2. zip 안의 `addons/<플러그인>/` 폴더를 내 프로젝트 `res://addons/`에 복사한다.
   - 결과가 `res://addons/conductor/plugin.cfg` 구조여야 한다. `addons/addons/...`가 되면 한 겹 빼기.
3. Godot: `Project → Project Settings → Plugins` 탭에서 해당 플러그인 **On**.
4. `Project → Project Settings → Globals(Autoload)` 탭에서 오토로드 이름(`Conductor`, `Spark`, `Juice`, `GodotxLabelUp`, `PulseLiteUI` 등)이 등록됐는지 확인한다.
5. 코드에서 호출 → **F5 실행**으로 눈으로 확인한다. **한 번에 하나씩.**
6. 크레딧 기록: `CREDITS.md`와 크레딧 화면에 에셋 이름·제작자·라이선스·URL을 적는다.

> **환경 주의:** GL Compatibility(웹)다. C# 전용, GDExtension, Forward+ 전용(Lit, 3D 컴포지터)은 쓰지 않는다.
> **선행 프로젝트 재사용:** `fraction-gems`·`fractional-spire`에서 이미 쓴 에셋은 같은 방식으로 설치하고, `scripts/feel.gd`·`user_settings.gd`·`scene_transition.gd`·`shaders/universal_transition.gdshader`·`ui_kit.gd`·`pulse_ring.gd`·`orientation_guard.gd`·`credits_panel.gd`·`audio.gd`·`tools/build_web.py`·`tools/qa_smoke.sh`·`tests/*.gd`를 복사·개조해 시작한다.

---

## 1. 에셋 한눈에 보기

| 구분 | 에셋 | 역할 | 라이선스 | Godot | 크기 | AI 고지 |
| --- | --- | --- | --- | --- | ---: | :---: |
| **코어(신규)** | [Conductor](https://store.godotengine.org/asset/skibbl/conductor/) | 음악 BPM·박·마디 신호 동기화(오토로드) | MIT | 4.0–4.x | 11 KB | — |
| **음악(신규)** | [ChiptunePlayer](https://store.godotengine.org/asset/kx-studios/chiptune-player/) | 코드 합성 8비트 작곡(오디오 파일 없이 4곡) | MIT | 4.0–4.x | 41 KB | 예 |
| **효과음(신규)** | [gdfxr](https://store.godotengine.org/asset/timothyqiu/gdfxr/) | sfxr식 레트로 효과음 생성(편집기 패널) | MIT | 4.2+ | 26 KB | — |
| **입력 UI(신규)** | [Playful Inputs UI Kit](https://store.godotengine.org/asset/head-quarters/playful-inputs-ui-kit/) | 입력 아이콘 4000+ (스페이스·터치·패드) | CC0 | 버전 표기 없음 | 25.7 MB 팩 | — |
| **공식 참고(신규)** | [Rhythm Game Demo](https://store.godotengine.org/asset/godot-foundation/rhythm-game-demo/) | 공식 리듬 데모 — 오디오 클럭·1€ 필터 지터 보정, Compatibility | MIT | 4.7+ | 2.7 MB | — |
| **공식 참고(신규)** | [Audio BPM Sync Demo](https://store.godotengine.org/asset/godot-foundation/audio-bpm-sync-demo/) | 공식 BPM 동기화 데모(AudioServer 동기) | MIT | 4.7+ | 2.7 MB | — |
| **참고 템플릿(신규)** | [Guitarrada](https://store.godotengine.org/asset/sendoestudio/guitarrada/) | 2D/3D 리듬 게임 템플릿(스코어·레이턴시·레벨 에디터) | MIT | 4.5+ | 5.0 MB | — |
| 재사용(필) | [GodotX Label Up](https://store.godotengine.org/asset/paulo/godotx-label-up/) | 판정·경계·콤보 플로팅 텍스트 | MIT | 4.5+ | 18 KB | 예 |
| 재사용(필) | [Saltmire Spark](https://store.godotengine.org/asset/saltmire/saltmire-spark/) | 한 줄 2D 파티클 버스트 | MIT | 4.6+ | 소형 | 예 |
| 재사용(필) | [Saltmire Juice](https://store.godotengine.org/asset/saltmire/saltmire-juice/) | 화면 흔들림·히트스톱·플래시·스케일 팝 | MIT | 4.6+ | 소형 | 예 |
| 재사용(선택) | [Saltmire Trail](https://store.godotengine.org/asset/saltmire/saltmire-trail/) | 잔상 트레일(완벽 마디 별가루 등) | MIT | 4.6+ | 6.8 KB | 예 |
| 재사용(선택) | [JuiceCam - Godot 2D Camera Plugin](https://store.godotengine.org/asset/musakashi-studios/juicecam/) | 마디 완성·풀콤보 카메라 펄스(배경만) | MIT | 4.7.2+ | 1.2 MB | — |
| 재사용(필) | [PulseLite UI Sounds](https://store.godotengine.org/asset/bigshadex/pulselite-ui-sounds-free-button-menu-sfx-autoload/) | 버튼·토글·보상 UI 사운드 14종 | 스크립트 MIT + 소리 **CC BY 4.0** | 4.7+ | 584 KB | 예 |
| 재사용(필) | [Universal Transition Shader](https://store.godotengine.org/asset/cashew-olddew/universal-transition-shader/) | 타이틀·곡 선택·무대 전환 2D 와이프 | CC0 | 4.4+ | 2 KB | — |
| 재사용(필) | [Settings Menu Lite](https://store.godotengine.org/asset/exiforever/settings-menu-lite/) | 볼륨·전체화면·VSync 설정 저장 | MIT | 4.2+ | 26 KB | 예 |
| 재사용(선택) | [Fancy StyleBoxes](https://store.godotengine.org/asset/mellowdye/fancy-styleboxes/) | 결과·카드 패널 장식 | MIT | 4.4+ | 37 KB | — |
| 재사용(선택) | [@icons — Custom node icons](https://store.godotengine.org/asset/voxy/at-icons/) | 별·설정·일시정지·잠금 SVG 아이콘 | MIT | 4.6+ | 4.9 MB 팩 | — |
| 웹(선택) | [Greenlight – Export Toolkit for Godot](https://store.godotengine.org/asset/impact-cores/greenlight-web-export-toolkit/) | 웹 프리셋 점검 | MIT | 4.5.1+ | 78 KB | 예 |
| 웹(선택) | [Web Export Optimizer](https://store.godotengine.org/asset/imori-studio/web-export-optimizer/) | 내보내기 용량 분석 | MIT | 4.7+ | 38 KB | 예 |
| 웹(선택) | [Web Export Doctor](https://store.godotengine.org/asset/milos-njezic/web-export-doctor/) | itch.io 200/500MB 제한 검사 | MIT | 4.7+ | 94 KB | 예 |

> **v1 필수 최소 세트:** Conductor · GodotX Label Up · Saltmire Spark · Saltmire Juice · PulseLite UI Sounds · Universal Transition Shader · Settings Menu Lite + 음원(ChiptunePlayer 또는 직접 합성 OGG). 나머지는 Phase 4~5에서 하나씩 추가.
> **작업 순서 주의:** 공식 데모 3종(Guitarrada·Rhythm Game Demo·Audio BPM Sync Demo)은 **통째로 게임에 넣지 않는다.** 받아서 열어 구조·동기화 방법만 연구하고, 필요한 코드는 우리 `song_clock.gd` 등에 직접 작성한다(출처 주석).
> **쓰지 않는 것:** Lit(Forward+ 전용), 3D 컴포지터, C#·GDExtension 에셋, 대용량 WAV 음악 팩(`Music Loops Mini Set` 422MB 등), `Music Loops`·`Sound FX Starter Pack`(187MB) 통째로.

---

## 2. 신규 코어 에셋 상세

### 2.1 Conductor (MIT, 4.0–4.x, 11KB) — 음악 동기화
- **무엇:** 게임 이벤트를 음악에 동기화하는 경량 애드온. 플러그인을 켜면 **오토로드 `Conductor`**가 등록된다(안 되면 플러그인을 껐다 켜기).
- **주요 API (스토어 설명 기준 — 설치 후 스크립트에서 확인):**
  - `Conductor.set_song(stream: AudioStream, bpm: float, beats_per_measure: int = 4, first_beat_offset: float = 0)` — 곡 스트림·BPM·마디당 박 수·첫 박까지의 시간(초) 설정.
  - `Conductor.play_song_from_beat(beat: float)` — 지정한 박에서 재생 시작.
  - `Conductor.play(from_position: float = 0.0)` 등 재생 함수, 박·마디 신호(비트/마디 시그널).
- **이 게임에서:** 곡별 BPM·박자 수 설정, **카운트인 클릭 4번·마디 시작 신호·박자 연출**에 사용. 곡 1: `bpm=96, beats_per_measure=4`. 곡 2: `bpm=144, beats_per_measure=6`. 곡 3: `bpm=192, beats_per_measure=8`. 곡 4: `bpm=96, beats_per_measure=4`(수직선 판정은 `SongClock`의 `grid_n=24` 계산).
- **역할 분담(중요):** **노트(경계) 판정은 반드시 `SongClock`(오디오 재생 위치 기반)**이 담당한다. Conductor의 박·마디 신호는 카운트인·연출·배경 펄스용. Phase 1에서 Conductor의 신호를 실측(짧은 로그)해 60fps에서 충분한지 확인하고, 어긋나면 연출 신호도 `SongClock`의 마디 경계 계산으로 대체한다. 결정·측정은 `docs/sync-anatomy.md`에 남긴다.
- **라이선스:** MIT.

### 2.2 ChiptunePlayer (MIT, 4.0–4.x, 41KB, AI 고지) — 4곡 작곡
- **무엇:** 100% GDScript 네이티브 8비트 음악·효과음 합성 엔진. `.wav`/`.ogg` 파일 없이 코드로 만든 악보를 재생한다. 편집기 패널에서 곡을 만들고 미리 듣고 관리하며, **Web/Mobile에서는 오디오를 미리 베이크(pbr)** 해 호환성을 확보한다.
- **이 게임에서:** 오리지널 4곡(반달 행진·셋잇단 별빛·여덟 조각 시계·리듬 대행진)을 **곡별 `bar_seconds=2.5`·BPM·박자에 정확히 맞춰** 작곡. 멜로디·베이스·드럼을 코드로 합성해 저작권·용량(≈0) 문제를 없앤다.
- **Phase 1 확인 항목:** ① 원하는 BPM/박자·정확히 2.5초 마디로 악보를 만들 수 있는가 ② 내보낸/사전 베이크된 오디오의 길이·타이밍이 마디와 맞는가 ③ 웹 브라우저에서 첫 입력 후 재생되는가.
- **대체안:** 위가 어려우면 **직접 합성한 OGG 4곡**(Python 등으로 사인파·노이즈 드럼을 합성, 선행 프로젝트가 직접 합성 BGM으로 성공한 방식)을 `sounds/song1.ogg`~`song4.ogg`로 저장하고 ChiptunePlayer는 편곡 참고용으로만 남긴다. 대체 시 이유를 `docs/sync-anatomy.md`에 기록.
- **라이선스:** MIT · **AI 고지**(제작사가 AI 도구를 활용했다고 안내).

### 2.3 gdfxr (MIT, 4.2+, 26KB) — 효과음
- **무엇:** sfxr을 포팅한 레트로 효과음 생성기. 플러그인을 켜면 편집기 하단에 `gdfxr` 패널이 생기고, 7개 생성기 버튼·변형(mutate)·랜덤·파라미터로 소리를 만든다. `.sfxr` 파일(약 100바이트, 파라미터만 저장)로 저장하거나 **소리를 WAV로 저장**할 수 있다.
- **이 게임에서:** 별북 두드림(타악기 두 종), 카운트인 클릭, 놓침(낮은 톡), 마디 완성(딸깍), 종소리·해금 징글. **웹 빌드에는 WAV→OGG 변환본만 포함**하고 gdfxr 플러그인·sfxr 원본은 빌드에서 제외(`build_web.py` 제외 목록).
- **라이선스:** MIT.

### 2.4 Playful Inputs UI Kit (CC0, 버전 표기 없음, 25.7MB 팩) — 입력 아이콘
- **무엇:** 100% 사람이 만든 입력 UI 아이콘 모음(CC0, AI 미사용). 다크·라이트 2테마, SVG·PNG(32~512px 5크기), 8카테고리(Generic 42, Joysticks 56, Keyboard & Mouse 106, PlayStation 41, SteamDeck 38, Switch 19, Touchpads 24, Xbox 30).
- **이 게임에서:** 튜토리얼·설정의 입력 안내에 **스페이스바/키보드 키·터치 탭 아이콘 몇 장만** 골라 `art/inputs/`에 복사해 사용(예: `Space` 키 캡, 터치 점). **팩 전체(25MB)를 프로젝트에 넣지 않는다.**
- **라이선스:** CC0(출처 표기 불필요, 기록만).

### 2.5 공식 참고 데모 3종 (게임에 넣지 않고 연구)
- **Rhythm Game Demo** (Godot Foundation, MIT, 4.7+, Compatibility, 2.7MB): Godot 공식 문서 "Sync the gameplay with audio and music" 전략 구현. `AudioServer` 메서드로 오디오 재생을 동기화하고 **1€ 필터(One Euro Filter)**로 재생 위치 지터를 평활해 노트 이동을 부드럽게 한다. GDScript·Compatibility 렌더러. → **`SongClock`의 1€ 필터·오디오 클럭 설계의 레퍼런스.** (메트로놈 소리는 CC0)
- **Audio BPM Sync Demo** (Godot Foundation, MIT, 4.7+, 2.7MB): 일정한 BPM을 위해 오디오 재생을 시간과 동기화하는 방법. 오디오 클럭은 `AudioServer.get_time_since_last_mix()`, 시스템 클럭은 `OS.get_ticks_usec()` 사용. → **`SongClock`/`Conductor` 역할 분담 레퍼런스.**
- **Guitarrada** (MIT, 4.5+, 2D/3D 리듬 템플릿, 5MB): 스코어링·레이턴시 시스템, 트랙/커맨드 구성, 로컬 멀티 지원, 네이티브 레벨 에디터. 영속성·번역은 미포함. → **판정 UI·레이턴시·곡 구조 참고용**(코드 복사 시 MIT 출처 표기).

---

## 3. 재사용 에셋 — 선행 프로젝트에서 검증한 사용법

### 3.1 GodotX Label Up (MIT, 4.5+, 18KB, AI 고지)
- 오토로드 `GodotxLabelUp`. `show(월드좌표, 문구, 스타일)` / `show_xy(x, y, 문구, 스타일)`. 내장 스타일 XP·Gold·Damage·Critical·Heal·Fire·Ice·Poison 등, 13방향 이동. 풀링으로 다량 라벨도 끊김 없음.
- 이 게임: 판정 `완벽!`·`좋아요!`·`놓쳤어요!`, 경계 완성 `1/2 채움!`, `한 마디 완성!`, `완벽한 마디!`, `콤보 ×12`, 오차 `3/8보다 1/8 일찍!`. **움직임 줄이기면 끄거나 최소화.**

### 3.2 Saltmire Spark (MIT, 4.6+, AI 고지)
- 오토로드 `Spark`. `Spark.at(노드, "explode")` / `Spark.burst(좌표)` (프리셋 spark, hit, explode, pickup, dust, confetti; dict로 색·개수·속도 덮어쓰기).
- 이 게임: 경계 히트 `pickup`(작게), 마디 완성 `confetti`, 풀콤보·종소리 `explode`.

### 3.3 Saltmire Juice (MIT, 4.6+, AI 고지)
- 오토로드 `Juice`. 흔들림·히트스톱·플래시·스케일 팝. **실제 함수명은 설치 후 `addons/saltmire_juice/`에서 확인해 `feel.gd`에 래핑.**
- 이 게임: **수직선·판정선은 절대 흔들지 않는다.** 마디 완성·풀콤보·종소리 때 배경/별북 플래시와 아주 짧은 흔들림만(움직임 줄이기면 끔). 리듬 중 히트스톱은 쓰지 않는다(박자 방해).

### 3.4 Saltmire Trail (MIT, 4.6+, 6.8KB, AI 고지, 선택)
- 오토로드 `Trail`. Sprite2D·AnimatedSprite2D·TextureRect에 페이드 잔상. `Trail.cfg` 또는 호출별 color·interval·lifetime·min distance·shrink.
- 이 게임: 완벽 마디 별가루·종소리 오브젝트에만 소량. 남발 금지.

### 3.5 JuiceCam (MIT, 4.7.2+, 1.2MB, 선택)
- 2D 카메라 시스템(추적·룸 제한·줌 존·화면 흔들림·경로). 이 게임에서는 **배경 레이어에만** 적용한 약한 줌 펄스(마디 완성·풀콤보)나 사용하지 않아도 된다. **수직선·악보·별북 위치는 고정**(판정선 흔들림 금지).

### 3.6 PulseLite UI Sounds (스크립트 MIT / 소리 CC BY 4.0, 4.7+, 584KB, AI 고지)
- 오토로드 `PulseLiteUI`. `PulseLiteUI.wire_buttons(self)`로 버튼 자동 연결, `PulseLiteUI.play("coin_pickup")` 등 14개 이벤트.
- 이 게임: 타이틀·곡 선택 버튼 `button_click`, 곡 클리어 `reward`, 다음 곡 해금 `level_up`, 별 획득 `coin_pickup`.
- **CC BY 4.0 크레딧 문구(필수):** `PulseLite UI SFX by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free), CC BY 4.0`

### 3.7 Universal Transition Shader (CC0, 4.4+, 2KB) · Settings Menu Lite (MIT, 4.2+, AI 고지) · Fancy StyleBoxes (MIT, 4.4+) · @icons (MIT, 4.6+)
- 모두 선행 프로젝트의 `scene_transition.gd`+셰이더 / `SettingsManager`+`user_settings.gd` / `ui_kit.gd` / `art/icons/` 패턴 그대로.

---

## 4. 웹 내보내기 (Phase 6)

| 도구 | 역할 | 사용 메모 |
| --- | --- | --- |
| **`tools/build_web.py`** (선행 프로젝트 복사·개조) | 런타임만 클린 복사, Noto Sans KR 글자 서브셋, `lang="ko"`, 테스트·문서·gdfxr·참고 데모 제외, 크기 리포트 | 기본 경로 |
| **Greenlight – Export Toolkit for Godot** (MIT, 4.5.1+, AI) | 웹 프리셋 점검(스레드 끔·index.html·zip) | 선택 |
| **Web Export Optimizer** (MIT, 4.7+, AI) | 용량 범주별 분석·미사용 자산·미압축 텍스처 | 선택 |
| **Web Export Doctor** (MIT, 4.7+, AI) | itch.io 200/500MB 제한 검사 | 선택 |

---

## 5. 라이선스·크레딧 정리 (크레딧 화면·`CREDITS.md`에 넣을 문구)

```
분수 비트: 박자 속 분수 (Fraction Beat)
- Conductor by skibbl — MIT License
- ChiptunePlayer by Kx Studios — MIT License (AI tools used)
- gdfxr by Haoyu Qiu — MIT License (sfxr by DrPetter)
- Playful Inputs UI Kit by Head Quarters — CC0 1.0
- GodotX Label Up by Paulo Coutinho — MIT License
- Saltmire Spark / Juice / Trail by saltmire — MIT License
- JuiceCam by Musakashi Studios — MIT License
- PulseLite UI SFX by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free) — CC BY 4.0 (scripts MIT)
- Universal Transition Shader by Cashew OldDew — CC0 1.0
- Settings Menu Lite by eXiForever — MIT License
- Fancy StyleBoxes by MellowDye — MIT License
- @icons by Voxy — MIT License
- Greenlight / Web Export Optimizer / Web Export Doctor — MIT License (optional tools)
- Noto Sans KR by Google — SIL Open Font License 1.1 (웹 빌드 서브셋)
- 참고: Rhythm Game Demo / Audio BPM Sync Demo by Godot Foundation — MIT License; Guitarrada by Sendo Estúdio — MIT License
- 별빛 시계탑 배경·수직선·별북·도레·분수 카드·음악: 이 프로젝트 오리지널 (코드 벡터·코드 합성)
- Godot Engine © Juan Linietsky, Ariel Manzur and contributors — MIT License
```

- **AI 사용 고지 에셋:** ChiptunePlayer, Saltmire 3종, GodotX Label Up, PulseLite, Settings Menu Lite. `CREDITS.md`에 기록.
- **CC BY 4.0:** PulseLite 소리 — 출처 표시 필수(위 문구).
- **CC0 / MIT:** 자유 사용·수정·상업 이용 가능, 라이선스·저작권 표시 유지.

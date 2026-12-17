# 구현 계획 & 단계별 수업 — 분수 비트: 박자 속 분수

> **이 문서는 "새 프로젝트 세션"에서 선생님처럼 한 단계씩 진행하기 위한 교재이자 계획표입니다.**
> 작성일: 2026-12-17 · 상태: **설계 완료, 구현 전** · 기준: Godot 4.8 / GDScript / GL Compatibility 웹
> 선행 프로젝트(둘 다 구현·배포 완료): `/Volumes/ External Drive 256G/Dev2/godot/fraction-gems/` · `/Volumes/ External Drive 256G/Dev2/opencode/fractional-spire/` — 검증된 패턴을 복사·개조해 재사용합니다.

---

## 0. 새 세션에서 이 문서를 쓰는 방법

### 0.1 새 세션 시작 프롬프트 (복사해서 붙여넣기)

```
/Volumes/ External Drive 256G/Dev2/opencode/fraction-beat 프로젝트를 시작하자.
README.md와 docs/의 문서들(intake, design-brief, learning-loop-contract, level-plan,
technical-design, asset-guide, implementation-plan)을 먼저 읽어 줘.
참고로 선행 프로젝트들(/Volumes/ External Drive 256G/Dev2/godot/fraction-gems/,
/Volumes/ External Drive 256G/Dev2/opencode/fractional-spire/)의
feel.gd, user_settings.gd, scene_transition.gd, orientation_guard.gd,
tools/build_web.py, tests/ 패턴을 재사용할 수 있어.

이번 세션에서는 Phase 0부터 시작해서 한 번에 한 Step씩만 진행해 줘.
각 Step마다 ① 무엇을 왜 하는지 쉬운 설명 ② 내가 직접 할 일(클릭·명령·코드)과 복사용 코드
③ 실행해서 확인하는 방법 ④ 자주 막히는 곳을 알려 줘.
내가 "됐어"라고 확인하면 다음 Step으로 넘어가 줘. 건너뛰거나 여러 Step을 한꺼번에 하지 마.
```

- 특정 Phase부터 이어서 할 때는 "Phase 2 Step 2.4부터 이어서…"처럼 시작 지점만 바꿉니다.
- 한 Step이 끝날 때마다 **실행 결과(확인 방법 통과)**를 먼저 확인하고 다음으로 넘어갑니다.
- 진행 상황은 이 문서 §10의 체크리스트와 프로젝트 `docs/UPDATELOG.md`·`CHANGELOG.md`에 기록합니다.

### 0.2 이번 프로젝트에서 새로 배우는 것 / 이어받는 것

| 구분 | 내용 |
| --- | --- |
| **새로 배우는 에셋** | **Conductor**(음악 동기화 오토로드) · **ChiptunePlayer**(8비트 곡 합성) · **gdfxr**(효과음 생성) · **Playful Inputs UI Kit**(입력 아이콘) + 공식 참고 데모 **Rhythm Game Demo**(1€ 필터 오디오 클럭) · **Audio BPM Sync Demo** · **Guitarrada** |
| **새로 배우는 게임 제작 기술** | **오디오 재생 위치 기반 리듬 판정**(프레임 delta 누적 금지, 1€ 필터 평활), 판정 창·헛탭·놓침 상태, 마디=1 분수 악보 → 누적 경계 계산, 빈칸 `?` 풀이, 수직선 위 오차 시각화, **오디오 지연 보정(ms)**, 연습(가이드) 모드 분리 |
| **이어받는 패턴(선행 프로젝트 복사·개조)** | `feel.gd` 래퍼(Spark·LabelUp·Juice·PulseLite 유일 호출 지점), `user_settings.gd`(움직임 줄이기·글자 크기·음소거), `scene_transition.gd`+`universal_transition.gdshader`, `ui_kit.gd`, `pulse_ring.gd`, `orientation_guard.gd`, `credits_panel.gd`+`data/updates.json`, `high_contrast_overlay.gd`(선택), `tools/build_web.py`(Noto Sans KR 서브셋), `tools/qa_smoke.sh`, `tests/*.gd` headless 패턴, 코드 벡터 마스코트(루미·소담 → **도레**), 결과 오버레이·해금·도감·세이브 구조 |

### 0.3 전체 로드맵

| Phase | 이름 | 핵심 산출물 | 예상 시간 | 완료 게이트(다음으로 넘어가는 조건) |
| ---: | --- | --- | ---: | --- |
| 0 | 프로젝트 초기화 + 분수 연산 라이브러리 | `project.godot`, `scripts/frac.gd`, `tests/test_frac_ops.gd` | 1~2h | F5 실행, 분수 테스트 전부 통과 |
| 1 | 참고 데모 연구 + 악보 데이터 | `docs/sync-anatomy.md`, `data/songs.json`(4곡 전체 악보), `scripts/chart_db.gd`, `tests/test_chart_db.gd`, 음원 1차본(ChiptunePlayer 또는 합성 OGG) | 3~4h | 4곡 로드·검증 테스트 통과, 음원·박자 맞춤 확인 |
| 2 | 판정 엔진 + 그레이박스 | `scripts/judge_rules.gd`, `scripts/song_clock.gd`, 테스트, 그레이박스 무대(수직선+악보+별북)로 1곡 플레이 가능 | 4~6h | 판정·경계·빈칸 테스트 통과, 1곡을 실제 입력으로 완주·별·정확도 계산 |
| 3 | 학습 콘텐츠·곡 흐름 | 4곡 전체, 곡 선택·해금·결과 요약·마디 도감·연습 모드·세이브 | 4~6h | 4곡 클리어 가능, 빈칸 마디 풀이·연습 모드 분리·우회 차단 확인 |
| 4 | 손맛·프레젠테이션(에셋 조합) | `feel.gd` 연결, 별북·도레·별빛 시계탑 배경 완성, 판정 이펙트, 전환·오디오 | 4~6h | 상업적 느낌 7가지 통과, `feel.gd` 밖 플러그인 직접 호출 0 |
| 5 | 프레임·접근성·설정 | 설정(볼륨·지연 보정·움직임 줄이기·글자 크기·고대비), 일시정지·재개, 크레딧·업데이트 내역 | 3~4h | 키보드만·터치만으로 1곡 클리어, 지연 보정·reduced motion·한글 핏 확인 |
| 6 | 웹 빌드·QA·플레이테스트 | `build/web`, 브라우저 오디오·판정 검증, QA 기록, 플레이테스트, `final-evidence.md`, (선택) 배포 | 3~4h | 웹에서 4곡 완주·기록 유지, 6가지 테스트 증거 |

**총 예상: 4~5일(하루 4~6시간 집중 기준).** 각 Phase는 이전 Phase 게이트를 통과해야 시작합니다.

---

## 1. Phase 0 — 프로젝트 초기화 + 분수 연산 라이브러리 (1~2h)

**배우는 것:** 새 프로젝트 세팅, 선행 프로젝트 `frac.gd` 확장(세로형 표시·뺄셈·비교), 테스트 주도.

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 0.1 | `/Volumes/ External Drive 256G/Dev2/opencode/fraction-beat/`에 Godot 4.8 프로젝트 생성: 렌더러 **Compatibility**, 이름 "분수 비트: 박자 속 분수", 1280×720, stretch `canvas_items`+`expand`. `git init`, 첫 커밋(`docs: 설계 문서`) | Godot 4.8에서 열고 F5 빈 씬 실행 |
| 0.2 | `scripts/frac.gd`(`class_name Frac`): `gcd`·`simplify`·`add`·`sub`·`cmp`·`eq`·`mul`·`to_text`(대분수 `"1과 1/4"`, `improper_hint`면 `" (5/4)"` 병기). 선행 프로젝트 `frac.gd` 복사·확장 | — |
| 0.3 | `scripts/frac_view.gd`(선택, 작은 세로형 분수 표시 헬퍼): `Label`/`Control` 두 개로 분자·가로선·분모를 세로 배치 — 뒤에서 악보·수직선 라벨에 재사용 | — |
| 0.4 | `tests/test_frac_ops.gd` headless 테스트 40개 이상: `add(1,2,1,3)=5/6`, `sub(1,1,1,8)=7/8`, `sub(1,1,5,6)=1/6`, `cmp(3,8,1,2)=-1`, `eq(2,4,1,2)`, `mul(1,6,3)=1/2`, `simplify(10,12)=5/6`, `to_text(5,4)="1과 1/4"`, `to_text(5,4,true)="1과 1/4 (5/4)"`, `to_text(1,1)="1"` 등 | `--headless -s` 실행 `passed=N failed=0`, 종료 코드 0. 일부러 틀린 검사 1개로 실패 출력 확인 후 되돌리기 |

실행 명령:
```bash
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_frac_ops.gd
```

**Phase 0 게이트:** 프로젝트 4.8 실행 + 분수 연산 테스트 전부 통과.

---

## 2. Phase 1 — 참고 데모 연구 + 악보 데이터·음원 (3~4h)

**배우는 것:** 공식 리듬 데모에서 **오디오 클럭·1€ 필터** 배우기, Conductor·ChiptunePlayer 설치·확인, 데이터 주도 악보(`songs.json`)와 검증 로더, 음원을 마디 길이에 맞추기.

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 1.1 | **참고 데모 조사(게임에 넣지 않음):** 스토어에서 **Rhythm Game Demo**·**Audio BPM Sync Demo**·**Guitarrada** zip을 받아 별도 `_ref/` 폴더에 풀고 열어 본다. Rhythm Game Demo의 `AudioServer`·1€ 필터 코드 위치, Audio BPM Sync의 `get_time_since_last_mix`·`get_ticks_usec` 사용, Guitarrada의 판정·레이턴시 구조를 `docs/sync-anatomy.md`에 줄 번호와 함께 정리 | `sync-anatomy.md`에 3개 데모의 핵심 함수·줄 번호 |
| 1.2 | **Conductor** 설치·Plugins On → Autoload `Conductor` 확인. 스토어 설명의 `set_song(stream, bpm, beats_per_measure, first_beat_offset)`·`play_song_from_beat`·박/마디 시그널 이름을 실제 스크립트에서 확인해 `docs/sync-anatomy.md`에 기록. 임시 2.5초 마디 음원으로 박·마디 신호가 맞는지 로그로 확인 | 콘솔에 마디 신호가 2.5초 간격 |
| 1.3 | **ChiptunePlayer** 설치·On → 편집기 패널에서 짧은 테스트 곡을 만들어 보고, BPM/박자/길이를 원하는 대로 맞출 수 있는지 확인. 불가/불안정하면 **합성 스크립트로 OGG 4곡 생성**으로 방향 결정(결정을 `sync-anatomy.md`에 기록). 어느 쪽이든 4곡(2.5초 마디 × 12/16/16/16마디 = 30/40/40/40초)의 1차 음원을 `sounds/`에 준비 | 4곡 길이 확인(30·40·40·40초 ±0.05초), 첫 박 위치 기록 |
| 1.4 | `data/songs.json` 작성: [level-plan.md](level-plan.md) §3의 4곡 악보(레시피·`?` 포함)·`grid_n`·라벨·`teach_guide_bars`·`bpm`·`beats_per_measure`·오디오 경로. `scripts/chart_db.gd`(`class_name ChartDB`): 로드·검증(합=1, 분모가 grid_n 약수, `?` 1개 이하, 해가 양수·격자 약수, 오류 시 warning·건너뜀) | `test_chart_db.gd` 작성 |
| 1.5 | `tests/test_chart_db.gd`: 곡 4개 로드, 마디 수(12/16/16/16), 모든 레시피 합=1 (합이 1이 아니면 실패하도록 일부러 잘못된 레시피로 검증), 4곡 빈칸 해(`1/2, 5/8, 1/3, 1/6, 1/2`)와 경계 목록이 [level-plan.md](level-plan.md)와 일치, 눈금 라벨·guide 값 | 테스트 전부 통과 |

**Phase 1 게이트:** 4곡 데이터 로드·검증 테스트 통과 + 4곡 음원 1차본이 마디 길이에 맞음 + Conductor 사용법·ChiptunePlayer 채택 여부 기록.

---

## 3. Phase 2 — 판정 엔진 + 그레이박스 (4~6h)

**배우는 것:** 순수 판정 함수(`JudgeRules`), **오디오 시계**(`SongClock`)와 1€ 필터, 리듬 판정 루프(입력·헛탭·놓침), 그레이박스 무대(수직선·악보·별북)로 1곡 완주, **브라우저에서 오디오·판정 조기 확인**.

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 2.1 | `scripts/judge_rules.gd`(`class_name JudgeRules`): `boundaries(recipe, grid_n)`(빈칸 해 포함), `judge_delta(delta_ms)`(완벽 ±55/좋아요 ±120), `tap_tick(p, grid_n)`, `tick_error`, `accuracy_percent`, `stars_for`, `measure_complete(results)`, `error_summary(...)` | — |
| 2.2 | `tests/test_judge_rules.gd` 60개 이상: 경계(`1/2+1/4+1/4`→1/2,3/4,1 / `3/8+1/8+1/4+1/4`→3/8,1/2,3/4,1 / `1/4+null+1/8`→해 5/8·경계 1/4,7/8,1 / `null+1/3+1/3`→해 1/3·경계 1/3,2/3,1), 판정 창 경계값(55·55.01·120·120.01ms), `tap_tick`·`tick_error`(3/4 tick 6을 5/8 tick 5에서 → −1칸), 정확도(헛탭 −20%p·0 클램프), 별(69.9→0, 70→1, 85→2, 95→3), 마디 완성·완벽 마디 | 전부 통과 |
| 2.3 | `scripts/song_clock.gd`(`class_name SongClock`): 오디오 재생 위치 + `AudioServer.get_time_since_last_mix()` − `get_output_latency()` − 보정 + 외삽, **1€ 필터** 평활(공식 Rhythm Game Demo 참고, 출처 주석), 단조 증가 보장. 순수 계산부를 분리해 `tests/test_song_clock.gd`(가짜 재생 위치·타임스탬프 주입)로 검증 | 평활·offset·단조 증가 테스트 통과 |
| 2.4 | 그레이박스 무대 `scenes/stage.tscn` + `song_flow.gd`+`stage.gd`+`ruler_view.gd`+`recipe_view.gd`+`drum.gd`(임시 도형): 카운트인 4클릭 → 마디 진행(재생헤드 흐름) → 악보 표시 → 입력(Space/클릭) → 판정 → 마디 완성/놓침/헛탭 → 곡 종료 → 정확도·별 출력. **연출·사운드 없음** | 1곡을 실제 입력으로 완주, 정확도·별·콘솔 판정 로그 확인 |
| 2.5 | 판정 로그(`judge: measure=3 boundary=3/4 delta_ms=-18 grade=perfect`)를 남겨, 완벽/좋아요/놓침/헛탭 건수와 정확도가 `JudgeRules` 계산과 일치하는지 확인 | 한 곡 로그와 결과 수치 일치 |
| 2.6 | **조기 웹 확인:** Web 프리셋(스레드 끔)으로 임시 내보내기 → 브라우저에서 1곡이 소리와 함께 판정되는지, `SongClock` 로그가 데스크톱과 비슷한지 확인. 지연이 크게 다르면 보정 offset 실험 | 브라우저에서 1곡 완주·판정 로그 확인 |

**Phase 2 게이트:** 판정·시계 테스트 전부 통과 + 1곡을 실제 입력으로 완주(정확도·별 계산) + 브라우저에서 오디오·판정 동작 확인.

---

## 4. Phase 3 — 학습 콘텐츠·곡 흐름 (4~6h)

**배우는 것:** 4곡 콘텐츠 연결, 빈칸 마디 풀이·피드백, 결과 요약("가장 많이 어긋난 박자"), 해금·별·도감·세이브, 연습(가이드) 모드 분리, 우회 차단 실측.

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 3.1 | 무대 비주얼 1차: `ruler_view.gd` — 곡별 `grid_n` 눈금·라벨(`tick_labels`), 흐르는 재생헤드, 통과한 조각 채움, 놓친 경계 고스트, 탭 오차 위치 표시. `recipe_view.gd` — 큰 세로형 분수 식(`1/2 + 1/4 + 1/4 = 1`), `?` 박스, 현재/다음 마디 미리보기(현재 마디 60% 이후) | 4곡의 수직선 표시 규칙(라벨·눈금)이 [learning-loop-contract.md](learning-loop-contract.md) §3.3과 일치 |
| 3.2 | 판정 피드백 문구: `완벽!`·`좋아요!`·`놓쳤어요!`, 경계 완성 `1/2 채움!`, 헛탭 `지금은 쉬는 곳! 3/8보다 1칸(1/8) 일찍!`, 빈칸 정답 `? = 5/8`, 마디 완성 배너 `1/2+1/4+1/4=1`, 완벽한 마디 배지. 임시 Label/콘솔로 확인(Label Up·Spark는 Phase 4) | 일부러 헛탭·놓침·빈칸 마디를 만들어 문구 확인 |
| 3.3 | 곡 선택 `song_select.tscn`: 4곡 카드(제목·격자/박·최고 별·잠금·잠금 사유 "2곡을 별 1개 이상으로 클리어") + **연습 모드** 토글(0.75배속·모든 경계 고스트, 결과 "연습" 표시·기록 미반영) + 선택/뒤로. `title.tscn`: 시작(펄스)·곡 선택·마디 도감·설정·크레딧 자리 | 곡 선택에서 1곡 시작, 2~4곡 잠금 표시 |
| 3.4 | 결과 오버레이(`result_panel.gd`): 별 0~3 팝, 정확도 %, 완벽/좋아요/놓침/헛탭 수, 최대 콤보, 풀콤보 배지, **가장 많이 어긋난 박자 상위 1~2개**, 빈칸 마디 풀이, "다시 하기"(기본 포커스·2초 이내), "다음 곡"(★1 이상 & 다음 곡), "곡 선택". Enter/탭으로 즉시 재시작 | 일부러 망쳐 별 0·"다시 도전", 잘 쳐서 별 3·해금, 재시작 2초 이내 |
| 3.5 | 세이브(`save_game.gd`): `user://fraction_beat_save.json` — 곡별 best_stars/best_accuracy/best_combo/full_combo/clears, unlocked, mastered_recipes, blank_first_try. 손상 JSON 복구. `tests/test_save_game.gd` | 재실행 후 별·해금·도감 유지 |
| 3.6 | 마디 도감(`recipe_book.gd`): 곡별 악보 목록(미발견 `?` 카드, 발견한 식·완벽 마디 배지), 진행 수(`마디 도감 14/60`). 일반 모드 "한 마디 완성"에서 등록(연습 모드 미등록) | 1곡 몇 마디 완성 후 도감에 등록·유지 |
| 3.7 | **우회 검사 실측**(`docs/phase3-gate.md`): ① 모든 눈금을 두드리는 스크립트 플레이 → 헛탭 누적으로 정확도 <70%·클리어 불가 ② 경계 표시 없이(가이드 꺼짐) 악보 무시 무작위 탭 → 클리어 불가 ③ 연습 모드 결과는 별·해금·기록에 미반영. 4곡 빈칸 마디 정답(`?`)과 경계 표시 확인 | 우회 3종 실패 기록, 정상 플레이 4곡 클리어 |

**Phase 3 게이트:** 4곡 클리어 가능, 빈칸 풀이·결과 요약·도감·해금·세이브·연습 모드 분리 동작, 우회 3종 차단 실측.

---

## 5. Phase 4 — 손맛·프레젠테이션: 에셋 조합 본편 (4~6h)

**배우는 것:** 선행 프로젝트 `feel.gd` 패턴으로 플러그인 API를 한곳에 모으기, 코드 벡터 별북·도레·별빛 시계탑, 판정 이펙트, 전환·오디오. **수직선은 절대 흔들지 않는다.**

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 4.1 | addons에 Saltmire Spark·Juice·GodotX Label Up·PulseLite 설치·On. 선행 프로젝트 `feel.gd` 복사·개조(게임 코드에 플러그인 API 직접 호출 0, `reduced_motion`이면 이펙트 끔) | Autoload Spark·Juice·GodotxLabelUp·PulseLiteUI |
| 4.2 | 수직선·악보 최종 비주얼: 크림 눈금자, 곡별 조각 색(하늘·초록·보라·주황 계열), 세로형 분수 타이포, 경계 완성 팝·고스트·탭 오차 마커. 다음 마디 미리보기 카드 | 악보·분수 숫자가 가장 잘 보이고 겹침 없음 |
| 4.3 | **별북**(`drum.gd`) 코드 벡터: 가죽 면·금색 테두리·별 문양, 두드림 꾹 눌림·금색 파문·민트 링, 놓침 시 어두워짐, 마디 완성 시 별가루. **도레**(`dore.gd`): 음표·반딧불 요정+지휘봉, idle(박자 둥둥)·think·cheer·worry. **배경**(`backdrop.gd`): 별빛 시계탑·광장·아치 창·시계 바늘(마디 진행), 곡 클리어 수에 따라 별·종 빛남 | 상태마다 표정·모션 변화, 4곡에서 배경·종 연출 |
| 4.4 | 판정 연출 연결: 경계 히트 → Label Up `완벽!`/`1/2 채움!`(수직선 위 경계 좌표) + `Spark.at(별북 파문, "pickup")` + 별북 파문, 마디 완성 → `confetti` + 배너 + 도레 cheer, 풀콤보/종소리 → `explode` + 배경 플래시(수직선 고정), 놓침/헛탭 → 작은 어두움·Label Up 오차 문구 | 일치하는 순간에 이펙트·문구, 수직선은 흔들리지 않음 |
| 4.5 | (선택) JuiceCam은 배경 레이어에만 약한 줌 펄스(마디 완성·풀콤보) / Saltmire Trail은 완벽 마디 별가루·종소리에만 소량. **둘 다 없어도 게이트 통과** | 움직임 줄이기에서 꺼짐 |
| 4.6 | 오디오: 곡 4곡(ChiptunePlayer 또는 OGG) + gdfxr로 만든 별북 두드림·카운트인 클릭·놓침·마디 완성·종소리(`sounds/`, `.sfxr`→OGG). PulseLite 버튼·보상·해금 소리. `audio.gd` 첫 입력에 오디오 언락·볼륨 버스 | 소리 겹침·음량 균형, 곡과 판정음이 박자에 맞음 |
| 4.7 | 전환: 선행 프로젝트 `scene_transition.gd`+`universal_transition.gdshader` 복사·개조 — 타이틀→곡 선택→무대→곡 선택, 결과→다음 곡 | 부드러운 와이프, 전환 중 입력 차단 |
| 4.8 | 결과·타이틀·곡 선택 UI 마무리(PulseRings, 버튼 포커스, 별 팝, "다시 하기" 펄스). **상업적 느낌 7가지 점검**(아래) | 대표 encounter(1곡)에 임시 도형 없음 |

**상업적 느낌 7가지 체크(스크린샷 + 60초 플레이):**
1. 장르를 5초 안에 알아보는가(수직선·분수 악보·별북·박자). 2. 아바타(도레)와 세계(별빛 시계탑)가 화면에 있는가. 3. 타이틀·곡 선택·결과·"다시 하기"가 있는가. 4. 별북·도레·수직선에 idle/두드림/놓침/완성 모션이 있는가. 5. 손맛(파문·파티클·숫자·소리)이 같은 순간에 터지는가. 6. 대표 encounter에 임시 사각형·회색 상자가 남아 있지 않은가. 7. 읽기 쉬운가(분수·한글, 태블릿 크기에서도).

**Phase 4 게이트:** 7가지 통과 + `feel.gd` 밖에서 플러그인 API 직접 호출 0(grep) + 수직선이 어떤 연출에도 고정.

---

## 6. Phase 5 — 프레임·접근성·설정 (3~4h)

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 5.1 | 설정(`settings.tscn`): Settings Menu Lite(`SettingsManager`: Master/Music/SFX 볼륨·전체화면·VSync) + `user_settings.gd`(움직임 줄이기·글자 크기 0.9/1.0/1.15·음소거·**오디오 지연 보정 −150~+250ms**). "두드려 보기" 테스트(클릭 소리와 함께 보정 감 잡기) | 재실행 유지, 보정값이 `SongClock`에 반영 |
| 5.2 | 고대비 테마(선택, 선행 `high_contrast_overlay.gd` 복사): 수직선·분수·판정 문구 대비 강화 | 켜고 끄기·저장 |
| 5.3 | 일시정지 오버레이(`Esc`/버튼): 계속하기(3클릭 카운트다운 후 재개)·다시 하기·설정·곡 선택. 곡 도중 어디서든 | 일시정지·재개 후 박자 어긋나지 않음 |
| 5.4 | 세로 화면 안내: 선행 `orientation_guard.gd` 복사 — "가로로 돌려 주세요", 일시정지, 가로 복귀 시 재개 | 태블릿 세로에서 안내·복귀 |
| 5.5 | 입력 안내·아이콘: Playful Inputs UI Kit에서 스페이스·터치 아이콘 몇 장을 `art/inputs/`에 복사해 튜토리얼·설정에, @icons SVG를 `art/icons/`에(별·설정·일시정지·잠금). Fancy StyleBoxes(선택)로 결과·도감 패널 | 44px↑ 터치 타깃, 키보드·터치 안내 명확 |
| 5.6 | 크레딧(`credits.tscn`): [asset-guide.md](asset-guide.md) §5 문구 전체(PulseLite CC BY 4.0 포함, 참고 데모 출처) + 업데이트 내역 탭(`data/updates.json`·`credits_panel.gd` 복사) + `README.md`·`CREDITS.md`·`UPDATELOG.md`·`CHANGELOG.md` 갱신 | 크레딧에서 모든 에셋·라이선스 확인 |

**Phase 5 게이트:** 설정·지연 보정·일시정지·세로 안내·크레딧·접근성 동작, 키보드만·터치만으로 각각 1곡 클리어, 가장 긴 문구가 안 잘림.

---

## 7. Phase 6 — 웹 빌드·QA·플레이테스트 (3~4h)

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 6.1 | `export_presets.cfg` Web(스레드 없음) + 선행 프로젝트 `tools/build_web.py` 복사·개조(런타임만 클린 복사, Noto Sans KR 서브셋, 테스트·문서·참고 데모·gdfxr·godot_ai 제외, `lang="ko"`, 크기 리포트) → `build/web/` | `index.pck` 3MB 이하·gzip 전체 10.5MB 이하 목표 |
| 6.2 | (선택) Greenlight·Web Export Optimizer·Web Export Doctor 점검. `cd build/web && python3 -m http.server 8765 --bind 127.0.0.1` 후 ego-browser로 실행 | 브라우저에서 타이틀→4곡 클리어 |
| 6.3 | 실제 입력 QA: 시작→첫 입력 오디오 언락→1곡 카운트인→첫 경계 완벽→마디 완성→헛탭/놓침 피드백→2곡 1/3→3곡 3/8→4곡 빈칸→별·해금→다시 하기(2초)→일시정지·재개→음소거→reduced motion→지연 보정 변경·저장→새로고침 후 기록 유지. 1280×720·1024×768 태블릿 터치 | [playtest-script.md](playtest-script.md) 체크·캡처, 판정 로그로 웹-데스크톱 일치 확인 |
| 6.4 | 플레이테스트(최소 3명, 가능하면 5명): 조용히 관찰, 첫 혼동·첫 성공·첫 실패·다시 하고 싶은지 기록(특히 "박자만으로 치는지, 분수 악보를 읽는지") | `docs/PLAYTEST_RESULTS.md` 작성 |
| 6.5 | 증거 정리: `docs/final-evidence.md`(명령·캡처·발견·남은 위험), `docs/screenshots/`(타이틀·곡 선택·1곡 플레이·판정 피드백·빈칸 마디·결과·태블릿) | 6가지 통합 테스트 증거 |
| 6.6 | (선택) GitHub Pages 배포: 선행 프로젝트 `tools/deploy_pages.sh` 방식 참고. 배포 후 실제 URL 재확인 | 공개 URL 동작 |

**6가지 통합 테스트(최종 확인):** ① 자발적 플레이 ② 첫 30초 ③ 학습 제거 ④ 우회 불가 ⑤ 공정성 ⑥ 교실 적합 — [learning-loop-contract.md](learning-loop-contract.md) §7의 실측 버전.

**Phase 6 게이트:** 웹에서 4곡 플레이·기록 유지 + QA·플레이테스트·증거 문서 작성 + `UPDATELOG.md`·`CHANGELOG.md` 갱신.

---

## 8. Phase별 새 세션 프롬프트 예시

| 상황 | 프롬프트 |
| --- | --- |
| Phase 0 시작 | `fraction-beat 프로젝트 시작. README와 docs를 읽고 Phase 0 Step 0.1부터 한 단계씩 설명하며 같이 진행해 줘.` |
| Phase 1 시작 | `Phase 0 끝났어. Phase 1에서 공식 리듬 데모 3종을 연구하고 Conductor·ChiptunePlayer를 확인하는 것부터 한 단계씩 진행해 줘.` |
| Phase 2 중간 | `Phase 2 Step 2.3까지 했어. SongClock 1€ 필터에서 판정이 흔들려. 같이 원인을 찾고 2.4로 넘어가자.` |
| Phase 4 시작 | `Phase 3 게이트 통과했어. Phase 4에서 feel.gd로 Spark·Label Up·Juice·PulseLite를 연결하고 별북·도레를 그리는 것부터 설명하며 진행해 줘.` |
| Phase 5 시작 | `Phase 4 끝. Phase 5 설정(지연 보정·reduced motion)·일시정지·크레딧을 한 단계씩 진행해 줘.` |
| Phase 6 시작 | `Phase 5 끝. Phase 6 웹 빌드·브라우저 QA·플레이테스트를 한 단계씩 진행해 줘.` |

---

## 9. 자주 막히는 지점과 해결 팁

| 증상 | 원인 | 해결 |
| --- | --- | --- |
| 판정이 프레임에 따라 흔들림 | `_process(delta)` 누적 시간 사용 | 반드시 **오디오 재생 위치**(`get_playback_position`+`get_time_since_last_mix`−`get_output_latency`) 기반 `SongClock` + 1€ 필터. 공식 Rhythm Game Demo 참고 |
| 소리와 수직선이 어긋남 | 오디오 지연 보정 미적용 / 첫 입력 언락 전 재생 | `calibration_offset` 반영, "시작" 입력 후 재생, `StreamPaused` 일시정지 후 3클릭 재개 |
| Conductor 오토로드 없음 | 플러그인 Off | Plugins On, 안 되면 껐다 켜기. Autoload `Conductor` 확인 |
| Conductor 박 신호가 격자와 안 맞음 | 곡 4의 `grid_n=24`와 4박 BPM 불일치 | 판정은 `SongClock`+`grid_n` 계산, Conductor는 카운트인·연출용. `sync-anatomy.md` 결정대로 |
| ChiptunePlayer 곡 길이/박자 안 맞음 | 합성 악보의 길이·BPM 설정 문제 또는 웹 사전 베이크 차이 | 곡 길이를 30/40초로 실측, 안 되면 직접 합성 OGG로 대체(Phase 1 결정) |
| 헛탭이 안 잡힘 | 경계 후보만 보고 입력 무시 | GOOD 창 밖 모든 입력은 헛탭(콤보 0·−20%p·오차 표시). 테스트로 고정 |
| 놓침 처리가 늦거나 중복 | 경계별 상태 관리 누락 | `next_index`와 경계별 결과 배열로 한 번만 판정. `current_time > boundary_time + GOOD_MS`에서 놓침 확정 |
| 빈칸 마디에서 `?` 계산 오류 | 알려진 합을 잘못 더함 | `Frac.add`로 알려진 합 → `Frac.sub(1,1, sum)` → 양수·격자 약수 검증. `test_judge_rules` 케이스 고정 |
| 정확히 1로 안 끝나는 악보 | 레시피 합 오류 | `ChartDB` 검증에서 합≠1이면 로드 거부·경고. 전체 곡 테스트 |
| 판정선이 흔들려서 못 침 | Juice·JuiceCam을 화면 전체에 적용 | 흔들림·줌은 배경/별북에만. 수직선·악보 레이어는 고정. `움직임 줄이기`면 전부 끔 |
| 분수 없이 리듬만으로 클리어? | 경계 사전 표시·가이드가 일반 모드에 있음 | 일반 모드 경계 사전 표시 금지(Teach 1~2마디 일회성 예외), 가이드는 연습 모드만·기록 미반영. `phase3-gate.md` 우회 실측 |
| 연습 모드 기록이 섞임 | 결과 저장 경로에서 practice 구분 누락 | 결과 `practice=true`면 별·해금·best 저장 생략. `test_save_game`·`test_run_flow`로 고정 |
| 웹에서 소리가 안 남 | 브라우저 자동재생 정책 | 첫 사용자 입력("시작")에서 오디오 언락. 선행 프로젝트 `audio.gd` 패턴 |
| 웹 빌드가 큼 | WAV·참고 데모·고해상도 이미지 포함 | `build_web.py` 제외 목록(참고 데모·gdfxr·테스트·문서), OGG만, 코드 벡터 |
| 한글 글자 깨짐/넘침 | 폰트·글자 크기 | Noto Sans KR 서브셋 확인, 긴 문구(`7/8 경계보다 1/8 늦게 치려 했어요 — ? = 5/8!`) 테스트 |
| 태블릿에서 두드림이 늦음 | 터치·오디오 지연 | 설정 지연 보정(ms)으로 흡수. "두드려 보기" 테스트 제공 |
| Playful Inputs UI Kit 받으니 25MB | 팩 전체 포함 | 필요한 SVG 몇 장만 `art/inputs/`에 복사, 팩은 프로젝트 밖 |

---

## 10. 진행 현황 체크리스트

| 항목 | 상태 |
| --- | --- |
| Phase 0/1 설계 문서 (intake·design-brief·learning-loop-contract·level-plan·technical-design·asset-guide) | ☑ 완료 (2026-12-17) |
| 구현 계획·플레이테스트 스크립트 문서 | ☑ 완료 (2026-12-17) |
| Phase 0 프로젝트 초기화 + 분수 연산 라이브러리 | ☑ 완료 (2026-12-17) — `project.godot`(Compatibility 1280×720), `frac.gd`·`frac_view.gd`, `test_frac_ops.gd` 90개 |
| Phase 1 참고 데모 연구 + 악보 데이터·음원 | ☑ 완료 — `docs/sync-anatomy.md`, `data/songs.json`(4곡 60마디), `chart_db.gd`(142개), 오리지널 OGG 4곡+타이틀(32.5/42.5초) |
| Phase 2 판정 엔진 + 그레이박스 | ☑ 완료 — `judge_rules.gd`(190개), `song_clock.gd`(56개), `song_flow.gd`·`stage.gd`, 브라우저 1곡 자동 탭 97.4% 확인 |
| Phase 3 학습 콘텐츠·곡 흐름 | ☑ 완료 — 4곡·곡 선택·해금·결과·도감·연습·세이브, `docs/phase3-gate.md`(우회 3종 차단, 헛탭 가중 80 조정) |
| Phase 4 손맛·프레젠테이션 | ☑ 완료 — `feel.gd`(플러그인 직접 호출 0), 별북·도레·시계탑·수직선·악보, gdfxr 효과음 6종, 전환·UI 연출 |
| Phase 5 프레임·접근성·설정 | ☑ 완료 — 설정(볼륨·지연 보정 "두드려 보기"·움직임 줄이기·고대비·글자 크기), 일시정지 3클릭 재개, 세로 안내, 크레딧·업데이트, 입력 아이콘 |
| Phase 6 웹 빌드·QA·플레이테스트 | ◐ 웹 빌드·QA·증거·**GitHub Pages 배포 완료**(https://wbmaker2.github.io/fraction-beat/, pck 1.47MB·gzip 10.41MB·테스트 956개·`final-evidence.md`·캡처 19장) / **실제 학생 플레이테스트·사람의 4곡 완주·소리 청취는 미실시** |

> 각 Phase를 마칠 때마다 이 표를 갱신하고 `docs/UPDATELOG.md`·`CHANGELOG.md`에 기록합니다.
>
> **2026-12-17 구현 메모:** Phase 0~6을 한 세션에서 완료했다. 진행 중 바뀐 결정(헛탭 가중 20→80, ChiptunePlayer 대체 합성, Conductor 역할 분담)과 실측 수치는 `docs/sync-anatomy.md`·`docs/phase3-gate.md`·`docs/final-evidence.md`에 있다. 2026-12-18 GitHub Pages 배포 완료(https://wbmaker2.github.io/fraction-beat/). 남은 일은 실제 학생 3~5명 플레이테스트(`docs/playtest-script.md` → `docs/PLAYTEST_RESULTS.md` §3), 사람의 손으로 4곡 완주·소리 청취·태블릿 터치 확인이다.

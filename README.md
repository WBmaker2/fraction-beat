# 분수 비트: 박자 속 분수 (Fraction Beat)

> 마디(1)를 분수 악보로 채우고, 조각이 끝나는 박자에 **별북**을 두드려 "한 마디 완성!"을 터뜨리는 **리듬 게임** — Godot 4.8 · GDScript · 웹(Compatibility) · 한국어
> **배포됨:** https://wbmaker2.github.io/fraction-beat/ (GitHub: https://github.com/WBmaker2/fraction-beat · 소스 `main`, 웹 빌드 `gh-pages`)
> **현재 상태 (2026-12-18, v2.0.0):** **시계탑 대확장 완료.** 12곡 캠페인(3장 × 4곡, 192마디 — 새 분모 1/5·1/10·1/12·1/20·60칸 혼합 포함)·**도전 모드**(1.25배속·가이드/미리보기 없음·별도 기록)·**오늘의 박자**(날짜 시드 데일리 5마디·연속 일수·결과 복사)·**악보 공방**(분수 조각으로 마디 만들기·보관함·`FB1-` 코드 공유·연주)을 추가했고, 세이브 v2 자동 마이그레이션·장 탭 곡 선택을 넣었다. headless 자동 테스트 **11개 스위트 1,978개 통과**, 웹 빌드 `build/web/`(**index.pck 3.54MB**, gzip 전체 **12.13MB**)를 ego-browser에서 새 기능 중심으로 확인했다. **배포:** https://wbmaker2.github.io/fraction-beat/ — 상세 기록 [docs/v2-evidence.md](docs/v2-evidence.md) · [CHANGELOG.md](CHANGELOG.md) · [docs/UPDATELOG.md](docs/UPDATELOG.md). **남은 일: 실제 학생 플레이테스트(3~5명), 사람의 손으로 12곡 완주·소리 청취·태블릿 터치 확인.**
> **세 번째 구현 추천 앱** — 첫 번째 [분수 젬 마스터](../../godot/fraction-gems/README.md), 두 번째 [분수 마법 카드 배틀: 균형의 탑](../fractional-spire/README.md)은 구현·배포 완료.

---

## 한 줄 소개

밤하늘 **별빛 시계탑**의 시간을 지키는 **별빛 북**이 멈췄습니다. 견습 타악기 연주자(플레이어)와 리듬 요정 **도레**가 4개의 분수 악보를 정확한 박자로 채워 시계탑의 종을 다시 울립니다.

- **장르:** 리듬 게임 — *리듬 천국*(한 마디씩 리듬 미션) × *Friday Night Funkin'*(판정·콤보·정확도) × *Guitar Hero*(별 랭크)
- **핵심 규칙:** 마디 = 1. 악보 `1/2 + 1/4 + 1/4 = 1`을 보고 **각 조각이 끝나는 누적 경계**(1/2, 3/4, 1)에서 별북을 두드립니다. 경계는 미리 그려 주지 않으므로 분수 합과 0~1 수직선 위치를 계산해야 합니다. 빈칸 `?` 마디는 `? = 1 − 알려진 합`으로 풀어 그 위치에서 칩니다.
- **교과:** 초4~중1 수학+음악 — 분수와 수직선, 분수의 합(1/2+1/4+1/4=1, 1/2+1/3+1/6=1), 빈칸 분수(1−합)
- **분량:** 12곡 캠페인(3장 × 4곡, 곡당 12~20마디·34~47초, 총 192마디) · 장당 2~3분, 한 번에 한 장씩 · 오늘의 박자(5마디)·악보 공방(내 악보 최대 8마디)
- **기기:** PC 웹(키보드 Space/J/F/D/K·마우스) + 태블릿 가로(터치)
- **기반 에셋:** **Conductor** · **ChiptunePlayer** · **gdfxr** · **Playful Inputs UI Kit** + 공식 참고 데모(Rhythm Game Demo·Audio BPM Sync Demo·Guitarrada) + 선행 프로젝트 재사용 에셋(Saltmire Spark·Juice·Trail·GodotX Label Up·PulseLite UI Sounds·Universal Transition Shader·Settings Menu Lite·@icons) + Noto Sans KR

---

## 실행·테스트 방법

```bash
# 1) 에디터에서 열기 (godot-ai MCP 서버가 켜져 있으면 편집기 세션이 자동 연결됩니다 — 실행 중인 세션에서 확인함)
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --editor --path "/Volumes/ External Drive 256G/Dev2/godot/fraction-beat"

# 2) 전체 headless 테스트 (11개 스위트 1,978개 검사 — 모두 통과)
bash tests/run_all.sh

#    개별 실행 예
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_judge_rules.gd
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_bypass.gd
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_ui_regression.gd

# 3) 웹 빌드 → build/web/ (Godot 4.8 Web 스레드 없음 · 글꼴 서브셋 · PWA manifest/sw · 크기 리포트)
python3 tools/build_web.py

# 4) 웹 빌드 로컬 실행 → 브라우저에서 http://127.0.0.1:8765/
cd build/web && python3 -m http.server 8765 --bind 127.0.0.1

# 5) ego-browser 스모크(타이틀 → 곡 선택 → 1곡 배너 캡처)
bash tools/qa_smoke.sh http://127.0.0.1:8765/

# 6) (선택) 음원·효과음 다시 만들기
~/.local/bin/uv run --with soundfile --with numpy python tools/gen_music.py      # 4곡 + 타이틀 → sounds/*.ogg
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tools/gen_sfx.gd   # gdfxr 효과음 → sounds/wav_tmp/*.wav
~/.local/bin/uv run --with soundfile --with numpy python tools/convert_sfx_ogg.py

# 7) (선택) GitHub Pages 배포 — 원격 저장소(origin) 설정 후
bash tools/deploy_pages.sh
```

- **게임 조작:** 두드리기 `Space`·`J`·`F`·`D`·`K`, 화면 아래(별북 영역) 클릭/탭 · `Esc` 일시정지(재개 시 3클릭 카운트다운) · `M` 음소거 · 메뉴 `←→↑↓` + `Enter`/클릭 · 결과 화면 `Enter`로 "다시 하기".
- **첫 화면:** F5(메인 씬) = `scenes/title.tscn` → "시작" → 곡 선택 → 무대(`scenes/stage.tscn`).
- **설정:** 볼륨(전체·음악·효과음)·음소거, **오디오 지연 보정(−150~+250ms, 5ms 단위, "두드려 보기" 테스트로 평균 자동 적용)**, 움직임 줄이기, 고대비 테마, 글자 크기 3단계(0.9/1.0/1.15), 전체화면·VSync.

---

## 구현된 기능 요약 (v2.0.0)

- **12곡 캠페인(3장 × 4곡, 192마디)** (`data/songs.json` v2: `chapters`·`chapter`·`style`·`sample_measure`):
  - **1장 첫 걸음:** 반달 행진(1/2·1/4, grid 4, 2.5초·96 BPM) → 셋잇단 별빛(1/3·1/6, grid 6, 144 BPM) → 여덟 조각 시계(1/8·3/8, grid 8, 192 BPM) → 리듬 대행진(혼합+빈칸 5개, grid 24, 96 BPM).
  - **2장 빠르게, 더 촘촘하게:** 질주하는 반달(grid 4, 2.0초·120 BPM) → 여섯 조각 왈츠(grid 6, 2.4초·75 BPM 3박, 빈칸 1) → 촘촘한 여덟 조각(grid 8, 2.25초·106.67 BPM, 20마디, 3/8·5/8) → 빈칸 대행진(grid 24, 2.4초·100 BPM, 빈칸 7, 7/12 포함).
  - **3장 새로운 분모:** 다섯 조각 별자리(grid 10, 1/5·1/10) → 스무 조각 시계(grid 20, 1/4·1/5·1/10·1/20, 빈칸 2) → 열두 조각 성당(grid 12, 1/3·1/4·1/6·1/12·5/12, 빈칸 3) → 시계탑의 마지막 종(grid 60, 분모 2·3·4·5·6·10·12·15·20·30 혼합+빈칸 6, 2.2초, 20마디).
  - 곡마다 마디 길이(`bar_seconds` 2.0~2.5초)·BPM·박자 수가 달라지고, `ChartDB`가 `bar_seconds ≈ 60/bpm × beats_per_measure` 정합성을 검증한다.
- **판정 엔진** (`JudgeRules`·`SongFlow`): 완벽 ±55ms(100)·좋아요 ±120ms(70)·놓침·헛탭(가중 80), 경계는 한 번만 판정, 콤보/최대 콤보, 마디 완성·완벽한 마디·풀콤보, 별 ★≥70% ★★≥85% ★★★≥95%, 강제 실패 없음.
- **오디오 시계** (`SongClock`): Rhythm Game Demo 방식의 오디오 재생 위치 + 시스템 시계 차이를 **1€ 필터**(cutoff 0.1, beta 5.0)로 평활, 단조 증가 보장, 이상 샘플 무시, 설정 지연 보정 반영, 일시정지→3클릭 재개, 연습 0.75배속.
- **Conductor** 오토로드: `beat`/`measure` 신호로 도레·별북·시계탑 박자 연출(판정에는 관여하지 않음 — [docs/sync-anatomy.md](docs/sync-anatomy.md)).
- **수직선 눈금자** (`RulerView`): 크림 패널, 곡별 격자 눈금·세로형 분수 라벨(1곡 전부 → 2·3곡 0·1/2·1 → 4곡 0·1만), 흐르는 재생헤드, 통과한 조각 색 채움, 경계 히트 반짝임, 놓침 고스트(그 마디 유지), 헛탭 위치+대상 경계 점선, 연습/Teach 고스트. **경계는 치기 전에 그리지 않음**(1곡 1~2마디 Teach·연습 모드 예외).
- **악보 식** (`RecipeView`·`FracView`): 세로형 분수(분자/가로선/분모), 조각별 분모 색, 빈칸 `?` 박스(완성 시 정답 분수로 전환 + `? = 5/8`), 다음 마디 미리보기 카드(현재 마디 60% 이후).
- **도레**(idle·think·cheer·worry + 말풍선)·**별북**(눌림·금색/민트 파문·놓침 어두움·마디 완성 별가루)·**별빛 시계탑 배경**(곡 진행에 따라 분침·종·별빛).
- **곡 흐름**: 곡 시작 배너 → 카운트인 → 연주 → 여운 → 결과(별 0~3 팝, 정확도, 완벽/좋아요/놓침/헛탭, 최대 콤보, 풀콤보, **가장 많이 어긋난 박자** 상위 2개, **빈칸 ? 풀이**, "다시 하기" 기본 포커스+펄스·"다음 곡"·"곡 선택"). 결과에서 Enter 한 번으로 즉시 재시작(전환 0.18초·배너 생략).
- **곡 선택**: **장 탭 3개**(1장·2장·3장, 한 장에 4곡씩, Q/E·[·]·↑ 방향키로 이동), 카드(곡 번호·제목·격자·개념·`sample_measure` 대표 악보 미리보기·최고 별/정확도/콤보·풀콤보·연습 최고·도전 기록 배지), 앞 곡 ★1 이상으로 다음 곡 해금(첫 곡은 `songs.json`의 첫 곡 기준), **모드 토글 3단: 일반 · 연습(가이드, 0.75배속·모든 경계 고스트) · 도전(1.25배속·가이드/미리보기/힌트 없음, 일반 ★1 이상 클리어한 곡만)**.
- **도전 모드**: `SongFlow`가 `mode = "challenge"`로 속도 1.25·Teach 0을 적용, 무대는 말풍선 힌트·다음 마디 미리보기를 끈다. 결과는 "도전 완료!"·다음 곡 버튼 없음. 기록은 `songs[id].challenge`(도전 별·정확도·콤보·풀콤보·클리어)에 분리 저장되어 일반 기록·해금·도감을 바꾸지 않는다.
- **오늘의 박자(데일리)** (`DailyChart`): 날짜(YYYY-MM-DD) 시드로 매일 같은 5마디(grid 24·2.5초·96 BPM)를 만들고 요일별 주제(월 반달 기초·화 셋잇단·수 여덟 조각·목 섞인 분모·금 빈칸 3개·토 도전 대행진·일 복습)를 적용. 반주는 `daily_loop.ogg` 루프. 타이틀에 오늘의 박자 버튼·상태 라벨, 결과는 "결과 복사"(공유 문구)·"타이틀로"·"다시 하기", `SaveGame.daily`에 날짜별 최고 기록·연속 일수만 저장(캠페인 기록과 분리).
- **악보 공방** (`ComposeModel`·`ComposeRuler`·`CustomChartDB`·`ChartCodec`·`compose.gd`·`scenes/compose.tscn`): 격자 4·6·8·10·12·24칸 선택, 격자별 조각 팔레트로 마디(1) 만들기, 실시간 수직선·남은 양 표시, 빈칸 `?` 놓기(정답 = 남은 양), 최대 8조각·8마디, 제목(30자)·반주 4종(행진·시계·별빛·종소리), 보관함(`user://fraction_beat_custom.json`, 최대 30개; 연주·불러오기·코드 복사·삭제·코드로 가져오기), `FB1-` base64url 코드 공유, 만든 악보 연주(연습 성격 — 별·해금·도감 불변, 돌아오면 그 악보를 다시 연다).
- **마디 도감**(`RecipeBook`): 192마디 카드(발견/미발견), 완벽한 마디 배지, 곡별 진행·전체 진행.
- **세이브 v2** (`SaveGame`, `user://fraction_beat_save.json`): 곡별 기록·해금·도감·빈칸 첫 도전 성공(첫 기록 유지)·`challenge`·`daily`, 손상 JSON 복구, 연습 결과는 최고 정확도(연습)만 저장. **v1 세이브는 불러올 때 기존 기록을 보존한 채 v2로 자동 마이그레이션**된다.
- **오리지널 음원** (`tools/gen_music.py`): ChiptunePlayer 채널 구성을 참고한 8비트 **12곡**(22050Hz 모노 OGG, 총 약 2.13MB) + 타이틀 테마(24초 루프) + 반주 루프 5종(`daily_loop` 20초, `loop_march`·`loop_clock`·`loop_star`·`loop_bell` 각 10초). 리드 음 시작이 각 마디 경계에 정확히 맞고, 편곡 스타일은 `songs.json`의 `style` 필드로 고르며 sha256 고정 시드라 다시 만들어도 디코딩한 소리가 같다. 효과음 6종은 gdfxr로 생성(`tools/gen_sfx.gd`).
- **접근성**: 움직임 줄이기(파티클·플로팅 텍스트·별 반짝임·파문 끔), 고대비 테마(후처리 셰이더 + 분수 색 강화), 글자 크기 3단계, 음소거, 일시정지, 세로 화면 회전 안내, 색+문구+아이콘 병기.
- **웹 빌드**: `tools/build_web.py` — 런타임만 클린 복사, Noto Sans KR 서브셋(사용 글자 자동 수집), PulseLite 사용 파일만 유지, `lang="ko"`, PWA manifest/service worker(오프라인·빌드 해시 캐시), 크기 리포트. **index.pck 3.54MB · gzip 전체 12.13MB**(12곡 기준 목표 4MB / 12.5MB 충족).

---

## 문서 지도 (`docs/`)

| 문서 | 내용 | 읽을 때 |
| --- | --- | --- |
| [intake.md](docs/intake.md) | 사용자 결정·기본값·학습 목표·제약·적합성 검사 | 설계 배경 |
| [design-brief.md](docs/design-brief.md) | 한 문장 요약, 동사, 루프 계약, 실패·보상, 공간, 범위, 아트 방향, 체크 | 설계 전체 파악 |
| [learning-loop-contract.md](docs/learning-loop-contract.md) | 학습 루프 계약, 조항별 증명 표, 마디·악보·경계·빈칸·판정·정확도·별 규칙, 수직선 표시 규칙, 우회·제거 검사, 전이, 6가지 테스트 | 규칙을 구현할 때 |
| [level-plan.md](docs/level-plan.md) | 4곡 전체 악보(마디별 레시피·경계·빈칸 답), 첫 30초, Teach-Test-Twist, 텔레그래프, 실패·힌트, 플레이 예시 | 콘텐츠를 만들 때 |
| [technical-design.md](docs/technical-design.md) | 구조, 데이터 스키마(`songs.json`·세이브), `Frac`·`JudgeRules`·`SongClock`(1€ 필터)·곡 흐름, 에셋 연결, 접근성·지연 보정, 웹 빌드, 테스트, 위험 | 코드를 쓰기 전·중 |
| [asset-guide.md](docs/asset-guide.md) | 신규·재사용 에셋 20여 종의 설치·사용법·라이선스·참고 데모 연구법·크레딧 문구 | 에셋을 붙일 때마다 |
| [implementation-plan.md](docs/implementation-plan.md) | 단계별 수업 교재(Phase 0~6), Step별 할 일·확인·게이트, 진행 현황 체크리스트 | 매 세션 시작 |
| [sync-anatomy.md](docs/sync-anatomy.md) | **구현 기록:** 공식 데모 3종 줄 번호별 분석, Conductor 실제 코드·역할 분담, ChiptunePlayer 검토와 대체 결정, 오디오 길이·첫 박, SongClock 최종 구조 | 오디오 동기화를 볼 때 |
| [phase3-gate.md](docs/phase3-gate.md) | **실측:** 우회 3종 차단 결과와 헛탭 가중 조정(20→80) 근거, 정상 플레이·전이 기준, Phase 3 항목 점검 | 규칙 검증을 볼 때 |
| [final-evidence.md](docs/final-evidence.md) | **최종 증거:** 자동 테스트 956개, 웹 빌드 크기, ego-browser 실제 플레이·캡처 목록, 6가지 테스트 상태, 수정 버그, 남은 일 | 최종 확인 |
| [PLAYTEST_RESULTS.md](docs/PLAYTEST_RESULTS.md) | 개발 중 점검·AI 페르소나 워크스루(실제 학생 테스트는 **미실시** 명시)·6가지 테스트 증거표·다음 수정 1순위 | 테스트 후 |
| [playtest-script.md](docs/playtest-script.md) | Phase 6 플레이테스트 관찰표·질문·6가지 테스트 증거표 | 실제 테스트 |
| [screenshots/](docs/screenshots/) | 웹 빌드 실제 캡처 19장(타이틀·곡 선택·배너·무대·판정·마디 완성·결과·도감·설정·업데이트·크레딧·연습·세로 안내) | 증거 확인 |
| [UPDATELOG.md](docs/UPDATELOG.md) | 이 프로젝트의 업데이트 내역 | 변경할 때마다 |

참고 문서(프로젝트 밖):
- [교육용 웹 게임 에셋 조합 아이디어 6 — 분수 비트](../../godot/godot-asset-store/education-web-game-ideas-2026-12-15.md)
- [Godot 에셋 스토어 카탈로그](../../godot/godot-asset-store/README.md)
- 선행 프로젝트: [분수 젬 마스터](../../godot/fraction-gems/README.md) · [분수 마법 카드 배틀: 균형의 탑](../fractional-spire/README.md)
- 크레딧·라이선스 전문: [CREDITS.md](CREDITS.md)

---

## 핵심 규칙 요약 (구현 기준)

- **마디 = 1**, 길이 2.5초(모든 곡). 곡별 격자 `grid_n`: 1곡 4 · 2곡 6 · 3곡 8 · 4곡 24
- **악보** = 합이 1인 분수 조각 목록(예: `1/2 + 1/4 + 1/4`). **경계 = 누적합** → 이 시점에 별북을 두드린다(`1/2, 3/4, 1`)
- **빈칸** `? = 1 − 알려진 합` (한 마디에 최대 1개). 예: `1/4 + ? + 1/8` → `? = 5/8`, 경계 `1/4, 7/8, 1`
- **판정:** 완벽 ±55ms(100) · 좋아요 ±120ms(70) · 그 밖은 헛탭/놓침. **경계는 치기 전에 그리지 않는다**(1곡 1~2마디 Teach·연습 모드 예외)
- **정확도** = `max(0, (100×완벽 + 70×좋아요 − 80×헛탭) / (100×경계 수)) × 100` · **별** 0:<70 ★1:≥70 ★2:≥85 ★3:≥95 (★1 이상 다음 곡 해금). *헛탭 가중은 초기 제안 20 → 80으로 조정([phase3-gate.md](docs/phase3-gate.md) §1).*
- **마디 완성** = 그 마디의 모든 경계를 헛탭 없이 perfect/good로 통과. 모두 perfect면 **완벽한 마디**. **풀콤보** = 헛탭 0이고 모든 경계 perfect/good.
- **시계:** 오디오 재생 위치 기반 `SongClock`(+1€ 필터)이 판정 기준. Conductor는 카운트인·박자 연출용. 설정에서 **오디오 지연 보정(ms)**
- **연습(가이드) 모드:** 0.75배속·모든 경계 고스트 표시, 별·해금·기록 미반영
- **도전 모드:** 1.25배속·Teach 고스트/말풍선 힌트/다음 마디 미리보기 없음, 일반 ★1 이상 클리어한 곡만, 기록은 `challenge`에 따로 저장(해금·도감·일반 기록 불변)
- **오늘의 박자:** 날짜 시드 5마디(grid 24, 2.5초·96 BPM), 요일별 주제, 빈칸 금요일 3개, 날짜별 최고 기록·연속 일수 저장(캠페인과 분리), 공유 문구 복사
- **악보 공방:** 격자 4·6·8·10·12·24, 조각 최대 8개·마디 최대 8개, 빈칸 `?`=남은 양, 반주 4종, 보관함 30개, `FB1-` 코드, 연주는 연습 성격(캠페인 기록 불변)
- 자세한 내용: [learning-loop-contract.md](docs/learning-loop-contract.md) §3, [level-plan.md](docs/level-plan.md), [sync-anatomy.md](docs/sync-anatomy.md)

---

## 폴더 구조

```
fraction-beat/
├─ project.godot · export_presets.cfg · README.md · CHANGELOG.md · CREDITS.md
├─ docs/                  # 설계·계획·구현 기록·증거·스크린샷
├─ addons/                # conductor · godotx_label_up · saltmire_spark/juice/trail · pulselite_ui · settings_menu · godot_ai(MCP) · gdfxr(도구) · Reproductor8Bits(참고, 빌드 제외)
├─ art/icons/ · art/inputs/   # @icons 일부, Playful Inputs UI Kit 아이콘 3종
├─ assets/fonts/          # Noto Sans KR Regular + OFL
├─ data/                  # songs.json(12곡 192마디·3장) · updates.json
├─ sounds/                # song1~12.ogg · title_theme.ogg · daily_loop·loop_* 반주 루프 · 효과음 6종 OGG
├─ shaders/               # universal_transition · high_contrast
├─ scenes/                # title · song_select · stage · compose · settings · credits
├─ scripts/               # frac · frac_view · ui_kit · chart_db · judge_rules · song_flow · song_clock · stage · ruler_view · recipe_view · backdrop · dore · drum · result_panel · recipe_book · settings_panel · credits_panel · title · song_select · feel · audio · save_game · user_settings · scene_transition · orientation_guard · high_contrast_overlay · pulse_ring · app_state · pause_overlay_input · daily_chart · compose_model · compose_ruler · compose · custom_chart_db · chart_codec
├─ tests/                 # test_frac_ops · test_chart_db · test_judge_rules · test_song_clock · test_save_game · test_run_flow · test_bypass · test_ui_regression · test_challenge · test_daily · test_compose · run_all.sh
├─ tools/                 # build_web.py · gen_music.py · gen_sfx.gd · convert_sfx_ogg.py · qa_smoke.sh · deploy_pages.sh
├─ _ref/                  # 참고 데모 3종(zip 해제, gitignore·빌드 제외)
└─ build/                 # 웹 빌드 산출물(gitignore): build/web/ · build/release-src/
```

---

## 에셋 스택 (2026-12-15 스토어 스냅샷 기준)

| 구분 | 에셋 | 역할 | 라이선스 |
| --- | --- | --- | --- |
| 코어(신규) | **Conductor** (v1.1.4) | 오토로드 음악 동기화(박·마디 신호 → 연출) | MIT |
| 음악(신규) | **ChiptunePlayer** (v2.0) | 채널 구성 참고 → 오프라인 합성 OGG 4곡·타이틀([sync-anatomy.md](docs/sync-anatomy.md) §3) | MIT (AI 고지) |
| 효과음(신규) | **gdfxr** (v2.1) | 효과음 6종 생성(도구로만 사용, 빌드 제외) | MIT |
| 입력 UI(신규) | **Playful Inputs UI Kit** (v1.0) | 스페이스 키·왼쪽 클릭·Enter 아이콘 3종 | CC0 |
| 참고 데모(신규) | Rhythm Game Demo · Audio BPM Sync Demo · Guitarrada | 오디오 클럭·1€ 필터·판정·레이턴시 연구(게임에 넣지 않음) | MIT |
| 재사용 | Saltmire Spark · Juice · Trail · GodotX Label Up · PulseLite UI Sounds | 파티클·화면 연출·플로팅 텍스트·UI 사운드 | MIT / 소리 CC BY 4.0 |
| 재사용 | Universal Transition Shader · Settings Menu Lite · @icons | 전환 / 볼륨·화면 설정 / 아이콘 SVG | CC0 / MIT / MIT |
| 글꼴 | Noto Sans KR | 한글 글꼴(웹 서브셋) | SIL OFL 1.1 |

- 실행 환경: Godot 4.8 stable `/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot`, 웹 템플릿 `~/Library/Application Support/Godot/export_templates/4.8.stable/`.
- 전체 크레딧·라이선스 원문: [CREDITS.md](CREDITS.md), `docs/asset-guide.md` §5.

---

## 알려진 한계와 다음 단계

- **실제 학생 플레이테스트(3~5명) 미실시** — [docs/playtest-script.md](docs/playtest-script.md) 절차로 진행해 [docs/PLAYTEST_RESULTS.md](docs/PLAYTEST_RESULTS.md) §3에 기록한다.
- **사람의 손으로 12곡 캠페인 완주·소리 청취·태블릿 터치·실제 지연 보정 감각 확인 미실시** — 자동 테스트·시뮬레이션(12곡 100% 자동 완주·우회 12곡 차단)·ego-browser 확인(타이틀·장 탭·도전 무대·오늘의 박자·악보 공방)으로 대체 검증했다.
- **새 곡 난이도(특히 2장 5곡 120 BPM)와 금요일 빈칸 3개 데일리의 체감 난도** — 학생 플레이테스트로 조정 필요.
- **배포됨:** https://wbmaker2.github.io/fraction-beat/ — `main`(소스)과 `gh-pages`(웹 빌드) 브랜치. 로컬에서 다시 배포하려면 `bash tools/deploy_pages.sh`를 실행한다.
- **지연 보정 기본값 0ms** — 태블릿·블루투스 기기에서는 설정의 "두드려 보기"로 맞추도록 안내 문구가 들어 있다.

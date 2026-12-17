# 업데이트 내역 — 분수 비트: 박자 속 분수

## 2026-12-18

- **GitHub에 저장소를 만들고 웹 페이지를 배포했다.**
  - 저장소: https://github.com/WBmaker2/fraction-beat — 소스와 문서는 `main` 브랜치, 웹 빌드는 `gh-pages` 브랜치에 올렸다.
  - 배포 주소: **https://wbmaker2.github.io/fraction-beat/** — GitHub Pages 빌드가 끝나고 페이지가 정상(200)으로 열리는 것을 확인했다.
  - 배포된 페이지를 브라우저(ego-browser)로 열어 타이틀 화면·시계 바늘·도레 말풍선이 살아 움직이는 것과, Enter를 눌러 곡 선택 화면(4곡 카드·잠금 안내·연습 모드 토글)으로 넘어가는 것을 확인했다.
  - 문서용 스크린샷이 게임 리소스로 불필요하게 임포트되지 않도록 `docs/.gdignore`를 추가했고, 개발 도구 플러그인(godot_ai)의 자동 업데이트를 반영했다.
  - 이제 남은 일은 실제 학생 플레이테스트(3~5명)와 사람의 손으로 4곡 완주·소리 직접 듣기·태블릿 터치 확인이다.

## 2026-12-17

- 세 번째 구현 추천 앱 **분수 비트: 박자 속 분수 (Fraction Beat)** 프로젝트 폴더 `fraction-beat/`를 만들고 **설계 문서와 구현 계획 문서**를 추가했다. (게임 코드는 아직 없음 — 새 세션에서 Phase 0부터 구현 시작)
- 설계 문서: `intake.md`(조건·기본값·적합성), `design-brief.md`(한 페이지 디자인 브리프), `learning-loop-contract.md`(학습 계약·마디/악보/경계/빈칸/판정/정확도/별 규칙·수직선 표시·우회/제거 검사·전이·6가지 테스트), `level-plan.md`(4곡 전체 악보·첫 30초·Teach-Test-Twist·텔레그래프·실패·힌트·플레이 예시)
- 기술 문서: `technical-design.md`(구조·`songs.json`/세이브 스키마·`Frac`/`JudgeRules`/`SongClock`(1€ 필터)·곡 흐름·에셋 연결·접근성·지연 보정·웹 빌드·테스트·위험), `asset-guide.md`(Conductor·ChiptunePlayer·gdfxr·Playful Inputs UI Kit·공식 참고 데모 3종·재사용 에셋·라이선스·크레딧)
- 진행 안내: `implementation-plan.md`(Phase 0~6 단계별 수업 교재, Step별 할 일·확인·게이트, 새 세션 시작 프롬프트, 진행 체크리스트), `playtest-script.md`(플레이테스트 관찰표·질문·증거표)
- 프로젝트 안내 `README.md`, `CHANGELOG.md` 추가.
- 선행 프로젝트 `fraction-gems`·`fractional-spire`에서 검증된 패턴(`feel.gd`, `user_settings.gd`, `scene_transition.gd`, `orientation_guard.gd`, `tools/build_web.py`, `tests/`)을 재사용하도록 문서에 명시했다.
- **같은 날 Phase 0~6 구현을 완료했다 (v1.0.0).**
  - 마디(1)를 분수 악보로 채우고 조각이 끝나는 박자에 별북을 두드리는 리듬 게임을 처음부터 끝까지 만들었다: 4곡 캠페인(반달 행진 → 셋잇단 별빛 → 여덟 조각 시계 → 리듬 대행진), 판정(완벽·좋아요·놓침·헛탭), 정확도·별 0~3개, 콤보·풀콤보, 빈칸 `? = 1 − 합` 풀이, 연습(가이드) 모드, 마디 도감(60마디), 결과 화면(가장 많이 어긋난 박자·빈칸 풀이), 세이브, 곡 선택·해금, 설정, 일시정지, 세로 화면 안내, 크레딧·업데이트 내역까지 넣었다.
  - 판정 시계는 오디오 재생 위치를 1€ 필터로 다듬는 `SongClock`이 맡고, Conductor는 카운트인·박자 연출을 맡는다. 공식 참고 데모 3종(Rhythm Game Demo·Audio BPM Sync Demo·Guitarrada)을 연구해 만든 구조와 결정을 `docs/sync-anatomy.md`에 정리했다.
  - ChiptunePlayer는 채널 구성만 참고해 오프라인 합성으로 오리지널 8비트 4곡과 타이틀 테마를 만들었고(길이 32.5·42.5·42.5·42.5초·타이틀 24초), gdfxr로 효과음 6종을 만들었다. 별빛 시계탑·수직선·별북·도레는 코드로 그렸다.
  - 우회 검사(모든 눈금 두드리기·무작위 두드리기·연습 모드 별 따기)를 실제로 돌려 보고, 모든 눈금 두드리기가 1~3곡에서 70% 이상으로 통과하는 문제를 발견해 헛탭 가중을 80으로 조정했다(조정 후 모두 별 0개). 경위와 수치는 `docs/phase3-gate.md`에 남겼다.
  - 자동 테스트 8개 스위트 956개가 모두 통과한다(`bash tests/run_all.sh`). 웹 빌드는 `index.pck` 1.47MB·gzip 전체 10.41MB로 목표(3MB·10.5MB) 안에 들어왔고, ego-browser에서 1곡 자동 탭 플레이 97.4% ★★★ 풀콤보·2곡 해금·새로고침 후 기록 유지·2곡 1/6 눈금·설정·도감·세로 안내를 확인했다(캡처 19장 `docs/screenshots/`).
  - 새 문서: `sync-anatomy.md`, `phase3-gate.md`, `final-evidence.md`, `PLAYTEST_RESULTS.md`, `CREDITS.md`. 갱신: `README.md`, `implementation-plan.md`(진행 현황), `learning-loop-contract.md`·`technical-design.md`(헛탭 가중 조정 주석), `data/updates.json`.
  - 아직 하지 않은 것: 실제 학생 3~5명 플레이테스트, 사람의 손으로 4곡 완주·소리 직접 듣기·태블릿 터치 확인, (선택) GitHub Pages 배포.

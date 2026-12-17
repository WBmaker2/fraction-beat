# 변경 이력 (CHANGELOG)

## v2.0.0 — 2026-12-18 (시계탑 대확장: 12곡·도전 모드·오늘의 박자·악보 공방)

### 추가 — 콘텐츠 (4곡 → 12곡, 3장 × 4곡, 192마디)
- **2장 「빠르게, 더 촘촘하게」:** 5곡 질주하는 반달(grid 4, 2.0초·120 BPM) · 6곡 여섯 조각 왈츠(grid 6, 2.4초·75 BPM 3박, 빈칸 1개) · 7곡 촘촘한 여덟 조각(grid 8, 2.25초·106.67 BPM, 20마디, 3/8·5/8) · 8곡 빈칸 대행진(grid 24, 2.4초·100 BPM, 빈칸 7개, 7/12 포함)
- **3장 「새로운 분모」:** 9곡 다섯 조각 별자리(grid 10, 1/5·1/10·1/2) · 10곡 스무 조각 시계(grid 20, 1/4·1/5·1/10·1/20·2/5·3/10, 빈칸 2개) · 11곡 열두 조각 성당(grid 12, 1/3·1/4·1/6·1/12·5/12, 빈칸 3개) · 12곡 시계탑의 마지막 종(grid 60, 분모 2·3·4·5·6·10·12·15·20·30 혼합, 빈칸 6개 — 11/20·19/30 등, 20마디)
- **곡별 새 음악 스타일 8종 + 반주 루프 5종**(`tools/gen_music.py`): `daily_loop`(20초)과 `loop_march`·`loop_clock`·`loop_star`·`loop_bell`(각 10초). 12곡 OGG 합계 약 2.13MB.

### 추가 — 모드
- **도전 모드:** 곡 선택 토글 3단(일반·연습·도전). 일반 모드 ★1 이상 클리어한 곡만 개방, 1.25배속(`SongFlow`/`SongClock`/Conductor `pitch_scale`)·Teach 고스트 없음·말풍선 힌트 없음·다음 마디 미리보기 없음. 기록은 `songs[id].challenge`(도전 별·정확도·콤보·풀콤보·클리어)에 분리 저장, 도전 결과로 해금·도감·일반 기록을 바꾸지 않음. 결과 제목 "도전 완료!"·다음 곡 버튼 없음.
- **오늘의 박자(데일리):** `scripts/daily_chart.gd`(DailyChart) — 날짜(YYYY-MM-DD) 시드로 매일 같은 5마디 생성(grid 24·2.5초·96 BPM), 요일별 주제 7종(월~일), 금요일은 빈칸 3마디. `daily_loop.ogg` 반주. 타이틀에 오늘의 박자 버튼·상태 라벨(오늘 주제·오늘 기록·연속 일수). `SaveGame.record_daily`로 날짜별 최고 기록·연속 일수 저장(별·해금·도감과 분리), 결과 화면에 "결과 복사"(공유 문구 클립보드) 버튼.
- **악보 공방:** `scenes/compose.tscn`·`scripts/compose.gd`·`compose_model.gd`(ComposeModel)·`compose_ruler.gd`(ComposeRuler)·`custom_chart_db.gd`(CustomChartDB, `user://fraction_beat_custom.json`, 최대 30개)·`chart_codec.gd`(ChartCodec, `FB1-` base64url 코드). 격자 4·6·8·10·12·24칸, 조각 팔레트(격자 약수 분모), 실시간 수직선, 남은 양 표시, 빈칸 ? 확정, 마디 최대 8개·조각 최대 8개, 반주 4종 선택, 보관함(연주·불러오기·코드 복사·삭제·코드로 가져오기), 연주 시 연습 성격(`mode "practice"`, `origin "compose"`)으로 캠페인 기록 불변. 연주 후 돌아오면 `AppState.compose_reopen_id`로 그 악보를 다시 연다.

### 변경 — 데이터·구조
- `data/songs.json` v2: `chapters`(3장), 곡별 `chapter`·`style`·`sample_measure` 추가.
- `scripts/chart_db.gd`: 허용 격자 목록(4·6·8·10·12·20·24·60), `bar_seconds` 1.9~3.0초, `bpm·bar_seconds·beats_per_measure` 정합성(오차 0.03초), `count_in_beats` 1~8, `style`·`audio`·`sample_measure` 검증, 챕터 소속·`requires` 순서 검증, 챕터 헬퍼(`first_song_id`·`get_chapter`·`chapter_songs`·`songs_of`·`song_number`).
- `scripts/save_game.gd`: **세이브 v2** — `songs[id].challenge`, `daily`(best·last_date·streak) 추가, v1 → v2 자동 마이그레이션(기존 기록 보존, 파일 재저장), `is_unlocked` 첫 곡 하드코딩 제거(데이터의 첫 곡 기준), `is_challenge_unlocked`·`get_challenge`·`record_daily`·`daily_best`·`current_streak`·`daily_total_days` 추가.
- `scripts/song_flow.gd`: `mode`("normal"|"practice"|"challenge")·`challenge` 추가, 도전 시 속도 1.25·Teach 0, 결과에 `mode`·`challenge` 포함.
- `scripts/app_state.gd`: `mode`, `custom_song`, `origin`, `compose_reopen_id`, `select_custom_song`, `clear_custom`, `mode_label`.
- `scripts/stage.gd`: 모드 3종·커스텀 곡(오늘의 박자·악보 공방) 처리, `_is_daily()`·`_is_compose()`, 도전 시 미리보기·말풍선 힌트 끔, 루프 오디오(`loop_audio`), 일별 저장·공유 문구, 결과 버튼 동선(타이틀/악보 공방/다시 하기).
- `scripts/song_select.gd`: 장 탭 UI(Q/E·[·] 단축키 포함), 3단 모드 토글, 도전 잠금 안내·배지, 카드 미리보기는 `sample_measure` 사용, 잠금 라벨 잘림 수정.
- `scripts/result_panel.gd`: 도전/오늘의 박자/악보 공방 제목·안내·한 줄 평·버튼(타이틀로/악보 공방으로/다시 연주하기/결과 복사), 빈칸 풀이가 많아도 720px 안에 들어오도록 세로 간격·별·정확도 크기 조정.
- `scripts/title.gd`: 새 메뉴 배치(시작·오늘의 박자·악보 만들기·마디 도감·설정·크레딧·업데이트 내역)와 오늘의 박자 상태 라벨.
- `tools/gen_music.py`: 스타일 기반 편곡(`SONG_STYLE` 키 = `style` 필드), sha256 고정 시드(재실행 시 디코딩 PCM 동일), 출력 경로를 `audio` 필드에서 도출, 새 드럼·베이스 패턴, 반주 루프 생성(`LOOP_DEFS`), 플랫 표기(`Bb`) 지원.
- `scripts/credits_panel.gd`·`data/updates.json`·`CREDITS.md`·`README.md`: 12곡·새 모드·배포 기록 반영.

### 수정
- 도전 모드/악보 공방에서 모드 안내 칩이 길어 잘리던 문제(폭 606px로 확장).
- 악보 공방 카드 잠금 문구가 카드 아래로 잘리던 문제(아이콘·라벨 위치 조정).
- 모드별 결과 화면 분기 우선순위(오늘의 박자·악보 공방이 연습/도전 문구보다 먼저).

### 배포
- GitHub Pages(v2.0.0): **https://wbmaker2.github.io/fraction-beat/** — `main`에 소스·문서 푸시, `tools/deploy_pages.sh`로 `gh-pages`에 새 웹 빌드 배포. 배포 페이지에서 v2 타이틀(오늘의 박자·악보 만들기·0/192·0/12) 표시 확인. 검증 기록 `docs/v2-evidence.md`·캡처 `docs/screenshots_v2/`.

### 테스트·검증
- headless 테스트 **11개 스위트 1,978개 통과**: frac 90 · chart_db 383 · judge_rules 190 · song_clock 56 · save_game 208 · run_flow 181 · bypass 200 · ui_regression 127 · challenge 73 · daily 214 · compose 256.
- `test_bypass`: 12곡 모두 정상 플레이 100%·★★★·빈칸 첫 도전 성공, 모든 눈금 두드리기·무작위 두드리기 모두 별 0개(5곡은 4조각 마디 2개를 2조각 마디로 바꿔 모든 눈금 두드리기 64.4%로 차단).
- 웹 빌드: `index.pck` 3.54MB(3,543.1KB) · gzip 전체 12.13MB(이전 목표 10.5MB → 12곡 기준 4MB/12.5MB로 재설정).
- ego-browser(로컬 빌드): 타이틀(v1 세이브가 v2 화면에서 별 3/36·도감 12/192로 유지), 장 탭·도전 모드 토글·2장 잠금 안내, 도전 무대, 오늘의 박자 배너→무대→결과(빈칸 3개 풀이·연속 1일), 악보 공방 작성→저장→보관함→연주 무대 확인.

### 알려진 한계 (남은 일)
- 실제 학생 플레이테스트(3~5명)·새 곡 난이도(특히 120 BPM 5곡)·사람의 손으로 12곡 완주·소리 청취·태블릿 터치 확인은 미실시.

## v1.0.0 배포 — 2026-12-18 (GitHub Pages)

### 배포
- GitHub 공개 저장소 생성: https://github.com/WBmaker2/fraction-beat (`main`: 소스·문서, `gh-pages`: 웹 빌드)
- GitHub Pages 배포: **https://wbmaker2.github.io/fraction-beat/** — `tools/deploy_pages.sh`로 `build/web/`을 `gh-pages`에 푸시, Pages(gh-pages /) 빌드 완료·HTTP 200 확인
- 배포 페이지를 ego-browser로 열어 타이틀 렌더·게임 루프(시계 바늘·도레 말풍선 변화)와 Enter로 곡 선택 화면(4곡 카드·잠금·연습 모드 토글) 이동 확인

### 기타
- `docs/.gdignore` 추가(문서용 스크린샷이 Godot 리소스로 임포트되지 않게), godot_ai 플러그인 자동 업데이트 반영
- 업데이트 내역 `docs/UPDATELOG.md`·`README.md`·`docs/final-evidence.md`에 배포 주소·상태 반영

## v1.0.0 — 2026-12-17 (Phase 0~6 구현 완료)

### 추가 — 게임
- **4곡 캠페인**: 반달 행진(1/2·1/4, 12마디) · 셋잇단 별빛(1/3·1/6, 16마디) · 여덟 조각 시계(1/8·3/8, 16마디) · 리듬 대행진(혼합 분모 + 빈칸 `?` 5개, 16마디). 모두 마디 2.5초·카운트인 1마디. `data/songs.json` + `ChartDB` 검증(합=1·격자 약수·`?` 1개 이하·해 검증).
- **분수 라이브러리** `Frac`(gcd·simplify·add·sub·mul·div·cmp·eq·to_text·혼합/가분수 표기) + 세로형 분수 컴포넌트 `FracView`.
- **판정 엔진** `JudgeRules`·`SongFlow`: 경계·빈칸 계산, 완벽 ±55ms(100)·좋아요 ±120ms(70)·놓침·헛탭, 콤보/최대 콤보, 마디 완성·완벽한 마디·풀콤보, 정확도·별(70/85/95), 오차 문구·요약("3/8 경계보다 1칸(1/8) 일찍!"), 빈칸 첫 도전 성공 추적.
- **곡 시계** `SongClock`: Rhythm Game Demo 방식의 오디오 재생 위치 + 시스템 시계 차이를 1€ 필터(cutoff 0.1·beta 5.0)로 평활, 웹 `last_mix` 언더플로 방어, 0.5초 이상 튀는 샘플 무시, 단조 증가 보장, 지연 보정, 일시정지→재개, 연습 0.75배속.
- **Conductor** 오토로드 연동: `beat`/`measure` 신호로 도레·별북·시계탑 박자 연출(판정은 SongClock 단독).
- **무대** (`stage.tscn`): 시작 배너 → 카운트인(하나~넷·시작!) → 연주 → 결과. 크림색 **수직선 눈금자**(곡별 눈금·세로형 분수 라벨·재생헤드·조각 색 채움·경계 반짝임·놓침 고스트·헛탭 위치 표시·연습/Teach 고스트), **악보 식**(`?` 박스→정답 전환), **다음 마디 미리보기**(현재 마디 60% 이후), **별북**(눌림·파문·어두움·별가루), **도레**(idle·think·cheer·worry + 말풍선), **별빛 시계탑 배경**(분침·종·별빛).
- **곡 선택**: 4곡 카드(제목·격자·개념·대표 악보·최고 별/정확도/콤보·풀콤보·연습 최고·잠금 사유), 앞 곡 ★1 이상 해금, **연습(가이드) 모드** 토글.
- **결과 오버레이**: 별 0~3 팝, 정확도, 완벽/좋아요/놓침/헛탭, 최대 콤보, 풀콤보, "가장 많이 어긋난 박자", 빈칸 `?` 풀이, "다시 하기"(기본 포커스·펄스)·"다음 곡"·"곡 선택".
- **마디 도감**(60마디 카드·발견/미발견·완벽한 마디 배지·진행 수), **세이브**(`user://fraction_beat_save.json`, 손상 복구, 빈칸 첫 기록 유지, 연습 미반영), **타이틀**(시작·도감·설정·크레딧·업데이트 내역).
- **설정**: 볼륨(전체·음악·효과음)·음소거, **오디오 지연 보정(−150~+250ms, 5ms 단위)·"두드려 보기" 테스트(평균 자동 적용)**, 움직임 줄이기, 고대비 테마, 글자 크기 3단계, 전체화면·VSync.
- **프레임**: 일시정지(계속하기 3클릭 카운트다운·다시 하기·설정·곡 선택), 세로 화면 회전 안내, 크레딧·업데이트 내역 모달.

### 추가 — 콘텐츠·에셋
- **오리지널 8비트 4곡 + 타이틀 테마**(`tools/gen_music.py`): ChiptunePlayer 채널 구성(Pulse 50%·25% / Triangle / Noise) 참고, 22050Hz 모노 OGG(32.5/42.5/42.5/42.5초·24초, 총 917KB). 리드 음 시작을 각 마디 경계에 정확히 맞춤.
- **효과음 6종**(gdfxr `tools/gen_sfx.gd` → OGG): 별북 두드림·카운트 클릭·놓침·마디 완성·종소리·헛탭.
- **입력 아이콘 3종**(Playful Inputs UI Kit CC0), **@icons** 일부, **Noto Sans KR** + OFL.
- **웹 빌드**(`tools/build_web.py`): 클린 복사·폰트 서브셋(671글자)·PulseLite 사용 파일만 유지·미사용 아이콘 제외·`lang="ko"`·PWA manifest/sw·크기 리포트.

### 변경 (규칙 조정)
- **헛탭 가중 20 → 80**: 우회 실측에서 "모든 눈금 두드리기"가 1~3곡을 91.2/82.7/79.7%로 통과하던 문제를 해결(조정 후 64.7/30.8/18.8%, 4곡 0.0% — 모두 ★0). 공식 구조 `(100×완벽 + 70×좋아요 − 80×헛탭)/(100×경계 수)`는 그대로. 정상 플레이에서 헛탭 1개는 1곡 기준 −2.4%p(★3 유지). 근거: `docs/phase3-gate.md`.
- HUD 정확도를 연주 중 정확도(판정 전 100.0%)로 표시.
- 판정·마디 완성 문구 역할 분리(HUD 고정 문구 + 배너 패널 1개 + 짧은 떠오름)로 글자 겹침 제거.
- `count_in_beats`: 2곡 6클릭(1/6)·3곡 8클릭(1/8)로 음원·격자와 일치.

### 수정
- `JudgeRules.boundaries` 빈 배열 인덱스 대입, `SongClock` 변수명 오타·글리치 필터 오염, `ChartDB` 검증, 결과 패널 레이아웃·문구, `RecipeView` 트리 밖 오토로드 참조, 크레딧 헤더 이름 중복, `▸`·작은 대문자 글리프 깨짐 → ASCII/지원 문자로 교체.

### 테스트·검증
- headless 테스트 **8개 스위트 956개 통과**(`bash tests/run_all.sh`): frac 90 · chart_db 142 · judge_rules 190 · song_clock 56 · save_game 117 · run_flow 181 · bypass 69 · ui_regression 111.
- 웹 빌드: `index.pck` **1.47MB** · gzip 전체 **10.41MB**(목표 3MB/10.5MB 충족).
- ego-browser 실제 실행: 타이틀→곡 선택→1곡 자동 탭 플레이 **97.4% ★★★ 풀콤보·12/12 마디·2곡 해금**, 새로고침 후 기록 유지, 2곡 1/6 눈금·1/3 채움, 일시정지·설정·도감(12/60)·업데이트·크레딧·세로 안내 확인. 캡처 19장 `docs/screenshots/`.
- 에디터(Godot AI MCP 세션)에서 타이틀→곡 선택→무대→일시정지→설정→3클릭 재개→결과→다시 하기 확인.

### 문서
- 추가: `docs/sync-anatomy.md`, `docs/phase3-gate.md`, `docs/final-evidence.md`, `docs/PLAYTEST_RESULTS.md`, `CREDITS.md`, `docs/screenshots/`.
- 갱신: `README.md`, `docs/implementation-plan.md`(§10 진행 현황), `docs/UPDATELOG.md`, `docs/learning-loop-contract.md`·`docs/technical-design.md`(헛탭 가중 조정 주석), `data/updates.json`.

### 알려진 한계 (남은 일)
- 실제 학생 플레이테스트(3~5명)·사람의 손으로 4곡 완주·소리 청취·태블릿 터치·실제 지연 보정 감각 확인 미실시.
- GitHub Pages 배포(선택) 미실시 — `tools/deploy_pages.sh` 준비.

---

## v0.1.0 — 2026-12-17 (설계 단계, 구현 전)

### 추가
- 프로젝트 설계 문서: `docs/intake.md`, `docs/design-brief.md`, `docs/learning-loop-contract.md`, `docs/level-plan.md`, `docs/technical-design.md`, `docs/asset-guide.md`, `docs/playtest-script.md`
- 단계별 구현 계획·수업 교재: `docs/implementation-plan.md` (Phase 0~6, Step별 할 일·확인·게이트, 새 세션 시작 프롬프트)
- 프로젝트 안내 `README.md`, 업데이트 내역 `docs/UPDATELOG.md`

### 결정
- 게임: **분수 비트: 박자 속 분수 (Fraction Beat)** — 리듬 게임 교육용 웹 게임 (Godot 4.8 / GDScript / GL Compatibility / 한국어)
- 위치: `/Volumes/ External Drive 256G/Dev2/opencode/fraction-beat/` (세 번째 구현 추천 앱)
- 핵심 규칙: 마디=1, 분수 악보의 누적 경계에서 별북 두드리기, 빈칸 `? = 1 − 합`, 경계는 치기 전에 그리지 않음
- 캠페인: 4곡 — 반달 행진(1/2·1/4) → 셋잇단 별빛(1/3·1/6) → 여덟 조각 시계(1/8·3/8) → 리듬 대행진(혼합·빈칸 `?`), 4~6분
- 신규 에셋: Conductor · ChiptunePlayer · gdfxr · Playful Inputs UI Kit + 공식 참고 데모(Rhythm Game Demo·Audio BPM Sync Demo·Guitarrada), 선행 프로젝트 패턴 재사용

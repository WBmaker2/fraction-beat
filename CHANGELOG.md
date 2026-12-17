# 변경 이력 (CHANGELOG)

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

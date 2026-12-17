# 크레딧 & 라이선스 — 분수 비트: 박자 속 분수 (Fraction Beat)

게임 내 **크레딧** 화면(`scripts/credits_panel.gd`)과 같은 내용입니다. 웹 빌드·재배포 시 아래 표기를 유지해 주세요.

## 사용 에셋

| 에셋 | 제작자 | 라이선스 | 이 프로젝트에서의 역할 |
| --- | --- | --- | --- |
| Conductor (v1.1.4) | skibbl | MIT | 오토로드 음악 동기화 — 카운트인·박자 연출(`beat`/`measure` 신호) |
| ChiptunePlayer / Reproductor 8 Bits (v2.0) | Kx Studios | MIT (AI 도구 활용 고지) | 4채널(Pulse 50%·25% / Triangle / Noise) 구성을 참고해 오프라인 합성 — 웹 빌드 미포함 |
| gdfxr (v2.1) | Haoyu Qiu (sfxr by DrPetter) | MIT | 효과음 6종 생성 도구(`tools/gen_sfx.gd`) — 웹 빌드 미포함 |
| Playful Inputs UI Kit (v1.0) | Head Quarters (Amaury Hauler) | CC0 1.0 | 입력 아이콘 3종(`art/inputs/`: 스페이스 키·왼쪽 클릭·Enter) |
| GodotX Label Up (v2.0) | Paulo Coutinho | MIT (AI 도구 활용 고지) | 판정·채움 플로팅 텍스트 |
| Saltmire Spark | saltmire | MIT (AI 도구 활용 고지) | 경계 히트·마디 완성 파티클 |
| Saltmire Juice | saltmire | MIT (AI 도구 활용 고지) | 히트스톱·스케일 팝·플래시 래퍼 |
| Saltmire Trail | saltmire | MIT (AI 도구 활용 고지) | 잔상 트레일(선택, `feel.gd` 래퍼) |
| PulseLite UI SFX (v1.2) | Bigshadex | 스크립트 MIT + **소리 CC BY 4.0** (AI 도구 활용 고지) | 버튼·보상·해금 UI 사운드 |
| Universal Transition Shader | Cashew OldDew | CC0 1.0 | 타이틀·곡 선택·무대 전환 와이프 |
| Settings Menu Lite (v1.0.1) | eXiForever | MIT (AI 도구 활용 고지) | 볼륨·전체화면·VSync 설정 저장(`SettingsManager`) |
| @icons | Voxy | MIT | UI 아이콘 SVG 일부(`art/icons/`: 잠금 등) |
| Noto Sans KR | Google | SIL Open Font License 1.1 | 한글 글꼴(원문: `assets/fonts/NotoSansKR-OFL.txt`, 웹 빌드에서는 사용 글자만 서브셋) |

**PulseLite UI SFX CC BY 4.0 표기 (필수):**
`PulseLite UI SFX by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free), CC BY 4.0`

**AI 활용 고지:** ChiptunePlayer, Saltmire Spark·Juice·Trail, GodotX Label Up, PulseLite UI SFX, Settings Menu Lite는 제작자가 AI 보조 활용을 고지한 에셋입니다(수작업 검토·테스트 완료).

## 참고 구현 (게임·웹 빌드에 미포함)

- **Rhythm Game Demo** by Godot Foundation — MIT License: 오디오 클럭·1€ 필터(One Euro Filter) 구조 연구 (`_ref/rhythm_game/`, `docs/sync-anatomy.md`)
- **Audio BPM Sync Demo** by Godot Foundation — MIT License: `get_time_since_last_mix`·시스템 클럭 연구 (`_ref/bpm_sync/`)
- **Guitarrada** by Sendo Estúdio — MIT License: 판정·레이턴시 보조 구조 연구 (`_ref/guitarrada/`)

## 직접 만든 요소

- 별빛 시계탑 배경, 수직선 눈금자, 별북, 리듬 요정 도레, 결과·설정·도감·크레딧 UI — 코드 벡터 드로잉(GDScript `_draw`)
- 오리지널 8비트 12곡(1장: 반달 행진·셋잇단 별빛·여덟 조각 시계·리듬 대행진 / 2장: 질주하는 반달·여섯 조각 왈츠·촘촘한 여덟 조각·빈칸 대행진 / 3장: 다섯 조각 별자리·스무 조각 시계·열두 조각 성당·시계탑의 마지막 종), 타이틀 테마, 반주 루프 5종(`daily_loop`·`loop_march`·`loop_clock`·`loop_star`·`loop_bell`) — `tools/gen_music.py` 오프라인 합성(OGG, 22050Hz 모노)
- 효과음 6종 — gdfxr로 생성(`tools/gen_sfx.gd`) 후 OGG 변환
- 12곡 악보·마디 도감 데이터 `data/songs.json`, 업데이트 내역 `data/updates.json` (사용자가 악보 공방에서 만든 내 악보는 기기 안 `user://fraction_beat_custom.json`에만 저장)
- 모든 디자인 문서(`docs/`)

## 라이선스 안내

- MIT / CC0 에셋은 자유롭게 사용·수정·배포할 수 있으며 저작권·라이선스 표시를 유지합니다.
- Noto Sans KR은 SIL Open Font License 1.1에 따라 사용하며 원문은 `assets/fonts/NotoSansKR-OFL.txt`에 있습니다.
- Godot Engine © Juan Linietsky, Ariel Manzur and contributors — MIT License.

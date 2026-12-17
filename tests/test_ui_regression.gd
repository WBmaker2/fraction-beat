# tests/test_ui_regression.gd — 화면(타이틀·곡 선택·무대·결과·도감·설정·크레딧) 회귀 테스트 (headless)
# 실행: Godot --headless --path . -s res://tests/test_ui_regression.gd
extends SceneTree

const TEST_SAVE := "user://test_ui_regression_save.json"
const TEST_PREFS := "user://test_ui_regression_prefs.cfg"

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func check_eq(actual: Variant, expected: Variant, msg: String) -> void:
	check(actual == expected, "%s (got %s, want %s)" % [msg, str(actual), str(expected)])

func _initialize() -> void:
	_run()

func _all_children(node: Node, type_name: String, out: Array) -> void:
	if node.is_class(type_name):
		out.append(node)
	for c in node.get_children():
		_all_children(c, type_name, out)

func _collect(node: Node, type_name: String) -> Array:
	var out: Array = []
	_all_children(node, type_name, out)
	return out

func _run() -> void:
	await process_frame
	var save_game: Node = root.get_node_or_null("SaveGame")
	check(save_game != null, "SaveGame 오토로드 존재")
	var settings: Node = root.get_node_or_null("SettingsData")
	check(settings != null, "SettingsData 오토로드 존재")
	var app_state: Node = root.get_node_or_null("AppState")
	check(app_state != null, "AppState 오토로드 존재")
	var conductor: Node = root.get_node_or_null("Conductor")
	check(conductor != null, "Conductor 오토로드 존재")
	var transition: Node = root.get_node_or_null("Transition")
	check(transition != null, "Transition 오토로드 존재")
	var feel: Node = root.get_node_or_null("Feel")
	check(feel != null, "Feel 오토로드 존재")
	var audio: Node = root.get_node_or_null("Audio")
	check(audio != null, "Audio 오토로드 존재")
	if save_game == null or settings == null or app_state == null:
		print("passed=%d failed=%d" % [passed, failed])
		quit(1)
		return
	var abs_save: String = ProjectSettings.globalize_path(TEST_SAVE)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	save_game.set("save_path", TEST_SAVE)
	save_game.call("reset_progress", false)
	# 설정은 가능한 한 기본값으로
	settings.set("reduced_motion", false)
	settings.set("high_contrast", false)
	settings.set("text_scale_level", 1)
	settings.set("audio_offset_ms", 0)
	settings.emit_signal("changed")

	# =========================================================
	# 1) 타이틀 화면
	# =========================================================
	var title: Control = load("res://scenes/title.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	await process_frame
	await process_frame
	var start_btn: Button = title.get("_start_btn")
	check(start_btn != null and start_btn.text == "시작", "타이틀 시작 버튼 존재")
	check(start_btn != null and start_btn.get_node_or_null("PulseRing") != null, "시작 버튼에 펄스 링(btn-pulse) 적용")
	check(title.get("_book_btn") != null and title.get("_updates_btn") != null and title.get("_credits_btn") != null and title.get("_settings_btn") != null, "타이틀 메뉴 버튼 4종 존재(도감·설정·크레딧·업데이트 내역)")
	var summary_lbl: Label = title.get("_summary_label")
	check(summary_lbl != null and summary_lbl.text.contains("발견한 마디 0 / 192"), "타이틀 진행 요약 표시 (12곡 192마디)")
	check(title.get("_dore") != null, "타이틀 도레 존재")
	# 업데이트 내역 모달
	title.call("_on_updates_pressed")
	await process_frame
	var credits: Control = title.get("_credits_panel")
	check(credits != null and credits.visible, "업데이트 내역 버튼 → 크레딧/업데이트 모달 열림")
	var update_headers: Array = []
	for l in _collect(credits, "Label"):
		if (l as Label).name.begins_with("UpdateHeader") or (l as Label).name == "UpdateHeader":
			update_headers.append(l)
	check(update_headers.size() >= 2, "업데이트 내역 탭에 data/updates.json 항목 표시 (%d개)" % update_headers.size())
	var credits_text := ""
	for l in _collect(credits, "Label"):
		if (l as Label).name == "CreditsText":
			credits_text = (l as Label).text
	credits.call("_show_tab", "credits")
	await process_frame
	for l in _collect(credits, "Label"):
		if (l as Label).name == "CreditsText":
			credits_text = (l as Label).text
	check(credits_text.contains("PulseLite UI SFX by Bigshadex") and credits_text.contains("CC BY 4.0"), "크레딧에 PulseLite CC BY 4.0 문구 포함")
	check(credits_text.contains("Conductor") and credits_text.contains("ChiptunePlayer") and credits_text.contains("gdfxr") and credits_text.contains("Playful Inputs UI Kit"), "크레딧에 신규 에셋 4종 포함")
	credits.call("_close")
	await process_frame
	check(not credits.visible, "크레딧 모달 닫힘")
	# 마디 도감 모달
	title.call("_on_book_pressed")
	await process_frame
	var book: Control = title.get("_recipe_book")
	check(book != null and book.visible, "마디 도감 버튼 → 도감 열림")
	var book_grids: Array = _collect(book, "GridContainer")
	check_eq(book_grids.size(), 12, "도감에 12곡 그리드")
	var card_count := 0
	if book_grids.size() == 12:
		for g in book_grids:
			card_count += (g as GridContainer).get_child_count()
	check_eq(card_count, 192, "도감 카드 192개(전체 마디)")
	var progress_lbl: Label = book.get("_progress_label")
	check(progress_lbl != null and progress_lbl.text.contains("0 / 192"), "도감 진행 표시 0 / 192")
	book.call("_close")
	await process_frame
	# 설정 모달
	title.call("_on_settings_pressed")
	await process_frame
	var settings_panel: Control = title.get("_settings_panel")
	check(settings_panel != null and settings_panel.visible, "설정 버튼 → 설정 열림")
	var reduced_check: CheckButton = settings_panel.get("_reduced_check")
	reduced_check.button_pressed = true
	await process_frame
	check(bool(settings.get("reduced_motion")), "움직임 줄이기 토글 → SettingsData.reduced_motion true")
	reduced_check.button_pressed = false
	await process_frame
	check(not bool(settings.get("reduced_motion")), "움직임 줄이기 해제")
	var contrast_check: CheckButton = settings_panel.get("_contrast_check")
	contrast_check.button_pressed = true
	await process_frame
	check(bool(settings.get("high_contrast")), "고대비 테마 토글 → true")
	var hc_overlay = root.get_node_or_null("HighContrastOverlay")
	check(hc_overlay != null and bool(hc_overlay.call("is_active")), "고대비 오버레이 활성")
	contrast_check.button_pressed = false
	await process_frame
	check(not bool(settings.get("high_contrast")), "고대비 테마 해제")
	settings_panel.call("_on_offset_changed", 45.0)
	check_eq(int(settings.get("audio_offset_ms")), 45, "지연 보정 슬라이더 45ms → 저장값 45")
	check(absf(float(settings.call("latency_offset_seconds")) - 0.045) < 0.0001, "latency_offset_seconds() = 0.045")
	settings_panel.call("_on_offset_changed", 999.0)
	check_eq(int(settings.get("audio_offset_ms")), 250, "지연 보정 +250ms 상한 클램프")
	settings_panel.call("_on_offset_changed", -999.0)
	check_eq(int(settings.get("audio_offset_ms")), -150, "지연 보정 −150ms 하한 클램프")
	settings_panel.call("_on_offset_changed", 0.0)
	check_eq(int(settings.get("audio_offset_ms")), 0, "지연 보정 0 복원")
	var lvl_before: int = int(settings.get("text_scale_level"))
	settings_panel.call("_on_text_scale_step", 1)
	check_eq(int(settings.get("text_scale_level")), clampi(lvl_before + 1, 0, 2), "글자 크기 단계 변경")
	settings_panel.call("_on_text_scale_step", -1)
	# 두드려 보기 테스트
	settings_panel.call("_toggle_tap_test")
	await process_frame
	check(bool(settings_panel.get("_test_active")), "두드려 보기 시작")
	# 가짜 클릭 시각을 넣고 두드림 등록
	var now_s: float = float(Time.get_ticks_usec()) / 1_000_000.0
	for i in range(3):
		var clicks: Array = settings_panel.get("_click_times")
		clicks.clear()
		clicks.append(now_s - 0.04)
		settings_panel.call("_register_test_tap")
	var deltas: Array = settings_panel.get("_tap_deltas")
	check_eq(deltas.size(), 3, "두드려 보기 샘플 3개 수집")
	check(not (settings_panel.get("_test_apply_btn") as Button).disabled, "샘플 3개 → 평균 적용 버튼 활성")
	settings_panel.call("_apply_average_offset")
	check(int(settings.get("audio_offset_ms")) > 0 and int(settings.get("audio_offset_ms")) <= 250, "두드려 보기 평균이 보정값(양수)으로 적용")
	settings_panel.call("_toggle_tap_test")
	check(not bool(settings_panel.get("_test_active")), "두드려 보기 멈춤")
	settings_panel.call("_on_defaults_pressed")
	check_eq(int(settings.get("audio_offset_ms")), 0, "기본값으로 → 지연 보정 0")
	settings_panel.call("_close")
	await process_frame
	check(not settings_panel.visible, "설정 모달 닫힘")
	title.queue_free()
	await process_frame

	# =========================================================
	# 2) 곡 선택 화면
	# =========================================================
	app_state.call("select_song", "song-1", false, false)
	var select: Control = load("res://scenes/song_select.tscn").instantiate()
	root.add_child(select)
	current_scene = select
	await process_frame
	await process_frame
	var cards: Array = select.get("_cards")
	check_eq(cards.size(), 4, "곡 선택 카드 4개(1장 첫 페이지)")
	var card0: Button = cards[0]
	check(card0.name == "SongCard1", "첫 카드 이름")
	check((cards[1] as Button).has_theme_stylebox_override("normal"), "카드 스타일 적용")
	# 챕터 탭: 3개 장, 한 장에 4곡씩
	var tabs: Array = select.get("_tab_buttons")
	check_eq(tabs.size(), 3, "챕터 탭 3개")
	check_eq(str((tabs[0] as Button).text), "1장 · 첫 걸음", "1장 탭 제목")
	check_eq(int(select.get("_active_chapter")), 0, "처음에는 1장")
	var info_lbl: Label = select.get("_chapter_info")
	check(info_lbl != null and info_lbl.text.contains("이 장의 별 0 / 12") and info_lbl.text.contains("4곡"), "챕터 정보에 장 별 진행·곡 수 표시")
	select.call("_select_chapter", 1, "", false)
	await process_frame
	var ch2_songs: Array = select.get("_card_songs")
	check_eq(ch2_songs.size(), 4, "2장 카드 4개")
	check_eq(str(ch2_songs[0]["id"]), "song-5", "2장 첫 곡 = song-5")
	check_eq(str(ch2_songs[3]["id"]), "song-8", "2장 마지막 곡 = song-8")
	var ch2_cards: Array = select.get("_cards")
	check_eq((ch2_cards[0] as Button).name, "SongCard1", "2장 카드 이름은 페이지 기준 SongCard1..4")
	check_eq((ch2_cards[3] as Button).name, "SongCard4", "2장 카드 이름 SongCard4")
	check(not bool(save_game.call("is_unlocked", "song-5")), "2장 첫 곡은 아직 잠금")
	# 잠긴 5곡(2장 1번 카드) 누르면 토스트 + 선택 안 됨
	select.call("_on_card_pressed", 0)
	await process_frame
	var toast2: Label = select.get("_toast")
	check(toast2.modulate.a > 0.9 and toast2.text.contains("「리듬 대행진」"), "2장 잠긴 곡: 앞 곡 제목과 함께 토스트 안내")
	check(str(app_state.get("selected_song_id")) == "song-1", "2장 잠긴 곡은 선택되지 않음")
	select.call("_select_chapter", 2, "", false)
	await process_frame
	var ch3_songs: Array = select.get("_card_songs")
	check_eq(ch3_songs.size(), 4, "3장 카드 4개")
	check_eq(str(ch3_songs[0]["id"]), "song-9", "3장 첫 곡 = song-9")
	check_eq(str(ch3_songs[3]["id"]), "song-12", "3장 마지막 곡 = song-12")
	select.call("_select_chapter", 0, "", false)
	await process_frame
	cards = select.get("_cards")
	check_eq(cards.size(), 4, "1장으로 복귀 → 카드 4개")
	var mode_note: Label = select.get("_mode_note")
	check(not mode_note.visible, "일반 모드에서는 연습 안내 숨김")
	select.call("_set_practice_mode", true)
	check(bool(app_state.get("practice")), "연습 모드 토글 → AppState.practice true")
	check(mode_note.visible, "연습 모드 안내 표시")
	select.call("_set_practice_mode", false)
	check(not bool(app_state.get("practice")), "일반 모드로 복귀")
	# 잠긴 곡(2곡) 누르면 안 들어가고 토스트
	select.call("_on_card_pressed", 1)
	await process_frame
	var toast: Label = select.get("_toast")
	check(toast.modulate.a > 0.9 and toast.text.contains("별 1개 이상"), "잠긴 2곡: 토스트 안내 표시")
	check(str(app_state.get("selected_song_id")) == "song-1", "잠긴 곡은 선택되지 않음")
	# 1곡 클릭 → AppState에 선택 저장(전환은 Transition이 처리 — 테스트에서는 busy로 전환을 막고 선택 값만 확인)
	transition.set("_busy", true)
	select.call("_on_card_pressed", 0)
	check_eq(str(app_state.get("selected_song_id")), "song-1", "1곡 카드 → song-1 선택")
	check(not bool(app_state.get("skip_banner")), "곡 선택에서 시작하면 시작 배너 표시")
	transition.set("_busy", false)
	select.queue_free()
	await process_frame

	# =========================================================
	# 3) 결과 패널 단독 검증
	# =========================================================
	var rp = load("res://scripts/result_panel.gd").new()
	root.add_child(rp)
	await process_frame
	var sample_result := {
		"title": "반달 행진", "practice": false, "accuracy": 88.4, "stars": 2, "cleared": true,
		"perfect": 28, "good": 6, "miss": 0, "stray": 0, "max_combo": 34, "full_combo": true,
		"measures_completed": 12, "measures_total": 12, "perfect_measures": 8,
		"error_summary": [{"text": "3/8 경계에서 1칸(1/8) 이르게 — 2회"}],
		"blank_answers": [{"measure": 5, "answer": "5/8", "recipe_spaced": "1/4 + 5/8 + 1/8 = 1", "first_try": true}],
		"mastered": [], "blank_first_try": [],
	}
	rp.open(sample_result, {"next_song_id": "song-2", "next_title": "셋잇단 별빛", "save_summary": {"new_unlock": "song-2", "new_recipes": 5}})
	await process_frame
	await process_frame
	check(rp.visible and rp.is_open(), "결과 패널 열림")
	var rp_labels: Array = _collect(rp, "Label")
	var joined := ""
	for l in rp_labels:
		joined += (l as Label).text + "|"
	check(joined.contains("곡 완료!"), "결과 제목 '곡 완료!'")
	check(joined.contains("정확도 88.4%"), "결과 정확도 표시")
	check(joined.contains("클리어! 다음 곡 「셋잇단 별빛」이(가) 열렸어요!"), "해금 안내 문구")
	check(joined.contains("풀콤보 달성!"), "풀콤보 배지")
	check(joined.contains("3/8 경계에서 1칸(1/8) 이르게 — 2회"), "가장 많이 어긋난 박자 표시")
	check(joined.contains("? = 5/8 — 1/4 + 5/8 + 1/8 = 1 · 첫 도전 성공!"), "빈칸 ? 풀이 표시")
	var rp_buttons: Array = _collect(rp, "Button")
	var btn_names: Array = []
	for b in rp_buttons:
		btn_names.append((b as Button).name)
	check(btn_names.has("RetryButton") and btn_names.has("NextButton") and btn_names.has("SelectButton"), "결과 버튼 3종(다시 하기·다음 곡·곡 선택)")
	var retry_btn: Button = rp.get("_retry_btn")
	check(retry_btn != null and retry_btn.has_focus(), "결과 패널 기본 포커스 = 다시 하기")
	check(retry_btn != null and retry_btn.get_node_or_null("PulseRing") != null, "다시 하기 버튼 펄스 링")
	# 별 0 결과: 다음 곡 버튼 없음 + 아쉬워요 문구
	var fail_result := sample_result.duplicate(true)
	fail_result["stars"] = 0
	fail_result["accuracy"] = 55.0
	fail_result["cleared"] = false
	fail_result["full_combo"] = false
	fail_result["perfect"] = 12
	fail_result["good"] = 20
	fail_result["blank_answers"] = []
	rp.open(fail_result, {"next_song_id": "song-2", "next_title": "셋잇단 별빛", "save_summary": {"new_unlock": "", "new_recipes": 0}})
	await process_frame
	await process_frame
	var joined2 := ""
	for l in _collect(rp, "Label"):
		joined2 += (l as Label).text + "|"
	check(joined2.contains("아쉬워요! 다시 도전"), "별 0 결과: 아쉬워요 문구")
	var has_next2 := false
	for b in _collect(rp, "Button"):
		if (b as Button).name == "NextButton":
			has_next2 = true
	check(not has_next2, "별 0 결과: 다음 곡 버튼 없음")
	# 연습 결과: 연습 문구·다음 곡 없음
	var practice_result := sample_result.duplicate(true)
	practice_result["practice"] = true
	rp.open(practice_result, {"next_song_id": "song-2", "next_title": "셋잇단 별빛", "save_summary": {"new_unlock": "", "new_recipes": 0}})
	await process_frame
	await process_frame
	var joined3 := ""
	for l in _collect(rp, "Label"):
		joined3 += (l as Label).text + "|"
	check(joined3.contains("연습 완료!"), "연습 결과 제목")
	check(joined3.contains("연습 모드 결과 — 별·해금·기록에는 반영되지 않아요"), "연습 결과 안내 문구")
	var has_next3 := false
	for b in _collect(rp, "Button"):
		if (b as Button).name == "NextButton":
			has_next3 = true
	check(not has_next3, "연습 결과: 다음 곡 버튼 없음")
	rp.call("close")
	check(not rp.visible, "결과 패널 닫힘")
	rp.queue_free()
	await process_frame

	# =========================================================
	# 4) 무대(1곡) — 배너·카운트인·판정 이벤트 UI·일시정지·결과
	# =========================================================
	app_state.call("select_song", "song-1", false, false)
	var stage: Control = load("res://scenes/stage.tscn").instantiate()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	await process_frame
	check_eq(str(stage.get("_state")), "banner", "무대 시작 상태 = 시작 배너")
	var intro_layer: Control = stage.get("_intro_layer")
	check(intro_layer != null and intro_layer.visible, "곡 시작 배너 표시")
	var ruler = stage.get("_ruler")
	check(ruler != null and stage.get("_drum") != null and stage.get("_dore") != null and stage.get("_recipe") != null, "무대 구성 요소(수직선·별북·도레·악보) 존재")
	check(str(ruler.get_script().resource_path).ends_with("ruler_view.gd") and str((stage.get("_drum") as Node).get_script().resource_path).ends_with("drum.gd") and str((stage.get("_dore") as Node).get_script().resource_path).ends_with("dore.gd"), "무대 구성 요소 스크립트 확인")
	check_eq(ruler.grid_n, 4, "1곡 수직선 격자 4")
	check_eq(ruler.tick_labels.size(), 5, "1곡 눈금 라벨 5개(0·1/4·1/2·3/4·1)")
	check(ruler.guide_on, "1곡 0마디는 Teach 가이드(고스트) 켜짐")
	var recipe_row: HBoxContainer = (stage.get("_recipe") as Control).get_node("Row")
	check(recipe_row.get_child_count() >= 5, "1곡 0마디 악보(1/2 + 1/2 = 1) 표시")
	# HUD
	check_eq((stage.get("_song_label") as Label).text, "1곡 · 반달 행진", "무대 HUD 곡 이름")
	check((stage.get("_measure_label") as Label).text == "마디 1/12", "무대 HUD 마디 1/12")
	check((stage.get("_accuracy_label") as Label).text == "정확도 100.0%", "무대 HUD 시작 정확도 100.0%")
	# 시작 배너 건너뛰기 → 카운트인
	stage.call("_skip_intro")
	check_eq(str(stage.get("_state")), "count_in", "배너 건너뛰기 → count_in")
	check_eq(str((stage.get("_flow") as SongFlow).state), "count_in", "SongFlow count_in")
	await process_frame
	# 카운트인 중 두드림은 무시(헛탭 아님)
	stage.call("_on_tap")
	var flow: SongFlow = stage.get("_flow")
	check_eq(flow.stray_count, 0, "카운트인 중 두드림은 헛탭 아님")
	# 일시정지 → 설정 → 닫기 → 재개(3클릭) 흐름
	(stage.get("_state") as Variant)
	stage.set("_state", "playing")
	stage.call("_open_pause")
	check_eq(str(stage.get("_state")), "paused", "Esc 일시정지 → paused")
	check((stage.get("_pause_layer") as Control).visible, "일시정지 오버레이 표시")
	stage.call("_on_pause_settings_pressed")
	await process_frame
	var st_settings: Control = stage.get("_settings_panel")
	check(st_settings != null and st_settings.visible, "일시정지에서 설정 열림")
	st_settings.call("_close")
	await process_frame
	check(not st_settings.visible and (stage.get("_pause_layer") as Control).visible, "설정 닫으면 일시정지 화면으로 복귀")
	stage.call("_close_pause_and_resume")
	check_eq(str(stage.get("_state")), "resuming", "계속하기 → 3클릭 카운트다운(resuming)")
	stage.call("_process_resume", 1.0)
	stage.call("_process_resume", 1.0)
	stage.call("_process_resume", 1.0)
	check_eq(str(stage.get("_state")), "playing", "3클릭 뒤 playing 재개")
	# 판정 이벤트 UI 처리 (고정 HUD 텍스트·눈금자 채움·별북)
	stage.call("_switch_measure", 0)
	stage.call("_on_flow_event", {"type": "judge", "grade": "perfect", "measure": 0, "boundary_index": 0, "boundary_label": "1/2", "fill_text": "1/2 채움!", "combo": 1, "time": 3.75})
	check((stage.get("_feedback_label") as Label).text == "완벽!", "완벽 판정 → HUD 피드백 '완벽!'")
	check_eq(ruler.filled_count, 1, "완벽 판정 → 수직선 1조각 채움")
	stage.call("_on_flow_event", {"type": "judge", "grade": "good", "measure": 0, "boundary_index": 1, "boundary_label": "1", "fill_text": "1 채움!", "combo": 2, "time": 5.0})
	check((stage.get("_feedback_label") as Label).text == "좋아요!", "좋아요 판정 → HUD 피드백 '좋아요!'")
	check_eq(ruler.filled_count, 2, "좋아요 판정 → 수직선 2조각 채움")
	# 헛탭 UI
	stage.call("_on_flow_event", {"type": "stray", "measure": 0, "boundary_measure": 1, "boundary_index": 0, "boundary_label": "1/2", "direction": "early", "ticks": 1, "text": "지금은 쉬는 곳! 1/2 경계보다 1칸(1/4) 일찍!", "time": 6.0})
	check((stage.get("_feedback_label") as Label).text.begins_with("지금은 쉬는 곳!"), "헛탭 → HUD에 위치 안내 문구")
	check(not ruler._stray.is_empty(), "헛탭 → 수직선에 두드린 위치 표시")
	# 놓침 UI
	stage.call("_on_flow_event", {"type": "miss", "measure": 0, "boundary_index": 0, "boundary_label": "1/2", "tick": 2, "time": 3.75})
	check((stage.get("_feedback_label") as Label).text.contains("놓쳤어요!"), "놓침 → HUD 피드백")
	check(ruler._miss_marks.has(0), "놓침 → 수직선에 고스트 표시")
	# 마디 완성 배너
	stage.call("_on_flow_event", {"type": "measure_complete", "measure": 0, "perfect": true, "recipe_text": "1/2+1/2=1", "recipe_spaced": "1/2 + 1/2 = 1", "banner": "한 마디 완성! 1/2 + 1/2 = 1", "blank_line": "", "blank_answer": ""})
	check((stage.get("_banner_panel") as Control).visible, "마디 완성 → 배너 표시")
	check((stage.get("_banner_label") as Label).text == "한 마디 완성! 1/2 + 1/2 = 1", "배너 문구")
	check((stage.get("_banner_badge") as Label).text.contains("완벽한 마디!"), "완벽한 마디 배지")
	# 빈칸 마디 완성: 4곡 6번째 마디(인덱스 5)에서 ?가 정답으로 바뀌는지
	var s4_song := ChartDB.load_from_file().get_song("song-4")
	app_state.call("select_song", "song-4", false, true)
	stage.queue_free()
	await process_frame
	var stage4: Control = load("res://scenes/stage.tscn").instantiate()
	root.add_child(stage4)
	current_scene = stage4
	await process_frame
	await process_frame
	var flow4: SongFlow = stage4.get("_flow")
	check_eq(str(stage4.get("_state")), "count_in", "skip_banner=true → 바로 count_in")
	check(flow4.total_boundaries == 56, "4곡 전체 경계 56")
	stage4.call("_switch_measure", 5)
	var r_row: HBoxContainer = (stage4.get("_recipe") as Control).get_node("Row")
	var has_q_before := false
	for c in r_row.get_children():
		if c is PanelContainer:
			has_q_before = true
	check(has_q_before, "빈칸 마디 악보에 '?' 박스 표시")
	stage4.call("_on_flow_event", {"type": "measure_complete", "measure": 5, "perfect": false, "recipe_text": "1/4+5/8+1/8=1", "recipe_spaced": "1/4 + 5/8 + 1/8 = 1", "banner": "한 마디 완성! 1/4 + 5/8 + 1/8 = 1", "blank_line": "? = 5/8", "blank_answer": "5/8"})
	await process_frame
	check((stage4.get("_banner_label") as Label).text.contains("1/4 + 5/8 + 1/8 = 1"), "빈칸 마디 완성 배너에 정답 포함")
	check((stage4.get("_banner_badge") as Label).text.contains("? = 5/8"), "빈칸 마디 배지 '? = 5/8'")
	var has_q_after := false
	var has_answer_frac := false
	for c in r_row.get_children():
		if c is PanelContainer:
			has_q_after = true
		if c is FracView and int(c.get("num")) == 5 and int(c.get("den")) == 8:
			has_answer_frac = true
	check(not has_q_after and has_answer_frac, "빈칸 마디 완성 후 '?'가 정답 5/8로 바뀜")
	# 결과 표시 흐름 (finished 이벤트 → 결과 패널)
	stage4.call("_on_flow_event", {"type": "finished"})
	check_eq(str(stage4.get("_state")), "finished", "finished 이벤트 → finished")
	stage4.set("_result", flow4.result())
	stage4.call("_show_result")
	await process_frame
	await process_frame
	check_eq(str(stage4.get("_state")), "result", "결과 표시 → result")
	var rp4 = stage4.get("_result_panel")
	check(rp4 != null and rp4.visible and rp4.is_open(), "무대 결과 패널 열림")
	var e4: Dictionary = save_game.call("get_song", "song-4")
	check_eq(int(e4["plays"]), 1, "연습 모드 결과도 plays 1 기록")
	# 연습 모드 결과는 별·해금·도감 미반영
	check_eq(int(e4["best_stars"]), 0, "연습 결과는 최고 별에 반영되지 않음")
	check_eq(int(save_game.call("mastered_count")), 0, "연습 결과는 도감에 반영되지 않음")
	check(not bool(save_game.call("is_unlocked", "song-4")), "연습 결과는 곡을 해금하지 않음")
	# 움직임 줄이기 켜기 → UI 오류 없이 동작
	settings.set("reduced_motion", true)
	settings.emit_signal("changed")
	await process_frame
	stage4.call("_on_flow_event", {"type": "judge", "grade": "perfect", "measure": 0, "boundary_index": 0, "boundary_label": "1/2", "fill_text": "1/2 채움!", "combo": 1, "time": 3.75})
	stage4.call("_on_flow_event", {"type": "measure_complete", "measure": 0, "perfect": true, "recipe_text": "1/2+1/3+1/6=1", "recipe_spaced": "1/2 + 1/3 + 1/6 = 1", "banner": "한 마디 완성! 1/2 + 1/3 + 1/6 = 1", "blank_line": "", "blank_answer": ""})
	settings.set("reduced_motion", false)
	settings.emit_signal("changed")
	await process_frame
	# 정리
	stage4.queue_free()
	await process_frame

	# =========================================================
	# 5) 정리: 테스트 세이브·설정 파일 복원
	# =========================================================
	save_game.set("save_path", save_game.SAVE_PATH)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_save)
	if FileAccess.file_exists(TEST_PREFS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PREFS))
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

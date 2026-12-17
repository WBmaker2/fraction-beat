class_name ResultPanel
extends Control
# 결과 오버레이 — 별 0~3개 팝, 정확도 %, 완벽/좋아요/놓침/헛탭 수, 최대 콤보, 풀콤보 배지,
# "가장 많이 어긋난 박자" 상위 1~2개, 빈칸 ? 풀이, "다시 하기"(기본 포커스·펄스) / "다음 곡" / "곡 선택".
# 움직임 줄이기면 팝·슬라이드 애니메이션 없이 바로 표시한다.

signal retry_pressed
signal next_pressed
signal select_pressed

const CARD_W := 1100.0
const CARD_H := 676.0

var _dim: ColorRect
var _panel: PanelContainer
var _box: VBoxContainer
var _retry_btn: Button
var _next_btn: Button
var _select_btn: Button
var _star_labels: Array = []
var _opened: bool = false

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim = ColorRect.new()
	_dim.color = Color(0.04, 0.05, 0.13, 0.84)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	_panel = PanelContainer.new()
	_panel.name = "ResultCard"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -CARD_W * 0.5
	_panel.offset_right = CARD_W * 0.5
	_panel.offset_top = -CARD_H * 0.5
	_panel.offset_bottom = CARD_H * 0.5
	var sb := UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 26)
	sb.shadow_color = Color(0.02, 0.02, 0.08, 0.5)
	sb.shadow_size = 18
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.name = "ResultBox"
	_box.add_theme_constant_override("separation", 4)
	_panel.add_child(_box)

func is_open() -> bool:
	return _opened

func _wrap_label(text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := UiKit.make_label(text, font_size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(CARD_W - 76.0, 0)
	return l

## result = flow.result(), context = {"next_song_id","next_title","total_songs","song_index","save_summary"}
func open(result: Dictionary, context: Dictionary = {}) -> void:
	_opened = true
	visible = true
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_star_labels = []
	_retry_btn = null
	_next_btn = null
	_select_btn = null
	var practice: bool = bool(result.get("practice", false))
	var challenge: bool = bool(result.get("challenge", false)) or str(result.get("mode", "")) == "challenge"
	var origin: String = str(context.get("origin", ""))
	var is_daily: bool = origin == "daily"
	var is_compose: bool = origin == "compose"
	var custom_result: bool = is_daily or is_compose
	var stars: int = int(result.get("stars", 0))
	var accuracy: float = float(result.get("accuracy", 0.0))
	var cleared: bool = bool(result.get("cleared", false))
	var song_title: String = str(result.get("title", context.get("custom_title", "")))
	var save_summary: Dictionary = context.get("save_summary", {})
	var next_song_id: String = str(context.get("next_song_id", ""))
	var next_title: String = str(context.get("next_title", ""))
	var hc: bool = SettingsData.high_contrast

	# 1) 머리글
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_box.add_child(head)
	var title_text := "곡 완료!"
	var title_color: Color = UiKit.GOLD
	if is_daily:
		title_text = "오늘의 박자 완료!"
		title_color = UiKit.MINT
	elif is_compose:
		title_text = "악보 공방 완료!"
		title_color = UiKit.GOLD
	elif practice:
		title_text = "연습 완료!"
		title_color = Color("c9b4ff")
	elif challenge:
		title_text = "도전 완료!"
		title_color = Color("ffb37a")
	var title_lbl := UiKit.make_label(title_text, 36, title_color)
	head.add_child(title_lbl)
	var hsp := Control.new()
	hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hsp)
	var sub := UiKit.make_label(song_title, 25, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)

	if is_daily:
		var streak_n: int = int(save_summary.get("streak", 0))
		_box.add_child(_wrap_label("오늘의 박자 결과 — 연속 %d일 · 별·해금과 따로 기록돼요" % streak_n, 20, UiKit.MINT))
	elif is_compose:
		_box.add_child(_wrap_label("내가 만든 악보예요 — 연습 기록만 남고 별·해금에는 반영되지 않아요", 20, Color("c9b4ff")))
	elif practice:
		_box.add_child(_wrap_label("연습 모드 결과 — 별·해금·기록에는 반영되지 않아요", 20, Color("c9b4ff")))
	elif challenge:
		_box.add_child(_wrap_label("도전 모드 결과 — 1.25배속 · 가이드 없음 · 도전 기록에만 반영돼요", 20, Color("ffb37a")))

	# 2) 별 3개 (팝) — 연습 모드는 빈 별, 악보 공방(연습 성격)은 이번 연주 별을 보여 준다
	var practice_stars_only: bool = practice and not custom_result
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 26)
	_box.add_child(star_row)
	var shown_stars: int = 0 if practice_stars_only else stars
	for i in range(3):
		var filled: bool = i < shown_stars
		var sl := Label.new()
		if practice_stars_only:
			sl.text = "☆"
			sl.add_theme_color_override("font_color", Color("6f76a0"))
		else:
			sl.text = "★" if filled else "☆"
			var filled_col: Color = Color("ffb37a") if challenge else UiKit.GOLD
			sl.add_theme_color_override("font_color", filled_col if filled else Color("566090"))
		sl.add_theme_font_size_override("font_size", 54)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.custom_minimum_size = Vector2(64, 58)
		star_row.add_child(sl)
		_star_labels.append({"label": sl, "filled": filled})

	# 3) 정확도 + 한 줄 평
	var acc_lbl := UiKit.make_label("정확도 %.1f%%" % accuracy, 38, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	acc_lbl.name = "AccuracyLabel"
	_box.add_child(acc_lbl)
	var verdict_text := ""
	var verdict_col := UiKit.GOLD
	if is_compose:
		if cleared:
			verdict_text = "악보 연주 성공! 정확도 %.1f%%" % accuracy
			verdict_col = UiKit.MINT
		else:
			verdict_text = "아쉬워요! 다시 연주해 봐요 — 정확도 70% 이상이면 성공이에요!"
			verdict_col = Color("ff9a8a")
	elif is_daily:
		if cleared:
			var daily_blanks: Array = result.get("blank_first_try", [])
			var daily_ok := 0
			for b in daily_blanks:
				if bool((b as Dictionary).get("first_try", false)):
					daily_ok += 1
			verdict_text = "오늘의 박자 성공! 별 %d개" % stars
			if not daily_blanks.is_empty():
				verdict_text += " · 빈칸 %d/%d 첫 도전 성공" % [daily_ok, daily_blanks.size()]
			verdict_col = UiKit.MINT
		else:
			verdict_text = "아쉬워요! 오늘의 박자에 다시 도전해 봐요 — 정확도 70% 이상이면 성공이에요!"
			verdict_col = Color("ff9a8a")
	elif practice:
		verdict_text = "연습 결과예요. 별과 기록은 일반 모드에서 남겨요!"
		verdict_col = Color("c9b4ff")
	elif challenge:
		if cleared:
			if bool(save_summary.get("new_best_stars", false)):
				verdict_text = "도전 성공! 별 %d개 — 도전 최고 기록을 세웠어요!" % stars
			else:
				verdict_text = "도전 성공! 별 %d개 — 도전 기록에 남았어요!" % stars
			verdict_col = Color("ffb37a")
		else:
			verdict_text = "아쉬워요! 다시 도전 — 정확도 70% 이상이면 도전 성공이에요!"
			verdict_col = Color("ff9a8a")
	elif cleared:
		if not next_song_id.is_empty() and str(save_summary.get("new_unlock", "")) != "":
			verdict_text = "클리어! 다음 곡 「%s」이(가) 열렸어요!" % next_title
		elif stars >= 1:
			verdict_text = "클리어! 별 %d개를 받았어요!" % stars
		else:
			verdict_text = "클리어!"
		verdict_col = UiKit.MINT
	else:
		verdict_text = "아쉬워요! 다시 도전 — 정확도 70% 이상이면 별 1개를 받아요!"
		verdict_col = Color("ff9a8a")
	var verdict_lbl := _wrap_label(verdict_text, 24, verdict_col)
	verdict_lbl.name = "VerdictLabel"
	_box.add_child(verdict_lbl)

	# 4) 통계 칩
	var stats_row := HBoxContainer.new()
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 22)
	_box.add_child(stats_row)
	stats_row.add_child(UiKit.make_label("완벽 %d" % int(result.get("perfect", 0)), 22, UiKit.GOLD))
	stats_row.add_child(UiKit.make_label("좋아요 %d" % int(result.get("good", 0)), 22, UiKit.MINT))
	stats_row.add_child(UiKit.make_label("놓침 %d" % int(result.get("miss", 0)), 22, Color("ff9a8a")))
	stats_row.add_child(UiKit.make_label("헛탭 %d" % int(result.get("stray", 0)), 22, Color("ffb3c1")))
	stats_row.add_child(UiKit.make_label("최대 콤보 %d" % int(result.get("max_combo", 0)), 22, UiKit.CREAM))

	if bool(result.get("full_combo", false)) and not practice:
		_box.add_child(_wrap_label("풀콤보 달성! 모든 경계를 놓치지 않았어요", 21, UiKit.GOLD))
	if not practice:
		var sums_line := "한 마디 완성 %d/%d마디" % [int(result.get("measures_completed", 0)), int(result.get("measures_total", 0))]
		if int(result.get("perfect_measures", 0)) > 0:
			sums_line += "  ·  완벽한 마디 %d" % int(result.get("perfect_measures", 0))
		if int(save_summary.get("new_recipes", 0)) > 0:
			sums_line += "  ·  새 도감 %d마디" % int(save_summary.get("new_recipes", 0))
		_box.add_child(_wrap_label(sums_line, 19, UiKit.MUTED))

	# 구분선
	var sep := ColorRect.new()
	sep.color = Color(1.0, 0.81, 0.36, 0.25)
	sep.custom_minimum_size = Vector2(0, 2)
	_box.add_child(sep)

	# 5) 가장 많이 어긋난 박자
	_box.add_child(UiKit.make_label("가장 많이 어긋난 박자", 21, UiKit.GOLD))
	var errs: Array = result.get("error_summary", [])
	if errs.is_empty():
		var miss_n: int = int(result.get("miss", 0))
		if miss_n > 0:
			_box.add_child(_wrap_label("헛탭은 없었지만 경계 %d개를 놓쳤어요. 악보의 분수 합으로 경계 시각을 미리 계산해 보세요!" % miss_n, 20, Color("ffcf9a"), HORIZONTAL_ALIGNMENT_LEFT))
		else:
			_box.add_child(_wrap_label("어긋난 박자 없이 모두 맞혔어요!", 21, UiKit.MINT, HORIZONTAL_ALIGNMENT_LEFT))
	else:
		for e in errs:
			_box.add_child(_wrap_label("· %s" % str((e as Dictionary).get("text", "")), 21, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT))

	# 6) 빈칸 ? 풀이 (빈칸 마디가 있었을 때)
	var blanks: Array = result.get("blank_answers", [])
	if not blanks.is_empty():
		_box.add_child(UiKit.make_label("빈칸 ? 풀이", 21, Color("c9b4ff")))
		for b in blanks:
			var bd: Dictionary = b
			var m_idx: int = int(bd.get("measure", 0)) + 1
			var ok_try: bool = bool(bd.get("first_try", false))
			var tail := "첫 도전 성공!" if ok_try else "다음엔 첫 도전에 맞혀 봐요!"
			var line_text := "%d마디: ? = %s — %s · %s" % [m_idx, str(bd.get("answer", "")), str(bd.get("recipe_spaced", "")), tail]
			_box.add_child(_wrap_label(line_text, 18, UiKit.CREAM if ok_try else UiKit.SOFT_TEXT, HORIZONTAL_ALIGNMENT_LEFT))

	# 7) 버튼
	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer2.custom_minimum_size = Vector2(0, 4)
	_box.add_child(spacer2)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	_box.add_child(btn_row)
	var select_label := "곡 선택"
	if is_daily:
		select_label = "타이틀로"
	elif is_compose:
		select_label = "악보 공방으로"
	_select_btn = UiKit.make_button(select_label, false, 22, Vector2(180, 56))
	_select_btn.name = "SelectButton"
	_select_btn.pressed.connect(func(): select_pressed.emit())
	btn_row.add_child(_select_btn)
	var retry_label := "다시 연주하기" if is_compose else "다시 하기"
	_retry_btn = UiKit.make_button(retry_label, true, 24, Vector2(230 if is_compose else 210, 60))
	_retry_btn.name = "RetryButton"
	_retry_btn.pressed.connect(func(): retry_pressed.emit())
	btn_row.add_child(_retry_btn)
	UiKit.add_pulse(_retry_btn)
	var show_next: bool = not practice and not challenge and not custom_result and cleared and not next_song_id.is_empty()
	if show_next:
		_next_btn = UiKit.make_button("다음 곡: %s" % next_title, true, 21, Vector2(280, 60))
		_next_btn.name = "NextButton"
		_next_btn.pressed.connect(func(): next_pressed.emit())
		btn_row.add_child(_next_btn)
		UiKit.add_pulse(_next_btn)
	if is_daily:
		var copy_btn := UiKit.make_button("결과 복사", false, 21, Vector2(170, 56))
		copy_btn.name = "CopyButton"
		var share_text := str(context.get("share_text", ""))
		copy_btn.pressed.connect(func():
			if not share_text.is_empty():
				DisplayServer.clipboard_set(share_text)
				copy_btn.text = "복사했어요!"
		)
		btn_row.add_child(copy_btn)

	# 텍스트 배율 적용 + 결과에 맞는 색
	SettingsData.apply_text_scale(_box)
	if hc:
		title_lbl.add_theme_color_override("font_color", Color("ffe14d"))

	# 등장 애니메이션
	var motion_on: bool = not SettingsData.reduced_motion
	if motion_on:
		_panel.modulate.a = 0.0
		_panel.scale = Vector2(0.95, 0.95)
		_panel.pivot_offset = Vector2(CARD_W * 0.5, CARD_H * 0.5)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_panel, "modulate:a", 1.0, 0.18)
		tw.tween_property(_panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for i in range(_star_labels.size()):
			var entry: Dictionary = _star_labels[i]
			if not bool(entry["filled"]):
				continue
			var sl3: Label = entry["label"]
			sl3.modulate.a = 0.0
			sl3.scale = Vector2(0.2, 0.2)
			sl3.pivot_offset = Vector2(32, 29)
			var st := create_tween()
			st.tween_interval(0.2 + 0.15 * float(i))
			st.tween_callback(func(): sl3.modulate.a = 1.0)
			st.tween_property(sl3, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_panel.modulate.a = 1.0
		_panel.scale = Vector2.ONE
		for entry in _star_labels:
			(entry["label"] as Label).modulate.a = 1.0
			(entry["label"] as Label).scale = Vector2.ONE
	if _retry_btn != null:
		_retry_btn.grab_focus.call_deferred()

func close() -> void:
	_opened = false
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if not _opened:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		select_pressed.emit()

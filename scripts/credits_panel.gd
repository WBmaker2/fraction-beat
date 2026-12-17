extends Control
# 크레딧 & 업데이트 내역 오버레이
# 선행 프로젝트 fractional-spire/scripts/credits_panel.gd를 재사용해 분수 비트 문구·업데이트 형식으로 개조했다.
# 업데이트 내역 탭은 data/updates.json을 읽어 날짜별로 보여 준다.

signal closed

const UPDATES_PATH := "res://data/updates.json"
const CREDITS_TEXT := """분수 비트: 박자 속 분수 (Fraction Beat)
마디(1)를 분수 악보로 채우고 조각이 끝나는 박자에 별북을 두드리는 리듬 게임 · Godot 4.8 · GDScript · 웹(Compatibility)

[사용 에셋]
· Conductor by skibbl — MIT License (음악 동기화 오토로드, 카운트인·박자 연출)
· ChiptunePlayer by Kx Studios — MIT License (AI tools used in creation) — 채널 구성(Pulse 50%·25% / Triangle / Noise) 참고, 오프라인 합성 스크립트로 12곡 제작
· gdfxr by Haoyu Qiu — MIT License (sfxr by DrPetter) — 효과음 6종 생성
· Playful Inputs UI Kit by Head Quarters — CC0 1.0 (입력 아이콘)
· GodotX Label Up by Paulo Coutinho — MIT License (AI tools used in creation)
· Saltmire Spark / Juice / Trail by saltmire — MIT License (AI tools used in creation)
· PulseLite UI SFX by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free) — CC BY 4.0 (scripts MIT, AI tools used in creation)
· Universal Transition Shader by Cashew OldDew — CC0 1.0
· Settings Menu Lite by eXiForever — MIT License (AI tools used in creation)
· @icons by Voxy — MIT License (UI 아이콘 SVG 일부)
· Noto Sans KR by Google — SIL Open Font License 1.1 (원문: assets/fonts/NotoSansKR-OFL.txt)
· Godot Engine © Juan Linietsky, Ariel Manzur and contributors — MIT License

[참고 구현 — 게임·웹 빌드에 미포함]
· Rhythm Game Demo / Audio BPM Sync Demo by Godot Foundation — MIT License (오디오 클럭·1€ 필터 연구)
· Guitarrada by Sendo Estúdio — MIT License (판정·레이턴시 구조 연구)

[직접 만든 요소]
· 별빛 시계탑 배경·수직선 눈금자·별북·리듬 요정 도레: 이 프로젝트의 코드 벡터 드로잉
· 오리지널 12곡(1장 반달 행진·셋잇단 별빛·여덟 조각 시계·리듬 대행진 / 2장 질주하는 반달·여섯 조각 왈츠·촘촘한 여덟 조각·빈칸 대행진 / 3장 다섯 조각 별자리·스무 조각 시계·열두 조각 성당·시계탑의 마지막 종)과 타이틀 테마, 반주 루프 5종: 채널 구성 참고 오프라인 합성(tools/gen_music.py)
· 효과음 6종(gdfxr 생성, tools/gen_sfx.gd → OGG 변환)
· 12곡 악보·마디 도감 데이터: data/songs.json (악보 공방에서 만든 내 악보는 기기 안에 따로 저장)

[AI 활용 고지]
· ChiptunePlayer, Saltmire Spark·Juice·Trail, GodotX Label Up, PulseLite UI SFX, Settings Menu Lite는 제작자가 AI 보조 활용을 고지한 에셋입니다. (수작업 검토·테스트 완료)
· PulseLite UI SFX의 소리는 CC BY 4.0이므로 위 출처를 표시합니다.

[라이선스 안내]
· MIT / CC0 에셋은 자유롭게 사용·수정·배포할 수 있으며 저작권·라이선스 표시를 유지합니다.
· Noto Sans KR은 SIL Open Font License 1.1에 따라 사용하며 원문은 assets/fonts/NotoSansKR-OFL.txt에 있습니다."""

var _panel: PanelContainer
var _content_box: VBoxContainer
var _scroll: ScrollContainer
var _credits_tab: Button
var _updates_tab: Button
var _close_button: Button
var _active_tab: String = "credits"
var _built: bool = false

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()

func _build() -> void:
	if _built:
		return
	_built = true
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.04, 0.055, 0.13, 0.88)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	_panel = PanelContainer.new()
	_panel.name = "CreditsPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -540.0
	_panel.offset_right = 540.0
	_panel.offset_top = -330.0
	_panel.offset_bottom = 330.0
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL_BG, UiKit.GOLD, 3, 24, 22))
	add_child(_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_panel.add_child(outer)

	var title := UiKit.make_label("크레딧 & 업데이트 내역", 32, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	outer.add_child(title)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	outer.add_child(tabs)
	_credits_tab = UiKit.make_button("사용 에셋·라이선스", false, 18, Vector2(220, 44))
	_credits_tab.name = "CreditsTab"
	_credits_tab.pressed.connect(_show_tab.bind("credits"))
	tabs.add_child(_credits_tab)
	_updates_tab = UiKit.make_button("업데이트 내역", false, 18, Vector2(190, 44))
	_updates_tab.name = "UpdatesTab"
	_updates_tab.pressed.connect(_show_tab.bind("updates"))
	tabs.add_child(_updates_tab)

	_scroll = ScrollContainer.new()
	_scroll.name = "ContentScroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.name = "ContentBox"
	_content_box.custom_minimum_size = Vector2(1000, 0)
	_content_box.add_theme_constant_override("separation", 6)
	_scroll.add_child(_content_box)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	outer.add_child(bottom)
	_close_button = UiKit.make_button("닫기", true, 20, Vector2(190, 46))
	_close_button.name = "CloseButton"
	_close_button.pressed.connect(_close)
	bottom.add_child(_close_button)
	UiKit.add_pulse(_close_button)

func open(initial_tab: String = "credits") -> void:
	if not _built:
		_build()
	visible = true
	_show_tab(initial_tab)
	_apply_text_scale()
	_close_button.grab_focus.call_deferred()

func _apply_text_scale() -> void:
	SettingsData.apply_text_scale(self)

func _show_tab(tab: String) -> void:
	_active_tab = tab
	_credits_tab.add_theme_color_override("font_color", UiKit.GOLD if tab == "credits" else UiKit.CREAM)
	_updates_tab.add_theme_color_override("font_color", UiKit.GOLD if tab == "updates" else UiKit.CREAM)
	for child in _content_box.get_children():
		_content_box.remove_child(child)
		child.queue_free()
	if tab == "updates":
		_build_updates_content()
	else:
		_build_credits_content()
	_scroll.scroll_vertical = 0
	SettingsData.apply_text_scale(_content_box)

func _build_credits_content() -> void:
	var body := UiKit.make_label(CREDITS_TEXT, 18, UiKit.SOFT_TEXT)
	body.name = "CreditsText"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(980, 0)
	body.add_theme_constant_override("line_spacing", 6)
	_content_box.add_child(body)

func _build_updates_content() -> void:
	var entries: Array = []
	if FileAccess.file_exists(UPDATES_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UPDATES_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var data: Dictionary = parsed
			var list: Variant = data.get("entries", [])
			if typeof(list) == TYPE_ARRAY:
				entries = list as Array
		elif typeof(parsed) == TYPE_ARRAY:
			entries = parsed as Array
	if entries.is_empty():
		_content_box.add_child(UiKit.make_label("업데이트 내역을 불러오지 못했어요.", 20, UiKit.CREAM))
		return
	var entry_idx := 0
	for raw in entries:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw
		var header := UiKit.make_label("%s — %s" % [str(entry.get("date", "")), str(entry.get("title", ""))], 21, UiKit.GOLD)
		header.name = "UpdateHeader%d" % entry_idx
		entry_idx += 1
		header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		header.custom_minimum_size = Vector2(980, 0)
		_content_box.add_child(header)
		var items: Variant = entry.get("items", [])
		if typeof(items) == TYPE_ARRAY:
			for item in (items as Array):
				var line := UiKit.make_label("· %s" % str(item), 18, UiKit.SOFT_TEXT)
				line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				line.custom_minimum_size = Vector2(960, 0)
				_content_box.add_child(line)
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0, 10)
		_content_box.add_child(spacer)

func _close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

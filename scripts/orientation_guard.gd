extends Node
# OrientationGuard — 세로 화면이면 "가로로 돌려 주세요" 안내를 띄우고 게임을 잠시 멈춘다.
# 자동 로드. 가로로 돌리면 안내가 사라지고 멈춤이 풀린다. (fractional-spire 패턴 재사용)

var _layer: CanvasLayer
var _root: Control
var _active: bool = false
var _paused_by_me: bool = false
var _title: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.name = "OrientationLayer"
	_layer.layer = 96
	add_child(_layer)
	_root = Control.new()
	_root.name = "RotateHint"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	_layer.add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.055, 0.13, 0.96)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var card := PanelContainer.new()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -300.0
	card.offset_right = 300.0
	card.offset_top = -210.0
	card.offset_bottom = 210.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("20264a")
	sb.border_color = Color("ffcf5c")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", sb)
	_root.add_child(card)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	card.add_child(box)
	var icon := Label.new()
	icon.text = "←  →"
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 56)
	icon.add_theme_color_override("font_color", Color("ffcf5c"))
	box.add_child(icon)
	_title = Label.new()
	_title.text = "가로로 돌려 주세요"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_color_override("font_color", Color("fff4d6"))
	box.add_child(_title)
	var sub := Label.new()
	sub.text = "이 게임은 가로 화면에 맞춰져 있어요.\n기기를 가로로 돌리면 바로 이어서 플레이할 수 있어요."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", Color("9aa0c0"))
	box.add_child(sub)
	if not get_viewport().size_changed.is_connected(_update):
		get_viewport().size_changed.connect(_update)
	_update.call_deferred()

func _process(_delta: float) -> void:
	# 일부 웹 환경에서 size_changed가 창 회전 직후 늦게 오므로 주기적으로도 확인한다
	_update()

func is_portrait_guard_active() -> bool:
	return _active

func _update() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var sz: Vector2 = get_viewport().get_visible_rect().size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var portrait: bool = sz.y > sz.x * 1.08
	if portrait == _active:
		return
	_active = portrait
	if _root != null:
		_root.visible = portrait
	if portrait:
		if not get_tree().paused:
			get_tree().paused = true
			_paused_by_me = true
	else:
		if _paused_by_me:
			get_tree().paused = false
			_paused_by_me = false

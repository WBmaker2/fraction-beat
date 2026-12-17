extends Control
# PulseRing — 다음 단계 주 버튼 뒤에서 금빛 링이 은은하게 맥동 (reduced motion이면 정지 링)
# 선행 프로젝트 fraction-gems/scripts/pulse_ring.gd를 재사용했다. (전역 규칙: 다음 단계 버튼 btn-pulse)

const GOLD := Color("ffcf5c")
var _t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = -5.0
	offset_top = -5.0
	offset_right = 5.0
	offset_bottom = 5.0
	set_process(not SettingsData.reduced_motion)
	if not SettingsData.changed.is_connected(_on_settings_changed):
		SettingsData.changed.connect(_on_settings_changed)
	queue_redraw()

func _on_settings_changed() -> void:
	set_process(not SettingsData.reduced_motion)
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var alpha := 0.45
	if not SettingsData.reduced_motion:
		alpha = 0.25 + 0.6 * (0.5 + 0.5 * sin(_t * 3.4))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(GOLD.r, GOLD.g, GOLD.b, alpha)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(17)
	draw_style_box(sb, Rect2(Vector2(-5.0, -5.0), size + Vector2(10.0, 10.0)))

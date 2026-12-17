extends CanvasLayer
# HighContrastOverlay — 고대비 테마가 켜지면 화면 후처리 셰이더로 명암·채도를 높인다.
# 자동 로드. 설정(SettingsData.high_contrast)이 바뀌면 즉시 켜고 끈다. (fractional-spire 패턴 재사용)

const SHADER_PATH := "res://shaders/high_contrast.gdshader"

var _copy: BackBufferCopy
var _rect: ColorRect

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_copy = BackBufferCopy.new()
	_copy.name = "BackBufferCopy"
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_copy)
	_rect = ColorRect.new()
	_rect.name = "HighContrastRect"
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	if ResourceLoader.exists(SHADER_PATH):
		mat.shader = load(SHADER_PATH) as Shader
	_rect.material = mat
	add_child(_rect)
	if has_node("/root/SettingsData") and not SettingsData.changed.is_connected(_sync):
		SettingsData.changed.connect(_sync)
	_sync()

func _sync() -> void:
	var enabled: bool = false
	if has_node("/root/SettingsData"):
		enabled = bool(SettingsData.high_contrast)
	if _copy != null:
		_copy.visible = enabled
	if _rect != null:
		_rect.visible = enabled

func is_active() -> bool:
	return _rect != null and _rect.visible

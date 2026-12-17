extends CanvasLayer
# Transition — Universal Transition Shader(CC0)를 이용한 씬 전환 (자동 로드)
# 선행 프로젝트 fraction-gems·fractional-spire/scripts/scene_transition.gd를 재사용했다.
# 전환 중에는 최상위 레이어가 입력을 막는다. 움직임 줄이기면 짧은 페이드로 처리한다.

const SHADER_PATH := "res://shaders/universal_transition.gdshader"
const DEFAULT_DURATION := 0.36

var _overlay: ColorRect
var _mat: ShaderMaterial
var _busy: bool = false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = ColorRect.new()
	_overlay.name = "TransitionOverlay"
	_overlay.color = Color("0d1129")
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	var shader_res: Resource = load(SHADER_PATH)
	if shader_res is Shader:
		_mat.shader = shader_res as Shader
	_mat.set_shader_parameter("transition_type", 3)
	_mat.set_shader_parameter("sectors", 12)
	_mat.set_shader_parameter("clock_feather", 0.35)
	_mat.set_shader_parameter("use_sprite_alpha", false)
	_mat.set_shader_parameter("use_transition_texture", false)
	_mat.set_shader_parameter("invert", false)
	_mat.set_shader_parameter("progress", 0.0)
	_overlay.material = _mat
	add_child(_overlay)

func is_busy() -> bool:
	return _busy

func change_scene(path: String, duration: float = DEFAULT_DURATION) -> void:
	if _busy:
		return
	_busy = true
	var dur: float = 0.12 if SettingsData.reduced_motion else duration
	if has_node("/root/Feel"):
		Feel.sfx(&"transition", -8.0)
	_overlay.visible = true
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_mat.set_shader_parameter("invert", false)
	_mat.set_shader_parameter("progress", 0.0)
	var tween_in := create_tween()
	tween_in.tween_method(_set_progress, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween_in.finished
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		_overlay.visible = false
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = false
		push_error("Transition: 씬을 바꾸지 못했습니다: %s (오류 %d)" % [path, err])
		return
	await get_tree().process_frame
	await get_tree().process_frame
	_mat.set_shader_parameter("invert", true)
	_mat.set_shader_parameter("progress", 0.0)
	var tween_out := create_tween()
	tween_out.tween_method(_set_progress, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween_out.finished
	_mat.set_shader_parameter("invert", false)
	_mat.set_shader_parameter("progress", 0.0)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false

func _set_progress(value: float) -> void:
	_mat.set_shader_parameter("progress", value)

extends Control
# pause_overlay_input.gd — 일시정지 오버레이에서 Esc를 누르면 "계속하기"(3클릭 재개)를 시작한다.
# 설정 오버레이가 위에 떠 있을 때는 stage.can_resume_from_overlay()가 false라 동작하지 않는다.

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		var stage := get_parent()
		if stage != null and stage.has_method("can_resume_from_overlay") and bool(stage.call("can_resume_from_overlay")):
			get_viewport().set_input_as_handled()
			stage.call("request_resume_from_overlay")

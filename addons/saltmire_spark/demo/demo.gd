extends Node2D
## Self-playing showcase: each burst below is a SINGLE call to Spark.
## Click or press Space to jump to the next demo.

@onready var label: Label = $UI/Effect
var _i := 0
var _skip := false

const MODES := [
	"hit",
	"explode",
	"pickup",
	"dust",
	"confetti",
	"custom",
]


func _ready() -> void:
	_loop()


func _loop() -> void:
	while true:
		var name: String = MODES[_i % MODES.size()]
		label.text = _label_for(name)
		Spark.clear()
		# rapid repeats so the effect is always on screen
		for rep in 6:
			var pos := Vector2(
				randf_range(360, 920),
				randf_range(220, 500))
			match name:
				"hit":      Spark.burst(pos, "hit")
				"explode":  Spark.burst(pos, "explode")
				"pickup":   Spark.burst(pos, "pickup")
				"dust":     Spark.burst(pos, "dust")
				"confetti": Spark.burst(pos, "confetti")
				"custom":   Spark.burst(pos, {
					"amount": 20, "color": Color(0.5, 0.9, 1.0),
					"color2": Color(0.3, 0.4, 1.0, 0), "speed": 300.0,
					"lifetime": 0.6, "size": 4.0, "gravity": 120.0, "spread": TAU,
				})
			if await _pause(0.45):
				break
		_i += 1


func _label_for(name: String) -> String:
	if name == "custom":
		return "Spark.burst(pos, {...})"
	return "Spark.burst(pos, \"%s\")" % name


# returns true if skipped
func _pause(seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		if _skip:
			_skip = false
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE):
		_skip = true

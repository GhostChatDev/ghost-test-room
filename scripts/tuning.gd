extends Node

var data: Dictionary

func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://FEEL.json"))
	var error := validate(parsed)
	if not error.is_empty():
		push_error(error)
		get_tree().quit(1)
		return
	data = parsed
	Engine.physics_ticks_per_second = int(n("physics_hz"))

# Return an error in both debug and release; optional effects may be zero.
func validate(candidate: Variant) -> String:
	if not candidate is Dictionary:
		return "FEEL.json must contain an object"
	var positive := ["physics_hz", "tile_px", "accel_s", "brake_s", "jump_apex_s", "hero_hp", "enemy_hp", "body_width_px", "body_height_px"]
	for key: String in positive:
		if not candidate.has(key):
			return "Missing tuning: " + key
	for key: String in candidate:
		var value: Variant = candidate[key]
		var numbers: Array = value if value is Array else [value]
		if value is Array and value.size() != 3:
			return "Combo arrays need three strikes: " + key
		for number: Variant in numbers:
			if not (number is float or number is int) or not is_finite(float(number)):
				return "Feel values must be finite numbers: " + key
			if float(number) < 0.0 or (key in positive or key == "combo_active_frames") and float(number) == 0.0:
				return "Invalid feel value: " + key
	return ""

func n(key: String) -> float:
	assert(data.has(key), "Missing tuning: " + key)
	return float(data[key])

func frames(key: String, strike: int) -> int:
	return int(data[key][strike])

func gravity() -> float:
	return 2.0 * n("jump_height_tiles") * n("tile_px") / pow(n("jump_apex_s"), 2)

func jump_speed() -> float:
	return gravity() * n("jump_apex_s")

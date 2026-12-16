extends Node

var data: Dictionary

func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://FEEL.json"))
	assert(parsed is Dictionary, "FEEL.json must contain an object")
	data = parsed
	for key: String in data:
		var value: Variant = data[key]
		if value is Array:
			assert(value.size() == 3, "Combo arrays need three strikes")
			for number: Variant in value:
				assert(float(number) > 0.0, "Feel values must be positive")
		else:
			assert(float(value) > 0.0, "Feel values must be positive")
	Engine.physics_ticks_per_second = int(n("physics_hz"))

func n(key: String) -> float:
	assert(data.has(key), "Missing tuning: " + key)
	return float(data[key])

func frames(key: String, strike: int) -> int:
	return int(data[key][strike])

func gravity() -> float:
	return 2.0 * n("jump_height_tiles") * n("tile_px") / pow(n("jump_apex_s"), 2)

func jump_speed() -> float:
	return gravity() * n("jump_apex_s")

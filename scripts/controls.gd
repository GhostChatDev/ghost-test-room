extends Node

func _ready() -> void:
	bind("left", [KEY_A, KEY_LEFT], JOY_BUTTON_DPAD_LEFT)
	bind("right", [KEY_D, KEY_RIGHT], JOY_BUTTON_DPAD_RIGHT)
	bind("jump", [KEY_SPACE], JOY_BUTTON_A)
	bind("dash", [KEY_SHIFT], JOY_BUTTON_B)
	bind("attack", [KEY_J], JOY_BUTTON_X)
	bind("pause", [KEY_ESCAPE], JOY_BUTTON_START)
	bind("start", [KEY_ENTER], JOY_BUTTON_A)
	for side: int in [-1, 1]:
		var axis := InputEventJoypadMotion.new()
		axis.axis = JOY_AXIS_LEFT_X
		axis.axis_value = float(side)
		InputMap.action_add_event("left" if side < 0 else "right", axis)

func bind(action: String, keys: Array, pad: int) -> void:
	InputMap.add_action(action, Tune.n("input_deadzone"))
	for code: int in keys:
		var key := InputEventKey.new()
		key.physical_keycode = code
		InputMap.action_add_event(action, key)
	var button := InputEventJoypadButton.new()
	button.button_index = pad
	InputMap.action_add_event(action, button)

class_name ActInput
extends RefCounted
## The buttons of the action kit, for keyboard and controller, added by code when they are missing.
## read() packs them into one whole number, so a bot, a replay or a test can drive a hero the same way.

const LEFT: int = 1
const RIGHT: int = 2
const UP: int = 4
const DOWN: int = 8
const JUMP: int = 16
const ATTACK: int = 32
const SHOOT: int = 64
const DASH: int = 128
const SPECIAL: int = 256             # parry
const AIM: int = 512                 # stand still and aim

## action -> [bit, keys, controller button (-1 none), axis (-1 none), direction of the axis]
const ACTIONS: Dictionary = {
	"act_left": [LEFT, [KEY_LEFT, KEY_A], JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0],
	"act_right": [RIGHT, [KEY_RIGHT, KEY_D], JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0],
	"act_up": [UP, [KEY_UP, KEY_W], JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0],
	"act_down": [DOWN, [KEY_DOWN, KEY_S], JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0],
	"act_jump": [JUMP, [KEY_Z, KEY_SPACE], JOY_BUTTON_A, -1, 0.0],
	"act_attack": [ATTACK, [KEY_X, KEY_J], JOY_BUTTON_X, -1, 0.0],
	"act_shoot": [SHOOT, [KEY_V, KEY_K], JOY_BUTTON_Y, -1, 0.0],
	"act_dash": [DASH, [KEY_C, KEY_L, KEY_SHIFT], JOY_BUTTON_B, -1, 0.0],
	"act_special": [SPECIAL, [KEY_F, KEY_I], JOY_BUTTON_LEFT_SHOULDER, -1, 0.0],
	"act_aim": [AIM, [KEY_G, KEY_O], JOY_BUTTON_RIGHT_SHOULDER, -1, 0.0],
}
const DEADZONE: float = 0.35


static func setup() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		var spec: Array = ACTIONS[action]
		for key: Key in spec[1]:
			var k := InputEventKey.new()
			k.physical_keycode = key
			InputMap.action_add_event(action, k)
		if spec[2] >= 0:
			var b := InputEventJoypadButton.new()
			b.device = -1
			b.button_index = spec[2]
			InputMap.action_add_event(action, b)
		if spec[3] >= 0:
			var a := InputEventJoypadMotion.new()
			a.device = -1
			a.axis = spec[3]
			a.axis_value = spec[4]
			InputMap.action_add_event(action, a)


## The buttons held in this step. A press shorter than a step still counts for one step.
static func read() -> int:
	var bits := 0
	for action: String in ACTIONS:
		if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
			bits |= ACTIONS[action][0]
	return bits

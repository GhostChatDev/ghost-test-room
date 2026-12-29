@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## Plain names for keys and buttons, both ways, for every job that has to do with input. Use it with preload("names.gd").
##   space  a  1  left  shift  ctrl+s  kp_1        keys, by their place on the keyboard (so WASD is right on every layout)
##   mouse_left  mouse_right  mouse_wheel_up ...    the mouse
##   pad_a  pad_left_shoulder  pad_up ...           a pad; xbox letters, by place
##   pad_left_x-  pad_right_y+  pad_left_trigger    a stick in one direction, a trigger

const MOUSE: Dictionary[String, int] = {
	"mouse_left": MOUSE_BUTTON_LEFT, "mouse_right": MOUSE_BUTTON_RIGHT, "mouse_middle": MOUSE_BUTTON_MIDDLE, "mouse_wheel_up": MOUSE_BUTTON_WHEEL_UP,
	"mouse_wheel_down": MOUSE_BUTTON_WHEEL_DOWN, "mouse_wheel_left": MOUSE_BUTTON_WHEEL_LEFT, "mouse_wheel_right": MOUSE_BUTTON_WHEEL_RIGHT,
	"mouse_back": MOUSE_BUTTON_XBUTTON1, "mouse_forward": MOUSE_BUTTON_XBUTTON2,
}
const PAD: Dictionary[String, int] = {
	"pad_a": JOY_BUTTON_A, "pad_b": JOY_BUTTON_B, "pad_x": JOY_BUTTON_X, "pad_y": JOY_BUTTON_Y, "pad_back": JOY_BUTTON_BACK, "pad_guide": JOY_BUTTON_GUIDE,
	"pad_start": JOY_BUTTON_START, "pad_left_stick": JOY_BUTTON_LEFT_STICK, "pad_right_stick": JOY_BUTTON_RIGHT_STICK,
	"pad_left_shoulder": JOY_BUTTON_LEFT_SHOULDER, "pad_right_shoulder": JOY_BUTTON_RIGHT_SHOULDER,
	"pad_up": JOY_BUTTON_DPAD_UP, "pad_down": JOY_BUTTON_DPAD_DOWN, "pad_left": JOY_BUTTON_DPAD_LEFT, "pad_right": JOY_BUTTON_DPAD_RIGHT,
}
const STICK: Dictionary[String, int] = {
	"pad_left_x": JOY_AXIS_LEFT_X, "pad_left_y": JOY_AXIS_LEFT_Y, "pad_right_x": JOY_AXIS_RIGHT_X, "pad_right_y": JOY_AXIS_RIGHT_Y,
}
const TRIGGER: Dictionary[String, int] = {"pad_left_trigger": JOY_AXIS_TRIGGER_LEFT, "pad_right_trigger": JOY_AXIS_TRIGGER_RIGHT}
const SAME: Dictionary[String, String] = {
	"esc": "escape", "return": "enter", "control": "ctrl", "del": "delete", "ins": "insert", "page_up": "pageup", "page_down": "pagedown", "spacebar": "space",
	"pad_lb": "pad_left_shoulder", "pad_rb": "pad_right_shoulder", "pad_lt": "pad_left_trigger", "pad_rt": "pad_right_trigger",
	"pad_l1": "pad_left_shoulder", "pad_r1": "pad_right_shoulder", "pad_l2": "pad_left_trigger", "pad_r2": "pad_right_trigger",
	"pad_l3": "pad_left_stick", "pad_r3": "pad_right_stick", "pad_select": "pad_back", "mouse_1": "mouse_left", "mouse_2": "mouse_right",
	",": "comma", ".": "period", "-": "minus", "/": "slash", ";": "semicolon", "`": "quoteleft", "'": "apostrophe", "=": "equal",
}
const HOLD: Array[String] = ["ctrl", "shift", "alt", "meta"]


## The event for a name, or null.
static func event(said: String) -> InputEvent:
	var name := said.strip_edges().to_lower().replace(" ", "_")
	name = SAME.get(name, name)
	if name in MOUSE:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE[name] as MouseButton
		mouse.device = -1
		return mouse
	if name in PAD:
		var button := InputEventJoypadButton.new()
		button.button_index = PAD[name] as JoyButton
		button.device = -1
		return button
	var stick := name.left(-1)
	if name in TRIGGER or (stick in STICK and name[-1] in ["-", "+"]):
		var axis := InputEventJoypadMotion.new()
		axis.axis = (TRIGGER[name] if name in TRIGGER else STICK[stick]) as JoyAxis
		axis.axis_value = -1.0 if name.ends_with("-") else 1.0
		axis.device = -1
		return axis
	var parts := Array(name.split("+", false)) if name != "+" else ["plus"]
	var last: String = parts.pop_back() if not parts.is_empty() else ""
	var code := _keys().get(SAME.get(last, last), 0) as int
	if code == 0 or not parts.all(func(p: String) -> bool: return SAME.get(p, p) in HOLD):
		return null
	var key := InputEventKey.new()
	key.physical_keycode = code as Key
	key.device = -1
	for part: String in parts:
		key.set(SAME.get(part, part) + "_pressed", true)
	return key


static func name_of(e: InputEvent) -> String:
	if e is InputEventMouseButton:
		return _find(MOUSE, (e as InputEventMouseButton).button_index)
	if e is InputEventJoypadButton:
		return _find(PAD, (e as InputEventJoypadButton).button_index)
	if e is InputEventJoypadMotion:
		var motion := e as InputEventJoypadMotion
		return _find(TRIGGER, motion.axis) if motion.axis in TRIGGER.values() else _find(STICK, motion.axis) + ("-" if motion.axis_value < 0.0 else "+")
	if e is InputEventKey:
		var key := e as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != 0 else (key.keycode if key.keycode != 0 else key.key_label)
		var held := HOLD.filter(func(h: String) -> bool: return key.get(h + "_pressed"))
		return "+".join(held + [_plain(code)])
	return e.as_text()


## All names, for a helpful "did you mean".
static func all() -> Array:
	var axes := []
	for stick in STICK:
		axes.append_array([stick + "-", stick + "+"])
	return _keys().keys() + MOUSE.keys() + PAD.keys() + axes + TRIGGER.keys()


static func like(said: String) -> String:
	var best := ""
	var most := 0.3
	for name: String in all():
		var same := said.to_lower().similarity(name)
		if same > most:
			most = same
			best = name
	return " Did you mean \"%s\"?" % best if best != "" else ""


static func _find(names: Dictionary, index: int) -> String:
	var name: Variant = names.find_key(index)
	return name if name != null else "button_%d" % index


static func _plain(code: int) -> String:
	return OS.get_keycode_string(code as Key).to_lower().replace(" ", "_")


static func _keys() -> Dictionary:
	var out := {}
	for code: int in range(KEY_SPACE, KEY_ASCIITILDE + 1) + range(KEY_ESCAPE, KEY_F24 + 1) + range(KEY_KP_MULTIPLY, KEY_KP_9 + 1):
		var name := _plain(code)
		if name != "" and not name in out and name != "unknown":
			out[name] = code
	return out

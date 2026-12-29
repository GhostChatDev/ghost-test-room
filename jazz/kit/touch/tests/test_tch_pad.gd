extends TestKit
## Real touches on the pad come out as actions, never lost, never stuck, and never as a mouse click for the game below. In every project, whatever its picture is:
## ways of a finger are in points.

const PLAY: Dictionary = {"move": "cross", "buttons": [["A", "JUMP"], ["X", "CUT"], ["RT", "SUPER"]]}
const ROAM: Dictionary = {"move": "stick", "look": true, "buttons": [["A", "JUMP"]]}

var pad: TchPad


class Below extends Node:
	var clicks: int = 0
	var turned: Vector2 = Vector2.ZERO
	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			clicks += 1
		if e is InputEventMouseMotion and e.device == TchPad.SWIPE:
			turned += e.relative


func run() -> void:
	root.size = Vector2i(1280, 720)
	for a: Array in [["t_a", _button(JOY_BUTTON_A)], ["t_x", _button(JOY_BUTTON_X)], ["t_rt", _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], ["t_l", _button(JOY_BUTTON_DPAD_LEFT)], ["t_r", _button(JOY_BUTTON_DPAD_RIGHT)], ["t_d", _button(JOY_BUTTON_DPAD_DOWN)], ["t_sx", _axis(JOY_AXIS_LEFT_X, 1.0)]]:
		InputMap.add_action(a[0], 0.3)
		InputMap.action_add_event(a[0], a[1])
	var below := Below.new()
	root.add_child(below)
	TchPad.fingers = false
	TchPad.begin({"play": PLAY, "roam": ROAM, "menu": {"tap": true, "move": "cross", "buttons": [["A", "YES"]]}})
	pad = TchPad._one
	await frames(2)
	check(not pad.visible and not TchPad.on(), "without a touch there is nothing to see")
	touch(0, _at("A"), true)
	touch(0, _at("A"), false)
	await frames(2)
	check(pad.visible and TchPad.on() and not Input.is_action_pressed("t_a"), "the first touch shows the buttons and presses none")
	below.clicks = 0

	touch(0, _at("A"), true)
	await frames(2)
	check(Input.is_action_pressed("t_a"), "a touch on A is button A of controller 1")
	touch(1, _at("RT"), true)
	touch(2, pad.spots.pad.at + Vector2(-60, 60) * pad.point, true)
	await frames(2)
	check(Input.is_action_pressed("t_a") and Input.is_action_pressed("t_rt") and Input.is_action_pressed("t_l") and Input.is_action_pressed("t_d"), "three fingers: A, the trigger, and left with down")
	drag(2, pad._middle + Vector2(70, 0) * pad.point)
	await frames(HOLDS)
	check(Input.is_action_pressed("t_r") and not Input.is_action_pressed("t_l") and not Input.is_action_pressed("t_d"), "the thumb rolls over to the right")
	drag(2, pad._middle + Vector2(400, 0) * pad.point)
	drag(2, pad._middle + Vector2(-60, 0) * pad.point)
	await frames(HOLDS)
	check(Input.is_action_pressed("t_l") and not Input.is_action_pressed("t_r"), "far out and a short move back is already the other way")
	for i in 3:
		touch(i, Vector2.ZERO, false)
	await frames(HOLDS)
	check(_none(), "all let go")
	check(below.clicks == 0, "no click reached the game through the buttons")

	touch(0, _at("X"), true)
	touch(0, _at("X"), false)
	await frames(1)
	check(Input.is_action_pressed("t_x"), "a tap shorter than a step still counts")
	await frames(HOLDS)
	check(not Input.is_action_pressed("t_x"), "and ends")
	var presses := 0
	for i in 2:
		touch(0, _at("X"), true)
		touch(0, _at("X"), false)
	for i in 12:
		await physics_frame
		presses += int(Input.is_action_just_pressed("t_x"))
	check(presses == 2, "two quick taps are two presses: %d" % presses)
	touch(0, _at("X"), true)
	await frames(HOLDS)
	drag(0, _at("A"))
	await frames(HOLDS)
	check(Input.is_action_pressed("t_a") and not Input.is_action_pressed("t_x"), "a thumb slides from X to A")
	TchPad.use("roam")
	await frames(2)
	check(_none(), "another layout lets go of everything")
	touch(0, Vector2.ZERO, false)

	touch(0, pad.spots.pad.at + Vector2(60, 0) * pad.point, true)
	await frames(2)
	check(Input.get_action_strength("t_sx") > 0.4, "the stick has a strength: %.2f" % Input.get_action_strength("t_sx"))
	var free := Vector2(root.get_visible_rect().size.x * 0.55, 80)
	touch(1, free, true)
	drag(1, free + Vector2(50, 0), Vector2(50, 0))
	await frames(2)
	check(below.turned.x > 20, "a finger beside the buttons turns the view: %.0f px" % below.turned.x)
	check(below.clicks == 0, "without a click")
	touch(0, Vector2.ZERO, false)
	touch(1, Vector2.ZERO, false)
	TchPad.use("off")
	await frames(2)
	touch(0, free, true)
	touch(0, free, false)
	await frames(2)
	check(below.clicks == 1, "with no pad a touch is a click, for menus")
	TchPad.use("menu")
	await frames(2)
	below.clicks = 0
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.add_action("t_click")
	InputMap.action_add_event("t_click", click)
	touch(0, free, true)
	await frames(2)
	check(Input.is_action_pressed("t_click") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and below.clicks == 1, "a tap in a menu is a click for games that read the mouse as an action (%d, %s, %s)" % [below.clicks, Input.is_action_pressed("t_click"), Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)])
	check(root.get_mouse_position().distance_to(free) < 2.0, "at the place of the finger: %s" % root.get_mouse_position())
	touch(0, free, false)
	await frames(2)
	check(not Input.is_action_pressed("t_click"), "and ends with it")
	TchPad.use("play")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	Input.parse_input_event(k)
	await frames(2)
	check(not pad.visible, "a key puts the buttons away")
	touch(0, _at("A"), true)
	touch(0, _at("A"), false)
	touch(0, _at("A"), true)
	await frames(2)
	check(Input.is_action_pressed("t_a"), "touching brings them back")
	TchPad.finish()
	await frames(3)
	check(_none() and not is_instance_valid(pad), "the end of a game lets go and takes them away")


const HOLDS: int = 6


func _none() -> bool:
	return not ["t_a", "t_x", "t_rt", "t_l", "t_r", "t_d", "t_sx"].any(func(a: String) -> bool: return Input.is_action_pressed(a))


func _at(which: String) -> Vector2:
	return pad.spots.buttons.filter(func(b: Dictionary) -> bool: return b.name == which)[0].at


func _window(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func touch(finger: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = _window(at)
	e.pressed = down
	Input.parse_input_event(e)


func drag(finger: int, to: Vector2, by: Vector2 = Vector2.ZERO) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = _window(to)
	e.relative = by * root.get_final_transform().get_scale()
	Input.parse_input_event(e)


static func _button(which: JoyButton) -> InputEvent:
	var e := InputEventJoypadButton.new()
	e.button_index = which
	return e


static func _axis(which: JoyAxis, way: float) -> InputEvent:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = way
	return e

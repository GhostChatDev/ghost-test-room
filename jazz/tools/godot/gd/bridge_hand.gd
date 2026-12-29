@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## The hands of the player. A list of moves (lib/moves.mjs) becomes real input events, each put in right before the step it is meant for,
## so _input, Input.is_action_just_pressed() and buttons on the screen all see it in that step. Places are pixels of the picture (bridge_eye.gd).

const Names := preload("names.gd")
const HOLD: Array[String] = ["ctrl", "shift", "alt", "meta"]

var held: Dictionary[String, InputEvent] = {}   # what is down now, by the name that was said
var mouse := Vector2.ZERO                       # in the picture

var note: String = ""                           # what the reader must know of the last plan

var _eye: RefCounted
var _todo: Array[Dictionary] = []               # {at (step), order, run}, sorted
var _out: Array[InputEvent] = []              # the events of this step
var _warp := Vector2.INF                        # where the real pointer has to go, in the window
var _echo := Vector2.INF                        # the place that the window system still has to tell us
var _deaf: int = 0
var _buttons: int = 0
var _fingers: Dictionary[int, Vector2] = {}


func _init(eye: RefCounted) -> void:
	_eye = eye


## Takes a list; `now` is the number of steps that are over. A refusal in words, or "".
func plan(list: Array, now: int) -> String:
	var more: Array[Dictionary] = []
	for m: Dictionary in list:
		var why := _spread(m, now + int(m.at), int(m.len), more)
		if why != "":
			return why
	note = ""
	for one in more:
		if one.has("press"):
			_free(one, more, now)
	_todo.append_array(more)
	var order := 0
	for one in _todo:                           # sort() does not keep the order of equal ones
		one.order = order
		order += 1
	_todo.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [a.at, a.late, a.order] < [b.at, b.late, b.order])
	return ""


## A hand lets go before it presses the same thing again: the step before, when there is one.
func _free(press_: Dictionary, more: Array[Dictionary], now: int) -> void:
	var up := false
	for one in _todo + more:
		if one.lets == press_.press and one.at >= press_.at and one.get("born", now) < press_.at + (0 if one in more else 1):
			one.at = maxi(press_.at - 1, now)
			up = true
	if held.has(press_.press) and press_.at == now and (up or press_.short):
		if not up:
			_put(more, now, release.bind(press_.press), press_.press)
		note = "%s was still down: it was let go and pressed in the same step, which a game that only looks at is_action_pressed() does not notice. A clean new press: at 1." % press_.press


## Everything that belongs before the step after `now`.
func feed(now: int) -> void:
	while not _todo.is_empty() and _todo[0].at <= now:
		(_todo.pop_front().run as Callable).call()
	_give()


## First the real pointer, when it has to move, then the events of this step. They wait in Godot's own queue and go out right before the next step,
## as if they came from the window.
func _give() -> void:
	if _warp.is_finite():
		_settle(_warp)
		_warp = Vector2.INF
	var own := Input.use_accumulated_input
	Input.use_accumulated_input = true
	for event in _out:
		Input.parse_input_event(event)
	Input.use_accumulated_input = own
	_out.clear()


## get_global_mouse_position() asks the real pointer, so that goes along. The window system tells us so a little later, as a motion to that place;
## in the middle of the next click it would drag the mouse away from the button. So we wait for it here.
func _settle(at: Vector2) -> void:
	if DisplayServer.get_name() == "headless" or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	if not root.window_input.is_connected(_heard):
		root.window_input.connect(_heard)
	var before := DisplayServer.mouse_get_position()
	_echo = at
	DisplayServer.warp_mouse(at)
	if DisplayServer.mouse_get_position() != before and _deaf < 3:
		var stop := Time.get_ticks_msec() + 300
		while _echo.is_finite() and Time.get_ticks_msec() < stop:
			DisplayServer.process_events()
			OS.delay_usec(100)
		_deaf = _deaf + 1 if _echo.is_finite() else 0         # a system that says nothing is not waited for again and again
	_echo = Vector2.INF


func _heard(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _echo.is_finite() and (event as InputEventMouseMotion).position.distance_to(_echo) < 2.0:
		_echo = Vector2.INF


## What is down, and for how long: "act_right (30 steps more)".
func said(now: int) -> Array:
	return held.keys().map(func(name: String) -> String:
		for one in _todo:
			if one.get("lets") == name:
				return "%s (%d more)" % [name, one.at - now]
		return name)


func _press(into: Array[Dictionary], at: int, name: String, length: int) -> void:
	_put(into, at, press.bind(name, event_for(name)))
	into[-1].merge({"press": name, "short": length > 0})
	if length > 0:
		_put(into, at + length, release.bind(name), name)
		into[-1].born = at


func _put(into: Array[Dictionary], at: int, run: Callable, lets: String = "") -> void:
	into.append({"at": at, "late": 0 if lets != "" else 1, "run": run, "lets": lets})     # let go first: then the same thing can be pressed anew in that step


func _spread(m: Dictionary, at: int, length: int, into: Array[Dictionary]) -> String:
	var a := Vector2(float(m.get("x", 0)), float(m.get("y", 0)))
	var b := Vector2(float(m.get("x2", 0)), float(m.get("y2", 0)))
	match m.do:
		"press":
			if event_for(m.what) == null:
				return unknown(m.what)
			_press(into, at, m.what, length)
		"release":
			_put(into, at, release.bind(m.what), m.what)
		"stick":
			_put(into, at, _stick.bind(m.what, a))
			if length > 0:
				_put(into, at + length, _stick.bind(m.what, Vector2.ZERO), "stick " + str(m.what))
		"mouse":
			for i in maxi(length, 1):
				_put(into, at + i, _glide.bind(a, maxi(length, 1) - i))
		"mouse_by":
			for i in maxi(length, 1):
				_put(into, at + i, _move.bind(a / maxi(length, 1), true))
		"click":
			_put(into, at, _move.bind(a, false))
			_put(into, at, press.bind(m.what, event_for(m.what)))
			_put(into, at + 1, release.bind(m.what), m.what)
		"drag":
			_put(into, at, _move.bind(a, false))
			_put(into, at, press.bind(m.what, event_for(m.what)))
			for i in range(1, length + 1):
				_put(into, at + i, _move.bind(a.lerp(b, float(i) / length), false))
			_put(into, at + length + 1, release.bind(m.what), m.what)
		"touch":
			_put(into, at, _touch.bind(int(m.finger), a, true))
			for i in range(1, length):
				if a != b:
					_put(into, at + i, _slide.bind(int(m.finger), a.lerp(b, float(i) / maxi(length - 1, 1))))
			_put(into, at + length, _touch.bind(int(m.finger), b, false), "finger")
		"wheel":
			for i in int(m.times):
				_put(into, at + i, _notch.bind(m.what))
		"text":
			_put(into, at, _type.bind(m.text))
	return ""


## An action of the game becomes the first key, button or mouse button that it has, as if a hand had pressed that.
func event_for(said_name: String) -> InputEvent:
	var name := action_for(said_name)
	var out: InputEvent = null
	if InputMap.has_action(name):
		var all := InputMap.action_get_events(name)
		for kind: Variant in [InputEventKey, InputEventJoypadButton, InputEventMouseButton, InputEventJoypadMotion]:
			for e in all:
				if out == null and is_instance_of(e, kind):
					out = e.duplicate()
		if out == null:
			var bare := InputEventAction.new()
			bare.action = name
			return bare
	else:
		out = Names.event(name.trim_prefix("key:"))
	if out == null:
		return null
	out.device = InputEvent.DEVICE_ID_KEYBOARD if out is InputEventKey else InputEvent.DEVICE_ID_MOUSE if out is InputEventMouse else 0
	if out is InputEventKey:
		var key := out as InputEventKey
		if key.keycode == 0:
			key.keycode = key.physical_keycode if key.physical_keycode != 0 else key.key_label
		if key.physical_keycode == 0:
			key.physical_keycode = key.keycode
		key.key_label = key.keycode
		if key.keycode >= KEY_SPACE and key.keycode <= KEY_ASCIITILDE and not key.ctrl_pressed:
			key.unicode = String.chr(key.keycode).to_lower().unicode_at(0) if not key.shift_pressed else key.keycode
	return out


## "jump" is enough for "act_jump", when no key and only one action is called so.
func action_for(name: String) -> String:
	if InputMap.has_action(name) or Names.event(name.trim_prefix("key:")) != null:
		return name
	var like := InputMap.get_actions().filter(func(a: StringName) -> bool: return a.ends_with("_" + name) or a.begins_with(name + "_"))
	return like[0] if like.size() == 1 else name


func unknown(name: String) -> String:
	var own := InputMap.get_actions().filter(func(a: StringName) -> bool: return not a.begins_with("ui_")).map(func(a: StringName) -> String: return a)
	var near := ""
	var most := 0.4
	for a: String in own:
		var same := 0.9 if a.contains(name) else a.similarity(name)
		if same > most:
			most = same
			near = a
	return "There is no action or key \"%s\".%s Actions of this game: %s. Keys and buttons: space, a, left, enter, shift, mouse_left, pad_a, pad_left_x+ ..." % [
		name, " Did you mean \"%s\"?" % near if near != "" else Names.like(name), ", ".join(own) if not own.is_empty() else "none"]


func press(name: String, event: InputEvent) -> void:
	held[name] = event
	_send(event, true)


func release(name: String) -> void:
	for one: String in held.keys() if name == "all" else [name]:
		if one.begins_with("stick "):
			_stick(one.get_slice(" ", 1), Vector2.ZERO)
		elif held.has(one):
			var event := held[one]
			held.erase(one)
			_send(event, false)


func _send(from: InputEvent, down: bool) -> void:
	var event := from.duplicate() as InputEvent
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		var bit := 1 << (button.button_index - 1)
		_buttons = _buttons | bit if down else _buttons & ~bit
		button.button_mask = _buttons
		button.position = _eye.to_window(mouse)
		button.global_position = button.position
	if event is InputEventJoypadMotion:
		(event as InputEventJoypadMotion).axis_value *= float(down)
	else:
		event.set("pressed", down)
	if event is InputEventWithModifiers:
		for part in HOLD:                           # shift is down while another key is pressed
			if held.values().any(func(e: InputEvent) -> bool: return e is InputEventKey and OS.get_keycode_string((e as InputEventKey).keycode).to_lower() == part):
				event.set(part + "_pressed", true)
	_go(event)


func _go(event: InputEvent) -> void:
	_out.append(event)


func _stick(side: String, to: Vector2) -> void:
	for i in 2:
		var event := InputEventJoypadMotion.new()
		event.axis = ((JOY_AXIS_LEFT_X if side == "left" else JOY_AXIS_RIGHT_X) + i) as JoyAxis
		event.axis_value = clampf(to[i], -1.0, 1.0)
		_go(event)
	if to == Vector2.ZERO:
		held.erase("stick " + side)
	else:
		held["stick " + side] = null


func put_mouse(at: Vector2) -> void:
	_move(at, false)
	_give()
	Input.flush_buffered_events()


## One of `left` parts of the way that is still to go.
func _glide(to: Vector2, left: int) -> void:
	_move(mouse.lerp(to, 1.0 / left), false)


func _move(to: Vector2, by: bool) -> void:
	var event := InputEventMouseMotion.new()
	var before: Vector2 = _eye.to_window(mouse)
	if by:
		event.relative = _eye.to_window(mouse + to) - before
	if not (by and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):       # a caught mouse stays where it is
		mouse = mouse + to if by else to
	event.position = _eye.to_window(mouse)
	event.global_position = event.position
	if not by:
		event.relative = event.position - before
	event.screen_relative = event.relative
	event.button_mask = _buttons as MouseButtonMask
	_warp = event.position
	_go(event)


func _touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = _eye.to_window(at)
	event.pressed = down
	if down:
		_fingers[finger] = at
	else:
		_fingers.erase(finger)
	_go(event)


func _slide(finger: int, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = _eye.to_window(to)
	event.relative = event.position - _eye.to_window(_fingers.get(finger, to))
	event.screen_relative = event.relative
	_fingers[finger] = to
	_go(event)


func _notch(name: String) -> void:
	var event := event_for(name)
	_send(event, true)
	_send(event, false)


func _type(text: String) -> void:
	for i in text.length():
		var event := InputEventKey.new()
		event.unicode = text.unicode_at(i)
		event.keycode = OS.find_keycode_from_string(text[i].to_upper())
		event.physical_keycode = event.keycode
		for down: bool in [true, false]:
			event.pressed = down
			_go(event.duplicate() as InputEvent)

@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends SceneTree
## A running game that listens to the tools (lib/live.mjs starts it; tools/game.mjs has the words for the reader).
##   godot --fixed-fps 60 --path <project> -s <this file>       with STUDIO_GAME = {port, word, scene, seed, watch} as JSON
## It is the SceneTree itself, so nothing is written into the project and no node is added to the game.
## The game WAITS here for the next order, between two steps. A step is one physics step with everything after it (_process, the picture).
## Orders and answers are JSON lines: {id, op, ...} -> {id, step, scene, news, ...}; {id, no: "why"} is a refusal.
## With `watch` it runs on in real time, and orders are taken when they come.

const Line := preload("bridge_line.gd")
const Ear := preload("bridge_ear.gd")
const Eye := preload("bridge_eye.gd")
const Hand := preload("bridge_hand.gd")
const Find := preload("bridge_find.gd")
const Code := preload("bridge_code.gd")
const Ask := preload("bridge_ask.gd")
const Ui := preload("bridge_ui.gd")
const Frame := preload("bridge_frame.gd")
const Names := preload("names.gd")
const Clock := preload("bridge_clock.gd")
const SIGN: int = 500                          # ms between two signs of life on a long walk

## A walk of some steps, and what is said at its end.
class Walk:
	var n: int                                 # steps at most
	var at: int = 0
	var stop: Callable                         # asked after each step, when there is one; true ends the walk
	var done: Callable                         # with true when it stopped early; gives what is added to the answer

	func _init(steps: int) -> void:
		n = steps

var step: int = 0                              # steps since the scene stood
var line := Line.new()
var ear := Ear.new()
var find := Find.new(self)
var eye := Eye.new(self, find)
var hand := Hand.new(eye)
var ui := Ui.new(find, eye, hand)
var clock := Clock.new(self)
var frame := Frame.new(self, find)
var code := Code.new(find, ear)
var asked := Ask.new(find, code)

var _start: Dictionary = {}
var _frames: int = 0                           # physics steps of Godot that were counted
var _ops: Dictionary[String, Callable] = {}
var _walk: Walk
var _order: Dictionary = {}
var _signed: int = 0                           # when the last sign of life went out
var _scene: String = ""                        # path of the scene in the last answer
var _why: String = ""                          # why there is no game


func _init() -> void:                          # before the autoloads, so their first errors are heard too
	OS.add_logger(ear)
	var start: Variant = JSON.parse_string(OS.get_environment("STUDIO_GAME"))
	OS.unset_environment("STUDIO_GAME")        # not for programs that the game starts
	if start is Dictionary:
		_start = start
	if _start.is_empty() or not line.open(int(_start.port), str(_start.word)):
		printerr("bridge.gd is started by the tool `game`, not by hand.")
		_why = "no line"
		return
	seed(int(_start.seed))
	_ops = {"step": _do_step, "state": _do_state, "errors": _do_errors, "until": _do_until, "strip": _do_strip, "scene": _do_scene, "click": _do_click, "perf": _do_perf,
		"ui": ui.ui, "shot": eye.shot}
	_ops.merge(asked.ops())
	_ops.merge(frame.ops())


func _initialize() -> void:
	if _why != "":
		return quit(1)
	if DisplayServer.get_name() == "headless" and not _start.watch:       # there a window is 64 x 64 at first
		var size := Vector2i(int(_start.size[0]), int(_start.size[1]))
		root.tree_entered.connect(func() -> void: root.size = size, CONNECT_ONE_SHOT)
	if not _start.watch:                       # nothing real may play along or slow it down
		OS.low_processor_usage_mode = false
		root.unfocusable = true
		root.mouse_passthrough = true
	var path: String = _start.scene
	var packed := load(path) as PackedScene
	var made := packed.instantiate() if packed != null else null
	if made == null:
		_why = "%s is no scene that Godot can load." % path
		return _say({"id": 0, "no": _why})
	clock.watch(_start.draw == "all" or _start.watch)
	root.add_child(made)                       # as Godot itself does at a start: in the tree before the first step
	current_scene = made


func _physics_process(_delta: float) -> bool:
	if _why != "" or clock == null:            # null: a file of the bridge itself is broken
		return true
	clock.mark(0)
	return false


## The end of a step is the end of everything in it, but this script hears only its beginnings. So a timer without time, which runs out
## after all nodes had their _process, puts _end() behind the last deferred calls. There Godot is in no step at all, and an input that
## is given there arrives like one from the window: is_action_just_pressed() is true in the next step, in _physics_process and in _process.
func _process(_delta: float) -> bool:
	clock.mark(1)
	create_timer(0.0, true, false, true).timeout.connect(func() -> void: _end.call_deferred())
	return false


func _end() -> void:
	clock.mark(2)
	var passed := Engine.get_physics_frames() - _frames      # 1; in real time a picture can have none or several
	_frames += passed
	step += passed
	if _why == "" and _scene == "":            # the first step of all is over, so there is something to see: the game says that it stands
		_say({"id": 0})
	elif _walk != null and passed > 0:
		_walked(passed)
	while _walk == null and _why == "":
		_order = line.next(not _start.watch)
		if line.closed or _order.get("op") == "stop":
			_why = "stopped"
			return quit()
		if _order.is_empty():
			break                              # watching: the game goes on
		line.halt = false
		var answer: Variant = _ops[_order.op].call(_order) if _ops.has(_order.op) else {"no": "The game does not know %s." % _order.op}
		if _walk == null:
			_say(answer if answer is Dictionary else _broken())
	ear.step = step + 1
	hand.feed(step)
	clock.before(_walk.n - _walk.at if _walk != null and _walk.stop.is_null() else 0)


## One step is over. At the end of the walk the answer goes out, and the next order is waited for.
func _walked(passed: int) -> void:
	_walk.at += passed
	var early: bool = _walk.stop.is_valid() and _walk.stop.call()
	if early or _walk.at >= _walk.n or line.halt:
		var done := _walk
		_walk = null
		var answer: Variant = done.done.call(early)
		_say(answer.merged({"walked": done.at}) if answer is Dictionary else _broken())
	elif line.closed:
		quit()
	elif Time.get_ticks_msec() - _signed > SIGN:
		_signed = Time.get_ticks_msec()
		line.say({"id": _order.id, "step": step, "at": _walk.at, "of": _walk.n})


## Our own code stopped in the middle. The one who waits must hear it all the same.
func _broken() -> Dictionary:
	return {"no": "The tool itself broke, this is not your mistake: %s" % ", ".join(ear.news().errors.map(func(e: Dictionary) -> String: return "%s:%d %s" % [e.file, e.line, e.text]))}


func _finalize() -> void:
	line.leave({"bye": step})
	OS.remove_logger(ear)


## Every answer ends with the same facts: where the game is, and what went wrong since the last one.
func _say(answer: Dictionary) -> void:
	var now := where()
	ear.step = step
	var out := {"id": _order.get("id", 0), "step": step, "scene": now, "paused": paused, "held": hand.said(step), "news": ear.news()}
	if _scene != "" and _scene != now:
		out.scene_was = _scene
	if _order.get("mark", false):
		out.mark = places()
	_scene = now
	_order = {"id": -1}
	_signed = Time.get_ticks_msec()
	line.say(out.merged(answer, true))


## The scene in words; one made by code has no file.
func where() -> String:
	if current_scene == null:
		return "no scene"
	return current_scene.scene_file_path if current_scene.scene_file_path != "" else "%s (made by code)" % current_scene.name


## Starts a walk with the moves of the order; its answer is given when it is over. A refusal, or {}.
## One number for where everything is, to the last digit. The same number twice: nothing went another way.
## Players of sound are left out: they end by the clock on the wall.
func places() -> int:
	var all: Array = []
	for node: Node in find.all():
		if (node is Node2D or node is Node3D) and not (node is AudioStreamPlayer2D or node is AudioStreamPlayer3D):
			all.append(node.get("global_transform"))
	return hash(var_to_str(all))


func walk(order: Dictionary, done: Callable = func(_early: bool) -> Dictionary: return {}) -> Dictionary:
	var why := hand.plan(order.get("do", []), step)
	if why != "":
		return {"no": why}
	_walk = Walk.new(int(order.n))
	_walk.done = done
	return {}


func _do_step(order: Dictionary) -> Dictionary:
	return walk(order, _shown.bind(order).unbind(1))


## The values that the reader wants to see after a walk.
func _shown(order: Dictionary) -> Dictionary:
	var out: PackedStringArray = [hand.note] if hand.note != "" else []
	hand.note = ""
	for words: String in order.get("show", []):
		var one: Dictionary = asked.value(words)
		out.append("%s = %s" % [words, one.get("text", "? " + str(one.get("no")))])
	return {"text": "\n".join(out)}


func _do_until(order: Dictionary) -> Dictionary:
	var made := code.make(order.code)
	if made == null:
		return {"no": code.why}
	var ask := func() -> bool: return true if made.call("run") or ear.yours > 0 else false
	ear.yours = 0
	var end := func(early: bool) -> Dictionary: return _shown(order).merged({"true": early and ear.yours == 0})
	var stale: bool = ask.call()                 # true already: with moves it must become true anew, on_floor after a jump
	if stale and (order.get("do", []).is_empty() or ear.yours > 0):
		return end.call(true).merged({"walked": 0})
	var last: int = order.get("do", []).reduce(func(most: int, m: Dictionary) -> int: return maxi(most, int(m.at)), 0)
	var state := {"stale": stale}
	var no := walk(order, func(early: bool) -> Dictionary: return end.call(early).merged({"stale": state.stale}))
	if no.is_empty():
		_walk.stop = func() -> bool:
			var yes: bool = ask.call()
			state.stale = state.stale and yes
			return yes and (not state.stale or ear.yours > 0 or _walk.at >= last + 10)
	return no


## Pictures across a time: one now, then one every so many steps.
func _do_strip(order: Dictionary) -> Dictionary:
	var images: Array[Image] = []
	var steps: Array[int] = []
	var take := func() -> Dictionary:
		var got := eye.look(order.get("around", null))
		if got.has("image"):
			images.append(got.image)
			steps.append(step)
		return got
	var first: Dictionary = take.call()
	if first.has("no"):
		return first
	order.n = (int(order.count) - 1) * int(order.every)
	var no := walk(order, func(_early: bool) -> Dictionary:
		var all := Eye.sheet(images, steps)
		var wrong := all.save_png(order.to)
		return {"no": "Can not write %s: %s." % [order.to, error_string(wrong)]} if wrong != OK else _shown(order).merged({"size": [all.get_width(), all.get_height()], "taken": steps}))
	if no.is_empty():
		_walk.stop = func() -> bool:
			if _walk.at % int(order.every) == 0:
				take.call()                       # out of the picture for a moment: that one is left out
			return false
	return no


func _do_scene(order: Dictionary) -> Dictionary:
	var before := current_scene.get_instance_id() if current_scene != null else 0       # not the node: it is gone when we look again
	var code_ := change_scene_to_file(order.scene)
	if code_ != OK:
		return {"no": "%s could not be opened: %s." % [order.scene, error_string(code_)]}
	var no := walk({"n": 60})
	var stood := [false]                       # it is there: one step more, then it is drawn too
	_walk.stop = func() -> bool:
		var old: bool = stood[0]
		stood[0] = current_scene != null and current_scene.get_instance_id() != before
		return old
	return no


func _do_click(order: Dictionary) -> Dictionary:
	var aimed: Dictionary = ui.aim(order.text)
	if aimed.has("no"):
		return aimed
	var at: Vector2 = aimed.at
	return walk({"n": 3, "do": [{"do": "click", "x": at.x, "y": at.y, "what": "mouse_left", "at": 0, "len": 0}]},
		func(_early: bool) -> Dictionary: return {"text": ("%s\n%s" % [aimed.text, _shown(order).text]).strip_edges()})


func _do_perf(order: Dictionary) -> Dictionary:
	clock.start()
	return walk(order, func(_early: bool) -> Dictionary: return clock.facts())


func _do_errors(_order_: Dictionary) -> Dictionary:
	return ear.take()


func _do_state(_order_: Dictionary) -> Dictionary:
	var keys: PackedStringArray = []
	for action in InputMap.get_actions():
		if not action.begins_with("ui_"):
			keys.append("%s (%s)" % [action, ", ".join(InputMap.action_get_events(action).map(func(e: InputEvent) -> String: return Names.name_of(e)))])
	var groups := {}
	for node: Node in find.all():
		for group in node.get_groups():
			if not group.begins_with("_"):
				groups[group] = groups.get(group, 0) + 1
	var out: PackedStringArray = [
		"Picture %d x %d, the mouse at %d %d%s" % [eye.size().x, eye.size().y, hand.mouse.x, hand.mouse.y, ", caught" if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else ""],
		"Actions: %s" % (", ".join(keys) if not keys.is_empty() else "none"),
		"%d nodes; groups: %s" % [get_node_count(), ", ".join(groups.keys().map(func(g: StringName) -> String: return "%s %d" % [g, groups[g]])) if not groups.is_empty() else "none"],
		"Beside the scene: %s" % ", ".join(root.get_children().filter(func(n: Node) -> bool: return n != current_scene).map(func(n: Node) -> String: return n.name)),
	]
	if Engine.time_scale != 1.0:
		out.append("Time runs %s times as fast." % Engine.time_scale)
	for text in ear.last_prints(5):
		out.append("> " + text)
	return {"text": "\n".join(out)}

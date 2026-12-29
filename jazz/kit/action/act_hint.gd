class_name ActHint
extends Node2D
## Shows a button as a picture over somebody's head, until it is done: what to press is never told in words.
##   ActHint.over(hero, ["act_up", "act_attack"], func() -> bool: return clock.hours > 7)            these together, now
##   ActHint.over(hero, ["act_right"], func() -> bool: return hero.walked > 60.0, 90)                 only for one who did not do it within 90 steps
## Keys for a keyboard (the first key of the action), cross and round buttons for a controller and for thumbs: what was touched last.

const WAYS: Dictionary = {"act_left": Vector2.LEFT, "act_right": Vector2.RIGHT, "act_up": Vector2.UP, "act_down": Vector2.DOWN}
const ROUND: Dictionary = {JOY_BUTTON_A: Vector2.DOWN, JOY_BUTTON_B: Vector2.RIGHT, JOY_BUTTON_X: Vector2.LEFT, JOY_BUTTON_Y: Vector2.UP}
const WIDE: int = 20                   # px from picture to picture
const BEAT: int = 30                   # steps from press to press
const DARK := Color("#0a0818")
const FACE := Color("#35797e")
const LIT := Color("#fbe6b4")

static var pad: bool = false           # a controller, or thumbs, was used last

var actions: Array = []
var _who: ActBody
var _done: Callable
var _wait: int = 0
var _t: int = 0


static func over(who: ActBody, what: Array, done: Callable, wait: int = 0) -> ActHint:
	var h := ActHint.new()
	h.actions = what
	h._who = who
	h._done = done
	h._wait = wait
	h.visible = false
	who.get_parent().add_child(h)
	return h


func _init() -> void:
	z_index = 70
	process_physics_priority = 96


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		pad = false
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_who) or _done.call():
		return queue_free()
	_t += 1
	visible = _t > _wait
	position = (_who.drawn_at() + Vector2(0, -_who.height() - 26)).round()
	queue_redraw()


func _draw() -> void:
	var down := int(_t % BEAT < 9)
	for i in actions.size():
		var at := Vector2(roundi((i - (actions.size() - 1) * 0.5) * WIDE), 0)
		if not pad:
			_key(at + Vector2(0, down * 2), actions[i], down)
		elif WAYS.has(actions[i]):
			_cross(at, WAYS[actions[i]], down)
		else:
			_buttons(at, ROUND.get(ActInput.ACTIONS[actions[i]][2], Vector2.DOWN), down)


func _key(at: Vector2, action: String, down: int) -> void:
	draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 20 - down * 2)), DARK)
	draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 18 - down * 2)), FACE.darkened(0.45))
	draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 14)), LIT if down else FACE)
	var ink := DARK if down else LIT
	if WAYS.has(action):
		return _arrow(at - Vector2(0, 1), WAYS[action], ink)
	var word := OS.get_keycode_string(ActInput.ACTIONS[action][1][0]).left(1)
	draw_set_transform(at - Vector2(3, 6), 0.0, Vector2(2, 2))
	ActText.write(self, Vector2.ZERO, word, ink, false, false)
	draw_set_transform(Vector2.ZERO)


func _arrow(at: Vector2, way: Vector2, colour: Color) -> void:
	for i in 5:
		var half := i if i < 4 else 1
		draw_rect(Rect2(at + way * (3 - i) - way.orthogonal().abs() * half - Vector2(0.5, 0.5), Vector2.ONE + way.orthogonal().abs() * half * 2.0), colour)


func _cross(at: Vector2, way: Vector2, down: int) -> void:
	for big: int in [1, 0]:
		draw_rect(Rect2(at - Vector2(3 + big, 9 + big), Vector2(6 + big * 2, 18 + big * 2)), DARK if big else FACE)
		draw_rect(Rect2(at - Vector2(9 + big, 3 + big), Vector2(18 + big * 2, 6 + big * 2)), DARK if big else FACE)
	if down:
		draw_rect(Rect2(at + way * 6.0 - Vector2(3, 3), Vector2(6, 6)), LIT)


func _buttons(at: Vector2, which: Vector2, down: int) -> void:
	for way: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		draw_circle(at + way * 6.0, 4.6, DARK)
		draw_circle(at + way * 6.0, 3.6, FACE if way != which else (LIT if down else LIT.darkened(0.3)))

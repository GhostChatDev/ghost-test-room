class_name TchPad
extends CanvasLayer
## Buttons on a touch screen that act as controller 1, so every game can be played with thumbs without knowing about them.
##   TchPad.begin({"play": {...}, "menu": {...}})     the layouts of a game (see TchLayout); seen from the first touch on, a key hides them
##   TchPad.use("menu")                               another layout; one that does not exist ("off") shows nothing
##   TchPad.finish()                                  away with it
## A tap is held for HOLD steps, so a game that only looks 60 times a second never misses it. A thumb may slide from button to button.

const HOLD: int = 3                      # steps a press lasts at least
const SWIPE: int = 77                    # device number of mouse moves made by a finger that looks around
const LOOK: float = 1.6                  # px of mouse for one point of finger
const TURN: String = "Turn the phone for a bigger picture"
const TURN_STEPS: int = 420              # how long "turn the phone" is shown
const INK := Color("#f6f0ff")
const LIT := Color("#ffc65c")

static var fingers: bool = false         ## the player uses the screen with fingers
static var _one: TchPad
static var _asked: String = "play"

var layouts: Dictionary = {}
var layout: Dictionary = {}
var spots: Dictionary = {"pad": {}, "buttons": []}
var point: float = 1.0
var _held: Dictionary = {}               # finger -> {"kind": "pad" | "button" | "look", "code", "at"}
var _down: Dictionary = {}               # code -> {"want": bool, "age": int, "again": bool}
var _stick: Vector2 = Vector2.ZERO
var _thumb: Vector2 = Vector2.ZERO       # for the picture
var _middle: Vector2 = Vector2.ZERO      # of the cross, under this thumb
var _mouse_mine: bool = false
var _clock: int = 0
var _face: Control
var _font: FontVariation


static func begin(p_layouts: Dictionary) -> void:
	finish()
	_asked = "play"
	if p_layouts.is_empty():
		return
	fingers = fingers or on_a_phone()
	_one = TchPad.new()
	_one.name = "TchPad"
	_one.layouts = p_layouts
	var root := (Engine.get_main_loop() as SceneTree).root
	if root.is_node_ready():
		root.add_child(_one)
	else:                                    # asked for by the first scene while it is still coming in
		root.add_child.call_deferred(_one)


## Is a finger the main pointer here? Known before the first touch.
static func on_a_phone() -> bool:
	if OS.has_feature("web"):
		# no JavaScriptBridge.eval: a page with a strict policy forbids it
		return bool(JavaScriptBridge.get_interface("window").matchMedia("(pointer: coarse)").matches)
	return OS.has_feature("mobile")


static func finish() -> void:
	if is_instance_valid(_one):
		_one.let_go()
		_one.queue_free()
	_one = null


static func use(which: String) -> void:
	if which == _asked:
		return
	_asked = which
	if is_instance_valid(_one):
		_one._arrange()


## Is the pad in the player's hands now? Then a game must not catch the mouse.
static func on() -> bool:
	return fingers and is_instance_valid(_one)


## The word on the thumb button that acts as this button of a controller: hints say what the player sees. "" if there is none.
static func word_of(button: int, which: String = "play") -> String:
	if is_instance_valid(_one):
		for b: Array in _one.layouts.get(which, {}).get("buttons", []):
			if TchLayout.CODES[b[0]] == button:
				return b[1]
	return ""


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_font = FontVariation.new()
	_font.base_font = ThemeDB.fallback_font
	_font.variation_embolden = 0.8
	_face = Control.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.draw.connect(_draw_face)
	add_child(_face)
	get_viewport().size_changed.connect(_arrange)
	_arrange()


func _exit_tree() -> void:
	let_go()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		let_go()


## How many units of the picture make one point: a px of a web page, about the same size to a finger on every phone.
## In a very small window the buttons shrink with it.
static func point_of(view: Vector2, window: Vector2, density: float) -> float:
	return minf(view.x / maxf(window.x / maxf(density, 1.0), 1.0), minf(view.x / 360.0, view.y / 300.0))


func _arrange() -> void:
	if not is_inside_tree():
		return
	let_go()
	var view := get_viewport().get_visible_rect().size
	point = point_of(view, Vector2(get_window().size), DisplayServer.screen_get_scale())
	layout = layouts.get(_asked, {})
	spots = TchLayout.place(layout, view, point) if not layout.is_empty() else {"pad": {}, "buttons": []}
	if not spots.pad.is_empty():
		_middle = spots.pad.at
	visible = fingers
	_face.queue_redraw()


## Lets go of everything at once: another layout, another window, the game is left.
func let_go() -> void:
	_held.clear()
	_push(Vector2.ZERO)
	for code: int in _down:
		send(code, false)
	_down.clear()


# ---------------------------------------------------------------- fingers

func _input(event: InputEvent) -> void:
	if event is InputEventKey and fingers and event.pressed:
		fingers = false
		_arrange()
	elif event is InputEventScreenTouch:
		if not fingers:                      # the first touch only shows the buttons
			fingers = true
			_arrange()
			return
		if event.pressed:
			_touch(event.index, event.position)
		else:
			_lift(event.index)
		if _held.has(event.index):
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _held.has(event.index):
		_slide(event.index, event.position, event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION and visible and not layout.is_empty():
		_mouse_of_finger(event)


## The engine makes a mouse click of the first finger. On our buttons it must not reach the game; beside them it is a tap on a menu.
func _mouse_of_finger(event: InputEventMouse) -> void:
	if event is InputEventMouseButton and event.pressed:
		_mouse_mine = layout.get("look", false) or not what_is_at(event.position).is_empty()
	if _mouse_mine:
		get_viewport().set_input_as_handled()
	elif layout.get("tap", false):         # games that read the mouse as an action do not know the made-up mouse: tell them again
		get_viewport().set_input_as_handled()
		var real := event.xformed_by(get_viewport().get_final_transform())
		real.global_position = real.position                       # xformed_by leaves that one as it was: a stretched picture had the mouse elsewhere
		real.device = InputEventMouseButton.new().device          # what a real mouse has
		Input.parse_input_event(real)
	if event is InputEventMouseButton and not event.pressed:
		_mouse_mine = false


func what_is_at(at: Vector2) -> Dictionary:
	var best := {}
	var near := 1.3
	for b: Dictionary in spots.buttons:
		var far: float = at.distance_to(b.at) / b.r
		if far < near:
			near = far
			best = {"kind": "button", "code": b.code}
	if best.is_empty() and not spots.pad.is_empty() and at.distance_to(spots.pad.at) < TchLayout.REACH * TchLayout.BIG * point:
		return {"kind": "pad"}
	return best


func _touch(finger: int, at: Vector2) -> void:
	var what := what_is_at(at)
	if what.is_empty():
		if layout.get("look", false):
			_held[finger] = {"kind": "look"}
		return
	if what.kind == "pad":
		for f: int in _held:
			if _held[f].kind == "pad":
				return
		_middle = spots.pad.at + (at - spots.pad.at).limit_length(maxf(at.distance_to(spots.pad.at) - spots.pad.r * 0.9, 0.0))
		_held[finger] = what
		_steer(at)
	else:
		_held[finger] = what
		_want(what.code, true)


func _slide(finger: int, at: Vector2, by: Vector2) -> void:
	var h: Dictionary = _held[finger]
	match h.kind:
		"pad": _steer(at)
		"look":
			var m := InputEventMouseMotion.new()
			m.device = SWIPE
			m.relative = by / point * LOOK * get_viewport().get_final_transform().get_scale()
			Input.parse_input_event(m)
		"button":
			var what := what_is_at(at)
			var code: int = what.get("code", -1)
			if code != h.code:
				_want(h.code, false)
				h.code = code
				_want(code, true)


func _lift(finger: int) -> void:
	var h: Dictionary = _held.get(finger, {})
	if h.is_empty():
		return
	_held.erase(finger)
	if h.kind == "pad":
		_push(Vector2.ZERO)
		_middle = spots.pad.at
	elif h.kind == "button":
		_want(h.code, false)
	get_viewport().set_input_as_handled()


## The middle of the cross follows a thumb that goes too far: turning round is always one short move.
func _steer(at: Vector2) -> void:
	var r: float = spots.pad.r
	if at.distance_to(_middle) > r * 1.15:
		_middle = at + (_middle - at).limit_length(r * 1.15)
	_push((at - _middle) / r)


func _push(to: Vector2) -> void:
	_thumb = to.limit_length()
	var how: String = layout.get("move", "")
	if how == "stick":
		var now := to.limit_length() if to.length() > 0.15 else Vector2.ZERO
		if now != _stick:
			_stick = now
			send(TchLayout.AXIS + JOY_AXIS_LEFT_X, now.x != 0.0, now.x)
			send(TchLayout.AXIS + JOY_AXIS_LEFT_Y, now.y != 0.0, now.y)
	elif how != "":
		var ways := TchLayout.ways(to, 1.0, how == "cross4")
		for way: String in WAYS:
			_want(WAYS[way], way in ways)


const WAYS: Dictionary = {"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT}


# ---------------------------------------------------------------- buttons

func _want(code: int, now: bool) -> void:
	if code < 0:
		return
	if not _down.has(code):
		if now:
			_down[code] = {"want": true, "age": 0, "again": false}
			send(code, true)
	elif now and not _down[code].want:       # a second tap before the first is let go
		_down[code].again = true
	elif not now:
		_down[code].want = false


func _physics_process(_delta: float) -> void:
	_clock += 1
	for code: int in _down.keys():
		var d: Dictionary = _down[code]
		d.age += 1
		if not d.want and d.age >= HOLD:
			send(code, false)
			_down.erase(code)
			if d.again:
				var still := _held.values().any(func(h: Dictionary) -> bool: return h.get("code", -1) == code)
				_down[code] = {"want": still, "age": -2, "again": false, "late": true}
		elif d.get("late", false):           # one step up between two taps, or the game sees one long press
			d.erase("late")
			send(code, true)
	if visible:
		_face.queue_redraw()


## One button or axis of controller 1.
static func send(code: int, pressed: bool, value: float = 1.0) -> void:
	if code >= TchLayout.AXIS:
		var m := InputEventJoypadMotion.new()
		m.axis = (code - TchLayout.AXIS) as JoyAxis
		m.axis_value = value if pressed else 0.0
		Input.parse_input_event(m)
		return
	var b := InputEventJoypadButton.new()
	b.button_index = code as JoyButton
	b.pressed = pressed
	b.pressure = float(pressed)
	Input.parse_input_event(b)


# ---------------------------------------------------------------- picture

func _draw_face() -> void:
	if not spots.pad.is_empty():
		_draw_pad()
	for b: Dictionary in spots.buttons:
		var lit: bool = _down.has(b.code)
		var r: float = b.r * (0.94 if lit else 1.0)
		_face.draw_circle(b.at, r, Color(LIT, 0.62) if lit else Color(0.07, 0.05, 0.12, 0.42), true, -1.0, true)
		_face.draw_circle(b.at, r, Color(INK, 0.9 if lit else 0.5), false, 1.6 * point, true)
		if b.name == "START":
			for x: float in [-0.28, 0.10]:
				_face.draw_rect(Rect2(b.at + Vector2(x, -0.36) * r, Vector2(0.18, 0.72) * r), Color(INK, 0.85))
			continue
		if b.word == "" and b.name in ["UP", "DOWN"]:
			_arrow(b.at, Vector2.UP if b.name == "UP" else Vector2.DOWN, b.r * 0.8, Color(INK, 0.95))
			continue
		var word: String = b.word if b.word != "" else b.name
		_write(word, b.at + Vector2(0, 0.02 * r), r * 0.62, 0.95, r * 1.6)
		if b.word != "":
			_write(b.name, b.at + Vector2(0, 0.58 * r), r * 0.32, 0.6)
	var view := _face.size
	if view.y > view.x and _clock < TURN_STEPS:
		var seen := clampf((TURN_STEPS - _clock) / 40.0, 0.0, 0.95)
		var at := Vector2(view.x * 0.5, view.y * 0.24)                    # below hearts and coins, which stand along the top
		_plate(TURN, at, 15.0 * point, seen)
		_write(TURN, at, 15.0 * point, seen)


func _draw_pad() -> void:
	var r: float = spots.pad.r
	_face.draw_circle(_middle, r, Color(0.07, 0.05, 0.12, 0.34), true, -1.0, true)
	_face.draw_circle(_middle, r, Color(INK, 0.4), false, 1.6 * point, true)
	if layout.get("move", "") != "stick":
		for way: String in WAYS:
			var d: Vector2 = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}[way]
			_arrow(_middle + d * r * 0.68, d, r * 0.36, Color(LIT, 0.95) if _down.has(WAYS[way]) else Color(INK, 0.55))
	_face.draw_circle(_middle + _thumb * r * 0.45, r * 0.34, Color(INK, 0.55 if _thumb != Vector2.ZERO else 0.22), true, -1.0, true)


func _arrow(at: Vector2, way: Vector2, r: float, color: Color) -> void:
	var side := way.orthogonal() * 0.72
	_face.draw_colored_polygon([at + way * r * 0.5, at + (side - way * 0.3) * r, at - (side + way * 0.3) * r], color)


## A dark plate behind words that stand over the game, whatever is painted there.
func _plate(text: String, middle: Vector2, tall: float, alpha: float) -> void:
	var size := Vector2(_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(int(tall), 6)).x + tall * 2.0, tall * 2.4)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.07, 0.05, 0.12, alpha * 0.85)
	plate.set_corner_radius_all(int(size.y * 0.5))
	_face.draw_style_box(plate, Rect2(middle - size * 0.5, size))


func _write(text: String, middle: Vector2, tall: float, alpha: float, most: float = INF) -> void:
	var px := maxi(int(tall * minf(1.0, most / _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(int(tall), 6)).x)), 6)
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := middle + Vector2(-wide * 0.5, px * 0.36)
	_face.draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(int(px * 0.22), 2), Color(0.05, 0.03, 0.1, alpha * 0.7))
	_face.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(INK, alpha))

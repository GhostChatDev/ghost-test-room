class_name ActBody
extends CharacterBody2D
## Base of everything that moves: `position` is the middle of the feet and always a whole pixel; the rest of a pixel waits in `rest`.
## It moves one axis at a time against ActWorld, so it can not pass a wall at any speed.
## It is still a CharacterBody2D with a collision shape: Area2D zones of a game notice it.
## Picture: give `painter` (called inside _draw) or set_skin(node); both read state().

signal squashed                  # a moving block pressed it against a wall
## What happens to it, told once, in the very step in which it happens, never while the time stands still. Dust, sound and light only
## listen:  hero.moved.connect(func(what: String, how: Dictionary) -> void: ...)     All words and what is in `how`: chapter 36, section 9.
signal moved(what: String, how: Dictionary)

const LAYER_ACTOR: int = 2       # physics layer value of actors, for Area2D zones
const LANDING: Array[float] = [0.4, 1.0, 2.5, 5.0]   # body heights fallen from the highest point, for a landing of weight 1, 2, 3, 4

var vel: Vector2 = Vector2.ZERO  # px per step
var rest: Vector2 = Vector2.ZERO # part of a pixel not walked yet
var size: Vector2i = Vector2i(12, 24): set = _set_size
var facing: int = 1              # 1 right, -1 left
var on_floor: bool = false
var wall: int = 0                # side of the wall that stopped the last move: -1, 0, 1
var head_hit: bool = false
var drop: int = 0                # steps in which one-way platforms do not hold
var corner: int = 0              # px of help at corners
var ghost: bool = false          # flies through walls
var stands_on: String = "stone"  # what the ground is made of, for dust and sound: the game says it
var painter: Callable = Callable()  # func(body: ActBody, state: Dictionary) -> void, draws with body.draw_*
var skin: Node = null
var has_clip: Callable = Callable()   # func(clip: String) -> bool: does the picture know it? See wears()
var strides: Dictionary = {}     # clip -> px the feet of the picture go in one round of a walk or run
var made_for: Dictionary = {}    # clip -> {phase: steps it was drawn for}
var _shape: CollisionShape2D = null
var _worn: Object = null         # holds the sheet, or it could be gone while he still asks it
var _aloft: bool = false         # was in the air at the end of the last move
var _left: float = 0.0           # y at which it left the ground
var _top: float = 0.0            # y of the highest point since then


func _init() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = LAYER_ACTOR
	collision_mask = 0
	_shape = CollisionShape2D.new()
	_shape.shape = RectangleShape2D.new()
	add_child(_shape)
	_set_size(size)


func _enter_tree() -> void:
	ActWorld.actors.append(self)


func _exit_tree() -> void:
	ActWorld.actors.erase(self)


func _set_size(s: Vector2i) -> void:
	size = s
	if _shape != null:
		(_shape.shape as RectangleShape2D).size = Vector2(s)
		_shape.position = Vector2(0.0, -s.y * 0.5)


func box() -> Rect2i:
	return Rect2i(int(position.x) - size.x / 2, int(position.y) - size.y, size.x, size.y)


func middle() -> Vector2:
	return position - Vector2(0.0, size.y / 2)


## Puts the feet on a place at once.
func place(at: Vector2) -> void:
	position = at.round()
	rest = Vector2.ZERO
	on_floor = _floor_below()
	_aloft = false


func tell(what: String, how: Dictionary = {}) -> void:
	how["ground"] = stands_on
	moved.emit(what, how)


## One step of movement by v px. Sets on_floor, wall, head_hit and stops the speed that ran into something.
func move(v: Vector2) -> void:
	wall = 0
	head_hit = false
	rest += v
	var whole := Vector2i(roundi(rest.x), roundi(rest.y))
	rest -= Vector2(whole)
	if ghost:
		position += Vector2(whole)
		on_floor = false
		return
	var from := position.y
	_move_x(whole.x)
	_move_y(whole.y)
	on_floor = vel.y >= 0.0 and _floor_below()
	velocity = vel * 60.0
	if not on_floor:
		if not _aloft:
			_left = from
			_top = from
		_top = minf(_top, position.y)
	elif _aloft:
		_came_down(v.y, _landing())
	_aloft = not on_floor


## How heavy the landing is, 1 to 4 by LANDING, or 0: a step down a curb, nobody would call that a landing. After a jump it is at least 1.
func _landing() -> int:
	var fallen := (position.y - _top) / height()
	var w := LANDING.filter(func(least: float) -> bool: return fallen >= least).size()
	return maxi(w, int(_top < _left))


func _came_down(speed: float, weight: int) -> void:
	if weight > 0:
		tell("land", {"speed": speed, "weight": weight})


## px it is tall when it stands: the measure for how deep a fall is.
func height() -> float:
	return size.y


func _move_x(n: int) -> void:
	var dir := signi(n)
	if n == 0:
		return
	var b := box()
	if not ActWorld.solid(Rect2i(b.position.x + mini(n, 0), b.position.y, b.size.x + absi(n), b.size.y)):
		position.x += n
		return
	for i in absi(n):
		b.position.x += dir
		if ActWorld.solid(b):
			var lift := _step_up(b)
			if lift == 0:
				wall = dir
				rest.x = 0.0
				vel.x = 0.0
				return
			b.position.y -= lift
			position.y -= lift
		position.x += dir


## In the air, a foot that catches a corner by a few pixels is lifted over it.
func _step_up(b: Rect2i) -> int:
	if on_floor or vel.y < 0.0:
		return 0
	for i in range(1, corner + 1):
		if not ActWorld.solid(Rect2i(b.position - Vector2i(0, i), b.size)):
			return i
	return 0


func _move_y(n: int) -> void:
	var dir := signi(n)
	for i in absi(n):
		if dir > 0 and _floor_below():
			_stop_y()
			return
		var b := box()
		b.position.y += dir
		if dir < 0 and ActWorld.solid(b):
			var side := _slip(b)
			if side == 0:
				head_hit = true
				_stop_y()
				return
			position.x += side
		position.y += dir


func _stop_y() -> void:
	rest.y = 0.0
	vel.y = 0.0


## A head that meets a corner by a few pixels slides around it. Returns the px to move aside, 0 when there is no way.
func _slip(b: Rect2i) -> int:
	for i in range(1, corner + 1):
		for side: int in [1, -1]:
			if not ActWorld.solid(Rect2i(b.position + Vector2i(i * side, 0), b.size)) \
					and not ActWorld.solid(Rect2i(b.position + Vector2i(i * side, 1), b.size)):
				return i * side
	return 0


func _floor_below() -> bool:
	var b := box()
	if ActWorld.solid(Rect2i(b.position.x, b.end.y, b.size.x, 1)):
		return true
	return drop <= 0 and ActWorld.one_way(b.end.y, b.position.x, b.end.x)


## Is there a wall within `reach` px on that side?
func wall_near(side: int, reach: int = 1) -> bool:
	var b := box()
	return ActWorld.solid(Rect2i(b.end.x if side > 0 else b.position.x - reach, b.position.y, reach, b.size.y))


## Would the feet still have ground after walking `ahead` px?
func ground_ahead(side: int, ahead: int = 4) -> bool:
	var b := box()
	var x := b.end.x + ahead - 1 if side > 0 else b.position.x - ahead
	return ActWorld.solid(Rect2i(x, b.end.y, 1, 2)) or ActWorld.one_way(b.end.y, x, x + 1)


## A moving block carries or pushes it. True when it could move all the way.
func pushed(by: Vector2i) -> bool:
	for axis in 2:
		for i in absi(by[axis]):
			var d := Vector2i.ZERO
			d[axis] = signi(by[axis])
			var b := box()
			b.position += d
			if ActWorld.solid(b):
				return false
			position += Vector2(d)
	return true


## What the picture shows: clip and phase by the names of the contract, t 0..1, facing 1 or -1.
func state() -> Dictionary:
	return {"clip": "idle", "phase": "loop", "t": 0.0, "facing": facing}


## Replaces the drawn shape. If the node has show_state(state: Dictionary), it is called every step.
func set_skin(node: Node) -> void:
	if skin != null:
		skin.queue_free()
	skin = node
	if node != null:
		add_child(node)
		wears(node)
	queue_redraw()


## Learns from the picture what it knows:  hero.wears(sheet)  with an SprSheet, once. Then state() asks for no clip that is not there, the
## legs turn as fast as the ground goes by, and he breathes as slowly as he was drawn. A skin of your own says what it can of the same:
## has_clip(clip: String) -> bool,  strides = {"run": 82.8} in px,  steps = {"idle": {"loop": 96}}
func wears(picture: Object) -> void:
	_worn = picture
	for word: String in ["has", "has_clip"]:
		if picture.has_method(word):
			has_clip = Callable(picture, word)
	if picture.get("strides") is Dictionary:
		strides = picture.get("strides")
	if picture.get("steps") is Dictionary:
		made_for = picture.get("steps")


## Has his picture this clip? One that says nothing has the old names, the placeholder doll has all.
func shows(clip: String) -> bool:
	if has_clip.is_valid():
		return has_clip.call(clip)
	return not clip in ActClips.LATER or (skin == null and not painter.is_valid())


## The clip that is shown for this name: itself, or its stand-in if the picture lacks it.
func picture_of(clip: String) -> String:
	return ActClips.known(clip, has_clip) if has_clip.is_valid() else clip


## Where a loop is, 0 to 1, after so many steps lived: as slow as it was drawn, or one round in `usual` steps.
func round_at(clip: String, step: int, usual: float) -> float:
	return fmod(step / float(made_for.get(clip, {}).get("loop", usual)), 1.0)


## Where the picture of it stands: whole pixels, or exactly where it is if the camera is smooth. The rules only know `position`.
func drawn_at() -> Vector2:
	return position + rest if is_instance_valid(ActWorld.camera) and ActWorld.camera.smooth else position


func show_picture() -> void:
	if is_instance_valid(ActWorld.camera) and ActWorld.camera.smooth:
		RenderingServer.canvas_item_set_transform(get_canvas_item(), Transform2D(rotation, scale, skew, drawn_at()))
	if skin != null and skin.has_method("show_state"):
		skin.call("show_state", state())
	queue_redraw()


func _draw() -> void:
	if painter.is_valid():
		painter.call(self, state())
	elif skin == null:
		draw_shape()


## The placeholder picture; every kind draws its own.
func draw_shape() -> void:
	draw_rect(Rect2(-size.x / 2, -size.y, size.x, size.y), Color("#8fa3bf"))


# --- his picture, for those who add to it or look at it: feel, sound, the motion viewer. The skin answers (SprSkin); a game may do it itself. ------

## The node that draws him; he himself, if he has no skin.
func look_body() -> CanvasItem:
	return _look("look_body", skin if skin is CanvasItem else self)


## The picture that lies before live cloth: near arm and weapon. Null: there is none.
func look_over() -> CanvasItem:
	return _look("look_over", null)


## The light of the blade, or null.
func look_smear() -> CanvasItem:
	return _look("look_smear", null)


## Where hand, tip, neck, head, hip ... are in the picture of this step, in world px. "feet" is always there, the others if the picture knows them.
func look_points() -> Dictionary:
	return _look("look_points", {"feet": drawn_at()})


## [where the steel begins, its tip] in the picture that state() asks for in this very step, in world px: a blow lands there (ActBox.contact).
## Empty: the picture does not know.
func blade() -> PackedVector2Array:
	var at: Dictionary = skin.call("points_of", state()) if skin != null and skin.has_method("points_of") else {}
	return PackedVector2Array([at.base, at.tip]) if at.has("base") and at.has("tip") else PackedVector2Array()


func _look(what: String, otherwise: Variant) -> Variant:
	return skin.call(what) if skin != null and skin.has_method(what) else otherwise

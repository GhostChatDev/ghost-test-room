class_name ActSolid
extends Node2D
## One solid block outside the map: a door, a crate, a moving platform. `position` is its top left corner.
##   ActSolid.make(Rect2i(100, 80, 48, 8), true).travel(Vector2i(64, 0), 120)   one-way platform that goes 64 px right in 120 steps and back

signal broken(block: ActSolid)

var size: Vector2i = Vector2i(16, 16)
var one_way: bool = false
var on: bool = true: set = _set_on     # false: a door that is open
var hp: int = 0                        # above 0: blows break it
var by: Vector2i = Vector2i.ZERO       # the way it travels, px
var steps: int = 0                     # steps for one way
var wait: int = 30                     # steps it rests at both ends
var clock: int = 0
var colour: Color = Color("#c08a52")
var _home: Vector2i
var _pressed: Array[int] = []           # ids of those it has squashed and still touches


static func make(r: Rect2i, one_way_top: bool = false) -> ActSolid:
	var s := ActSolid.new()
	s.position = r.position
	s.size = r.size
	s.one_way = one_way_top
	return s


func travel(way: Vector2i, for_steps: int, rest_steps: int = 30) -> ActSolid:
	by = way
	steps = for_steps
	wait = rest_steps
	return self


func _init() -> void:
	process_physics_priority = -20   # moves before those who stand on it


func _enter_tree() -> void:
	ActWorld.solids.append(self)
	_home = Vector2i(position)


func _exit_tree() -> void:
	ActWorld.solids.erase(self)


func _set_on(value: bool) -> void:
	on = value
	visible = value


func rect() -> Rect2i:
	return Rect2i(Vector2i(position), size)


func _physics_process(_delta: float) -> void:
	if steps <= 0 or not on or not ActStep.running():
		return
	clock += 1
	var lap := clock % (2 * (steps + wait))
	var part := clampf(float(lap) / steps, 0.0, 1.0)
	if lap >= steps + wait:
		part = 1.0 - clampf(float(lap - steps - wait) / steps, 0.0, 1.0)
	part = part * part * (3.0 - 2.0 * part)   # soft start and stop
	if not shift(_home + Vector2i((Vector2(by) * part).round()) - rect().position):
		clock -= 1                       # it waits until the way is free


## Every place it can be on its way.
func sweep() -> Rect2i:
	var r := Rect2i(_home, size)
	return r.merge(Rect2i(_home + by, size)) if steps > 0 else rect()


## Moves pixel by pixel, carries who stands on it and pushes who is in the way.
## Who can not get away is squashed (once, however long the block presses). If that does not clear the way, the block stops
## in front of them: nobody ends up inside it. False when it stopped early.
func shift(d: Vector2i) -> bool:
	for axis in 2:
		var one := Vector2i.ZERO
		one[axis] = signi(d[axis])
		for i in absi(d[axis]):
			if not _nudge(one):
				return false
	return true


func _nudge(d: Vector2i) -> bool:
	var old := rect()
	var before := {}                 # body -> where it was
	for a in ActWorld.actors:
		var b := a.box()
		if not a.ghost and a.vel.y >= 0.0 and a.drop <= 0 and b.end.y == old.position.y and b.position.x < old.end.x and b.end.x > old.position.x:
			before[a] = a.position
	position += Vector2(d)
	for a: ActBody in before:
		_push(a, d)
	if one_way:
		return true
	var now := rect()
	var stuck: Array[ActBody] = []
	var inside: Array[ActBody] = []  # were in it already: they do not hold it
	for a in ActWorld.actors:
		if a.ghost or not a.box().intersects(now):
			continue
		if not before.has(a):
			if a.box().intersects(old):
				inside.append(a)
			else:
				before[a] = a.position
				_push(a, d)
		if a.box().intersects(now):
			stuck.append(a)
	_pressed = _pressed.filter(func(id: int) -> bool: return stuck.any(func(a: ActBody) -> bool: return a.get_instance_id() == id))
	var free := true
	for a in stuck:
		if a.get_instance_id() not in _pressed:
			_pressed.append(a.get_instance_id())
			a.squashed.emit()
		if not a.box().intersects(now):
			before.erase(a)              # stands somewhere else now
		elif a not in inside:
			free = false
	if not free:
		position -= Vector2(d)
		for a: ActBody in before:
			a.position = before[a]
	return free


func _push(a: ActBody, d: Vector2i) -> void:
	on = false                       # it does not stop those it moves itself
	a.pushed(d)
	on = true


func strike(damage: int) -> void:
	hp -= damage
	if hp <= 0:
		on = false
		broken.emit(self)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, colour.darkened(0.35))
	draw_rect(Rect2(0, 0, size.x, mini(3, size.y)), colour)
	draw_rect(Rect2(0, 0, size.x, 1), colour.lightened(0.35))

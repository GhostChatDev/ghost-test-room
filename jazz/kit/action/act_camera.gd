class_name ActCamera
extends Camera2D
## It holds the hero hard and lets a small look-ahead drift, so the hero never trembles on the picture.
## Rooms: it stays inside the room of the hero and slides over to the next one. `position` is the top left corner of the picture.
## Size and smoothness come from the ActPixelView it stands in; without one set them by hand. A picture of pixels: it stands on
## whole ones. Smooth: also between two, as the actors do. All px below are those of 180 lines; a taller picture has more of them.

signal room_changed(index: int)

const SIZE: Vector2i = ActPixelView.SIZE
const LINES: float = 180.0
const FEET: int = 116              # px from the upper edge to the feet
const LOOK: int = 28               # px it looks ahead, for a hero whose ActFeel.look_ahead says nothing
const FAR_SPEED: float = 2.5       # px a step it goes there for one who says it, and a third of that back to the middle
const FAR_EASE: float = 0.12       # and how softly it sets off and stops
const LOOK_WAIT: int = 12          # steps the hero must face that way first
const ROOM_STEPS: int = 32         # steps to slide into the next room
const TALL: int = 34               # px the hero may rise before the picture follows
const RISE_SPEED: int = 4          # px a step it moves to the height of a new floor

var size: Vector2i = SIZE
var smooth: bool = false
var target: ActBody = null
var rooms: Array[Rect2i] = []      # empty: `limits` alone
var room: int = -1
var limits: Rect2i = Rect2i()      # no size: the area of all maps
var freeze_rooms: bool = true      # everyone waits while the picture slides
var lock: Rect2i = Rect2i()        # with a size: stays inside this, for a boss room
var corner: Vector2i = Vector2i.ZERO   # where it stands without the shake
var exact: Vector2 = Vector2.ZERO      # the same, between two pixels if it is smooth
var _place: Vector2                # compose(): where the corner stands for it, how much of it there is, and what comes to it in a step
var _held: float = 0.0
var _pull: float = 0.0
var _look: float = 0.0
var _drift: float = 0.0            # where _look is on its way to
var _faced: int = 0
var _last_face: int = 1
var _y: float = 0.0
var _slide: int = 0
var _from: Vector2


func _init() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	process_physics_priority = 100


func _enter_tree() -> void:
	ActWorld.camera = self
	var view_ := ActPixelView.of(self)
	if view_ != null:
		size = view_.size
		smooth = view_.smooth
	_look_through.call_deferred()


## Inside a physics step the engine forgets a new camera when the old one went in the same step: nobody looks through it
## and the picture stays at the corner of the world. So it says so itself, once the step is over.
func _look_through() -> void:
	if is_inside_tree() and enabled and ActWorld.camera == self:
		make_current()
		_show()


func _exit_tree() -> void:
	if ActWorld.camera == self:
		ActWorld.camera = null


func view() -> Rect2i:
	return Rect2i(corner, size)


## How many px of this picture are one px of a picture of 180 lines.
func unit() -> float:
	return size.y / LINES


## Follows this hero from now on, at once.
func follow(body: ActBody) -> void:
	target = body
	_look = 0.0
	_drift = 0.0
	_y = body.drawn_at().y
	_slide = 0
	room = _room_of(body)
	_stand(_wanted())
	_show()


## For a moment that everybody shall remember: in so many steps the picture glides until the world point `at` stands at `place` of it (0 to 1,
## to the right and down) and stays, until let_go(). The edges of the room hold.   camera.compose(foe.middle(), Vector2(0.64, 0.5), 12)
func compose(at: Vector2, place: Vector2, steps: int = 12) -> void:
	_place = at - place * Vector2(size)
	_pull = 1.0 / maxi(steps, 1)


func let_go(steps: int = 30) -> void:
	_pull = -1.0 / maxi(steps, 1)


func _stand(at: Vector2) -> void:
	exact = at if smooth else at.round()
	corner = Vector2i(exact.floor())


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(target):
		_show()
		return
	var into := _room_of(target)
	if into != room and into >= 0:
		room = into
		_from = exact
		_slide = ROOM_STEPS
		_y = target.drawn_at().y
		if freeze_rooms:
			ActStep.freeze(ROOM_STEPS - 2)
		room_changed.emit(room)
	_held = clampf(_held + _pull, 0.0, 1.0)
	if ActStep.running():
		_follow_step()
	var goal := _wanted()
	if _slide > 0:
		_slide -= 1
		var k := 1.0 - float(_slide) / ROOM_STEPS
		goal = _from + (goal - _from) * (k * k * (3.0 - 2.0 * k))
	_stand(goal)
	_show()


func _follow_step() -> void:
	_faced = _faced + 1 if target.facing == _last_face else 0
	_last_face = target.facing
	var feel: Variant = target.get("feel")
	if feel is ActFeel and feel.look_ahead > 0.0:
		_look_far(feel)
	elif _faced >= LOOK_WAIT:
		_look = move_toward(_look, target.facing * LOOK * unit(), unit())
	var y := target.drawn_at().y
	if target.on_floor:
		_y = move_toward(_y, y, RISE_SPEED * unit())
	else:
		_y = clampf(_y, y - 8.0 * unit(), y + TALL * unit())


## The faster he runs, the more of the way he sees. During a blow the picture stays where it is.
func _look_far(feel: ActFeel) -> void:
	if _faced >= LOOK_WAIT and target.get("st") != "attack":
		var goal := target.facing * lerpf(LOOK * unit(), feel.look_ahead * size.x, clampf(absf(target.vel.x) / feel.run_speed, 0.0, 1.0))
		var nearer := goal * _drift > 0.0 and absf(goal) < absf(_drift)
		_drift = move_toward(_drift, goal, FAR_SPEED * unit() * (0.33 if nearer else 1.0))
	_look = lerpf(_look, _drift, FAR_EASE)


func _wanted() -> Vector2:
	var at := Vector2(target.drawn_at().x + _look - size.x / 2, _y - FEET * unit())
	if _held > 0.0:                        # composed, but the hero never leaves the picture
		at = at.lerp(_place, smoothstep(0.0, 1.0, _held))
		at.x = clampf(at.x, target.drawn_at().x - size.x * 0.88, target.drawn_at().x - size.x * 0.12)
	var inside := lock if lock.has_area() else (rooms[room] if room >= 0 else _limits())
	if inside.has_area():
		at.x = clampf(at.x, inside.position.x, maxi(inside.end.x - size.x, inside.position.x))
		at.y = clampf(at.y, inside.position.y, maxi(inside.end.y - size.y, inside.position.y))
	return at


func _limits() -> Rect2i:
	if limits.has_area():
		return limits
	var all := Rect2i()
	for m in ActWorld.maps:
		all = all.merge(m.area()) if all.has_area() else m.area()
	return all


## The room with the middle of the body; the old one while it is between rooms.
func _room_of(body: ActBody) -> int:
	var at := Vector2i(body.middle())
	if room >= 0 and room < rooms.size() and rooms[room].has_point(at):
		return room
	for i in rooms.size():
		if rooms[i].has_point(at):
			return i
	return room


func _show() -> void:
	var shake := Vector2.ZERO
	if ActJuice.current != null:
		shake = ActJuice.current.shift if smooth else Vector2(ActJuice.current.offset)
	position = exact + shake
	if is_inside_tree():
		# A camera made in the same step in which the last one was freed can be passed over by the engine: nobody is the camera then.
		if enabled and get_viewport().get_camera_2d() == null:
			make_current()
		force_update_scroll()

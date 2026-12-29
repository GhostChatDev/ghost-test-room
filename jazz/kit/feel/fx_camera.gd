class_name FxCamera
extends Node
## The great moment: at a blow of weight 4 or a signature move the picture leans a few px towards the contact, holds there with the hit and lets go
## softly. A smooth picture also comes a little nearer; one of pixels does not, because pixels between pixels are ugly. The controller shakes.
##   camera.lean(contact, 1.0)      FxCamera.rumble(3, 1.0)

const PUSH: float = 7.0                # px of a picture of 270 lines
const NEARER: float = 0.05
const INTO: int = 3
const BACK: int = 16
## weak motor, strong motor, seconds; by weight
const RUMBLE: Array[Vector3] = [Vector3.ZERO, Vector3(0.25, 0.0, 0.05), Vector3(0.4, 0.15, 0.08), Vector3(0.5, 0.45, 0.13), Vector3(0.6, 0.9, 0.22)]

static var rumbled: Array[int] = []    # the last weights, for tests

var towards: Vector2 = Vector2.ZERO
var shift: Vector2 = Vector2.ZERO      # what it adds now
var _t: int = -1
var _how: float = 0.0


func _init() -> void:
	process_physics_priority = 101     # after ActCamera has said where it stands


func lean(to: Vector2, much: float) -> void:
	towards = to
	_how = much
	_t = 0 if much > 0.0 else -1


func _physics_process(_delta: float) -> void:
	var c := ActWorld.camera as ActCamera
	if _t < 0 or not is_instance_valid(c):
		return
	if _t <= INTO or ActStep.running():
		_t += 1
	if _t > INTO + BACK:
		_t = -1
	var k := 0.0 if _t < 0 else (smoothstep(0, INTO, _t) if _t <= INTO else 1.0 - smoothstep(0, BACK, _t - INTO)) * _how
	var px := PUSH * c.size.y / 270.0 * k
	shift = ((towards - Vector2(c.view().get_center())) / Vector2(c.size) * 2.0).limit_length(1.0) * px
	if c.smooth:
		c.zoom = Vector2.ONE * (1.0 + NEARER * k)
		shift += (towards - c.position) * (1.0 - 1.0 / c.zoom.x)
	else:
		shift = shift.round()
	var edge := _edge(c)
	c.position += shift.clamp(Vector2(edge.position - c.corner).min(Vector2.ZERO), Vector2(edge.end - c.corner - c.size).max(Vector2.ZERO))
	c.force_update_scroll()                # a painted room asks for it in this very step (StgRoom)


## It never shows what is outside of the room.
func _edge(c: ActCamera) -> Rect2i:
	if c.lock.has_area() or c.limits.has_area():
		return c.lock if c.lock.has_area() else c.limits
	if c.room >= 0:
		return c.rooms[c.room]
	var all := Rect2i()
	for m in ActWorld.maps:
		all = all.merge(m.area()) if all.has_area() else m.area()
	return all if all.has_area() else Rect2i(c.corner, c.size).grow(99)


static func rumble(weight: int, much: float) -> void:
	if much <= 0.0:
		return
	rumbled.append(weight)
	rumbled = rumbled.slice(-20)
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, minf(RUMBLE[weight].x * much, 1.0), minf(RUMBLE[weight].y * much, 1.0), RUMBLE[weight].z)

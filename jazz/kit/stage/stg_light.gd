class_name StgLight
extends RefCounted
## The one light of a room, and what it does to a step of a ramp. It hangs on a pivot like a pendulum (or is a sun with a very long rope).
##   room.light.swing = 0.6        where it is: -1 far left, 0 at rest, 1 far right. Shafts, shadows and the lit sides of things go along
##   room.light.power = 0.0        0 everything is black, 1 as painted, up to 2 it burns
##   room.light.push(0.5)          or give it a push: it swings by itself and comes to rest
##   room.light.in_ray(at)         is this place of the world in a shaft; steps_at(at): how many steps brighter than painted
## The same rules stand in stg_light.gdshaderinc for the picture; a test compares the two.
## In the data of a place, "light": pivot [x, y] and long: px, as seen when the camera stands at `home`; turn: degrees at swing 1; depth;
##   rings [r, r, r, r]: px round it; inside the first one 2 steps are added, then 1, 0, -1 and outside of all -2
##   cell [x, y]: the edges of the rings follow stones of this size; left out they are round, as in air
##   rays [[degrees from straight down, half width], ...], ray [from, to] px: shafts in the air; one step more

const MOST_RAYS: int = 6
const DARK: float = 10.0               # steps that power 0 takes away, near it; farther away more
const OWN: float = 6.0                 # the same for the light itself
const LIFTS: int = 6                   # what is painted brighter than this step takes no more light
const PULL: float = 0.0007             # of the pendulum, to the middle, in a step: there and back in 4 seconds
const DAMP: float = 0.9965

var swing: float = 0.0: set = _set_swing
var power: float = 1.0: set = _set_power
var speed: float = 0.0                 # of its own swinging, set by push(); 0 it stays where the game puts it
var data: Dictionary
var place: Vector2                     # in the world, seen from `home`
var angle: float = 0.0                 # radians, plus: to the right
var changed: bool = true
var air: Vector2                       # what to add to a place of the world to have it as the light sees it: shafts go with the light, not with the floor
var rays: Array[Vector2] = []          # middle, half width, in radians
var cell: Vector2
var _free: bool = false
var _corner: Vector2                   # of the picture, px of its own layer


func _init(about: Dictionary) -> void:
	data = {"pivot": [240, -300], "long": 380.0, "turn": 20.0, "depth": 1.0, "home": 0.0, "rings": [86, 118, 205, 9999], "cell": [1, 1], "rays": [], "ray": [70, 300]}.merged(about, true)
	cell = Vector2(data.cell[0], data.cell[1])
	for r: Array in data.rays.slice(0, MOST_RAYS):
		rays.append(Vector2(deg_to_rad(r[0]), deg_to_rad(r[1])))
	_set_swing(0.0)


func _set_swing(to: float) -> void:
	swing = clampf(to, -1.0, 1.0) if is_finite(to) else 0.0
	angle = deg_to_rad(float(data.turn) * swing)
	place = Vector2(data.pivot[0], data.pivot[1]) + Vector2(sin(angle), cos(angle)) * float(data.long)
	changed = true


func _set_power(to: float) -> void:
	power = clampf(to, 0.0, 2.0) if is_finite(to) else 1.0
	changed = true


## From now on it swings by itself. how: about how far it goes, -1..1; again while it swings: they add up.
func push(how: float) -> void:
	speed = clampf(speed + how * sqrt(PULL), -sqrt(PULL), sqrt(PULL))
	_free = true


func step() -> void:
	if not _free:
		return
	speed = (speed - swing * PULL) * DAMP
	var to := swing + speed
	if absf(to) >= 1.0:
		speed = 0.0
	if absf(to) < 0.002 and absf(speed) < 0.0001:
		to = 0.0
		speed = 0.0
		_free = false
	_set_swing(to)


## Where it is for a layer of the room, in px of the layer: where one sees it, so that a glow in the sky has the sun in its middle from everywhere.
## "still": a wall it shines on. There its light stays in its place when the camera goes, and no edge crawls over the stones.
func at(layer: Dictionary) -> Vector2:
	if layer.get("still", false):
		return on_layer(layer.depth)
	return on_layer(data.depth) - _corner + Vector2(layer.get("shift", Vector2i.ZERO))


## Where it is for a layer of this depth, seen from `home`: the same for every camera.
func on_layer(depth: float) -> Vector2:
	return Vector2(place.x - float(data.home) * (1.0 - depth), place.y)


func cell_distance(p: Vector2, from: Vector2) -> float:
	var row := floorf(p.y / cell.y)
	var off := fposmod(row, 2.0) * floorf(cell.x * 0.5)
	var c := Vector2(floorf((p.x + off) / cell.x) * cell.x - off + cell.x * 0.5, (row + 0.5) * cell.y)
	return c.distance_to(from)


func in_ray(world: Vector2) -> bool:
	var from := on_layer(data.depth)
	var d := world + air - from
	var reach: float = data.ray[1] * power
	var most := reach + cell.length()
	if d.length_squared() > most * most:       # most are far away: the cheap question first
		return false
	var a := atan2(d.x, d.y) - angle
	for r in rays:
		if absf(a - r.x) < r.y:
			var far := cell_distance(world + air, from)
			return far >= data.ray[0] and far <= reach
	return false


## Light that falls on a wall through the openings of an arcade before it: pool = [x of the first, every, half, spring, base, k, sharp];
## k: where the arcade stands between light (0) and wall (1).
func in_pool(p: Vector2, from: Vector2, pool: Array) -> bool:
	var q := from + (p - from) * float(pool[5])
	var x := absf(fposmod(q.x - pool[0] + pool[1] * 0.5, pool[1]) - pool[1] * 0.5)
	if q.y >= pool[4]:
		return false
	if q.y >= pool[3]:
		return x < pool[2]
	var r: float = pool[2] * pool[6]
	return Vector2(x + r - pool[2], q.y - pool[3]).length() < r


## Steps that less than full power takes away; `own`: of the light itself, which is seen before all it shines on.
func dark(d: float, own: bool = false) -> int:
	return ceili((1.0 - power) * (1.0 - power) * (OWN if own else DARK + d / 120.0)) if power < 1.0 else 0


## Is a place of a layer so far from the light that it shows its "away" tone?
func is_far(p: Vector2, layer: Dictionary) -> bool:
	return cell_distance(p, at(layer)) >= float(layer.get("warm", data.rings[1])) * power


## The number that is seen for a painted one. layer: {"depth", "top", "low", "takes": {"glow", "ray", "pool"}}, p: px of the layer, world: the same place in the world.
func lit(number: int, layer: Dictionary, p: Vector2, world: Vector2) -> int:
	var ramp := number >> 4
	var from := at(layer)
	var d := cell_distance(p, from)
	var add := 0
	if layer.takes.glow:
		var ring := 2
		for r: float in data.rings:
			ring -= 1 if d >= r * maxf(power, 0.01) else 0
		add += ring
	if ramp > 0:
		add = mini(add, 0)
	else:
		if layer.takes.ray and in_ray(world):
			add += 1
		if not layer.pool.is_empty() and d < layer.pool[7] * power and in_pool(p, from, layer.pool):
			add += 1
	var s := number & 15
	add = maxi(add, layer.low)
	if s <= 1:
		add = 0                            # deep holes stay
	elif add > 0:
		add = clampi(layer.top - s, 0, add) if s <= LIFTS else 0
	s += add - dark(d, layer.has("light"))
	return maxi(s, 0) + ramp * 16 if s >= 0 else 0


## How many steps brighter (+) or darker (-) a thing at this place of the world is: for whatever is no layer.
func steps_at(world: Vector2) -> int:
	var d := cell_distance(world + air, on_layer(data.depth))
	var out := 1
	for r: float in data.rings:
		out -= 1 if d >= r * maxf(power, 0.01) else 0
	return mini(out, 1) + (1 if in_ray(world) else 0) - dark(d)


## The corner of the picture in the world, in every step.
func camera_at(corner: Vector2) -> void:
	_corner = (corner * float(data.depth)).round()
	air = _corner - corner


## Tells a shader all that has changed; from: at() of its layer.
func tell(m: ShaderMaterial, from: Vector2 = Vector2.ZERO) -> void:
	m.set_shader_parameter("light", from)
	m.set_shader_parameter("light_air", on_layer(data.depth))
	m.set_shader_parameter("light_angle", angle)
	m.set_shader_parameter("power", power)


func tell_once(m: ShaderMaterial) -> void:
	m.set_shader_parameter("rings", Vector4(data.rings[0], data.rings[1], data.rings[2], data.rings[3]))
	m.set_shader_parameter("cell", cell)
	m.set_shader_parameter("ray_reach", Vector2(data.ray[0], data.ray[1]))
	var list := PackedVector2Array(rays)
	list.resize(MOST_RAYS)
	m.set_shader_parameter("rays", list)
	m.set_shader_parameter("n_rays", rays.size())

class_name ActWorld
extends RefCounted
## What is solid, for every actor of the action kit: maps (ActMap) and single blocks (ActSolid) sign in here.
## All questions are asked with whole pixels, so nothing sinks in, jitters or slips through.
## Actors, maps and blocks live under parents that stand at 0,0.

const EVERYWHERE: Rect2i = Rect2i(-1000000, -1000000, 2000000, 2000000)

static var maps: Array[ActMap] = []
static var solids: Array[ActSolid] = []
static var actors: Array[ActBody] = []
static var hero: ActBody = null          # whom foes look for
static var camera: ActCamera = null      # what the player can see


static func solid(r: Rect2i) -> bool:
	for map in maps:
		if map.solid(r):
			return true
	for s in solids:
		if s.on and not s.one_way and s.rect().intersects(r):
			return true
	return false


## The same without travelling blocks: what stays where it is.
static func fixed(r: Rect2i) -> bool:
	return maps.any(func(m: ActMap) -> bool: return m.solid(r)) \
			or solids.any(func(s: ActSolid) -> bool: return s.on and not s.one_way and s.steps <= 0 and s.rect().intersects(r))


## Does a travelling solid block come through here?
static func in_the_way(r: Rect2i) -> bool:
	return solids.any(func(s: ActSolid) -> bool: return s.on and not s.one_way and s.steps > 0 and s.sweep().intersects(r))


## A one-way top exactly under the feet line y, somewhere between x0 and x1 (x1 not included).
static func one_way(y: int, x0: int, x1: int) -> bool:
	for map in maps:
		if map.one_way(y, x0, x1):
			return true
	for s in solids:
		if s.on and s.one_way:
			var r := s.rect()
			if r.position.y == y and r.position.x < x1 and r.end.x > x0:
				return true
	return false


static func ladder(r: Rect2i) -> bool:
	return maps.any(func(m: ActMap) -> bool: return m.touches(r, ActMap.LADDER))


static func spikes(r: Rect2i) -> bool:
	return maps.any(func(m: ActMap) -> bool: return m.spikes(r))


## Middle x of the ladder that r touches.
static func ladder_x(r: Rect2i) -> int:
	for m in maps:
		var c := m.first(r, ActMap.LADDER)
		if c.x >= 0:
			return int(m.position.x) + c.x * m.tile + m.tile / 2
	return r.position.x + r.size.x / 2


## A blow or a shot breaks weak walls. Returns how many blocks were touched.
static func strike_walls(r: Rect2i, damage: int) -> int:
	var n := 0
	for m in maps:
		n += m.strike(r, damage)
	for s in solids:
		if s.on and s.hp > 0 and s.rect().intersects(r):
			s.strike(damage)
			n += 1
	return n


## What the player sees now, in world pixels. Everything, when there is no camera (rules without a picture).
static func view() -> Rect2i:
	return camera.view() if is_instance_valid(camera) else EVERYWHERE


## The bottom of the lowest map: who falls below it is lost.
static func bottom() -> int:
	var y := -1000000
	for m in maps:
		y = maxi(y, m.area().end.y)
	return y if not maps.is_empty() else 1000000

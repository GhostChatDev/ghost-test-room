class_name StgDust
extends Node2D
## Motes in the air of a room. They are always there, but only the light shows them: one shines while it drifts through a shaft or near the light itself.
## They go with FxWind, and an answer() of the room throws them. In the data of a place: {"name": "dust", "dust": 60, "to": 224}; to: the ground

const FALL: float = 0.045              # px a step
const KEEP: float = 0.94               # of the speed a blow gave
const REACH: float = 170.0             # px a blow is felt

var room: StgRoom
var motes: PackedVector2Array = []     # in a field of the size of the picture that goes round, in world px
var speeds: PackedVector2Array = []
var to: float = INF                    # world px: below it is ground
var shown: int = 0                     # how many shine now
var _clock: int = 0
var _flying: int = 0                   # steps a blow still moves them


static func make(room_: StgRoom, about: Dictionary) -> StgDust:
	var d := StgDust.new()
	d.room = room_
	d.to = about.get("to", INF)
	var n := int(about.dust)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in n:
		d.motes.append(Vector2(rng.randf() * room_.view.size.x, rng.randf() * room_.view.size.y))
	d.speeds.resize(n)
	return d


## The place in the world where mote i is seen now: always the one inside the picture.
func world_of(i: int) -> Vector2:
	var v := Vector2(room.view.position)
	var s := Vector2(room.view.size)
	return v + (motes[i] - v).posmodv(s)


func blow(at: Vector2, strength: float) -> void:
	_flying = 90
	for i in motes.size():
		var d := world_of(i) - at
		var k := 1.0 - d.length() / REACH
		if k > 0.0:
			speeds[i] += d.normalized() * k * strength * 3.4 + Vector2(0, -k * strength)


func step() -> void:
	var wind := FxWind.at(room.view.get_center().x)
	_clock += 1
	for i in range(_clock % 4, motes.size(), 4):       # they drift slowly: a quarter of them in a step, four times as far
		motes[i] += Vector2(wind * (2.0 + 0.28 * (i % 7)) + sin(_clock * 0.011 + i) * 0.48, FALL * 4.0 * (1 + i % 3) - 0.2)
	if _flying > 0:
		_flying -= 1
		for i in motes.size():
			speeds[i] *= KEEP
			motes[i] += speeds[i]
	queue_redraw()


func _draw() -> void:
	shown = 0
	if room.light.power < 0.4:
		return
	var corner := Vector2(room.view.position)
	var size := Vector2(room.view.size)
	for i in range(0, motes.size(), 2 if ActJuice.calm else 1):
		var here := (motes[i] - corner).posmodv(size).floor()
		if here.y + corner.y < to and room.light.in_ray(here + corner):
			draw_rect(Rect2(here, Vector2(2 if i % 9 == 0 else 1, 1)), room.colour(8 if (i + _clock / 40) % 4 > 0 else 7))
			shown += 1

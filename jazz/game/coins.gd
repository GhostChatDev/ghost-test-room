class_name GameCoins
extends Node2D
## The coins of a room: every o in ROOM. They turn, they shine, and whoever touches one has it. The counter in the corner is drawn by hud.gd.

const REACH: float = 20.0              # px round a coin that count as touching

var lie: Array[Vector2] = []           # the middles of those that nobody has yet
var all: int = 0
var endless: bool = false              # nobody knows how many there are: only his own are counted
var _hero: ActBody
var _clock: int = 0


func _init(places: Array, hero: ActBody) -> void:
	for at: Vector2 in places:
		lie.append(at - Vector2(0, 12))
	all = lie.size()
	_hero = hero


func has() -> int:
	return all - lie.size()


func tells() -> String:
	return str(has()) if endless else "%d/%d" % [has(), all]


func _physics_process(_delta: float) -> void:
	_clock += 1
	var body := Rect2(_hero.box()).grow(REACH - 12.0)
	for at: Vector2 in lie.filter(func(p: Vector2) -> bool: return body.has_point(p)):
		lie.erase(at)
		SndBox.play("coin", at)
		ActJuice.burst(at, 8, GameData.COLOURS.goal)
	queue_redraw()


func _draw() -> void:
	var seen := Rect2(ActWorld.view()).grow(16.0)
	for at in lie:
		if not seen.has_point(at):
			continue
		var turn := absf(sin(_clock * 0.06 + at.x * 0.02))         # seen from the front, from the side, from the front
		var wide := roundf(1.0 + 6.0 * turn)
		var p := at + Vector2(0, roundf(sin(_clock * 0.05 + at.x * 0.03) * 2.0))
		coin(self, p, wide)


## Also in the corner of the picture, beside the number.
static func coin(on: CanvasItem, p: Vector2, wide: float) -> void:
	for ring: Array in [[wide + 1.0, 8.0, Color("#5a3414")], [wide, 7.0, Color("#ffd15c")], [wide - 2.0, 5.0, Color("#f2a53c")]]:
		if ring[0] > 0.0:
			on.draw_rect(Rect2(p - Vector2(ring[0], ring[1] - 2.0), Vector2(ring[0], ring[1] - 2.0) * 2.0), ring[2])
			on.draw_rect(Rect2(p - Vector2(ring[0] - 2.0, ring[1]), Vector2(ring[0] - 2.0, ring[1]) * 2.0), ring[2])
	on.draw_rect(Rect2(p + Vector2(-wide + 1.0, -4.0), Vector2(1, 6)), Color("#fff3b0"))

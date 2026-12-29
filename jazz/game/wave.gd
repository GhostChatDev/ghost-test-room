class_name GameWave
extends Node2D
## What a signature blow sends off: a wave of light that runs on by itself and hits everybody once. Which blow sends which: SIGNS in armory.gd.
##   GameWave.send(hero, {"look": "moon", "speed": 9.0, "steps": 34, "size": Vector2(30, 64), "damage": 6})
## look: "moon" a crescent, "ground" stones and light along the floor (it ends at an edge), "line" a stroke drawn in the air, "round" flies out and comes back, "comet" an arrow of light with a tail.

var of: Dictionary
var way: int = 1
var t: int = 0
var colours: PackedColorArray
var _who: GameHero
var _done: Dictionary = {}
var _back: bool = false


static func send(who: GameHero, what: Dictionary) -> void:
	for side: int in ([1, -1] if what.get("both", false) else [1]):
		var w := GameWave.new()
		w.of = what
		w.way = who.facing * side
		w._who = who
		w.colours = PackedColorArray(FxStyle.ramp(GameArmory.style(who.arm.id).get("light", GameData.FEEL.blade)))
		w.position = who.position + Vector2(w.way * float(what.get("from", 40.0)), 0.0)
		w.z_index = 12
		who.get_parent().add_child(w)


func _physics_process(_delta: float) -> void:
	if not ActStep.running():
		return
	t += 1
	var steps: int = of.steps
	if t > steps or not is_instance_valid(_who):
		queue_free()
		return
	var speed: float = of.speed * way
	if of.look == "round":                         # out, and home into his hand
		speed *= cos(PI * t / steps) * 1.6
		if not _back and t * 2 > steps:
			_back = true
			_done.clear()
	position.x += speed
	if of.look != "round" and ActWorld.solid(Rect2i(roundi(position.x) - 2, roundi(position.y) - 30, 4, 20)):
		ActJuice.burst(position + Vector2(0, -24), 6, colours[3])
		queue_free()
		return
	if of.look == "ground":
		if not ActWorld.solid(Rect2i(roundi(position.x) - 2, roundi(position.y) + 2, 4, 6)):
			queue_free()
			return
		if t % 4 == 0:
			ActJuice.dust(position, way)
	_strike()
	queue_redraw()


func _strike() -> void:
	var size: Vector2 = of.size
	var r := Rect2i(Vector2i((position + Vector2(-size.x * 0.5, -size.y)).round()), Vector2i(size))
	var pull: bool = of.look == "round" and _back
	var weight := ActWeight.of(of.get("weight", "mid"))
	var hit := {"name": "sign", "damage": of.damage, "knock": float(of.get("knock", 3.0)) * (-way if pull else way), "launch": of.get("launch", 0.0), "stun": of.get("stun", 26),
		"freeze": ActWeight.SHOT[weight], "weight": weight, "from": _who, "dir": -way if pull else way, "kind": "shot", "shake": 0.0}
	var answers := ActBox.strike(ActBox.HERO, r, hit, _done)
	if not answers.is_empty():
		_who.tell_hits("sign", weight, answers)


func _draw() -> void:
	var left := 1.0 - float(t) / float(of.steps)
	var size: Vector2 = of.size
	match of.look:
		"moon", "round":
			var middle := Vector2(0, -size.y * 0.5)
			var turn := t * 0.55 * way if of.look == "round" else (0.0 if way > 0 else PI)
			for ring in 3:                          # dark behind, white at the edge
				var r := size.y * (0.5 + 0.03 * ring)
				var thick := size.x * (0.34 - 0.1 * ring) * minf(left * 2.5, 1.0)
				for i in range(-9, 10):
					var a := i * 0.135
					var fat := maxf(thick * cos(a * 1.25), 1.0)
					_dot(middle + Vector2.from_angle(a + turn) * (r - fat * 0.5) - Vector2.from_angle(turn) * r * 0.6, fat, colours[1 + ring + int(ring == 2)])
		"comet":
			var middle := Vector2(0, -size.y * 0.5 - 18.0)
			var full := minf(left * 3.0, 1.0) * minf(t / 4.0, 1.0)
			for ring in 3:                          # a head like an arrow, and a tail that tears: dark, bright, white
				var wide: float = size.y * [0.5, 0.36, 0.18][ring] * full
				for i in 24:
					var back := i * 4.0
					var fat: float = wide * (1.0 - absf(i - 4) / 6.0 if i < 5 else 1.0 - (i - 4) / [20.0, 15.0, 9.0][ring])
					if fat > 0.8:
						var rag: float = 1.0 if i < 6 or ring == 2 else 0.6 + 0.4 * sin(i * 2.3 + t * 1.1)
						draw_rect(Rect2((Vector2(way * (size.x * 0.5 - back) - 2.0, middle.y - fat * rag) * 0.5).round() * 2.0, Vector2(4.0, maxf(roundf(fat * rag) * 2.0, 2.0))), colours[[1, 2, 4][ring]])
			for i in 6:
				_dot(middle + Vector2(-way * fmod(i * 23.0 + t * 7.0, 90.0), (i - 2.5) * 9.0), 4.0, colours[1 + i % 3])
		"line":
			var long := minf(t * absf(of.speed), 120.0) * minf(left * 3.0, 1.0)
			for i in int(long / 3.0):
				var x := -way * i * 3.0
				var fat := lerpf(9.0, 2.0, i * 3.0 / maxf(long, 1.0))
				var y := -size.y * 0.5 + sin((position.x + x) * 0.05) * 5.0
				_dot(Vector2(x, y), fat + 3.0, colours[0])
				_dot(Vector2(x, y), fat, colours[2] if i % 5 else colours[3])
		"ground":
			for i in 5:
				var high := size.y * minf(left * 2.0, 1.0) * (1.0 - i * 0.19) * (0.8 + 0.2 * sin(t * 1.3 + i * 2.0))
				var x := -way * i * 10.0
				for k in 3:                             # a spike of light that leans the way it runs: dark, bright, white
					var h := high * (1.0 - k * 0.24)
					var wide := 9.0 - k * 2.6
					for row in int(h / 2.0):
						var up := row * 2.0 / maxf(h, 1.0)
						var half := maxf(wide * (1.0 - up * up), 1.0)
						var bend := way * 13.0 * up * up
						draw_rect(Rect2((Vector2(x + bend - half, -row * 2.0 - 2.0) * 0.5).round() * 2.0, Vector2(maxf(roundf(half) * 2.0, 2.0), 2.0)), colours[1 + k + int(k == 2)])


## Whole pixels, two at a time, so that it looks as painted as the hero.
func _dot(at: Vector2, fat: float, colour: Color) -> void:
	var n := maxf(roundf(fat * 0.5) * 2.0, 2.0)
	draw_rect(Rect2(((at - Vector2(n, n) * 0.5) * 0.5).round() * 2.0, Vector2(n, n)), colour)

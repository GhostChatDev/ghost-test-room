class_name FxHit
extends Node2D
## A contact: a star of a few pixels where the blow lands, sparks along its push, and pieces of what was hit. It goes on while a hit holds the
## time, so the freeze is never a dead picture; only the pieces wait for the time.
##   hit.strike(at, push, weight, style.spark)      hit.break_off(at, push, count, FxStyle.of(style.debris, "stone"))
## All px are those of a body of 60, times `tall`.

const STAR: Array[float] = [0.0, 9.0, 12.0, 16.0, 20.0]     # px of an arm, by weight
const STAR_STEPS: Array[int] = [0, 5, 7, 9, 12]
const SPARKS: Array[int] = [0, 4, 7, 11, 16]
const PIECES: Array[int] = [0, 0, 2, 6, 10]
const FAN: float = 0.55                # how far to each side of the push the sparks go, in radians
const PULL: float = 0.24               # px a step and step, on the pieces
const LIE: int = 40                    # steps a piece lies on the ground
const MOST: int = 90                   # sparks and pieces; the oldest go first

var tall: float = 1.0
var stars: Array[Dictionary] = []      # {at, turn, weight, t, ramp}
var sparks: Array[Dictionary] = []     # {at, v, wide, t, all, ramp}
var pieces: Array[Dictionary] = []     # {at, v, size, turn, spin, left, hops, out, ramp, seed}
var _dice := RandomNumberGenerator.new()                     # only for the picture
var _ink := FxInk.new()


## `star`, `spark`: how much of each, 1 as usual.
func strike(at: Vector2, push: Vector2, weight: int, ramp: PackedColorArray, star: float = 1.0, spark: float = 1.0) -> void:
	weight = clampi(weight, 1, 4)
	var way := push.angle() if push != Vector2.ZERO else 0.0
	if star > 0.0:
		stars.append({"at": at.round(), "turn": way, "weight": weight, "t": 0, "ramp": ramp, "size": star})
	var many := roundi(SPARKS[weight] * spark)
	for i in many:
		var side := lerpf(-1.0, 1.0, (i + 0.5) / many) * (1.0 if i % 5 != 4 else -4.0)       # one of five flies back
		var fast := _dice.randf_range(3.5, 9.0) * (0.75 + 0.18 * weight) * tall * (1.0 - 0.45 * minf(absf(side), 1.0))
		var v := Vector2.from_angle(way + side * FAN + _dice.randf_range(-0.12, 0.12)) * fast
		_keep(sparks, {"at": at + v * 1.4, "v": v, "wide": _dice.randf_range(0.5, 0.8 + 0.2 * weight) * maxf(tall, 0.8), "t": 0, "all": _dice.randi_range(7, 11 + weight * 2), "ramp": ramp})


## Pieces of a material: they fly, fall, hop on the ground, lie a moment and are gone.
func break_off(at: Vector2, push: Vector2, count: int, ramp: PackedColorArray, wide: float = 6.0) -> void:
	for i in count:
		var v := (push.normalized() * _dice.randf_range(0.8, 5.0) + Vector2(_dice.randf_range(-1.0, 1.0), -_dice.randf_range(0.8, 4.2))) * tall
		var from := at + Vector2(_dice.randf_range(-wide, wide), _dice.randf_range(-wide, wide)) * tall
		if ActWorld.solid(Rect2i(from, Vector2i.ONE)):
			from.y = at.y              # none begins in the ground
		_keep(pieces, {"at": from, "v": v, "size": _dice.randf_range(1.4, 3.4) * maxf(tall, 0.6), "turn": _dice.randi_range(0, 7),
			"spin": _dice.randi_range(2, 5) * (1 if v.x > 0.0 else -1), "left": _dice.randi_range(LIE, LIE * 2), "hops": 0, "out": 0, "ramp": ramp, "seed": _dice.randi_range(0, 99)})


func _keep(list: Array[Dictionary], one: Dictionary) -> void:
	list.append(one)
	if sparks.size() + pieces.size() > MOST:
		list.pop_front()


func step() -> void:
	for s in stars:
		s.t += 1
	stars = stars.filter(func(s: Dictionary) -> bool: return s.t < STAR_STEPS[s.weight])
	for s in sparks:
		s.t += 1
		s.at += s.v
		s.v = s.v * 0.82 + Vector2(0, 0.10 * tall)
	sparks = sparks.filter(func(s: Dictionary) -> bool: return s.t < s.all)
	if ActStep.running():
		for p in pieces:
			_fall(p)
		pieces = pieces.filter(func(p: Dictionary) -> bool: return p.left > 0)
	queue_redraw()


func _fall(p: Dictionary) -> void:
	p.left -= 1
	p.out += 1                         # the first one is the step of the blow itself
	if p.hops >= 3:
		return
	p.v.y += PULL * tall
	p.at += p.v
	if p.left % absi(p.spin) == 0:
		p.turn += signi(p.spin)
	var foot := Vector2i(p.at)
	if p.v.y > 0.0 and (ActWorld.solid(Rect2i(foot, Vector2i(1, 2))) or ActWorld.one_way(foot.y, foot.x, foot.x + 1)):
		for i in ceili(p.v.y):
			foot.y -= int(ActWorld.solid(Rect2i(foot, Vector2i(1, 1))))
		p.hops += 1 if p.v.y > 1.2 * tall else 3
		p.v = Vector2(p.v.x * 0.55, -p.v.y * 0.4)
		p.at.y = float(foot.y)
		p.spin *= 2


func _draw() -> void:
	for p in pieces:
		if p.out > 1 and (p.left > 14 or p.left % 4 < 2):          # not in the freeze: there they would lie on blade and contact
			_piece(p)
	for s in sparks:
		_spark(s)
	for s in stars:
		_star(s)
	_ink.flush(self)


## Long in the direction it flies, thickest near its head.
func _spark(s: Dictionary) -> void:
	var v: Vector2 = s.v
	var old: float = float(s.t) / s.all
	var long := v * (3.0 - old)
	if long.length() < 1.5:
		return _ink.dot(s.at, 1, s.ramp[1 if old > 0.7 else 2])
	var across := v.orthogonal().normalized() * float(s.wide)
	var tail: Vector2 = s.at - long * 0.7
	var head: Vector2 = s.at + long * 0.3
	_ink.fan([tail, s.at + across + across.normalized() * 0.5, head, s.at - across - across.normalized() * 0.5], s.ramp[0 if old > 0.7 else 1])
	if old < 0.7:
		_ink.fan([tail + long * 0.15, s.at + across * 0.6, head, s.at - across * 0.6], s.ramp[3 if old < 0.4 else 2])


## Full at once, held, then only a thin cross, then its points: hard steps, no fading.
func _star(s: Dictionary) -> void:
	var k: float = float(s.t) / STAR_STEPS[s.weight]
	var r: float = STAR[s.weight] * tall * s.size
	var turn: float = s.turn
	if k < 0.3:                        # full for a moment only: then blade and foe are seen again, while the hit still holds
		_spikes(s.at, r + 2.0, turn, 0.24, 4, s.ramp[1])
		_spikes(s.at, r * 0.62, turn + 0.65, 0.36, 5, s.ramp[2])
		_spikes(s.at, r * 0.5, turn + 0.8, 0.42, 4, s.ramp[3])
		_spikes(s.at, r * 0.86, turn, 0.18, 4, s.ramp[4])
	elif k < 0.75:
		_spikes(s.at, r * 0.9, turn, 0.10, 4, s.ramp[2])
		_spikes(s.at, r * 0.5, turn, 0.16, 4, s.ramp[4])
	else:
		for i in 4:
			var out := Vector2.from_angle(turn + i * PI * 0.5) * r * (1.35 if i % 2 == 0 else 0.8)
			_ink.quad(s.at + out * 0.7, s.at + out * 0.7 + out.orthogonal().normalized(), s.at + out + out.orthogonal().normalized(), s.at + out, s.ramp[2])


## A star with its long arms along the push.
func _spikes(at: Vector2, r: float, turn: float, thin: float, n: int, colour: Color) -> void:
	var shape := PackedVector2Array([at])
	for i in n * 2 + 1:
		var long := (1.45 if i % 4 == 0 and n == 4 else 1.0) if i % 2 == 0 else thin
		shape.append(at + Vector2.from_angle(turn + i * PI / n) * r * long)
	_ink.fan(shape, colour)


## An uneven stone with a dark line, turned in eighths.
func _piece(p: Dictionary) -> void:
	var at: Vector2 = (p.at as Vector2).round() + Vector2(0.5, 0.5 - p.size)
	for layer in 3:
		var shape := PackedVector2Array()
		for i in 5:
			var r: float = p.size * (0.75 + 0.35 * float((int(p.seed) >> i) & 1))
			shape.append(at + Vector2.from_angle(p.turn * PI / 4.0 + i * TAU / 5.0) * (r + 1.0 if layer == 0 else r * (1.0 if layer == 1 else 0.55)) - Vector2(0, 0.7 if layer == 2 else 0.0))
		_ink.fan(shape, p.ramp[[0, 2, 3][layer]])

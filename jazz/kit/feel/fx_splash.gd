class_name FxSplash
extends Node2D
## Something heavy falls into water: two sheets of it go up beside the thing, tear into drops and fall back, foam lies round its foot, and flat
## rings run out over the water. Hard pixels in three colours. (Small splashes of feet are FxDust.)
##   FxSplash.at(world, Vector2(x, water_y), {"wide": 48, "high": 80})
##   FxSplash.at(world, key, {"high": 0, "reach": 280, "front": false, "ramp": ["d0855a", "fbe6b4", "fffdf0"]})        no water: a ring of light over a lake
## Words, all optional: wide: px of the thing; high: px the water goes up; reach: px the rings run out; flat: how high a ring is for its width;
## rings: how many; front: also their near half; ramp: dark, body, light.

const LIFE: int = 64                   # steps until the last ring is gone
const UP: int = 30                     # steps the sheets go up and down
const LATER: int = 9                   # steps from ring to ring
const FINGERS: Array = [[0.7, 9.0, 2.0, 0, 4], [1.0, 10.0, 9.0, 1, 5], [0.62, 8.0, 21.0, 0, 4], [0.8, 7.0, 30.0, 2, 4], [0.42, 7.0, 36.0, 0, 3]]      # of the height, half width at the foot, px it leans out, steps it comes later, px of the drop on it
const DROPS: int = 16                  # to each side
const FALLS: float = 0.34              # px a step and step
const USUAL: Dictionary = {"wide": 48.0, "high": 70.0, "reach": 110.0, "flat": 0.16, "rings": 3, "front": true}

var words: Dictionary
var t: int = 0
var ramp: PackedColorArray
var _ink := FxInk.new()


static func at(on: Node, foot: Vector2, how: Dictionary = {}) -> FxSplash:
	var s := FxSplash.new()
	s.words = USUAL.merged(how, true)
	s.ramp = how.ramp if how.get("ramp") is PackedColorArray else FxStyle.ramp(how.get("ramp", ["2a6a8a", "6fc0d0", "e0fbff"]))
	s.position = foot.round()
	s.z_index = 36                     # after the mirror of wet ground
	on.add_child(s)
	return s


func _physics_process(_delta: float) -> void:
	if not ActStep.running():
		return
	t += 1
	if t >= LIFE:
		queue_free()
	queue_redraw()


## px the water stands above its line now.
func height() -> float:
	return words.high * sin(PI * pow(clampf(t / float(UP), 0.0, 1.0), 0.6)) * (0.5 if ActJuice.calm else 1.0)


## px from the middle to the first ring now.
func out() -> float:
	return words.wide * 0.5 + words.reach * (1.0 - pow(1.0 - t / float(LIFE), 2.0))


func _draw() -> void:
	for i in int(words.rings):
		_ring(t - i * LATER, 1.0 - i * 0.22)
	if words.high <= 0.0:
		return
	for side: int in [-1, 1]:
		_mound(side)
		for i in FINGERS.size():
			_finger(side, i)
		for i in DROPS if t < UP + 14 else 0:
			_drop(side, i)
	_ink.flush(self)
	if t < LIFE - 14:                      # foam, that comes and goes in dashes
		for i in 9:
			var x: float = (i - 4) * words.wide / 7.0
			if (i * 5 + t / 5) % 7 > 1 + t / 14:
				_px(x - 3.0, (i % 3) - 1, 7 - t / 12, 1, ramp[2])


## The wall of water at the foot of the fingers: high at the thing, flat outwards. It sinks back first.
func _mound(side: int) -> void:
	var high := height() * 0.55 * (1.0 - t / float(UP))
	if high < 2.0:
		return
	var top: PackedVector2Array = []
	var light: PackedVector2Array = []
	var foot: PackedVector2Array = []
	for n in 9:
		var v := n / 8.0
		var x: float = side * (words.wide * 0.5 - 4.0 + v * (26.0 + t))
		var y := -high * pow(1.0 - v, 1.4) * (1.0 + 0.3 * sin(v * 15.0 + side + t * 0.3))
		top.append(Vector2(x, y))
		light.append(Vector2(x, minf(y + 3.0, 0.0)))
		foot.append(Vector2(x, 0))
	_ink.band(top, foot, ramp[1])
	_ink.band(top, light, ramp[2])


## A finger thrown out of the wall, bent outwards, thin under the round drop that it carries. On its way down only the drop is left of it.
func _finger(side: int, i: int) -> void:
	var about: Array = FINGERS[(i + int(side > 0) * 2) % FINGERS.size()]
	var age := t - int(about[3])
	if age <= 0 or age >= UP:
		return
	var k := age / float(UP)
	var tip: float = words.high * about[0] * sin(PI * pow(k, 0.6)) * (0.5 if ActJuice.calm else 1.0)
	var foot: float = words.wide * 0.5 - 2.0 + 4.0 * i + t * 0.4
	var left: PackedVector2Array = []
	var right: PackedVector2Array = []
	var upto := clampf(1.9 - k * 2.4, 0.0, 1.0)      # it tears from the drop down
	for n in 7 if upto > 0.1 else 0:
		var v := upto * n / 6.0
		var middle := _on_finger(side, about, foot, tip, k, v)
		var half: float = lerpf(about[1], 1.2, pow(v / upto, 0.7)) * (1.0 - k * 0.5)
		left.append(middle - Vector2(half, 0))
		right.append(middle + Vector2(half, 0))
	if left.size() > 0:
		_ink.band(left, right, ramp[1])
		var bright := left if side < 0 else right          # its outer edge has the light
		_ink.band(bright, PackedVector2Array(range(7).map(func(n: int) -> Vector2: return bright[n].lerp(left[n] if side > 0 else right[n], 0.3))), ramp[2])
	var end := _on_finger(side, about, foot, tip, k, 1.0)
	_ink.dot(end, about[4], ramp[2])
	_ink.dot(_on_finger(side, about, foot, tip, k, 0.86), maxi(about[4] - 1, 1), ramp[2 if k > 0.4 else 1])
	if k > 0.3:
		_ink.dot(_on_finger(side, about, foot, tip, k, 0.7), 1, ramp[2])


func _on_finger(side: int, about: Array, foot: float, tip: float, k: float, v: float) -> Vector2:
	return Vector2(side * (foot + float(about[2]) * v * v * (0.5 + k)), -tip * v)


func _drop(side: int, i: int) -> void:
	var up: float = sqrt(2.0 * FALLS * words.high) * (0.5 + 0.07 * ((i * 7) % 10))
	var v := Vector2(side * (0.5 + 0.33 * ((i * 5) % 9)), -up * (0.7 if ActJuice.calm else 1.0))
	var place := Vector2(side * words.wide * 0.45, 0) + v * t + Vector2(0, FALLS * t * t * 0.5)
	if place.y < 0.0:
		_ink.dot(place, 3 if i % 5 == 0 else (2 if i % 2 == 0 else 1), ramp[2])
		_ink.dot(place - (v + Vector2(0, FALLS * t)) * 0.8, 1, ramp[1])


func _ring(age: int, much: float) -> void:
	if age <= 0:
		return
	var k := age / float(LIFE)
	var r: Vector2 = Vector2(1.0, words.flat) * (words.wide * 0.5 + words.reach * much * (1.0 - pow(1.0 - k, 2.0)))
	var colour := ramp[2 if k < 0.35 else (1 if k < 0.65 else 0)]
	var thick := 2 if k < 0.3 else 1
	var last := 0.0
	for row in int(r.y) + 1:               # from its top to its middle, and the same below
		var y := int(r.y) - row
		var x := r.x * sqrt(maxf(1.0 - pow(y / r.y, 2.0), 0.0))
		for side: int in [-1, 1]:
			var from := minf(side * last, side * x)
			for down: int in [-1, 1] if words.front and y > 0 else [-1]:
				if down < 0 and absf(x) < words.wide * 0.5 and words.high > 0.0:
					continue               # the thing itself stands before it
				_px(from, y * down, maxf(x - last, 2.0), thick, colour)
		last = x


func _px(x: float, y: float, wide: float, high: float, colour: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), maxf(roundf(wide), 1.0), maxf(roundf(high), 1.0)), colour)

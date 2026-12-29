class_name StgHang
extends Node2D
## Things that hang in a room and swing: they follow FxWind, and every StgRoom.answer() throws them. In the data of a place:
##   {"name": "lamps", "depth": 0.85, "hang": [{"kind": "lamp", "at": [92, 0], "long": 74}, ...]}
## at: where it is fixed, px of its layer; long: px down to its end. Whatever stands in KINDS may be named again to change it, so a new thing is only
## words: "links": more are softer; "wide": half widths from top to end, 0 is a thin chain; "tones": across, from the left, as in StgStrokes; "end": shapes round the end of it,
## [points, tone] or [points, tone when the light is left, tone when it is right].
## Cloth hangs from a rail; "tones" are its folds, the light and the dark ones by turns; "hem": px it is longer at each border between two of them: torn, [0]: whole.

const KINDS: Dictionary = {
	"chain": {"links": 3, "wide": [0], "tones": [2], "end": []},
	"lamp": {"links": 2, "wide": [0], "tones": [2], "end": [
		[[[-4, 0], [5, 0], [3, 3], [4, 9], [0.5, 12], [-3, 9], [-2, 3]], 2], [[[-4, -1], [5, -1], [5, 0], [-4, 0]], 5],
		[[[-2, 3], [-1, 3], [-2, 9], [-3, 9]], 6, 3], [[[2, 3], [3, 3], [4, 9], [3, 9]], 3, 6]]},
	"bell": {"links": 2, "wide": [0], "tones": [3], "end": [
		[[[-3, 0], [4, 0], [6, 4], [7, 11], [10, 15], [-9, 15], [-6, 11], [-5, 4]], 2], [[[-9, 14], [10, 14], [10, 16], [-9, 16]], 4],
		[[[-4, 3], [-2, 2], [-4, 11], [-6, 13]], 6, 3], [[[3, 2], [5, 3], [7, 13], [5, 11]], 3, 6], [[[-1, 16], [2, 16], [2, 19], [-1, 19]], 3]]},
	"cloth": {"links": 4, "wide": [9, 9.5, 10, 11], "tones": [3, 2, 4, 3, 2, 4, 3], "hem": [2, 6, 0, 4, 1, 7, 3, 0], "end": []},
	"vine": {"links": 5, "wide": [1.2, 1.0, 0.8, 0.6], "tones": [2, 4], "end": [[[[-3, -2], [0, -4], [1, 1], [-2, 4]], 5], [[[0, 0], [4, 1], [2, 5], [0, 4]], 3]]},
}
const PULL: float = 0.09               # px a step and step, turned into degrees by the length of a link
const FOLLOW: float = 0.05             # how much a link wants to hang as the one above it
const DAMP: float = 0.975
const REACH: float = 280.0             # px a blow is felt
const SWAY: float = 0.00004            # what always moves a little
const FOLDS: float = 5.0               # radians of a fold from the rail to the hem
const RUN: float = 0.065               # radians a step it runs down

var room: StgRoom
var layer: Dictionary
var things: Array[Dictionary] = []
var _ink := FxInk.new()


static func make(room_: StgRoom, about: Dictionary) -> StgHang:
	var h := StgHang.new()
	h.room = room_
	h.layer = about
	var words := StgStrokes.new(null, room_.data.ramps.keys())
	var number := func(tone: Variant) -> int: return words._tone(tone).x
	for t: Dictionary in about.hang:
		if not KINDS.has(t.get("kind", "chain")):
			room_.problems.append("nothing that hangs is called '%s', only %s" % [t.kind, ", ".join(KINDS.keys())])
			continue
		var one: Dictionary = KINDS[t.get("kind", "chain")].merged(t, true)
		one.tones = one.tones.map(number)
		one.end = one.end.map(func(shape: Array) -> Array: return [shape[0]] + shape.slice(1).map(number))
		one.turn = PackedFloat32Array()
		one.turn.resize(int(one.links))
		one.speed = one.turn.duplicate()
		one.x = Vector2(one.at[0], one.at[1])
		one.wave = one.x.x * 0.4
		one.stir = 0.0                     # how high its folds are, and how high a blow wants them
		one.blown = 0.0
		h.things.append(one)
	room_.problems.append_array(words.problems)
	return h


## Its place in the world as it is seen now.
func world_of(t: Dictionary) -> Vector2:
	return t.x - Vector2(layer.shift) + Vector2(room.view.position)


func blow(at: Vector2, strength: float) -> void:
	for t in things:
		var w := world_of(t) + Vector2(0, float(t.long) * 0.6)
		var k := 1.0 - w.distance_to(at) / REACH
		if k > 0.0:
			t.blown = maxf(t.blown, k * strength)
			var side := signf(w.x - at.x) if absf(w.x - at.x) > 1.0 else 1.0
			for i in t.speed.size():
				t.speed[i] += side * k * strength * 0.22 / sqrt(float(t.long)) * (0.5 + 0.5 * (i + 1.0) / t.speed.size())


func step() -> void:
	if not ActStep.running():
		return
	var clock := Engine.get_physics_frames()
	for t in things:
		var x := world_of(t).x
		if x < room.view.position.x - 300 or x > room.view.end.x + 300:
			continue
		var link := float(t.long) / int(t.links)
		var air := FxWind.at(x) * 0.0011 + sin(clock * 0.021 + t.x.x * 1.7) * SWAY
		var above := 0.0
		t.blown *= 0.975
		t.stir = lerpf(t.stir, t.blown, 0.2)
		t.wave += RUN * (1.0 + t.stir * 1.5 + minf(absf(FxWind.at(x)), 3.0) * 0.5)
		for i in t.turn.size():
			t.speed[i] = (t.speed[i] - sin(t.turn[i]) * PULL / (link * t.turn.size() * 0.6) + (above - t.turn[i]) * (FOLLOW if i > 0 else 0.0) * 0.2 + air) * DAMP
			t.turn[i] = clampf(t.turn[i] + t.speed[i], -1.2, 1.2)
			above = t.turn[i]
	queue_redraw()


func _draw() -> void:
	for t in things:
		var at: Vector2 = t.x - Vector2(layer.shift)
		if at.x < -40 or at.x > room.view.size.x + 40:
			continue
		var add := room.light.steps_at(world_of(t) + Vector2(0, float(t.long)))
		var from_left: bool = room.light.at(layer).x < t.x.x
		var line := line_of(t, at)
		if t.wide[0] == 0:
			_chain(line, _tone(t.tones[0], add))
		else:
			_band(folds(line, t) if t.has("hem") else sides(line, t), t.tones, add, from_left)
			if t.has("hem"):
				_ink.fan([at + Vector2(-t.wide[0] - 3, -2), at + Vector2(t.wide[0] + 3, -2), at + Vector2(t.wide[0] + 3, 0), at + Vector2(-t.wide[0] - 3, 0)], _tone(2, add))
		var end: float = t.turn[-1]
		for shape: Array in t.end:
			var p := PackedVector2Array()
			for q: Array in shape[0]:
				p.append((line[-1] + Vector2(q[0], q[1]).rotated(-end)))
			_ink.fan(p, _tone(shape[1] if shape.size() < 3 or from_left else shape[2], add))
	_ink.flush(self)


## `number`: ramp * 16 + step, see StgInk. As with painted things the light makes only the first ramp brighter.
func _tone(number: int, add: int) -> Color:
	var step := number & 15
	if number >> 4 > 0 or step <= 1:
		return room.colour(step + mini(add, 0), number >> 4)
	return room.colour(clampi(step + add, 0, maxi(int(layer.top), step)))


## Two px, one px of air: hard and calm however it hangs.
func _chain(line: PackedVector2Array, colour: Color) -> void:
	var k := 0
	for i in line.size() - 1:
		var n := int(line[i].distance_to(line[i + 1]))
		for q in n:
			if k % 3 < 2:
				draw_rect(Rect2(line[i].lerp(line[i + 1], float(q) / n).floor(), Vector2.ONE), colour)
			k += 1


func _band(edges: Array[PackedVector2Array], tones: Array, add: int, from_left: bool) -> void:
	for i in tones.size():
		_ink.band(edges[i], edges[i + 1], _tone(tones[i if from_left else tones.size() - 1 - i], add))


## The lines between its tones, from the left, each from the top down to the end: of a vine or a rope.
func sides(line: PackedVector2Array, t: Dictionary) -> Array[PackedVector2Array]:
	var soft := FxInk.smooth(line, 3)
	var out: Array[PackedVector2Array] = []
	for i in t.tones.size() + 1:
		var edge := PackedVector2Array()
		for k in soft.size():
			var along := (soft[mini(k + 1, soft.size() - 1)] - soft[maxi(k - 1, 0)]).normalized()
			edge.append(soft[k] + along.orthogonal() * _half(t, float(k) / (soft.size() - 1)) * (2.0 * i / t.tones.size() - 1.0))
		out.append(edge)
	return out


## The same of cloth. It does not turn like a rope: its rows stay level, narrow dark folds open towards the hem, and one wave after the other runs down.
func folds(line: PackedVector2Array, t: Dictionary) -> Array[PackedVector2Array]:
	var soft := FxInk.smooth(line, 4)
	var n: int = t.tones.size()
	var high := 1.2 + 4.0 * float(t.stir)
	var out: Array[PackedVector2Array] = []
	for i in n + 1:
		var u := float(i) / n
		var gather := (1.0 if i % 2 == 1 else -1.0) * 0.55 / n if i > 0 and i < n else 0.0
		var edge := PackedVector2Array()
		for k in soft.size():
			var v := float(k) / (soft.size() - 1)
			edge.append(soft[k] + Vector2(_half(t, v) * ((u + gather * (1.0 - v)) * 2.0 - 1.0) + sin(v * FOLDS + u * 2.0 - t.wave) * v * high, 0))
		edge[-1].y += float(t.hem[i % t.hem.size()]) + sin(FOLDS + u * 7.0 - t.wave) * (1.0 + high * 0.6)
		out.append(edge)
	return out


## Its half width at v, 0 the top and 1 the end.
static func _half(t: Dictionary, v: float) -> float:
	var w: float = v * (t.wide.size() - 1)
	return lerpf(t.wide[int(w)], t.wide[mini(int(w) + 1, t.wide.size() - 1)], w - int(w))


## Where its links are now, from the point it hangs on.
static func line_of(t: Dictionary, at: Vector2) -> PackedVector2Array:
	var line := PackedVector2Array([at])
	for a in t.turn:
		line.append(line[-1] + Vector2(sin(a), cos(a)) * float(t.long) / t.turn.size())
	return line

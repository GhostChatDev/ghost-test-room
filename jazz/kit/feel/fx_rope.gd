class_name FxRope
extends Node2D
## A loose thing that hangs on the hero: the tail of a hood with a weight at its end, a scarf, a braid. The air of his run carries it at the
## height of its root, turns and blows throw it, it swings past him when he stops, and settles last. It never folds into a lump: BEND.
##   in FxStyle:  "loose": [{"kind": "tail", "ramp": ["3a0d2c", "86182f", "cc3329", "f4662f", "ffb35e"]}]      what is not named comes from KINDS
##   alone:  var r := FxRope.make({"kind": "scarf"}); add_child(r); r.step(neck, facing, ground_y) in every step

## at: points of the hero (look_points) it can hang on, the first one he knows, and px from there; or one name, and "off": [x, y].
## way: how it leaves the body, facing right. long: px. wide: px across, evenly from root to end. links: more are softer.
## weight: of the end, 1 is as heavy as the rest. stiff: of its root. lift: how much his speed bears it up. whip: how much a blow throws it.
## swing: degrees it may turn away from `way`, to the back and up, and to the front. end: "drop" (heavy, in `end_ramp`), "cut" or "".
const KINDS: Dictionary = {
	"tail": {"at": {"tail": [0, 0], "neck": [-3, -2]}, "way": [-1.0, 0.45], "long": 41.0, "links": 6, "wide": [4.7, 4.2, 3.4, 2.7, 2.2], "weight": 1.7, "stiff": 0.14, "lift": 1.35, "whip": 1.0, "swing": [110, 60], "end": "drop"},
	"scarf": {"at": {"scarf": [0, 0], "neck": [-2, 0]}, "way": [-1.0, 0.3], "long": 38.0, "links": 7, "wide": [4.0, 5.0, 5.4, 5.0, 4.2], "weight": 1.0, "stiff": 0.10, "lift": 1.2, "whip": 1.1, "swing": [100, 60], "end": "cut"},
	"braid": {"at": {"braid": [0, 0], "neck": [-3, -4]}, "way": [-0.7, 0.8], "long": 25.0, "links": 5, "wide": [4.4, 4.6, 4.0, 3.2, 2.2], "weight": 1.6, "stiff": 0.14, "lift": 1.0, "whip": 0.8, "swing": [120, 40], "end": "drop"},
}
const PULL: float = 0.34               # px a step and step, down
const AIR: float = 0.15                # how much of the speed of the air it takes on in a step
const KEEP: float = 0.965              # of its own speed, in half a step
const REST: float = 2.6                # px a step of air from the front that is always there, so that it hangs free of the body
const TORN: float = 1.9                # air that his speed tears along with it, in parts of that speed
const FADES: float = 0.9               # what is left of the air of a blow after a step
const RIPPLE: float = 0.03             # waves, by the speed of the air
const BEND: float = 0.75               # radians between two links, at most, and in all of it together: this keeps it a line and no lump
const CURL: float = 3.6
const FAR: float = 60.0                # the root jumped farther than this: it hangs there at once

var data: Dictionary = {}
var ramp: PackedColorArray = FxStyle.ramp(["3a0d2c", "86182f", "cc3329", "f4662f", "ffb35e"])
var end_ramp: PackedColorArray = FxStyle.ramp(["3a1a2a", "7e4526", "c07f2c", "f2c04f", "fff3b0"])
var tall: float = 1.0
var side: float = 1.0                  # where it hangs behind him: 1 he looks to the right; in a turn it goes over to -1 in some steps
var p: PackedVector2Array = []         # in the world, from the root to the end
var _old: PackedVector2Array = []
var _go: Vector2                       # speed of the root, evened out
var _gust: Vector2                     # air of a blow
var _clock: int = 0
var _ink := FxInk.new()


static func make(what: Dictionary, how_tall: float = 1.0) -> FxRope:
	var r := FxRope.new()
	if not KINDS.has(what.get("kind", "tail")):
		push_error("FxRope: there is no kind '%s'" % what.kind)
	r.data = (KINDS.get(what.get("kind", "tail"), KINDS.tail) as Dictionary).merged(what, true)
	r.tall = how_tall
	for id: String in ["ramp", "end_ramp"]:
		if what.has(id):
			r.set(id, FxStyle.ramp(what[id]))
	return r


## Where on the hero it hangs: his point of that name, or the next best one. `at`: look_points.
static func root_of(what: Dictionary, points: Dictionary, looks: int, how_tall: float) -> Vector2:
	var names: Dictionary = what.at if what.at is Dictionary else {what.at: what.get("off", [0, 0])}
	for id: String in names:
		if points.has(id):
			var off: Array = what.get("off", names[id])
			return points[id] + Vector2(off[0] * looks, off[1]) * how_tall
	return points.neck


func link() -> float:
	return float(data.long) * tall / int(data.links)


func way() -> Vector2:
	return Vector2(data.way[0] * side, maxf(data.way[1], 0.05)).normalized()


## At once in its place, hanging: at the start, after a door.
func hang(root: Vector2) -> void:
	p.resize(int(data.links) + 1)
	p[0] = root
	for i in range(1, p.size()):
		p[i] = p[i - 1] + way().lerp(Vector2.DOWN, minf(i * 0.2, 0.5)).normalized() * link()
	_old = p.duplicate()
	_go = Vector2.ZERO
	_gust = Vector2.ZERO


## A blow throws it: air of so many px a step, that fades.
func kick(v: Vector2) -> void:
	_gust = v * float(data.whip) * tall


func step(root: Vector2, looks: int, ground: float = INF) -> void:
	if p.is_empty() or p[0].distance_to(root) > FAR * tall:
		side = looks
		hang(root)
	side = move_toward(side, looks, 0.2)
	_clock += 1
	_go = _go.lerp(root - p[0], 0.25)
	_gust *= FADES
	var air := _gust + Vector2((FxWind.at(p[-1].x) * 2.0 - REST * side) * tall - _go.x * TORN, -absf(_go.x) * float(data.lift))
	var from := p[0]
	for half in 2:
		_move(from.lerp(root, 0.5 + 0.5 * half), air, _clock + 0.5 * half)
	_keep(ground)
	queue_redraw()


## Half a step: everything goes on, the air takes it along, and it comes back to its length.
func _move(root: Vector2, air: Vector2, now: float) -> void:
	var last := p.size() - 1
	var long := link()
	var wave := air.orthogonal() * RIPPLE
	p[0] = root
	_old[0] = root
	for i in range(1, p.size()):
		var v := p[i] - _old[i]
		var light: float = 1.0 / data.weight if i == last else 1.0
		_old[i] = p[i]
		p[i] += (v * KEEP + (Vector2(0, PULL * tall) + (air * 0.5 - v) * AIR * light + wave * sin(now * 0.48 - i * 1.5) * light) * 0.25).limit_length(long)
	p[1] = p[1].lerp(root + way() * long, data.stiff)
	for turn in 3:                     # the heavy end gives way last
		for i in range(1, p.size()):
			var d := p[i] - p[i - 1]
			var fix := d * (1.0 - long / maxf(d.length(), 0.01))
			var gives := 1.0 if i == 1 else (0.5 if i < last else 1.0 / (1.0 + float(data.weight)))
			p[i] -= fix * gives
			p[i - 1] += fix * (1.0 - gives)


## Never longer, never bent more than cloth bends, never into the ground.
func _keep(ground: float) -> void:
	var long := link()
	var before := way()
	var bend := minf(BEND, CURL / (p.size() - 2))
	var looks := signf(side) if side != 0.0 else 1.0
	for i in range(1, p.size()):
		var d := p[i] - p[i - 1]
		var turn := before.angle_to(d) * looks                   # above 0: to the back and up
		var most := bend if i > 1 else deg_to_rad(data.swing[0])
		var least := -bend if i > 1 else -deg_to_rad(data.swing[1])
		var to := p[i - 1] + before.rotated(clampf(turn, least, most) * looks) * clampf(d.length(), long * 0.8, long)
		to.y = minf(to.y, maxf(ground - half(1.0) - 1.0, p[i - 1].y))
		_old[i] += (to - p[i]) * 0.8                             # that was no throw
		p[i] = to
		before = (to - p[i - 1]).normalized()


## px from its middle line to its edge, at a place 0..1 of its length.
func half(k: float) -> float:
	var w: Array = data.wide
	var at := k * (w.size() - 1)
	return lerpf(w[int(at)], w[mini(int(at) + 1, w.size() - 1)], at - int(at)) * tall * 0.5


func _draw() -> void:
	if p.size() > 2:
		var line := FxInk.smooth(p, 3)
		line.resize(line.size() - (1 if data.end == "drop" else 0))
		ribbon(_ink, line, half, ramp, side)
		_end(line)
		_ink.flush(self)


## A round band along a line, as the body is drawn: a dark line around it, the light falls from above and from where he looks.
static func ribbon(ink: FxInk, line: PackedVector2Array, wide: Callable, tones: PackedColorArray, looks: float) -> void:
	var lamp := Vector2(0.7 * looks, -0.7)
	var n := line.size()
	var out_a := PackedVector2Array()  # dark line, from edge to edge
	var out_b := PackedVector2Array()
	var a := PackedVector2Array()      # the band itself, from its bright edge to the other
	var b := PackedVector2Array()
	var body := PackedVector2Array()   # as far as its own colour goes, and its light
	var light := PackedVector2Array()
	for i in n:
		var along := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
		var up := along.orthogonal()
		var bright := up.dot(lamp)
		if bright < 0.0:
			up = -up
			bright = -bright
		var h: float = wide.call(float(i) / (n - 1))
		var end := line[i] + along * (1.0 if i == n - 1 else (-1.0 if i == 0 else 0.0))
		out_a.append(end + up * (h + 1.0))
		out_b.append(end - up * (h + 1.0))
		a.append(line[i] + up * h)
		b.append(line[i] - up * h)
		body.append(line[i] - up * h * 0.45 * bright)
		light.append(line[i] + up * h * (1.0 - 0.75 * bright))
	ink.band(out_a, out_b, tones[0])
	ink.band(a, b, tones[1])
	ink.band(a, body, tones[2])
	ink.band(a, light, tones[3])


func _end(line: PackedVector2Array) -> void:
	if data.end != "drop":
		return
	var along := (p[-1] - p[-2]).normalized()
	var across := along.orthogonal()
	if across.y > 0.0:
		across = -across
	var r := maxf(half(1.0) * 1.9, 2.0)
	var at := line[-1]
	for layer in 3:
		var g: float = [1.0, 0.0, 0.0][layer]
		var low: float = [1.0, 1.0, -0.1][layer]
		_ink.fan([at - along * (r * 0.5 + g), at + across * (r * 0.75 + g), at + along * r * 1.3 + across * (r + g), at + along * (r * 2.4 + g), at + along * r * 1.3 - across * (r + g) * low, at - across * (r * 0.75 + g) * low], end_ramp[[0, 1, 2][layer]])
	_ink.dot(at + along * r * 1.2 + across * r * 0.45, maxi(roundi(1.4 * tall), 1), end_ramp[4])

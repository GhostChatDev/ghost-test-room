class_name FxCloth
extends Node2D
## Coat tails and a cape: tapered bands, each on an FxRope, dark outside and with a lining that is seen along their under edge: behind them when
## they hang, below them when they fly, wider the faster they go. A coat has two tails: the near one lies over the legs, the far one behind.
##   in FxStyle:  "loose": [{"kind": "coat", "ramp": ["120e28", "211e47", "333a70", "4d6c99", "9ed2c6"], "lining": ["3a0d2c", "86182f", "cc3329", "f4662f"]}]
##   alone:  as an FxRope: make(), step(), kick()

## Words as in FxRope, and bands: px of the root of each from the front to the back; shows: px of the lining at its end; far: drawn darker.
## place: "mid" lies between body and front arm, if the hero has a look_over(); else, and with "behind", behind him.
const KINDS: Dictionary = {
	"coat_n": {"at": {"coat_n": [0, 0], "hip": [-3, -1]}, "way": [-0.4, 1.0], "long": 27.0, "links": 3, "wide": [5.6, 8.0, 7.6, 0.7], "weight": 1.0, "stiff": 0.14, "lift": 0.8, "whip": 1.6, "swing": [100, 25], "bands": [0.0], "shows": 4.2, "place": "mid"},
	"coat_f": {"at": {"coat_f": [0, 0], "hip": [1, -1]}, "way": [-0.3, 1.0], "long": 23.0, "links": 3, "wide": [5.0, 7.0, 6.7, 0.7], "weight": 1.0, "stiff": 0.14, "lift": 0.9, "whip": 1.5, "swing": [100, 20], "bands": [0.0], "shows": 3.4, "far": true},
	"cape": {"at": {"cape": [0, 0], "neck": [-2, 3]}, "way": [-0.5, 1.0], "long": 38.0, "links": 4, "wide": [5.0, 8.0, 9.0, 8.0, 0.8], "weight": 1.0, "stiff": 0.14, "lift": 0.8, "whip": 1.0, "swing": [95, 20], "bands": [2.0, -0.5, -3.0], "shows": 4.0},
}
const PAIRS: Dictionary = {"coat": ["coat_n", "coat_f"]}

var data: Dictionary = {}
var ramp: PackedColorArray = FxStyle.ramp(["120e28", "211e47", "333a70", "4d6c99", "9ed2c6"])
var lining: PackedColorArray = FxStyle.ramp(["3a0d2c", "86182f", "cc3329", "f4662f"])
var tall: float = 1.0
var ropes: Array[FxRope] = []          # one for each band, from the front to the back
var _ink := FxInk.new()


## What a word of the style stands for: a coat is two tails.
static func parts(what: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind: String in PAIRS.get(what.get("kind", ""), [what.get("kind", "")]):
		out.append(what.merged({"kind": kind}, true))
	return out


static func make(what: Dictionary, how_tall: float = 1.0) -> FxCloth:
	var c := FxCloth.new()
	c.data = (KINDS[what.kind] as Dictionary).merged(what, true)
	c.tall = how_tall
	for id: String in ["ramp", "lining"]:
		if what.has(id):
			c.set(id, FxStyle.ramp(what[id]))
	if c.data.get("far", false):
		c.ramp = PackedColorArray([c.ramp[0], c.ramp[0], c.ramp[1], c.ramp[2]])
		c.lining = PackedColorArray([c.lining[0], c.lining[0], c.lining[1], c.lining[1]])
	for i in c.data.bands.size():
		var r := FxRope.make(c.data.merged({"kind": "tail", "end": "", "long": c.data.long * (1.0 - 0.1 * (i % 2))}, true), how_tall)
		r.visible = false              # only its movement is used
		c.add_child(r)
		c.ropes.append(r)
	return c


func kick(v: Vector2) -> void:
	for r in ropes:
		r.kick(v)


func step(root: Vector2, looks: int, ground: float = INF) -> void:
	for i in ropes.size():
		ropes[i].step(root + Vector2(float(data.bands[i]) * looks, 0) * tall, looks, ground)
	queue_redraw()


## How far the lining lies beside the outside at the end of a band.
func under(r: FxRope) -> Vector2:
	var way := (r.p[-1] - r.p[0]).normalized()
	var fast := minf((r.p[-1] - r._old[-1]).length() * 0.5, 1.0)
	return Vector2(-way.y * r.side, -way.x * r.side) * float(data.shows) * tall * (0.75 + 0.45 * fast)


func _draw() -> void:
	if ropes[0].p.is_empty():
		return
	for r in ropes:
		var line := FxInk.smooth(r.p, 4)
		var by := under(r)
		for i in line.size():
			line[i] += by * i / (line.size() - 1)
		FxRope.ribbon(_ink, line, r.half, lining, r.side)
	for r in ropes:
		var line := FxInk.smooth(r.p, 4)
		FxRope.ribbon(_ink, line, r.half, ramp, r.side)
	_ink.flush(self)

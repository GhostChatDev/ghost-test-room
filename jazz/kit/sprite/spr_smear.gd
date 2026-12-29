class_name SprSmear
extends RefCounted
## The streak that a blade leaves in the eye. It is drawn on the way that the blade of the baked pictures really goes, so it ends
## at the blade of the picture that is shown, never floats beside it, and is not there before the blow counts.
##   SprSmear.draw(self, art, "sword_1", step, active, facing < 0, {"rim": Color("#ffb45a")})      in _draw; 0,0 are the feet
## `step` counts from the first step that hits, `active` is how many steps hit. While a hit stops the time, ask for the same step again.
## The sheet must know its ways: kit/sprite/tools/bake.gd writes them ("ways" in the JSON), SprBake.ways() for a baker of your own.

const STYLE: Dictionary = {
	"colour": Color.WHITE,          # of the edge that the tip drew
	"rim": Color("#ffb45a"),        # behind it, and all of it at the end
	"long": 1.12,                   # how far out it goes: 1 is the tip. More only for a blow that reaches farther than its blade
	"wide": 0.8,                    # how much of the blade leaves a streak, from the tip inwards
	"stab": false,                  # true: a lens on the line of the tip. A cut that is seen from its edge gets one by itself
	"thin": 0.14,                   # of the lens, in heights of the body
	"from": 0.3,                    # where it begins between the first picture of the wind-up (0) and the contact (1)
	"last": 5,                      # steps after the blow until it is gone
	"at": Vector2.ZERO,             # the feet
}
const PARTS: int = 14
const CLEAR: float = 2.5            # px between the streak and the blade of the picture
const FLAT: float = 0.35            # a cut that swept less than this part of (blade x blade) shows only its edge


## How long it is seen, in steps from the contact.
static func steps(active: int, style: Dictionary = {}) -> int:
	return active + int(style.get("last", STYLE.last))


static func draw(on: CanvasItem, art: SprSheet, clip: String, step: int, active: int, left: bool = false, style: Dictionary = {}) -> void:
	var s := STYLE.merged(style, true)
	var band := shape(art, clip, step, active, s)
	if band.is_empty():
		return
	var gone := float(step) / steps(active, s)
	var tones: Array[Color] = [s.rim, s.colour]
	if gone > 0.75:
		tones = [(s.rim as Color).darkened(0.3), Color.TRANSPARENT]
	elif gone > 0.5:
		tones = [(s.rim as Color).darkened(0.2), s.rim]
	elif gone > 0.3:
		tones[1] = (s.colour as Color).lerp(s.rim, 0.35)
	var turn := Vector2(-1.0 if left else 1.0, 1.0)
	for layer in 2:
		if tones[layer].a <= 0.0:
			continue
		for i in PARTS:
			var corners: Array[Vector2] = []
			for p: PackedVector2Array in [band[i], band[i + 1]]:
				corners.append(s.at + p[0] * turn)
				corners.append(s.at + p[0].lerp(p[1], 1.0 if layer == 0 else 0.58) * turn)
			_three(on, corners[0], corners[2], corners[3], tones[layer])
			_three(on, corners[0], corners[3], corners[1], tones[layer])


## The streak without its colours: PARTS + 1 pairs [outer, inner], px from the feet, looking right; the last pair is at the blade.
static func shape(art: SprSheet, clip: String, step: int, active: int, style: Dictionary = {}) -> Array[PackedVector2Array]:
	var s := STYLE.merged(style, true)
	if step < 0 or step >= steps(active, s) or not art.ways.has(clip):
		return []
	var gone := float(step) / steps(active, s)
	var head := art.place(clip, "active", clampf(step / maxf(active - 1, 1), 0.0, 1.0))   # of the picture that is shown now
	var tail := lerpf(lerpf(art.ways[clip][0][0], 0.0, s.from), head, 0.7 * gone)            # it follows, but stays a long, thin line
	var tip := art.blade(clip, head)[0]
	var end := head                                                                          # the blade itself stays to be seen
	while end > tail and art.blade(clip, end)[0].distance_to(tip) < CLEAR:
		end = maxf(end - 0.02, tail)
	while end < head and art.blade(clip, end + 0.001)[0].distance_to(tip) > CLEAR:
		end += 0.001
	var blades: Array[PackedVector2Array] = []
	var field := 0.0
	var steel := 0.0
	var when := _even(art.ways[clip], tail, end)
	for i in PARTS + 1:
		blades.append(art.blade(clip, when[i]))
		steel = maxf(steel, blades[i][0].distance_to(blades[i][1]))
		if i > 0:
			field += absf((blades[i][0] - blades[i - 1][1]).cross(blades[i][1] - blades[i - 1][0])) * 0.5
	if field > steel * steel * FLAT and not s.stab:
		return _band(blades, s, gone)
	return _lens(blades, s, gone, s.thin * art.height_px)


## PARTS + 1 moments between two, with the same way of the tip between each: a fast turn is as round as a slow one.
static func _even(way: Array, from: float, to: float) -> PackedFloat32Array:
	var at := PackedFloat32Array([from])
	var far := PackedFloat32Array([0.0])
	for i in way.size() - 1:
		var a: Array = way[i]
		var b: Array = way[i + 1]
		var part: float = (minf(b[0], to) - maxf(a[0], from)) / (b[0] - a[0])
		if part <= 0.0:
			continue
		var steel_a := Vector2(a[1] - a[3], a[2] - a[4])
		var steel_b := Vector2(b[1] - b[3], b[2] - b[4])
		at.append(minf(b[0], to))
		far.append(far[-1] + part * (absf(steel_a.angle_to(steel_b)) * steel_b.length() + Vector2(a[3], a[4]).distance_to(Vector2(b[3], b[4])) + 0.1))
	var out := PackedFloat32Array()
	var i := 0
	for n in PARTS + 1:
		var goal := far[-1] * n / PARTS
		while i < far.size() - 2 and far[i + 1] < goal:
			i += 1
		out.append(lerpf(at[i], at[i + 1], (goal - far[i]) / (far[i + 1] - far[i])) if far.size() > 1 else from)
	return out


## A cut that shows its face: the field that the blade swept, narrow where it began.
static func _band(blades: Array[PackedVector2Array], s: Dictionary, gone: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for i in PARTS + 1:
		var steel := blades[i][0] - blades[i][1]
		out.append(PackedVector2Array([blades[i][1] + steel * float(s.long), blades[i][0] - steel * float(s.wide) * pow(float(i) / PARTS, 0.6) * (1.0 - gone)]))
	return out


## A stab, or a cut that goes round the body and is seen from its edge: a lens over the line of the tip, straight on the side of the blade.
static func _lens(blades: Array[PackedVector2Array], s: Dictionary, gone: float, thin: float) -> Array[PackedVector2Array]:
	var ends: Array[Vector2] = []            # the two places of the tip that lie farthest from each other
	for b in blades:
		if ends.size() < 2:
			ends.append(b[0])
		else:
			for i in 2:
				if ends[1 - i].distance_to(b[0]) > ends[0].distance_to(ends[1]):
					ends[i] = b[0]
	if ends[0].distance_to(blades[0][1]) > ends[1].distance_to(blades[0][1]):
		ends.reverse()                       # it is thickest near the tip, not near the body
	var from := ends[0].lerp(ends[1], 0.3 * gone)
	var to := ends[1]
	var out: Array[PackedVector2Array] = []
	var up := (to - from).orthogonal().normalized()
	up *= -1.0 if up.y > 0.0 else 1.0
	to = from + (to - from) * float(s.long)
	for i in PARTS + 1:
		var k := float(i) / PARTS
		var line := from.lerp(to, k) + up * 2.0          # beside the steel, not on it
		out.append(PackedVector2Array([line + up * thin * (1.0 - gone) * sin(PI * pow(k, 1.4)), line]))
	return out


static func _three(on: CanvasItem, a: Vector2, b: Vector2, c: Vector2, colour: Color) -> void:
	if absf((b - a).cross(c - a)) > 0.4:            # a sliver without area draws a stray line
		on.draw_primitive([a, b, c], [colour, colour, colour], [])

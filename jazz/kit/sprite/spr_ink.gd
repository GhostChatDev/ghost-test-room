class_name SprInk
extends RefCounted
## Turns rendered pictures of a body into one hand-made looking frame: votes big pixels out of small ones, puts them
## in the colours of a palette, shades in three steps, draws an inner line where one part lies before another, takes
## away lonely pixels and puts a dark line in the body's own colours round it.
## Colours are decided for the whole sheet before the first frame (Plan), so nothing flickers between frames.

const NEAR: float = 0.055          # colours closer than this (Oklab) are one paint
const SPECK: int = 7              # px; see _specks
const COVER: float = 0.42          # part of a pixel that must be body
const SMALL: float = 0.035         # a paint with less of the body than this is a detail (eyes, buckle) ...
const DETAIL: float = 2.2          # ... and counts this much more when a pixel is decided
const LIGHT_FROM: float = 0.80     # facing the light more than this = light, less than SHADE_BELOW = shade
const SHADE_BELOW: float = 0.34
const DEEP_BELOW: float = -0.02    # with 4 steps of shading: less than this = deep shade
const LIGHT: Vector3 = Vector3(0.38, 0.80, 0.46)   # in the picture: from above, a little from the side it faces
const LINE_GAP: float = 0.085      # m between two depths that makes an inner line


## One frame as rendered, cut to the body. `scale` small pixels make one big one.
class Raw:
	var clip: String
	var phase: String
	var t: float = 0.0               # its place 0..1 in the phase
	var scale: int
	var size: Vector2i               # in big pixels
	var pivot: Vector2i              # the feet, in big pixels from the top left corner; may lie outside
	var paint: PackedByteArray       # RGBA of the plain colours, size * scale
	var shape: PackedByteArray       # RGBA: normal x, normal y, depth, unused
	var depth_span: float = 8.0      # m from depth 0 to 255


## What is the same for all frames: which paint is which colour.
class Plan:
	var palette: PackedColorArray
	var paints: PackedColorArray = []
	var small: PackedByteArray = []       # 1 = detail
	var ramps: Array[PackedInt32Array] = []
	var paint_of: Dictionary = {}         # colour of 15 bits -> paint
	var steps: int = 3                    # of shading: 3, or 4 with a deep shade, for sprites of 80 px and more
	var cast: int = 0                     # px a near part throws its shadow down on what lies behind it, 0 = none
	var speck: int = SPECK                # px; loose islands smaller than this go away


## Looks at all frames and decides. `palette`: 16 colours, or empty to make one for this body.
static func plan(frames: Array[Raw], palette: PackedColorArray, colours: int = SprPalette.SIZE, steps: int = 3, cast: int = 0, speck: int = SPECK) -> Plan:
	var amount := {}
	for f in frames:
		var data := f.paint.to_int32_array()
		for i in range(0, data.size(), 3):
			var c := data[i]
			if c & 0xff000000 != 0:
				var key := (c & 0xf8) >> 3 | (c & 0xf800) >> 6 | (c & 0xf80000) >> 9
				amount[key] = amount.get(key, 0) + 1
	var keys := amount.keys()
	keys.sort_custom(func(a: int, b: int) -> bool: return a < b if amount[a] == amount[b] else amount[a] > amount[b])
	var p := Plan.new()
	var labs: Array[Vector3] = []
	var weights: PackedFloat32Array = []
	var all := 0.0
	for key: int in keys:
		var c := Color8(_wide(key & 31), _wide(key >> 5 & 31), _wide(key >> 10 & 31))
		var v := SprPalette.lab(c)
		var found := -1
		var best := NEAR
		for i in labs.size():
			var d := labs[i].distance_to(v)
			if d < best:
				best = d
				found = i
		if found < 0:
			found = labs.size()
			labs.append(v)
			p.paints.append(c)
			weights.append(0.0)
		p.paint_of[key] = found
		weights[found] += amount[key]
		all += amount[key]
	for w in weights:
		p.small.append(1 if w / all < SMALL else 0)
	p.palette = palette if not palette.is_empty() else SprPalette.of_figure(p.paints, weights, colours, steps)
	p.steps = steps
	p.cast = cast
	p.speck = speck
	for c in p.paints:
		p.ramps.append(SprPalette.ramp(p.palette, c))
	return p


## One finished frame: a list of palette places + 1 (0 = empty), one pixel bigger on every side for the outline.
## inner: 0 no inner lines, 1 in the shade colour, 2 in the line colour.
static func frame(f: Raw, p: Plan, inner: int = 2, outline: bool = true) -> PackedByteArray:
	var w := f.size.x
	var h := f.size.y
	var paint := PackedInt32Array()
	var tone := PackedByteArray()
	var depth := PackedFloat32Array()
	paint.resize(w * h)
	paint.fill(-1)
	tone.resize(w * h)
	depth.resize(w * h)
	var light := LIGHT.normalized()
	var many := p.paints.size()
	var votes := PackedFloat32Array()
	var glow := PackedFloat32Array()
	votes.resize(many)
	glow.resize(many)
	var row := w * f.scale
	var need := COVER * f.scale * f.scale
	for y in h:
		for x in w:
			votes.fill(0.0)
			glow.fill(0.0)
			var inside := 0
			var far := 0.0
			for sy in f.scale:
				var i := ((y * f.scale + sy) * row + x * f.scale) * 4
				for sx in f.scale:
					if f.paint[i + 3] > 127:
						var key := f.paint[i] >> 3 | (f.paint[i + 1] >> 3) << 5 | (f.paint[i + 2] >> 3) << 10
						var k: int = p.paint_of.get(key, 0)
						var nx := f.shape[i] / 127.5 - 1.0
						var ny := f.shape[i + 1] / 127.5 - 1.0
						var facing := nx * light.x + ny * light.y + sqrt(maxf(0.0, 1.0 - nx * nx - ny * ny)) * light.z
						votes[k] += 1.0
						glow[k] += facing
						inside += 1
						far += f.shape[i + 2]
					i += 4
			if inside < need:
				continue
			var best := 0.0
			var won := 0
			for k in many:
				var v := votes[k] * (DETAIL if p.small[k] == 1 else 1.0)
				if v > best:
					best = v
					won = k
			var at := y * w + x
			var g := glow[won] / votes[won]
			paint[at] = won
			tone[at] = 3 if g > LIGHT_FROM else 4 if g < DEEP_BELOW and p.steps > 3 else 1 if g < SHADE_BELOW else 2
			depth[at] = far / inside / 255.0 * f.depth_span
	_specks(paint, w, h, p.speck)
	_calm(tone, paint, w, h)
	if p.cast > 0:
		_cast(tone, paint, depth, w, h, p)
	if inner > 0:
		var before := tone.duplicate()
		for y in h:
			for x in w:
				var at := y * w + x
				if paint[at] < 0:
					continue
				for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var q := at + d.y * w + d.x
					if x + d.x < 0 or x + d.x >= w or y + d.y < 0 or y + d.y >= h or paint[q] < 0:
						continue
					if depth[at] - depth[q] > LINE_GAP:      # the one behind gets the line
						tone[at] = 0 if inner == 2 else mini(before[at], 1)
	var bw := w + 2
	var out := PackedByteArray()
	out.resize(bw * (h + 2))
	for y in h:
		for x in w:
			var at := y * w + x
			if paint[at] >= 0:
				out[(y + 1) * bw + x + 1] = p.ramps[paint[at]][tone[at]] + 1
	_lonely(out, paint, p, w, h)
	if outline:
		_outline(out, paint, p, w, h)
	return out


## Loose specks of fewer than `least` pixels go away: what is left of a ribbon that is thinner than a pixel.
static func _specks(paint: PackedInt32Array, w: int, h: int, least: int) -> void:
	var seen := PackedByteArray()
	seen.resize(w * h)
	for start in w * h:
		if paint[start] < 0 or seen[start] == 1:
			continue
		var island := PackedInt32Array([start])
		seen[start] = 1
		var i := 0
		while i < island.size():
			var x := island[i] % w
			var y := island[i] / w
			for yy in range(maxi(y - 1, 0), mini(y + 2, h)):
				for xx in range(maxi(x - 1, 0), mini(x + 2, w)):
					var q := yy * w + xx
					if paint[q] >= 0 and seen[q] == 0:
						seen[q] = 1
						island.append(q)
			i += 1
		if island.size() < least:
			for q in island:
				paint[q] = -1


## The shadow of a chin on the chest or of an arm on the body: one step darker where something nearer lies just above.
static func _cast(tone: PackedByteArray, paint: PackedInt32Array, depth: PackedFloat32Array, w: int, h: int, p: Plan) -> void:
	var darker: Array[int] = [0, 4 if p.steps > 3 else 1, 1, 2, 4]
	var old := tone.duplicate()
	for y in h:
		for x in w:
			var at := y * w + x
			if paint[at] < 0 or p.small[paint[at]] == 1:
				continue
			for k in range(1, p.cast + 1):
				var up := at - k * w - (k + 1) / 2     # the light comes from above, a little from the side it faces
				if y - k < 0 or x - (k + 1) / 2 < 0 or paint[up] < 0:
					continue
				if depth[at] - depth[up] > LINE_GAP * 0.7:
					tone[at] = darker[old[at]]
					break


## A tone that stands alone between four others of the same paint takes theirs.
static func _calm(tone: PackedByteArray, paint: PackedInt32Array, w: int, h: int) -> void:
	for turn in 2:
		var old := tone.duplicate()
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var at := y * w + x
				if paint[at] < 0:
					continue
				var same := 0
				var other := 0
				var count := 0
				for q: int in [at - 1, at + 1, at - w, at + w]:
					if paint[q] == paint[at]:
						count += 1
						if old[q] == old[at]:
							same += 1
						else:
							other = old[q]
				if same == 0 and count >= 2:
					tone[at] = other


## Single pixels of another colour in a flat place are dirt, unless they are a detail such as an eye.
static func _lonely(out: PackedByteArray, paint: PackedInt32Array, p: Plan, w: int, h: int) -> void:
	var bw := w + 2
	var old := out.duplicate()
	for y in h:
		for x in w:
			var c := paint[y * w + x]
			var at := (y + 1) * bw + x + 1
			var around := [old[at - 1], old[at + 1], old[at - bw], old[at + bw]]
			if c < 0:
				if around.count(0) == 0:
					out[at] = around[0]              # a hole of one pixel is closed
				continue
			if around.count(0) == 4:
				out[at] = 0                          # a crumb in the air goes away
			elif p.small[c] == 0 and not around.has(old[at]):
				var best := 0
				for a: int in around:
					if a != 0 and around.count(a) > around.count(best) * (0 if best == 0 else 1):
						best = a
				if best != 0 and around.count(best) >= 3:
					out[at] = best


static func _outline(out: PackedByteArray, paint: PackedInt32Array, p: Plan, w: int, h: int) -> void:
	var bw := w + 2
	var body := out.duplicate()
	for y in h + 2:
		for x in bw:
			var at := y * bw + x
			if body[at] != 0:
				continue
			# The line takes the dark tone of the part it touches: first below it, then beside it, then above.
			for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				var n := Vector2i(x, y) + d
				if n.x < 1 or n.y < 1 or n.x > w or n.y > h or body[n.y * bw + n.x] == 0:
					continue
				var k := paint[(n.y - 1) * w + n.x - 1]
				if k >= 0:
					out[at] = p.ramps[k][0] + 1
					break


static func image(cells: PackedByteArray, width: int, palette: PackedColorArray) -> Image:
	var data := PackedByteArray()
	data.resize(cells.size() * 4)
	for i in cells.size():
		if cells[i] > 0:
			data.encode_u32(i * 4, palette[cells[i] - 1].to_abgr32())
	return Image.create_from_data(width, cells.size() / width, false, Image.FORMAT_RGBA8, data)


static func _wide(five: int) -> int:
	return five << 3 | five >> 2

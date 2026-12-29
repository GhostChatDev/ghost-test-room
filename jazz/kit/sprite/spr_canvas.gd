class_name SprCanvas
extends RefCounted
## A picture of palette places to paint backgrounds and tiles on: every colour is a number 0..15 of one palette, so
## nothing can leave the palette. Runs round from right to left, so a layer can scroll for ever. Sizes in px.

const NONE: int = -1
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]   # ordered dots, 4 x 4

var w: int
var h: int
var px: PackedByteArray = []             # palette place + 1, 0 = empty
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var solid_sides: bool = false            # true: does not run round (tiles)


func _init(width: int, height: int, p_seed: int = 1) -> void:
	w = width
	h = height
	px.resize(w * h)
	rng.seed = p_seed


func put(x: int, y: int, c: int) -> void:
	if y >= 0 and y < h and (not solid_sides or (x >= 0 and x < w)):
		px[y * w + posmod(x, w)] = c + 1


func at(x: int, y: int) -> int:
	return px[y * w + posmod(x, w)] - 1 if y >= 0 and y < h else NONE


## Is this pixel painted when only `part` (0..1) of an area is?
static func dot(x: int, y: int, part: float) -> bool:
	return part * 16.0 > BAYER[(y & 3) * 4 + (x & 3)] + 0.5


func rect(x: int, y: int, wide: int, high: int, c: int) -> void:
	for yy in range(maxi(y, 0), mini(y + high, h)):
		for xx in range(x, x + wide):
			put(xx, yy, c)


func dots(x: int, y: int, wide: int, high: int, c: int, part: float) -> void:
	for yy in range(maxi(y, 0), mini(y + high, h)):
		for xx in range(x, x + wide):
			if dot(xx, yy, part):
				put(xx, yy, c)


## Bands of colour from top to bottom that run into each other in dots. flat = part of a band without dots.
func sky(y0: int, y1: int, colors: Array, flat: float = 0.35) -> void:
	for y in range(maxi(y0, 0), mini(y1, h)):
		var v := float(y - y0) / maxi(y1 - y0, 1) * colors.size()
		var band := mini(int(v), colors.size() - 1)
		var part := clampf((v - band - flat) / (1.0 - flat), 0.0, 1.0) if band < colors.size() - 1 else 0.0
		for x in w:
			px[y * w + x] = (colors[band + 1] if dot(x, y, part) else colors[band]) + 1


func disc(cx: float, cy: float, r: float, c: int, squash: float = 1.0) -> void:
	for y in range(floori(cy - r * squash), ceili(cy + r * squash) + 1):
		var half := r * r - pow((y + 0.5 - cy) / squash, 2.0)
		if half > 0.0:
			for x in range(roundi(cx - sqrt(half)), roundi(cx + sqrt(half))):
				put(x, y, c)


## Light round a lamp, in dots that get rarer. Only on what is painted already unless `on_empty`.
func glow(cx: float, cy: float, r: float, c: int, strength: float = 0.7, on_empty: bool = true) -> void:
	for y in range(int(cy - r), int(cy + r) + 1):
		for x in range(int(cx - r), int(cx + r) + 1):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / r
			if d < 1.0 and dot(x, y, strength * (1.0 - d) * (1.0 - d * 0.5)) and (on_empty or at(x, y) != NONE):
				put(x, y, c)


func line(a: Vector2, b: Vector2, c: int, thick: int = 1) -> void:
	var n := maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		rect(roundi(p.x), roundi(p.y), thick, thick, c)


## A hanging rope or cable.
func rope(a: Vector2, b: Vector2, sag: float, c: int, thick: int = 1) -> void:
	var last := a
	for i in range(1, 17):
		var t := i / 16.0
		var p := a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t))
		line(last, p, c, thick)
		last = p


func poly(points: Array, c: int) -> void:
	var top := INF
	var low := -INF
	for p: Vector2 in points:
		top = minf(top, p.y)
		low = maxf(low, p.y)
	for y in range(maxi(0, floori(top)), mini(h, ceili(low) + 1)):
		var cuts: Array[float] = []
		for i in points.size():
			var a: Vector2 = points[i]
			var b: Vector2 = points[(i + 1) % points.size()]
			if (a.y <= y + 0.5) != (b.y <= y + 0.5):
				cuts.append(a.x + (y + 0.5 - a.y) / (b.y - a.y) * (b.x - a.x))
		cuts.sort()
		for i in range(0, cuts.size() - 1, 2):
			for x in range(roundi(cuts[i]), roundi(cuts[i + 1])):
				put(x, y, c)


## A line of hills that meets itself at the end: heights in px for every x. waves = big shapes, rough = small ones.
func hills(high: float, waves: int, rough: float = 0.3) -> PackedInt32Array:
	var out := PackedInt32Array()
	var parts: Array[Vector3] = []
	for k in 6:
		parts.append(Vector3(waves * [1, 2, 3, 5, 9, 17][k] , rng.randf() * TAU, pow(rough, k) if k > 0 else 1.0))
	var raw := PackedFloat32Array()
	var low := INF
	var top := -INF
	for x in w:
		var v := 0.0
		for p in parts:
			v += sin(TAU * p.x * x / w + p.y) * p.z
		raw.append(v)
		low = minf(low, v)
		top = maxf(top, v)
	for v in raw:                 # the highest peak is `high`, the deepest valley 0: never cut flat
		out.append(roundi(high * (v - low) / maxf(top - low, 0.001)))
	return out


## Fills under a line of hills. edge = colour of the lit upper edge.
func fill_hills(base: int, line_of: PackedInt32Array, c: int, edge: int = NONE, edge_high: int = 1) -> void:
	for x in w:
		var y := base - line_of[x]
		rect(x, y, 1, h - y, c)
		if edge != NONE:
			rect(x, y, 1, edge_high, edge)


## A standing or lying round thing (pipe, column, trunk): colours from the lit side to the dark side, in dots.
func tube(x: int, y: int, wide: int, high: int, colors: Array, lying: bool = false) -> void:
	var across := high if lying else wide
	for yy in range(y, y + high):
		for xx in range(x, x + wide):
			var v := (float(yy - y if lying else xx - x) + 0.5) / across * colors.size()
			var band := mini(int(v), colors.size() - 1)
			var part := clampf((v - band - 0.5) * 1.6, 0.0, 1.0) if band < colors.size() - 1 else 0.0
			put(xx, yy, colors[band + 1] if dot(xx, yy, part) else colors[band])


## A wall of bricks: some a little lighter or darker, mortar between them, light on the upper edge of each.
func bricks(x: int, y: int, wide: int, high: int, bw: int, bh: int, face: int, light: int, mortar: int, other: int = NONE, holes: Callable = Callable()) -> void:
	for yy in range(y, y + high):
		var row := (yy - y) / bh
		for xx in range(x, x + wide):
			if holes.is_valid() and holes.call(xx, yy):
				continue
			var sx := xx - x + (bw / 2 if row % 2 == 1 else 0)
			var in_x := posmod(sx, bw)
			var in_y := (yy - y) % bh
			var kind := absi(hash(Vector2i(posmod(sx / bw, maxi(1, w / bw)), row))) % 12
			var c := face if kind > 0 or other == NONE else other
			if in_x == bw - 1 or in_y == bh - 1:
				c = mortar
			elif in_y == 0 and kind % 2 == 0 and in_x < bw - 2:
				c = light
			put(xx, yy, c)


## Leaves: many small tufts, lit from above, the lower ones before the upper ones. colors: dark, middle, light, brightest.
func leaves(cx: float, cy: float, rx: float, ry: float, colors: Array, tuft: float = 4.0, many: float = 1.0) -> void:
	var places: Array[Vector2] = []
	for i in int(rx * ry * 3.2 / (tuft * tuft) * many):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		places.append(Vector2(cx + cos(a) * r * rx, cy + sin(a) * r * ry))
	places.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for p in places:
		var up := clampf((cy + ry * 0.5 - p.y) / (ry * 1.5) + (cx - p.x) / rx * 0.18, 0.0, 1.0)     # 1 = at the top
		var r := tuft * rng.randf_range(0.7, 1.15)
		disc(p.x, p.y + 1, r, colors[0], 0.8)
		disc(p.x - 0.5, p.y, r * 0.85, colors[1] if up > 0.22 else colors[0], 0.75)
		if up > 0.42:
			disc(p.x - r * 0.25, p.y - r * 0.3, r * 0.5, colors[2], 0.7)
		if up > 0.74:
			put(roundi(p.x - r * 0.4), roundi(p.y - r * 0.55), colors[3])
			put(roundi(p.x - r * 0.4) + 1, roundi(p.y - r * 0.55), colors[3])


## Lines of text as in SprPaint; the key gives palette places.
func stamp(x: int, y: int, lines: Array, key: Dictionary) -> void:
	for yy in lines.size():
		for xx in (lines[yy] as String).length():
			var c: String = lines[yy][xx]
			if key.has(c):
				put(x + xx, y + yy, key[c])


func clear(x: int, y: int, wide: int, high: int) -> void:
	rect(x, y, wide, high, NONE)


## Changes colours inside an area: from -> to, by dots if part is less than 1.
func change(x: int, y: int, wide: int, high: int, map: Dictionary, part: float = 1.0) -> void:
	for yy in range(maxi(y, 0), mini(y + high, h)):
		for xx in range(x, x + wide):
			var c := at(xx, yy)
			if map.has(c) and dot(xx, yy, part):
				put(xx, yy, map[c])


func image(palette: PackedColorArray) -> Image:
	return SprInk.image(px, w, palette)

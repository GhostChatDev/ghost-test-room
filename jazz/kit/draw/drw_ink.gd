class_name DrwInk
extends RefCounted
## The pixel painter: a picture made of lit parts, back to front. A part is an outline with a round body: it is cut at 4 cells a pixel,
## lit by one lamp, squeezed to the 3 to 5 flat tones of its ramp and set as hard pixels. No blur, no noise, no half-clear edges.
##   var ink := DrwInk.new(176, 150)
##   ink.part([DrwInk.limb(hip, knee, 4.6, 3.0)], DrwInk.ramp(["#4b3560", "#8d7196", "#cdb5a9", "#f6e4c0"]), 3.6)
##   ink.outline()
##   ink.image().save_png("leg.png")
## A ramp goes from dark to light; its darkest tone is also the line where a nearer part lies over this one. Give shadows a colour of
## their own (towards blue or violet), never only a darker one. More words of part(): see WORDS.

const S: int = 4                                   # cells for a pixel
const LAMP: Vector3 = Vector3(0.62, -0.62, 0.48)   # from the front, above, a little towards the eye
const STEPS: Array[float] = [-0.18, 0.18, 0.52, 0.84]
const WORDS: Dictionary = {
	"lift": 0.0,              # added to the light: -0.4 for the far arm and leg
	"flat": null,             # a number: no round body, all of it this bright
	"steps": STEPS,           # from which light on the next tone begins
	"folds": [],              # [points, half width, change of light] of a crease
	"holes": [],              # outlines cut out again
	"seam": true,             # a dark line on what lies behind
	"need": 0.45,             # how much of a pixel must be covered
}

var size: Vector2i
var lamp: Vector3 = LAMP.normalized()
var line: int = Color("#170b20").to_abgr32()       # colour of outline()
var pixels: PackedInt32Array                       # 0 = nothing
var _used: Rect2i                                  # what outline() has to look at
var _dark: PackedInt32Array                        # darkest tone of the part that lies on top here


func _init(width: int, height: int) -> void:
	size = Vector2i(width, height)
	pixels.resize(width * height)
	_dark.resize(width * height)


static func ramp(colours: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: String in colours:
		out.append(Color(c).to_abgr32())
	return out


## Paints outlines (px, several are one part) with a body of round_ px: small = a blade, big = a ball.
func part(outlines: Array[PackedVector2Array], colours: PackedInt32Array, round_: float = 3.0, how: Dictionary = {}) -> void:
	var box := _box(outlines)
	if box.size.x <= 0 or box.size.y <= 0:
		return
	_used = box if not _used.has_area() else _used.merge(box)
	var w := box.size.x * S
	var h := box.size.y * S
	var at := box.position * S
	var cells := PackedByteArray()
	cells.resize(w * h)
	for o in outlines:
		_fill(cells, w, h, o, at, 1)
	for o: PackedVector2Array in how.get("holes", []):
		_fill(cells, w, h, o, at, 0)
	var limits := PackedFloat32Array(how.get("steps", STEPS))
	var tones := PackedByteArray()
	if how.get("flat") != null:
		tones.resize(w * h)
		tones.fill(_tone(how.flat, limits))
	else:
		var creases := PackedFloat32Array()
		for f: Array in how.get("folds", []):
			_crease(creases, w, h, f, at)
		tones = _light(cells, w, h, round_, how.get("lift", 0.0), creases, limits)
	_set_pixels(cells, tones, box, colours, how.get("seam", true), ceili(S * S * float(how.get("need", 0.45)) - 0.001))


## One pixel, for eyes and rivets. With `rows` a stamp of letters: stamp(["ab", ".a"], at, {"a": "#ffffff", ...}).
func dot(at: Vector2, colour: String) -> void:
	var p := Vector2i(at.floor())
	if Rect2i(Vector2i.ZERO, size).has_point(p):
		_used = Rect2i(p, Vector2i.ONE) if not _used.has_area() else _used.expand(p).expand(p + Vector2i.ONE)
		pixels[p.y * size.x + p.x] = Color(colour).to_abgr32()


func stamp(rows: Array, at: Vector2, colours: Dictionary) -> void:
	for y in rows.size():
		for x in (rows[y] as String).length():
			if colours.has(rows[y][x]):
				dot(at + Vector2(x, y), colours[rows[y][x]])


## A few white touches right beside the dark line, where the lamp falls: on edges that look up, and on long ones that look to the left. Before outline().
## An edge may climb or fall by one pixel from step to step; it needs `least` of them, gets a short touch near its beginning and, when it is long, a dot after it.
func touch(colour: String, least: int = 7) -> void:
	var white := Color(colour).to_abgr32()
	var old := pixels.duplicate()
	for down: bool in [false, true]:                    # along x (they look up), then along y (they look to the left)
		var from := _used.position.y if down else _used.position.x
		var to := mini(_used.end.y, size.y) if down else mini(_used.end.x, size.x)
		var low := maxi(_used.position.x if down else _used.position.y, 1)
		var high := mini(_used.end.x, size.x) if down else mini(_used.end.y, size.y)
		var open: Array[PackedInt32Array] = []             # edges that still go on, as places in `pixels`
		var last: PackedInt32Array = []
		for a in range(maxi(from, 0), to + 1):
			var found: Array[PackedInt32Array] = []
			var at: PackedInt32Array = []
			if a < to:
				for b in range(low, high):
					var i := a * size.x + b if down else b * size.x + a
					var before := 1 if down else size.x
					if old[i] == 0 or old[i - before] != 0 or i + before * 2 >= old.size() or old[i + before] == 0 or old[i + before * 2] == 0:
						continue
					var one: PackedInt32Array = []
					for k in last.size():
						if absi(last[k] - b) <= 1 and not open[k].is_empty():
							one = open[k]
							open[k] = PackedInt32Array()
							break
					one.append(i)
					found.append(one)
					at.append(b)
			for done in open:
				_touch(done, white, least + (4 if down else 0))
			open = found
			last = at


func _touch(edge: PackedInt32Array, white: int, least: int) -> void:
	var n := edge.size()
	if n < least:
		return
	var first := maxi(n / 6, 1)
	var many := clampi(n * 3 / 10, 2, 8)
	for i in range(first, first + many):
		pixels[edge[i]] = white
	if n > 14:
		pixels[edge[first + many + 1]] = white


## The dark line round everything. Last.
func outline() -> void:
	var old := pixels.duplicate()
	for y in range(maxi(_used.position.y - 1, 0), mini(_used.end.y + 1, size.y)):
		for x in range(maxi(_used.position.x - 1, 0), mini(_used.end.x + 1, size.x)):
			var i := y * size.x + x
			if old[i] == 0 and ((x > 0 and old[i - 1] != 0) or (x < size.x - 1 and old[i + 1] != 0) or (y > 0 and old[i - size.x] != 0) or (y < size.y - 1 and old[i + size.x] != 0)):
				pixels[i] = line


func image() -> Image:
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, pixels.to_byte_array())


# --- outlines ---------------------------------------------------------------------------------------------------------------------

## A smooth line through the points, n steps from one to the next.
static func spline(points: PackedVector2Array, n: int = 10) -> PackedVector2Array:
	var last := points.size() - 1
	if last < 2:
		return points
	var out := PackedVector2Array()
	for i in last:
		var b := points[i]
		var c := points[i + 1]
		var a := points[i - 1] if i > 0 else b * 2.0 - c
		var d := points[i + 2] if i + 2 <= last else c * 2.0 - b
		for k in n:
			var t := float(k) / n
			out.append(0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t))
	out.append(points[last])
	return out


## A band along a smooth line; the half widths are spread evenly over it. For tails, hair, coats.
static func ribbon(points: PackedVector2Array, widths: Array, n: int = 10) -> PackedVector2Array:
	var c := spline(points, n)
	var last := c.size() - 1
	var out := PackedVector2Array()
	out.resize(c.size() * 2)
	for i in c.size():
		var way := (c[mini(i + 1, last)] - c[maxi(i - 1, 0)]).normalized()
		var u := float(i) / last * (widths.size() - 1)
		var k := mini(int(u), widths.size() - 2)
		var side := Vector2(-way.y, way.x) * lerpf(widths[k], widths[k + 1], u - k)
		out[i] = c[i] + side
		out[last * 2 + 1 - i] = c[i] - side
	return out


## A limb from a to b that gets thinner, with a muscle on one side.
static func limb(a: Vector2, b: Vector2, wide_a: float, wide_b: float, muscle: float = 0.0, where: float = 0.35) -> PackedVector2Array:
	var way := (b - a) / maxf((b - a).length(), 0.001)
	var side := Vector2(-way.y, way.x)
	var middle := lerpf(wide_a, wide_b, where)
	var out := spline(PackedVector2Array([a + side * wide_a - way * wide_a * 0.3, a + (b - a) * where + side * (middle + muscle), b + side * wide_b + way * wide_b * 0.2]), 5)
	out.append_array(spline(PackedVector2Array([b - side * wide_b + way * wide_b * 0.2, a + (b - a) * where - side * middle, a - side * wide_a - way * wide_a * 0.3]), 5))
	return out


static func circle(middle: Vector2, radius: float, narrow: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 20:
		out.append(middle + Vector2(cos(i * PI / 10.0) * radius * narrow, sin(i * PI / 10.0) * radius))
	return out


## The middle joint of a limb of two bones from a to b. bend 1 or -1: to which side it bends.
static func knee(a: Vector2, b: Vector2, first: float, second: float, bend: float) -> Vector2:
	var way := (b - a) / maxf((b - a).length(), 0.001)
	var far := clampf((b - a).length(), absf(first - second) + 0.01, first + second - 0.01)
	var k := (first * first - second * second + far * far) / (2.0 * far)
	return a + way * k + Vector2(-way.y, way.x) * sqrt(maxf(0.0, first * first - k * k)) * bend


# --- the work ---------------------------------------------------------------------------------------------------------------------

## The pixels a part can reach, two more on each side, inside the picture.
func _box(outlines: Array[PackedVector2Array]) -> Rect2i:
	var low := Vector2(INF, INF)
	var high := -low
	for o in outlines:
		for p in o:
			low = low.min(p)
			high = high.max(p)
	if low.x == INF:
		return Rect2i()
	var from := (Vector2i(low.floor()) - Vector2i(2, 2)).clamp(Vector2i.ZERO, size)
	return Rect2i(from, (Vector2i(high.floor()) + Vector2i(3, 3)).clamp(Vector2i.ZERO, size) - from)


## Sets the cells inside an outline, row by row.
static func _fill(cells: PackedByteArray, w: int, h: int, o: PackedVector2Array, at: Vector2i, to: int) -> void:
	var n := o.size()
	var p: Array[Vector2i] = []
	var low := 1 << 30
	var high := -low
	for q in o:
		p.append(Vector2i(int(q.x * S), int(q.y * S)) - at)
		low = mini(low, p[-1].y)
		high = maxi(high, p[-1].y)
	var cuts: Array[PackedFloat32Array] = []
	for y in high - low + 1:
		cuts.append(PackedFloat32Array())
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		if a.y == b.y:
			if a.y >= 0 and a.y < h:
				for x in range(maxi(mini(a.x, b.x), 0), mini(maxi(a.x, b.x), w - 1) + 1):
					cells[a.y * w + x] = to
			continue
		if a.y > b.y:
			var c := a
			a = b
			b = c
		var slope := float(b.x - a.x) / (b.y - a.y)
		for y in range(a.y, b.y + 1):
			cuts[y - low].append(a.x + (y - a.y) * slope)
		if b.y < high:
			cuts[b.y - low].append(b.x)
	for y in range(maxi(low, 0), mini(high, h - 1) + 1):
		var row := cuts[y - low]
		row.sort()
		for i in range(1, row.size(), 2):
			for k in range(maxi(floori(row[i - 1] + 0.5), 0) + y * w, mini(ceili(row[i] - 0.5), w - 1) + 1 + y * w):
				cells[k] = to


## The tone of every cell: how far it is from the edge gives the round body, its slope and the lamp give the light.
func _light(cells: PackedByteArray, w: int, h: int, round_: float, lift: float, creases: PackedFloat32Array, limits: PackedFloat32Array) -> PackedByteArray:
	var most := ceili(round_ * S)
	var top := most * most
	# Height by the square of the distance from the edge, in cells.
	var high_at := PackedFloat32Array()
	high_at.resize(top + 1)
	for d in top + 1:
		var t := 1.0 - minf(sqrt(d) / S / round_, 1.0)
		high_at[d] = round_ * sqrt(1.0 - t * t) * S
	var spans := PackedInt32Array()                # first inner cell of each piece of a row, and the first behind it
	var i := cells.find(1)
	while i >= 0:
		var x := i % w
		if x > 0 and x < w - 1:
			var end := cells.find(0, i)
			end = mini(end if end >= 0 else w * h, i - x + w - 1)
			spans.append(i)
			spans.append(end)
			i = end - 1
		i = cells.find(1, i + 1)
	var up := PackedInt32Array()                   # square of the distance to the edge, only up and down
	var down := PackedInt32Array()
	up.resize(w * h)
	down.resize(w * h)
	for s in range(0, spans.size(), 2):
		for k in range(spans[s], spans[s + 1]):
			up[k] = up[k - w] + 1 if k >= w else 1
	for s in range(spans.size() - 2, -1, -2):
		for k in range(spans[s], spans[s + 1]):
			down[k] = down[k + w] + 1 if k + w < w * h else 1
			var one := mini(mini(up[k], down[k]), most)
			up[k] = one * one
	# In each row the lowest sum of up and the square of the way sideways, by the lower envelope of parabolas.
	var z := PackedFloat32Array()
	z.resize(w * h)
	var low_at := PackedInt32Array()
	var low_from := PackedInt32Array()
	low_at.resize(w + 2)
	low_from.resize(w + 2)
	for s in range(0, spans.size(), 2):
		var row := spans[s] - spans[s] % w
		var from := spans[s] - row
		var x := spans[s + 1] - row
		var k := 0
		low_at[0] = from - 1
		low_from[0] = from - 1
		for q in range(from, x + 1):
			var f := up[row + q] + q * q if q < x else q * q
			var cut := 0
			while true:
				var p := low_at[k]
				var fp := up[row + p] + p * p if p >= from else p * p
				cut = (f - fp) / (2 * (q - p)) + 1 if f > fp else -((fp - f) / (2 * (q - p)))
				if cut > low_from[k] or k == 0:
					break
				k -= 1
			if cut <= x:
				k += 1
				low_at[k] = q
				low_from[k] = maxi(cut, from)
		var at := 0
		for q in range(from, x):
			while at < k and low_from[at + 1] <= q:
				at += 1
			var p := low_at[at]
			z[row + q] = high_at[mini(top, (up[row + p] if p >= from else 0) + (q - p) * (q - p))]
	# Softened over 5 x 5 cells; its slope is a difference of sums.
	var sums := PackedFloat32Array()
	var steps := PackedFloat32Array()
	sums.resize(w * h)
	steps.resize(w * h)
	for s in range(0, spans.size(), 2):
		for k in range(maxi(spans[s] - 2, 3), mini(spans[s + 1] + 2, w * h - 3)):
			var inner := z[k - 2] + z[k + 2]
			sums[k] = inner + z[k - 1] + z[k] + z[k + 1]
			steps[k] = z[k + 3] + z[k + 2] - z[k - 2] - z[k - 3]
	var tones := PackedByteArray()
	tones.resize(w * h)
	var w2 := w * 2
	var w3 := w * 3
	var bright := lamp.z
	var lx := lamp.x / 50.0
	var ly := lamp.y / 50.0
	var many := limits.size()
	var folded := not creases.is_empty()
	for s in range(0, spans.size(), 2):
		for k in range(spans[s], spans[s + 1]):
			if k < w3 or k >= w * h - w3:
				continue
			var gx := steps[k - w2] + steps[k - w] + steps[k] + steps[k + w] + steps[k + w2]
			var gy := sums[k + w3] + sums[k + w2] - sums[k - w2] - sums[k - w3]
			var lit := (bright - gx * lx - gy * ly) / sqrt((gx * gx + gy * gy) * 0.0004 + 1.0) + lift
			if folded:
				lit += creases[k]
			var t := 0
			while t < many and lit >= limits[t]:
				t += 1
			tones[k] = t
	return tones


static func _tone(lit: float, limits: PackedFloat32Array) -> int:
	var t := 0
	while t < limits.size() and lit >= limits[t]:
		t += 1
	return t


## Adds the change of light of a fold to the cells nearer than its half width.
static func _crease(creases: PackedFloat32Array, w: int, h: int, fold: Array, at: Vector2i) -> void:
	if creases.is_empty():
		creases.resize(w * h)
	var line_ := spline(PackedVector2Array(fold[0]), 8)
	var near: float = float(fold[1]) * S
	var seen := {}
	for i in line_.size() - 1:
		var a := line_[i] * S - Vector2(at)
		var way := line_[i + 1] * S - Vector2(at) - a
		var long := maxf(way.length_squared(), 0.00001)
		var low := (a.min(a + way) - Vector2(near, near)).floor()
		var high := (a.max(a + way) + Vector2(near, near)).ceil()
		for y in range(maxi(int(low.y), 0), mini(int(high.y), h - 1) + 1):
			for x in range(maxi(int(low.x), 0), mini(int(high.x), w - 1) + 1):
				var p := Vector2(x, y) - a
				if (p - way * clampf(p.dot(way) / long, 0.0, 1.0)).length_squared() < near * near:
					seen[y * w + x] = true
	for i: int in seen:
		creases[i] += fold[2]


## Cells become pixels: covered enough = there, its tone is the mean one, a lone tone joins its neighbours.
func _set_pixels(cells: PackedByteArray, tones: PackedByteArray, box: Rect2i, colours: PackedInt32Array, seam: bool, need: int) -> void:
	var w := box.size.x
	var h := box.size.y
	var cw := w * S
	var there := PackedByteArray()                 # tone + 1, 0 = not there
	there.resize(w * h)
	for y in h:
		for x in w:
			var i := y * S * cw + x * S                # four cells at a time: each is a byte, 1 if it is there
			var c0 := cells.decode_u32(i)
			var c1 := cells.decode_u32(i + cw)
			var c2 := cells.decode_u32(i + cw * 2)
			var c3 := cells.decode_u32(i + cw * 3)
			if c0 | c1 | c2 | c3 == 0:
				continue
			var count := (c0 + c1 + c2 + c3) * 0x01010101 >> 24 & 255                # the four bytes added up
			var sum := ((tones.decode_u32(i) & c0 * 255) + (tones.decode_u32(i + cw) & c1 * 255) + (tones.decode_u32(i + cw * 2) & c2 * 255)
				+ (tones.decode_u32(i + cw * 3) & c3 * 255)) * 0x01010101 >> 24 & 255
			if count >= need:
				var t := (sum * 2 + count) / (count * 2)
				if t % 2 == 1 and (sum * 2 + count) % (count * 2) == 0:       # exactly between two: the even one
					t -= 1
				there[y * w + x] = mini(t, colours.size() - 1) + 1
	for turn in 2:
		for y in range(1, h - 1):
			for i in range(y * w + 1, y * w + w - 1):
				var own := there[i]
				if own == 0:
					continue
				var a := there[i - w]
				var b := there[i + w]
				var c := there[i - 1]
				var d := there[i + 1]
				if own != a and own != b and own != c and own != d and a + b + c + d > 0:
					there[i] = _most(a, b, c, d)
	var dark := colours[0]
	for y in h:
		var to := (y + box.position.y) * size.x + box.position.x
		for x in w:
			var i := y * w + x
			if there[i]:
				pixels[to + x] = colours[there[i] - 1]
			elif seam and pixels[to + x] != 0 and ((x > 0 and there[i - 1]) or (x < w - 1 and there[i + 1]) or (y > 0 and there[i - w]) or (y < h - 1 and there[i + w])):
				pixels[to + x] = _dark[to + x]
	for i in w * h:
		if there[i]:
			_dark[(i / w + box.position.y) * size.x + box.position.x + i % w] = dark


## The commonest of the four that is there; of two equally common the darker one.
static func _most(a: int, b: int, c: int, d: int) -> int:
	var best := 0
	var often := 0
	for v: int in [a, b, c, d]:
		if v > 0:
			var n := int(a == v) + int(b == v) + int(c == v) + int(d == v)
			if n > often or (n == often and v < best):
				best = v
				often = n
	return best

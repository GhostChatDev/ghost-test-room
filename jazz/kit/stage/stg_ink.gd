class_name StgInk
extends RefCounted
## A picture that holds no colours but steps of ramps, for each pixel what it is when the light stands on its left, when on its right, and, if
## that differs, when it is far away. So the light can move later. A shape is cut at 4 x 4 cells a pixel and then set as hard pixels.
##   var ink := StgInk.new(480, 270)
##   ink.lay(ink.cut(points), 4, 4)             fill it with step 4 of the first ramp; ramp r, step s is the number r * 16 + s
## Places are written as data for StgStrokes, which calls this.

const EMPTY: int = 255
const KEEP: int = -1

var w: int
var h: int
var zoom: float = 1.0                  # px of this picture for one px of the points
var at: Vector2                        # px of the picture where the point 0, 0 lies
var left: PackedByteArray              # light from the left
var right: PackedByteArray
var away: PackedByteArray              # EMPTY: as when it is near


func _init(width: int, height: int) -> void:
	w = width
	h = height
	left.resize(w * h)
	left.fill(EMPTY)
	right = left.duplicate()
	away = left.duplicate()


## The pixels inside an outline as runs [y, from, to, y, from, to, ...]: all of which at least half is covered.
func cut(points: PackedVector2Array) -> PackedInt32Array:
	var runs := PackedInt32Array()
	var n := points.size()
	if n < 3:
		return runs
	var p := PackedVector2Array()
	var box := Rect2(points[0] * zoom + at, Vector2.ZERO)
	for q in points:
		p.append(q * zoom + at)
		box = box.expand(p[-1])
	var x0 := maxi(floori(box.position.x), 0)
	var x1 := mini(ceili(box.end.x), w)
	if x1 <= x0:
		return runs
	var part := PackedInt32Array()       # cells covered at the ends of a span
	var full := PackedInt32Array()       # +4 where whole pixels begin, -4 where they end
	for y in range(maxi(floori(box.position.y), 0), mini(ceili(box.end.y), h)):
		part.resize(0)
		part.resize(x1 - x0 + 2)
		full.resize(0)
		full.resize(x1 - x0 + 2)
		var any := false
		for sub in 4:
			var yy := y + (sub + 0.5) * 0.25
			var hits := PackedFloat32Array()
			var a := p[n - 1]
			for b in p:
				if (a.y <= yy) != (b.y <= yy):
					hits.append(a.x + (yy - a.y) * (b.x - a.x) / (b.y - a.y))
				a = b
			hits.sort()
			for i in range(0, hits.size() - 1, 2):
				var from := clampi(ceili(hits[i] * 4.0 - 0.5), x0 * 4, x1 * 4) - x0 * 4
				var to := clampi(ceili(hits[i + 1] * 4.0 - 0.5), x0 * 4, x1 * 4) - x0 * 4
				if to <= from:
					continue
				any = true
				var pa := from >> 2
				var pb := to >> 2
				part[pa] -= from & 3
				part[pb] += to & 3
				full[pa] += 4
				full[pb] -= 4
		if any:
			_runs(runs, y, x0, part, full)
	return runs


func _runs(runs: PackedInt32Array, y: int, x0: int, part: PackedInt32Array, full: PackedInt32Array) -> void:
	var on := 0
	var begun := -1
	for i in part.size():
		on += full[i]
		if on + part[i] >= 8:
			if begun < 0:
				begun = i
		elif begun >= 0:
			runs.append_array([y, x0 + begun, x0 + i])
			begun = -1


func box(rect: Rect2) -> PackedInt32Array:
	var a := (rect.position * zoom + at).round()
	var b := (rect.end * zoom + at).round()
	var runs := PackedInt32Array()
	if minf(b.x, w) > maxf(a.x, 0):
		for y in range(maxi(int(a.y), 0), mini(int(b.y), h)):
			runs.append_array([y, maxi(int(a.x), 0), mini(int(b.x), w)])
	return runs


## Sets runs to a step for each side of the light. KEEP leaves that side alone. `on`: only where one of these numbers is
## now. `far`: what it is far from the light.
func lay(runs: PackedInt32Array, from_left: int, from_right: int, on: Array = [], far: int = EMPTY) -> void:
	for i in range(0, runs.size(), 3):
		var row := runs[i] * w
		for x in range(row + runs[i + 1], row + runs[i + 2]):
			if on.is_empty() or left[x] in on:
				if from_left != KEEP:
					left[x] = from_left
				if from_right != KEEP:
					right[x] = from_right
				away[x] = far


## The part of runs on one side of x: -1 left of it, 1 right of it.
func half(runs: PackedInt32Array, x: float, side: int) -> PackedInt32Array:
	var m := roundi(x * zoom + at.x)
	var out := PackedInt32Array()
	for i in range(0, runs.size(), 3):
		var a := runs[i + 1] if side < 0 else maxi(runs[i + 1], m)
		var b := mini(runs[i + 2], m) if side < 0 else runs[i + 2]
		if b > a:
			out.append_array([runs[i], a, b])
	return out


## Red: light from the left, green: from the right, blue: far away.
func image() -> Image:
	var out := PackedByteArray()
	out.resize(w * h * 3)
	for i in w * h:
		out[i * 3] = left[i]
		out[i * 3 + 1] = right[i]
		out[i * 3 + 2] = away[i]
	return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, out)


## A soft line through the points.
static func soft(p: PackedVector2Array, n: int = 6, closed: bool = false) -> PackedVector2Array:
	var m := p.size()
	if m < 3:
		return p
	var out := PackedVector2Array()
	for i in m if closed else m - 1:
		var before := p[(i + m - 1) % m] if closed or i > 0 else p[0] * 2.0 - p[1]
		var after := p[(i + 2) % m] if closed or i + 2 < m else p[m - 1] * 2.0 - p[m - 2]
		for k in n:
			out.append(p[i].cubic_interpolate(p[(i + 1) % m], before, after, float(k) / n))
	if not closed:
		out.append(p[-1])
	return out


## The two edges of a band along a soft line; `wide` are half widths, spread evenly.
static func edges(p: PackedVector2Array, wide: Array) -> Array[PackedVector2Array]:
	var line := soft(p, 8)
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in line.size():
		var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var k := float(i) / (line.size() - 1) * (wide.size() - 1)
		var r: float = lerpf(wide[int(k)], wide[mini(int(k) + 1, wide.size() - 1)], k - int(k))
		a.append(line[i] + along.orthogonal() * r)
		b.append(line[i] - along.orthogonal() * r)
	return [a, b]


## The outline of a pointed opening, grown outwards by `more`. sharp 1: a round arch; bigger: more pointed.
static func arch(x: float, half_: float, spring: float, base: float, more: float = 0.0, sharp: float = 1.35) -> PackedVector2Array:
	const N: int = 26
	var r := half_ * sharp
	var dx := r - half_                  # each side is an arc round a middle on the other side
	var top := acos(dx / (r + more))
	var out := PackedVector2Array([Vector2(x + half_ + more, base)])
	for i in N + 1:
		out.append(Vector2(x - dx + (r + more) * cos(top * i / N), spring - (r + more) * sin(top * i / N)))
	for i in range(N, -1, -1):
		out.append(Vector2(2.0 * x - out[i + 1].x, out[i + 1].y))
	out.append(Vector2(x - half_ - more, base))
	return out


static func ball(middle: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 48:
		out.append(middle + Vector2(cos(i * TAU / 48.0) * rx, sin(i * TAU / 48.0) * ry))
	return out

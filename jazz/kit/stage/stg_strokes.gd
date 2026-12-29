class_name StgStrokes
extends RefCounted
## The words in which a place is painted. A stroke is a Dictionary; the word that says what it is comes first. Later strokes lie on earlier ones.
##   {"rect": [x, y, wide, high], "tone": 4}
##   {"shape": [[x, y], ...], "tone": 4}                       "soft": true rounds it
##   {"ball": [x, y, rx, ry], "tone": 4}
##   {"line": [[x, y], ...], "wide": [4, 3, 0.5], "tones": [2, 4, 5, 3, 2]}      a trunk, a rope, a claw: half widths along it; tones across it, from the left
##   {"pillar": [x, top, base], "tones": [1, 2, 4, 3, 2, 1]}   one tone a column, x is its left edge; the light from the right turns them round
##   {"arch": [x, half, spring, base], "ribs": [[0, 1, 7, 5], [1, 3, 4]], "hole": true}      ribs: from, to (px from the opening), tone, and tone on
##                                                             the side that looks away from the light. "sharp" 1: round. "hole": cut through, or a tone
##   {"mould": [x, y, half], "rows": [[high, grows, tone], ...]}      stacked mouldings, capital and base
##   {"joints": [x, y, wide, high], "brick": [21, 12], "on": [4], "tone": 3}      a few joints of stones in groups, never everywhere
##   {"leaves": [x, y, rx, ry], "n": 60, "size": [3, 7], "tones": [2, 3, 4]}      a clump, brighter at its top. "seed", "lean" degrees, "thin"
##   {"grass": [from x, to x, y], "n": 40, "tall": [4, 12], "tones": [1, 2, 3]}
##   {"stamp": ["X..X", ...], "at": [x, y], "tone": 4}         small signs, a letter a pixel, "." is nothing
##   {"picture": Image, "at": [x, y], "tones": {"1d1330": 1, ...}}      any small picture, its colours told as steps; "right": the same one lit from
##                                                             the right. It is never mirrored
##   {"cut": [x, y, wide, high]}  or  {"cut": [[x, y], ...]}   makes a hole again
##   {"do": [strokes], "at": [x, y], "flip": true, "times": 5, "by": [40, 0], "skip": [2]}      a group: moved, mirrored, repeated
## A tone: 4 is step 4 of the first ramp, "moon 3" step 3 of the ramp moon, [2, 5] 2 when the light stands on the left and 5 when on the right.
## Any stroke: "on": [tones], only where one of these is. "away": the tone far from the light (outside its second ring): warm edges near the moon, cool ones else.

const KINDS: Array[String] = ["rect", "shape", "ball", "line", "pillar", "arch", "mould", "joints", "leaves", "grass", "stamp", "picture", "cut", "do"]
const MORE: Array[String] = ["tone", "tones", "soft", "wide", "ribs", "hole", "sharp", "rows", "brick", "on", "n", "size", "seed", "lean", "thin", "tall", "away", "at", "flip", "times", "by", "skip", "right"]

var ink: StgInk
var ramps: Array = []                  # their names, in order
var problems: Array[String] = []
var _on: Array = []
var _away: int = StgInk.EMPTY


func _init(on: StgInk, names: Array) -> void:
	ink = on
	ramps = names


func paint(strokes: Array) -> void:
	for s: Dictionary in strokes:
		var kind: String = s.keys()[0] if not s.is_empty() else ""
		for word: String in s:
			if not word in KINDS and not word in MORE:
				_wrong("a stroke knows no word '%s'" % word)
		if not kind in KINDS:
			_wrong("a stroke begins with one of %s, not with '%s'" % [", ".join(KINDS), kind])
			continue
		_on = s.get("on", []).map(func(t: Variant) -> int: return _tone(t).x)
		_away = _tone(s.away).x if s.has("away") else StgInk.EMPTY
		call("_" + kind, s, s[kind])
		_on = []
		_away = StgInk.EMPTY


func _wrong(what: String) -> void:
	if not what in problems:
		problems.append(what)


## The numbers of a tone for the two sides of the light.
func _tone(t: Variant) -> Vector2i:
	if t is Array:
		return Vector2i(_tone(t[0]).x, _tone(t[1]).x)
	if t is String:
		var ramp := ramps.find(t.get_slice(" ", 0))
		if ramp < 0:
			_wrong("there is no ramp '%s', only %s" % [t.get_slice(" ", 0), ", ".join(ramps)])
			ramp = 0
		return Vector2i.ONE * (ramp * 16 + int(t.get_slice(" ", 1)))
	if not (t is int or t is float) or t < 0 or t > 15:
		_wrong("'%s' is no tone" % t)
		return Vector2i.ZERO
	return Vector2i.ONE * int(t)


func _lay(runs: PackedInt32Array, tone: Variant) -> void:
	var t := _tone(tone)
	ink.lay(runs, t.x, t.y, _on, _away)


static func points(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in list:
		out.append(Vector2(p[0], p[1]))
	return out


static func _rect2(r: Array) -> Rect2:
	return Rect2(r[0], r[1], r[2], r[3])


func _rect(s: Dictionary, r: Array) -> void:
	_lay(ink.box(_rect2(r)), s.tone)


func _shape(s: Dictionary, list: Array) -> void:
	var p := points(list)
	_lay(ink.cut(StgInk.soft(p, 6, true) if s.get("soft", false) else p), s.tone)


func _ball(s: Dictionary, b: Array) -> void:
	_lay(ink.cut(StgInk.ball(Vector2(b[0], b[1]), b[2], b[-1])), s.tone)


func _cut(_s: Dictionary, r: Array) -> void:
	ink.lay(ink.cut(points(r)) if r[0] is Array else ink.box(_rect2(r)), StgInk.EMPTY, StgInk.EMPTY, _on)


## Each tone is a strip from its place across the band to the right edge; the next one lies on it.
func _line(s: Dictionary, list: Array) -> void:
	var e := StgInk.edges(points(list), s.wide)
	if list[-1][1] >= list[0][1]:          # its way goes down: `edges` begins with the right hand
		e.reverse()
	var tones: Array = s.get("tones", [s.get("tone", 0)])
	for i in tones.size():
		var strip := PackedVector2Array()
		for k in e[0].size():
			strip.append(e[0][k].lerp(e[1][k], float(i) / tones.size()))
		var back := e[1].duplicate()
		back.reverse()
		_lay(ink.cut(strip + back), [tones[i], tones[tones.size() - 1 - i]])


func _pillar(s: Dictionary, p: Array) -> void:
	var n: int = s.tones.size()
	for i in n:
		_lay(ink.box(Rect2(p[0] + i, p[1], 1, p[2] - p[1])), [s.tones[i], s.tones[n - 1 - i]])


func _arch(s: Dictionary, a: Array) -> void:
	var sharp: float = s.get("sharp", 1.35)
	var ribs: Array = s.get("ribs", []).duplicate()
	ribs.sort_custom(func(p: Array, q: Array) -> bool: return p[1] > q[1])
	var hole := ink.cut(StgInk.arch(a[0], a[1], a[2], a[3], 0.0, sharp))
	var was := _on
	for r: Array in ribs:
		var runs := ink.cut(StgInk.arch(a[0], a[1], a[2], a[3], r[1], sharp))
		for side: int in [-1, 1]:          # the left half of an arch looks to the right
			var lit: Variant = r[2]
			var away: Variant = r[3] if r.size() > 3 else r[2]
			_lay(ink.half(runs, a[0], side), [away, lit] if side < 0 else [lit, away])
	if s.get("hole", false) is bool:
		if s.get("hole", false):
			ink.lay(hole, StgInk.EMPTY, StgInk.EMPTY, was)
	else:
		_lay(hole, s.hole)


func _mould(s: Dictionary, m: Array) -> void:
	var y: float = m[1]
	for r: Array in s.rows:
		_lay(ink.box(Rect2(m[0] - m[2] - r[1], y, (m[2] + r[1]) * 2, r[0])), r[2])
		y += r[0]


func _joints(s: Dictionary, r: Array) -> void:
	var wide: int = s.brick[0]
	var high: int = s.brick[1]
	var seed_: int = s.get("seed", 0)
	for k in int(r[3]) / high:
		for i in int(r[2]) / wide + 1:
			var q := (i * 7 + k * 13 + seed_ + (i / 3) * (k / 2)) % 6
			var x: int = r[0] + i * wide + (k % 2) * (wide / 2)
			var y: int = r[1] + k * high
			if q == 0:
				_lay(ink.box(Rect2(x, y, mini(wide - 4, r[0] + r[2] - x), 1)), s.tone)
			if q in [0, 3] and x < r[0] + r[2]:
				_lay(ink.box(Rect2(x, y, 1, high - 2)), s.tone)


func _leaves(s: Dictionary, e: Array) -> void:
	var rng := _dice(s, e)
	var n: int = s.n
	var spots: Array[Vector3] = []
	for i in n:
		var r := sqrt(rng.randf())
		var a := rng.randf() * TAU
		spots.append(Vector3(cos(a) * r, sin(a) * r, rng.randf()))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y if a.y != b.y else a.x < b.x)
	for p in spots:                        # from below to the top, so that the bright ones lie on the dark ones
		var long: float = lerpf(s.size[0], s.size[1], p.z)
		var way := Vector2.from_angle(deg_to_rad(s.get("lean", 60.0)) * signf(p.x + 0.001) * (0.4 + absf(p.x)) + PI * 0.5)
		var c := Vector2(e[0] + p.x * e[2], e[1] + p.y * e[3])
		var side := way.orthogonal() * long * float(s.get("thin", 0.34))
		var k := clampf(0.5 - p.y * 0.5 + (p.z - 0.5) * 0.5, 0.0, 0.999)
		var there := func(turn: float) -> Variant: return s.tones[int(clampf(k + p.x * turn, 0.0, 0.999) * s.tones.size())]
		_lay(ink.cut(PackedVector2Array([c - way * long, c - way * long * 0.2 + side, c + way * long, c - way * long * 0.2 - side])), [there.call(-0.22), there.call(0.22)])


func _grass(s: Dictionary, g: Array) -> void:
	var rng := _dice(s, g)
	for i in int(s.n):
		var x := lerpf(g[0], g[1], (i + rng.randf()) / int(s.n))
		var tall := lerpf(s.tall[0], s.tall[1], pow(rng.randf(), 2.0))
		var bend := rng.randf_range(-0.5, 0.5) * tall
		_lay(ink.cut(PackedVector2Array([Vector2(x - 1.1, g[2]), Vector2(x - 0.5 + bend * 0.3, g[2] - tall * 0.6), Vector2(x + bend, g[2] - tall), Vector2(x + 0.7 + bend * 0.3, g[2] - tall * 0.6), Vector2(x + 1.1, g[2])])), s.tones[rng.randi() % s.tones.size()])


func _dice(s: Dictionary, about: Array) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.get("seed", 1)) * 7919 + int(about[0]) * 31 + int(about[1])
	return rng


func _stamp(s: Dictionary, rows: Array) -> void:
	for y in rows.size():
		for x in (rows[y] as String).length():
			if rows[y][x] != ".":
				_lay(ink.box(Rect2(s.at[0] + x, s.at[1] + y, 1, 1)), s.tone)


func _picture(s: Dictionary, im: Image) -> void:
	for side in 2:                         # what is seen when the light stands on the left, and on the right
		var one: Image = im if side == 0 else s.get("right", im)
		for y in one.get_height():
			for x in one.get_width():
				var c := one.get_pixel(x, y)
				if c.a > 0.5 and s.tones.has(c.to_html(false)):
					var t := _tone(s.tones[c.to_html(false)])
					ink.lay(ink.box(Rect2(s.at[0] + x, s.at[1] + y, 1, 1)), t.x if side == 0 else StgInk.KEEP, t.y if side == 1 else StgInk.KEEP, _on, _away)


func _do(s: Dictionary, group: Array) -> void:
	var to: Array = s.get("at", [0, 0])
	var by: Array = s.get("by", [0, 0])
	for i in int(s.get("times", 1)):
		if i in s.get("skip", []):
			continue
		for g: Dictionary in group:
			paint([moved(g, Vector2(to[0] + by[0] * i, to[1] + by[1] * i), s.get("flip", false))])


## The same stroke in another place, mirrored round x 0 first if `flip`.
static func moved(s: Dictionary, by: Vector2, flip: bool) -> Dictionary:
	var out := s.duplicate()
	var kind: String = s.keys()[0]
	var f := -1.0 if flip else 1.0
	if flip and s.get("tone") is Array:
		out.tone = [s.tone[1], s.tone[0]]
	if flip and kind in ["line", "pillar"] and s.has("tones"):
		out.tones = s.tones.duplicate()
		out.tones.reverse()
	match kind:
		"rect", "joints":
			out[kind] = [(s[kind][0] if not flip else -s[kind][0] - s[kind][2]) + by.x, s[kind][1] + by.y, s[kind][2], s[kind][3]]
		"shape", "line", "cut":
			if s[kind][0] is Array:
				out[kind] = s[kind].map(func(p: Array) -> Array: return [p[0] * f + by.x, p[1] + by.y])
			else:
				out[kind] = [(s[kind][0] if not flip else -s[kind][0] - s[kind][2]) + by.x, s[kind][1] + by.y, s[kind][2], s[kind][3]]
		"ball", "leaves", "mould":
			out[kind] = [s[kind][0] * f + by.x, s[kind][1] + by.y] + s[kind].slice(2)
		"arch":
			out[kind] = [s.arch[0] * f + by.x, s.arch[1], s.arch[2] + by.y, s.arch[3] + by.y]
		"pillar":
			out[kind] = [(s.pillar[0] if not flip else -s.pillar[0] - s.tones.size()) + by.x, s.pillar[1] + by.y, s.pillar[2] + by.y]
		"grass":
			out[kind] = [minf(s.grass[0] * f, s.grass[1] * f) + by.x, maxf(s.grass[0] * f, s.grass[1] * f) + by.x, s.grass[2] + by.y]
		"stamp", "picture":
			out.at = [s.at[0] * f + by.x, s.at[1] + by.y]
		"do":
			var at_: Array = s.get("at", [0, 0])
			out.at = [at_[0] * f + by.x, at_[1] + by.y]
			out.flip = s.get("flip", false) != flip
			if s.has("by"):
				out.by = [s.by[0] * f, s.by[1]]
	return out

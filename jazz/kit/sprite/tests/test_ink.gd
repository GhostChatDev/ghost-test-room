extends TestKit
## The ink that makes a rendered picture look drawn, tried on pictures made here (no screen needed).

const N: int = 4         # small pixels in a big one
const W: int = 40
const H: int = 48


func run() -> void:
	var a := _figure(0.0)
	var plan := SprInk.plan([a], [])
	check(plan.paints.size() == 3 and plan.palette.size() <= 16, "%d paints, %d colours" % [plan.paints.size(), plan.palette.size()])
	var cells := SprInk.frame(a, plan)
	check(cells == SprInk.frame(_figure(0.0), plan), "the same picture gives the same frame")
	var w := W + 2
	var body := plan.paint_of.size()
	check(body > 0 and cells.size() == w * (H + 2), "one pixel of room on every side")
	# Outline: from empty to body you always cross a line colour, and it is not black everywhere.
	var lines := {}
	for r in plan.ramps:
		lines[r[0] + 1] = true
	var bare := 0
	var used := {}
	for y in range(1, H + 1):
		for x in range(1, W + 1):
			var c := cells[y * w + x]
			if c != 0:
				for q: int in [-1, 1, -w, w]:
					if cells[y * w + x + q] == 0:
						used[c] = true
						bare += 0 if lines.has(c) else 1
	check(bare == 0 and used.size() >= 2, "every edge has a dark line, in %d colours; %d bare places" % [used.size(), bare])
	# Three steps of shade on one paint.
	var red := plan.ramps[_paint(plan, Color("#c23b3a"))]
	var seen := {}
	for c in cells:
		seen[c - 1] = seen.get(c - 1, 0) + 1
	check(seen.get(red[1], 0) > 20 and seen.get(red[2], 0) > 20 and seen.get(red[3], 0) > 10, "shade, middle and light are all there: %s of %s" % [seen, red])
	check(_mean_row(cells, w, red[3]) < _mean_row(cells, w, red[1]), "light lies above shade")
	# The arm before the body gets an inner line; without the option it does not.
	var flat := SprInk.frame(a, plan, 0)
	var differ := 0
	for i in cells.size():
		differ += 1 if cells[i] != flat[i] else 0
	check(differ > 10, "the arm before the body has an inner line (%d pixels)" % differ)
	var no_line := SprInk.frame(a, plan, 2, false)
	check(no_line.count(0) > cells.count(0) + 40, "the outline can be left away")
	# Moving by less than a pixel must not change colours inside: count what changes over eight tiny steps.
	var frames: Array[SprInk.Raw] = []
	for i in 8:
		frames.append(_figure(i / float(N * 8)))
	var steady := SprInk.plan(frames, [])
	var last := SprInk.frame(frames[0], steady)
	var worst := 0
	for f in frames:
		var now := SprInk.frame(f, steady)
		var changed := 0
		for i in now.size():
			changed += 1 if now[i] != last[i] else 0
		worst = maxi(worst, changed)
		last = now
	check(worst <= 40, "at most %d of %d pixels change when the body moves by 1/32 pixel" % [worst, seen.values().reduce(func(s: int, n: int) -> int: return s + n) - seen[-1]])
	_dirt()
	_big()


## For large sprites: a deep shade below the shade, a shadow under what is nearer, bigger crumbs gone.
func _big() -> void:
	var a := _figure(0.0)
	var plain := SprInk.plan([a], [], 24)
	var rich := SprInk.plan([a], [], 24, 4, 3)
	check(rich.palette.size() == rich.paints.size() * 5, "with room for 24 colours every paint keeps its five tones: %d" % rich.palette.size())
	var k := _paint(rich, Color("#c23b3a"))
	check(rich.ramps[k].size() == 5 and rich.ramps[k][4] < rich.ramps[k][1], "the deep shade is darker than the shade: %s" % rich.ramps[k])
	check(SprInk.frame(a, rich).count(rich.ramps[k][4] + 1) > 10, "and is used")
	var cast := SprInk.plan([a], [], 24, 3, 3)
	var dark := func(p: SprInk.Plan) -> int: return SprInk.frame(a, p, 0).count(p.ramps[_paint(p, Color("#c23b3a"))][1] + 1)
	check(dark.call(cast) > dark.call(plain) + 5, "the near arm throws a shadow on the body: %d, without %d" % [dark.call(cast), dark.call(plain)])
	var f := _empty()
	_box(f, Rect2i(8, 8, 24, 30), Color("#c23b3a"), 0.5)
	_box(f, Rect2i(34, 40, 4, 4), Color("#c23b3a"), 0.5)
	var at := 42 * (W + 2) + 36
	check(SprInk.frame(f, SprInk.plan([f], []))[at] != 0 and SprInk.frame(f, SprInk.plan([f], [], 16, 3, 0, 20))[at] == 0, "`speck` says how large a loose crumb may be")


## A single pixel of other colour goes, a detail (an eye) stays, a crumb in the air goes.
func _dirt() -> void:
	var f := _empty()
	_box(f, Rect2i(8, 8, 24, 30), Color("#c23b3a"), 0.5)
	_box(f, Rect2i(8, 30, 24, 8), Color("#2f4a86"), 0.5)
	_box(f, Rect2i(15, 34, 1, 1), Color("#c23b3a"), 0.5)
	_box(f, Rect2i(20, 14, 1, 1), Color("#101010"), 0.5)
	_box(f, Rect2i(36, 3, 1, 1), Color("#c23b3a"), 0.5)
	_box(f, Rect2i(3, 20, 2, 2), Color("#c23b3a"), 0.5)
	_box(f, Rect2i(34, 40, 4, 4), Color("#c23b3a"), 0.5)
	var plan := SprInk.plan([f], SprPalette.colors("ember"))
	var cells := SprInk.frame(f, plan)
	var w := W + 2
	var at := func(x: int, y: int) -> int: return cells[(y + 1) * w + x + 1]
	check(at.call(15, 34) == at.call(17, 34), "a lonely pixel of another paint is cleaned away")
	check(at.call(20, 14) != at.call(22, 14), "an eye of one pixel stays")
	check(at.call(36, 3) == 0, "a crumb in the air is gone")
	check(at.call(3, 20) == 0 and at.call(4, 21) == 0, "a loose speck of four pixels is gone, for a tail thinner than a pixel leaves such")
	check(at.call(35, 41) != 0, "a loose thing of 16 pixels stays")
	check(cells.count(0) < cells.size() and SprInk.image(cells, w, plan.palette).get_pixel(20, 20).a == 1.0, "the picture is whole")


func _paint(plan: SprInk.Plan, c: Color) -> int:
	return SprPalette.nearest(plan.paints, c)


func _mean_row(cells: PackedByteArray, w: int, c: int) -> float:
	var sum := 0.0
	var n := 0
	for i in cells.size():
		if cells[i] == c + 1:
			sum += i / w
			n += 1
	return sum / maxi(n, 1)


func _empty() -> SprInk.Raw:
	var f := SprInk.Raw.new()
	f.scale = N
	f.size = Vector2i(W, H)
	f.pivot = Vector2i(W / 2, H)
	f.paint.resize(W * H * N * N * 4)
	f.shape.resize(W * H * N * N * 4)
	return f


func _box(f: SprInk.Raw, r: Rect2i, c: Color, depth: float) -> void:
	for y in range(r.position.y * N, r.end.y * N):
		for x in range(r.position.x * N, r.end.x * N):
			_put(f, x, y, c, Vector2(0, 0.35), depth)


## A round body, a head and an arm nearer to the eye, moved right by `shift` big pixels.
func _figure(shift: float) -> SprInk.Raw:
	var f := _empty()
	_ball(f, Vector2(20 + shift, 30), Vector2(12, 16), Color("#c23b3a"), 0.6)
	_ball(f, Vector2(20 + shift, 10), Vector2(7, 8), Color("#e0a67c"), 0.6)
	_ball(f, Vector2(24 + shift, 28), Vector2(4, 10), Color("#2f4a86"), 0.5)
	return f


func _ball(f: SprInk.Raw, mid: Vector2, r: Vector2, c: Color, depth: float) -> void:
	for y in H * N:
		for x in W * N:
			var d := (Vector2(x + 0.5, y + 0.5) / N - mid) / r
			if d.length_squared() < 1.0:
				_put(f, x, y, c, Vector2(d.x, -d.y), depth)


func _put(f: SprInk.Raw, x: int, y: int, c: Color, n: Vector2, depth: float) -> void:
	var i := (y * W * N + x) * 4
	f.paint.encode_u32(i, c.to_abgr32())
	f.shape[i] = int(n.x * 127.5 + 127.5)
	f.shape[i + 1] = int(n.y * 127.5 + 127.5)
	f.shape[i + 2] = int(depth * 255.0)

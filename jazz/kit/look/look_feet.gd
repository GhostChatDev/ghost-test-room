class_name LookFeet
extends RefCounted
## Do the feet stand where they are put? A foot on the floor must stay where it is in the world; only while it comes down or leaves may it creep.
## Where the feet are say the points "foot_l" and "foot_r" if something is drawn there, else the lowest rows of the picture.
##   LookFeet.of(measure) -> {slide_px, from, to, with_body, glides, by, steps_on_floor}
## with_body: which part of the way of the body the foot goes along: 0 stands, 0.5 half steps, 1 or more never stands, less than 0 runs back.

const WINDOW: float = 4.0              # steps that say whether a foot stands
const STANDS: float = 0.25             # of the way of the body: so much may a standing foot creep
const LEAST: float = 3.0               # steps that make a stand
const EDGE: float = 2.0                # steps of coming down and of leaving, for a foot of the picture that never stands; a named one says how high it is
const NEAR: float = 0.07               # body heights a foot goes in one step at most; farther off it is another foot
const HELD: int = 4                    # a baked picture rides along with the body for so many steps at most


static func of(m: LookMeasure) -> Dictionary:
	var out := {"slide_px": 0.0, "from": -1, "to": -1, "with_body": 0.0, "glides": false, "by": "look_points", "steps_on_floor": 0}
	var ground := -INF
	for s in m.shots:
		ground = maxf(ground, s.root.y)
	var holds := _holds(m, ground)
	for h in holds:
		out.steps_on_floor += 0 if h.air else int(h.steps.size() - int(h.steps[0] < m.first))
	var ways := _named(m, holds, ground)
	if ways.is_empty():
		out.by = "picture"
		ways = _seen(m, holds)
	for w in ways:
		w.still = _still(w, m.high)
	var ends := [holds[0].t, holds[-1].t]
	for w in ways:
		for part in _parts(w, ways, ends if m.strike >= 0 else [], EDGE if out.by == "picture" else 0.0):
			var slid := _slid(w, part)
			if slid.px > out.slide_px:
				out.merge({"slide_px": snappedf(slid.px, 0.1), "from": maxi(m.n(int(slid.from)), 1), "to": m.n(ceili(slid.to)),
					"with_body": snappedf(slid.with_body, 0.01), "glides": slid.with_body > 0.85 and _glides(m, int(slid.from), ceili(slid.to))}, true)
	return out


## Steps that show the same baked picture, as one: {steps, t (their middle), body (x), air}. The foot rides along with the body in them.
static func _holds(m: LookMeasure, ground: float) -> Array[Dictionary]:
	var groups: Array[Array] = []
	for i in range(m.first - 1, m.shots.size()):
		if not groups.is_empty() and m.shots[i].frame != "" and m.shots[i].frame == m.shots[i - 1].frame:
			groups[-1].append(i)
		else:
			groups.append([i])
	var out: Array[Dictionary] = []
	for g in groups:
		for part: Array in ([g] if g.size() <= HELD else g.map(func(i: int) -> Array: return [i])):
			out.append({"steps": part, "t": (part[0] + part[-1]) * 0.5, "body": _mean(part.map(func(i: int) -> float: return m.shots[i].root.x)),
				"air": part.any(func(i: int) -> bool: return absf(m.shots[i].root.y - ground) > 0.6)})
	return out


static func _mean(a: Array) -> float:
	return a.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / a.size()


## Two feet on the same floor: how far may the next one be to be the same one?
static func _reach(m: LookMeasure, body: float) -> float:
	return maxf(m.high * NEAR, absf(body) * 2.0 + 2.0)


## The ways of the feet on the floor, {t: [], x: [], body: []}, from the points; empty if they are not named or if the picture shows no foot there.
static func _named(m: LookMeasure, holds: Array[Dictionary], ground: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var there := 0
	var all := 0
	for id: String in ["foot_l", "foot_r"]:
		if not m.shots.all(func(s: LookShot) -> bool: return s.points.has(id)):
			return []
		var low := -INF
		for h in holds:
			for i: int in h.steps:
				low = maxf(low, m.shots[i].points[id].y if not h.air else -INF)
		var way := {}
		for h in holds:
			var on: bool = not h.air and h.steps.all(func(i: int) -> bool: return m.shots[i].points[id].y >= low - maxf(m.high * 0.015, 0.8))
			var x := _mean(h.steps.map(func(i: int) -> float: return m.shots[i].points[id].x))
			if on:
				all += 1
				there += int(soles(m, h.steps[0]).any(func(s: Vector2) -> bool: return m.shots[h.steps[0]].points[id].x > s.x - m.high * 0.08 and m.shots[h.steps[0]].points[id].x < s.y + m.high * 0.08))
			if on and not way.is_empty() and absf(x - way.x[-1]) <= _reach(m, h.body - way.body[-1]):
				_on(way, h, x)
			elif on:
				way = _on({"t": [], "x": [], "body": []}, h, x)
				out.append(way)
			else:
				way = {}
	if there < all * 0.7:
		out.clear()
	return out


static func _on(way: Dictionary, h: Dictionary, x: float) -> Dictionary:
	way.t.append(h.t)
	way.x.append(x)
	way.body.append(h.body)
	return way


## The same from the picture. A foot goes as far as both edges of its sole: a heel that lifts moves only one of them.
static func _seen(m: LookMeasure, holds: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var before: Array[Dictionary] = []
	for h in holds:
		var now: Array[Dictionary] = []
		for sole: Vector2 in ([] if h.air else _sole_of(m, h.steps)):
			var best := {}
			var near := INF
			for w in before:
				var d: Vector2 = sole - w.sole
				if absf(d.x + d.y) * 0.5 < minf(near, _reach(m, h.body - w.body[-1])):
					near = absf(d.x + d.y) * 0.5
					best = w.duplicate(true)
					_on(best, h, w.x[-1] + (0.0 if signf(d.x) != signf(d.y) else d.x if absf(d.x) < absf(d.y) else d.y))
			if best.is_empty():
				best = _on({"t": [], "x": [], "body": []}, h, (sole.x + sole.y) * 0.5)
			best.sole = sole
			now.append(best)
		for w in before:
			if not now.any(func(n: Dictionary) -> bool: return n.t[0] == w.t[0] and n.x[0] == w.x[0] and n.t.size() > w.t.size()):
				out.append(w)
		before = now
	return out + before


static func _sole_of(m: LookMeasure, steps: Array) -> Array[Vector2]:
	var all := steps.map(func(i: int) -> Array[Vector2]: return soles(m, i))
	var out: Array[Vector2] = all[0]
	if all.all(func(a: Array[Vector2]) -> bool: return a.size() == out.size()):
		for k in out.size():
			out[k] = all.reduce(func(sum: Vector2, a: Array[Vector2]) -> Vector2: return sum + a[k], Vector2.ZERO) / all.size()
	return out


## Pieces of floor under the feet in one step: [left, right] in world px, from the lowest rows of the picture.
static func soles(m: LookMeasure, i: int) -> Array[Vector2]:
	var s := m.shots[i]
	var rows := maxi(roundi(m.high * m.zoom * 0.035), 2)
	var wide := s.body.get_width()
	var strip := s.body.get_region(Rect2i(0, clampi(int(m.origin.y) - rows, 0, s.body.get_height() - 1), wide, rows))
	var d := strip.get_data()
	var out: Array[Vector2] = []
	var from := -1
	var empty := 0
	for x in wide + 1:
		var there := false
		for y in (strip.get_height() if x < wide else 0):
			there = there or d[(y * wide + x) * 4 + 3] > 120
		if there:
			if from < 0:
				from = x
			empty = 0
		elif from >= 0:
			empty += 1
			if empty > 1 or x == wide:
				out.append((Vector2(from, x - empty + 1) - Vector2.ONE * m.origin.x) / m.zoom + Vector2.ONE * s.root.x)
				from = -1
	return out


## Between each two places of a way: does the foot stand there?
static func _still(w: Dictionary, high: float) -> Array[bool]:
	var out: Array[bool] = []
	var last: int = w.t.size() - 1
	for k in last:
		var a := k
		var b := k + 1
		while w.t[b] - w.t[a] < WINDOW and (a > 0 or b < last):
			a = maxi(a - 1, 0)
			if w.t[b] - w.t[a] < WINDOW:
				b = mini(b + 1, last)
		var free := maxf(STANDS * absf(w.body[b] - w.body[a]), maxf(0.25, high * 0.004) * (w.t[b] - w.t[a]))
		out.append(absf(w.x[b] - w.x[a]) <= free or absf(w.x[k + 1] - w.x[k]) < 0.01)
	return out


## The parts of a way in which the foot should stand, as [first, last] places: from its first stand to its last one, or, if it never stands, all of
## it but its ends. `whole`: at the begin and the end of the film nothing is taken away. While another foot stands, this one makes a step.
static func _parts(w: Dictionary, ways: Array[Dictionary], whole: Array, edge: float) -> Array[Vector2i]:
	var a := w.t.size() as int
	var b := -1
	var from := 0
	for k in w.still.size() + 1:
		if k < w.still.size() and w.still[k]:
			continue
		if k > from and w.t[k] - w.t[from] >= LEAST:
			a = mini(a, from)
			b = k
		from = k + 1
	if b < 0:
		a = 0
		b = w.t.size() - 1
		while a < b and w.t[a] - w.t[0] < edge:
			a += 1
		while b > a and w.t[-1] - w.t[b] < edge:
			b -= 1
		if w.t[b] - w.t[a] < LEAST:
			b = a
	if w.t[0] in whole:
		a = 0
	if w.t[-1] in whole:
		b = w.t.size() - 1
	var out: Array[Vector2i] = []
	from = a
	for k in range(a, b + 1):
		var step: bool = k < b and not w.still[k] and ways.any(func(o: Dictionary) -> bool: return not is_same(o, w) and _stands_at(o, (w.t[k] + w.t[k + 1]) * 0.5))
		if k == b or step:
			if k > from:
				out.append(Vector2i(from, k))
			from = k + 1
	return out


static func _stands_at(w: Dictionary, t: float) -> bool:
	for k in w.still.size():
		if w.still[k] and t >= w.t[k] and t <= w.t[k + 1]:
			return true
	return false


## The farthest two places of a part: {px, from, to, with_body}.
static func _slid(w: Dictionary, part: Vector2i) -> Dictionary:
	var low := part.x
	var high := part.x
	for k in range(part.x, part.y + 1):
		low = k if w.x[k] < w.x[low] else low
		high = k if w.x[k] > w.x[high] else high
	var a := mini(low, high)
	var b := maxi(low, high)
	var body: float = w.body[b] - w.body[a]
	return {"px": w.x[high] - w.x[low], "from": w.t[a], "to": w.t[b], "with_body": (w.x[b] - w.x[a]) / body if absf(body) >= 1.0 else 0.0}


## Do the feet lie under the body in the same place all the time?
static func _glides(m: LookMeasure, from: int, to: int) -> bool:
	var same := 0
	for i in range(from + 1, to + 1):
		var a := soles(m, i - 1)
		var b := soles(m, i)
		var still := a.size() == b.size()
		for k in a.size() if still else 0:
			still = still and ((a[k] - Vector2.ONE * m.shots[i - 1].root.x) - (b[k] - Vector2.ONE * m.shots[i].root.x)).length() < 1.1
		same += int(still)
	return to - from >= 8 and same >= (to - from) * 0.8

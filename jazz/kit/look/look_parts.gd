class_name LookParts
extends RefCounted
## What LookMeasure reads from the pictures themselves: pieces that came off, a smear beside its blade, what hides the hero.

const TRACE: int = 6                   # steps of the blade that a smear may still show
const FAR: float = 1.75                # of a turn in one step, 100 degrees: nobody can say which way round it went
const LOUD: float = 0.45               # of the picture: more change than this is a flash or a moving place, not a smear


## Pieces of the body that hang in the air: [{step, px, gap_px, at}], the worst piece of each step. Small dots are let go.
static func torn(m: LookMeasure) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var limit := maxf(m.high * float(LookMeasure.LIMITS.torn), 2.0)
	for i in range(m.first, m.shots.size()):
		if i > m.first and m.masks[i] == m.masks[i - 1]:
			if not out.is_empty() and out[-1].step == m.n(i) - 1:
				var again: Dictionary = out[-1].duplicate()
				again.step += 1
				out.append(again)
			continue
		var parts := pieces(m.masks[i], m.size)
		var main: PackedInt32Array = parts[0] if not parts.is_empty() else PackedInt32Array()
		var worst := {}
		for k in range(1, parts.size()):
			if parts[k].size() < maxi(6, main.size() / 60):
				continue
			var gap := _gap(parts[k], main, m.size.x) / m.fine / m.zoom
			if gap > limit and gap > worst.get("gap_px", 0.0):
				var p: int = parts[k][parts[k].size() / 2]
				worst = {"step": m.n(i), "px": int(parts[k].size() / pow(m.fine * m.zoom, 2.0)), "gap_px": snappedf(gap, 0.1),
					"at": [int((p % m.size.x) / m.fine - m.origin.x), int((p / m.size.x) / m.fine - m.origin.y)]}
		if not worst.is_empty():
			out.append(worst)
	return out


## The connected pieces of a mask, the biggest first, as lists of places.
static func pieces(mask: PackedByteArray, size: Vector2i) -> Array[PackedInt32Array]:
	var left := mask.duplicate()
	var out: Array[PackedInt32Array] = []
	var from := left.find(1)
	while from >= 0:
		var part := PackedInt32Array([from])
		left[from] = 0
		var k := 0
		while k < part.size():
			var p := part[k]
			k += 1
			var x := p % size.x
			for dy: int in [-size.x, 0, size.x]:
				for dx in range(-1 if x > 0 else 0, 2 if x < size.x - 1 else 1):
					var q := p + dy + dx
					if q >= 0 and q < left.size() and left[q] == 1:
						left[q] = 0
						part.append(q)
		out.append(part)
		from = left.find(1, from)
	out.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return a.size() > b.size())
	return out


## Empty squares between two pieces.
static func _gap(a: PackedInt32Array, b: PackedInt32Array, wide: int) -> float:
	var best := INF
	for p in a:
		var at := Vector2(p % wide, p / wide)
		for q in b:
			best = minf(best, at.distance_squared_to(Vector2(q % wide, q / wide)))
	return maxf(sqrt(best) - 1.0, 0.0)


## Does the smear follow the blade? Looked at while the blow is under way, up to the contact: afterwards sparks lie over it.
static func smear(m: LookMeasure) -> Dictionary:
	if m.strike < 0:
		return {}
	if m.shots[m.strike].smear == null:
		m.unknown.append("smear: nobody looked at the effects alone")
		return {}
	if not (m.shots[m.strike].points.has("tip") and m.shots[m.strike].points.has("hand")):
		m.unknown.append("smear: the actor gives no tip and hand")
		return {}
	var f := _fit(m, false)
	if f.wide:                                  # so fast that it can have gone either way round: the smear shows which
		var round_ := _fit(m, true)
		f = round_ if round_.on > f.on else f
	var by := m.shots[m.strike].smear_by
	if by != "look_smear()" and (f.seen == 0 or m.hit and f.begun == m.contact and m.contact > m.strike):      # the sparks of the hit are no smear
		m.unknown.append("smear: nothing new is seen before the hit. If the body draws a smear itself it counts as body here: let a child draw it, or name it in look_smear()")
		return {"steps": 0, "by": by}
	if f.seen == 0:
		return {"steps": 0, "by": by}
	return {"steps": f.seen, "by": by, "gap_px": snappedf(f.gap, 0.1), "gap_step": f.step, "beside_px": snappedf(f.beside, 0.1), "on_way": snappedf(float(f.on) / maxi(f.all, 1), 0.01)}


## Lays the smear of each step on the way of the blade. round_: where the blade turned very far in one step it went the longer way.
static func _fit(m: LookMeasure, round_: bool) -> Dictionary:
	var gap := INF                             # at its best
	var wide := false
	var beside := 0.0
	var on := 0
	var all := 0
	var seen := 0
	var begun := -1
	var step := -1
	var last := maxi(m.contact, m.strike)
	if m.hit and last - m.strike < 2:            # hit at once: the smear is drawn while everyone stands
		last = m.strike + 2
	for i in range(m.strike, mini(last, m.shots.size() - 1) + 1):
		var s := m.shots[i]
		var mask := LookMeasure.mask_of(s.smear, m.size)
		var here := mask.count(1)
		if here < 4 or here > mask.size() * LOUD:
			continue
		seen += 1
		begun = i if begun < 0 else begun
		var way := _way(m, i, round_)
		wide = wide or _turned_far(m, i)
		var tip := (s.points.tip as Vector2 - s.root) * m.zoom * m.fine + m.origin * m.fine
		var near := INF
		for k in mask.size():
			if mask[k] == 0:
				continue
			var p := Vector2(k % m.size.x, k / m.size.x)
			near = minf(near, p.distance_squared_to(tip))
			all += 1
			on += int(way[k] == 1)
		beside = maxf(beside, _beside(mask, way, m.size.x) / m.fine / m.zoom)
		near = maxf(sqrt(near) - 1.0, 0.0) / m.fine / m.zoom
		if near < gap:
			gap = near
			step = m.n(i)
	return {"seen": seen, "begun": begun, "gap": gap, "step": step, "beside": beside, "on": on, "all": all, "wide": wide}


## How far the smear reaches out of the way of the blade: 9 of 10 squares are nearer.
static func _beside(mask: PackedByteArray, way: PackedByteArray, wide: int) -> float:
	var out: Array[Vector2] = []
	var on: Array[Vector2] = []
	for k in mask.size():
		if way[k] == 1:
			on.append(Vector2(k % wide, k / wide))
		elif mask[k] == 1:
			out.append(Vector2(k % wide, k / wide))
	var all := mask.count(1)
	var far: Array[float] = []
	for i in range(0, out.size(), maxi(out.size() / 60, 1)):
		var best := INF
		for q in on:
			best = minf(best, out[i].distance_squared_to(q))
		far.append(sqrt(best))
	far.sort()
	var skip := int(all * 0.1 / maxi(out.size() / 60, 1))
	return far[far.size() - 1 - skip] if far.size() > skip and not on.is_empty() else 0.0


## The squares the blade has passed in the last steps, a little wider.
static func _way(m: LookMeasure, i: int, round_: bool) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(m.masks[0].size())
	var wide := maxi(roundi(m.high * m.zoom * m.fine * 0.10), 2)
	var before := {}
	for k in range(maxi(i - TRACE, maxi(m.strike - 2, 0)), i + 1):        # the pull back is no part of the blow
		var s := m.shots[k]
		if not (s.points.has("tip") and s.points.has("hand")):
			continue
		var now := {"tip": (s.points.tip - m.shots[i].root) * m.zoom * m.fine + m.origin * m.fine, "hand": (s.points.hand - m.shots[i].root) * m.zoom * m.fine + m.origin * m.fine}
		if before.is_empty():
			before = now
		# between two steps the blade turns round the hand: go along the arc, not along the chord
		var a: Vector2 = before.tip - before.hand
		var b: Vector2 = now.tip - now.hand
		var turn := a.angle_to(b)
		if round_ and absf(turn) > FAR:
			turn -= signf(turn) * TAU
		var parts := clampi(ceili(maxf(absf(turn) * b.length(), before.hand.distance_to(now.hand)) / wide), 1, 40)
		for n in parts + 1:
			var part := float(n) / parts
			var hand: Vector2 = before.hand.lerp(now.hand, part)
			var blade := Vector2.from_angle(a.angle() + turn * part) * lerpf(a.length(), b.length(), part)
			_stroke(out, m.size, hand, hand + blade, wide)
		before = now
	return out


static func _turned_far(m: LookMeasure, i: int) -> bool:
	for k in range(maxi(i - TRACE, maxi(m.strike - 2, 0)) + 1, i + 1):
		var a := m.shots[k - 1].points
		var b := m.shots[k].points
		if a.has("tip") and a.has("hand") and b.has("tip") and b.has("hand") and absf((a.tip - a.hand as Vector2).angle_to(b.tip - b.hand)) > FAR:
			return true
	return false


static func _stroke(out: PackedByteArray, size: Vector2i, a: Vector2, b: Vector2, wide: int) -> void:
	var n := maxi(ceili(a.distance_to(b) / wide), 1)
	for k in n + 1:
		var p := Vector2i(a.lerp(b, float(k) / n).round())
		for y in range(maxi(p.y - wide, 0), mini(p.y + wide + 1, size.y)):
			for x in range(maxi(p.x - wide, 0), mini(p.x + wide + 1, size.x)):
				out[y * size.x + x] = 1


## Which part of hero and blade is covered from the contact to the end of the freeze: the worst step.
static func hidden(m: LookMeasure) -> Dictionary:
	if m.contact < 0:
		return {}
	var out := {"hero": -1.0, "by_effects": 0.0, "by_foe": 0.0, "blade": null, "step": -1, "steps_over": 0}
	var last := m.contact + 1
	while last < m.shots.size() and m.shots[last].frozen:
		last += 1
	for i in range(m.contact, mini(last + 1, m.shots.size())):
		var one := _covered(m, i)
		out.steps_over += int(one.hero > float(LookMeasure.LIMITS.hidden))
		if one.hero > out.hero:
			for key: String in ["hero", "by_effects", "by_foe"]:
				out[key] = snappedf(one[key], 0.01)
			out.step = m.n(i)
		if one.blade != null and (out.blade == null or one.blade > out.blade):
			out.blade = snappedf(one.blade, 0.01)
	if out.blade == null:
		m.unknown.append("blade hidden or not: the actor gives no tip and hand, or draws no blade between them")
	return out


static func _covered(m: LookMeasure, i: int) -> Dictionary:
	var s := m.shots[i]
	var body := _small(s.body, m.size)
	var whole := _small(s.whole, m.size)
	var foe := _small(s.foe, m.size) if s.foe != null else PackedByteArray()
	var blade := PackedByteArray()
	if s.points.has("tip") and s.points.has("hand") and (s.points.tip as Vector2).distance_to(s.points.hand) > m.high * 0.15:
		blade.resize(m.masks[0].size())
		var at := m.origin * m.fine
		_stroke(blade, m.size, (s.points.hand - s.root) * m.zoom * m.fine + at, (s.points.tip - s.root) * m.zoom * m.fine + at, 1)
	var all := 0
	var gone := 0
	var foes := 0
	var steel := 0
	var steel_gone := 0
	for k in body.size() / 4:
		if body[k * 4 + 3] < 230:
			continue
		var there := not blade.is_empty() and blade[k] == 1
		all += 1
		steel += int(there)
		if _near(body, whole, k * 4):
			continue
		gone += 1
		steel_gone += int(there)
		foes += int(not foe.is_empty() and foe[k * 4 + 3] > 230 and _near(foe, whole, k * 4))
	return {"hero": float(gone) / maxi(all, 1), "by_foe": float(foes) / maxi(all, 1), "by_effects": float(gone - foes) / maxi(all, 1), "blade": float(steel_gone) / steel if steel >= 4 else null}


static func _small(image: Image, to: Vector2i) -> PackedByteArray:
	if image.get_size() == to and image.get_format() == Image.FORMAT_RGBA8:
		return image.get_data()
	var copy: Image = image.duplicate()
	copy.convert(Image.FORMAT_RGBA8)
	copy.resize(to.x, to.y, Image.INTERPOLATE_NEAREST)
	return copy.get_data()


static func _near(a: PackedByteArray, b: PackedByteArray, k: int) -> bool:
	return absi(a[k] - b[k]) < 50 and absi(a[k + 1] - b[k + 1]) < 50 and absi(a[k + 2] - b[k + 2]) < 50

class_name LookPaths
extends RefCounted
## What LookMeasure reads from places over time: the arc of the blade tip, hair and cloth that move on.

## The way of the tip from the wind-up to the end of the strike.
static func tip(m: LookMeasure) -> Dictionary:
	if m.strike < 0 or not m.shots[m.strike].points.has("tip"):
		if m.strike >= 0:
			m.unknown.append("tip path: the actor gives no tip")
		return {}
	var last := m.strike
	while last + 1 < m.shots.size() and m.shots[last + 1].phase == "active":
		last += 1
	var way: Array[Vector2] = []
	var longest := 0.0
	var long := 0.0
	for i in range(maxi(m.first - 1, 0), last + 1):
		if not m.shots[i].points.has("tip"):
			continue
		var p: Vector2 = m.shots[i].points.tip - m.shots[i].root        # seen from the body, so a run adds no bend
		if way.is_empty() or p.distance_to(way[-1]) > m.high * 0.05:
			if not way.is_empty():
				longest = maxf(longest, p.distance_to(way[-1]))
				long += p.distance_to(way[-1])
			way.append(p)
	return {"places": way.size(), "length_px": snappedf(long, 0.1), "longest_step_px": snappedf(longest, 0.1), "kinks": _kinks(m, last), "beside_px": _beside(m, last)}


## From the named tip to the nearest place where the body draws something, in most of the steps.
static func _beside(m: LookMeasure, last: int) -> float:
	var all: Array[float] = []
	for i in range(m.first, last + 1):
		if not m.shots[i].points.has("tip"):
			continue
		var tip: Vector2 = ((m.shots[i].points.tip - m.shots[i].root) * m.zoom + m.origin) * m.fine
		var best := INF
		for k in m.masks[i].size():
			if m.masks[i][k] == 1:
				best = minf(best, tip.distance_squared_to(Vector2(k % m.size.x, k / m.size.x)))
		all.append(maxf(sqrt(best) - 1.0, 0.0) / m.fine / m.zoom)
	all.sort()
	return snappedf(all[all.size() / 2], 0.1)


## Steps in which the blade turns the other way round. Once is right: from pulling back to hitting. Between two steps farther
## apart than 120 degrees nobody can say which way it went.
static func _kinks(m: LookMeasure, last: int) -> Array[int]:
	var out: Array[int] = []
	var side := 0.0                             # degrees turned in this direction
	var back := 0
	for i in range(m.first, last + 1):
		var a := _blade(m, i - 1)
		var b := _blade(m, i)
		var turn := rad_to_deg(a.angle_to(b))
		if absf(turn) > 120.0 or a == Vector2.ZERO or b == Vector2.ZERO:
			side = 0.0
			continue
		if side == 0.0 or signf(turn) == signf(side) or turn == 0.0:
			side += turn
		elif absf(turn) >= float(LookMeasure.LIMITS.kink):
			back += 1
			if (i > m.strike + 1 or back > 1) and absf(side) >= float(LookMeasure.LIMITS.kink):
				out.append(m.n(i))
			side = turn
	return out


static func _blade(m: LookMeasure, i: int) -> Vector2:
	var s := m.shots[i]
	return (s.points.tip as Vector2) - (s.points.hand if s.points.has("hand") else s.root - Vector2(0, m.high * 0.6)) if s.points.has("tip") else Vector2.ZERO


## Hair, cloth, tails: do they move on while the body holds its picture? The points loose_... say it for each one.
static func loose(m: LookMeasure) -> Dictionary:
	var names: Array = m.shots[m.first].points.keys().filter(func(k: String) -> bool: return k.begins_with("loose_"))
	var held := 0
	var moved := 0
	var often := {}                              # name -> held steps in which it moved
	for i in range(m.first, m.shots.size()):
		var a := m.shots[i - 1]
		var b := m.shots[i]
		var still := b.frame == a.frame if b.frame != "" else b.frozen
		if not still:
			continue
		held += 1
		var any := m.change[i] > 0.0
		for id: String in names:
			if (b.points[id] - b.root).distance_to(a.points[id] - a.root) > 0.3:
				often[id] = often.get(id, 0) + 1
				any = true
		moved += int(any)
	if held == 0:
		m.unknown.append("loose parts: the body never holds a picture, or nobody says when")
		return {"held_steps": 0, "moved_steps": null, "parts": names.size(), "moving": 0}
	return {"held_steps": held, "moved_steps": moved, "part": snappedf(float(moved) / held, 0.01), "parts": names.size(),
		"moving": often.values().filter(func(n: int) -> bool: return n >= held * 0.5).size()}

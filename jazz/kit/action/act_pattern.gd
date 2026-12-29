class_name ActPattern
extends RefCounted
## The attacks of foes and bosses, as data: {"type": "fan", "count": 5, "warn": 30, "recover": 40, ...}.
## Every pattern lives in three parts: warn (begin() has chosen its places, mark() shows them), attack (run() for each step) and recover.
## So what is announced is what comes: a target chosen at the start of the warning does not move any more.
## Types and their numbers (all optional):
##   strike  box, active, lunge                  a blow ahead            charge  speed, steps, dizzy            runs until a wall stops it
##   leap    steps, shock                        jumps on the hero       swoop   speed, steps                   dives where the hero stood
##   aimed   shots, every, shot                  one after the other     fan     count, spread, shots, every    several at once
##   ring    count, shots, every, turn           to all sides            spiral  arms, steps, every, turn       turning arms
##   lob     count, spread, steps                falls on the hero       rain    columns, every, gap            from the top of the picture
##   wave    sides, speed                        along the ground        beam    active, high                   a line to the edge
##   blink   steps, away, then strike            gone, and there again   summon  kind, count, most              more foes
## `shot` is shot data for ActShots. A game may add its own: ActPattern.extra["name"] = func(foe: ActFoe, p: Dictionary, t: int) -> bool (true: done).

const TYPES: Array[String] = ["strike", "charge", "leap", "swoop", "aimed", "fan", "ring", "spiral", "lob", "rain", "wave", "beam", "blink", "summon"]
const CLIPS: Dictionary = {"strike": "hook", "charge": "shoulder", "leap": "jump", "swoop": "flying_kick", "aimed": "projectile", "fan": "projectile", "lob": "throw_item", "wave": "overhead", "blink": "dash"}
## What is px in a pattern and in a shot: it grows in ActFoe.scaled().
const PX: Array[String] = ["box", "lunge", "speed", "shock", "gap", "high", "away"]
const SHOT_PX: Array[String] = ["speed", "size", "pull", "knock", "launch"]
const BLINK_WAIT: int = 14                                     # steps it stands there again before the blow
const RED: Color = Color("#ff4f64")

static var extra: Dictionary = {}


static func clip(p: Dictionary) -> String:
	return p.get("clip", CLIPS.get(p.type, "super_pose"))


static func problems(p: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not p.has("type"):
		out.append("a pattern has no type")
	elif not p.type in TYPES and not extra.has(p.type):
		out.append("nobody knows the pattern type '%s'" % p.type)
	if int(p.get("warn", 24)) < 15:
		out.append("a warning of %d steps is too short to see, 15 is the least" % p.warn)
	return out


## The pattern for a foe k times as tall. `spread` is px for a lob and degrees for a fan.
static func grow(p: Dictionary, k: float) -> void:
	ActAttack.grow(p, PX + (["spread"] if p.type == "lob" else []), k)
	ActAttack.grow(p.get("shot", {}), SHOT_PX, k)


## A number of px of the pattern, or the usual one for a foe of this height.
static func px(a: ActFoe, p: Dictionary, key: String, usual: float) -> float:
	return p.get(key, usual * a.tall)


## Start of the warning: turns to the hero and chooses the places.
static func begin(a: ActFoe, p: Dictionary) -> void:
	a.mem = {"at": a.position, "done": {}, "goal": a.target_feet()}
	a.face_target()
	if p.type == "rain":
		var n: int = p.get("columns", 5)
		var gap := px(a, p, "gap", 36.0)
		var view := ActWorld.view()
		var spots: Array[float] = []
		for i in n:
			spots.append(clampf(a.mem.goal.x + (i - (n - 1) * 0.5) * gap, view.position.x + a.px(10), view.end.x - a.px(10)))
		a.mem["spots"] = spots


## The step of the attack in which the blow or the first shot comes.
static func first(p: Dictionary) -> int:
	return int(p.get("steps", 24)) + BLINK_WAIT if p.type == "blink" else 0


## One step of the attack; t counts from 0. True when it is over.
static func run(a: ActFoe, p: Dictionary, t: int) -> bool:
	if extra.has(p.type):
		return extra[p.type].call(a, p, t)
	match p.type:
		"strike": return _strike(a, p, t)
		"charge": return _charge(a, p, t)
		"leap": return _leap(a, p, t)
		"swoop": return _swoop(a, p, t)
		"wave": return _wave(a, p, t)
		"beam": return _beam(a, p, t)
		"blink": return _blink(a, p, t)
		"summon": return _summon(a, p, t)
		_: return _fire(a, p, t)


static func _blow(a: ActFoe, p: Dictionary, r: Rect2i, weight: String = "mid") -> void:
	var dir := a.facing if absf(a.vel.x) < 0.1 else signi(roundi(signf(a.vel.x)))
	var w := ActWeight.of(p.get("weight", weight))
	ActBox.strike(a.hurt.team, r, {"name": p.type, "damage": p.get("damage", a.data.damage), "dir": dir, "kind": "blow", "from": a, "weight": w,
		"freeze": p.get("freeze", ActWeight.freeze(w)), "pierces_guard": p.get("pierces_guard", false)}, a.mem.done)


static func _strike(a: ActFoe, p: Dictionary, t: int) -> bool:
	var n: int = p.get("active", 6)
	a.vel.x = a.facing * px(a, p, "lunge", 1.2) if a.flies() or a.ground_ahead(a.facing, a.px(4)) else 0.0
	a.fall_and_move()
	_blow(a, p, ActAttack.turned(p.get("box", Rect2i(0, -a.size.y, a.size.x + a.px(14), a.size.y - a.px(4))), a.position, a.facing))
	return t >= n - 1


static func _charge(a: ActFoe, p: Dictionary, t: int) -> bool:
	a.vel.x = a.facing * px(a, p, "speed", 3.0)
	a.fall_and_move()
	if t % 5 == 0:
		ActJuice.dust(a.position, -a.facing)
	_blow(a, p, a.box().grow(1))
	if a.wall != 0 and p.get("dizzy", 0) > 0:
		ActJuice.shake(0.5)
		a.stagger(p.dizzy)
		return false
	if a.wall != 0 or (not p.get("over_edges", false) and not a.ground_ahead(a.facing, a.px(6))):
		return true
	return t >= int(p.get("steps", 70)) - 1


static func _leap(a: ActFoe, p: Dictionary, t: int) -> bool:
	var n: int = p.get("steps", 36)
	if t == 0:
		var way: Vector2 = a.mem.goal - a.position
		a.vel = Vector2(clampf(way.x / n, -5.0 * a.tall, 5.0 * a.tall), way.y / n - a.pull() * (n + 1) / 2.0)
		a.on_floor = false
	else:
		a.vel.y += a.pull()
	var x := a.vel.x
	a.move(a.vel)
	a.vel.x = x if a.wall == 0 else 0.0
	_blow(a, p, a.hurt.rect())
	if a.on_floor and t > 2:
		a.vel.x = 0.0
		ActJuice.shake(0.2 if a.size.y < a.px(40) else 0.55)
		var shock: int = p.get("shock", 0)
		if shock > 0:
			_blow(a, p, Rect2i(int(a.position.x) - shock, int(a.position.y) - a.px(10), shock * 2, a.px(10)))
			ActJuice.dust(a.position + Vector2(-shock * 0.5, 0), -2.0)
			ActJuice.dust(a.position + Vector2(shock * 0.5, 0), 2.0)
		return true
	return t > n * 4


static func _swoop(a: ActFoe, p: Dictionary, t: int) -> bool:
	if t == 0:
		a.mem["v"] = a.middle().direction_to(a.mem.goal - Vector2(0, a.px(10))) * px(a, p, "speed", 3.0)
	a.vel = a.mem.v
	a.move(a.vel)
	_blow(a, p, a.hurt.rect())
	return t >= int(p.get("steps", 34)) - 1 or a.wall != 0 or a.head_hit or (t > 4 and a.on_floor and a.mem.v.y > 0.3)


## aimed, fan, ring, spiral, lob and rain: volleys from the pool.
static func _fire(a: ActFoe, p: Dictionary, t: int) -> bool:
	if not a.flies():
		a.vel.x = 0.0
		a.fall_and_move()
	var pool := ActShots.current
	var every: int = maxi(p.get("every", 10), 1)
	var n: int = p.get("shots", 1)
	match p.type:
		"spiral": n = int(p.get("steps", 90)) / every
		"rain": n = (a.mem.spots as Array).size()
	if pool == null or n <= 0:
		return true
	if t % every == 0:
		var i := t / every
		var team := a.hurt.team
		var from := a.muzzle()
		var to := a.target_middle() if p.get("follow", true) else Vector2(a.mem.goal) - Vector2(0, a.px(14))
		var shot: Dictionary = {"damage": a.data.damage, "owner": a, "speed": (2.6 if p.type == "rain" else 2.0) * a.tall, "size": a.px(5), "knock": a.tall}.merged(p.get("shot", {}), true)
		match p.type:
			"aimed": pool.aimed(team, from, to, shot)
			"fan": pool.fan(team, from, to, shot.merged({"count": p.get("count", 5), "spread": p.get("spread", 60.0)}, true))
			"ring": pool.ring(team, a.middle(), shot.merged({"count": p.get("count", 12)}, true), i * float(p.get("turn", 15.0)))
			"spiral": pool.ring(team, a.middle(), shot.merged({"count": p.get("arms", 3)}, true), i * float(p.get("turn", 13.0)))
			"lob":
				var many: int = p.get("count", 1)
				for k in many:
					pool.arc(team, from, to + Vector2((k - (many - 1) * 0.5) * px(a, p, "spread", 40.0), a.px(14)), shot.merged({"steps": p.get("steps", 50), "pull": shot.get("pull", 0.15 * a.tall)}, true))
			"rain":
				var top := Vector2i(int(a.mem.spots[i]), maxi(ActWorld.view().position.y + 4, int(to.y) - a.px(170)))
				while ActWorld.solid(Rect2i(top - Vector2i(4, 4), Vector2i(8, 8))) and top.y < to.y:
					top.y += 4                 # out from under the ceiling
				pool.fire(team, Vector2(top), Vector2(0, shot.speed), shot)
		a.fired.emit(p.type)
	return t >= (n - 1) * every


static func _wave(a: ActFoe, p: Dictionary, _t: int) -> bool:
	a.vel.x = 0.0
	a.fall_and_move()
	ActJuice.shake(0.4)
	for side: int in ([1, -1] if p.get("sides", 2) == 2 else [a.facing]):
		var shot: Dictionary = {"damage": a.data.damage, "owner": a, "size": a.px(12), "clip": "wave"}.merged(p.get("shot", {}), true)
		if ActShots.current != null:
			ActShots.current.fire(a.hurt.team, a.position + Vector2(side * (a.size.x / 2 + a.px(4)), -int(shot.size) / 2 - 1), Vector2(side * px(a, p, "speed", 2.4), 0), shot)
	a.fired.emit(p.type)
	return true


static func beam_box(a: ActFoe, p: Dictionary) -> Rect2i:
	var view := ActWorld.view()
	var high := roundi(px(a, p, "high", 10.0))
	var y := int(a.muzzle().y) - high / 2
	var x := int(a.position.x) + a.facing * a.size.x / 2
	var edge := view.end.x if a.facing > 0 else view.position.x
	return Rect2i(mini(x, edge), y, absi(edge - x), high)


static func _beam(a: ActFoe, p: Dictionary, t: int) -> bool:
	if not a.flies():
		a.vel.x = 0.0
		a.fall_and_move()
	ActJuice.shake(0.08)
	_blow(a, p, beam_box(a, p))
	return t >= int(p.get("active", 24)) - 1


static func _blink(a: ActFoe, p: Dictionary, t: int) -> bool:
	var gone: int = p.get("steps", 24)
	if t == 0:
		a.hurt.on = false
		ActJuice.burst(a.middle(), 8, a.data.colour)
	a.visible = t >= gone
	if t == gone:
		var goal := a.target_feet()
		var away := roundi(px(a, p, "away", 34.0))
		var side := -1 if a.target_facing() > 0 else 1       # behind the hero, or in front when there is a wall
		for s: int in [side, -side]:
			var there := Vector2(goal.x + s * away, a.position.y)
			var b := a.box()
			if not ActWorld.solid(Rect2i(b.position + Vector2i(there - a.position), b.size)) and ActWorld.view().has_point(Vector2i(there) - Vector2i(0, a.px(8))):
				a.place(there)
				break
		a.face_target()
		a.hurt.on = true
		ActJuice.burst(a.middle(), 8, a.data.colour)
	if t < gone + BLINK_WAIT:
		return false
	return _strike(a, p, t - gone - BLINK_WAIT)


static func _summon(a: ActFoe, p: Dictionary, _t: int) -> bool:
	a.mem.children = a.children.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.st != "dead")
	a.children = a.mem.children
	for i in int(p.get("count", 2)):
		if a.children.size() >= int(p.get("most", 4)):
			break
		var foe := ActFoe.make(p.get("kind", "walker"), p.get("over", {})).scaled(a.tall)
		a.get_parent().add_child(foe)
		var x := a.position.x + (1 if i % 2 == 0 else -1) * (a.size.x + a.px(12 + 16 * (i / 2)))
		foe.place(Vector2(x, a.position.y - (a.px(30) if foe.flies() else 0)))
		if ActWorld.solid(foe.box()):
			foe.place(a.position)
		ActJuice.burst(foe.middle(), 6, foe.data.colour)
		a.children.append(foe)
	a.fired.emit(p.type)
	return true


## Shows on the ground and in the air what is coming. `k` 0..1 is how far the warning has come. Drawn at the place of the foe.
static func mark(c: ActFoe, p: Dictionary, k: float) -> void:
	var on := int(k * 12.0) % 2 == 0 or ActJuice.calm
	var soft := Color(RED, 0.25 + 0.35 * k)
	var big := c.tall
	match p.type:
		"rain":
			for x: float in c.mem.spots:
				var view := ActWorld.view()
				c.draw_rect(Rect2(x - 3 * big - c.position.x, view.position.y - c.position.y, 6 * big, view.size.y), Color(RED, 0.10 + 0.12 * k))
				if on:
					c.draw_rect(Rect2(x - 3 * big - c.position.x, view.position.y + 2 - c.position.y, 6 * big, 3 * big), RED)
		"beam":
			var r := beam_box(c, p)
			c.draw_rect(Rect2(Vector2(r.position) - c.position + Vector2(0, r.size.y * 0.5 * (1.0 - k)), Vector2(r.size.x, maxf(r.size.y * k, 1.0))), soft)
		"leap":
			var at: Vector2 = c.mem.goal - c.position
			var wide: float = maxf(p.get("shock", 0), c.size.x * 0.5) * k
			c.draw_rect(Rect2(at.x - wide, at.y - 2 * big, wide * 2.0, 2 * big), soft)
		"charge":
			for i in 3:
				if int(k * 10.0 + i) % 3 != 0:
					var x := c.facing * (c.size.x * 0.5 + (6.0 + i * 7.0) * big)
					c.draw_polyline([Vector2(x, -c.size.y * 0.7), Vector2(x + c.facing * 4 * big, -c.size.y * 0.5), Vector2(x, -c.size.y * 0.3)], RED, big)
		"wave":
			c.draw_rect(Rect2(-c.size.x * 0.5 - 14 * k * big, -3 * big, c.size.x + 28 * k * big, 3 * big), soft)
		"aimed", "fan", "ring", "spiral", "lob":
			c.draw_circle(c.muzzle() - c.position, (2.0 + 4.0 * k) * big, soft)
			c.draw_circle(c.muzzle() - c.position, (1.0 + 1.5 * k) * big, Color.WHITE if on else RED)

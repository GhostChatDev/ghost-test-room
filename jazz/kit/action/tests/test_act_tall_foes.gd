extends TestKit
## A foe or a boss made k times as tall for a bigger picture is the same foe: it warns, strikes, flies and falls in the same steps,
## and everything it does is k times as long. Each scene is played three times: 320 x 180, 480 x 270 and 960 x 540.

const HALL: Array = [
	"........................................", "........................................", "........................................", "........................................", "........................................", "........................................",
	"........................................", "........................................", "........................................", "........P...............................", "########################################"]
const TALL: Array[float] = [1.5, 3.0]
const STEPS: int = 260
## Pattern types that no kind of foe has: with their own numbers only, so that every default is asked.
const BARE: Array[String] = ["strike", "charge", "leap", "swoop", "aimed", "fan", "ring", "spiral", "lob", "rain", "wave", "beam", "blink", "summon"]

var hero: ActHero
var foe: ActFoe
var rest: Array[Node] = []


func run() -> void:
	await frames(2)
	for which: String in ActFoe.KINDS:
		await _same(which, func() -> ActFoe: return ActFoe.make(which, {"touch": which != "shield"}), 100.0)
	for type in BARE:
		await _same("a boss with only {type: %s}" % type, func() -> ActFoe:
			return ActBoss.from({"hp": 60, "patterns": {"a": {"type": type, "shock": 30} if type == "leap" else {"type": type}}, "phases": [{"from": 1.0, "order": ["a"], "rest": 20, "speed": 1.1}]}), 150.0)
	await _same("an own foe", func() -> ActFoe:
		return ActFoe.make("walker", {"size": Vector2i(20, 30), "speed": 1.0, "sight": 60, "pattern": {"type": "strike", "warn": 20, "box": Rect2i(4, -24, 30, 12), "lunge": 2.4}}), 90.0)
	await _hit()
	await _slide()
	_untouched()


func _clean() -> void:
	for n: Variant in rest + [hero, foe] + (foe.children if is_instance_valid(foe) else []):
		if is_instance_valid(n):
			(n as Node).free()
	rest = []


func _open(k: float, made: Callable, at: float) -> void:
	_clean()
	await frames(1)
	ActStep.reset()
	hero = ActHero.new()
	var map := ActMap.make(HALL, roundi(16 * k))
	var cam := ActCamera.new()
	cam.size = Vector2i(Vector2(320, 180) * k)
	cam.limits = Rect2i(0, 0, roundi(640 * k), roundi(176 * k))
	rest = [map, ActShots.new(), cam]
	for n: Node in [rest[0], rest[1], hero, cam]:
		root.add_child(n)
	hero.set_feel(ActFeel.preset("blade").scaled(k))
	hero.control = func() -> int: return 0
	hero.place(map.spawn("P"))
	cam.follow(hero)
	foe = made.call()
	if k != 1.0:
		foe = foe.scaled(k)
	root.add_child(foe)
	foe.place(Vector2(80 + at, 90 if foe.flies() else 160) * k)
	if foe is ActBoss:
		(foe as ActBoss).start()


## The first attack from the warning to its end, step by step, in px of the small picture.
func _film(k: float, made: Callable, at: float) -> Array[Dictionary]:
	await _open(k, made, at)
	var out: Array[Dictionary] = []
	for i in STEPS:
		await physics_frame
		if foe.st == "move" and out.any(func(o: Dictionary) -> bool: return o.st in ["recover", "dizzy"]):
			break
		var shots: Array = ActShots.current.list.map(func(s: Dictionary) -> Vector2: return s.at / k)
		out.append({"st": foe.st, "at": foe.position / k, "hero": hero.position / k, "hp": hero.hp, "shots": shots, "wide": ActShots.current.list.map(func(s: Dictionary) -> float: return s.size / k), "called": foe.children.map(func(c: ActFoe) -> Vector2: return Vector2(c.size) / k)})
	return out


## Whole pixels hide a little of a small way, so the same thing one or two steps earlier or later is the same thing.
func _same(title: String, made: Callable, at: float) -> void:
	var small := await _film(1.0, made, at)
	var seen: Array[String] = []
	for s in small:
		if not s.st in seen:
			seen.append(s.st)
	check("warn" in seen and ("recover" in seen or "dizzy" in seen), "%s: it warns and attacks %s" % [title, seen])
	for k in TALL:
		var tall := await _film(k, made, at)
		var other: Array[String] = []
		var off := 0.0
		for i in small.size():
			var s := small[i]
			var near_ := tall.slice(maxi(i - 2, 0), i + 3)
			if not near_.any(func(t: Dictionary) -> bool: return t.st == s.st and t.hp == s.hp and t.called.size() == s.called.size() and absi(t.shots.size() - s.shots.size()) <= 1):
				other.append("step %d %s" % [i, s.st])
				continue
			var of := func(what: Callable) -> float: return near_.map(what).min()
			off = maxf(off, of.call(func(t: Dictionary) -> float: return t.at.distance_to(s.at)))
			off = maxf(off, of.call(func(t: Dictionary) -> float: return t.hero.distance_to(s.hero)))
			for n: Vector2 in (s.shots if s.shots.size() == 1 else s.shots.slice(1, -1)):         # the first and the last may just come or go
				off = maxf(off, of.call(func(t: Dictionary) -> float: return t.shots.reduce(func(best: float, m: Vector2) -> float: return minf(best, m.distance_to(n)), 99.0)))
			for n in s.called.size():
				if near_[0].called.size() == s.called.size() and near_[0].called[n].distance_to(s.called[n]) > 0.6:
					other.append("step %d: it called a foe of %s small px" % [i, near_[0].called[n]])
			if not s.wide.is_empty() and tall[mini(i, tall.size() - 1)].wide.any(func(w: float) -> bool: return absf(w - s.wide[0]) > 0.5):
				other.append("step %d: shots of %s px" % [i, tall[i].wide])
		check(absi(small.size() - tall.size()) <= 3 and other.size() <= 2 and off <= 4.0, "%s, %.1f times as tall: %d steps, as the small one's %d; at most %.1f small px away, %d steps differ %s" % [title, k, tall.size(), small.size(), off, other.size(), other.slice(0, 3)])


## The big hero's blows throw and push the big foe as high and as far as the small one's; it falls and hops the same.
func _hit() -> void:
	var made := func() -> ActFoe: return ActFoe.make("walker", {"hp": 99, "speed": 0.0, "sight": 0, "touch": false})
	var hops := func() -> ActFoe: return ActFoe.make("jumper", {"hp": 99, "sight": 1, "touch": false})
	for what: Array in [["thrown by the third blow", "slash_3", made, 74.0, 160.0], ["pushed by the first blow", "slash_1", made, 74.0, 160.0], ["dropped from high up", "", made, 150.0, 20.0], ["hopping", "", hops, 150.0, 160.0]]:
		var ways: Array[Vector3] = []
		for k: float in [1.0, 1.5, 3.0]:
			await _open(k, what[2], what[3])
			foe.place(Vector2(80 + what[3], what[4]) * k)
			foe.go("move")
			await frames(4)
			var from := foe.position
			if what[1] != "":
				hero.start_attack(what[1])
			var most := 0.0
			var steps := 0
			for i in 90:
				await physics_frame
				most = maxf(most, absf(from.y - foe.position.y) / k)
				steps += int(not foe.on_floor)
			ways.append(Vector3((foe.position.x - from.x) / k, most, steps))
		for i in [1, 2]:
			check(ways[0].length() > 5.0 and absf(ways[i].x - ways[0].x) <= 3.0 and absf(ways[i].y - ways[0].y) <= 2.0 and absf(ways[i].z - ways[0].z) <= 3.0, "%s (way and height in small px, steps in the air): %s, the small one %s" % [what[0], ways[i], ways[0]])


## Hurt on the ground, the hero slides a part of his height. And a beam is as thick beside a tall boss as beside a small one.
func _slide() -> void:
	var ways: Array[float] = []
	var thick: Array[float] = []
	for k: float in [1.0, 1.5, 3.0]:
		await _open(k, func() -> ActFoe: return ActFoe.make("shooter"), 150.0)
		await frames(3)
		var from := hero.position.x
		hero.take({"damage": 1, "dir": 1})
		hero.vel = Vector2(1.6 * k, 0.0)
		await frames(17)
		ways.append((hero.position.x - from) / k)
		thick.append(ActPattern.beam_box(foe, {"type": "beam"}).size.y / k)
	check(ways[0] > 5.0 and absf(ways[1] - ways[0]) < 1.0 and absf(ways[2] - ways[0]) < 1.0, "hurt he slides %s small px" % [ways])
	check(thick == [10.0, 10.0, 10.0], "a beam is %s small px thick" % [thick])


## Whoever scales one foe does not change the next one that is made.
func _untouched() -> void:
	_clean()
	var plan := {"patterns": {"a": {"type": "strike", "box": Rect2i(0, -10, 20, 8)}}, "phases": [{"from": 1.0, "order": ["a"], "speed": 1.0}]}
	var before := str(plan, ActFoe.KINDS)
	var made: Array[ActFoe] = [ActBoss.from(plan), ActBoss.from(plan).scaled(1.5).scaled(2.0), ActFoe.make("walker").scaled(3.0), ActFoe.make("walker")]
	check(made[1].size == made[0].size * 3 and made[1].data.phases[0].speed == 3.0 and is_equal_approx(made[1].tall, 3.0), "1.5 and then 2 times is 3 times: %s" % [made[1].size])
	check(str(plan, ActFoe.KINDS) == before and made[3].size == Vector2i(14, 16), "the plan and the kinds of foes stay as they were")
	for f in made:
		f.free()

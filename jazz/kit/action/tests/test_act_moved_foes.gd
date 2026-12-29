extends TestKit
## The signal moved for foes and bosses: warn, swing, hurt, bounce, land and die, once each, with place, way and weight.

const ROOM: Array = ["....................", "....................", "....................", "....................", "....................", "....................", "....................", "...................#", "...................#", "...........w.......#", "####################"]

var foe: ActFoe
var hero: ActHero
var map: ActMap
var told: Array[Dictionary] = []


func run() -> void:
	await frames(2)
	await _attack()
	await _thrown()
	await _die()
	await _boss()
	_clean()


func _clean() -> void:
	for n: Variant in [hero, map] + (foe.children + [foe] if is_instance_valid(foe) else []):
		if is_instance_valid(n):
			n.free()
	ActStep.reset()


func _setup(who: ActFoe, hero_at: float) -> void:
	_clean()
	map = ActMap.make(ROOM)
	hero = ActHero.new()
	hero.control = func() -> int: return 0
	hero.god = true
	foe = who
	for n: Node in [map, hero, foe]:
		root.add_child(n)
	hero.place(Vector2(hero_at, 160))
	foe.place(map.spawn("w"))
	told = []
	foe.moved.connect(func(word: String, how: Dictionary) -> void: told.append({"what": word, "how": how, "st": foe.st, "t": foe.t, "running": ActStep.running(), "frame": Engine.get_physics_frames()}))


func words(only: Array = []) -> Array:
	return told.map(func(e: Dictionary) -> String: return e.what).filter(func(w: String) -> bool: return only.is_empty() or w in only)


func one(what: String) -> Dictionary:
	var all := told.filter(func(e: Dictionary) -> bool: return e.what == what)
	return all[0] if all.size() == 1 else {"how": {}, "st": "", "t": -1}


func _until(what: String, limit: int = 300) -> int:
	for i in limit:
		if what in words():
			return i
		await physics_frame
	return -1


func _attack() -> void:
	await _setup(ActFoe.make("walker", {"rest": 999}), 160.0)
	await _until("swing")
	await frames(60)
	check(words() == ["warn", "swing"], "one attack: %s" % [words()])
	check(one("warn").how.get("type") == "strike" and one("swing").st == "attack" and one("swing").t == 0, "it warns, and swings on the first step that can hit")
	await _setup(ActFoe.make("walker", {"rest": 999, "pattern": {"type": "blink", "warn": 20, "steps": 24}}), 160.0)
	await _until("swing")
	check(one("swing").t == 24 + ActPattern.BLINK_WAIT, "who blinks away swings when it is back and strikes, step %d" % one("swing").t)
	# The sound of a blade begins before its touch: it must know from the first attack on when that will be.
	var off: Array[String] = []
	for type: String in ActPattern.TYPES:
		for warn: Variant in [null, 31]:
			await _setup(ActFoe.make("walker", {"rest": 999, "touch": false, "sight": 200, "sight_y": 200, "pattern": {"type": type}.merged({"warn": warn} if warn != null else {})}), 120.0)
			await _until("swing", 120)
			var steps: int = one("swing").get("frame", 0) - one("warn").get("frame", 0)
			if one("warn").how.get("startup", -1) != steps:
				off.append("%s: says %s, was %d" % [type, one("warn").how.get("startup"), steps])
	check(off.is_empty(), "warn says in how many steps the swing comes, for each kind of attack %s" % [off])


func _thrown() -> void:
	await _setup(ActFoe.make("walker", {"rest": 999, "sight": 0, "hp": 50}), 40.0)
	await frames(5)
	ActBox.strike(ActBox.HERO, foe.box(), {"damage": 1, "dir": 1, "knock": 4.0, "launch": 4.0, "weight": "heavy"}, {})
	check(words() == ["hurt"] and one("hurt").how.weight == ActWeight.HEAVY and one("hurt").how.push.is_equal_approx(Vector2(1, -1).normalized()), "hit from below: %s" % [told])
	check(foe.box().has_point(one("hurt").how.at), "at a place on its body: %s" % one("hurt").how.get("at"))
	await frames(100)
	check(words() == ["hurt", "bounce", "land"], "thrown against a wall and down: %s" % [words()])
	near(one("bounce").how.get("speed", 0.0), 4.0, 0.01, "the wall knows how fast it came")
	check(one("land").how.get("weight", 0) >= 1 and told.all(func(e: Dictionary) -> bool: return e.running), "the landing has a weight, and nothing is told while the time stands still")
	await _setup(ActFoe.make("walker", {"rest": 999, "sight": 0, "poise": 99, "hp": 50}), 40.0)
	await frames(5)
	foe.take({"damage": 1, "dir": 1})
	check(words() == ["hurt"] and foe.st != "stun", "a heavy one goes on, but it is told")
	await _setup(ActFoe.make("shield", {"rest": 999, "sight": 0}), 40.0)
	await frames(5)
	check(foe.take({"damage": 1, "dir": 1}) == "block" and words().is_empty(), "a blow on the shield is no hurt: the hero hears of it in his hit")


func _die() -> void:
	await _setup(ActFoe.make("walker", {"rest": 999, "sight": 0, "hp": 2}), 40.0)
	await frames(5)
	ActBox.strike(ActBox.HERO, foe.box(), {"damage": 9, "dir": -1, "knock": -2.0, "weight": "finisher"}, {})
	ActBox.strike(ActBox.HERO, foe.box(), {"damage": 9, "dir": -1, "knock": -2.0, "weight": "finisher"}, {})
	check(words() == ["hurt", "die"] and one("die").how.push == Vector2.LEFT and one("die").how.has("at"), "the last blow: hurt, then die, once: %s" % [words()])


func _boss() -> void:
	var b := ActBoss.from({"hp": 20, "patterns": {"a": {"type": "strike", "warn": 30}}, "phases": [{"from": 1.0, "order": ["a"]}, {"from": 0.5, "order": ["a"]}]})
	await _setup(b, 130.0)
	b.start()
	await _until("swing")
	check(words(["warn", "swing"]) == ["warn", "swing"], "a boss tells the same words: %s" % [words()])
	told = []
	b.take({"damage": 11, "dir": 1, "weight": "mid"})
	b.take({"damage": 11, "dir": 1, "weight": "mid"})
	check(words() == ["hurt"] and b.st == "change", "while it changes nothing hurts it: %s" % [words()])
	await frames(ActBoss.CHANGE_STEPS + 5)
	told = []
	b.take({"damage": 99, "dir": 1})
	check(words() == ["hurt", "die"], "and its end: %s" % [words()])

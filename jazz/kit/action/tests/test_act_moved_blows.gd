extends TestKit
## The signal moved for blows: wind when it begins, swing on its first step that can hit, hit with place, way and weight, hurt and die.

const FLAT: Array = [
	"....................", "....................", "....................", "....................", "....................", "....................",
	"....................", "....................", "....................", "...P................", "####################"]
const A: int = ActInput.ATTACK

var hero: ActHero
var map: ActMap
var shots: ActShots
var posts: Array[ActBody] = []
var answer: String = "hit"
var told: Array[Dictionary] = []
var bits: int = 0


func run() -> void:
	await frames(2)
	await _one_blow()
	await _row()
	await _answers()
	await _slam()
	await _shot()
	await _hurt()
	await _setup("blade", [])


## A hero, and posts that count their hits.
func _setup(which: String, at: Array) -> void:
	for n: Node in [hero, map, shots] + posts:
		if is_instance_valid(n):
			n.free()
	posts.clear()
	ActStep.reset()
	if at.is_empty():
		return
	map = ActMap.make(FLAT)
	shots = ActShots.new()
	hero = ActHero.new()
	hero.set_feel(ActFeel.preset(which))
	bits = 0
	hero.control = func() -> int: return bits
	for n: Node in [map, shots, hero]:
		root.add_child(n)
	hero.place(map.spawn("P"))
	for x: float in at:
		var post := ActBody.new()
		root.add_child(post)
		post.place(Vector2(x, 160))
		post.add_child(ActBox.make(post, ActBox.FOE, func(_hit: Dictionary) -> String: return answer))
		posts.append(post)
	await frames(4)
	told = []
	hero.moved.connect(func(word: String, how: Dictionary) -> void: told.append({"what": word, "how": how, "t": hero.t, "running": ActStep.running(), "frame": Engine.get_physics_frames()}))


func press(b: int, n: int = 1) -> void:
	bits = b
	await frames(n)
	bits = 0


func all(what: String) -> Array:
	return told.filter(func(e: Dictionary) -> bool: return e.what == what)


func words() -> Array:
	return told.map(func(e: Dictionary) -> String: return e.what)


func _one_blow() -> void:
	await _setup("blade", [84.0])
	await press(A, 2)
	await frames(40)
	check(words() == ["wind", "swing", "hit"], "one blow that lands: %s" % [words()])
	if told.size() < 3:
		return
	var a: ActAttack = hero.feel.attacks.slash_1
	check(told[0].t == 0 and told[1].t == a.startup and told[2].t == a.startup, "wind at its step 0, swing and hit at the first step that can hit: %s" % [told.map(func(e: Dictionary) -> int: return e.t)])
	check(told[0].how.move == "slash_1" and told[0].how.weight == ActWeight.MID and told[1].how.move == "slash_1", "they say which one and how heavy: %s" % [told[0].how])
	var hit: Dictionary = told[2].how
	check(hit.weight == ActWeight.MID and hit.result == "hit" and hit.other == posts[0] and hit.combo == 1, "the hit says whom and how: %s" % [hit])
	check(Rect2(posts[0].box()).grow(1).has_point(hit.at) and hit.at.x < 84.0 and hit.at.y > 134.0, "it is at the skin of the foe that looks at him: %s" % hit.at)
	check(hit.push == Vector2.RIGHT, "and goes that way: %s" % hit.push)
	await _setup("blade", [36.0])
	await press(A | ActInput.LEFT, 2)
	await frames(40)
	check(all("hit").size() == 1 and all("hit")[0].how.push == Vector2.LEFT and all("hit")[0].how.at.x > 36.0, "to the left everything is turned round")
	await _setup("blade", [84.0])
	await press(A | ActInput.UP, 2)
	await frames(30)
	check(all("hit").size() == 1 and all("hit")[0].how.push.y < -0.9, "a launcher pushes up: %s" % [all("hit")])
	await _setup("blade", [300.0])
	await press(A, 2)
	await frames(40)
	check(words() == ["wind", "swing"], "a blow at nobody: %s" % [words()])
	var off: Array[String] = []
	for which: String in ["blade", "pixel480"]:
		for blow: String in ActFeel.preset(which).attacks:
			await _setup(which, [300.0])
			hero.feel.chain = [blow]
			await press(A, 2)
			await frames(20)
			if told.size() < 2 or told[0].how.get("startup") != told[1].frame - told[0].frame:
				off.append("%s: %s" % [blow, told.map(func(e: Dictionary) -> Array: return [e.what, e.frame, e.how.get("startup")])])
	check(off.is_empty(), "wind says in how many steps the swing comes %s" % [off])


## The number of the row goes up with every blow, not with every foe in it, and a pause ends it.
func _row() -> void:
	await _setup("blade", [84.0, 88.0])
	for i in 12:
		await press(A)
		await frames(4)
	var row := all("hit").map(func(e: Dictionary) -> int: return e.how.combo)
	check(row.slice(0, 6) == [1, 1, 2, 2, 3, 3], "two foes in each of three blows: %s" % [row])
	await frames(ActHero.COMBO_WAIT + 30)
	told = []
	await press(A)
	await frames(20)
	check(all("hit")[0].how.combo == 1, "after a pause it begins again")
	hero.take({"damage": 1, "dir": 1})
	await frames(40)
	told = []
	await press(A)
	await frames(20)
	check(not all("hit").is_empty() and all("hit")[0].how.combo == 1, "and after being hurt")


func _answers() -> void:
	for a: String in ["block", "parry", "miss"]:
		answer = a
		await _setup("blade", [84.0])
		await press(A, 2)
		await frames(40)
		var got := all("hit").map(func(e: Dictionary) -> String: return e.how.result)
		check(got == ([] if a == "miss" else [a]) and hero.combo == 0, "a foe that answers '%s': %s, no row of hits" % [a, got])
	answer = "hit"


func _slam() -> void:
	await _setup("runner", [300.0])
	await press(ActInput.JUMP, 14)
	await press(ActInput.DOWN | A, 2)
	await frames(60)
	check(words().slice(0, 5) == ["jump", "wind", "apex", "swing", "land"] or words().slice(0, 4) == ["jump", "wind", "swing", "land"], "a slam from the air: %s" % [words()])
	check(all("land").size() == 1 and all("land")[0].how.weight == ActWeight.FINISHER, "a finisher comes down with weight 4, from any height: %s" % [all("land")])


func _shot() -> void:
	await _setup("blade", [150.0])
	await press(ActInput.SHOOT, 2)
	await frames(30)
	check(all("hit").size() == 1 and all("hit")[0].how.other == posts[0] and all("hit")[0].how.weight == ActWeight.LIGHT, "his shot tells it for him: %s" % [all("hit")])


func _hurt() -> void:
	await _setup("blade", [300.0])
	hero.take({"damage": 3, "dir": -1})
	check(words() == ["hurt"] and told[0].how.damage == 3 and told[0].how.push.x < 0.0 and told[0].how.push.y < 0.0, "hurt from the right, thrown to the left: %s" % [told])
	hero.take({"damage": 3, "dir": -1})
	hero.hurt.safe = 0
	await frames(30)
	told = []
	hero.take({"damage": 99, "dir": 1})
	hero.take({"damage": 99, "dir": 1})
	await frames(60)
	check(words() == ["hurt", "die", "land"], "the last one: hurt, die, and the body comes down: %s" % [words()])
	await _setup("blade", [84.0])
	await press(A, 2)
	hero.take({"damage": 1, "dir": 1})
	await frames(30)
	check(all("swing").is_empty() and all("hit").is_empty(), "a blow that is broken off never swings: %s" % [words()])
	check(told.all(func(e: Dictionary) -> bool: return e.running), "nothing is told while the time stands still")

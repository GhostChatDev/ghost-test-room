extends TestKit
## What makes hands happy, beyond jump buffer, coyote time, corners and cancels (test_act_hero, test_act_fight): a float at the top of a
## jump, a dash asked for too early, a wall kick a little too late, a launcher that is followed by holding jump, a foe that bounces.

const J: int = ActInput.JUMP
const A: int = ActInput.ATTACK
const D: int = ActInput.DASH
const R: int = ActInput.RIGHT
const L: int = ActInput.LEFT
const UP: int = ActInput.UP
const FLOOR: float = 320.0

var hero: ActHero
var map: ActMap
var foe: ActFoe
var bits: int = 0
var told: Array[Array] = []


func run() -> void:
	await frames(2)
	await _top()
	await _air()
	await _early_dash()
	await _late_kick()
	await _hard_landing()
	await _follow()
	await _on_their_heads()
	await _bounce()
	_clean()


func _clean() -> void:
	for n: Node in [hero, map, foe]:
		if n != null:
			n.free()
	hero = null
	map = null
	foe = null


## A room of 640 x 320 px; the wall on the right begins at 624.
func _setup(feel: ActFeel, foe_at: float = 0.0, data: Dictionary = {}) -> void:
	_clean()
	ActStep.reset()
	bits = 0
	var lines: Array = range(20).map(func(_i: int) -> String: return "#" + ".".repeat(38) + "#")
	map = ActMap.make(lines + ["#".repeat(40)])
	root.add_child(map)
	hero = ActHero.new()
	hero.set_feel(feel)
	root.add_child(hero)
	hero.place(Vector2(200, FLOOR))
	hero.control = func() -> int: return bits
	told = []
	hero.moved.connect(func(what: String, how: Dictionary) -> void: told.append([what, how]))
	if foe_at > 0.0:
		foe = ActFoe.make("walker", {"hp": 999, "speed": 0.0, "touch": false, "rest": 99999, "sight": 0}.merged(data))
		root.add_child(foe)
		foe.place(Vector2(200 + foe_at, FLOOR))
	await steps(4)


## Holds these buttons for n steps.
func steps(n: int, what: int = 0) -> void:
	bits = what
	await frames(n)
	await process_frame


func blade(change: Dictionary = {}) -> ActFeel:
	var f := ActFeel.preset("blade")
	for key: String in change:
		f.set(key, change[key])
	return f


## [px it goes up, steps in the air, steps in the highest 4 px] of a jump held for so long.
func _jump(feel: ActFeel, hold: int) -> Array:
	await _setup(feel)
	bits = J
	var out: Array = [0, 0, 0]
	var ys: Array[float] = []
	for i in 90:
		await steps(1, J if i < hold else 0)
		if hero.on_floor:
			break
		ys.append(hero.position.y)
	out[0] = roundi(FLOOR - ys.min())
	out[1] = ys.size()
	out[2] = ys.filter(func(y: float) -> bool: return y <= ys.min() + 4).size()
	return out


func _top() -> void:
	var plain: Array = await _jump(blade(), 60)
	var slow: Array = await _jump(blade({"apex_part": 0.5}), 60)
	check(absi(slow[0] - plain[0]) <= 1, "half the pull at the top leaves the height: %d and %d px" % [plain[0], slow[0]])
	check(slow[2] >= plain[2] * 1.3 and slow[1] - plain[1] <= 8, "but he floats there %d steps instead of %d (%d and %d in the air)" % [slow[2], plain[2], slow[1], plain[1]])
	var let: Array = await _jump(blade({"apex_part": 0.5}), 20)
	check(let[1] < slow[1], "who lets go at the top comes down at once: %d steps in the air" % let[1])
	var short: Array = await _jump(blade({"apex_part": 0.5}), 3)
	check(short[0] < slow[0] * 0.6, "a tap is still a short jump: %d px" % short[0])
	var heavy: Array = await _jump(blade({"fall_ratio": 1.6}), 60)
	check(heavy[0] == plain[0] and heavy[1] <= plain[1] - 3, "with fall_ratio 1.6 he goes as high and is down %d steps earlier" % [plain[1] - heavy[1]])


func _air() -> void:
	await _setup(blade())
	await steps(20, R)
	await steps(4, R | J)
	check(hero.vel.x == hero.feel.run_speed, "in the air he keeps his run")
	await steps(hero.feel.air_steps * 2, L | J)
	check(hero.st == "air" and hero.vel.x == -hero.feel.run_speed, "and is at full speed the other way %d steps later" % (hero.feel.air_steps * 2))


func _early_dash() -> void:
	for early: int in [4, 9]:
		await _setup(blade({"air_dashes": 0}))
		hero.place(Vector2(200, FLOOR - 60))
		hero.go("air")
		var there := 0
		while not hero.on_floor:              # how long the way down is
			await steps(1)
			there += 1
		hero.place(Vector2(200, FLOOR - 60))
		hero.vel = Vector2.ZERO
		hero.on_floor = false
		hero.go("air")
		await steps(there - early)
		await steps(1, D)
		await steps(early + 1)
		check((hero.st == "dash") == (early == 4), "a dash asked for %d steps before the floor: %s" % [early, hero.st])


func _late_kick() -> void:
	for late: int in [3, 5, 12]:
		await _setup(blade())
		hero.place(Vector2(600, FLOOR - 140))
		hero.go("air")
		await steps(24, R)
		var slid := hero.st == "wall"
		await steps(late, L)
		var off := roundi(624.0 - hero.box().end.x)
		await steps(1, L | J)
		check(slid and (told.any(func(e: Array) -> bool: return e[0] == "jump" and e[1].kind == "wall")) == (late != 12), "jump %d steps after he left the wall, %d px off it: %s" % [late, off, "no kick" if late == 12 else "a kick"])


func _hard_landing() -> void:
	for rest: int in [0, 6]:
		await _setup(blade({"hard_rest": rest}))
		hero.place(Vector2(200, FLOOR - 110))
		hero.go("air")
		while not hero.on_floor:
			await steps(1)
		var x := hero.position.x
		await steps(6, R)
		check((hero.position.x == x) == (rest > 0), "hard_rest %d: %d px in the 6 steps after a deep fall" % [rest, hero.position.x - x])
		await steps(6, R)
		check(hero.vel.x == hero.feel.run_speed, "then he runs")
	await _setup(blade({"hard_rest": 6}))
	hero.place(Vector2(200, FLOOR - 110))
	hero.go("air")
	while not hero.on_floor:
		await steps(1)
	await steps(1, J)
	check(hero.st == "air" and hero.vel.y < 0.0, "a jump needs no rest")


func _follow() -> void:
	var f := blade()
	(f.attacks["rise"] as ActAttack).follow = 66.0
	check(f.problems().is_empty(), "nothing to complain about")
	for hold: int in [0, 60, 14]:
		await _setup(f, 22.0)
		await steps(2, UP | A)
		var top := FLOOR
		var foe_top := FLOOR
		for i in 80:
			await steps(1, J if i < hold else 0)
			top = minf(top, hero.position.y)
			foe_top = minf(foe_top, foe.position.y)
		if hold == 0:
			check(top == FLOOR and foe_top < FLOOR - 40, "a launcher alone: the foe goes up %d px, he stays" % (FLOOR - foe_top))
		else:
			near(FLOOR - top, 66.0, 1.5, "jump held for %d steps: he goes up behind it as far as follow says" % hold)
	await _setup(f, 22.0)
	await steps(2, UP | A | J)            # pressed with the blow: that press is long forgotten when he may leave, only the hand is still down
	var high := 0.0
	for i in 50:
		await steps(1, J)
		high = maxf(high, FLOOR - hero.position.y)
	near(high, 66.0, 1.5, "a button that is only held is enough")
	await _setup(f)
	await steps(2, UP | A)
	await steps(24, J)
	check(hero.position.y == FLOOR or FLOOR - hero.position.y < 55.0, "a launcher that hits nobody leads nowhere by itself")
	(f.attacks["rise"] as ActAttack).cancel_hit = {}
	check(f.problems().size() == 1, "follow without a step for it is told: %s" % [f.problems()])


## Down and blow in the air: from one head to the next, with a new dash each time.
func _on_their_heads() -> void:
	var f := blade()
	f.add([{"name": "drop", "clip": "flying_kick", "startup": 3, "active": 40, "recovery": 6, "box": Rect2i(-6, -8, 14, 12), "weight": "heavy", "damage": 3, "slam": 5.0, "bounce": 4.4, "knock": 0.0}])
	f.specials["air_down"] = "drop"
	await _setup(f, 1.0, {"size": Vector2i(20, 24)})
	hero.place(Vector2(200, FLOOR - 70))
	hero.go("air")
	hero.air_dashes = 0
	hero.vel = Vector2.ZERO
	var times := 0
	for i in 150:
		await steps(1, ActInput.DOWN | (A if hero.st == "air" and hero.vel.y >= 0.0 and i % 2 == 0 else 0))
		if told.size() > 0 and told[-1][0] == "hit":
			told.append(["seen", {}])
			times += 1
			var still := 0
			while hero.st == "attack" and still < 20:
				still += 1
				await steps(1)
			check(still == ActWeight.freeze(ActWeight.HEAVY) + 1, "the blow is seen as long as the time stands still, %d steps" % (still - 1))
			check(hero.vel.y < 0.0 and hero.air_dashes == f.air_dashes, "off its head he goes up again, with a new dash")
		if times == 3:
			break
	check(times == 3 and not told.any(func(e: Array) -> bool: return e[0] == "land"), "three times without touching the floor")


func _bounce() -> void:
	for part: float in [0.0, 0.5]:
		await _setup(blade(), 100.0, {"bounce": part})
		var heard: Array[String] = []
		foe.moved.connect(func(what: String, _how: Dictionary) -> void: heard.append(what))
		foe.take({"damage": 1, "launch": 5.2, "weight": ActWeight.MID, "dir": 1})
		await steps(14)
		var y := foe.position.y
		foe.take({"damage": 1, "launch": -8.0, "weight": ActWeight.HEAVY, "dir": 1})
		await steps(1)
		check(foe.position.y - y >= 7.0, "a launch below 0 throws down whom it meets in the air: %d px in a step" % (foe.position.y - y))
		var up := 0.0
		for i in 60:
			await steps(1)
			if "bounce" in heard:
				up = maxf(up, FLOOR - foe.position.y)
		check(("bounce" in heard) == (part > 0.0) and (up > 8.0) == (part > 0.0) and heard[-1] == "land" and heard.count("land") == 1 and foe.st != "fly", "bounce %.1f: %s, up again %d px" % [part, heard, up])
	await _setup(blade(), 100.0)
	foe.take({"damage": 1, "launch": -8.0, "weight": ActWeight.HEAVY, "dir": 1})
	check(foe.st == "stun", "on its feet it only stumbles")

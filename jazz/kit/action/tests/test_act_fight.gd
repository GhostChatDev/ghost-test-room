extends TestKit
## What the hero does with blade, gun, parry and health, with real buttons against a post that counts its hits.

const FLAT: Array = [
	"....................", "....................", "....................", "....................", "....................", "....................",
	"....................", "....................", "....................", "...P................", "####################"]

var hero: ActHero
var map: ActMap
var shots: ActShots
var post: ActBody
var got: Array[Dictionary] = []
var names: Array[String] = []


func _setup(which: String, post_at: float = 0.0) -> void:
	_clean()
	await frames(1)
	ActStep.reset()
	map = ActMap.make(FLAT)
	root.add_child(map)
	shots = ActShots.new()
	root.add_child(shots)
	hero = ActHero.new()
	hero.feel = ActFeel.preset(which)
	root.add_child(hero)
	hero.place(map.spawn("P"))
	got = []
	names = []
	hero.attacked.connect(func(n: String) -> void: names.append(n))
	if post_at > 0.0:
		post = ActBody.new()
		root.add_child(post)
		post.place(Vector2(post_at, 160))
		post.add_child(ActBox.make(post, ActBox.FOE, func(hit: Dictionary) -> String:
			got.append(hit)
			return "hit"))
	await steps(5)


func _clean() -> void:
	for n: Node in [hero, map, shots, post]:
		if is_instance_valid(n):
			n.free()
	post = null
	for a: String in ActInput.ACTIONS:
		Input.action_release(a)


func steps(n: int) -> void:
	await frames(n)
	await process_frame


func press(action: String, n: int = 1) -> void:
	Input.action_press(action)
	await steps(n)
	Input.action_release(action)


func run() -> void:
	ActInput.setup()
	await frames(2)
	await _test_chain()
	await _test_cancel()
	await _test_air()
	await _test_hurt()
	await _test_parry()
	await _test_gun()
	await _test_dangers()
	_clean()


func _test_chain() -> void:
	await _setup("blade", 84.0)
	for i in 14:
		await press("act_attack")
		await steps(4)
	var first := names.slice(0, 4)
	check(first == ["slash_1", "slash_2", "slash_3", "slash_1"], "pressing on gives the whole chain and starts again: %s" % [first])
	check(got.size() == names.size() or got.size() == names.size() - 1, "every attack hit the post once (%d attacks, %d hits)" % [names.size(), got.size()])
	await steps(60)
	names.clear()
	await press("act_attack")
	await steps(50)
	await press("act_attack")
	await steps(30)
	check(names == ["slash_1", "slash_1"], "after a pause the chain starts from the front: %s" % [names])
	# A press while the time stands still is not lost.
	await _setup("blade", 84.0)
	await press("act_attack")
	while ActStep.running():
		await steps(1)
	await press("act_attack")
	await steps(1)
	var still := not ActStep.running() or ActStep.left() == 0
	await steps(16)
	check(still and names == ["slash_1", "slash_2"], "a press during the freeze of a hit counts")


## In which step of slash_1 does a dash come through, when it is asked for in every step?
func _dash_step(post_at: float) -> int:
	await _setup("blade", post_at)
	await press("act_attack")
	var last := -1
	for i in 60:
		hero.buf[ActInput.DASH] = 2
		if hero.st == "attack":
			last = hero.t
		elif last >= 0:
			return last + 1 if hero.st == "dash" else -1
		await steps(1)
	return -1


func _test_cancel() -> void:
	var a: ActAttack = ActFeel.preset("blade").attacks["slash_1"]
	var hit := await _dash_step(84.0)
	var air := await _dash_step(0.0)
	check(hit == a.cancel_hit["dash"], "after a hit slash_1 lets a dash in at step %d (table: %d)" % [hit, a.cancel_hit["dash"]])
	check(air == a.cancel["dash"], "without a hit only at step %d (table: %d)" % [air, a.cancel["dash"]])
	await _setup("hunter")
	await press("act_attack")
	hero.buf[ActInput.JUMP] = 5
	await steps(4)
	check(hero.st == "attack" and hero.on_floor, "what is not in the table does not break in")
	hero.go("hurt")
	hero.buf[ActInput.ATTACK] = 5
	await steps(2)
	check(hero.st == "hurt", "who is hurt can not attack")


func _test_air() -> void:
	await _setup("runner", 52.0)
	hero.position.y -= 70
	hero.on_floor = false
	hero.go("air")
	Input.action_press("act_down")
	await press("act_attack")
	await steps(8)
	var waits := hero.vel == Vector2.ZERO
	await steps(40)
	Input.action_release("act_down")
	check(names == ["slam"] and waits, "down and attack in the air: waits, then comes down")
	check(got.size() == 1 and hero.on_floor and got[0].damage == 6, "the slam hits once, body and landing together (%d)" % got.size())
	await _setup("hunter", 56.0)
	hero.position.y -= 70
	hero.on_floor = false
	hero.go("air")
	Input.action_press("act_down")
	await press("act_attack")
	var up := 0.0
	for i in 40:
		await steps(1)
		up = minf(up, hero.vel.y)
	Input.action_release("act_down")
	check(up <= -4.0 and got.size() >= 1, "a kick from above bounces up at %.1f px a step" % up)


func _hit(damage: int, dir: int = -1, kind: String = "blow") -> Dictionary:
	return {"damage": damage, "dir": dir, "kind": kind, "strength": 2, "freeze": 0}


func _strike(damage: int, kind: String = "blow", dir: int = -1) -> String:
	var r := ActBox.strike(ActBox.FOE, hero.box(), _hit(damage, dir, kind), {})
	return r[0].result if not r.is_empty() else "nothing"


func _test_hurt() -> void:
	await _setup("blade")
	var x := hero.position.x
	check(_strike(3) == "hit" and hero.hp == hero.feel.max_hp - 3 and hero.st == "hurt", "a blow of 3 takes 3 of %d" % hero.feel.max_hp)
	var safe := 0
	while _strike(1) == "nothing" and safe < 100:
		await steps(1)
		safe += 1
	check(safe == 60 and hero.hp == hero.feel.max_hp - 4, "then nothing hurts for %d steps" % safe)
	check(hero.position.x < x, "it is pushed away from the blow")
	hero.hurt.safe = 0
	var gone := [0]
	hero.died.connect(func() -> void: gone[0] += 1)
	_strike(99)
	check(hero.hp == 0 and hero.st == "dead" and gone[0] == 1 and _strike(1) == "nothing", "at 0 it is out, once")
	Input.action_press("act_right")
	await steps(80)
	Input.action_release("act_right")
	check(hero.st == "dead" and hero.on_floor, "and lies on the floor without moving")
	hero.revive(map.spawn("P"))
	check(hero.hp == hero.feel.max_hp and hero.st == "air", "revive() gives it back")
	# Health that comes back by hitting, only soon enough, only what was lost.
	for wait: int in [30, 100]:
		await _setup("hunter", 76.0)
		hero.feel.hurt_knock = Vector2.ZERO
		_strike(5, "blow", -1)
		hero.facing = 1
		await steps(wait)
		await press("act_attack")
		await steps(30)
		check(hero.hp == hero.feel.max_hp - (3 if wait == 30 else 5), "hitting back %d steps later: %d of %d health" % [wait, hero.hp, hero.feel.max_hp])
	await _setup("runner")
	await press("act_dash")
	await steps(3)
	var during := _strike(3)
	await steps(16)
	check(during == "nothing" and _strike(3) == "hit", "a roll is safe in the middle and not at its end")


class Hitter extends Node:
	var shaken := 0
	func stagger() -> void:
		shaken += 1


func _test_parry() -> void:
	await _setup("runner")
	var foe := Hitter.new()
	root.add_child(foe)
	await press("act_special")
	await steps(3)
	var blow := _hit(5).merged({"from": foe})
	var r := ActBox.strike(ActBox.FOE, hero.box(), blow, {})
	check(r[0].result == "parry" and hero.hp == hero.feel.max_hp and foe.shaken == 1 and hero.st == "stand", "a parry in time: no harm, the foe staggers, the hero is free at once")
	await steps(40)
	await press("act_special")
	await steps(hero.feel.parry + 1)
	check(_strike(5) == "hit" and hero.hp == hero.feel.max_hp - 5, "too early is a hit")
	foe.free()


func _test_gun() -> void:
	await _setup("gunner")
	var ways := {}
	hero.shot.connect(func(_c: bool) -> void: ways[posmod(roundi(rad_to_deg(shots.list.back().v.angle())), 360)] = true)
	for keys: Array in [[], ["act_up"], ["act_up", "act_right"], ["act_right"], ["act_down", "act_right"], ["act_down"], ["act_down", "act_left"], ["act_left"], ["act_up", "act_left"]]:
		shots.clear()
		Input.action_press("act_aim")
		for k: String in keys:
			Input.action_press(k)
		await steps(1)
		await press("act_shoot", 2)
		for k: String in keys:
			Input.action_release(k)
		await steps(8)
	Input.action_release("act_aim")
	check(ways.size() == 8, "it fires to eight sides: %s" % [ways.keys()])
	check(hero.position.x == map.spawn("P").x, "with the aim button it stands still")
	await steps(80)
	shots.clear()
	hero.facing = 1
	Input.action_press("act_shoot")
	await steps(35)
	var n := shots.list.size()
	Input.action_release("act_shoot")
	check(n == 5, "holding the button fires every 7 steps: %d shots in 35" % n)
	Input.action_press("act_down")
	await steps(3)
	shots.clear()
	await press("act_shoot", 2)
	Input.action_release("act_down")
	check(hero.size.y == hero.feel.crouch_height and shots.list[0].at.y > 145.0, "crouched it fires low (y %d) and is %d px high" % [shots.list[0].at.y, hero.size.y])
	await _setup("blade")
	for i in 6:
		await press("act_shoot", 2)
		await steps(8)
	check(shots.count_of(hero) <= 3, "never more than its 3 own shots at once")
	await steps(80)
	Input.action_press("act_shoot")
	await steps(50)
	shots.clear()
	Input.action_release("act_shoot")
	await steps(2)
	check(shots.list.size() == 1 and shots.list[0].damage == 5, "held for 45 steps and let go: the big shot")


func _test_dangers() -> void:
	await _setup("blade")
	map.change(Vector2i(8, 9), ActMap.SPIKES)
	Input.action_press("act_right")
	await steps(60)
	Input.action_release("act_right")
	check(hero.hp == hero.feel.max_hp - 4, "spikes cost 4 once")
	await steps(70)
	for x in range(12, 20):
		map.change(Vector2i(x, 10), ActMap.AIR)
	hero.place(Vector2(150, 160))
	await steps(20)
	var ground := hero.safe_ground
	hero.hp = 10
	Input.action_press("act_right")
	await steps(60)
	Input.action_release("act_right")
	check(hero.hp == 6 and hero.position.distance_to(ground) < 60.0, "a fall costs 4 and it stands on safe ground again (hp %d, %s, ground was %s)" % [hero.hp, hero.position, ground])

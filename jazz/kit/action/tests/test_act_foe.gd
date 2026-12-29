extends TestKit
## Foes from data: every kind warns first, stays quiet outside of the picture, can be juggled, and shows its weak moment.

const HALL: Array = [
	"........................................", "........................................", "........................................", "........................................", "........................................", "........................................",
	"........................................", "........................................", "........................................", "...P....................................", "########################################"]

var hero: ActHero
var map: ActMap
var shots: ActShots
var foe: ActFoe
var log_: Array[String] = []


func _setup(which: String, at: float, over: Dictionary = {}) -> void:
	_clean()
	await frames(1)
	ActStep.reset()
	map = ActMap.make(HALL)
	shots = ActShots.new()
	hero = ActHero.new()
	for n: Node in [map, shots, hero]:
		root.add_child(n)
	hero.control = func() -> int: return 0
	hero.place(map.spawn("P"))
	foe = ActFoe.make(which, over)
	root.add_child(foe)
	foe.place(Vector2(at, 100 if foe.flies() else 160))
	log_ = []
	foe.warned.connect(func(_t: String) -> void: log_.append("warn"))
	foe.attacked.connect(func(_t: String) -> void: log_.append("attack"))


func _clean() -> void:
	for n: Variant in [hero, map, shots, foe]:
		if is_instance_valid(n):
			(n as Node).free()


func steps(n: int) -> void:
	await frames(n)
	await process_frame


func run() -> void:
	await frames(2)
	for which: String in ActFoe.KINDS:
		await _test_kind(which)
	await _test_out_of_sight()
	await _test_shield()
	await _test_charger()
	await _test_juggle()
	await _test_death()
	await _test_as_drawn()
	_clean()


## The hero stands still: it is warned in time, and then it really is hit.
func _test_kind(which: String) -> void:
	await _setup(which, 100.0, {"touch": false})
	var warn_at := -1
	var warned := 0
	var early := false
	for i in 400:
		await steps(1)
		if foe.st == "warn":
			warned += 1
			early = early or hero.hp < hero.feel.max_hp
		if foe.st == "attack" and warn_at < 0:
			warn_at = warned
		if hero.hp < hero.feel.max_hp:
			break
	var wanted: int = ActFoe.KINDS[which].pattern.warn
	check(warn_at >= 15 and warn_at <= 40 and absi(warn_at - wanted) <= 1, "%s: warns for %d steps before the first attack" % [which, warn_at])
	check(not early and hero.hp < hero.feel.max_hp and log_.slice(0, 2) == ["warn", "attack"], "%s: then it hits who stays there" % which)


## With a camera the foe stands just outside, wide awake and near enough: it must stay quiet for 10 seconds.
func _test_out_of_sight() -> void:
	for which: String in ["shooter", "charger", "flyer"]:
		await _setup(which, 300.0, {"sight": 400, "sight_y": 400, "speed": 0.0, "hp": 99})
		var cam := ActCamera.new()
		root.add_child(cam)
		cam.limits = Rect2i(0, 0, 640, 176)
		cam.follow(hero)
		await steps(20)
		var awake := foe.st != "sleep"
		log_.clear()
		foe.place(Vector2(350, foe.position.y))        # picture ends at 320
		foe.go("move")
		foe.rest_left = 0
		var fired := [0]
		foe.fired.connect(func(_t: String) -> void: fired[0] += 1)
		await steps(400)
		var quiet: bool = log_.is_empty() and fired[0] == 0 and shots.list.is_empty()
		foe.place(Vector2(290, foe.position.y))
		await steps(60)
		check(awake and quiet and log_.has("warn"), "%s: quiet for 400 steps outside of the picture, warns when it is inside" % which)
		# Leaves the picture while it warns: the attack does not come.
		foe.go("move")
		foe.rest_left = 0
		await steps(3)
		var warns := foe.st == "warn"
		log_.clear()
		foe.place(Vector2(400, foe.position.y))
		await steps(60)
		check(warns and not log_.has("attack"), "%s: a warning that leaves the picture ends without an attack" % which)
		cam.free()


func _blow(damage: int, launch: float = 0.0, dir: int = 1) -> String:
	var hit := {"damage": damage, "dir": dir, "launch": launch, "knock": 0.5 * dir, "stun": 14, "freeze": 0, "strength": 1}
	var r := ActBox.strike(ActBox.HERO, foe.hurt.rect(), hit, {})
	return r[0].result if not r.is_empty() else "nothing"


func _test_shield() -> void:
	await _setup("shield", 200.0, {"hp": 50, "touch": false})
	await steps(5)
	check(foe.facing == -1 and _blow(3) == "block" and foe.hp == 50, "shield: a blow from the front is blocked")
	check(_blow(3, 0.0, -1) == "hit" and foe.hp == 47, "shield: from behind it hits")
	await steps(20)
	hero.place(Vector2(228, 160))
	await steps(10)
	var slow := foe.facing == -1
	await steps(30)
	check(slow and foe.facing == 1, "shield: it needs %d steps to turn around" % foe.data.turn)
	foe.go("recover")
	foe.pattern = foe.data.pattern
	check(_blow(3, 0.0, -foe.facing) == "hit", "shield: open while it recovers")


func _test_charger() -> void:
	await _setup("charger", 120.0, {"touch": false, "hp": 60})
	map.change(Vector2i(1, 9), ActMap.SOLID)
	hero.hurt.on = false
	for i in 200:
		await steps(1)
		if foe.st == "dizzy":
			break
	check(foe.st == "dizzy" and foe.wall_near(-1, 3), "charger: it runs into the wall and is dizzy")
	await steps(60)
	check(foe.st == "dizzy" or foe.st == "move", "charger: open for a long time")
	foe.go("move")
	_blow(2)
	var goes_on := foe.st == "move"
	_blow(4)
	check(goes_on and foe.st == "stun", "charger: small blows do not stop it, five points do")


func _test_juggle() -> void:
	await _setup("walker", 200.0, {"hp": 500, "touch": false})
	await steps(5)
	_blow(1, 4.0)
	check(foe.st == "fly", "a launching blow lifts it off its feet")
	var tops: Array[float] = []
	var count := 1
	for i in 40:
		var top := foe.position.y
		var from := foe.position.y
		for k in 10:
			await steps(1)
			top = minf(top, foe.position.y)
		tops.append(from - top)
		if _blow(1) != "hit":
			break
		count += 1
	check(count == foe.data.juggle, "it can be kept in the air for %d hits" % count)
	check(tops[0] > tops[tops.size() - 1], "each hit lifts it less: %s px" % [tops])
	await steps(100)
	check(foe.juggled == 0 and foe.on_floor and _blow(1) == "hit", "it stands up and can be hit again")
	await _setup("walker", 200.0, {"hp": 500, "touch": false, "weight": 0.0})
	await steps(5)
	_blow(1, 4.0)
	check(foe.st != "fly" and foe.on_floor, "a heavy one stays on its feet")


func _test_death() -> void:
	await _setup("walker", 200.0)
	var gone := [0]
	foe.died.connect(func(_f: ActFoe) -> void: gone[0] += 1)
	_blow(3)
	_blow(3)
	_blow(3)
	check(gone[0] == 1, "it dies once")
	await steps(40)
	check(not is_instance_valid(foe), "and is taken away")
	# Real buttons, a real blade: blade in hand against a walker.
	ActInput.setup()
	await _setup("walker", 84.0, {"touch": false, "sight": 0})
	hero.control = ActInput.read
	await steps(5)
	for i in 5:
		Input.action_press("act_attack")
		await steps(1)
		Input.action_release("act_attack")
		await steps(9)
	check(not is_instance_valid(foe) or foe.hp <= 0, "the chain of the blade beats a walker of 6 health")


## A picture that has a walk of 24 px in one round and breathes for 100 steps.
class Drawn extends RefCounted:
	var strides: Dictionary = {"walk": 24.0}
	var steps: Dictionary = {"idle": {"loop": 100}}

	func has(clip: String) -> bool:
		return clip in ["idle", "walk", "hook"]


## Its feet stand still on the ground, and it asks its picture for nothing that is not there.
func _test_as_drawn() -> void:
	await _setup("walker", 200.0, {"touch": false, "sight": 0, "rest": 99999, "speed": 0.8})
	foe.wears(Drawn.new())
	await steps(5)
	var x := foe.position.x
	var s := foe.state()
	await steps(10)
	near(fposmod(foe.state().t - s.t, 1.0), absf(foe.position.x - x) / 24.0, 0.05, "8 px are a third of a round of its walk")
	check(s.clip == "walk", "it knows walk_f by the name of its picture: %s" % s.clip)
	foe.data.speed = 0.0
	await steps(3)
	s = foe.state()
	await steps(25)
	near(fposmod(foe.state().t - s.t, 1.0), 0.25, 0.001, "and it breathes as slowly as it was drawn")
	_blow(1)
	check(foe.state().clip == "idle", "hit, without a picture for it: %s" % foe.state().clip)

extends TestKit
## Bosses from data: phases by health, warnings, no pattern twice in a row, and every pattern type really does something.

const HALL: Array = [
	"####################", "#..................#", "#..................#", "#..................#", "#..................#", "#..................#",
	"#..................#", "#..................#", "#..................#", "#...P..............#", "####################"]
const PLAN: Dictionary = {"hp": 100, "seed": 7, "patterns": {
	"run": {"type": "charge", "warn": 30, "steps": 40, "recover": 20}, "rings": {"type": "ring", "warn": 24, "count": 8, "recover": 20}, "fall": {"type": "rain", "warn": 40, "recover": 20}},
	"phases": [{"from": 1.0, "order": ["run", "rings"], "rest": 20}, {"from": 0.6, "pick": ["run", "rings", "fall"], "rest": 10}, {"from": 0.25, "order": ["fall"], "rest": 5}]}

var hero: ActHero
var map: ActMap
var shots: ActShots
var cam: ActCamera
var boss: ActBoss


func _setup(plan: Dictionary) -> void:
	_clean()
	await frames(1)
	ActStep.reset()
	map = ActMap.make(HALL)
	shots = ActShots.new()
	hero = ActHero.new()
	cam = ActCamera.new()
	for n: Node in [map, shots, hero, cam]:
		root.add_child(n)
	hero.control = func() -> int: return 0
	hero.god = true
	hero.place(map.spawn("P"))
	cam.follow(hero)
	boss = ActBoss.from(plan)
	root.add_child(boss)
	boss.place(Vector2(240, 160))


func _clean() -> void:
	for n: Variant in [hero, map, shots, cam, boss]:
		if is_instance_valid(n):
			(n as Node).free()


func steps(n: int) -> void:
	await frames(n)
	await process_frame


func _blow(damage: int) -> String:
	var r := ActBox.strike(ActBox.HERO, boss.hurt.rect(), {"damage": damage, "dir": 1, "freeze": 0}, {})
	return r[0].result if not r.is_empty() else "nothing"


func run() -> void:
	await frames(2)
	check(ActBoss.problems(PLAN).is_empty(), "the plan has no problems")
	var bad := ActBoss.problems({"patterns": {"a": {"type": "dance", "warn": 5}}, "phases": [{"from": 1.0, "order": ["a", "b"]}, {"from": 1.0}]})
	check(bad.size() == 5, "problems() finds all five faults: %s" % [bad])
	await _test_phases()
	await _test_pick()
	for type in ActPattern.TYPES:
		await _test_type(type)
	_clean()


func _test_phases() -> void:
	await _setup(PLAN)
	await steps(100)
	check(boss.st == "sleep" and _blow(10) == "nothing" and boss.hp == 100, "it sleeps until start(), and nothing hurts it")
	var phases: Array[int] = []
	var types: Array[String] = []
	boss.phase_changed.connect(func(i: int) -> void: phases.append(i))
	boss.attacked.connect(func(t: String) -> void: types.append(t))
	boss.start()
	await steps(420)
	check(types.slice(0, 4) == ["charge", "ring", "charge", "ring"], "phase 1 goes round in its order: %s" % [types])
	_blow(39)
	var still := boss.phase
	shots.fire(ActBox.FOE, Vector2(100, 40), Vector2.ZERO)
	_blow(1)
	check(still == 0 and phases == [1] and boss.st == "change" and shots.list.is_empty(), "at 60 of 100 health phase 2 begins and the air is clear")
	check(_blow(50) == "nothing", "nothing hurts it while it changes")
	types.clear()
	await steps(ActBoss.CHANGE_STEPS - 10)
	check(types.is_empty() and boss.st == "change", "and it does not attack")
	await steps(40)
	_blow(40)
	check(phases == [1, 2] and boss.phase == 2, "phase 3 at 25")
	await steps(100)
	var gone := [0]
	boss.died.connect(func(_b: ActFoe) -> void: gone[0] += 1)
	_blow(99)
	check(gone[0] == 1 and boss.st == "dead", "it can be beaten")
	await steps(3)
	shots.clear()
	await steps(400)
	check(not is_instance_valid(boss), "and is gone after its last show")


func _test_pick() -> void:
	var runs: Array = []
	for i in 2:
		await _setup(PLAN.merged({"phases": [{"from": 1.0, "pick": ["run", "rings", "fall"], "rest": 1}], "patterns": {
			"run": {"type": "strike", "warn": 15, "recover": 2}, "rings": {"type": "ring", "warn": 15, "recover": 2}, "fall": {"type": "wave", "warn": 15, "recover": 2}}}, true))
		var types: Array[String] = []
		boss.attacked.connect(func(t: String) -> void: types.append(t))
		boss.start()
		await steps(700)
		runs.append(types)
	var twice := 0
	for i in range(1, runs[0].size()):
		twice += int(runs[0][i] == runs[0][i - 1])
	check(runs[0].size() >= 12 and twice == 0, "picks among %d attacks never the same twice in a row" % runs[0].size())
	check(runs[0] == runs[1], "the same seed gives the same fight")


func _test_type(type: String) -> void:
	await _setup({"hp": 100, "stay": 60, "touch": false, "patterns": {"a": {"type": type, "warn": 20, "shock": 40, "recover": 30}}, "phases": [{"from": 1.0, "order": ["a"], "rest": 30}]})
	var hits := [0]
	hero.was_hurt.connect(func(_d: int) -> void: hits[0] += 1)
	hero.feel.hurt_knock = Vector2.ZERO
	boss.start()
	var warned := false
	var early := false
	var outside := false
	var most := 0
	var ended := false
	for i in 420:
		await steps(1)
		warned = warned or boss.st == "warn"
		early = early or (hits[0] > 0 and not warned)
		most = maxi(most, shots.list.size())
		outside = outside or ActWorld.solid(boss.box())
		ended = ended or boss.st == "recover"
	var did: bool = hits[0] > 0 or (type == "summon" and boss.children.size() >= 2)
	check(did and warned and not early and ended and not outside, "%s: warns, reaches a hero who stands still, ends, and never stands in a wall (%d hits, %d shots at most)" % [type, hits[0], most])
	for c: Variant in boss.children:
		if is_instance_valid(c):
			(c as Node).free()

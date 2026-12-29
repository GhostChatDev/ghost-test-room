extends TestKit
## The signal moved: every word once, in the very step in which it happens, with true numbers, and never while the time stands still.
## Legs here, blows in test_act_moved_blows.gd, foes in test_act_moved_foes.gd.

const FLAT: Array = [
	"..............................", "..............................", "..............................", "..............................", "..............................", "..............................",
	"..............................", "..............................", "..............................", "...P..........................", "##############################"]
const R: int = ActInput.RIGHT
const L: int = ActInput.LEFT
const J: int = ActInput.JUMP
const D: int = ActInput.DASH

var hero: ActHero
var map: ActMap
var told: Array[Dictionary] = []     # {what, how, step, y, vx: at the end of the step before}
var script_: Array = []              # [[steps, buttons], ...]
var step: int = 0
var frozen: int = 0                  # words told while the time stood still


func run() -> void:
	await frames(2)
	await _run()
	await _jump()
	await _falls()
	await _dash()
	await _walls()
	await _frozen()
	_clean()


func _clean() -> void:
	for n: Node in [hero, map]:
		if is_instance_valid(n):
			n.free()


## A hero in this level; `what` is pressed from the next step on.
func play(which: String, lines: Array, what: Array, for_steps: int) -> void:
	_clean()
	ActStep.reset()
	map = ActMap.make(lines)
	root.add_child(map)
	hero = ActHero.new()
	hero.set_feel(ActFeel.preset(which))
	root.add_child(hero)
	hero.place(map.spawn("P"))
	hero.control = _pressed
	script_ = []
	step = -3
	await frames(3)
	told = []
	hero.moved.connect(func(word: String, how: Dictionary) -> void:
		frozen += int(not ActStep.running())
		told.append({"what": word, "how": how, "step": step, "y": hero.position.y, "vx": hero.vel.x}))
	script_ = what.duplicate(true)
	await frames(for_steps)


func _pressed() -> int:
	step += 1
	while not script_.is_empty():
		script_[0][0] -= 1
		if script_[0][0] >= 0:
			return script_[0][1]
		script_.pop_front()
	return 0


func words(only: Array = []) -> Array:
	return told.filter(func(e: Dictionary) -> bool: return only.is_empty() or e.what in only).map(func(e: Dictionary) -> String: return e.what)


func one(what: String) -> Dictionary:
	var all := told.filter(func(e: Dictionary) -> bool: return e.what == what)
	return all[0] if all.size() == 1 else {"step": -999, "how": {}, "y": 0.0, "vx": 0.0, "count": all.size()}


## Run, turn around, let go: start, steps, turn, skid.
func _run() -> void:
	await play("blade", FLAT, [[60, R], [30, L], [20, 0]], 120)
	check(words(["start", "turn", "skid", "jump", "land"]) == ["start", "turn", "skid"], "run, turn, let go: %s" % [words(["start", "turn", "skid", "jump", "land"])])
	check(one("start").step == 1 and one("turn").step == 61 and one("skid").step == 91, "each in the step of its button: %s" % [[one("start").step, one("turn").step, one("skid").step]])
	near(one("turn").how.speed, 2.0, 0.01, "the turn knows how fast he was")
	near(one("skid").how.speed, 2.0, 0.01, "and the skid too")
	check(one("start").how.ground == "stone", "what the ground is made of comes along")
	var feet := told.filter(func(e: Dictionary) -> bool: return e.what == "step")
	near(feet.size(), (60 + 30) * 2.0 / 22.0, 2.0, "two steps in every 22 at full speed")
	var order := told.map(func(e: Dictionary) -> String: return "o" if e.what in ["start", "turn"] else (str(e.how.foot) if e.what == "step" else ""))
	check("".join(order) == "o10101o101" or "".join(order) == "o10101o10", "left and right by turns, the push-off of a start or turn is foot 0: %s" % ["".join(order)])
	check(feet.slice(2, 5).all(func(e: Dictionary) -> bool: return absf(e.how.speed - 2.0) < 0.01), "with their speed")
	hero.stands_on = "grass"
	script_ = [[2, L], [20, 0]]
	told = []
	await frames(30)
	check(words() == ["start"] and told[0].how.ground == "grass", "a tap is a start without a skid, on grass: %s" % [words()])
	await play("blade", FLAT, [[6, L], [20, 0]], 30)
	check(words(["start", "turn"]) == ["turn", "start"] and one("turn").how.speed == 0.0, "from a stand to the other side: turned on the spot, then off: %s" % [words()])


func _jump() -> void:
	await play("blade", FLAT, [[30, J], [30, 0]], 70)
	check(words() == ["jump", "apex", "land"], "a jump: %s" % [words()])
	check(one("jump").how.kind == "ground" and one("jump").step == 1, "from the ground, in the step of the button")
	near(one("apex").step, hero.feel.rise_steps, 1.0, "the top comes after its steps")
	near(160 - one("apex").y, hero.feel.jump_height, 1.0, "and is told at the top")
	check(one("land").how.weight == 2 and one("land").y == 160 and one("land").how.speed > 4.0, "a jump of 1.9 bodies ends with weight 2: %s" % [one("land").how])
	await play("runner", FLAT, [[14, J], [4, 0], [40, J]], 100)
	var kinds := told.filter(func(e: Dictionary) -> bool: return e.what == "jump").map(func(e: Dictionary) -> String: return e.how.kind)
	check(kinds == ["ground", "air"] and one("land").how.get("weight", 0) == 3, "twice up: %s, and down from %.1f bodies with weight %s" % [kinds, (160 - told.filter(func(e: Dictionary) -> bool: return e.what == "apex")[-1].y) / 26.0, one("land").how.get("weight")])


## The weight of a landing comes from the way down in body heights, whoever falls: 0.4, 1, 2.5 and 5. Below that nobody lands: it is a curb.
func _falls() -> void:
	for spec: Array in [[0.3, 0], [0.5, 1], [1.2, 2], [2.4, 2], [2.7, 3], [4.8, 3], [5.2, 4]]:
		for k: float in [1.0, 2.0]:
			await play("blade", FLAT, [], 1)
			hero.set_feel(ActFeel.preset("blade").scaled(k))
			hero.place(Vector2(200, 160 - roundi(spec[0] * hero.size.y)))
			told = []
			await frames(110)
			var got: int = one("land").how.get("weight", 0)
			check(got == spec[1] and told.size() == int(got > 0), "%d px tall, fallen %.1f bodies: weight %d %s" % [hero.size.y, spec[0], got, words()])


func _dash() -> void:
	await play("blade", FLAT, [[3, D | R], [40, R]], 50)
	check(words(["dash", "dash_end"]) == ["dash", "dash_end"] and one("dash").how.kind == "dash" and one("dash").step == 1, "a dash begins with its button and ends: %s" % [words()])
	near(one("dash_end").step, hero.feel.dash_steps, 1.0, "after its steps")
	await play("blade", FLAT, [[8, D | R], [30, J | R | D]], 90)
	check(words(["dash", "dash_end", "jump", "apex", "land"]) == ["dash", "dash_end", "jump", "apex", "land"], "a jump out of it: the dash ends first: %s" % [words(["dash", "dash_end", "jump", "apex", "land"])])
	await play("blade", FLAT, [[12, J], [4, J | D]], 90)
	check(words() == ["jump", "dash", "dash_end", "land"] and one("dash").how.kind == "air", "a dash in the air: %s" % [words()])
	for spec: Array in [["runner", "roll"], ["hunter", "backdash"]]:
		await play(spec[0], FLAT, [[3, D]], 60)
		check(words(["dash", "dash_end"]) == ["dash", "dash_end"] and one("dash").how.kind == spec[1], "%s: %s" % [spec[0], one("dash").how])


func _walls() -> void:
	var lines := FLAT.slice(0, 10)
	lines = lines.map(func(line: String) -> String: return line.substr(0, 6) + "#" + line.substr(7))
	await play("blade", lines + [FLAT[10]], [[20, J | R], [16, R], [3, R | J], [60, 0]], 160)
	var kinds := told.filter(func(e: Dictionary) -> bool: return e.what == "jump").map(func(e: Dictionary) -> String: return e.how.kind)
	check(kinds == ["ground", "wall"], "up, along the wall and off it: %s" % [kinds])
	await play("blade", lines + [FLAT[10]], [[60, R], [10, 0]], 70)
	check(words(["start", "skid", "turn"]) == ["start"], "to run against a wall is no skid: %s" % [words()])
	await play("blade", lines + [FLAT[10]], [[30, J | R], [90, R]], 120)
	check(one("land").how.get("weight") == 1 and one("land").how.speed < 1.21, "who slides down a wall arrives softly: %s" % [one("land").how])
	lines = FLAT.slice(0, 7) + ["....----......................", "....|.........................", "...P|.........................", FLAT[10]]
	await play("blade", lines, [[8, R], [100, ActInput.UP], [100, ActInput.DOWN]], 200)
	check(words(["land", "jump", "apex", "dash"]).is_empty(), "up a ladder and down again is no jump and no landing: %s" % [told])


func _frozen() -> void:
	await play("blade", FLAT, [[40, R], [4, R | J], [30, R]], 20)
	for i in 14:
		ActStep.freeze(4)
		await frames(5)
	await frames(60)
	check(words(["start", "jump", "apex", "land"]) == ["start", "jump", "apex", "land"], "stops of the time double nothing and lose nothing: %s" % [words(["start", "jump", "apex", "land"])])
	check(frozen == 0, "nothing is ever told while the time stands still (%d words)" % frozen)

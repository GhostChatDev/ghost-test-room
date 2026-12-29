extends TestKit
## The hero of 72 px for 480 x 270: as quick as the blade hero in body heights, and his whole song played by a bot with the buttons:
## three cuts, up, behind it, three cuts in the air, down on its head.

const J: int = ActInput.JUMP
const A: int = ActInput.ATTACK
const UP: int = ActInput.UP
const DOWN: int = ActInput.DOWN
const R: int = ActInput.RIGHT
const TILE: int = 16
const FLOOR: float = 40.0 * TILE

var hero: ActHero
var map: ActMap
var foe: ActFoe
var bits: int = 0
var told: Array[Dictionary] = []       # the hero's words
var foe_told: Array[String] = []


func run() -> void:
	await frames(2)
	await _in_bodies()
	await _song()
	await _before_the_foe()
	await _too_near()
	await _on_the_steel()
	await _side_by_side()
	await _slow_hands()
	await _again()
	await _final()
	await _stage()
	await _alone_in_the_air()
	_smaller_and_larger()
	_clean()


func _clean() -> void:
	for n: Node in [hero, map, foe]:
		if n != null:
			n.free()
	hero = null
	map = null
	foe = null


func _setup(foe_at: float = 0.0) -> void:
	_clean()
	ActStep.reset()
	bits = 0
	var lines: Array = range(40).map(func(_i: int) -> String: return "#" + ".".repeat(78) + "#")
	map = ActMap.make(lines + ["#".repeat(80)], TILE)
	root.add_child(map)
	hero = ActHero.new()
	hero.set_feel(ActFeel.preset("pixel480"))
	root.add_child(hero)
	hero.place(Vector2(400, FLOOR))
	hero.control = func() -> int: return bits
	told = []
	foe_told = []
	hero.moved.connect(func(what: String, how: Dictionary) -> void:
		told.append({"what": what, "how": how, "x": hero.position.x, "up": FLOOR - hero.position.y, "foe": FLOOR - foe.position.y if foe != null else 0.0, "foe_x": foe.position.x if foe != null else 0.0}))
	if foe_at > 0.0:
		foe = ActFoe.make("walker", {"hp": 999, "speed": 0.0, "touch": false, "rest": 99999, "sight": 0, "bounce": 0.5}).scaled(hero.feel.grown)
		foe.moved.connect(func(what: String, _how: Dictionary) -> void: foe_told.append(what))
		root.add_child(foe)
		foe.place(Vector2(400 + foe_at, FLOOR))
	await steps(4)


func steps(n: int, what: int = 0) -> void:
	bits = what
	await frames(n)
	await process_frame


func hits() -> Array:
	return told.filter(func(e: Dictionary) -> bool: return e.what == "hit")


func _in_bodies() -> void:
	await _setup()
	var f := hero.feel
	var blade := ActFeel.preset("blade").in_bodies()
	var mine := f.in_bodies()
	check(f.size.y == 72 and f.problems().is_empty(), "72 px, nothing to complain about %s" % [f.problems()])
	await steps(20, R)
	var x := hero.position.x
	await steps(30, R)
	var run_ := (hero.position.x - x) * 2.0 / 72.0
	check(run_ >= 4.6 and run_ >= blade.run, "he runs %.2f body heights a second (blade %.2f)" % [run_, blade.run])
	await steps(20)
	var top := FLOOR
	var air := 0
	for i in 60:
		await steps(1, J)
		top = minf(top, hero.position.y)
		air += int(not hero.on_floor)
	near((FLOOR - top) / 72.0, 1.9, 0.05, "he jumps so many body heights, %d steps in the air (blade %.2f)" % [air, blade.jump])
	near(mine.reach, blade.reach, 0.1, "reach of the first cut")
	print("dash %.2f body heights (blade %.2f)" % [mine.dash, blade.dash])
	for part: Array in [[f.chain, [1, 2, 3]], [f.air_chain, [1, 2, 3]], [["lift", "drop", "final"], [3, 4, 4]]]:
		check(part[0].map(func(n: String) -> int: return f.attacks[n].weight) == part[1], "%s climb in weight: %s" % part)


## Presses every 4 steps like a hand that hammers, and chooses the way by what is on. Says how many blows had hit when the foe first landed.
func _sing(last: int, late: int = 0) -> int:
	await _setup(60.0)
	var up_since := 0
	var first_down := -1
	for i in 220:
		var now: String = hero.attack.name if hero.attack != null else ""
		up_since = 0 if hero.on_floor else up_since + int(ActStep.running())
		var tap := A if i % 4 < 2 and (up_since == 0 or up_since > late) else 0
		var hit := hero.connected and hero.attack != null
		bits = J if now == "lift" and hit else 0 if now in ["lift", "drop", "final"] or hits().size() >= 8 else tap | (UP if now == "cut_3" and hit else last if now == "air_3" and hit else 0) | (J if not hero.on_floor else 0)
		await frames(1)
		await process_frame
		if first_down < 0 and "land" in foe_told:
			first_down = hits().size()
	return first_down


func _smaller_and_larger() -> void:
	for k: float in [0.3, 0.5, 2.0]:
		check(ActFeel.preset("blade").scaled(k).apart < 0 and ActFeel.preset("pixel480").scaled(k).apart == roundi(26 * k), "%.1f times the size: who goes on into the foe still does, who stops before him stops as much nearer" % k)


func _song() -> void:
	var first_down: int = await _sing(DOWN)
	var got := hits()
	check(got.map(func(e: Dictionary) -> String: return e.how.move) == ["cut_1", "cut_2", "cut_3", "lift", "air_1", "air_2", "air_3", "drop"], "the whole song: %s" % [got.map(func(e: Dictionary) -> String: return e.how.move)])
	check(got.map(func(e: Dictionary) -> int: return e.how.combo) == [1, 2, 3, 4, 5, 6, 7, 8], "one row of 8, counted")
	if got.size() < 8:
		return
	check(got.slice(4, 7).all(func(e: Dictionary) -> bool: return e.up > 20.0 and absf(e.foe - e.up) < 40.0), "in the air both stay beside each other: %s" % [got.slice(4, 7).map(func(e: Dictionary) -> String: return "%d and %d px up" % [e.up, e.foe])])
	var far := got.map(func(e: Dictionary) -> int: return int(e.how.at.x - e.x))
	check(far.slice(0, 7).all(func(px: int) -> bool: return px >= 38 and px <= 92) and absf(far[7]) < 30, "the stars lie on the blade, not on his chest, and the last one under him: %s px before him" % [far])
	check(first_down == 8 and "bounce" in foe_told, "it does not touch the floor before the drop throws it there, and springs up: %s" % [foe_told])
	var after := told.slice(told.find(got[7])).filter(func(e: Dictionary) -> bool: return e.what in ["apex", "land"])
	check(after.size() >= 2 and after[0].what == "apex" and after[0].up > got[7].up + 30.0, "and he bounces off it, %d px higher" % (after[0].up - got[7].up))


## The three cuts step up to the foe and not into it: the bodies stay apart, and the star lies on the blade, not on his own chest.
func _before_the_foe() -> void:
	for spec: Array in [[62.0, 1.0], [80.0, 1.0], [100.0, 1.0], [80.0, 0.0], [-80.0, 1.0]]:      # px away, how light the foe is
		await _setup(absf(spec[0]) if spec[0] > 0.0 else 1.0)
		if spec[0] < 0.0:
			foe.place(Vector2(400 + spec[0], FLOOR))
			await steps(1, ActInput.LEFT)
		foe.data.weight = spec[1]
		var side := hero.facing
		var least := 999.0
		var glides := 0.0
		for i in 90:
			var x := hero.position.x
			await steps(1, A if i % 4 < 2 and hits().size() < 3 else 0)
			least = minf(least, absf(foe.position.x - hero.position.x) - (foe.size.x + hero.size.x) / 2)
			if hero.attack != null and hero.t > hero.attack.startup:
				glides += absf(hero.position.x - x)
		var stars := hits().map(func(e: Dictionary) -> int: return int(e.how.at.x - e.x) * side)
		check(hits().size() == 3 and least >= 20.0, "from %d px, weight %.0f: all three hit and at least %d px of air stay between them" % [spec[0], spec[1], least])
		check(stars.all(func(px: int) -> bool: return px >= 38 and px <= 92), "the stars are so many px before him, on the blade: %s" % [stars])
		check(glides <= 3.0, "once a blow has landed his feet stand: %.0f px in all three" % glides)
	await _setup()
	var from := hero.position.x
	for i in 60:
		await steps(1, A if i % 4 < 2 and i < 36 else 0)
	check(hero.position.x - from > 50.0, "with nobody there three cuts carry him %d px forward" % (hero.position.x - from))


## He begins with his nose at the stone: he steps back and the stone slides, and from the second blow on there is room for the blade.
func _too_near() -> void:
	await _setup(24.0)
	var gaps: Array[int] = []
	for i in 60:
		var n := hits().size()
		await steps(1, A if i % 4 < 2 and n < 3 else 0)
		if hits().size() > n:
			gaps.append(int(absf(foe.position.x - hero.position.x)))
	check(gaps.size() == 3 and gaps[0] >= 36 and gaps[1] >= 48 and gaps[2] >= 54, "from 24 px, breast to breast: the two stand %s px apart at the three blows" % [gaps])


## A picture that knows its blade: the star lies where the steel goes into the foe, or beside it, but never behind the fist.
func _on_the_steel() -> void:
	for far: float in [14.0, 24.0, 40.0, 70.0]:
		await _setup(far)
		hero.set_skin(Steel.new(hero))
		await steps(2, A)
		await steps(12)
		var star: Vector2 = hits()[0].how.at - Vector2(hits()[0].x, FLOOR)
		var body := Rect2(foe.position.x - hits()[0].x - 30.0, -80, 60, 80)
		check(star.x >= 26.0 and star.x <= 80.0 and absf(star.y + 40.0) <= 14.0 and body.has_point(star), "foe at %d px, steel from 30 to 80: the star at %s" % [far, star])


class Steel extends Node2D:
	var who: ActBody

	func _init(of: ActBody) -> void:
		who = of

	func points_of(state: Dictionary) -> Dictionary:
		return {"base": who.position + Vector2(30 * state.facing, -40), "tip": who.position + Vector2(80 * state.facing, -36)}


## The one blow everybody looks at. Wherever the two are when he winds up, when it lands they stand as in a picture: 70 px, level, off the floor.
func _stage() -> void:
	for from: Array in [["both on the floor, near", 20.0, 0, 0.0], ["both on the floor, far", 110.0, 0, 0.0], ["he in the air", 60.0, 12, 0.0], ["the foe in the air", 40.0, 0, 90.0], ["the foe behind him", -40.0, 0, 0.0], ["a wall behind him", 20.0, -1, 0.0]]:
		await _setup(absf(from[1]))
		foe.place(hero.position + Vector2(from[1], 0))
		if from[2] < 0:
			hero.place(Vector2(32, FLOOR))
			foe.place(Vector2(32 + from[1], FLOOR))
		await steps(maxi(from[2], 0), J)
		if from[3] > 0.0:
			foe.take({"damage": 0, "launch": 6.0, "weight": 1, "dir": 1})
			foe.place(Vector2(foe.position.x, FLOOR - from[3]))
		hero.start_attack("final")
		var most := 0.0
		for i in 20:
			var was := hero.position
			await steps(1)
			most = maxf(most, hero.position.distance_to(was))
			if not hits().is_empty():
				break
		check(hits().size() == 1, "%s: it lands" % from[0])
		if hits().size() == 1:
			var e: Dictionary = hits()[0]
			check(absf(absf(e.foe_x - e.x) - 70.0) <= 4.0 and absf(e.foe - e.up) <= 8.0 and e.up >= 28.0, "%s: %d px apart, %d px higher, %d px off the floor" % [from[0], absf(e.foe_x - e.x), e.foe - e.up, e.up])
			check((e.foe_x - e.x) * hero.facing > 0.0, "... and he looks at it")
			check(most < 24.0, "... and nobody jumped there: at most %d px a step" % most)


## Hit in the air, lower or higher than he is: after `hold` steps the foe is at the height of the higher one.
func _side_by_side() -> void:
	for off: float in [-34.0, 34.0]:
		await _setup(60.0)
		await steps(16, J)
		foe.take({"damage": 0, "launch": 6.0, "weight": 1, "dir": 1})
		foe.place(hero.position + Vector2(50, -off))
		foe.vel = Vector2.ZERO
		bits = J | A
		while hits().is_empty() and hero.st != "stand":
			await steps(1, J | A)
		if hits().is_empty():
			check(false, "air_1 hits a foe %d px higher" % off)
			continue
		var top := maxf(hits()[0].up, hits()[0].foe)
		var left := hero.feel.attacks["air_1"].hold as int
		while left > 0:
			await steps(1, J)
			left -= int(ActStep.running())
		near(FLOOR - foe.position.y, top, 6.0, "a foe that hangs %s than he: %d px up at the hit, he %d; after %d steps" % ["lower" if off < 0.0 else "higher", hits()[0].foe, hits()[0].up, hero.feel.attacks["air_1"].hold])


## Slow hands and quick ones: the air chain finds the foe all the same, because each blow brings it back to his height.
func _slow_hands() -> void:
	for late: int in [6, 12, 18]:
		await _sing(DOWN, late)
		var got := hits().map(func(e: Dictionary) -> String: return e.how.move)
		check(got.slice(3) == ["lift", "air_1", "air_2", "air_3", "drop"], "the first cut in the air %d steps after he left the floor: %s" % [late, got.slice(3)])


## Launched and left alone it comes down slowly enough for a second launcher.
func _again() -> void:
	await _setup(50.0)
	await steps(2, UP | A)
	var times := 0
	for i in 120:
		var close := foe.st == "fly" and foe.vel.y > 0.0 and FLOOR - foe.position.y < 110.0 and hero.st == "stand"
		await steps(1, UP | A if close else 0)
		times = maxi(times, foe.juggled)
		if times == 2:
			break
	check(times == 2 and not "land" in foe_told, "a second launcher catches it before the floor")


func _final() -> void:
	await _setup(80.0)
	await steps(2, DOWN | A)
	var still := 0
	for i in 60:
		var t := hero.t
		await steps(1)
		still += int(hero.t == t and hero.attack != null)
	check(hits().size() == 1 and hits()[0].how.move == "final" and still == 12, "down and blow on the floor is the final: the world stands still for %d steps" % still)
	await _sing(UP)
	var got := hits()
	check(got.size() == 8 and got[7].how.move == "final" and got[7].up > 40.0 and absf(got[7].foe - got[7].up) < 50.0, "or at the end of the song, %d px up in the air" % (got[-1].up if not got.is_empty() else 0.0))


func _alone_in_the_air() -> void:
	await _setup()
	await steps(14, J)
	var i := 0
	while not hero.on_floor and i < 200:
		i += 1
		await steps(1, J | (A if i % 4 < 2 else 0))
	check(i < 110, "who hammers in the air without a foe comes down all the same, after %d steps" % i)
	await _setup()
	var x := hero.position.x
	await steps(14, J)
	await steps(3, DOWN | A)
	check(hero.attack != null and hero.attack.name == "drop", "down and blow in the air: the drop")
	await steps(30)
	check(hero.position.x == x and hero.on_floor, "with nobody there he drops straight down")
	await _setup()
	hero.feel.lock("final")
	await steps(2, DOWN | A)
	check(hero.attack == null or hero.attack.name != "final", "locked, nobody can do it yet")

extends TestKit
## The hero with real buttons, step by step: heights, ways and times of every preset, and each help shown by a case that fails without it.

var hero: ActHeroMove
var map: ActMap


func _setup(which: String, lines: Array, tile: int = 16) -> void:
	_clean()
	ActStep.reset()
	map = ActMap.make(lines, tile)
	root.add_child(map)
	hero = ActHeroMove.new()
	hero.feel = ActFeel.preset(which)
	root.add_child(hero)
	hero.place(map.spawn("P"))


func _clean() -> void:
	for n: Node in [hero, map]:
		if is_instance_valid(n):
			n.free()
	for a: String in ActInput.ACTIONS:
		Input.action_release(a)


## Waits n steps and lets the hero finish the last one.
func steps(n: int) -> void:
	await frames(n)
	await process_frame


func _hold(action: String, on: bool = true) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


const FLAT: Array = [
	"........................................", "........................................", "........................................", "........................................",
	"........................................", "........................................", "...P....................................", "########################################"]


func run() -> void:
	ActInput.setup()
	await frames(2)
	for which in ActFeel.names():
		await _test_numbers(which)
	await _test_dashes()
	await _test_coyote()
	await _test_buffer()
	await _test_corner()
	await _test_walls()
	await _test_places()
	await _test_tunnel()
	_clean()


func _test_numbers(which: String) -> void:
	_setup(which, FLAT)
	var f := hero.feel
	await steps(5)
	var floor_y := hero.position.y
	_hold("act_jump")
	var top := floor_y
	var top_step := 0
	var air := 0
	for i in range(1, 90):
		await steps(1)
		if hero.position.y < top:
			top = hero.position.y
			top_step = i
		if hero.on_floor:
			air = i
			break
	_hold("act_jump", false)
	near(floor_y - top, f.jump_height, 1.0, "%s: jump height px" % which)
	near(top_step, f.rise_steps, 2.0, "%s: steps to the top" % which)
	near(air, f.rise_steps * (1.0 + 1.0 / sqrt(f.fall_ratio)), 4.0, "%s: steps in the air" % which)
	await steps(12)
	_hold("act_jump")
	await steps(3)
	_hold("act_jump", false)
	top = floor_y
	for i in 40:
		await steps(1)
		top = minf(top, hero.position.y)
	if f.jump_cut < 1.0:
		check(floor_y - top < f.jump_height * 0.6, "%s: a short press jumps lower (%d px)" % [which, floor_y - top])
	else:
		near(floor_y - top, f.jump_height, 1.0, "%s: a short press jumps the same, the jump is fixed" % which)
	_hold("act_right")
	await steps(f.run_steps)
	var full := absf(hero.vel.x - f.run_speed) < 0.01
	var from := hero.position.x
	await steps(60)
	near(hero.position.x - from, f.run_speed * 60.0, 1.0, "%s: px run in 60 steps" % which)
	check(full, "%s: full speed after %d steps" % [which, f.run_steps])
	_hold("act_right", false)
	await steps(f.stop_steps)
	check(hero.vel.x == 0.0, "%s: stands after %d steps" % [which, f.stop_steps])


func _test_dashes() -> void:
	for which: String in ["blade", "hunter", "runner"]:
		_setup(which, FLAT)
		hero.position.x += 120
		await steps(5)
		var from := hero.position.x
		var f := hero.feel
		await tap("act_dash", 1)
		await steps(0)
		var n := 0
		while hero.st == f.dash and n < 60:
			await steps(1)
			n += 1
		await steps(3)
		near(hero.position.x - from, f.dash_speed * f.dash_steps * (-1 if f.dash == "backdash" else 1), 1.0, "%s: px of its %s" % [which, f.dash])
	# The speed stays through a dash jump and is gone at the landing.
	var far: Array[float] = []
	for dash: bool in [true, false]:
		_setup("blade", FLAT)
		await steps(5)
		_hold("act_right")
		await steps(8)
		if dash:
			await tap("act_dash", 3)
		var from := hero.position.x
		_hold("act_jump")
		await steps(2)
		if dash:
			check(absf(hero.vel.x) == hero.feel.dash_speed and hero.carry, "a jump out of a dash keeps %.1f px a step" % hero.vel.x)
		while not hero.on_floor:
			await steps(1)
		far.append(hero.position.x - from)
		_hold("act_jump", false)
		await steps(6)
		check(hero.vel.x == hero.feel.run_speed, "after the landing it runs at %.1f again" % hero.vel.x)
		_hold("act_right", false)
	check(far[0] > far[1] * 1.6, "a dash jump goes %d px, a plain one %d" % far)
	_setup("blade", FLAT)
	await steps(5)
	await tap("act_jump", 14)
	await tap("act_dash", 1)
	await steps(1)
	var y := hero.position.y
	await steps(10)
	var level := hero.position.y == y and hero.st == "dash"
	await steps(9)
	await tap("act_dash", 1)
	await steps(1)
	check(level and hero.st == "air", "one dash in the air, level, and no second one before the floor")
	hero.feel.lock("air_dash")
	await steps(60)
	await tap("act_jump", 10)
	await tap("act_dash", 1)
	await steps(1)
	check(hero.st == "air", "a skill that is locked does nothing")


## Runs off an edge and presses jump `late` steps after the floor ended. True when it jumped.
func _edge_jump(coyote: int, late: int) -> bool:
	_setup("blade", ["............", "............", "P...........", "####........", "............", "............", "............", "............", "############"])
	hero.feel.coyote = coyote
	hero.feel.wall_slide = 0.0
	await steps(3)
	_hold("act_right")
	while hero.on_floor:
		await steps(1)
	await steps(late - 1)
	_hold("act_jump")
	await steps(1)
	var up := hero.vel.y < -2.0
	_hold("act_jump", false)
	_hold("act_right", false)
	return up


func _test_coyote() -> void:
	check(await _edge_jump(6, 6), "coyote: a jump 6 steps after the edge still counts")
	check(not await _edge_jump(6, 7), "coyote: 7 steps after the edge it does not")
	check(not await _edge_jump(0, 1), "without coyote the first step after the edge is too late")


## Presses jump `early` steps before the floor. True when it jumped at the landing.
func _early_jump(buffer: int, early: int) -> bool:
	_setup("blade", FLAT)
	hero.feel.buffer = buffer
	await steps(3)
	var land := 0
	for round_ in 2:         # the first round counts the steps, the second presses early
		hero.place(Vector2(100, 60))
		hero.vel = Vector2.ZERO
		hero.go("air")
		hero.on_floor = false
		if round_ == 0:
			while not hero.on_floor:
				await steps(1)
				land += 1
		else:
			await steps(land - early)
			_hold("act_jump")
			await steps(early + 1)
	var up := hero.vel.y < -2.0
	_hold("act_jump", false)
	return up


func _test_buffer() -> void:
	check(await _early_jump(5, 4), "buffer: a press 4 steps before the landing jumps")
	check(await _early_jump(5, 5 - 1) and not await _early_jump(5, 6), "buffer: 6 steps before it is lost")
	check(not await _early_jump(0, 3), "without a buffer 3 steps are too early")


func _test_corner() -> void:
	for help: int in [4, 0]:
		_setup("blade", ["........", "........", "...##...", "........", "........", "..P.....", "########"])
		hero.corner = help
		hero.place(Vector2(46, 96))        # its head is 4 px under the block that starts at 48
		await steps(3)
		_hold("act_jump")
		var top := 999.0
		for i in 40:
			await steps(1)
			top = minf(top, hero.position.y)
		_hold("act_jump", false)
		check((top <= 47.0) == (help == 4), "corner: with %d px of help the jump under an edge ends at %d" % [help, top])


func _test_walls() -> void:
	var shaft := ["#......#"]
	for i in 14:
		shaft.append("#......#")
	shaft.append("#.....P#")
	shaft.append("########")
	_setup("blade", shaft)
	await steps(3)
	_hold("act_right")
	await tap("act_jump", 24)
	var n := 0
	while hero.st != "wall" and n < 60:
		await steps(1)
		n += 1
	await steps(10)
	near(hero.vel.y, hero.feel.wall_slide, 0.01, "slides down a wall at px a step")
	var from := hero.position.y
	var kinds: Array[String] = []
	hero.jumped.connect(func(k: String) -> void: kinds.append(k))
	_hold("act_jump")
	await steps(1)
	check(is_equal_approx(hero.vel.x, -hero.feel.kick_speed) and hero.vel.y < -3.0, "a kick goes away from the wall")
	await steps(hero.feel.kick_lock - 2)
	check(is_equal_approx(hero.vel.x, -hero.feel.kick_speed), "the stick is not heard for %d steps" % hero.feel.kick_lock)
	await steps(14)
	_hold("act_jump", false)
	n = 0
	while hero.st != "wall" and n < 60:
		await steps(1)
		n += 1
	check(hero.st == "wall" and hero.position.y < from - 14, "it comes back to the same wall %d px higher" % (from - hero.position.y))
	hero.feel.lock("wall")
	hero.go("air")
	await tap("act_jump", 2)
	check(kinds == ["wall"], "without the skill there is no kick: %s" % [kinds])


func _test_places() -> void:
	# One-way platform: up through it, down with down and jump.
	_setup("gunner", ["........", "........", "........", "--------", "........", "...P....", "########"])
	await steps(3)
	await tap("act_jump", 3)
	await steps(50)
	check(hero.position.y == 48.0 and hero.on_floor, "a jump goes up through a one-way platform and lands on it")
	_hold("act_down")
	await steps(3)
	await tap("act_jump", 2)
	await steps(40)
	check(hero.position.y == 96.0, "down and jump goes through it")
	_hold("act_down", false)
	# Ladder up to a platform and down again.
	_setup("hunter", ["........", "........", "--|-----", "..|.....", "..|.....", "P.|.....", "########"])
	hero.place(Vector2(38, 96))
	await steps(3)
	_hold("act_up")
	await steps(2)
	check(hero.st == "ladder" and hero.position.x == 40.0, "up takes the ladder and stands in its middle")
	await steps(60)
	_hold("act_up", false)
	check(hero.position.y == 32.0 and hero.st == "stand", "it climbs out on top (y %d)" % hero.position.y)
	_hold("act_down")
	await steps(60)
	_hold("act_down", false)
	await steps(2)
	check(hero.position.y == 96.0 and hero.on_floor, "and climbs down again")
	# Ledge.
	_setup("runner", ["............", "............", "............", "............", "......######", "......######", "......######", "...P..######", "############"])
	await steps(3)
	hero.position.x = 80
	_hold("act_right")
	await tap("act_jump", 20)
	var n := 0
	while hero.st != "ledge" and n < 60:
		await steps(1)
		n += 1
	check(hero.st == "ledge" and hero.box().position.y == 64, "the hands hold the edge")
	await steps(30)
	_hold("act_right", false)
	check(hero.position.y == 64.0 and hero.on_floor and hero.position.x > 96, "and it pulls itself up")
	# Rolling under a low roof, and no standing up in there.
	_setup("runner", ["..............", "..............", "....##########", "....----------", "P.............", "##############"])
	for x in range(4, 14):
		map.cells[3 * map.cols + x] = ActMap.AIR
	var roof := ActSolid.make(Rect2i(64, 40, 160, 22))
	root.add_child(roof)
	hero.place(Vector2(50, 80))
	await steps(3)
	_hold("act_right")
	await tap("act_dash", 1)
	await steps(40)
	check(hero.position.x > 100 and hero.size.y == hero.feel.crouch_height, "a roll goes under a roof of 18 px and stays low there")
	roof.free()
	# Double jump, only when it is found.
	for found: bool in [true, false]:
		_setup("hunter", FLAT)
		if found:
			hero.feel.unlock("air_jump")
		await steps(3)
		await tap("act_jump", 18)
		await steps(1)
		var top := hero.position.y
		_hold("act_jump")
		for i in 30:
			await steps(1)
			top = minf(top, hero.position.y)
		_hold("act_jump", false)
		check((112 - top > 78) == found, "double jump %s: %d px" % ["found" if found else "not found", 112 - top])


## The fastest things a preset can do, against walls of 8 px, side and floor.
func _test_tunnel() -> void:
	for which in ActFeel.names():
		_setup(which, ["........................", "........................", "........................", "........................", "......#..........#......", "......#..........#......", "......#..........#......", "......#....P.....#......", "########################"], 8)
		var bad := 0
		for i in 400:
			_hold("act_right" if i / 60 % 2 == 0 else "act_left")
			_hold("act_left" if i / 60 % 2 == 0 else "act_right", false)
			_hold("act_dash", i % 20 < 10)
			_hold("act_jump", i % 90 > 80 and i % 2 == 0)
			await steps(1)
			var b := hero.box()
			bad += int(ActWorld.solid(b)) + int(hero.position != hero.position.round())
		check(bad == 0 and hero.position.y <= 64.0, "%s: 400 wild steps between walls of 8 px, never inside one, always on whole pixels" % which)
	_setup("blade", FLAT)
	hero.place(Vector2(100, -900))
	hero.feel.fall_max = 60.0
	await steps(120)
	check(hero.position.y == 112.0 and hero.on_floor, "a fall of 1000 px ends on the floor")

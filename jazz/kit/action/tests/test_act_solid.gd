extends TestKit
## Single blocks: they push, squash and open.


func run() -> void:
	await frames(2)
	var wall := ActSolid.make(Rect2i(64, 0, 16, 32))
	var ground := ActSolid.make(Rect2i(0, 16, 80, 16))
	root.add_child(wall)
	root.add_child(ground)
	var door := ActSolid.make(Rect2i(0, 0, 10, 16))
	root.add_child(door)
	var b := ActBody.new()
	b.size = Vector2i(12, 14)
	root.add_child(b)
	b.place(Vector2(20, 16))
	var squashed := [0]
	b.squashed.connect(func() -> void: squashed[0] += 1)
	door.shift(Vector2i(20, 0))
	check(b.box().position.x == 30 and squashed[0] == 0, "a moving block pushes who is in the way (x %d)" % b.box().position.x)
	door.shift(Vector2i(30, 0))
	check(squashed[0] == 1, "against a wall it squashes")
	door.on = false
	check(not ActWorld.solid(Rect2i(50, 0, 4, 4)), "a door that is off is open")
	b.free()
	door.free()
	wall.free()
	ground.free()
	await _test_ceiling()
	await _test_stops()
	await _test_hang()
	await _test_random()


func _map(lines: Array) -> ActMap:
	ActStep.reset()
	var m := ActMap.make(PackedStringArray(lines))
	root.add_child(m)
	return m


func _hero(preset: String, at: Vector2, buttons: Callable) -> ActHero:
	var h := ActHero.new()
	h.feel = ActFeel.preset(preset)
	h.control = buttons
	root.add_child(h)
	h.place(at)
	return h


## A lift that carries the hero up to a ceiling squashes once and then goes on without him.
func _test_ceiling() -> void:
	var m := _map(["########", "#......#", "#......#", "#......#", "#......#", "#..P...#", "########"])
	var lift := ActSolid.make(Rect2i(32, 88, 48, 8)).travel(Vector2i(0, -64), 40, 20)
	root.add_child(lift)
	for preset in ActFeel.names():
		lift.position = Vector2(32, 88)
		lift.clock = 0
		var h := _hero(preset, Vector2(56, 88), func() -> int: return 0)
		h.hp = 99                    # one squash would end the gunner, and a fallen hero holds the lift
		var hits: Array[int] = []
		h.was_hurt.connect(func(d: int) -> void: hits.append(d))
		var inside := 0
		var top := 88.0
		for i in 240:
			await physics_frame
			inside += int(ActWorld.solid(h.box()))
			top = minf(top, lift.position.y)
		check(hits == [h.fall_damage] and inside == 0 and top == 24.0, "%s: a lift under a ceiling hurts once in two rides (%s), nobody is inside it (%d steps), it still gets to the top" % [preset, hits, inside])
		check(h.on_floor and not ActWorld.in_the_way(h.box()), "%s: the hero stands beside its way again (x %d)" % [preset, h.position.x])
		h.free()
	lift.free()
	m.free()


## Who survives the squash and stays there holds the block until he is gone.
func _test_stops() -> void:
	var m := _map(["########", "#......#", "#......#", "#......#", "########"])
	var press := ActSolid.make(Rect2i(32, 16, 32, 8)).travel(Vector2i(0, 40), 40, 10)
	root.add_child(press)
	var b := ActBody.new()
	b.size = Vector2i(12, 24)
	root.add_child(b)
	b.place(Vector2(48, 64))
	var squashed := [0]
	b.squashed.connect(func() -> void: squashed[0] += 1)
	await frames(120)
	check(press.rect().end.y == 40 and b.position == Vector2(48, 64), "a press stops on the head of who can not get away (y %d)" % press.rect().end.y)
	check(squashed[0] == 1, "and squashes once, not in every step (%d)" % squashed[0])
	b.place(Vector2(100, 64))
	await frames(30)
	check(press.position.y == 56.0, "it goes on when the way is free")
	b.free()
	press.free()
	m.free()


## Hands on the edge of a travelling block: they let go when it leaves.
func _test_hang() -> void:
	var m := _map(["..............", "..............", "..............", "..............", "..............", "..............", "##############"])
	var block := ActSolid.make(Rect2i(160, 40, 40, 16))
	root.add_child(block)
	var h := _hero("runner", Vector2(153, 58), func() -> int: return ActInput.RIGHT)
	var n := 0
	while h.st != "ledge" and n < 40:
		await physics_frame
		n += 1
	h.control = func() -> int: return 0
	await frames(20)
	check(h.st == "ledge" and h.box().position.y == 40, "the hero hangs on the edge of a block (after %d steps)" % n)
	block.travel(Vector2i(30, 0), 40)
	await frames(30)
	check(h.st != "ledge" and h.position.y > 70, "hands let go of a block that travels away (%s, y %d)" % [h.st, h.position.y])
	# Climbing up while a second block comes down on the place: back into the air, not into the block.
	block.steps = 0
	block.position = Vector2(160, 40)
	h.place(Vector2(153, 58))
	h.go("air")
	h.control = func() -> int: return ActInput.RIGHT
	while h.st != "climb_up" and n < 120:
		await physics_frame
		n += 1
	var lid := ActSolid.make(Rect2i(160, 24, 40, 16))
	root.add_child(lid)
	var inside := 0
	for i in 40:
		await physics_frame
		inside += int(ActWorld.solid(h.box()))
	check(n < 120 and inside == 0, "a climb stops when the place is taken (%d steps inside)" % inside)
	lid.free()
	h.free()
	block.free()
	m.free()


## Random buttons among presses, lifts and ladders: never a step inside a solid, never out of the map.
func _test_random() -> void:
	var m := _map([
		"########################################",
		"#......................................#",
		"#....==......####......|.......%%......#",
		"#...........#...#......|.......%%......#",
		"#..--.......#...#......|..---..%%...==.#",
		"#...........#...#......|...............#",
		"#..P...##...........##.|......#######..#",
		"#......##.^^..==....##.|......#.....#..#",
		"########################################"])
	var blocks: Array[ActSolid] = [
		ActSolid.make(Rect2i(200, 112, 40, 10)).travel(Vector2i(0, -90), 70, 20),
		ActSolid.make(Rect2i(100, 64, 30, 10)).travel(Vector2i(60, 0), 45, 10),
		ActSolid.make(Rect2i(330, 110, 24, 18)).travel(Vector2i(0, -94), 45, 10),
		ActSolid.make(Rect2i(540, 96, 20, 16)).travel(Vector2i(-90, 0), 45, 10)]
	for s in blocks:
		root.add_child(s)
	var heroes: Array[ActHero] = []                 # one of every preset, all in the same room at once: they do not see each other
	for preset in ActFeel.names():
		var dice := RandomNumberGenerator.new()
		dice.seed = 7
		var keep := [0, 0]
		var h := _hero(preset, m.spawn("P"), func() -> int:
			if keep[1] <= 0:
				keep[1] = dice.randi_range(1, 18)
				keep[0] = [1, 2, 1 | 128, 2 | 128, 16, 16 | 1, 16 | 2, 32, 32 | 4, 32 | 8, 8, 8 | 16, 4, 64, 256, 0][dice.randi() % 16]
			keep[1] -= 1
			return keep[0])
		h.god = true
		heroes.append(h)
	var bad: Array[int] = []
	bad.resize(heroes.size())
	for i in 4000:
		await physics_frame
		for k in heroes.size():
			bad[k] += int(ActWorld.solid(heroes[k].box()) or not m.area().encloses(heroes[k].box()))
	for k in heroes.size():
		check(bad[k] == 0, "%s: 4000 steps of random buttons among moving blocks, %d of them inside a solid" % [ActFeel.names()[k], bad[k]])
		heroes[k].free()
	for s in blocks:
		s.free()
	m.free()

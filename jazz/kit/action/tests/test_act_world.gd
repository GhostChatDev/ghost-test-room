extends TestKit
## Map, moving platforms and bodies of the action kit, each against numbers.


func _map(lines: Array, tile: int = 16, ways: Array = []) -> ActMap:
	var m := ActMap.make(lines, tile, ways)
	root.add_child(m)
	return m


func _body(at: Vector2, size: Vector2i = Vector2i(12, 24)) -> ActBody:
	var b := ActBody.new()
	b.size = size
	root.add_child(b)
	b.place(at)
	return b


func run() -> void:
	await frames(2)
	_test_text()
	_test_walls()
	await _test_movers()
	await _test_engine_walls()


func _test_text() -> void:
	var m := _map(["..P..e.e", "..-|...^", "%%%|####"])
	check(m.spawn("P") == Vector2(40, 16) and m.spawns["e"].size() == 2 and m.spawn("e", 1) == Vector2(120, 16), "letters become places at the bottom middle of their tile")
	check(m.solid(Rect2i(0, 40, 4, 4)) and not m.solid(Rect2i(0, 20, 4, 4)), "weak walls are solid, air is not")
	check(m.one_way(16, 40, 50) and not m.one_way(17, 40, 50) and m.one_way(16, 50, 52) and not m.one_way(32, 50, 60), "one-way tops and the top of a ladder hold, the middle of a ladder does not")
	check(m.spikes(Rect2i(118, 28, 4, 4)) and not m.spikes(Rect2i(118, 17, 4, 4)), "only the inner half of spikes hurts")
	var broke: Array = []
	m.broke.connect(func(c: Vector2i) -> void: broke.append(c))
	m.weak_hp = 2
	ActWorld.strike_walls(Rect2i(0, 34, 8, 4), 1)
	var held := m.solid(Rect2i(0, 40, 4, 4))
	ActWorld.strike_walls(Rect2i(0, 34, 8, 4), 1)
	check(held and not m.solid(Rect2i(0, 40, 4, 4)) and broke == [Vector2i(0, 2)], "a weak wall of 2 hp breaks at the second blow")
	check(ActMap.problems(["#P", "##"]).is_empty() and ActMap.problems(["#.", "#?x"]).size() == 3, "problems() finds a short line, an unknown sign and a missing start: %s" % [ActMap.problems(["#.", "#?x"])])
	m.free()


## An 8 px wall and speeds far above any preset: nobody ever gets through, from both sides and from above.
func _test_walls() -> void:
	var m := _map(["....................", "..........#.........", "..........#.........", "..........#.........", "####################"], 8)
	for speed: float in [3.5, 7.3, 16.0, 40.0]:
		for side: int in [1, -1]:
			var b := _body(Vector2(84 - side * 60, 32), Vector2i(10, 20))
			var wall := 0
			for i in 60:
				b.vel = Vector2(speed * side, 0)
				b.move(b.vel)
				wall = b.wall if b.wall != 0 else wall
			check(wall == side and b.position.x == 84 - side * 9, "speed %.1f, side %d: stands at the 8 px wall (x %d)" % [speed, side, b.position.x])
			b.free()
	var f := _body(Vector2(20, -200), Vector2i(10, 20))
	f.vel.y = 37.0
	for i in 20:
		f.move(f.vel)
		if f.on_floor:
			break
	check(f.position.y == 32.0 and f.on_floor and f.vel.y == 0.0, "a fall of 37 px a step ends on the floor (y %d)" % f.position.y)
	f.free()
	m.free()
	# Corner help: a head under an edge, 4 px too far to the side.
	m = _map([".....", ".....", "##...", ".....", ".....", "....."])
	for help: int in [4, 3]:
		var b := _body(Vector2(34, 90))
		b.corner = help
		b.vel.y = -4.0
		for i in 12:
			b.move(Vector2(0, b.vel.y))
		check((b.position.y < 60) == (help == 4), "4 px under a corner: with %d px of help the head is at %d" % [help, b.box().position.y])
		b.free()
	m.free()


func _test_movers() -> void:
	var m := _map(["........", "..==....", "........", "########"], 16, [{"by": Vector2i(48, 0), "steps": 40, "wait": 10}])
	await frames(1)
	var b := _body(Vector2(48, 16))
	check(m.movers.size() == 1 and b.on_floor, "a run of = is one platform that holds")
	var far := 0.0
	for i in 60:
		await physics_frame
		b.move(Vector2(0, 1))
		far = maxf(far, b.position.x)
	check(far == 96.0 and b.position.y == 16.0, "it carries its rider 48 px (to x %d)" % far)
	b.free()
	m.free()


func _test_engine_walls() -> void:
	var m := _map(["......", "......", "###...", "######"])
	await frames(3)
	var ray := PhysicsRayQueryParameters2D.create(Vector2(8, 4), Vector2(8, 200))
	var hit := m.get_world_2d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(hit.position.y - 32.0) < 0.1, "engine bodies find the same walls")
	m.free()

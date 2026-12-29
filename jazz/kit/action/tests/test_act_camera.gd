extends TestKit
## The camera: whole pixels, look ahead, rooms, and the shake of ActJuice.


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
	await _test_new_room()
	await _test_camera()
	await _test_far()
	await _test_swapped()


## A game that builds each room anew while the world stands still behind the dark of a door: the old camera goes and the
## new one comes inside one physics step. The new one must be the one the view looks through, or the picture is empty.
class Builder extends Node:
	var make: Callable

	func _physics_process(_delta: float) -> void:
		if make.is_valid():
			make.call()
			make = Callable()


func _test_new_room() -> void:
	var view := ActPixelView.new()
	var builder := Builder.new()
	builder.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(view)
	root.add_child(builder)
	var b := ActBody.new()
	b.size = Vector2i(12, 24)
	var now := {"place": null, "cam": null}
	for i in 3:
		paused = i > 0
		await frames(3)
		builder.make = func() -> void:
			if now.place != null:
				now.place.remove_child(b)
				now.place.free()
			now.place = Node2D.new()
			now.cam = ActCamera.new()
			now.cam.limits = Rect2i(0, 0, 1600, 192)
			view.world.add_child(now.place)
			now.place.add_child(b)
			now.place.add_child(now.cam)
			b.place(Vector2(800 + i * 100, 176))
			now.cam.follow(b)
		await frames(3)
		check(view.small.get_camera_2d() == now.cam, "room %d: the view looks through its camera behind the dark" % i)
		paused = false
		await frames(3)
		check(view.small.get_camera_2d() == now.cam, "room %d: and when the game goes on" % i)
		near(view.small.canvas_transform.origin.x, -now.cam.position.x, 0.5, "room %d: the picture stands where the camera stands" % i)
	view.free()
	builder.free()


func _test_camera() -> void:
	ActStep.reset()
	var line := ".".repeat(60)
	var m := _map([line, line, line, line, line, line, line, line, line, line, line, "#".repeat(60)])
	var b := _body(Vector2(200, 176))
	var juice := ActJuice.new()
	var cam := ActCamera.new()
	root.add_child(juice)
	root.add_child(cam)
	cam.follow(b)
	var whole := true
	var back := 0
	var last := b.position.x - cam.position.x
	for i in 150:
		b.vel.x = 1.7
		b.move(Vector2(1.7, 0))
		await physics_frame
		var on_screen := b.position.x - cam.position.x
		whole = whole and cam.position == cam.position.round() and b.position == b.position.round()
		back += int(on_screen > last)
		last = on_screen
	near(b.position.x - 200.0, 255.0, 1.0, "the body walked px in 150 steps")
	check(whole, "camera and body stand on whole pixels in all of 150 steps at 1.7 px a step")
	check(back <= 1, "the body never trembles on the picture (%d steps back)" % back)
	near(b.position.x - cam.position.x, 160 - ActCamera.LOOK, 2, "it looks ahead")
	ActJuice.calm = false
	ActJuice.shake(1.0)
	await frames(3)
	var shook := cam.position == cam.position.round()
	ActJuice.calm = true
	ActJuice.shake(1.0)
	await frames(3)
	check(shook and juice.offset == Vector2i.ZERO, "a shake keeps whole pixels, and the calm setting takes it away")
	await _test_calm(juice)
	ActJuice.calm = false
	juice.trauma = 0.0
	cam.rooms = [Rect2i(0, 0, 480, 192), Rect2i(480, 0, 480, 192)]
	var changed: Array[int] = []
	cam.room_changed.connect(func(i: int) -> void: changed.append(i))
	b.place(Vector2(470, 176))
	cam.follow(b)
	var edge := cam.position.x
	b.place(Vector2(486, 176))
	await frames(3)
	var frozen := not ActStep.running()
	await frames(ActCamera.ROOM_STEPS + 2)
	check(edge == 160 and cam.position.x == 480 and changed == [1], "a room holds the camera (x %d), the next one slides in (x %d)" % [edge, cam.position.x])
	check(frozen and ActStep.running(), "everyone waits while the room slides, not longer")
	for n: Node in [m, b, juice, cam]:
		n.free()


## A hero who says how far he wants to see (ActFeel.look_ahead) leaves that much of the picture behind him at full run: he sees a second ahead,
## softly, and never a step back. One who says nothing sees what he always saw.
func _test_far() -> void:
	ActStep.reset()
	var line := ".".repeat(300)
	var m := _map(range(20).map(func(_i: int) -> String: return line) + ["#".repeat(300)])
	for which: String in ["pixel480", "blade"]:
		var wide := 480 if which == "pixel480" else 320
		var view := ActPixelView.new(Vector2i(wide, wide * 9 / 16))
		var hero := ActHero.new()
		var cam := ActCamera.new()
		var way := {"bits": 0}
		hero.set_feel(ActFeel.preset(which))
		hero.control = func() -> int: return way.bits
		root.add_child(view)
		view.world.add_child(hero)
		view.world.add_child(cam)
		hero.place(Vector2(1200, 320))
		cam.follow(hero)
		await frames(30)
		var on := func() -> float: return hero.position.x - cam.corner.x
		var seen: Array[float] = [on.call()]
		for part: Array in [[ActInput.RIGHT, 90], [0, 150], [ActInput.RIGHT, 90], [ActInput.LEFT, 120]]:
			way.bits = part[0]
			for i in part[1]:
				await physics_frame
				await process_frame
				seen.append(on.call())
		var ahead := func(i: int) -> float: return (wide * 0.5 - seen[i]) / wide
		if which == "blade":
			near(seen[90], 160 - ActCamera.LOOK, 1.0, "blade: %d px before the middle, as ever" % ActCamera.LOOK)
		else:
			check(ahead.call(90) >= 0.15 and ahead.call(90) <= 0.25, "at full run %.0f %% of the picture lie behind the middle" % (ahead.call(90) * 100.0))
			check((wide - seen[90]) / hero.feel.run_speed >= 58.0, "he sees %.0f steps of his run ahead" % ((wide - seen[90]) / hero.feel.run_speed))
			check(ahead.call(45) > 0.13, "after three quarters of a second he sees nearly as far: %.0f %%" % (ahead.call(45) * 100.0))
			check(ahead.call(240) < 0.12, "standing he comes back towards the middle: %.0f %%" % (ahead.call(240) * 100.0))
			check(ahead.call(340) > ahead.call(330) - 0.02 and ahead.call(450) <= -0.15, "he turns, and the picture follows when he means it: %.0f %%" % (ahead.call(450) * 100.0))
			var jump := 0.0
			var jerk := 0.0
			for i in range(2, seen.size()):
				jump = maxf(jump, absf(seen[i] - seen[i - 1]))
				jerk = maxf(jerk, absf(seen[i] - 2.0 * seen[i - 1] + seen[i - 2]))
			check(jump <= 5.0 and jerk <= 2.0, "softly: at most %.0f px in one step on the picture, and %.0f px more than in the step before" % [jump, jerk])
			var back := range(2, 91).any(func(i: int) -> bool: return seen[i] > seen[i - 1])
			check(not back, "and while he sets off never a step back: no trembling")
			way.bits = ActInput.RIGHT
			for i in 110:
				await physics_frame
			way.bits = ActInput.ATTACK
			await physics_frame
			await process_frame
			var before: float = on.call()
			for i in 14:
				await physics_frame
				await process_frame
			check(hero.st == "attack" and absf(on.call() - before) <= 2.0, "a blow out of the run: he stands still on the picture, %.0f px" % (on.call() - before))
		view.free()
	m.free()


## Every part of the setting for less motion, each against the same call without it.
func _test_calm(juice: ActJuice) -> void:
	var count := {}
	for calm: bool in [false, true]:
		ActJuice.calm = calm
		juice.trauma = 0.0
		juice.kick = Vector2.ZERO
		juice.veil = 0.0
		juice.sparks.clear()
		ActJuice.shake(0.5)
		check((juice.trauma == 0.0) == calm, "calm %s: shake gives trauma %.2f" % [calm, juice.trauma])
		ActJuice.push(Vector2(4, 0))
		check((juice.kick == Vector2.ZERO) == calm, "calm %s: the camera kick is %s" % [calm, juice.kick])
		ActJuice.flash(0.6)
		check((juice.veil == 0.0) == calm, "calm %s: the flash over the picture is %.2f" % [calm, juice.veil])
		ActJuice.burst(Vector2.ZERO, 20, Color.WHITE)
		count[calm] = juice.sparks.size()
	check(count[false] == 20 and count[true] == 10, "calm: half the sparks (%s)" % count)
	# Switched on in the middle of a shake and a flash, it stops them at once.
	ActJuice.calm = false
	ActJuice.shake(1.0)
	ActJuice.push(Vector2(6, 0))
	ActJuice.flash(0.7)
	ActJuice.calm = true
	await frames(1)
	check(juice.offset == Vector2i.ZERO and juice.veil == 0.0, "switched on in the middle of it, the picture is still at once")
	juice.sparks.clear()
	ActJuice.calm = false


## Swaps a level (here only its camera) in the middle of a step, the way a game goes to its next part. The new camera often
## gets the place in memory of the old one, and the engine then passes over it when it asks who is the camera now.
class Swapper extends Node:
	var cam: ActCamera

	func _swap() -> void:
		cam.free()
		cam = ActCamera.new()
		add_child(cam)

	func _physics_process(_delta: float) -> void:
		get_tree().call_group("swap", "_swap")


func _test_swapped() -> void:
	for c in root.find_children("*", "ActCamera", true, false):
		c.free()
	var s := Swapper.new()
	s.cam = ActCamera.new()
	s.add_child(s.cam)
	s.add_to_group("swap")
	root.add_child(s)
	var lost := 0
	for i in 60:
		await physics_frame
		s.set_physics_process(false)
		await physics_frame
		await physics_frame
		lost += int(root.get_camera_2d() != s.cam)
		s.set_physics_process(true)
	s.free()
	check(lost == 0, "a new level always shows through its own camera (lost %d of 60 times)" % lost)

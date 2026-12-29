extends TestKit
## What a great moment needs from the rules: a blow that is ready comes whatever way he presses (ActHero.armed), and the camera puts it into
## its place in the picture (ActCamera.compose).

const A: int = ActInput.ATTACK

var hero: ActHero
var bits: int = 0


func run() -> void:
	await frames(2)
	await _armed()
	await _composed()


func _armed() -> void:
	var map := ActMap.make(range(20).map(func(_i: int) -> String: return ".".repeat(40)) + ["#".repeat(40)])
	root.add_child(map)
	hero = ActHero.new()
	hero.set_feel(ActFeel.preset("pixel480"))
	hero.control = func() -> int: return bits
	root.add_child(hero)
	for way: String in ["", "up", "down", "in the air", "in a chain"]:
		hero.revive(Vector2(320, 320))
		hero.armed = "" if way == "in a chain" else "final"
		await frames(4)
		if way == "in the air":
			await _press(ActInput.JUMP, 14)
		if way == "in a chain":
			await _press(A)
			check(hero.attack.name == "cut_1", "nothing is ready: the blow he asks for")
			hero.armed = "final"
			hero.connected = true                    # it has hit: from here on something may break in
			await frames(6)
		await _press(A | {"up": ActInput.UP, "down": ActInput.DOWN}.get(way, 0))
		check(hero.attack != null and hero.attack.name == "final", "ready, pressed %s: the great blow comes" % way)
		var again := hero.t
		await _press(A)
		check(hero.attack.name == "final" and hero.t > again, "pressed once more: it is not begun anew")
	hero.armed = ""
	await frames(80)
	await _press(A)
	check(hero.attack.name == "cut_1", "not ready any more: the chain as before")
	var cut: ActAttack = hero.feel.attacks.cut_3
	check(cut.opens(9, true) and not cut.opens(8, true) and not cut.opens(9, false) and cut.opens(20, false) and cut.opens(cut.length(), false), "a blow opens at the first step at which anything may break in")
	hero.free()
	map.free()


func _press(what: int, n: int = 2) -> void:
	bits = what
	await frames(n)
	bits = 0


func _composed() -> void:
	var camera := ActCamera.new()
	camera.size = Vector2i(480, 270)
	camera.limits = Rect2i(0, 0, 1000, 270)
	var body := ActBody.new()
	root.add_child(body)
	root.add_child(camera)
	body.place(Vector2(500, 228))
	camera.follow(body)
	await frames(70)
	var was := camera.corner.x
	camera.compose(Vector2(600, 150), Vector2(0.6, 0.5), 12)
	var way: Array[int] = []
	for i in 14:
		await frames(1)
		way.append(camera.corner.x)
	check(way[12] == 600 - 288 and way[13] == way[12], "after 12 steps the place stands where it was wanted: %s" % [way])
	check(way[0] - was < 8 and range(1, 13).all(func(i: int) -> bool: return way[i] >= way[i - 1] and way[i] - way[i - 1] < 20), "it glides there and does not jump")
	ActStep.freeze(6)
	camera.let_go(20)
	await frames(24)
	check(camera.corner.x == was, "let go: back to him, also while the time stands still: %d, before %d" % [camera.corner.x, was])
	body.place(Vector2(700, 228))
	camera.compose(Vector2(990, 100), Vector2(0.5, 0.5), 4)
	await frames(8)
	check(camera.view().end == Vector2i(1000, 270), "it never shows what is outside of the room")
	body.place(Vector2(400, 228))
	await frames(8)
	check(camera.view().grow(-40).has_point(Vector2i(400, 228)), "who runs away from the moment is still in the picture: %s" % camera.view())
	camera.free()
	body.free()

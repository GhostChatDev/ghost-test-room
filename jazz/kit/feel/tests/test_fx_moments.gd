extends TestKit
## Squash by rows, the light on the wall, the lean of the camera, the slow end of a fight, the rumble.

## One that asks the camera at the end of a step, as a painted room does (StgRoom).
class Asks extends Node:
	var most: float = 0.0              # px between what it is told and where the picture stands

	func _init() -> void:
		process_physics_priority = 200

	func _physics_process(_delta: float) -> void:
		var c := ActWorld.camera as ActCamera
		most = maxf(most, (c.get_screen_center_position() - Vector2(c.size) * 0.5 - c.position).length())


var stage: FxStage


func run() -> void:
	_squash()
	await _worn()
	await _light()
	await _camera()
	await _last()
	await _rumble()


func _squash() -> void:
	for by: int in [-7, -2, 3]:
		var m := FxSquash.shape(by, 60.0, Vector2(12, 0))
		check((m * Vector2(12, 0)).is_equal_approx(Vector2(12, 0)) and is_equal_approx((m * Vector2(12, -60)).y, -60.0 - by), "%d rows: the feet stay, the head goes by whole rows" % by)
		check(absf(m.determinant() - 1.0) < 0.001, "%d rows: the area stays" % by)
	var s := FxSquash.new()
	var low: Array = []
	for w in [1, 2, 3, 4]:
		s.play("land", w)
		var least := 0
		for i in 10:
			s.step([], Vector2.ZERO, 60.0, 1.0)
			least = mini(least, s.rows)
		low.append(least)
		check(s.rows == 0, "weight %d: and he stands as before" % w)
	check(low[0] > low[1] and low[1] > low[2] and low[2] > low[3] and low[3] >= -8, "the heavier the landing, the lower: %s rows" % [low])
	s.play("jump")
	s.step([], Vector2.ZERO, 60.0, 1.0)
	check(s.rows > 0, "a jump makes him longer")


func _worn() -> void:
	await _open("jump")
	var got: Array[int] = []
	for way in ["", "off", "calm"]:
		if way == "off":
			FxFeel.off("squash")
		ActJuice.calm = way == "calm"
		stage.feel.heard("land", {"speed": 5.0, "weight": 3})
		await frames(1)
		got.append(stage.feel.squash.rows)
		FxFeel.on("squash")
	ActJuice.calm = false
	check(got[0] < 0 and got[1] == 0 and got[2] == 0, "a landing presses the hero together, not when it is off, not with less motion: %s" % [got])
	stage.free()
	for nested: bool in [false, true]:
		await _two(nested)


## A hero of two pictures, arm and blade over live cloth: they are pressed as one, and what hangs on him goes with them.
func _two(nested: bool) -> void:
	var hero := FxSprites.new(nested)
	await _open("jump", 1, FxDummy.make(Vector2.ZERO, hero))
	var skin := hero.pictures[0]
	var arm := hero.pictures[1]
	var stands: Dictionary = stage.feel.points()
	stage.feel.heard("land", {"speed": 5.0, "weight": 3})
	await frames(1)
	var s := stage.feel.squash
	check(s.rows == -5 and s.changed.has(skin) and s.changed.has(arm) != nested, "%d rows less: both pictures, but not twice" % -s.rows)
	if not nested:
		check(s.changed[skin] == s.changed[arm], "exactly the same way")
	var at := stage.feel.at
	check(at.neck.y > stands.neck.y + 2.0 and at.hand.y > stands.hand.y and at.feet == stands.feet, "neck and hand go down with them, the feet stay")
	check(at.neck.is_equal_approx(stage.hero.position + s.changed[skin] * (stands.neck - stage.hero.position)), "so hair and light stay on the picture")
	await frames(20)
	check(s.changed.is_empty() and stage.feel.at.neck == stands.neck, "and all is as before")
	stage.free()


func _open(move: String, foes: int = 1, hero: FxDummy = null) -> void:
	stage = FxStage.new()
	stage.hero = hero
	stage.many = foes
	stage.look_for(move)
	root.add_child(stage)
	await frames(10)


## The light of a great blow: one short flash on the wall along the way of the blade, not on the floor, behind everybody.
func _light() -> void:
	await _open("great")
	var light := stage.feel.light
	var told: Array = []
	stage.feel.lit.connect(func(at: Vector2, how: float) -> void: told.append([at, how]))
	stage.hero.look_play("great")
	var steps := 0
	var frozen_after := 0
	for i in 60:
		await physics_frame
		var on := light.t < FxPulse.SEEN.size()
		if on and steps == 0:
			_stones(light, stage.feel.trail.places(5))
		steps += int(on)
		frozen_after += int(not on and steps > 0 and not ActStep.running())
	check(steps >= 4 and steps <= 7 and frozen_after >= 3, "a flash of %d steps; for %d more steps the hit holds without it" % [steps, frozen_after])
	check(told.size() == 1, "and lamps of the room hear of it, once")
	var actors := stage.view.world.get_children().filter(func(n: Node) -> bool: return n is ActBody)
	check(actors.size() == 2 and actors.all(func(n: Node) -> bool: return n.get_index() > light.get_parent().get_index()), "it lies behind hero and foe")
	var best := INF
	for i in 5:
		var busy := slower()
		var t := Time.get_ticks_usec()
		light.flash(PackedVector2Array([Vector2(290, 160), Vector2(300, 150), Vector2(330, 140), Vector2(360, 150), Vector2(380, 180), Vector2(385, 210)]), 1.0, stage.style.blade)
		best = minf(best, (Time.get_ticks_usec() - t) / 1000.0 / busy)
	check(best < 1.5, "the step in which it begins costs %.2f ms" % best)
	stage.free()
	await _doors()


func _stones(light: FxPulse, way: PackedVector2Array) -> void:
	var on_floor := 0
	var reached: Array[int] = []
	for r in light.rows:
		on_floor += int(ActWorld.solid(r[0]))
		for k in way.size():
			if r[1] == 0 and Rect2(r[0]).grow(1.0).has_point(way[k]) and not k in reached:
				reached.append(k)
	check(light.rows.size() > 30 and on_floor == 0, "%d rows of stones, none in solid ground" % light.rows.size())
	check(reached.size() == way.size(), "brightest along the whole way of the blade: %s" % [reached])


## In another room there is another wall.
func _doors() -> void:
	await _open("great")
	var room := Node2D.new()
	stage.view.world.add_child(room)
	var old := stage.feel.light
	stage.view.world.remove_child(stage.hero)
	room.add_child(stage.hero)
	await frames(3)
	check(not is_instance_valid(old) and stage.feel.light.is_inside_tree() and stage.feel.light.get_parent().get_parent() == room, "after a door light and after-images lie in the new room")
	stage.free()


## The most px the picture stands away from where the camera wants it, over a great blow; and in how many steps of the freeze.
func _leans() -> Vector2i:
	await _open("great")
	stage.hero.look_play("great")
	var asks := Asks.new()
	stage.add_child(asks)
	var out := Vector2i.ZERO
	var whole := true
	for i in 60:
		await physics_frame
		await process_frame
		var by := stage.feel.camera.shift if stage.feel.camera._t >= 0 else Vector2.ZERO
		whole = whole and by == by.round()
		out.x = maxi(out.x, int(by.length()))
		out.y += int(by.length() > 2.0 and not ActStep.running())
	check(whole, "a picture of pixels only leans by whole pixels, and does not come nearer")
	check(asks.most < 0.01, "who asks the camera in the same step is told where the picture stands: %.0f px beside it" % asks.most)
	check(stage.feel.camera._t == -1 and stage.camera.zoom == Vector2.ONE, "it stands as before")
	stage.free()
	return out


func _camera() -> void:
	var by := await _leans()
	check(by.x >= 3 and by.x <= 8 and by.y >= 3, "a great blow: it leans %d px, held for %d steps of the freeze" % [by.x, by.y])
	FxFeel.off("camera")
	check((await _leans()).x == 0, "not when it is off")
	FxFeel.on("camera")
	ActJuice.calm = true
	check((await _leans()).x == 0, "not with less motion")
	ActJuice.calm = false
	await _open("slash_1")
	stage.camera.limits = Rect2i(stage.camera.corner, stage.camera.size)
	stage.feel.camera.lean(stage.hero.position + Vector2(200, 0), 1.0)
	await frames(4)
	check(stage.camera.position == Vector2(stage.camera.corner), "never out of the room")
	stage.free()


## Steps that wait in the 50 after the last of `foes` fell.
func _waits(foes: int) -> int:
	await _open("slash_1", foes)
	ActStep.reset()
	for f in stage.foes:
		f.hp = 0
		f.emit_signal("moved", "die", {"at": f.middle(), "push": Vector2(1, -0.3)})
	var out := 0
	for i in 50:
		await physics_frame
		out += int(not ActStep.running())
	stage.free()
	ActStep.reset()
	return out


func _last() -> void:
	var usual := await _waits(1)
	check(usual == 0, "one foe alone is no fight: %d steps wait" % usual)
	var slow := await _waits(3)
	check(slow > 15 and slow < 35, "the last of three falls slowly: %d of 50 steps wait" % slow)
	FxFeel.off("slow")
	check((await _waits(3)) == 0, "not when it is off")
	FxFeel.on("slow")


func _rumble() -> void:
	await _open("great")
	FxCamera.rumbled = []
	stage.hero.look_play("great")
	await frames(30)
	check(FxCamera.rumbled == [4], "the controller gets one push of the weight of the blow: %s" % [FxCamera.rumbled])
	FxFeel.off("rumble")
	stage.feel.heard("hurt", {"damage": 1, "push": Vector2.LEFT})
	check(FxCamera.rumbled.size() == 1, "none when it is off")
	FxFeel.on("rumble")
	stage.free()

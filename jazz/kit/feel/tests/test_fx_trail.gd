extends TestKit
## The light of the blade: it follows the real way, ends at the blade, is open behind, grows thinner while a hit holds the time, goes on with the
## blade that swings through, leaves only a thin line, and never covers the floor.

var stage: FxStage
var made: Array[FxTrail] = []


func run() -> void:
	_shape()
	_after()
	_stab()
	_down()
	_round()
	await _blow("slash_1", 2)
	await _blow("great", 4)
	await _thrown_up()
	await _off()
	await _only_a_hand()
	for t in made:
		t.free()


func _new() -> FxTrail:
	made.append(FxTrail.new())
	return made[-1]


static func at(degrees: float, long: float = 60.0) -> Vector2:
	return Vector2.from_angle(deg_to_rad(degrees)) * long


## A blade that turns around a hand at 0,0 from behind over the head to the front.
func _cut(weight: int, over: String = "", from: float = -170.0, to: float = 10.0) -> FxTrail:
	var t := _new()
	t.over = over
	t.step(Vector2.ZERO, at(from), false)
	t.begin(weight)
	t.step(Vector2.ZERO, at(to), true)
	return t


func _shape() -> void:
	var t := _cut(2)
	var edges := t.shape()
	check(edges[0].size() > 20 and edges[0][-1].distance_to(at(10)) < 0.1, "it ends at the tip of the blade that is shown")
	check(Array(edges[0]).all(func(p: Vector2) -> bool: return absf(p.length() - 60.0) < 1.5), "it lies on the way of the tip, not on a line across")
	check(edges[0][edges[0].size() / 2].y < -50.0, "it went over the head")
	check(edges[0][0].distance_to(edges[1][0]) < 1.0 and edges[0][-8].distance_to(edges[1][-8]) > 20.0, "thin behind, wide in front")
	var widest := {}
	for w in range(1, 5):
		widest[w] = _wide(_cut(w))
	check(widest[1] < widest[2] and widest[2] < widest[3] and widest[3] < widest[4] and widest[4] < 60.0, "the heavier, the wider: %s" % widest)


## px of its widest place.
static func _wide(t: FxTrail) -> float:
	var edges := t.shape()
	var most := 0.0
	for i in edges[0].size():
		most = maxf(most, edges[0][i].distance_to(edges[1][i]))
	return most


## What is left of it: a hit holds the time, then the blow is over and the blade stays, or swings on.
func _after() -> void:
	for w in range(1, 5):
		var t := _cut(w)
		var full := _wide(t)
		for i in 3:
			t.wait()
		var early := _wide(t)
		for i in 6:
			t.wait()
		check(early == full and _wide(t) < full * 0.6 and t.shape()[0].size() == t.tips.size(), "weight %d: whole at the contact, then thinner while the hit holds, so that the foe is seen" % w)
		var parts: Array[float] = []
		var lump := 0.0
		for i in FxTrail.LIFE[w] + 1:
			t.step(Vector2.ZERO, at(10), false)
			parts.append(t.left())
			lump = maxf(lump, _wide(t))
			if i == 2:
				check(t.shape()[0][-1].distance_to(at(10)) < 0.1 and t.shape()[0][0].x > 0.0, "weight %d: it goes out from its tail, the end at the blade goes last" % w)
		check(parts[0] < 1.0 and parts[2] < parts[0] and t.tips.is_empty(), "weight %d: in steps, and then it is gone: %s" % [w, parts])
		check(lump <= 5.0, "weight %d: after the blow only a line is left, no lump: %.1f px" % [w, lump])
	var on := _cut(2)
	on.step(Vector2.ZERO, at(50), false)
	check(on.shape()[0][-1].distance_to(at(50)) < 0.1 and _wide(on) > 5.0 and _wide(on) < 20.0, "the blade swings through: the light goes with it, smaller: %.0f px" % _wide(on))
	on.step(Vector2.ZERO, at(90), false)
	check(on.shape()[0][0].angle() > deg_to_rad(9.0), "and nothing of it stays where the foe was hit")
	var back := _cut(2)
	back.step(Vector2.ZERO, at(-40), false)
	check(back.tips[-1].distance_to(at(10)) < 0.1, "the blade goes back: the light does not")


## A thrust has no turn: a thin lens on its line.
func _stab() -> void:
	var t := _new()
	t.step(Vector2(-20, 0), Vector2(20, 0), false)
	t.begin(2)
	t.step(Vector2(10, 0), Vector2(60, 0), true)
	var edges := t.shape()
	check(edges[0].size() > 5 and edges[0][edges[0].size() / 2].distance_to(edges[1][edges[1].size() / 2]) < 15.0, "a stab leaves a thin line, not a field")


## A level blade that falls with him: the light stands over the blade, not as a spear at its tip.
func _down() -> void:
	var t := _new()
	t.step(Vector2.ZERO, Vector2(60, 0), false)
	t.begin(4)
	for i in range(1, 5):
		t.step(Vector2(0, i * 14), Vector2(60, i * 14), true)
	var edges := t.shape()
	check(edges[0].size() > 5 and Array(edges[0]).all(func(p: Vector2) -> bool: return absf(p.x - 60.0) < 0.1) and Array(edges[1]).all(func(p: Vector2) -> bool: return p.x <= 60.0) and _wide(t) > 25.0, "a blade that falls leaves light on its way, on the side of the hand: %.0f px" % _wide(t))


func _round() -> void:
	check(_cut(3, "over", -170, 20).shape()[0][20].y < 0.0 and _cut(3, "under", -170, 20).shape()[0][20].y > 0.0, "which way round, if a style says so")
	var t := _cut(4, "", -170, -10)
	for i in range(1, 6):
		t.step(Vector2.ZERO, at(-10 + i * 80), true)
		var all := 0.0
		for k in range(1, t.tips.size()):
			all += absf(t.tips[k - 1].angle_to(t.tips[k]))
		check(all < 3.7, "never a ring: %.1f of 6.3" % all)
	t.ground = 5.0
	t.step(Vector2.ZERO, at(90), true)
	check(t.tips[-1].y <= 5.0, "not through the floor")


func _open() -> void:
	stage = FxStage.new()
	root.add_child(stage)
	await frames(10)


## On a hero, with the buttons: seen from the first step that hits, still while the time stands still, and it is behind him.
func _blow(move: String, weight: int) -> void:
	await _open()
	var trail := stage.feel.trail
	stage.hero.look_play(move)
	var early := false
	var seen := 0
	var frozen: Array[PackedVector2Array] = []
	for i in 60:
		await physics_frame
		var phase: String = stage.hero.state().phase
		early = early or (phase == "startup" and not trail.tips.is_empty())
		if not ActStep.running() and phase == "active":
			frozen.append(trail.tips)
		if trail.tips.size() > 2:
			seen += 1
			if trail.lit and phase == "active":
				var tip: Vector2 = stage.hero.look_points().tip
				if trail.tips[-1].distance_to(Vector2(tip.x, minf(tip.y, trail.ground))) > 1.0:
					check(false, "%s: the light ends %.1f px from the blade" % [move, trail.tips[-1].distance_to(tip)])
	check(not early, "%s: nothing before it hits" % move)
	check(seen >= FxTrail.LIFE[weight] and trail.weight == weight and trail.tips.is_empty(), "%s: seen in %d steps, then gone" % [move, seen])
	check(frozen.size() >= 3 and frozen.all(func(t: PackedVector2Array) -> bool: return t == frozen[-1] and t.size() > 10), "%s: it stands in the freeze, whole" % move)
	check(trail.show_behind_parent and trail.get_parent() == stage.hero, "%s: behind the hero" % move)
	stage.free()


## A blow down that throws him up from the foe: he rises, and rising too is "active" for his picture, but no blow. Light and images end.
func _thrown_up() -> void:
	await _open()
	var h := stage.hero
	h.look_play("great")
	for i in 60:
		await physics_frame
		if stage.feel.trail.lit and ActStep.running():
			break
	check(stage.feel.trail.lit and stage.feel._fast == "blow", "a heavy blow has light and images")
	h.attack = null
	h.st = "air"
	h.position.y -= 4.0
	h.vel = Vector2(0, -9)
	var steps := 0
	while ((stage.feel.trail.lit or stage.feel._fast != "") and steps < 40) or not ActStep.running():
		steps += int(ActStep.running())
		await physics_frame
	check(steps <= 2 and h.state().phase == "active", "the blow is over and he flies up: its light ends too, after %d steps" % steps)
	stage.free()


func _off() -> void:
	FxFeel.off("trail")
	await _open()
	stage.hero.look_play("slash_1")
	var seen := 0
	for i in 40:
		await physics_frame
		seen += int(not stage.feel.trail.tips.is_empty())
	check(seen == 0, "switched off there is no light")
	FxFeel.on("trail")
	stage.free()


## A sheet that names the hand and not where the blade begins: the light still turns around the hand, not around a guess.
func _only_a_hand() -> void:
	for less: Array in [["base"], ["hand"]]:
		await _open()
		stage.hero.less.assign(less)
		stage.hero.look_play("slash_1")
		var seen := 0
		var far := 0.0
		for i in 40:
			await physics_frame
			var trail := stage.feel.trail
			if trail.lit and ActStep.running() and not trail.hands.is_empty():
				seen += 1
				far = maxf(far, trail.hands[-1].distance_to(stage.hero.look_points()["hand" if less == ["base"] else "base"]))
		check(seen > 0 and far < 1.5, "without '%s': the light begins at the hand, %.1f px away, in %d steps" % [less[0], far, seen])
		stage.free()

extends TestKit
## Dust: at every happening of the feet, thrown the right way, more by weight, from the colours of the ground, and soon gone.

var stage: FxStage


func run() -> void:
	FxWind.still()
	_kinds()
	await _run_and_stop()
	await _jump()
	await _events()


func _kinds() -> void:
	var ramp: PackedColorArray = FxStyle.new().dust.stone
	var many: Array = []
	var wide: Array = []
	for w in [1, 2, 3, 4]:
		var d := FxDust.new()
		d.land(Vector2(100, 100), w, ramp)
		many.append(d.balls.size())
		for i in 6:
			d.step()
		var xs := d.balls.map(func(b: Dictionary) -> float: return b.at.x)
		wide.append(roundi(xs.max() - xs.min()))
		check(xs.min() < 97.0 and xs.max() > 103.0 and d.balls.all(func(b: Dictionary) -> bool: return b.at.y < 100.0), "weight %d: it runs out to both sides, over the ground" % w)
		for i in 40:
			d.step()
		check(d.balls.is_empty(), "weight %d: and is gone in under a second" % w)
		d.free()
	check(many == [4, 12, 18, 26] and wide[0] < wide[1] and wide[1] < wide[3], "the heavier, the more and the wider: %s balls, %s px" % [many, wide])
	for facing: int in [1, -1]:
		var d := FxDust.new()
		d.start(Vector2.ZERO, facing, ramp)
		check(d.balls.all(func(b: Dictionary) -> bool: return b.v.x * facing < 0.0), "a start throws it behind him")
		d.balls.clear()
		d.skid(Vector2.ZERO, facing, ramp, 2.0)
		check(d.balls.all(func(b: Dictionary) -> bool: return b.v.x * facing > 0.0), "a skid throws it ahead")
		for i in 200:
			d.start(Vector2.ZERO, facing, ramp)
		check(d.balls.size() == FxDust.MOST, "never more than %d" % FxDust.MOST)
		d.free()


func _open(move: String) -> void:
	stage = FxStage.new()
	stage.style = FxStyle.from({"dust": {"snow": ["111111", "222222", "333333"]}})
	stage.look_for(move)
	root.add_child(stage)
	await frames(10)


func _run_and_stop() -> void:
	await _open("run")
	var h := stage.hero
	h.look_play("run")
	var puffs := 0
	var before := 0
	var skid := 0
	for i in 80:
		await physics_frame
		var now := stage.feel.dust.balls.filter(func(b: Dictionary) -> bool: return b.t <= 1).size()
		puffs += int(now > 0 and before == 0 and i < 48)
		skid += int(now > 0 and i >= 50)
		before = now
	check(puffs >= 3 and puffs <= 8, "start and steps: %d puffs in 48 steps of a run" % puffs)
	check(skid >= 2, "and the skid goes on for some steps: %d" % skid)
	stage.free()


func _jump() -> void:
	await _open("jump")
	stage.hero.look_play("jump")
	await frames(4)
	check(stage.feel.dust.balls.size() >= 2, "a jump leaves some")
	var most := 0
	for i in 60:
		await physics_frame
		if i > 25:
			most = maxi(most, stage.feel.dust.balls.size())
	check(most >= 4 and stage.feel.contact.pieces.is_empty(), "a landing too: %d balls, no stones" % most)
	check(ActJuice.current.sparks.is_empty(), "the plain dust of ActJuice is not there twice")
	stage.free()


## By events alone: weight 4 breaks stones, the ground gives the colour, a foe raises dust too, and off is off.
func _events() -> void:
	await _open("slash_1")
	var f := stage.feel
	f.heard("land", {"speed": 9.0, "weight": 4, "ground": "snow"})
	check(f.contact.pieces.size() >= 5, "a landing of weight 4 breaks small stones out of the ground")
	check(f.dust.balls[-1].ramp[2] == Color("333333"), "in the colours of the ground he stands on")
	check(absf(FxWind.at(stage.hero.position.x + 20.0)) > 0.5, "and pushes the air")
	f.dust.balls.clear()
	stage.foes[0].emit_signal("moved", "land", {"speed": 3.0, "weight": 2})
	check(not f.dust.balls.is_empty() and f.dust.balls[0].at.x > stage.hero.position.x + 40.0, "a foe that lands raises it where he is")
	f.dust.balls.clear()
	FxFeel.off("dust")
	for what in ["start", "turn", "jump", "land", "skid"]:
		f.heard(what, {"speed": 9.0, "weight": 3})
	await frames(6)
	check(f.dust.balls.is_empty(), "none when it is off")
	FxFeel.on("dust")
	FxWind.still()
	stage.free()

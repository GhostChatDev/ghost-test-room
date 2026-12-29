extends TestKit
## Where a blow lands: the star at the contact, sparks along the push, pieces of the foe, one white picture of him. Heavier is more.

var stage: FxStage


func run() -> void:
	_amounts()
	_others()
	_pieces()
	await _blow("slash_1", 2)
	await _blow("great", 4)
	await _juice()
	await _death()


func _hit(weight: int, push: Vector2 = Vector2(1, -0.2)) -> FxHit:
	var h := FxHit.new()
	h.strike(Vector2(100, 50), push, weight, FxStyle.new().spark)
	h.break_off(Vector2(100, 50), push, FxHit.PIECES[weight], FxStyle.new().debris.wood)
	return h


func _amounts() -> void:
	var many: Array = []
	for w in [1, 2, 3, 4]:
		var h := _hit(w)
		many.append(h.sparks.size() + h.pieces.size())
		check(h.stars.size() == 1 and h.stars[0].at == Vector2(100, 50), "weight %d: one star, exactly at the contact" % w)
		h.step()
		var ahead := h.sparks.filter(func(s: Dictionary) -> bool: return s.at.x > 100.0).size()
		check(ahead * 10 >= h.sparks.size() * 7, "weight %d: %d of %d sparks fly along the push" % [w, ahead, h.sparks.size()])
		h.free()
	check(many[0] < many[1] and many[1] < many[2] and many[2] < many[3], "the heavier, the more: %s" % [many])
	var left := _hit(2, Vector2(-1, 0))
	left.step()
	check(left.sparks.filter(func(s: Dictionary) -> bool: return s.at.x < 100.0).size() > 4, "a blow to the left throws them to the left")
	for i in 40:
		left.step()
	check(left.stars.is_empty() and left.sparks.is_empty(), "and in 40 steps all is gone")
	for i in 30:
		left.strike(Vector2.ZERO, Vector2.RIGHT, 4, FxStyle.new().spark)
	check(left.sparks.size() <= FxHit.MOST, "never more than %d" % FxHit.MOST)
	left.free()


func _others() -> void:
	var style := FxStyle.from({"debris": {"brass": ["000000", "111111", "222222", "333333"]}, "spark": ["000000", "111111", "222222", "333333", "ffffff"]})
	check(FxStyle.of(style.debris, "brass")[3] == Color("333333") and FxStyle.of(style.debris, "nobody knows") == style.debris.stone, "a style adds a material, an unknown one is stone")
	check(style.spark[4] == Color.WHITE and FxStyle.new().spark[0] != style.spark[0], "and changes a ramp, only for itself")


## They fall and lie on the ground, not in it.
func _pieces() -> void:
	var map := ActMap.make(FxStage.room())
	root.add_child(map)
	var h := FxHit.new()
	h._dice.seed = 7                   # always the same throw, so that a red can be played again
	h.break_off(map.spawn("P") - Vector2(0, 2), Vector2.UP, 40, FxStyle.new().debris.stone, 30.0)
	var under := h.pieces.filter(func(p: Dictionary) -> bool: return p.at.y > map.spawn("P").y).size()
	check(under == 0, "stones of a landing do not begin in the ground: %d" % under)
	h.pieces = []
	h.break_off(map.spawn("P") - Vector2(0, 40), Vector2(1, -0.2), FxHit.PIECES[4], FxStyle.new().debris.wood)
	var deep := 0.0
	var hops := 0
	for i in FxHit.LIE * 2:
		h.step()
		for p in h.pieces:
			deep = maxf(deep, p.at.y - map.spawn("P").y)
			hops = maxi(hops, p.hops)
		if i == FxHit.LIE - 2:
			check(h.pieces.size() == FxHit.PIECES[4], "they all lie a moment")
	check(hops >= 3, "they hop on the ground: %d times" % hops)
	check(h.pieces.is_empty() and deep <= 0.0, "never under the ground (%.1f px), and then they are gone" % deep)
	h.free()
	map.free()


func _open(move: String) -> void:
	stage = FxStage.new()
	stage.look_for(move)
	root.add_child(stage)
	await frames(10)


func _blow(move: String, weight: int) -> void:
	await _open(move)
	var foe := stage.foes[0]
	stage.hero.look_play(move)
	var white := 0
	var frozen := 0
	var moved := 0
	var spark_ways: Array[Vector2] = []
	for i in 50:
		await physics_frame
		await process_frame
		var held := not ActStep.running()
		white += int(foe.material is ShaderMaterial)
		if held:
			frozen += int(not stage.feel.contact.stars.is_empty())
			spark_ways.append(stage.feel.contact.sparks[0].at if not stage.feel.contact.sparks.is_empty() else Vector2.ZERO)
		moved += int(held and not foe.material is ShaderMaterial)
	check(white == FxWhite.STEPS[weight], "%s: the foe is white for %d steps, not longer" % [move, white])
	check(foe.material == null and stage.feel.white.now.is_empty(), "%s: then he has his own colours again" % move)
	check(frozen >= 3, "%s: the star is seen in %d steps of the freeze" % [move, frozen])
	check(spark_ways.size() > 2 and spark_ways[0] != spark_ways[1], "%s: and the sparks fly on while the time stands still" % move)
	check(ActJuice.current.sparks.filter(func(s: Dictionary) -> bool: return s.size > 2).is_empty(), "%s: the plain star of ActJuice is not there twice" % move)
	stage.free()


## Contacts that no event tells: a guard, a shot, a blow against the hero. ActJuice knows their place.
func _juice() -> void:
	await _open("slash_1")
	ActJuice.hit(Vector2(700, 50), 1, Vector2.RIGHT)
	await frames(2)
	check(stage.feel.contact.stars.size() == 1 and stage.feel.contact.stars[0].at == Vector2(700, 50), "a hit without an event is seen too")
	ActJuice.calm = true
	var usual := stage.feel.much("spark")
	ActJuice.calm = false
	check(usual < stage.feel.much("spark"), "less motion: fewer sparks")
	stage.free()
	var juice := ActJuice.new()
	root.add_child(juice)
	ActJuice.hit(Vector2.ZERO, 2)
	check(not juice.painter.is_valid() and juice.sparks.size() > 3, "without the kit ActJuice does it alone, as before")
	juice.free()


func _death() -> void:
	await _open("slash_1")
	stage.foes[0].hp = 1
	stage.hero.look_play("slash_1")
	await frames(16)
	check(stage.feel.contact.pieces.size() >= 12, "a beaten foe goes to pieces: %d" % stage.feel.contact.pieces.size())
	stage.free()

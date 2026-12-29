extends TestKit
## After-images: in a dash, and in a launcher or finisher that travels; not in a run, a light cut or on the spot. Behind all actors, apart from
## each other, away from the hero and from the contact, and soon gone.

var stage: FxStage


func run() -> void:
	await _sprites()
	check((await _most("run")) == 0, "a run leaves none")
	check((await _most("slash_1")) == 0, "a light cut leaves none")
	var dash := await _most("dash")
	check(dash >= 3 and dash <= 5, "a dash leaves a few: %d at a time" % dash)
	check((await _most("rise")) == 0 and (await _most("great")) == 0, "a launcher or finisher on the spot leaves none: nothing would be left of it but dirt around him")
	check((await _most("rise", 6)) > 0 and (await _most("great", 6)) > 0, "if it travels it does")
	await _contact()
	ActJuice.calm = true
	check((await _most("dash")) == 0, "none with less motion")
	ActJuice.calm = false
	FxFeel.off("ghost")
	check((await _most("dash")) == 0, "none when it is off")
	FxFeel.on("ghost")


## `goes`: px a step he travels besides, while the blow lasts, far from every foe.
func _most(move: String, goes: int = 0) -> int:
	stage = FxStage.new()
	stage.look_for(move if goes == 0 else "dash")
	root.add_child(stage)
	var calm := ActJuice.calm
	await frames(10)
	var g := stage.feel.ghosts
	stage.hero.look_play(move)
	var most := 0
	var near_ := INF
	var from_him := INF
	for i in 50:
		await physics_frame
		if stage.hero.st == "attack" and ActStep.running():
			stage.hero.position.x += goes
		if g.list.size() > most:       # a new one
			from_him = minf(from_him, g.list[-1].at.distance_to(stage.hero.position))
		most = maxi(most, g.list.size())
		for k in range(1, g.list.size()):
			near_ = minf(near_, g.list[k].at.distance_to(g.list[k - 1].at))
	if most > 1:
		check(near_ >= stage.hero.size.y * FxGhosts.APART, "%s: never one upon the other: %.0f px" % [move, near_])
	if most > 0:
		check(from_him >= stage.hero.size.y * FxGhosts.APART, "%s: and none is seen before he has gone %.0f px" % [move, from_him])
		check(g.get_parent().get_parent() == stage.view.world and stage.view.world.get_children().all(func(n: Node) -> bool: return not n is ActBody or n.get_index() > g.get_parent().get_index()), "%s: behind all actors" % move)
		check(g.list.is_empty() and g.get_child_count() <= 1, "%s: and all are gone" % move)
	ActJuice.calm = calm
	stage.free()
	return most


## He dashes on, and a blow lands where after-images are: they are gone, and no new one comes near while it is seen. In the middle of the fight,
## through the event of the hero, as a game does it.
func _contact() -> void:
	for told: bool in [false, true]:
		stage = FxStage.new()
		stage.look_for("dash")
		root.add_child(stage)
		await frames(10)
		stage.hero.look_play("dash")
		await frames(8)
		var contact: Vector2 = stage.feel.ghosts.list[-1].at + Vector2(0, -0.4 * stage.hero.size.y)
		if told:
			stage.feel.heard("hit", {"move": "great", "weight": 2, "at": contact, "push": Vector2.RIGHT, "result": "hit"})
		var on_it := 0
		for i in 6:
			await physics_frame
			on_it += stage.feel.ghosts.list.filter(func(g: Dictionary) -> bool: return Rect2(g.at.x - 12, g.at.y - stage.hero.size.y, 24, stage.hero.size.y).has_point(contact)).size()
		check((on_it == 0) == told, "%s: %d after-images on the contact" % ["a blow has landed" if told else "no blow", on_it])
		stage.free()


## A body made of sprites gives its own pictures, turned as it is.
func _sprites() -> void:
	var who := ActBody.new()
	who.size = Vector2i(20, 40)
	var look := Node2D.new()
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(Image.create_empty(64, 32, false, Image.FORMAT_RGBA8))
	sprite.region_enabled = true
	sprite.region_rect = Rect2(16, 0, 16, 32)
	sprite.centered = false
	sprite.offset = Vector2(-4, -32)
	sprite.flip_h = true
	look.add_child(sprite)
	who.add_child(look)
	root.add_child(who)
	who.position = Vector2(100, 200)
	var g := FxGhosts.new()
	root.add_child(g)
	g.leave(look, who, FxStyle.new().ghost)
	who.position.x += 1
	g.step(who.position)
	check(g.list.is_empty(), "none, until he has moved on")
	who.position.x += 20
	g.step(who.position)
	check(g.list.size() == 1, "then the one he has left")
	g.leave(look, who, FxStyle.new().ghost)
	for i in FxGhosts.WAITS + 1:
		g.step(who.position)
	who.position.x += 40
	g.step(who.position)
	check(g.list.size() == 1, "he stood too long: none")
	g.list[0].left = FxGhosts.LIFE
	var p: Dictionary = g.list[0].pictures[0]
	check(p.from == Rect2(16, 0, 16, 32) and p.to == Rect2(-4, -32, 16, 32) and p.place.origin == Vector2(100, 200) and p.flip.x < 0.0, "the picture of a sheet, where it was and as it was turned")
	var tones := []
	for i in FxGhosts.LIFE - 1:
		g.step(who.position)
		if not g._tone(g.list[0]) in tones:
			tones.append(g._tone(g.list[0]))
	check(tones.size() == 3, "it goes in three hard steps")
	await frames(1)
	g.free()
	who.free()

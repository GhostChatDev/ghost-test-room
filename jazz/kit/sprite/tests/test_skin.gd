extends TestKit
## SprSkin: an actor dressed in a sheet shows the picture of his state, turned as he is, and knows where its hand is in the world.


class Actor extends Node2D:            # as little as SprSkin asks for
	var skin: Node
	var now := {"clip": "idle", "phase": "loop", "t": 0.0, "facing": 1}

	func set_skin(node: Node) -> void:
		skin = node
		add_child(node)

	func state() -> Dictionary:
		return now


func run() -> void:
	# Two pictures of 6 x 4 px; one white pixel is the hand.
	var image := Image.create_empty(12, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	image.set_pixel(5, 1, Color.WHITE)
	image.set_pixel(6 + 4, 0, Color.WHITE)
	var json := {"height_px": 4, "begins": true, "clips": {"idle": {"loop": [[0, 0, 6, 4, 2, 4]]}, "cut": {"active": [[6, 0, 6, 4, 1, 4]]}}, "strides": {"run": 40.0}, "steps": {"idle": {"loop": 96}},
		"over": {"idle": {"loop": [[4, 0, 2, 2, -2, 4]]}, "cut": {"active": [[10, 0, 2, 2, -3, 4]]}},
		"points": {"idle": {"loop": [{"hand": [3.5, -2.5]}]}, "cut": {"active": [{"hand": [3.5, -3.5]}]}}}
	SprBake.save({"image": image, "json": json}, "user://skin_test")
	var art := SprSheet.open("user://skin_test")
	var actor := Actor.new()
	root.add_child(actor)
	actor.position = Vector2(100, 60)
	var skin := SprSkin.wear(actor, art)
	check(skin.body.region_rect == Rect2(0, 0, 6, 4) and skin.over.visible and skin.look_over() == skin.over and skin.look_body() == skin.body, "one line, and he wears it: body, and the near arm before it")
	check(skin.has_clip("cut") and not skin.has_clip("jump") and skin.strides.run == 40.0 and int(skin.steps.idle.loop) == 96, "it says what the sheet has: clips, stride, steps")
	for clip: Array in [["idle", "loop"], ["cut", "active"]]:
		for facing: int in [1, -1]:
			actor.now = {"clip": clip[0], "phase": clip[1], "t": 0.0, "facing": facing}
			skin.show_state(actor.state())
			for sprite: Sprite2D in [skin.body, skin.over]:
				var hand := _white(image, sprite)
				check(hand.distance_to(skin.look_points().hand) < 0.01, "%s, facing %d: the hand is where it is drawn: %s" % [clip[0], facing, hand])
	check(skin.look_points().feet == Vector2(100, 60), "his feet are his place")
	check(art.missing.is_empty(), "nothing was missing so far")
	for i in 3:
		actor.now = {"clip": "wave", "phase": "loop", "t": 0.0, "facing": 1}
		skin.show_state(actor.state())
	check(skin.body.region_rect == Rect2(0, 0, 6, 4) and art.missing == ["wave"], "a clip that is not there shows the first of the sheet, and is named once: %s" % [art.missing])
	check(art.clips.keys() == ["idle", "cut"], "the clips are saved in the order they were baked in")
	var plain := SprSkin.wear(Actor.new(), SprSheet.open("res://kit/sprite/tests/runner"))
	check(plain.look_over() == null and not plain.over.visible and plain.look_points().keys() == ["feet"], "an old sheet has no second picture and knows only the feet")
	plain.get_parent().free()
	actor.free()


## The middle of the white pixel of the picture this sprite shows, where it is drawn in the world.
func _white(image: Image, sprite: Sprite2D) -> Vector2:
	var r := sprite.region_rect
	for y in int(r.size.y):
		for x in int(r.size.x):
			if image.get_pixel(int(r.position.x) + x, int(r.position.y) + y) == Color.WHITE:
				return sprite.global_position + sprite.offset + Vector2((r.size.x - 1 - x if sprite.flip_h else float(x)) + 0.5, y + 0.5)
	return Vector2.INF

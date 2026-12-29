extends TestKit
## What a drawn sheet says more than a baked one: from when a picture is shown, where its hand and tip are, and the second picture for before live cloth.


func run() -> void:
	var image := Image.create_empty(12, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	var frames := [[0, 0, 4, 4, 1, 3], [4, 0, 4, 4, 1, 3], [8, 0, 4, 4, 2, 3]]
	var json := {"height_px": 4, "clips": {"cut": {"startup": frames}}, "times": {"cut": {"startup": [0.0, 0.5, 0.6]}}, "steps": {"cut": {"startup": 10}}, "strides": {"run": 40.0},
		"over": {"cut": {"startup": [[8, 1, 2, 2, 0, 1], [8, 2, 2, 2, 0, 1], [9, 1, 2, 2, 0, 1]]}},
		"points": {"cut": {"startup": [{"hand": [1, -2]}, {"hand": [2, -2]}, {"hand": [3, -2.5]}]}}}
	var middle := _open(image, json)
	check(middle.which("cut", "startup", 0.3, 3) == 1, "without a word a place is the middle of its picture")
	json.begins = true
	var art := _open(image, json)
	check([0.0, 0.45, 0.5, 0.55, 0.6, 1.0].map(func(t: float) -> int: return art.which("cut", "startup", t, 3)) == [0, 0, 1, 1, 2, 2], "with \"begins\" it is the moment from which on it is shown")
	check(art.points("cut", "startup", 0.7) == {"hand": Vector2(3, -2.5)}, "the places of the picture that is shown")
	check(int(art.steps.cut.startup) == 10 and float(art.strides.run) == 40.0, "the steps and the stride it was made for")
	var front := Sprite2D.new()
	check(art.show_over(front, "cut", "startup", 0.5) and front.visible and front.region_rect == Rect2(8, 2, 2, 2) and front.offset == Vector2(0, -1), "the second picture of the same moment")
	check(art.show_over(front, "cut", "startup", 0.5, true) and front.flip_h and front.offset == Vector2(-2, -1), "looking left it is turned about the feet")
	var old := SprSheet.open("res://kit/sprite/tests/runner")
	check(not old.show_over(front, "idle", "loop", 0.0) and not front.visible and old.points("idle", "loop", 0.0).is_empty(), "an older sheet has neither: the sprite hides, the places are empty")
	front.free()


func _open(image: Image, json: Dictionary) -> SprSheet:
	var file := "user://sheet_drawn_%d" % int(json.get("begins", false))         # an open sheet is kept under its name
	SprBake.save({"image": image, "json": json}, file)
	return SprSheet.open(file)

extends TestKit
## Baking: a sheet that SprSheet opens, with a picture for every step that needs one, the places of hand and blade in it, and a second picture
## for what lies before live cloth.


func run() -> void:
	var body := DrwBody.open("res://kit/draw/bodies/drw_winder.gd")
	var start := Time.get_ticks_msec()
	var made := DrwBake.bake(body, {"clips": ["idle", "sword_1"]})
	var file := "user://draw_test"
	check(SprBake.save(made, file) == OK, "saved")
	print("baked in %.1f s" % ((Time.get_ticks_msec() - start) / 1000.0))
	var art := SprSheet.open(file)
	check(art.problems.is_empty() and art.has("idle", "loop") and art.has("sword_1", "startup") and art.has("sword_1", "active") and art.has("sword_1", "recovery"), "it opens with its clips and phases %s" % [art.problems])
	check(art.count("idle", "loop") == 12 and art.steps.sword_1 == {"startup": 3.0, "active": 4.0, "recovery": 12.0}, "as many pictures and steps as the move says")
	_equal(art)
	_times(body, art)
	_points(art, made.image)
	var ramp := {}
	for colours: PackedInt32Array in body.ramps.values():
		for c in colours:
			ramp[Color8(c & 255, c >> 8 & 255, c >> 16 & 255).to_html(false)] = true
	check(art.palette.size() < 40 and Array(art.palette).filter(func(c: Color) -> bool: return not ramp.has(c.to_html(false))).size() <= 2, "only the colours of its ramps, the outline and the eye")
	var wide := DrwBake.bake(body, {"clips": ["idle", "sword_1"], "wide": 2048})
	check(wide.image.get_width() > 1024 and wide.image.get_width() <= 2048 and wide.image.get_height() < made.image.get_height(), "a wide sheet is lower: %s, the usual one %s" % [wide.image.get_size(), made.image.get_size()])
	_live(body)
	_stride(body)
	_paper(body)
	var one := DrwBake.open("res://kit/draw/bodies/drw_winder.gd", {"clips": ["crouch"]})
	start = Time.get_ticks_msec()
	check(one.problems.is_empty() and DrwBake.open("res://kit/draw/bodies/drw_winder.gd", {"clips": ["crouch"]}) == one and Time.get_ticks_msec() - start < 100, "baked at the first start, only opened later")
	var other := DrwBody.open("res://kit/draw/bodies/drw_winder.gd")
	var name := DrwBake.key(other, {})
	other.data = other.data.duplicate(true)
	other.data.bones.thigh = 30.0
	check(DrwBake.key(other, {}) != name and DrwBake.key(DrwBody.open("res://kit/draw/bodies/drw_winder.gd"), {}) == name, "another body is baked anew, even in an exported game that has no source text")


## Outside of a hold two neighbours are never the same picture, or a step is wasted.
func _equal(art: SprSheet) -> void:
	var same := 0
	for clip: String in art.clips:
		for phase: String in art.clips[clip]:
			var frames: Array = art.clips[clip][phase]
			for i in range(1, frames.size()):
				same += int(frames[i] == frames[i - 1])
	check(same == 0, "no picture twice in a row")


## In every step of the rules the picture is shown that was made for it, or the one of the held steps before it.
func _times(body: DrwBody, art: SprSheet) -> void:
	var take := DrwTake.of(body, DrwMoves.move("sword_1"))
	var spans := take.spans()
	var wrong: Array[int] = []
	for step in take.move.length:
		var at := take.move.place(step)
		var shown := art.which(at[0], at[0], 0.0, 1)
		shown = art.which("sword_1", at[0], at[1], art.count("sword_1", at[0]))
		var mine := Array(take.shown).filter(func(i: int) -> bool: return i >= spans[at[0]][0] and i <= step)
		if shown != mine.size() - 1:
			wrong.append(step)
	check(wrong.is_empty(), "every step of the blow shows its own picture %s" % [wrong])


## The stride in the sheet is the way its standing foot goes back: written too long or too short, the feet slide in the game.
func _stride(body: DrwBody) -> void:
	var made := DrwBake.bake(body, {"clips": ["run"], "paint": false})
	SprBake.save(made, "user://draw_test_run")
	var art := SprSheet.open("user://draw_test_run")
	var ways: Array[float] = []
	for foot: String in ["foot_l", "foot_r"]:
		for i in range(1, art.count("run", "loop")):
			var a: float = art.times.run.loop[i - 1]
			var b: float = art.times.run.loop[i]
			var from: Vector2 = art.points("run", "loop", a).get(foot)
			var to: Vector2 = art.points("run", "loop", b).get(foot)
			if from.y > -0.05 and to.y > -0.05 and i > 1:                # the first picture is shown half a step longer
				ways.append((from.x - to.x) / (b - a))
	check(ways.size() >= 8 and ways.all(func(w: float) -> bool: return absf(w - float(art.strides.run)) < 4.0), "a standing foot goes %.1f to %.1f px in a round, the sheet says %.1f" % [ways.min(), ways.max(), art.strides.run])


## Everything fits on its paper, in every move of every body: painted are the pictures that reach farthest. And what does not fit is told.
func _paper(winder: DrwBody) -> void:
	var porter := DrwBody.open("res://kit/draw/bodies/drw_porter.gd")
	for body: DrwBody in [winder, DrwBody.open("res://kit/draw/bodies/drw_smith.gd"), porter]:
		var moves: Dictionary = body.data.get("moves", DrwMoves.ALL)
		var most := {Vector2.UP: [0.0], Vector2.DOWN: [0.0], Vector2.LEFT: [0.0], Vector2.RIGHT: [0.0]}
		for clip: String in moves:
			for s: Dictionary in DrwTake.of(body, DrwMove.make(moves[clip], body.data.get("poses", DrwMoves.POSES), moves)).stances:
				for p: Vector2 in body.points(s).values() + s.cloth.values().map(func(line: PackedVector2Array) -> Vector2: return line[-1]):
					for way: Vector2 in most:
						if p.dot(way) > most[way][0]:
							most[way] = [p.dot(way), clip, s]
		var k := body.tall() / 72.0
		var paper := Vector2i((Vector2(DrwBake.SIDE * 2, DrwBake.HEIGHT) * k).round())
		var feet := (Vector2(DrwBake.SIDE, DrwBake.HEIGHT - DrwBake.BELOW) * k).round()
		var near: Array[String] = []
		for way: Vector2 in most:
			if not Rect2i(Vector2i.ZERO, paper).grow(-2).encloses(body.paint(most[way][2], paper, feet).image().get_used_rect()):
				near.append("%s %s" % [most[way][1], way])
		check(near.is_empty(), "the pictures that reach farthest up, down, back and ahead fit on the paper: %s %s" % [most.values().map(func(m: Array) -> String: return "%s %.0f px" % [m[1], m[0]]), near])
	var made := DrwBake.bake(porter, {"clips": ["launched"]})
	check(made.cut_off.is_empty(), "a body that flies apart still fits on its paper %s" % [made.cut_off])
	var high := {"high": {"phases": {"loop": 1}, "keys": [[0.0, {"hip": [0, -4.2], "foot_n": [0, -3.4, 0], "foot_f": [0.1, -3.4, 0], "air": 1}]]}, "low": {"phases": {"loop": 1}, "keys": [[0.0, {"hip": [0, -0.97]}]]}}
	check(DrwBake.bake(winder, {"moves": high, "poses": {}}).cut_off == ["high loop"], "a picture that is cut off is named, and only that")


## The tip of the blade lies on something painted, the feet are where they stand.
func _points(art: SprSheet, image: Image) -> void:
	var p := art.points("sword_1", "active", 0.0)
	check(p.has_all(["neck", "hip", "head", "foot_l", "foot_r", "base", "hand", "tip"]), "all places are named: %s" % [p.keys()])
	check(p.tip.x > p.base.x + 40.0 and p.base.distance_to(p.hand) < 6.0 and p.head.y < p.neck.y and p.neck.y < p.hip.y and absf(p.foot_r.y) < 0.6, "and lie where they should: %s" % p)
	var frame := art.numbers("sword_1", "active", 0.0)
	var at: Vector2 = p.tip + Vector2(frame[4] + frame[0] - 2, frame[5] + frame[1])
	check(image.get_pixelv(Vector2i(at.floor())).a == 1.0, "the tip is painted there")
	check(SprSheet.open("res://kit/sprite/tests/runner").points("idle", "loop", 0.0).is_empty(), "an older sheet knows no places")
	var way := art.blade("sword_1", 0.0)
	check(way[0].distance_to(p.tip) < 1.0 and way[1].distance_to(p.hand) < 1.0, "the way of the blade goes through the contact")


func _live(body: DrwBody) -> void:
	var made := DrwBake.bake(body, {"clips": ["sword_1"], "live": true})
	SprBake.save(made, "user://draw_test_live")
	var art := SprSheet.open("user://draw_test_live")
	var under := Sprite2D.new()
	var front := Sprite2D.new()
	art.show_on(under, "sword_1", "active", 0.0, true)
	check(art.show_over(front, "sword_1", "active", 0.0, true) and front.visible and front.region_rect != under.region_rect and front.flip_h, "a second picture for what lies before live cloth")
	# Laid over the body the second picture changes nothing but its own outline.
	art.show_on(under, "sword_1", "active", 0.0)
	art.show_over(front, "sword_1", "active", 0.0)
	var changed := 0
	var there := 0
	for y in int(front.region_rect.size.y):
		for x in int(front.region_rect.size.x):
			var c: Color = made.image.get_pixel(int(front.region_rect.position.x) + x, int(front.region_rect.position.y) + y)
			if c.a > 0.0 and c != Color(body.data.get("line", "#170b20")):
				there += 1
				var q := Vector2(x, y) + front.offset - under.offset + under.region_rect.position
				changed += int(made.image.get_pixelv(Vector2i(q)) != c)
	check(there > 200 and changed < there * 0.02, "and it lies exactly on it: %d of %d pixels differ" % [changed, there])
	check(not SprSheet.open("res://kit/sprite/tests/runner").show_over(front, "idle", "loop", 0.0) and not front.visible, "an older sheet has none: the sprite hides")
	# The cloth itself is not in it, or it would hang there twice.
	var s := DrwTake.of(body, DrwMoves.move("sword_1")).stances[3]
	var paper := Vector2i(DrwBake.SIDE * 2, DrwBake.HEIGHT)
	var feet := Vector2(DrwBake.SIDE, DrwBake.HEIGHT - DrwBake.BELOW)
	var full := body.paint(s, paper, feet).image()
	var frame := art.numbers("sword_1", "active", 0.0)
	var bare := Image.create_empty(paper.x, paper.y, false, Image.FORMAT_RGBA8)
	bare.blit_rect(made.image, Rect2i(frame[0], frame[1], frame[2], frame[3]), Vector2i(feet) - Vector2i(frame[4], frame[5]))
	for name: String in ["tail", "coat_f"]:
		var line: PackedVector2Array = s.cloth[name].slice(2)
		check(Array(line).all(func(p: Vector2) -> bool: return full.get_pixelv(Vector2i(p + feet)).a == 1.0), "with cloth the %s is painted along its line" % name)
		check(Array(line).any(func(p: Vector2) -> bool: return bare.get_pixelv(Vector2i(p + feet)).a == 0.0) and (name != "tail" or bare.get_pixelv(Vector2i(line[-1] + feet)).a == 0.0), "without it the %s is not there" % name)
	check(made.json.points.sword_1.active[0].has("tail") and made.json.points.sword_1.active[0].has("coat_n"), "it says where the cloth hangs")
	under.free()
	front.free()

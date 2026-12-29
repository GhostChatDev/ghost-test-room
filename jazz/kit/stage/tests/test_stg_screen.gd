extends TestKit
## The same room on a real screen: the shader must show, pixel for pixel, what StgView works out, and water, dust and an actor in the light must be seen.
## It starts itself again in a program that draws (needs xvfb-run); a machine without it checks nothing here and says so.

const PLACE: GDScript = preload("stg_place.gd")

var small: SubViewport
var room: StgRoom


func run() -> void:
	if DisplayServer.get_name() != "headless":
		await _seen()
		return
	if OS.execute("sh", ["-c", "command -v xvfb-run"]) != 0:
		print("NOT CHECKED: no xvfb-run here, so shader and rules were not compared")
		check(OS.get_environment("GITHUB_ACTIONS") == "", "the build machine must have xvfb-run, or nobody compares them")
		return
	var said := []
	OS.execute("xvfb-run", ["-a", OS.get_executable_path(), "--path", ProjectSettings.globalize_path("res://"), "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--resolution", "200x120", "-s", get_script().resource_path], said, true)
	print(said[0])
	check("RESULT: PASS" in said[0] and not "ERROR" in said[0] and not "FAIL:" in said[0], "the program that draws found all well")


func _seen() -> void:
	small = SubViewport.new()
	small.size = Vector2i(200, 120)
	small.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	small.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(small)
	room = StgRoom.make(PLACE.place())
	small.add_child(room)
	for l in room.layers:
		if not l.has("texture") and l.has("node"):
			l.node.visible = false
	for how: Array in [[0.0, 1.0, 0], [0.8, 1.0, 37], [-0.5, 0.6, 210], [0.3, 1.7, 90]]:
		room.light.swing = how[0]
		room.light.power = how[1]
		room.at_camera(Rect2(how[2], 0, 200, 120))
		small.canvas_transform = Transform2D(0.0, Vector2(-how[2], 0))
		var shown := await _shot()
		var worked := StgView.picture(room)
		var other := 0
		for y in 120:
			for x in 200:
				other += 1 if shown.get_pixel(x, y).to_rgba32() != worked.get_pixel(x, y).to_rgba32() else 0
		check(other <= 24, "swing %.1f, power %.1f, camera %d: shader and rules differ in %d of 24000 px" % [how[0], how[1], how[2], other])
	await _pan()
	await _things()


## The camera goes on by one px, and a wall with its light goes by one px and changes nowhere.
func _pan() -> void:
	room.light.swing = 0.2
	room.light.power = 1.0
	for l in room.layers:
		if l.has("node"):
			l.node.visible = l.name == "wall"
	var last: Image = null
	var other := 0
	for x in range(40, 46):
		room.at_camera(Rect2(x, 0, 200, 120))
		small.canvas_transform = Transform2D(0.0, Vector2(-x, 0))
		var now := await _shot()
		if last != null:
			other += _other(last.get_region(Rect2i(1, 0, 199, 120)), now.get_region(Rect2i(0, 0, 199, 120)))
		last = now
	check(other == 0, "a slow pan moves the lit wall and lets nothing crawl on it: %d px" % other)
	for l in room.layers:
		if l.has("texture"):
			l.node.visible = true


## Water, dust, the answer to a blow, and an actor.
func _things() -> void:
	room.light.swing = 0.0
	room.light.power = 1.0
	room.at_camera(Rect2(0, 0, 200, 120))
	small.canvas_transform = Transform2D()
	var bare := await _shot()
	for name_: String in ["lake", "dust", "lamps"]:
		var node: Node2D = room.layers.filter(func(l: Dictionary) -> bool: return l.name == name_)[0].node
		node.visible = true
		var with := await _shot()
		check(_other(bare, with) > 3, "%s is seen: %d px" % [name_, _other(bare, with)])
		var strangers := 0
		for y in 120:
			for x in 200:
				strangers += 1 if not room.ramps.any(func(r: PackedColorArray) -> bool: return r.has(Color(with.get_pixel(x, y).to_html(false)))) else 0
		check(strangers == 0, "%s: no colour outside of the ramps, %d px" % [name_, strangers])
		node.visible = false
	room.answer(Vector2(40, 60), 1.0)
	await frames(6)
	check(_other(bare, await _shot()) > 200, "the answer to a blow is seen on the stones: %d px" % _other(bare, await _shot()))
	await frames(20)
	check(_other(bare, await _shot()) == 0, "and leaves no trace")
	await _ring()
	var im := Image.create_empty(20, 40, false, Image.FORMAT_RGBA8)
	im.fill_rect(Rect2i(4, 4, 12, 32), Color("#808080"))
	var actor := Sprite2D.new()
	actor.texture = ImageTexture.create_from_image(im)
	actor.position = Vector2(75, 40)
	small.add_child(actor)
	room.light_on(actor)
	var near_ := await _shot()
	check(near_.get_pixel(80, 36).r > near_.get_pixel(70, 36).r, "an actor's edge shines on the side of the light: %s, %s" % [near_.get_pixel(80, 36), near_.get_pixel(70, 36)])
	room.light.swing = -0.8
	room.at_camera(Rect2(0, 0, 200, 120))
	near_ = await _shot()
	check(near_.get_pixel(69, 36).r > near_.get_pixel(80, 36).r, "and on the other one when the light has gone over")


## A light step sends a ring over the water, and nothing else. The clock of the water stands still here, so that only the ring can be the difference.
func _ring() -> void:
	var lake: Node2D = room.layers.filter(func(l: Dictionary) -> bool: return l.name == "lake")[0].node
	lake.visible = true
	room.set_physics_process(false)
	var m: ShaderMaterial = lake.material
	var none: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	room._drops = none.duplicate()             # the blow before is over
	room.answer(Vector2(100, 100), 0.4)
	var began := room._drops[2].y
	var shots: Array[Image] = []
	for steps: int in [8, 24, 8, 24]:          # with what answer() told the water, then without
		if shots.size() == 2:
			m.set_shader_parameter("drops", none)
		m.set_shader_parameter("clock", began + steps)
		shots.append(await _shot())
	var out: Array[int] = []
	for i in 2:
		var from := 100
		for x in 100:
			for y in range(100, 110):
				from = mini(from, x) if shots[i].get_pixel(x, y) != shots[i + 2].get_pixel(x, y) else from
		out.append(100 - from)
		check(_other(shots[i].get_region(Rect2i(0, 0, 200, 100)), shots[i + 2].get_region(Rect2i(0, 0, 200, 100))) == 0, "a light step changes nothing but the water")
	check(out[0] > 5 and out[1] > out[0] + 10, "a ring runs over the water: %d px out, then %d" % out)
	room.set_physics_process(true)
	lake.visible = false


func _shot() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return small.get_texture().get_image()


func _other(a: Image, b: Image) -> int:
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			n += 1 if a.get_pixel(x, y) != b.get_pixel(x, y) else 0
	return n

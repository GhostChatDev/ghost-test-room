extends SceneTree
## Films a room as the game shows it: light, water, dust and hanging things together. Needs a screen (xvfb-run is enough):
##   xvfb-run -a godot --fixed-fps 60 --rendering-driver opengl3 --audio-driver Dummy -s kit/stage/tools/film.gd -- room=res://art/hall out=/tmp/hall x=760 swing=0.5
##   ... x=600:700 swing=-1:1 power=1 steps=120 every=20 big=2 columns=3      from:to over all steps, y= too; every so many steps a picture, all on one sheet out.png
##   ... blow=900,150,1.0,30                                                    room.answer() at that place, strength, step
## place=<script with place()> paints it now instead of room=. frames=1 also writes each picture as out_000.png. It prints how long a step takes.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if not o.has("out") or not (o.has("room") or o.has("place")):
		printerr("FILM: room=<baked, without ending> or place=<script>, and out=<path without ending>")
		quit(1)
		return
	var start := Time.get_ticks_usec()
	var room: StgRoom = StgRoom.open(o.room) if o.has("room") else StgRoom.make(load(o.place).place())
	print("FILM: open in %.0f ms %s" % [(Time.get_ticks_usec() - start) / 1000.0, room.problems])
	var size := room.view.size
	var small := SubViewport.new()
	small.size = size
	small.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	small.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	small.snap_2d_transforms_to_pixel = true
	root.add_child(small)
	small.add_child(room)
	var camera := Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	small.add_child(camera)
	var steps := int(o.get("steps", "1"))
	var every := int(o.get("every", "1"))
	var blow: PackedFloat64Array = o.get("blow", "").split_floats(",", false)
	var shots: Array[Image] = []
	await physics_frame
	for i in steps:
		var k := float(i) / maxi(steps - 1, 1)
		camera.position = Vector2(_at(o.get("x", "0"), k), _at(o.get("y", "0"), k)).round()
		camera.force_update_scroll()
		if o.has("swing"):
			room.light.swing = _at(o.swing, k)
		room.light.power = _at(o.get("power", "1"), k)
		if o.has("push") and i == 0:
			room.light.push(float(o.push))
		if blow.size() == 4 and i == int(blow[3]):
			room.answer(Vector2(blow[0], blow[1]), blow[2])
		await physics_frame
		if i % every == 0:
			await process_frame
			await RenderingServer.frame_post_draw
			shots.append(small.get_texture().get_image())
			if o.has("frames"):
				shots[-1].save_png("%s_%03d.png" % [o.out, shots.size() - 1])
	var columns := int(o.get("columns", "3" if shots.size() > 1 else "1"))
	var sheet := Image.create_empty(size.x * mini(columns, shots.size()), size.y * ceili(float(shots.size()) / columns), false, Image.FORMAT_RGBA8)
	for i in shots.size():
		shots[i].convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % columns, i / columns) * size)
	var big := int(o.get("big", "1"))
	sheet.resize(sheet.get_width() * big, sheet.get_height() * big, Image.INTERPOLATE_NEAREST)
	sheet.save_png(o.out + ".png")
	print("FILM: %s.png, %d pictures" % [o.out, shots.size()])
	quit()


func _at(text: String, k: float) -> float:
	return lerpf(float(text.get_slice(":", 0)), float(text.get_slice(":", text.count(":"))), k)

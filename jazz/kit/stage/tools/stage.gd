extends SceneTree
## Paints a place and bakes it for StgRoom.open. Needs no screen. From the project folder:
##   godot --headless -s kit/stage/tools/stage.gd -- place=res://game/hall.gd out=res://art/hall
##   godot --headless -s kit/stage/tools/stage.gd -- place=res://game/hall.gd look=hall.png x=760 swing=0.5 power=1 big=3        only a picture
## look: a few seconds, painted layers in their light, seen from x (and y). film.gd beside this file shows all of it, moving, with a screen.
## Then once: godot --headless --import


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var script: Variant = load(o.place) if ResourceLoader.exists(o.get("place", "")) else null
	if script == null or not (o.has("out") or o.has("look")):
		printerr("STAGE: place=<a script with static func place()> and out=<path without ending> or look=<picture>")
		quit(1)
		return
	var start := Time.get_ticks_msec()
	var made := StgBake.bake(script.place())
	for p: String in made.problems:
		printerr("STAGE: ERROR: " + p)
	if o.has("out"):
		var bytes := 0
		for file in StgBake.save(made, o.out):
			bytes += FileAccess.get_file_as_bytes(file).size()
		print("STAGE: %s.json, %d pictures, %d KB (%.1f s)" % [o.out, made.images.size(), bytes / 1024, (Time.get_ticks_msec() - start) / 1000.0])
	if o.has("look"):
		var room := StgRoom.new()
		room._build(made.json, func(name_: String) -> Texture2D: return ImageTexture.create_from_image(made.images[name_]))
		room.light.swing = float(o.get("swing", "0"))
		room.light.power = float(o.get("power", "1"))
		room.at_camera(Rect2(Vector2(float(o.get("x", "0")), float(o.get("y", "0"))), room.view.size))
		var im := StgView.picture(room)
		var big := int(o.get("big", "1"))
		im.resize(im.get_width() * big, im.get_height() * big, Image.INTERPOLATE_NEAREST)
		im.save_png(o.look)
		print("STAGE: %s (%.1f s)" % [o.look, (Time.get_ticks_msec() - start) / 1000.0])
		room.free()
	quit(1 if not made.problems.is_empty() else 0)

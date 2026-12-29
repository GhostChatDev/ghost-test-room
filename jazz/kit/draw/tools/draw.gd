extends SceneTree
## Bakes a drawn body into a sheet, or shows it. Needs no screen. From the project folder:
##   godot --headless -s kit/draw/tools/draw.gd -- body=drw_winder out=art/hero                 all moves of the library -> art/hero.png and .json
##   godot --headless -s kit/draw/tools/draw.gd -- body=game/hero_body.gd out=art/hero clips=idle,run,sword_1 live=1
##   godot --headless -s kit/draw/tools/draw.gd -- body=drw_winder look=look.png clips=sword_1      every step 3 times as big, below it the black shape
## body: a name in kit/draw/bodies or a file. live=1: without cloth, with "over" (see DrwBake). wide=2048: a wider sheet, for very many moves. from=4 to=16: steps for look.


func _init() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var path: String = o.get("body", "")
	path = path if path.ends_with(".gd") else "res://kit/draw/bodies/%s.gd" % path
	if not ResourceLoader.exists(path) or not (o.has("out") or o.has("look")):
		printerr("DRAW: body=<%s, or a file> and out=<sheet> or look=<picture>" % ", ".join(names()))
		quit(1)
		return
	var body := DrwBody.open(path)
	var start := Time.get_ticks_msec()
	for problem in body.problems():
		printerr("DRAW: ERROR in %s: %s" % [path, problem])
	if not body.problems().is_empty():
		quit(1)
		return
	var library := body.moves()
	var clips := PackedStringArray(o.get("clips", ",".join(library.keys())).split(",", false))
	for clip in clips:
		if not library.has(clip):
			printerr("DRAW: no move '%s', only: %s" % [clip, ", ".join(library.keys())])
			quit(1)
			return
	if o.has("look"):
		_look(body, clips, o).save_png(o.look)
		print("DRAW: %s (%.1f s)" % [o.look, (Time.get_ticks_msec() - start) / 1000.0])
	if o.has("out"):
		var made := DrwBake.bake(body, {"clips": clips, "live": o.get("live", "0") == "1", "wide": int(o.get("wide", "1024"))})
		var error := SprBake.save(made, o.out)
		var n := 0
		for clip: String in made.json.clips:
			for phase: String in made.json.clips[clip]:
				n += made.json.clips[clip][phase].size()
		print("DRAW: %s.png %s, %d pictures of %d moves (%.1f s)" % [o.out, made.image.get_size(), n, clips.size(), (Time.get_ticks_msec() - start) / 1000.0])
		if not made.cut_off.is_empty():
			printerr("DRAW: ERROR: does not fit on its paper (DrwBake.HEIGHT, SIDE): %s" % ", ".join(made.cut_off))
		quit(0 if error == OK and made.cut_off.is_empty() else 1)
		return
	quit()


static func names() -> Array:
	return Array(DirAccess.get_files_at("res://kit/draw/bodies")).filter(func(f: String) -> bool: return f.ends_with(".gd")).map(func(f: String) -> String: return f.get_basename())


## Steps side by side on a floor line, eight in a row; below each row the same as black shapes.
func _look(body: DrwBody, clips: PackedStringArray, o: Dictionary) -> Image:
	var k := body.tall() / 72.0
	var cell := Vector2i((Vector2(168, 128) * k).round())
	var feet := (Vector2(80, 118) * k).round()
	var stances: Array[Dictionary] = []
	for clip in clips:
		var take := DrwTake.of(body, body.move(clip))
		for step in take.shown:
			if step >= int(o.get("from", 0)) and step <= int(o.get("to", 9999)):
				stances.append(take.stances[step])
	var cells: Array[Image] = []
	cells.resize(stances.size())
	var work := func(i: int) -> void: cells[i] = body.paint(stances[i], cell, feet).image()
	# The first one alone: Godot 4.7 remembers at the first run of a sum with untyped numbers what they were, and crashes now and then when two threads do that at once.
	if stances.size() > 0:
		work.call(0)
	if stances.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: work.call(i + 1), stances.size() - 1, -1, true))
	var rows := ceili(stances.size() / 8.0)
	var board := Image.create_empty(cell.x * mini(stances.size(), 8), cell.y * rows * 2, false, Image.FORMAT_RGBA8)
	for i in stances.size():
		var at := Vector2i(i % 8, i / 8 * 2) * cell
		for part in 2:
			board.fill_rect(Rect2i(at, cell), Color("#1f3a5a") if part == 0 else Color("#d3e3b2"))
			board.fill_rect(Rect2i(at + Vector2i(2, int(feet.y)), Vector2i(cell.x - 4, 1)), Color("#5a9f94"))
			if part == 1:
				var black := Image.create_empty(cell.x, cell.y, false, Image.FORMAT_RGBA8)
				black.fill(Color("#0a0818"))
				board.blit_rect_mask(black, cells[i], Rect2i(Vector2i.ZERO, cell), at)
			else:
				board.blend_rect(cells[i], Rect2i(Vector2i.ZERO, cell), at)
			at.y += cell.y
	board.resize(board.get_width() * 3, board.get_height() * 3, Image.INTERPOLATE_NEAREST)
	return board

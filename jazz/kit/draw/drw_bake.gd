class_name DrwBake
extends RefCounted
## Bakes a drawn body and its moves into a sheet for SprSheet. Needs no screen. Once, when the game is built:
##   godot --headless -s kit/draw/tools/draw.gd -- body=drw_winder out=art/hero
## or when the game starts for the first time; later starts open the finished sheet:
##   var art := DrwBake.open("res://kit/draw/bodies/drw_winder.gd")
## Words of `how`: "clips": ["idle", "run"] (all of the library if left out), "live": true leaves the cloth out and adds "over", for cloth that
## moves in the game; "moves" and "poses": a library of your own in place of DrwMoves; "paint": false for the numbers alone, at once.
## "wide": px of the sheet, 1024 if left out; 2048 for a body with so many moves that it would be higher than 4096, which some phones cannot show.
## The JSON has clips, times, ways as every sheet, and "points", "steps", "strides", "over", "body": see SprSheet.

const HEIGHT: int = 214            # of the paper a picture is painted on, for a body of 72 px, and how far it goes to each side
const SIDE: int = 140
const BELOW: int = 46               # below the feet: a blade that points down in the air


## {"image", "json"} for SprBake.save, and "cut_off": the pictures that did not fit on their paper.
static func bake(body: DrwBody, how: Dictionary = {}) -> Dictionary:
	var moves: Dictionary = how.get("moves", body.moves())
	var poses: Dictionary = how.get("poses", body.poses())
	var k := maxf(body.tall() / 72.0, 0.5)
	var feet := (Vector2(SIDE, HEIGHT - BELOW) * k).round()
	var paper := Vector2i((Vector2(SIDE * 2, HEIGHT) * k).round())
	var jobs: Array[Array] = []                    # [stance, which]
	var json := {"height_px": roundi(body.tall()), "begins": true, "clips": {}, "times": {}, "ways": {}, "points": {}, "steps": {}, "strides": {}, "body": body.mark()}
	var layers := ["body", "over"] if how.get("live", false) else ["all"]
	if layers.size() > 1:
		json.over = {}
	var places: Array[Array] = []                  # [clip, phase] of each picture
	for clip: String in how.get("clips", moves.keys()):
		var move := DrwMove.make(moves[clip], poses, moves)
		var take := DrwTake.of(body, move, layers.size() == 1)
		json.steps[clip] = move.phases
		if move.stride > 0.0:
			json.strides[clip] = snappedf(move.stride * body.leg_px(), 0.01)
		var spans := take.spans()
		for phase: String in spans:
			var from: int = spans[phase][0]
			var when := []
			var marks := []
			for step in take.shown:
				if step < from or step >= from + int(spans[phase][1]):
					continue
				var before := move.place(step - 1) if step > from else [phase, -0.0]
				when.append(snappedf(lerpf(before[1], move.place(step)[1], 0.5) if step > from else 0.0, 0.0001))
				marks.append(_written(body.points(take.stances[step])))
				for layer: String in layers:
					jobs.append([take.stances[step], layer])
				places.append([clip, phase])
			(json.times.get_or_add(clip, {}) as Dictionary)[phase] = when
			(json.points.get_or_add(clip, {}) as Dictionary)[phase] = marks
		if move.contact >= 0.0:
			json.ways[clip] = _way(body, move)
	var cells: Array[Image] = []
	cells.resize(jobs.size())
	var painted: bool = how.get("paint", true)
	var work := func(i: int) -> void: cells[i] = body.paint(jobs[i][0], paper, feet, jobs[i][1]).image() if painted else Image.create_empty(paper.x, paper.y, false, Image.FORMAT_RGBA8)
	# The first one alone: Godot 4.7 remembers at the first run of a sum with untyped numbers what they were, and crashes now and then when two threads do that at once.
	if jobs.size() > 0:
		work.call(0)
	if jobs.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: work.call(i + 1), jobs.size() - 1, -1, true))
	json.merge(_pack(cells, feet, places, layers, how.get("wide", 1024)), true)
	var out := {"image": json.image, "cut_off": json.cut_off, "json": json}
	json.erase("image")
	json.erase("cut_off")
	return out


## The sheet of a body script: from user:// if this very body and these moves were baked before, else baked now: some seconds for a few clips,
## most of a minute for the whole library. For players bake with tools/draw.gd when you build and open the file with SprSheet.open.
static func open(path: String, how: Dictionary = {}) -> SprSheet:
	var body := DrwBody.open(path)
	var file := "user://drawn/%s_%s" % [path.get_file().get_basename(), key(body, how)]
	if not FileAccess.file_exists(file + ".json"):
		SprBake.save(bake(body, how), file)
	return SprSheet.open(file)


## Changes with the body, the moves, the engine and the painter. An exported game has no source text of these: there its version stands for them.
static func key(body: DrwBody, how: Dictionary) -> String:
	var all := str([body.mark(), how, Engine.get_version_info().string, ProjectSettings.get_setting("application/config/version", "")])
	for script: Script in [DrwMove, DrwBody, DrwTake, DrwCloth, DrwInk]:
		if FileAccess.file_exists(script.resource_path):
			all += FileAccess.get_file_as_string(script.resource_path)
	return all.md5_text().left(12)


## Cuts every picture to what is drawn, stores equal ones once and puts them on shelves.
static func _pack(cells: Array[Image], feet: Vector2, places: Array[Array], layers: Array, wide: int) -> Dictionary:
	var known := {}
	var unique: Array[Image] = []
	var cuts: Array[Array] = []
	var colours := {}
	for cell in cells:
		var used := cell.get_used_rect()
		if not used.has_area():
			used = Rect2i(Vector2i(feet), Vector2i.ONE)
		var cut := cell.get_region(used)
		var key := "%s %s" % [used.size, cut.get_data().hex_encode().md5_text()]
		if not known.has(key):
			known[key] = unique.size()
			unique.append(cut)
			for c in cut.get_data().to_int32_array():
				colours[c] = true
		cuts.append([known[key], int(feet.x) - used.position.x, int(feet.y) - used.position.y])
	var packed := SprBake.pack(unique, wide)
	var out := {"image": packed.image, "cut_off": [], "clips": {}, "palette": []}
	for i in cuts.size():
		var place: Array = places[i / layers.size()]
		var there := cells[i].get_used_rect()
		if there.has_area() and not Rect2i(Vector2i.ZERO, cells[i].get_size()).grow(-1).encloses(there):
			out.cut_off.append("%s %s" % place)
		var table: Dictionary = out.clips if i % layers.size() == 0 else out.get_or_add("over", {})
		var rect: Rect2i = packed.rects[cuts[i][0]]
		(table.get_or_add(place[0], {}) as Dictionary).get_or_add(place[1], []).append([rect.position.x, rect.position.y, rect.size.x, rect.size.y, cuts[i][1], cuts[i][2]])
	colours.erase(0)
	for c: int in colours:
		out.palette.append(Color8(c & 255, c >> 8 & 255, c >> 16 & 255).to_html(false))
	return out


## The way of the blade for SprSmear: -1..0 the wind-up, 0 the contact, 0..1 the active steps.
static func _way(body: DrwBody, move: DrwMove) -> Array:
	var out := []
	var active: int = maxi(move.phases.active - 1, 1)
	for i in range(-20, 21):
		var u := i / 20.0
		var s := DrwTake.at(body, move, move.contact * (1.0 + u) if u < 0.0 else move.contact + u * active)
		out.append([u, snappedf(s.tip.x, 0.1), snappedf(s.tip.y, 0.1), snappedf(s.hand_n.x, 0.1), snappedf(s.hand_n.y, 0.1)])
	return out


static func _written(points: Dictionary) -> Dictionary:
	var out := {}
	for name: String in points:
		out[name] = [snappedf(points[name].x, 0.1), snappedf(points[name].y, 0.1)]
	return out

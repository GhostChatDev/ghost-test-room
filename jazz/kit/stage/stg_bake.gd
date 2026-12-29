class_name StgBake
extends RefCounted
## Paints a place and keeps it: one PNG of steps for each layer and one JSON. Once, when the game is built; needs no screen:
##   godot --headless -s kit/stage/tools/stage.gd -- place=res://game/hall.gd out=res://art/hall look=hall.png
## A place is a script with `static func place() -> Dictionary`:
##   "size": [2400, 270]        px of the room, the picture that looks into it is "picture": [480, 270]. A room may be higher than its picture too
##   "ramps": {"night": ["#0a0818", ...], "moon": [...]}      dark to light, at most 16 steps each; a step without a name is one of the first ramp
##   "light": {...}             see StgLight
##   "layers": [...]            from the far end to the front. Each has "name", "depth" (0 stands still, 1 goes with the heroes, more: nearer) and one of
##       "strokes": [...]       painted, see StgStrokes. Its picture is picture + (size - picture) * depth px wide, and as high. More words, if wanted:
##                              "takes": ["glow", "ray"] what the light does to it (all, if left out); "top": 8 the brightest step light can make, "low": -2 what being far from it takes,
##                              "still": true for a wall: the light on it does not go along with the camera (StgLight.at);
##                              "warm": px round the light in which strokes with an "away" show their near tone (its second ring, if left out);
##                              "pool": [x, every, half, spring, base, k, sharp, reach] arches of light on it (StgLight.in_pool);
##                              "drift": px a step, it goes round for ever, "wide": px of one round
##       "strokes" and "light": [left, top, wide, high]       the picture of the light itself round its middle 0, 0; it swings and turns
##       "water": [y, high]     mirrors all that is painted before it; "squeeze": 2.8, "darker": 1, "glitter": "moon" (the ramp of the light on it),
##                              "stroke": 6 px across that are one, "hold": 1 how much it wavers. After "actors" it is wet ground that mirrors them too
##       "hang": [...]          lamps, chains, bells, cloth, see StgHang
##       "dust": 60             motes that shine in the shafts only, see StgDust
##       "actors": true         here the heroes stand; what comes later lies before them

const ZOOM: int = 4                    # the light turns, so its picture is finer
const WORDS: Array[String] = ["name", "depth", "strokes", "light", "water", "hang", "dust", "actors", "takes", "top", "low", "warm", "pool", "drift", "wide", "squeeze", "darker", "glitter", "hold", "stroke", "to", "still"]


## {"json": Dictionary, "images": {layer name: Image}, "problems": Array[String]}
static func bake(place: Dictionary) -> Dictionary:
	var problems: Array[String] = []
	for word: String in ["size", "ramps", "light", "layers"]:
		if not place.has(word):
			problems.append("the place has no '%s'" % word)
	var json := {"picture": place.get("picture", [480, 270]), "size": place.get("size", [480, 270]), "ramps": place.get("ramps", {}), "light": place.get("light", {}), "layers": []}
	var images := {}
	if problems.is_empty():
		var jobs: Array[Dictionary] = []
		for l: Dictionary in place.layers:
			var out := l.duplicate()
			out.erase("strokes")
			out.name = l.get("name", "layer%d" % json.layers.size())
			for word: String in l:
				if not word in WORDS:
					problems.append("layer '%s' knows no word '%s'" % [out.name, word])
			if l.has("strokes"):
				if images.has(out.name):
					problems.append("two layers are called '%s'" % out.name)
				images[out.name] = null
				jobs.append({"name": out.name, "layer": l})
			json.layers.append(out)
		var work := func(i: int) -> void: _paint(jobs[i], json)
		# The first one alone: Godot 4.7 remembers at the first run of a sum with untyped numbers what they were, and crashes now and then when two threads do that at once.
		if jobs.size() > 0:
			work.call(0)
		if jobs.size() > 1:
			WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: work.call(i + 1), jobs.size() - 1, -1, true))
		for j in jobs:
			images[j.name] = j.image
			for p: String in j.problems:
				problems.append("%s: %s" % [j.name, p])
	return {"json": json, "images": images, "problems": problems}


static func width_of(json: Dictionary, layer: Dictionary) -> int:
	return int(layer.get("wide", ceili(_part(json, layer, 0))))


static func height_of(json: Dictionary, layer: Dictionary) -> int:
	return ceili(_part(json, layer, 1))


## How much of the room a layer shows, 0 across, 1 down. Every number has its type: see where the threads start.
static func _part(json: Dictionary, layer: Dictionary, axis: int) -> float:
	var picture: float = json.picture[axis]
	var room: float = json.size[axis]
	var depth: float = layer.get("depth", 1.0)
	return picture + (room - picture if axis == 0 else maxf(room - picture, 0.0)) * depth


static func _paint(job: Dictionary, json: Dictionary) -> void:
	var l: Dictionary = job.layer
	var box: Array = l.get("light", [0, 0, width_of(json, l), height_of(json, l)])
	var ink := StgInk.new(int(box[2]) * (ZOOM if l.has("light") else 1), int(box[3]) * (ZOOM if l.has("light") else 1))
	if l.has("light"):
		ink.zoom = ZOOM
		ink.at = -Vector2(box[0], box[1]) * ZOOM
	var brush := StgStrokes.new(ink, json.ramps.keys())
	brush.paint(l.strokes)
	job.image = ink.image()
	job.problems = brush.problems


## out: path without an ending. Gives the files back that were written, or nothing if one could not be.
static func save(made: Dictionary, out: String) -> Array[String]:
	var files: Array[String] = []
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	for name: String in made.images:
		var file := "%s_%s.png" % [out, name]
		if (made.images[name] as Image).save_png(file) != OK:
			return []
		files.append(file)
	var f := FileAccess.open(out + ".json", FileAccess.WRITE)
	if f == null:
		return []
	f.store_string(JSON.stringify(made.json, "\t", false) + "\n")
	files.append(out + ".json")
	return files

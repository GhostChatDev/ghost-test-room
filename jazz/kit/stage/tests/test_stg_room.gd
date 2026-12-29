extends TestKit
## The room as a node: layers go by their depth, a blow is felt, the baked files are the same each time, faults are told.

const PLACE: GDScript = preload("stg_place.gd")

var room: StgRoom


func run() -> void:
	room = StgRoom.make(PLACE.place())
	root.add_child(room)
	check(room.back.z_index < 0 and room.front.z_index > 0 and room.back.get_child_count() == 6 and room.front.get_child_count() == 1, "actors with z 0 stand between back and front")
	_depth()
	_level()
	await _camera()
	await _answer()
	await _cloth()
	_files()
	_faults()
	_wood()
	room.free()


func _depth() -> void:
	room.at_camera(Rect2(100, 0, 200, 120))
	check(_layer("far").shift.x == 50 and _layer("wall").shift.x == 100 and _layer("near").shift.x == 150, "layers move by their depth: 50, 100 and 150 px for 100")
	var whole := true
	var steady := true
	var wall := {"depth": 0.5, "still": true}
	var light_at: Vector2 = room.light.at(wall)
	var round_it := true
	for x in 200:
		var before: int = _layer("far").shift.x
		room.at_camera(Rect2(100 + x, 0, 200, 120))
		var by: int = _layer("far").shift.x - before
		whole = whole and by in ([0, 1] if x > 0 else [0])
		steady = steady and room.light.at(wall) == light_at
		round_it = round_it and room.layers.all(func(l: Dictionary) -> bool: return not l.has("strokes") and not l.has("texture") or room.light.at(l) - Vector2(l.shift) == room.light.at(_layer("sun")) - Vector2(_layer("sun").shift))
	check(whole, "in a slow pan a layer never goes back and never jumps")
	check(steady, "on a wall that is still the light stays where it is while the camera goes: nothing crawls")
	check(round_it, "on all others it is round the light as one sees it, wherever the camera stands")
	room.at_camera(Rect2(100, 0, 200, 120))
	check(room.place_of("far", Vector2(60, 9)) == Vector2(110, 9) and room.place_of("wall", Vector2(60, 9)) == Vector2(60, 9), "and it says where a px of a layer is seen in the world")
	room.at_camera(Rect2(100.6, 0.4, 200, 120))
	check(room.view.position == Vector2i(100, 0) and room.back.get_child(0).position == Vector2(100, 0), "it stands on whole pixels")


func _level() -> void:
	room.at_camera(Rect2(100, -20, 200, 120))
	check(_layer("far").shift.y == -10, "a camera that rises 20 px sees the far things sink only 10")
	room.level = true
	room.at_camera(Rect2(100, -20, 200, 120))
	check(room.layers.all(func(l: Dictionary) -> bool: return l.shift.y == -20) and _layer("far").shift.x == 50, "level: near and far rise together, so that shores stay on their water")
	room.level = false


func _camera() -> void:
	var other := StgRoom.make(PLACE.place())
	var cam := Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	root.add_child(cam)
	root.add_child(other)
	cam.position = Vector2(300, 0)
	cam.force_update_scroll()
	await frames(2)
	check(absi(other.view.get_center().x - int(cam.get_screen_center_position().x)) <= 1, "it follows the camera of the picture by itself")
	other.free()
	cam.free()


func _answer() -> void:
	room.at_camera(Rect2(0, 0, 200, 120))
	await frames(3)
	var lamp: StgHang = _layer("lamps").node
	var dust: StgDust = _layer("dust").node
	var still: float = absf(lamp.things[0].turn[-1])
	room.answer(Vector2(20, 60), 0.0)
	check(room._pulse == Vector4.ZERO, "strength 0 is no blow")
	room.answer(Vector2(NAN, 60), 1.0)
	check(room._pulse == Vector4.ZERO, "a place that is none is no blow")
	room.answer(Vector2(20, 60), 1.0)
	check(room._pulse.w > 0.0, "a blow lights the stones round it")
	var push := 0.0
	for v in dust.speeds:
		push = maxf(push, v.length())
	check(push > 1.0, "the dust flies: %.1f px a step" % push)
	var most := 0.0
	var seen := false
	for i in 20:
		await physics_frame
		most = maxf(most, lamp.things[0].turn[-1])
		seen = seen or room._pulse.z > 20.0
	check(most > still + 0.15 and most < 1.0, "the lamp swings away from it: %.2f" % most)
	check(seen and room._pulse == Vector4.ZERO, "the light on the stones grows and is over after %d steps" % StgRoom.PULSE)
	await frames(600)
	check(absf(lamp.things[0].turn[-1]) < 0.09, "the lamp comes to rest: %.3f" % lamp.things[0].turn[-1])
	room.light.power = 0.0
	dust.queue_redraw()
	check(room.colour(99) == room.ramps[0][-1] and room.colour(-4) == room.ramps[0][0], "a step out of the ramp is its end")
	room.light.power = 1.0


## Cloth is no board: it keeps to its rail, its hem goes up and down, folds run down it, and a blow makes them high.
func _cloth() -> void:
	var hang: StgHang = _layer("lamps").node
	var cloth: Dictionary = hang.things[1]
	FxWind.still()
	var hems := [INF, -INF]
	var uneven := INF
	var down := 0
	var up := 0
	var was := 0
	var calm := 0.0
	var level := true
	for i in 240:
		await physics_frame
		var e := hang.folds(StgHang.line_of(cloth, Vector2.ZERO), cloth)
		var ends: Array = e.map(func(p: PackedVector2Array) -> float: return p[-1].y)
		uneven = minf(uneven, ends.max() - ends.min())
		hems = [minf(hems[0], ends[2] - ends[0]), maxf(hems[1], ends[2] - ends[0])]
		level = level and e[0][0].y == e[-1][0].y
		var fold := _fold(e[0])
		down += 1 if fold.x > was else 0
		up += 1 if fold.x < was else 0
		was = int(fold.x)
		calm = maxf(calm, fold.y)
	var red := StgHang.make(room, {"depth": 1.0, "top": 6, "hang": [{"kind": "cloth", "at": [0, 0], "long": 30, "tones": ["warm 1", 2, "warm 2"]}, {"kind": "chain", "at": [0, 0], "long": 30, "tones": ["gold 1"]}]})
	check(red._tone(red.things[0].tones[0], 1) == room.ramps[1][1] and red._tone(red.things[0].tones[0], -1) == room.ramps[1][0] and red._tone(red.things[0].tones[1], 1) == room.ramps[0][3], "it may have the tones of another ramp, and the dark takes them too")
	check(room.problems.size() == 1 and "gold" in room.problems[0], "a ramp that is none is told: %s" % [room.problems])
	red.free()
	check(level, "its top stays on the rail")
	check(uneven > 1.5, "its hem is never a straight line: %.1f px" % uneven)
	check(hems[1] - hems[0] > 1.5, "and it waves: %.1f px" % (hems[1] - hems[0]))
	check(down > 8 and down > up * 3, "folds run down it: %d times on, %d times up to the next one" % [down, up])
	room.answer(Vector2(100, 20), 1.5)
	var high := 0.0
	for i in 40:
		await physics_frame
		high = maxf(high, _fold(hang.folds(StgHang.line_of(cloth, Vector2.ZERO), cloth)[0]).y)
	check(high > calm * 1.8, "a blow makes them high: %.1f px, at rest %.1f" % [high, calm])


## Of one side of a cloth: the place, from the top, that stands out most from the straight line, and how far.
func _fold(side: PackedVector2Array) -> Vector2:
	var out := Vector2.ZERO
	for k in side.size():
		var off := side[k].x - lerpf(side[0].x, side[-1].x, float(k) / (side.size() - 1))
		if off > out.y:
			out = Vector2(k, off)
	return out


func _files() -> void:
	var out := "user://stg_test/place"
	var bytes: Array[Array] = []
	for turn in 2:
		var files := StgBake.save(StgBake.bake(PLACE.place()), out)
		check(files.size() == 5, "four pictures and the words are written: %d" % files.size())
		bytes.append(files.map(func(f: String) -> PackedByteArray: return FileAccess.get_file_as_bytes(f)))
	check(bytes[0] == bytes[1] and bytes[0][0].size() > 50, "baking twice gives the same files")


func _faults() -> void:
	var p: Dictionary = PLACE.place()
	p.layers[0].strokes.append({"rect": [0, 0, 1, 1], "tone": "gold 1"})
	p.layers[1].deep = 3
	p.layers[1].name = "far"
	var told: Array = StgBake.bake(p).problems
	check(told.size() == 3 and told.any(func(t: String) -> bool: return "gold" in t) and told.any(func(t: String) -> bool: return "deep" in t) and told.any(func(t: String) -> bool: return "two layers" in t), "faults of a place are told in words: %s" % [told])
	check(StgBake.bake({}).problems.size() == 4, "an empty place says what it lacks")


## The example everybody begins from: its sun is what the eye finds first, and the light round it does not end like a box.
func _wood() -> void:
	var wood := StgRoom.make((load("res://kit/stage/places/wood.gd") as GDScript).call("place"))
	check(wood.problems.is_empty() and wood.layers.filter(func(l: Dictionary) -> bool: return l.has("texture")).size() == 7, "the wood has no faults: %s" % [wood.problems])
	for at: int in [100, 200, 300]:
		wood.at_camera(Rect2(at, 0, 480, 270))
		var sun := Vector2i(wood.light.on_layer(0.3)) - Vector2i(roundi(at * 0.3), 0)
		var sky: Dictionary = wood.layers[0]
		check(Vector2i(wood.light.at(sky)) - sky.shift == sun, "from %d: the sun is the middle of its glow" % at)
		var im := StgView.picture(wood, Rect2i(sun - Vector2i(110, 50), Vector2i(220, 150)))
		var inside: Array[float] = []
		var round_it: Array[float] = []
		for y in 100:
			for x in range(40, 180):
				var d := Vector2(x - 110, y - 50).length()
				if d < 18.0:
					inside.append(im.get_pixel(x, y).get_luminance())
				elif d > 32.0 and d < 46.0:
					round_it.append(im.get_pixel(x, y).get_luminance())
		inside.sort()
		round_it.sort()
		var stands_out: float = inside[inside.size() / 2] - round_it[round_it.size() / 2]
		check(stands_out > 0.15, "from %d: the sun is much brighter than the sky round it: %.2f" % [at, stands_out])
		var longest := 0
		for y in range(50, 149):
			var here := 0
			for x in 220:
				here += 1 if im.get_pixel(x, y).get_luminance() - im.get_pixel(x, y + 1).get_luminance() > 0.06 else 0
			longest = maxi(longest, here)
		check(longest < 36, "from %d: the light round it does not end in one level edge: %d px of a row" % [at, longest])
	wood.free()


func _layer(name_: String) -> Dictionary:
	return room.layers.filter(func(l: Dictionary) -> bool: return l.name == name_)[0]

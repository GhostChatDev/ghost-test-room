extends TestKit
## The painter against its model: the nine poses of nine_poses.json, painted once by the sketch in Python (nine_poses.png, 3 by 3 pictures
## of 176 x 150, feet at 80, 120), come out the same, pixel for pixel, but for a few at the edges.

const CELL: Vector2i = Vector2i(176, 150)
const FEET: Vector2 = Vector2(80, 120)


func run() -> void:
	var model := Image.load_from_file(ProjectSettings.globalize_path("res://kit/draw/tests/nine_poses.png"))
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://kit/draw/tests/nine_poses.json"))
	var body := DrwBody.open("res://kit/draw/bodies/drw_winder.gd")
	var board := Image.create_empty(CELL.x * 3, CELL.y * 3, false, Image.FORMAT_RGBA8)
	var start := Time.get_ticks_msec()
	for i in poses.size():
		var name: String = poses.keys()[i]
		var ink := body.paint(body.joints(places(body, poses[name])), CELL, FEET)
		var at := Vector2i(i % 3, i / 3) * CELL
		board.blit_rect(ink.image(), Rect2i(Vector2i.ZERO, CELL), at)
		var same := alike(ink.image(), model.get_region(Rect2i(at, CELL)))
		check(same >= 0.97, "%s: %.1f %% of the painted pixels are those of the model" % [name, same * 100])
	print("one picture takes %.0f ms" % ((Time.get_ticks_msec() - start) / 9.0))
	if OS.get_environment("DRAW_SAVE") != "":
		board.save_png(OS.get_environment("DRAW_SAVE"))


## The part of the pixels painted in one of the two that are the same in both.
static func alike(a: Image, b: Image) -> float:
	var there := 0
	var same := 0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if p.a > 0.0 or q.a > 0.0:
				there += 1
				same += int(p.to_rgba32() == q.to_rgba32())
	return float(same) / maxi(there, 1)


## The sketch wrote its poses as px; the kit has other names for them.
static func places(body: DrwBody, p: Dictionary) -> Dictionary:
	var v := func(a: Array) -> Vector2: return Vector2(a[0], a[1])
	var s := {"pelvis": v.call(p.pelvis), "lean": p.lean, "twist": p.get("twist", 0.0), "flutter": p.get("cape", 0.0), "blade": p.blade, "head_deg": p.head[2],
		"hand_n": v.call(p.hand_n), "hand_f": v.call(p.hand_f), "foot_n": v.call(p.foot_n), "foot_f": v.call(p.foot_f), "foot_n_deg": p.foot_n[2], "foot_f_deg": p.foot_f[2],
		"bend_n": p.bend_n, "bend_f": p.bend_f, "cloth": {}, "under": {"coat_n": v.call(p.under_n), "coat_f": v.call(p.under_f)}}
	s.head = body.on_trunk(s, DrwBody._v(body.bones.neck)) + v.call(p.head)
	for cloth: Array in [["tail", "tail"], ["coat_n", "flap_n"], ["coat_f", "flap_f"]]:
		var hang: Dictionary = body.data.cloth[cloth[0]]
		var line := PackedVector2Array([body._onto(hang.on, s.merged({"lines": {}}), Vector2.ZERO).call(hang.at)])
		for q: Array in p[cloth[1]]:
			line.append(v.call(q))
		s.cloth[cloth[0]] = line
	return s

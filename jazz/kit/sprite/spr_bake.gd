class_name SprBake
extends RefCounted
## Any Node3D plus a pose call -> a sheet of small hand-made looking pictures (PNG + JSON for SprSheet).
## Needs a screen (xvfb-run is enough), so it is run by tools/bake.gd when the game is built, never while playing.
##   var made: Dictionary = await SprBake.sheet(tree, body, body.snap, {"height_px": 64, "clips": {"idle": {"loop": 4}, "jab_l": {"startup": 2, "active": 1, "recovery": 2}}})
##   SprBake.save(made, "res://art/hero")
## In a move the pictures are: startup = the wind-up and the way to the blow, active = the contact first, then the way through, recovery = the way back.
## The body stands with its feet at 0, 0, 0 and looks along -Z, sizes in metres.

const DEFAULTS: Dictionary = {
	"clips": {},                    # clip -> phase -> number of frames, or a list of places 0..1 in the phase. A number asks the body
	                                # for the places of its poses, key_places(clip, phase, n), if it has that; else see places()
	"height_px": 64,                # a body of body_m metres is this high
	"body_m": 1.8,
	"palette": "own",               # "own" makes one for this body; else a name of SprPalette or a list of 16 colours
	"views": {"": [28.0, 6.0]},     # name -> [turn, look down] in degrees; 0 = seen from the side, looking right; 90 = from the front.
	                                # With names, a clip is saved as clip_name (walk_down, walk_up ...)
	"inner": 2,                     # inner lines: 0 none, 1 soft, 2 full
	"outline": true,
	"colours": 16,                  # of a palette of its own, up to SprPalette.MOST
	"steps": 3,                     # of shading; 4 adds a deep shade, good from 80 px on
	"cast": 0,                      # px of shadow a near part throws on what is behind it: 2 or 3 for a body of 100 px
	"speck": SprInk.SPECK,          # loose islands of fewer pixels go away; 20 for a body of 100 px
	"small_pixels": 4,              # rendered pixels across one finished pixel
	"reach": 1.9,                   # how far from the feet a pose may go sideways, in body heights
	"width": 1024,                  # of the sheet, px
}

const STRIDE: float = 0.05          # of a phase, between two moments of ways()


## Renders everything and gives {"image": Image, "json": Dictionary, "paints": int}. `pose`: func(clip, phase, t).
static func sheet(tree: SceneTree, body: Node, pose: Callable, job: Dictionary) -> Dictionary:
	var j := DEFAULTS.merged(job, true)
	var raws := await shoot(tree, body, pose, j)
	var palette := PackedColorArray() if j.palette is String and j.palette == "own" else SprPalette.colors(j.palette)
	return finish(raws, SprInk.plan(raws, palette, j.colours, j.steps, j.cast, j.speck), j)


## The part that needs a screen and 3D: every frame twice, once in its plain colours and once as shape and distance. It lies in a file of
## its own, loaded only here by a name in two pieces: so a 2D game that uses this class also runs in an engine without 3D (tools/web).
static func shoot(tree: SceneTree, body: Node, pose: Callable, j: Dictionary) -> Array[SprInk.Raw]:
	return await load("res://kit/sprite/spr_shoot" + ".gd").shoot(tree, body, pose, j)


## The basis of a camera that looks at the body as a view says: [turn, look down] in degrees.
static func looks_from(view: Array) -> Basis:
	return Basis(Vector3.UP, PI * 0.5 + deg_to_rad(view[0])) * Basis(Vector3.RIGHT, -deg_to_rad(view[1]))


static func places_in(body: Node, clip: String, phase: String, spec: Variant) -> PackedFloat32Array:
	return body.call("key_places", clip, phase, int(spec)) if body.has_method("key_places") and not spec is Array else places(phase, spec)


## The way of a blade through each blow, for SprSmear: clip -> [[when, tip x, tip y, hand x, hand y], ...] in px from the feet, looking
## right. `when` runs from the first picture of the wind-up (below 0) over the contact (0) to the last picture of the active part.
## Asks body.joint("tip") and joint("hand_r"); a body without them, or with an empty hand, has no ways. Needs no screen.
static func ways(body: Node, pose: Callable, job: Dictionary) -> Dictionary:
	var j := DEFAULTS.merged(job, true)
	var out := {}
	var px_m: float = j.height_px / float(j.body_m)
	for name: String in j.views if body.has_method("joint") else {}:
		var eye := looks_from(j.views[name])
		for clip: String in j.clips:
			var phases: Dictionary = j.clips[clip]
			if not (phases.has("startup") and phases.has("active")):
				continue
			var from := places_in(body, clip, "startup", phases.startup)[0] - 1.0
			var to := places_in(body, clip, "active", phases.active)[-1]
			var n := maxi(roundi((to - from) / STRIDE), 2)
			var way: Array = []
			for i in n + 1:
				var u := lerpf(from, to, float(i) / n)
				if absf(u) < STRIDE * 0.5:
					u = 0.0                               # the contact itself is always one of them
				pose.call(clip, "startup" if u < 0.0 else "active", u + 1.0 if u < 0.0 else u)
				var one: Array = [snappedf(u, 0.001)]
				for joint: String in ["tip", "hand_r"]:
					var p: Vector3 = body.call("joint", joint)
					one.append(snappedf(p.dot(eye.x) * px_m, 0.1))
					one.append(snappedf(-p.dot(eye.y) * px_m, 0.1))
				way.append(one)
			if way.any(func(w: Array) -> bool: return Vector2(w[1] - w[3], w[2] - w[4]).length() > 2.0):
				out[clip if name == "" else clip + "_" + name] = way
	return out


## Where in a phase the frames are taken when the body does not know better. A loop never shows its end, which is its start.
## A startup never shows its end either: that is the blow, and it comes too early if it is seen here. The active part begins with it.
static func places(phase: String, spec: Variant) -> PackedFloat32Array:
	if spec is Array:
		return PackedFloat32Array(spec)
	var n := int(spec)
	var out := PackedFloat32Array()
	for i in n:
		match phase:
			"loop", "active": out.append(float(i) / n)
			"startup", "recovery": out.append((i + 0.5) / n)
			_: out.append(0.5 if n == 1 else float(i) / (n - 1))
	return out


## The part that needs no screen: ink, pack, describe.
static func finish(raws: Array[SprInk.Raw], plan: SprInk.Plan, j: Dictionary) -> Dictionary:
	var cells: Array[Image] = []
	cells.resize(raws.size())
	var work := func(i: int) -> void:
		cells[i] = SprInk.image(SprInk.frame(raws[i], plan, j.inner, j.outline), raws[i].size.x + 2, plan.palette)
	# The first one alone: Godot 4.7 remembers at the first run of a sum with untyped numbers what they were, and crashes now and then when two threads do that at once.
	if raws.size() > 0:
		work.call(0)
	if raws.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: work.call(i + 1), raws.size() - 1))
	# Cut to what is drawn, find frames that are the same, and put the tall ones first on shelves.
	var places_of: Array[Array] = []
	var known := {}
	var unique: Array[Image] = []
	for i in raws.size():
		var used := cells[i].get_used_rect()
		var cell := cells[i].get_region(used)
		var key := "%s %s" % [used.size, cell.get_data().hex_encode().md5_text()]
		if not known.has(key):
			known[key] = unique.size()
			unique.append(cell)
		places_of.append([known[key], raws[i].pivot.x + 1 - used.position.x, raws[i].pivot.y + 1 - used.position.y])
	var packed := pack(unique, j.width)
	var clips := {}
	for i in raws.size():
		var rect: Rect2i = packed.rects[places_of[i][0]]
		var phases: Dictionary = clips.get_or_add(raws[i].clip, {})
		phases.get_or_add(raws[i].phase, []).append([rect.position.x, rect.position.y, rect.size.x, rect.size.y, places_of[i][1], places_of[i][2]])
	var hexes: Array[String] = []
	for c in plan.palette:
		hexes.append(c.to_html(false))
	var described := {"height_px": j.height_px, "palette": hexes, "frame": "x, y, w, h, feet x, feet y", "clips": clips}
	var when := times(raws)
	if not when.is_empty():
		described.times = when
	return {"image": packed.image, "paints": plan.paints.size(), "json": described}


## clip -> phase -> the place 0..1 of each frame, only for phases whose frames do not lie where t * n finds them.
static func times(raws: Array[SprInk.Raw]) -> Dictionary:
	var all := {}
	for raw in raws:
		(all.get_or_add(raw.clip, {}) as Dictionary).get_or_add(raw.phase, []).append(snappedf(raw.t, 0.0001))
	for clip: String in all.keys():
		for phase: String in all[clip].keys():
			var list: Array = all[clip][phase]
			var even := places(phase, list.size())
			if range(list.size()).all(func(i: int) -> bool: return absf(even[i] - list[i]) < 0.001) or phase == "loop" or list.size() == 1:
				all[clip].erase(phase)
		if all[clip].is_empty():
			all.erase(clip)
	return all


## How much of the outline moves from one frame to the next, as a part of the first one's area. Above about 0.7 an eye sees a jump.
static func change(a: SprInk.Raw, b: SprInk.Raw) -> float:
	var both := Rect2i(-a.pivot, a.size).merge(Rect2i(-b.pivot, b.size))
	var area := 0
	var other := 0
	for y in range(both.position.y, both.end.y):
		for x in range(both.position.x, both.end.x):
			var in_a := _covers(a, x, y)
			area += int(in_a)
			other += int(in_a != _covers(b, x, y))
	return float(other) / maxi(area, 1)


static func _covers(raw: SprInk.Raw, x: int, y: int) -> bool:
	var at := raw.pivot + Vector2i(x, y)
	if at.x < 0 or at.y < 0 or at.x >= raw.size.x or at.y >= raw.size.y:
		return false
	var mid := raw.scale / 2
	return raw.paint[((at.y * raw.scale + mid) * raw.size.x * raw.scale + at.x * raw.scale + mid) * 4 + 3] > 127


## Puts pictures on shelves in one picture, 1 px apart -> {"image": Image, "rects": Array[Rect2i]}.
static func pack(images: Array[Image], width: int) -> Dictionary:
	var order := range(images.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var d := images[a].get_height() - images[b].get_height()
		return a < b if d == 0 else d > 0)
	var rects: Array[Rect2i] = []
	rects.resize(images.size())
	var at := Vector2i(1, 1)
	var shelf := 0
	var right := 1
	for i: int in order:
		var size := images[i].get_size()
		if at.x + size.x + 1 > width and at.x > 1:
			at = Vector2i(1, at.y + shelf + 1)
			shelf = 0
		rects[i] = Rect2i(at, size)
		at.x += size.x + 1
		right = maxi(right, at.x)
		shelf = maxi(shelf, size.y)
	var out := Image.create_empty(right, at.y + shelf + 1, false, Image.FORMAT_RGBA8)
	for i in images.size():
		out.blit_rect(images[i], Rect2i(Vector2i.ZERO, images[i].get_size()), rects[i].position)
	return {"image": out, "rects": rects}


## Writes path.png and path.json.
static func save(made: Dictionary, path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error: Error = made.image.save_png(path + ".png")
	if error != OK:
		return error
	var json: Dictionary = made.json.duplicate()
	json.image = path.get_file() + ".png"
	var f := FileAccess.open(path + ".json", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(json, "", false) + "\n")          # the clips stay in order: the first one stands in for a missing one
	return OK

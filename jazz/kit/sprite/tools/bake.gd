extends SceneTree
## Bakes sprite sheets from job files. From proof/arcade:
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy -s kit/sprite/tools/bake.gd -- path/to/hero.json [more.json]
## A job: {"body": "RigBody3", "look": "id or a dictionary", "looks": "RigLooks", "output": "res://art/hero",
##         "height_px": 64, "palette": "own", "clips": {"idle": {"loop": 6}, "jab_l": {"startup": 2, "active": 1, "recovery": 2}}}
## and everything of SprBake.DEFAULTS. "body" is a class name or a res:// path of a script with build(look) and
## snap(clip, phase, t) or pose(clip, phase, t). A look that is a name is found in `looks`.ALL.
## A body with joint("tip") also gives its sheet the "ways" of its blade (SprBake.ways), for SprSmear.
## "hold": "sword" (and "hold_color": "#9fe8ff" if wanted) puts a thing in the hand by hold(kind, color) of the body, in
## every clip; "hold": {"sword_1": "sword", "shoot": "blaster"} only in the clips named, so that one sheet with one
## palette has them all.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bad := 0
	var jobs := OS.get_cmdline_user_args()
	if jobs.is_empty():
		printerr("give one or more job files after --")
		bad = 1
	for path in jobs:
		var error: String = await _bake(path)
		if error != "":
			printerr("%s: %s" % [path, error])
			bad = 1
	quit(bad)


func _bake(path: String) -> String:
	var job: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not job is Dictionary:
		return "cannot be read as JSON"
	for need: String in ["body", "output", "clips"]:
		if not job.has(need):
			return "has no \"%s\"" % need
	if ProjectSettings.globalize_path(job.output + ".json") == ProjectSettings.globalize_path(path):
		return "the output would write over the job file; name the job hero_job.json"
	var body: Variant = make_body(job)
	if body is String:
		return body
	var ways := SprBake.ways(body, posing(body, job), job)
	var start := Time.get_ticks_msec()
	var made: Dictionary = await SprBake.sheet(self, body, posing(body, job), job)
	made.json["ways"] = ways
	var error := SprBake.save(made, job.output)
	if error != OK:
		return "cannot write %s: %s" % [job.output, error_string(error)]
	var frames := 0
	for clip: Dictionary in made.json.clips.values():
		for phase: Array in clip.values():
			frames += phase.size()
	print("%s: %d frames, sheet %s, %d paints, %.1f s" % [job.output, frames, made.image.get_size(), made.paints, (Time.get_ticks_msec() - start) / 1000.0])
	return ""


## The body of a job with its look (Node3D), or what is wrong, in words (String).
static func make_body(job: Dictionary) -> Variant:
	var script := find_class(job.body)
	if script == null:
		return "there is no script %s in this project" % job.body
	var look: Variant = job.get("look", {})
	if look is String:
		var looks := find_class(job.get("looks", "RigLooks"))
		var all: Variant = looks.get("ALL") if looks != null else null
		if not all is Dictionary or not all.has(look):
			return "there is no look '%s'" % look
		look = all[look]
	var body: Node3D = script.call("build", look)
	if job.has("hold") and not body.has_method("hold"):
		body.free()
		return "%s cannot hold anything, it has no hold(kind)" % job.body
	if job.get("hold") is Dictionary:
		for clip: String in job.hold:
			if not job.clips.has(clip):
				body.free()
				return "\"hold\" names the clip '%s', which the job does not bake" % clip
	return body


## The pose call for SprBake: puts the body in its place and the right thing in its hand.
static func posing(body: Node3D, job: Dictionary) -> Callable:
	var pose := Callable(body, "snap" if body.has_method("snap") else "pose")
	if not job.has("hold"):
		return pose
	var now := [""]
	var size := SprBake.DEFAULTS.merged(job, true)
	var pixel_m: float = size.body_m / float(size.height_px)
	return func(clip: String, phase: String, t: float) -> void:
		var thing: String = job.hold.get(clip, "") if job.hold is Dictionary else job.hold
		if thing != now[0]:
			now[0] = thing
			var before := body.find_children("*", "MeshInstance3D", true, false)
			if job.has("hold_color"):
				body.call("hold", thing, Color(job.hold_color as String))
			else:
				body.call("hold", thing)
			for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
				if not before.has(m):
					m.mesh = thicken(m.mesh, m.transform.basis.get_scale(), pixel_m * 1.5)
		pose.call(clip, phase, t)


## The mesh with nothing thinner than `least` metres along its thinnest side. A real blade is 1 cm thick: seen on its
## edge it falls between the pixels and the hand looks empty.
static func thicken(mesh: Mesh, scale: Vector3, least: float) -> ArrayMesh:
	var axis := (mesh.get_aabb().size * scale).min_axis_index()
	var middle := mesh.get_aabb().get_center()[axis]
	var half := least * 0.5 / scale[axis]
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in points.size():
			var off := points[k][axis] - middle
			if absf(off) > 0.00001 and absf(off) < half:
				points[k][axis] = middle + signf(off) * half
		arrays[Mesh.ARRAY_VERTEX] = points
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out


## A script by its class name (from the project's own list) or by its path; null if it is not there.
static func find_class(name: String) -> GDScript:
	if name.begins_with("res://"):
		return load(name) if ResourceLoader.exists(name) else null
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == name:
			return load(c.path)
	return null

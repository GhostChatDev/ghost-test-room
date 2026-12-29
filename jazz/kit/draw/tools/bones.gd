extends SceneTree
## Writes how the bones of a drawn body lie in its moves, for whoever builds a 3D body that shall move just like it (tools/pictures/people.py):
##   godot --headless -s kit/draw/tools/bones.gd -- body=res://game/hero_body.gd out=bones.json clips=idle,run,sword_1 every=2
## For each clip: seconds, loop, and for every second step each bone as [x, up, degrees]: px from the feet, and how far it is turned from hanging straight down
## (trunk: standing straight up; head, feet and weapon: lying level). Degrees run on over 360, so that nothing turns the wrong way round.


## shown=1 (then clips=all works too): only the steps that a baked sheet shows, by phase, and under "sheet" the numbers that DrwBake writes for them:
## for whoever paints other pictures for the same moves (tools/pictures/arcade/bake.py).


func _init() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if not o.has("body") or not o.has("out"):
		printerr("BONES: body=<file> out=<json> clips=idle,run every=2")
		quit(1)
		return
	var script: Script = load(o.body)
	if script == null or not script.can_instantiate() or not script.get_script_constant_map().has("BODY"):
		printerr("BONES: %s does not load or has no BODY. In a new game run once: godot --headless --import" % o.body)
		quit(1)
		return
	var body := DrwBody.open(o.body)
	if o.has("shown"):
		_shown(body, o)
		return
	var every := int(o.get("every", 2))
	var out := {"tall": body.tall(), "clips": {}}
	for clip: String in str(o.get("clips", "idle")).split(","):
		if not body.moves().has(clip):
			printerr("BONES: no move '%s'" % clip)
			quit(1)
			return
		var take := DrwTake.of(body, body.move(clip))
		var steps := []
		var last := {}
		var n := take.move.length
		for i in range(0, n + 1, every):
			var bones := _lie(take.stances[i % n if take.move.round_ else mini(i, n - 1)])
			for bone: String in bones:
				if last.has(bone):
					bones[bone][2] = last[bone][2] + wrapf(bones[bone][2] - last[bone][2], -180.0, 180.0)
			last = bones
			steps.append(bones)
		out.clips[clip] = {"seconds": n / 60.0, "loop": take.move.round_, "contact": take.move.contact / float(n), "steps": steps}
	FileAccess.open(o.out, FileAccess.WRITE).store_string(JSON.stringify(out))
	print("BONES: %d moves" % out.clips.size())
	quit()


func _lie(s: Dictionary) -> Dictionary:
	var out := {"trunk": _one(s.pelvis, rad_to_deg((s.neck - s.pelvis).angle()) + 90.0), "head": _one(s.head, s.head_deg), "weapon": _one(s.hand_n, s.blade),
		"foot_n": _one(s.foot_n, s.foot_n_deg), "foot_f": _one(s.foot_f, s.foot_f_deg)}
	for bone: String in s.lines:
		out[bone] = _one(s.lines[bone][0], rad_to_deg((s.lines[bone][1] - s.lines[bone][0]).angle()) - 90.0)
	for piece: String in s.get("cloth", {}):
		var line: Array = s.cloth[piece]
		for i in line.size() - 1:
			out["%s_%d" % [piece, i]] = _one(line[i], rad_to_deg((line[i + 1] - line[i]).angle()) - 90.0)
	return out


func _one(at: Vector2, degrees: float) -> Array:
	return [snappedf(at.x, 0.01), snappedf(-at.y, 0.01), snappedf(degrees, 0.1)]


func _shown(body: DrwBody, o: Dictionary) -> void:
	var clips: Array = body.moves().keys() if str(o.get("clips", "all")) == "all" else Array(str(o.clips).split(","))
	var made := DrwBake.bake(body, {"clips": clips, "paint": false})
	var out := {"tall": body.tall(), "clips": {}, "sheet": made.json}
	for clip: String in clips:
		var take := DrwTake.of(body, body.move(clip))
		var spans := take.spans()
		out.clips[clip] = {}
		for phase: String in spans:
			var from: int = spans[phase][0]
			out.clips[clip][phase] = Array(take.shown).filter(func(i: int) -> bool: return i >= from and i < from + int(spans[phase][1])).map(func(i: int) -> Dictionary: return _lie(take.stances[i]))
	FileAccess.open(o.out, FileAccess.WRITE).store_string(JSON.stringify(out))
	print("BONES: %d moves, %d pictures" % [out.clips.size(), out.clips.values().reduce(func(n: int, c: Dictionary) -> int: return n + c.values().reduce(func(m: int, p: Array) -> int: return m + p.size(), 0), 0)])
	quit()

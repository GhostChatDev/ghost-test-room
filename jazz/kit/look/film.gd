extends SceneTree
## The motion viewer: films one move or clip and writes film.png, shape.png, path.png, pair.png, facts.json, and a movie that
## film.sh turns into clip.mp4. Use film.sh; without a shell, from the project folder:
##   godot --rendering-driver opengl3 --fixed-fps 60 -s res://kit/look/film.gd -- slash_1 stage=res://tools/look_stage.gd
## Words: moves (or "moves" for a list). Options: see film.sh.

const STAGES: Array[String] = ["res://tools/look_stage.gd", "res://look_stage.gd", "res://look_stage.tscn"]
const SETTLE: int = 45                 # steps before the move
const WAIT: int = 600                  # steps for an actor to appear
const AFTER: int = 6                   # steps shown after the move
const MOST: int = 110

var words: Array[String] = []
var options: Dictionary = {}
var out: String = "res://look_film"
var cuts: PackedStringArray = []       # folder, first and last frame in the movie


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			options[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
		else:
			words.append(a)
	out = ProjectSettings.globalize_path(options.get("out", out))
	DirAccess.make_dir_recursive_absolute(out)
	if out == ProjectSettings.globalize_path("res://look_film"):
		for keep: Array in [[".gdignore", ""], [".gitignore", "*\n"]]:
			LookReel._write(out.path_join(keep[0]), keep[1])
	quit(await _job())


func _job() -> int:
	if words.size() == 3 and words[0] == "pair":
		return await _pair(words[1], words[2], words[1])
	var clip: String = options.get("clip", "")
	if clip != "":
		words.assign(clip.split(","))
	if words.is_empty():
		return _no("name a move, or a clip: film.sh slash_1 | film.sh moves | film.sh sheet=<path> clip=<clip> | film.sh rig=<body> clip=<clip>")
	var code := 0
	for i in words.size():
		var stage: Variant = _stage(words[i])
		if stage is String:                    # a wrong name costs only its own film
			code = _no(stage)
			continue
		root.add_child(stage)
		var actor := await _actor()
		if actor == null:
			return _no("no node in group \"look\" after %d steps: see \"Motion viewer\" in CONTRACT.md" % WAIT)
		if words[i] == "moves":
			print("moves: ", " ".join(actor.look_moves()))
			return 0
		if not words[i] in actor.look_moves():
			code = _no("there is no move '%s', only: %s" % [words[i], " ".join(actor.look_moves())])
		elif not await _film(actor, words[i]):
			code = _no("%s: look_body() of the actor draws nothing, or it stands outside of the world" % words[i])
		stage.queue_free()
		root.canvas_transform = Transform2D.IDENTITY
		await process_frame
	if not cuts.is_empty():
		LookReel._write(out.path_join("cuts.txt"), "\n".join(cuts))
	return code


func _no(why: String) -> int:
	printerr("LOOK: " + why)
	return 1


## The world with the actor in it, or in words what is wrong.
func _stage(move: String) -> Variant:
	if options.has("sheet") or options.has("rig"):
		var c: Variant = LookClip.make(options.merged({"clip": move}, true))
		if c is LookClip:                     # seen big in the movie
			var s := floorf(root.get_visible_rect().size.y / 130.0) if options.has("sheet") else 3.0
			root.canvas_transform = Transform2D(0.0, Vector2.ONE * s, 0.0, root.get_visible_rect().size * Vector2(0.4, 0.8))
		return c
	var tries: Array[String] = []
	if options.has("stage"):
		var s := LookClip.full(options.stage)
		tries.assign([s, s.path_join("tools/look_stage.gd")])
	else:
		tries.assign(STAGES + [ProjectSettings.get_setting("application/run/main_scene", "")])
	for path in tries:
		if ResourceLoader.exists(path):
			var res := load(path)
			var made: Node = res.instantiate() if res is PackedScene else res.new()
			if made.has_method("look_for"):
				made.look_for(move)
			return made
	return "there is no stage at %s" % " or ".join(tries)


func _actor() -> Node:
	for i in WAIT:
		var who := get_first_node_in_group("look")
		if who != null and who.is_inside_tree():
			return who
		await physics_frame
	return null


func _step() -> void:
	await physics_frame                    # the step of the game runs right after this
	await process_frame


func _film(actor: Node, move: String) -> bool:
	var start := Time.get_ticks_msec()
	for i in 4 if actor is LookClip else SETTLE:
		await _step()
	var eye := LookEye.on(actor)
	root.add_child(eye)
	if not await eye.fit():
		return false
	var shots: Array[LookShot] = []
	var begin := maxi(Engine.get_process_frames() - 12, 0)
	var sounds := _sounds()
	var before := 2
	var sought := eye.body.get_global_transform_with_canvas().origin
	var keys := _presses()
	var quiet := 0
	var left := false
	var most := int(options.get("most", MOST))
	for i in most + before:
		if i == before:
			actor.look_play(move)
		for k in keys:
			if i - before == int(k[1]):
				Input.action_press(k[0])
			elif i - before == int(k[1]) + int(k[2]):
				Input.action_release(k[0])
		await _step()
		eye.follow()
		await RenderingServer.frame_post_draw
		var s := eye.shoot()
		s.heard = LookEye.kit_class("SndBox") != null
		var now := _sounds()
		for id: String in now:
			for n in now[id] - sounds.get(id, 0):
				s.sounds.append(id)
		sounds = now
		shots.append(s)
		if i < before:
			continue
		var calm: bool = s.phase in ["loop", ""] and not LookEye.busy(actor)
		left = left or not calm
		quiet = quiet + 1 if calm else 0
		if left and quiet >= AFTER or not left and quiet >= int(options.get("loop", 48)):
			break
	for k in keys:
		Input.action_release(k[0])
	var last := Engine.get_process_frames()
	for i in 12:
		await _step()
	var close := _close(eye, sought)
	eye.settle(shots)
	var folder := out.path_join(_name(move))
	var old := LookReel.open(folder)
	var reel := LookReel.from(shots, before, eye.origin, eye.zoom, _name(move))
	eye.queue_free()
	reel.facts.controls = LookScore.forgiving(_controls())
	reel.save(folder)
	(await LookPaper.film(self, reel)).save_png(folder.path_join("film.png"))
	(await LookPaper.shape(self, reel)).save_png(folder.path_join("shape.png"))
	(await LookTrace.path(self, reel)).save_png(folder.path_join("path.png"))
	cuts.append("%s\t%d\t%d\t%s" % [folder, begin, last + 10, close])
	_tell(reel, folder, Time.get_ticks_msec() - start)
	if options.has("pair"):
		await _pair(options.pair, folder, folder)
	elif old != null:
		old.title += " (before)"
		await _lay(old, reel, folder)
	return true


## The part of the window round the actor, as ffmpeg wants it, in parts of the whole: "width:height:left:top". It stands still, so a shake is seen.
func _close(eye: LookEye, first: Vector2) -> String:
	var view := Vector2(eye.body.get_viewport().get_visible_rect().size)
	var middle := (first + eye.body.get_global_transform_with_canvas().origin) * 0.5 - Vector2(0, eye.size.y * 0.25 / eye.zoom)
	var part := clampf(eye.size.x * 0.9 / eye.zoom * eye.body.get_global_transform_with_canvas().get_scale().x / view.x, 0.15, 1.0)
	var corner := (middle / view - Vector2.ONE * part * 0.5).clamp(Vector2.ZERO, Vector2.ONE * (1.0 - part))
	return "iw*%.4f:ih*%.4f:iw*%.4f:ih*%.4f" % [part, part, corner.x, corner.y]


func _name(move: String) -> String:
	if options.has("as"):
		return options.as
	var from: String = options.get("sheet", options.get("rig", options.get("stage", "")))
	var short := from.trim_suffix("/").trim_suffix("/tools/look_stage.gd").get_file().get_basename()
	return move if short in ["", "look_stage"] else "%s_%s" % [short, move]


## press=act_attack:0-3,act_attack:12-3: action, step from the start of the move, number of steps.
func _presses() -> Array:
	var all := []
	for p: String in (options.get("press", "") as String).split(",", false):
		var when := p.get_slice(":", 1)
		all.append([p.get_slice(":", 0), int(when.get_slice("-", 0)), maxi(int(when.get_slice("-", 1)), 1)])
	return all


## How long the hero of kit action waits for a press, in steps: his ActFeel. Empty without one.
func _controls() -> Dictionary:
	var boxes := LookEye.kit_class("ActBox")
	for b: Node in (boxes.get("all") if boxes != null else []):
		var who: Variant = b.get("body")
		if b.get("team") == 0 and who != null and "feel" in who:
			var feel: Object = who.feel
			return {"buffer": feel.get("buffer"), "coyote": feel.get("coyote"), "attack_buffer": feel.get("attack_buffer"), "parry": feel.get("parry")}
	return {}


func _sounds() -> Dictionary:
	var box := LookEye.kit_class("SndBox")
	return (box.get("counts") as Dictionary).duplicate() if box != null else {}


func _pair(a: String, b: String, folder: String) -> int:
	var ra := LookReel.open(_folder(a))
	var rb := LookReel.open(_folder(b))
	if ra == null or rb == null:
		return _no("%s is not a film" % (a if ra == null else b))
	await _lay(ra, rb, _folder(folder))
	return 0


func _folder(name: String) -> String:
	return name if name.is_absolute_path() and not name.begins_with("res://") else ProjectSettings.globalize_path(name) if name.begins_with("res://") else out.path_join(name)


func _lay(a: LookReel, b: LookReel, folder: String) -> void:
	(await LookPaper.pair(self, a, b)).save_png(folder.path_join("pair.png"))
	print("LOOK: pair.png: %s above, %s below. Complaints: %s -> %s" % [a.title, b.title, _ids(a), _ids(b)])
	var was: Dictionary = a.facts.get("feel_score", {})
	var now: Dictionary = b.facts.get("feel_score", {})
	if not was.is_empty() and not now.is_empty():
		print("  score %d -> %d" % [was.score, now.score])


func _ids(r: LookReel) -> String:
	var ids: Array = r.facts.faults.map(func(f: Dictionary) -> String: return f.id)
	return ("none" if ids.is_empty() else ", ".join(ids)) + ("" if r.facts.get("hints", []).is_empty() else " (and %d hints)" % r.facts.hints.size())


func _tell(r: LookReel, folder: String, ms: int) -> void:
	print("LOOK: %s   %s   (%.1f s)" % [LookPaper._heading(r), folder, ms / 1000.0])
	var score: Dictionary = r.facts.get("feel_score", {})
	if not score.is_empty():
		print("  score %d of 100 for a %s hit in a %s%s" % [score.score, score.weight, score.kind, "" if score.weakest == "" else "; weakest: " + score.weakest])
	var short: Array = r.facts.get("controls", []).map(func(c: Dictionary) -> String: return c.says)
	if not short.is_empty():
		print("  forgiving      %s" % "; ".join(short))
	for f: Dictionary in r.facts.faults:
		var also: Array = f.get("also", []).map(func(a: Dictionary) -> String: return str(int(a.step)))
		print("  %-14s step %2d: %s%s" % [f.id, f.step, f.says, "" if also.is_empty() else "; also from step " + ", ".join(also)])
	if not r.facts.hints.is_empty():
		print("  hints          %s; more in facts.json" % ", ".join(r.facts.hints.map(func(f: Dictionary) -> String: return "%s (step %d)" % [f.id, f.step])))
	for u: String in r.facts.not_measured:
		print("  not measured   %s" % u)

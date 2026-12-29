class_name LookReel
extends RefCounted
## A finished film: cells cut out of the pictures of all steps, and the facts. Kept in <folder>/raw, so that a later film
## of the same move can be laid beside it (pair.png) without playing the old game again.

const IN_ROW: int = 16

var title: String = ""
var facts: Dictionary = {}
var steps: Array = []                  # {phase, frozen, change, root, tip, hand, feet, soles}; world px, [x, y]
var first: int = 1                     # index of the first step of the move
var cell: Vector2i                     # px
var at: Vector2                        # where the root of the body lies in a cell
var zoom: float = 1.0
var sheets: Dictionary = {}            # "whole", "body", "smear" -> ImageTexture with IN_ROW cells in a row


static func from(shots: Array[LookShot], begin: int, origin: Vector2, scale: float, name: String) -> LookReel:
	var r := LookReel.new()
	r.title = name
	r.first = begin
	r.zoom = scale
	var m := LookMeasure.new()
	r.facts = m.read(shots, begin, origin, scale)
	r.facts.felt = felt(shots, begin)
	r.facts.feel_score = LookScore.of(r.facts)
	var box := Rect2i()
	for i in shots.size():
		var s := shots[i]
		var one := s.body.get_used_rect()
		for id: String in ["tip", "hand"]:
			if s.points.has(id):
				one = one.expand(Vector2i((s.points[id] - s.root) * scale + origin))
		box = one if i == 0 else box.merge(one)
		var step := {"phase": s.phase, "frozen": s.frozen, "change": snappedf(m.change[i], 0.001), "root": _list(s.root), "sounds": s.sounds,
			"soles": LookFeet.soles(m, i).map(func(v: Vector2) -> Array: return _list(v))}
		for id: String in s.points:
			step[id] = _list(s.points[id])
		r.steps.append(step)
	var near := box.grow(roundi(m.high * scale * 0.8))       # a smear may lie farther out than the body reaches
	for s in shots:
		if s.phase == "active" and s.smear != null and s.smear.get_used_rect().has_area():
			box = box.merge(s.smear.get_used_rect().intersection(near))
	var air := roundi(m.high * scale * 0.18)
	box = box.grow_individual(air, air, roundi(m.high * scale * 0.45), air).intersection(Rect2i(Vector2i.ZERO, shots[0].body.get_size()))
	r.cell = box.size
	r.at = origin - Vector2(box.position)
	for kind: String in ["whole", "body", "smear"]:
		var all := Image.create_empty(box.size.x * IN_ROW, box.size.y * ceili(float(shots.size()) / IN_ROW), false, Image.FORMAT_RGBA8)
		for i in shots.size():
			var from: Image = shots[i].get(kind)
			if from != null:
				all.blit_rect(from, box, Vector2i(i % IN_ROW, i / IN_ROW) * box.size)
		r.sheets[kind] = ImageTexture.create_from_image(all)
	return r


## What LookScore needs beside the numbers of the motion: the weight of the first hit, the steps before it, its shake and sparks.
static func felt(shots: Array[LookShot], begin: int) -> Dictionary:
	var at := -1
	for i in range(begin, shots.size()):
		if shots[i].weight > 0:
			at = i
			break
	if at < 0:
		return {}
	var startup := 0
	for i in range(begin, at + 1):
		if shots[i].phase == "active":
			break
		if shots[i].phase == "startup" and not shots[i].frozen:
			startup += 1
	var recovery := 0
	var struck := false
	for i in range(at, shots.size()):
		struck = struck or shots[i].phase == "recovery"
		if shots[i].phase == "recovery" and not shots[i].frozen:
			recovery += 1
		elif struck and shots[i].phase != "recovery":      # this blow is over
			break
	var shake := -1.0
	for i in range(at, mini(at + 12, shots.size())):
		shake = maxf(shake, shots[i].shake)
	var sparks := -1
	if shots[at].sparks >= 0:
		sparks = maxi(shots[at].sparks - maxi(shots[at - 1].sparks, 0), 0) if at > 0 else shots[at].sparks
	var weights := LookEye.kit_class("ActWeight")
	return {"weight": shots[at].weight, "startup": startup, "recovery": recovery if struck else -1, "shake": snappedf(shake, 0.1), "sparks": sparks,
		"crowd": bool(weights.get("crowd")) if weights != null else true}


static func _list(v: Vector2) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01)]


func region(i: int) -> Rect2:
	return Rect2(Vector2(i % IN_ROW, i / IN_ROW) * Vector2(cell), cell)


func place(i: int, id: String) -> Vector2:
	return Vector2(steps[i][id][0], steps[i][id][1])


func has(i: int, id: String) -> bool:
	return steps[i].has(id)


## The step that two films are laid together by: the contact, else the first step of the strike, else the start.
func anchor() -> int:
	var c: Dictionary = facts.get("contact", {})
	return first + int(c.step) - 1 if c.get("step", -1) > 0 else first


## facts.json for people and programs; raw/ for the next film.
func save(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder.path_join("raw"))
	for kind: String in sheets:
		(sheets[kind] as ImageTexture).get_image().save_png(folder.path_join("raw/%s.png" % kind))
	var raw := {"title": title, "first": first, "cell": [cell.x, cell.y], "at": _list(at), "zoom": zoom, "steps": steps}
	_write(folder.path_join("raw/reel.json"), JSON.stringify(raw))
	_write(folder.path_join("facts.json"), JSON.stringify({"title": title}.merged(facts), "  ", false))


static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text + "\n")


## A film that was saved, or null.
static func open(folder: String) -> LookReel:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("raw/reel.json"))) if FileAccess.file_exists(folder.path_join("raw/reel.json")) else null
	var numbers: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("facts.json"))) if raw != null else null
	if not raw is Dictionary or not numbers is Dictionary:
		return null
	var r := LookReel.new()
	r.title = raw.title
	r.first = int(raw.first)
	r.cell = Vector2i(raw.cell[0], raw.cell[1])
	r.at = Vector2(raw.at[0], raw.at[1])
	r.zoom = raw.zoom
	r.steps = raw.steps
	r.facts = numbers
	for kind: String in ["whole", "body", "smear"]:
		r.sheets[kind] = ImageTexture.create_from_image(Image.load_from_file(folder.path_join("raw/%s.png" % kind)))
	return r

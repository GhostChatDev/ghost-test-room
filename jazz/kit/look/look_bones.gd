class_name LookBones
extends RefCounted
## Where hand, blade tip and feet are in a picture of a baked sheet: poses the 3D body it was baked from once more and asks its joints.
##   var bones := LookBones.of_sheet("res://art/hero")       null when the bake job is not beside the sheet
##   bones.points(sheet, "sword_1", "active", 0.5, looks_left) -> {"tip", "hand", "foot_l", ...}   px from the feet
## Needs no screen. Kits sprite and rig are only looked for, never required.

const JOINTS: Dictionary = {"tip": "tip", "hand": "hand_r", "hand_l": "hand_l", "foot_l": "foot_l", "foot_r": "foot_r", "head": "head", "elbow_l": "elbow_l", "elbow_r": "elbow_r", "knee_l": "knee_l", "knee_r": "knee_r"}

var body: Node3D
var pose: Callable                     # func(clip, phase, t)
var basis: Basis                       # of the camera that baked
var px_m: float = 35.0                 # px for a metre
var places: Callable                   # func(clip, phase, number of pictures) -> the t of each picture, if the sheet does not say it
var tip: Callable                      # func() -> Vector3, for a thing in the hand that RigBody3.hold() does not know
var _joints: Object
var _known: Dictionary = {}


## turn: degrees towards the player, and down, as in "views" of a bake job.
static func make(a_body: Node3D, a_pose: Callable, turn: Vector2, px_per_metre: float) -> LookBones:
	var b := LookBones.new()
	b.body = a_body
	b.pose = a_pose
	b.px_m = px_per_metre
	b.basis = Basis(Vector3.UP, PI * 0.5 + deg_to_rad(turn.x)) * Basis(Vector3.RIGHT, -deg_to_rad(turn.y))
	b._joints = a_body
	for inner: String in ["rig", "body"]:
		if not b._joints.has_method("joint") and a_body.get(inner) is Object:
			b._joints = a_body.get(inner)
	return b if b._joints.has_method("joint") else null


## The bake job is <sheet>_job.json, jobs/<sheet>.json beside it, or given.
static func of_sheet(path: String, given: String = "") -> LookBones:
	for p: String in [given, "%s_job.json" % path, "%s/jobs/%s.json" % [path.get_base_dir(), path.get_file()]]:
		var job: Variant = JSON.parse_string(FileAccess.get_file_as_string(p)) if p != "" and FileAccess.file_exists(p) else null
		if job is Dictionary and job.has("body") and ResourceLoader.exists("res://kit/sprite/tools/bake.gd"):
			var tool: GDScript = load("res://kit/sprite/tools/bake.gd")
			var made: Variant = tool.make_body(job)
			if made is Node3D:
				var seen: Array = job.get("views", {}).get("", [28.0, 6.0])
				return make(made, tool.posing(made, job), Vector2(seen[0], seen[1]), float(job.get("height_px", 64)) / float(job.get("body_m", 1.8)))
	return null


func points(sheet: RefCounted, clip: String, phase: String, t: float, left: bool = false) -> Dictionary:
	if not sheet.has(clip, phase):
		return {}
	var frames: Array = sheet.clips[clip][phase]
	var i := frames.find(sheet.numbers(clip, phase, t))
	var key := "%s %s %d" % [clip, phase, i]
	if not _known.has(key):
		var when: Array = sheet.times.get(clip, {}).get(phase, [])
		if when.size() != frames.size():
			when = Array(places.call(clip, phase, frames.size()) if places.is_valid() else LookEye.kit_class("SprBake").places(phase, frames.size()))
		pose.call(clip, phase, when[i])
		_known[key] = now()
	var out := {}
	for id: String in _known[key]:
		out[id] = _known[key][id] * Vector2(-1 if left else 1, 1)
	return out


## The joints of the pose the body has now, px from the feet, looking right.
func now() -> Dictionary:
	var out := {}
	for id: String in JOINTS:
		var p: Vector3 = tip.call() if id == "tip" and tip.is_valid() else _joints.joint(JOINTS[id])
		out[id] = Vector2(p.dot(basis.x), -p.dot(basis.y)) * px_m
	if out.tip.distance_to(out.hand) < 2.0:                 # nothing in the hand
		out.erase("tip")
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(body) and not body.is_inside_tree():
		body.free()

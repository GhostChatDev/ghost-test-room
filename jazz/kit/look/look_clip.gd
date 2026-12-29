class_name LookClip
extends Node2D
## One clip alone, without a game, as an actor of the motion viewer: a baked sheet (SprSheet) or a body of the kit rig (RigBody3).
##   LookClip.make({"sheet": "res://art/hero", "clip": "sword_1", "steps": "2,4,12"})
##   LookClip.make({"rig": "ren_hale", "clip": "run", "steps": "40", "hold": "sword"})
## steps: of startup, active, recovery; one number for a loop. speed: world px a step the body travels. A rig and a drawn body know their own.

const PHASES: Array[String] = ["startup", "active", "recovery", "loop", "stun"]
const METRE: float = 80.0                       # px for a metre of a RigBody3
const VIEW: Vector2i = Vector2i(560, 400)
const STAND: Vector2 = Vector2(280, 300)        # the feet in that view

var clip: String = ""
var plan: Array[Array] = []                     # [phase, t] for every step
var speed: float = 0.0
var now: int = -1                               # -1 = the rest pose
var rest: String = "idle"
var sheet: RefCounted = null                    # SprSheet
var bones: LookBones = null                     # knows hand and tip; of a rig it is the body itself
var _view: SubViewport
var _runs: bool = false


## The actor, or in words what is wrong.
static func make(o: Dictionary) -> Variant:
	var c := LookClip.new()
	c.clip = o.get("clip", "")
	var problem := c._sheet(o) if o.has("sheet") else c._rig(o)
	if problem != "":
		c.free()
		return problem
	c.speed = float(o.get("speed", c.speed))
	c.add_to_group("look")
	return c


static func full(path: String) -> String:
	return path if path == "" or path.begins_with("res://") else "res://" + path


func _sheet(o: Dictionary) -> String:
	var kind := LookEye.kit_class("SprSheet")
	if kind == null:
		return "this project has no kit/sprite, so there are no sheets to film"
	sheet = kind.open(LookClip.full(o.sheet))
	if not sheet.problems.is_empty():
		return sheet.problems[0]
	if not sheet.has(clip):
		return "the sheet has no clip '%s', only: %s" % [clip, ", ".join(sheet.clips.keys())]
	var counts := {}
	for phase: String in sheet.clips[clip]:
		counts[phase] = sheet.steps.get(clip, {}).get(phase, sheet.count(clip, phase) * (3 if phase == "loop" else 2))
	_plan(counts, o.get("steps", ""))
	speed = float(sheet.strides.get(clip, 0.0)) / plan.size()
	rest = "idle" if sheet.has("idle") else "guard_idle" if sheet.has("guard_idle") else clip
	bones = LookBones.of_sheet(LookClip.full(o.sheet), LookClip.full(o.get("job", "")))
	return ""


func _rig(o: Dictionary) -> String:
	var kind := LookEye.kit_class("RigBody3")
	if kind == null:
		return "this project has no kit/rig, so there are no bodies to film"
	var looks: Dictionary = LookEye.kit_class("RigLooks").ALL
	var clips := LookEye.kit_class("RigClips")
	if not looks.has(o.get("rig", "")):
		return "there is no body '%s', only: %s" % [o.get("rig", ""), ", ".join(looks.keys())]
	if not clips.has(clip):
		return "kit/rig has no clip '%s'" % clip
	var way: String = clips.kind(clip)
	_plan({"startup": 6, "active": 4, "recovery": 14} if way == "move" else {way: 40}, o.get("steps", ""))
	if way == "loop":
		speed = clips.stride(clip) * METRE / plan.size()
	rest = "guard_idle"
	var body: Node3D = kind.build(looks[o.rig])
	var pose := Callable(body, "pose")
	if o.get("hold", "") != "" and ResourceLoader.exists("res://kit/sprite/tools/bake.gd"):      # a blade thinner than a pixel is made thicker
		var hold: Callable = load("res://kit/sprite/tools/bake.gd").posing(body, {"hold": o.hold, "height_px": METRE, "body_m": 1.0})
		hold.call(rest, "loop", 0.0)
	bones = LookBones.make(body, pose, Vector2(20.0, 4.0), METRE)
	speed *= Vector3.FORWARD.dot(bones.basis.x)      # seen a little from the front, his way is shorter
	return ""


## Every step of the clip: as many as wished, or as many as given for each phase.
func _plan(counts: Dictionary, wish: String) -> void:
	var numbers := wish.split(",", false)
	var i := 0
	for phase: String in PHASES:
		if not counts.has(phase):
			continue
		var n := maxi(int(numbers[i]), 1) if i < numbers.size() else int(counts[phase])
		i += 1
		for k in n:
			match phase:                      # as the rules count (ActAttack.phase_at): the first active step is the contact, t 0
				"loop": plan.append([phase, float(k) / n])
				"startup": plan.append([phase, (k + 0.5) / n])
				"active": plan.append([phase, float(k) / maxi(n - 1, 1) if counts.has("startup") else float(k + 1) / n])
				_: plan.append([phase, float(k + 1) / n])


func _ready() -> void:
	if sheet != null:
		return
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.size = VIEW
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_view.add_child(bones.body)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -120, 0)
	_view.add_child(light)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.62, 0.66, 0.8)
	_view.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW.y / METRE
	camera.basis = bones.basis
	camera.position = camera.basis.z * 6.0 + camera.basis.y * (STAND.y - VIEW.y * 0.5) / METRE
	_view.add_child(camera)
	camera.make_current()
	_physics_process(0.0)


func _physics_process(_delta: float) -> void:
	if _runs:
		now += 1
		position.x += speed if _round() or now < plan.size() else 0.0
	if sheet == null:
		bones.pose.callv(_shown())
	queue_redraw()


## A loop has no pose before or after it: it starts as itself and goes round.
func _round() -> bool:
	return plan[0][0] == "loop"


## [clip, phase, t] that is shown now.
func _shown() -> Array:
	if _round():
		return [clip] + plan[maxi(now, 0) % plan.size()]
	return [rest, "loop", 0.0] if now < 0 or now >= plan.size() else [clip] + plan[now]


func _draw() -> void:
	var s := _shown()
	if sheet != null:
		sheet.draw(self, s[0], s[1], s[2], Vector2.ZERO)
	else:
		draw_texture(_view.get_texture(), -STAND)


func look_moves() -> Array[String]:
	return [clip]


func look_play(_move: String) -> void:
	_runs = true


func look_body() -> CanvasItem:
	return self


func look_phase() -> String:
	return _shown()[1] if _round() or now < plan.size() else ""


func look_frame() -> String:
	var s := _shown()
	return str(s[0], sheet.numbers(s[0], s[1], s[2])) if sheet != null else ""


func look_points() -> Dictionary:
	var out := {"feet": Vector2.ZERO}
	var s := _shown()
	if sheet != null and not sheet.marks.is_empty():
		out.merge(sheet.points(s[0], s[1], s[2]))
	elif bones != null:
		out.merge(bones.now() if sheet == null else bones.points(sheet, s[0], s[1], s[2]))
	for id: String in out:
		out[id] += position
	return out

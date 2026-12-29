class_name SprPuppet
extends Node3D
## A simple jointed figure for trying the sprite bake without any other kit: 1.8 m, feet at 0, looks along -Z.
## Angles in degrees: + swings a limb forward (arms and legs), + bends an elbow up and a knee back.

const ALL: Dictionary = {
	"runner": {"coat": "#c23b3a", "under": "#2f4a86", "skin": "#e0a67c", "hair": "#3a2430", "boots": "#5a3a2c", "trim": "#f2c14a", "wide": 1.0},
	"guard": {"coat": "#3f7a62", "under": "#54483e", "skin": "#a9714f", "hair": "#d8d2c2", "boots": "#2a2626", "trim": "#c9d4da", "wide": 1.3},
}
const THIGH: float = 0.43
const SHIN: float = 0.43
## clip -> phase -> poses: hip height, lean, arm_l, elbow_l, arm_r, elbow_r, leg_l, knee_l, leg_r, knee_r, twist
const CLIPS: Dictionary = {
	"idle": {"loop": [[0.90, 4, 35, 95, 60, 100, 18, 22, -14, 14, 14], [0.87, 5, 32, 98, 55, 104, 22, 30, -16, 20, 14]]},
	"run": {"loop": [[0.90, 14, -55, 70, 60, 85, 50, 20, -35, 30, 0], [0.93, 14, 0, 80, 5, 80, 10, 5, 0, 95, 0],
		[0.90, 14, 60, 85, -55, 70, -35, 30, 50, 20, 0], [0.93, 14, 5, 80, 0, 80, 0, 95, 10, 5, 0]]},
	"jab": {"startup": [[0.88, 2, 40, 110, 20, 125, 20, 25, -20, 20, 30]], "active": [[0.86, 12, 92, 4, 30, 120, 32, 40, -32, 12, -25]],
		"recovery": [[0.88, 5, 60, 70, 40, 110, 22, 26, -18, 18, 10]]},
	"slash": {"startup": [[0.88, -8, 40, 80, 165, 60, 10, 20, -20, 20, -20]], "active": [[0.84, 16, -20, 60, 80, 6, 40, 45, -34, 10, 25], [0.84, 20, -30, 60, 45, 4, 42, 48, -36, 10, 30]],
		"recovery": [[0.88, 8, 20, 80, 30, 50, 26, 32, -20, 16, 15]]},
	"kick": {"startup": [[0.90, -6, 30, 95, 50, 100, 70, 110, -6, 8, 0]], "active": [[0.92, -24, 10, 60, 40, 90, 112, 4, -12, 4, -20]],
		"recovery": [[0.90, -4, 30, 90, 50, 100, 50, 80, -10, 12, 0]]},
	"ko": {"stun": [[0.80, -30, 80, 30, 95, 20, 30, 40, 10, 50, 0], [0.18, -88, 130, 20, 150, 10, 25, 20, 8, 10, 0]]},
}

var joints: Dictionary = {}


static func build(look: Dictionary) -> SprPuppet:
	var p := SprPuppet.new()
	var w: float = look.get("wide", 1.0)
	var c := func(id: String) -> Color: return Color(look[id] as String)
	var hips := p._joint(p, "hips", Vector3.ZERO)
	p._part(hips, Vector3(0, 0.0, 0), Vector3(0.17 * w, 0.12, 0.12 * w), c.call("under"))
	var chest := p._joint(hips, "chest", Vector3(0, 0.08, 0))
	p._part(chest, Vector3(0, 0.25, 0), Vector3(0.20 * w, 0.28, 0.135 * w), c.call("coat"))
	p._part(chest, Vector3(0, 0.03, 0), Vector3(0.185 * w, 0.045, 0.14 * w), c.call("trim"))
	var head := p._joint(chest, "head", Vector3(0, 0.50, 0))
	p._part(head, Vector3(0, 0.15, 0), Vector3(0.105, 0.135, 0.115), c.call("skin"))
	p._part(head, Vector3(0, 0.20, 0.03), Vector3(0.118, 0.115, 0.12), c.call("hair"))
	for x: float in [-0.045, 0.045]:
		p._part(head, Vector3(x, 0.15, -0.105), Vector3(0.02, 0.028, 0.015), Color("#1a1420"))
	for side: float in [-1.0, 1.0]:
		var tag := "_l" if side < 0.0 else "_r"
		var arm := p._joint(chest, "arm" + tag, Vector3(side * 0.22 * w, 0.42, 0))
		p._part(arm, Vector3(0, -0.13, 0), Vector3(0.075, 0.17, 0.075) * w, c.call("coat"))
		var fore := p._joint(arm, "elbow" + tag, Vector3(0, -0.27, 0))
		p._part(fore, Vector3(0, -0.11, 0), Vector3(0.06, 0.15, 0.06), c.call("skin"))
		p._part(fore, Vector3(0, -0.27, 0), Vector3(0.075, 0.08, 0.08), c.call("trim"))
		var leg := p._joint(hips, "leg" + tag, Vector3(side * 0.10 * w, 0, 0))
		p._part(leg, Vector3(0, -THIGH * 0.5, 0), Vector3(0.095, 0.25, 0.10), c.call("under"))
		var shin := p._joint(leg, "knee" + tag, Vector3(0, -THIGH, 0))
		p._part(shin, Vector3(0, -SHIN * 0.45, 0), Vector3(0.075, 0.23, 0.08), c.call("under"))
		p._part(shin, Vector3(0, -SHIN + 0.05, -0.05), Vector3(0.075, 0.075, 0.15), c.call("boots"))
	p.snap("idle", "loop", 0.0)
	return p


func snap(clip: String, phase: String, t: float) -> void:
	var poses: Array = CLIPS[clip][phase]
	var at := t * (poses.size() if phase == "loop" else poses.size() - 1)
	var a: Array = poses[int(at) % poses.size()]
	var b: Array = poses[(int(at) + 1) % poses.size()] if phase == "loop" else poses[mini(int(at) + 1, poses.size() - 1)]
	var v: Array[float] = []
	for i in a.size():
		v.append(lerpf(a[i], b[i], at - int(at)))
	joints.hips.position.y = v[0]
	joints.hips.rotation = Vector3(deg_to_rad(-v[1]) if v[0] < 0.6 else 0.0, 0, 0)
	joints.chest.rotation = Vector3(0.0 if v[0] < 0.6 else deg_to_rad(-v[1]), deg_to_rad(v[10]), 0)
	for k in 2:
		var tag: String = ["_l", "_r"][k]
		joints["arm" + tag].rotation.x = deg_to_rad(v[2 + k * 2])
		joints["elbow" + tag].rotation.x = deg_to_rad(v[3 + k * 2])
		joints["leg" + tag].rotation.x = deg_to_rad(v[6 + k * 2])
		joints["knee" + tag].rotation.x = deg_to_rad(-v[7 + k * 2])
	if v[0] >= 0.6 and clip != "run":      # the lower foot stands on the ground
		var lowest := INF
		for k in 2:
			var up := deg_to_rad(v[6 + k * 2])
			var down := up - deg_to_rad(v[7 + k * 2])
			lowest = minf(lowest, -THIGH * cos(up) - SHIN * cos(down))
		joints.hips.position.y = 0.025 - lowest


## The same call as RigBody3.hold: "sword" or "" in the right hand.
func hold(kind: String, color: Color = Color("#d9e6f2")) -> void:
	if joints.has("held"):
		joints.held.free()
		joints.erase("held")
	if kind == "":
		return
	var held := _joint(joints.elbow_r, "held", Vector3(0, -0.30, 0))
	_part(held, Vector3(0, 0, -0.10), Vector3(0.05, 0.09, 0.03), Color("#c8963c"))
	_part(held, Vector3(0, 0, -0.52), Vector3(0.03, 0.05, 0.42), color)


func _joint(parent: Node3D, id: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = id
	n.position = at
	parent.add_child(n)
	joints[id] = n
	return n


func _part(parent: Node3D, at: Vector3, radius: Vector3, color: Color) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 10
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	ball.material = paint
	var m := MeshInstance3D.new()
	m.mesh = ball
	m.position = at
	m.scale = radius
	parent.add_child(m)

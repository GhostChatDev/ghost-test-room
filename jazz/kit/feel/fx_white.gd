class_name FxWhite
extends Node
## Who is hit is one white picture, a little bigger when the blow is heavy, and then shudders for as long as the hit holds the time.
##   white.strike(foe, weight)      works for any body: drawn by code, a sheet, an own material
## Only the picture: neither the place of the foe nor its rules change.

const STEPS: Array[int] = [0, 1, 2, 2, 3]
const GROW: Array[float] = [1.0, 1.0, 1.0, 1.06, 1.12]
const SHUDDER: Array[int] = [0, 1, 1, 1, 2]                # px

const SHADER: Shader = preload("fx_white.gdshader")

var now: Array[Dictionary] = []        # {who, t, weight, was: [[item, material, use_parent], ...]}


func strike(who: CanvasItem, weight: int) -> void:
	for n in now:
		if n.who == who:
			_give_back(n)
	now = now.filter(func(n: Dictionary) -> bool: return n.who != who)
	var one := {"who": who, "t": -1, "weight": clampi(weight, 1, 4), "was": []}
	var white := ShaderMaterial.new()
	white.shader = SHADER
	white.set_shader_parameter("grow", GROW[one.weight])
	white.set_shader_parameter("middle", Vector2(0, -who.size.y * 0.5) if who is ActBody else Vector2.ZERO)
	for item: CanvasItem in [who] + who.find_children("*", "CanvasItem", true, false):
		one.was.append([item, item.material, item.use_parent_material])
		item.use_parent_material = false
		item.material = white
	now.append(one)


func step() -> void:
	for n in now:
		n.t += 1
		if not is_instance_valid(n.who):
			n.t = 999
		elif n.t == STEPS[n.weight]:
			_give_back(n)
		var on: bool = n.t < 999 and not ActStep.running() and not ActJuice.calm
		if on or n.get("moved", false):
			n.moved = on
			var by := Vector2((n.t % 2 * 2 - 1) * SHUDDER[n.weight] if on else 0, 0)
			RenderingServer.canvas_item_set_transform(n.who.get_canvas_item(), n.who.get_transform().translated(by))
	now = now.filter(func(n: Dictionary) -> bool: return n.t < STEPS[n.weight] or n.t < 999 and (n.get("moved", false) or not ActStep.running()))


func _exit_tree() -> void:
	for n in now:
		_give_back(n)
	now = []


func _give_back(n: Dictionary) -> void:
	for w: Array in n.was:
		if is_instance_valid(w[0]):
			w[0].material = w[1]
			w[0].use_parent_material = w[2]
	n.was = []

@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## For `look scene`: puts a camera before a scene that has none, so that all of it is in the picture.
## 3D: before its box, with a light when nothing shines. 2D: its drawn part is searched (a picture on a see-through ground)
## and moved into the middle, small things enlarged by a whole number. A scene with a camera, or made of Controls, stays as it is.

const WAYS: Dictionary[String, Vector3] = {"quarter": Vector3(0.7, 0.5, 1.0), "front": Vector3(0.0, 0.05, 1.0), "side": Vector3(1.0, 0.05, 0.0), "back": Vector3(0.0, 0.05, -1.0), "top": Vector3(0.0, 1.0, 0.001)}
const AIR: float = 0.8                           # so much of the picture is filled

var _tree: SceneTree
var _find: RefCounted


func _init(tree: SceneTree, find: RefCounted) -> void:
	_tree = tree
	_find = find


func ops() -> Dictionary[String, Callable]:
	return {"frame": frame}


func frame(order: Dictionary) -> Dictionary:
	var scene := _tree.current_scene
	var view: String = order.get("view", "")
	var solid: Array = _find.all(scene).filter(func(n: Node) -> bool: return n is GeometryInstance3D and n.is_visible_in_tree())
	if not solid.is_empty():
		if _tree.root.get_camera_3d() != null and view == "":
			return {"text": "Seen by its own camera."}
		return _frame_3d(scene, solid, view if view != "" else "quarter")
	if scene is Control or _tree.root.get_camera_2d() != null:
		return {"text": "As it stands in the window."}
	return _frame_2d()


func _frame_3d(scene: Node, solid: Array, view: String) -> Dictionary:
	var box := AABB()
	for i in solid.size():
		var one: AABB = (solid[i] as GeometryInstance3D).global_transform * (solid[i] as GeometryInstance3D).get_aabb()
		box = one if i == 0 else box.merge(one)
	var camera := Camera3D.new()
	scene.add_child(camera)
	var far := maxf(box.size.length() * 0.5, 0.05) / sin(deg_to_rad(camera.fov * 0.5)) / AIR * 0.7
	camera.near = far * 0.01
	camera.far = far * 10.0
	camera.look_at_from_position(box.get_center() + WAYS[view].normalized() * far, box.get_center())
	camera.force_update_transform()                  # now, not at the next step
	camera.make_current()
	var all: Array = _find.all(_tree.root)
	var dark := not all.any(func(n: Node) -> bool: return n is Light3D and n.is_visible_in_tree())
	if dark:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 35, 0)
		scene.add_child(sun)
		sun.force_update_transform()
	if not all.any(func(n: Node) -> bool: return n is WorldEnvironment):
		var world := WorldEnvironment.new()
		world.environment = Environment.new()
		world.environment.background_mode = Environment.BG_COLOR
		world.environment.background_color = Color("#6b7280")
		world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world.environment.ambient_light_color = Color.WHITE
		world.environment.ambient_light_energy = 0.5
		scene.add_child(world)
	return {"text": "Seen from %s%s. It is %s wide, high and deep." % [view, ", with a light of ours, it has none" if dark else "", _find.said(box.size.snappedf(0.01))]}


func _frame_2d() -> Dictionary:
	var room := _tree.root.get_visible_rect().size
	var zoom := 1.0
	var none := true
	for i in 6:                                      # smaller and smaller until nothing touches the edge
		_look_at(Vector2.ZERO, zoom)
		var part := _drawn_part()
		if part.has_area():
			none = false
			if part.position.x > 0.0 and part.position.y > 0.0 and part.end.x < 1.0 and part.end.y < 1.0:
				return _shown(part, room / zoom, Vector2.ZERO)
		zoom *= 0.5
	_tree.root.canvas_transform = Transform2D.IDENTITY
	if none:
		return {"text": "Nothing is drawn within %d x %d round its middle, and nothing large within %d x %d." % [room.x, room.y, room.x / zoom * 0.5, room.y / zoom * 0.5]}
	return {"text": "As it stands in the window."}      # it fills every window, however small it is shown (a CanvasLayer)


## `part` was seen in a window that shows `wide` units of the scene round `middle`. Seen from far a small thing is a dot, so it is looked at again from near.
func _shown(part: Rect2, wide: Vector2, middle: Vector2, again: bool = true) -> Dictionary:
	var box := Rect2(middle + (part.position - Vector2.ONE * 0.5) * wide, part.size * wide)
	var room := _tree.root.get_visible_rect().size
	var fits := minf(room.x / box.size.x, room.y / box.size.y) * AIR
	var zoom := maxf(floorf(minf(fits, 16.0)), 1.0) if fits >= 1.0 else fits
	_look_at(box.get_center(), zoom)
	if again and wide.x > room.x / zoom:
		var near := _drawn_part()
		if near.has_area():
			return _shown(near, room / zoom, box.get_center(), false)
	return {"text": "Its drawn part is about %d x %d, from %d, %d; shown %s times as large." % [roundf(box.size.x), roundf(box.size.y), roundf(box.position.x), roundf(box.position.y), snappedf(zoom, 0.01)]}


func _look_at(middle: Vector2, zoom: float) -> void:
	_tree.root.canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, _tree.root.get_visible_rect().size * 0.5 - middle * zoom)


## The part of the window in which anything is drawn, from 0, 0 to 1, 1; empty when nothing is. Every pixel counts: a coin may be three of them.
func _drawn_part() -> Rect2:
	var before := _tree.root.transparent_bg
	_tree.root.transparent_bg = true
	RenderingServer.force_draw(false)
	var image := _tree.root.get_texture().get_image()
	_tree.root.transparent_bg = before
	image.convert(Image.FORMAT_RGBA8)
	var used := Rect2(image.get_used_rect())
	var whole := Vector2(image.get_size())
	return Rect2(used.position / whole, used.size / whole)

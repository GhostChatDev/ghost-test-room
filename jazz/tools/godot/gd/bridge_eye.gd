@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## The picture of the game, and places in it. One size counts everywhere, the picture that `shot` gives: a small pixel picture is
## enlarged by a whole number, a very large one is shrunk. Mouse, touch, ui and shot all speak in its pixels.

const MOST: int = 1280                          # px, the longer side of a picture
const SMALL: int = 640                          # px, up to here a picture is enlarged
const STRIP: Vector2i = Vector2i(1560, 1000)    # px, a strip at most
const GAP: int = 4
const DOT: int = 3
const DIGITS: Array[String] = ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]

var _tree: SceneTree
var _find: RefCounted


func _init(tree: SceneTree, find: RefCounted) -> void:
	_tree = tree
	_find = find


## What the game draws, in its own pixels. (Not from the texture: that one counts the stretch twice.)
func drawn() -> Vector2i:
	return Vector2i((_tree.root.get_visible_rect().size * _tree.root.get_stretch_transform().get_scale()).round())


func size() -> Vector2i:
	var own := drawn()
	var longer := maxi(own.x, own.y)
	if longer > MOST:
		return Vector2i((Vector2(own) * MOST / longer).round())
	return own * (MOST / longer) if longer <= SMALL and longer > 0 else own


## From the picture to the canvas of the root, and to the window, where real events come from.
func to_canvas(at: Vector2) -> Vector2:
	return at * _tree.root.get_visible_rect().size / Vector2(size())


func to_window(at: Vector2) -> Vector2:
	return _tree.root.get_final_transform() * to_canvas(at)


## Where something on a canvas or in the world stands in the picture. NAN: it is not to be seen from here.
func place(node: Node, at: Vector3 = Vector3.INF) -> Vector2:
	var view := node.get_viewport()
	if node is Node3D:
		var camera := view.get_camera_3d()
		var point := (node as Node3D).global_position if at == Vector3.INF else at
		return Vector2(NAN, NAN) if camera == null or camera.is_position_behind(point) else out_of(view, camera.unproject_position(point))
	if node is Control:
		return out_of(view, (node as Control).get_global_transform_with_canvas() * ((node as Control).size * 0.5))
	if node is CanvasItem:
		return out_of(view, (node as CanvasItem).get_global_transform_with_canvas().origin)
	return Vector2(NAN, NAN)


## From a viewport, through all that show it, to the picture.
func out_of(view: Viewport, at: Vector2) -> Vector2:
	if view == _tree.root:
		return at * Vector2(size()) / _tree.root.get_visible_rect().size
	var screen := view.get_parent()
	var inner := view.get_visible_rect().size
	if view is Window:
		return out_of(_tree.root, at + Vector2((view as Window).position)) if (view as Window).is_embedded() else Vector2(NAN, NAN)
	if not screen is SubViewportContainer:
		screen = _shown_by(view)
	if screen == null:
		return Vector2(NAN, NAN)
	var wide := (screen as Control).size
	return out_of(screen.get_viewport(), (screen as Control).get_global_transform_with_canvas() * (at / inner * wide))


func _shown_by(view: Viewport) -> Control:
	var texture := view.get_texture()
	for node: TextureRect in _tree.root.find_children("*", "TextureRect", true, false):
		if node.texture == texture and node.is_visible_in_tree():
			return node
	return null


## The game as it stands now, or the part around a node, in the size that a reader can use.
func shot(order: Dictionary) -> Dictionary:
	var part := look(order.get("around", null))
	if part.has("no"):
		return part
	var image: Image = part.image
	if order.get("around") == null:
		image = fitted(image, size())
	else:
		image = fitted(image, _whole(image.get_size(), Vector2i(MOST, MOST * 3 / 4)))
	var code := image.save_png(order.to)
	return {"no": "Can not write %s: %s." % [order.to, error_string(code)]} if code != OK else {"size": [image.get_width(), image.get_height()], "drawn": [drawn().x, drawn().y]}


## {image} in the game's own pixels, or {no}.
func look(around: Variant) -> Dictionary:
	if DisplayServer.get_name() == "headless":
		return {"no": "This game runs without pictures. Start it again: game op=start pictures=few."}
	RenderingServer.force_draw(false)
	if not RenderingServer.render_loop_enabled:
		RenderingServer.force_draw(false)         # nothing was drawn for a while: a picture inside a picture needs a second one
	var image := _tree.root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if around == null:
		return {"image": image}
	var node: Node = _find.one(around)
	if node == null:
		return {"no": _find.why}
	var at := place(node)
	if is_nan(at.x):
		return {"no": "%s is not to be seen: it has no place in the picture." % around}
	var own := Vector2(image.get_size())
	var side := Vector2.ONE * own.y * 0.4
	var corner := (at * own / Vector2(size()) - side * 0.5).clamp(Vector2.ZERO, own - side)
	return {"image": image.get_region(Rect2i(corner.floor(), side.floor()))}


static func fitted(image: Image, to: Vector2i) -> Image:
	if image.get_size() != to:
		var whole := to.x % image.get_width() == 0
		image.resize(to.x, to.y, Image.INTERPOLATE_NEAREST if whole else Image.INTERPOLATE_LANCZOS)
	return image


## As large as fits into `room`: whole times larger, or any part smaller.
static func _whole(own: Vector2i, room: Vector2i) -> Vector2i:
	var most := minf(float(room.x) / own.x, float(room.y) / own.y)
	return own * int(most) if most >= 1.0 else Vector2i((Vector2(own) * most).floor())


## Several pictures side by side in rows, each with its step in the corner.
static func sheet(images: Array[Image], steps: Array[int]) -> Image:
	var own := images[0].get_size()
	var cell := Vector2i.ZERO
	var columns := 1
	for c in range(1, images.size() + 1):
		var one := _whole(own, Vector2i(STRIP.x / c - GAP, STRIP.y / ceili(float(images.size()) / c) - GAP))
		if one.x > cell.x:
			cell = one
			columns = c
	var all := Image.create_empty(columns * (cell.x + GAP) - GAP, ceili(float(images.size()) / columns) * (cell.y + GAP) - GAP, false, Image.FORMAT_RGB8)
	for i in images.size():
		var at := Vector2i(i % columns, i / columns) * (cell + Vector2i(GAP, GAP))
		all.blit_rect(fitted(images[i], cell), Rect2i(Vector2i.ZERO, cell), at)
		_number(all, at, str(steps[i]))
	return all


## A number in white on black, drawn dot by dot: an Image knows no letters.
static func _number(image: Image, at: Vector2i, text: String) -> void:
	image.fill_rect(Rect2i(at, Vector2i(text.length() * 4 + 1, 7) * DOT), Color.BLACK)
	for i in text.length():
		for dot in 15:
			if DIGITS[int(text[i])][dot] == "1":
				image.fill_rect(Rect2i(at + Vector2i(1 + i * 4 + dot % 3, 1 + dot / 3) * DOT, Vector2i(DOT, DOT)), Color.WHITE)

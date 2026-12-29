class_name FxGhosts
extends Node2D
## After-images: flat pictures of the body where it was, for a dash, a launcher, a signature move. One is seen only when the body has gone away
## from it, so a blow on the spot leaves none; and none lies on the place where a blow has landed. FxFeel hangs them behind all actors.
##   ghosts.leave(hero.look_body(), hero, ramp)      in the steps that shall leave one; then in every step:  ghosts.step(hero.drawn_at())
## A body of sprites needs nothing more. A body drawn by code (or the hero himself) has a method  look_ghost(on: CanvasItem, colour: Color)  that draws its shape,
## feet at 0,0 and turned as it is now.

const LIFE: int = 12
const APART: float = 0.32              # body heights he has to go away from one before it is seen
const WAITS: int = 6                   # steps he has for that after the dash or blow
const SEEN: Array[float] = [0.85, 0.6, 0.35]          # hard steps, no soft fading
const SHADER: Shader = preload("fx_flat.gdshader")

var list: Array[Dictionary] = []       # {at, left, ramp, pictures: [{texture, from, to, turn}]} or {..., item}
var _next: Dictionary = {}             # where he was a moment ago, or still is
var _taken: Vector3 = Vector3.ZERO     # contact of a blow, and how near none may be
var _taken_for: int = 0


func _init() -> void:
	var flat := ShaderMaterial.new()
	flat.shader = SHADER
	material = flat


func leave(body: CanvasItem, who: ActBody, ramp: PackedColorArray) -> void:
	if not _next.is_empty():
		_next.waits = WAITS
		return
	var feet := who.drawn_at()
	_next = {"at": feet, "left": LIFE, "ramp": ramp, "pictures": [], "item": null, "waits": WAITS, "far": who.size.y * APART}
	if body != null:
		for item: Node in [body] + body.find_children("*", "Sprite2D", true, false):
			var s := item as Sprite2D
			if s != null and s.texture != null and s.is_visible_in_tree():
				var region := s.region_rect if s.region_enabled else Rect2(Vector2.ZERO, s.texture.get_size())
				_next.pictures.append({"texture": s.texture, "from": region, "to": s.get_rect(), "place": s.global_transform, "flip": Vector2(-1.0 if s.flip_h else 1.0, -1.0 if s.flip_v else 1.0)})
	for by: CanvasItem in [body, who]:
		if _next.pictures.is_empty() and _next.item == null and by != null and by.has_method("look_ghost"):
			_next.item = _drawn(by, feet)


## The shape is drawn once by the hero himself, on a picture of its own; after that it only changes its colour.
func _drawn(who: CanvasItem, feet: Vector2) -> Node2D:
	var n := Node2D.new()
	n.position = feet
	n.use_parent_material = true
	n.draw.connect(func() -> void:
		if is_instance_valid(who):
			who.call("look_ghost", n, Color.WHITE), CONNECT_ONE_SHOT)
	n.visible = false                  # until he has gone away
	add_child(n)
	return n


## A blow lands here: none whose feet are near, now and while it is seen.
func clear_at(place: Vector2, near: float) -> void:
	_taken = Vector3(place.x, place.y, near)
	_taken_for = LIFE


func step(feet: Vector2) -> void:
	if not _next.is_empty():
		_next.waits -= 1
		if feet.distance_to(_next.at) >= _next.far:
			if _next.item != null:
				_next.item.visible = true
			list.append(_next)
			_next = {}
		elif _next.waits < 0:
			if _next.item != null:
				_next.item.queue_free()
			_next = {}
	_taken_for -= 1
	for g in list:
		g.left = g.left - 1 if _taken_for < 0 or g.at.distance_to(Vector2(_taken.x, _taken.y)) >= _taken.z else 0
		if g.item != null:
			g.item.modulate = _tone(g)
			if g.left <= 0:
				g.item.queue_free()
	list = list.filter(func(g: Dictionary) -> bool: return g.left > 0)
	queue_redraw()


func _tone(g: Dictionary) -> Color:
	var i := clampi((LIFE - g.left) * SEEN.size() / LIFE, 0, SEEN.size() - 1)
	return Color(g.ramp[mini(i, g.ramp.size() - 1)], SEEN[i])


func _draw() -> void:
	for g in list:
		for p: Dictionary in g.pictures:
			draw_set_transform_matrix(p.place * Transform2D(0.0, p.flip, 0.0, Vector2.ZERO))
			var to: Rect2 = p.to
			if p.flip.x < 0.0:
				to.position.x = -to.end.x
			if p.flip.y < 0.0:
				to.position.y = -to.end.y
			draw_texture_rect_region(p.texture, to, p.from, _tone(g))

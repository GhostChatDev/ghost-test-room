class_name SprScene
extends Node2D
## A background in layers that slide past each other: city ruins, jungle, castle, desert, factory, harbour at dusk.
##   var back := SprScene.build("ruins")                  or build("ruins", Vector2i(480, 270))
##   add_child(back)            each step: back.follow(left_top_of_the_picture)
## The layers are painted by places/*.gd and kept as one PNG a place and size, made by tools/make_scenes.gd.

const PLACES: Dictionary = {
	"ruins": preload("res://kit/sprite/places/ruins.gd"), "jungle": preload("res://kit/sprite/places/jungle.gd"),
	"castle": preload("res://kit/sprite/places/castle.gd"), "desert": preload("res://kit/sprite/places/desert.gd"),
	"factory": preload("res://kit/sprite/places/factory.gd"), "harbour": preload("res://kit/sprite/places/harbour.gd")}
const SIZES: Array[Vector2i] = [Vector2i(320, 180), Vector2i(480, 270)]    # kept on disk; others are painted at the start
const WIDE: int = 2                 # a moving layer is this many screens wide before it comes again

var place: String = ""
var view: Vector2i = Vector2i(320, 180)
var texture: Texture2D
var factors: Array[float] = []      # 0 = stands still, 1 = moves like the ground
var _x: float = 0.0


static func names() -> Array[String]:
	var out: Array[String] = []
	out.assign(PLACES.keys())
	return out


static func build(p_place: String, p_view: Vector2i = Vector2i(320, 180)) -> SprScene:
	var s := SprScene.new()
	s.place = p_place
	s.view = p_view
	s.z_index = -100
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for layer: Array in PLACES[p_place].LAYERS:
		s.factors.append(layer[1])
	var path := file(p_place, p_view)
	s.texture = load(path) if ResourceLoader.exists(path) else ImageTexture.create_from_image(paint(p_place, p_view))
	return s


static func file(p_place: String, p_view: Vector2i) -> String:
	return "%s%s_%d.png" % [SprTiles.FOLDER, p_place, p_view.x] if p_view in SIZES else ""


## All layers of a place under each other in one picture.
static func paint(p_place: String, p_view: Vector2i) -> Image:
	var script: GDScript = PLACES[p_place]
	var layers: Array = script.LAYERS
	var out := Image.create_empty(p_view.x * WIDE, p_view.y * layers.size(), false, Image.FORMAT_RGBA8)
	for i in layers.size():
		var still: bool = layers[i][1] == 0.0
		var c := SprCanvas.new(p_view.x * (1 if still else WIDE), p_view.y, 7 + i)
		script.paint(layers[i][0], c)
		out.blit_rect(c.image(SprPalette.colors(p_place)), Rect2i(0, 0, c.w, c.h), Vector2i(0, i * p_view.y))
	return out


## Moves the background with the picture and slides its layers. `left_top` is the world place of the picture's corner.
func follow(left_top: Vector2) -> void:
	position = left_top.floor()
	scroll(left_top.x)


func scroll(x: float) -> void:
	if floorf(x) != floorf(_x):
		_x = x
		queue_redraw()


## How far layer i is moved, in whole px, 0 up to its width.
func shift(i: int) -> int:
	return posmod(floori(_x * factors[i]), view.x * WIDE)


func _draw() -> void:
	for i in factors.size():
		var from := shift(i) if factors[i] > 0.0 else 0
		var whole := view.x * (WIDE if factors[i] > 0.0 else 1)
		var first := mini(view.x, whole - from)
		draw_texture_rect_region(texture, Rect2(0, 0, first, view.y), Rect2(from, i * view.y, first, view.y))
		if first < view.x:
			draw_texture_rect_region(texture, Rect2(first, 0, view.x - first, view.y), Rect2(0, i * view.y, view.x - first, view.y))

class_name ActPixelView
extends Node
## The picture of a game in its own size inside any window.
##   var view := ActPixelView.new(); add_child(view); view.world.add_child(hero)            320 x 180
##   ActPixelView.new(Vector2i(480, 270))                 more room, still pixels; fills a window of 960 x 540, not 1280 x 720
##   view.fills = true                                    pixels that fill every window all the same: where a number of them does not fit, a
##                                                        window pixel between two of them is a mix of both. Take it for 480 x 270
##   ActPixelView.new(Vector2i(1920, 1080))                                                 painted: smooth
## Pixels: each one becomes a square of n x n window pixels, the rest is a dark edge, everything stands on whole pixels.
## Smooth (from 540 lines on, or the second value): it fills the window, and camera and actors also stand between two pixels.
## An ActCamera in `world` takes size and smoothness from here.
## `world` moves with the camera, `hud` stands still.

const SIZE: Vector2i = Vector2i(320, 180)
const SMOOTH_LINES: int = 540
const FILL: Shader = preload("act_fill.gdshader")

var size: Vector2i
var smooth: bool
var fills: bool = false: set = _set_fills
var world: Node2D
var hud: CanvasLayer
var small: SubViewport
var edge: Color = Color("#07070c")
var _layer: CanvasLayer
var _back: ColorRect
var _picture: TextureRect


func _init(picture: Vector2i = SIZE, is_smooth: bool = picture.y >= SMOOTH_LINES) -> void:
	size = picture
	smooth = is_smooth
	small = SubViewport.new()
	small.size = size
	small.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	small.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR if smooth else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	small.snap_2d_transforms_to_pixel = not smooth
	small.handle_input_locally = false
	small.add_to_group("game_picture")         # so SndBox hears everything where it is seen
	add_child(small)
	world = Node2D.new()
	world.name = "World"
	small.add_child(world)
	hud = CanvasLayer.new()
	hud.layer = 10
	small.add_child(hud)
	_layer = CanvasLayer.new()
	_layer.layer = -1
	add_child(_layer)
	_back = ColorRect.new()
	_back.color = edge
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_back)
	_picture = TextureRect.new()
	_picture.texture = small.get_texture()
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_picture)


func _set_fills(on: bool) -> void:
	fills = on
	_picture.material = null
	if on and not smooth:
		_picture.material = ShaderMaterial.new()
		_picture.material.shader = FILL
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth or on else CanvasItem.TEXTURE_FILTER_NEAREST
	if is_inside_tree():
		fit()


func _ready() -> void:
	get_viewport().size_changed.connect(fit)
	fit()


## The view a node is in, or null.
static func of(node: Node) -> ActPixelView:
	while node != null and not node is ActPixelView:
		node = node.get_parent()
	return node


## How many window pixels one small pixel gets in a window of this size.
static func scale_for(window: Vector2i, picture: Vector2i = SIZE) -> int:
	return maxi(mini(window.x / picture.x, window.y / picture.y), 1)


func fit() -> void:
	var win := get_window().size
	var stretch := get_viewport().get_screen_transform().get_scale()   # the project stretches its canvas; take that back
	if stretch.x <= 0.0:
		stretch = Vector2.ONE
	var px := Vector2(size) * (minf(float(win.x) / size.x, float(win.y) / size.y) if smooth or fills else float(scale_for(win, size)))
	var at := ((Vector2(win) - px) * 0.5).floor()
	_picture.size = px / stretch
	_picture.position = at / stretch


## Buttons and own _input code inside the small picture get the events too, the mouse in small pixels.
func _unhandled_input(event: InputEvent) -> void:
	var inner := event
	if event is InputEventMouse:
		inner = event.xformed_by(Transform2D(0.0, Vector2(size) / _picture.size, 0.0, -_picture.position * Vector2(size) / _picture.size))
	small.push_input(inner, true)

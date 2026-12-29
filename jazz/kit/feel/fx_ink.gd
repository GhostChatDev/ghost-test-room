class_name FxInk
extends RefCounted
## Collects flat shapes and hands them to the picture in the order they came: quick, and hard pixels in a small picture.
##   var ink := FxInk.new(); ink.quad(a, b, c, d, colour); ink.band(left, right, colour); ink.flush(self)      in _draw

var shapes: Array[Array] = []                    # [places, points, colour]
static var _fans: Dictionary = {}                # points of a shape -> its triangles
static var _bands: Dictionary = {}


func tri(a: Vector2, b: Vector2, c: Vector2, colour: Color) -> void:
	fan([a, b, c], colour)


func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, colour: Color) -> void:
	fan([a, b, c, d], colour)


## A square of whole pixels.
func dot(at: Vector2, size: int, colour: Color) -> void:
	var a := at.floor()
	fan([a, a + Vector2(size, 0), a + Vector2(size, size), a + Vector2(0, size)], colour)


## Any shape that is not hollow anywhere, seen from its first point.
func fan(shape: PackedVector2Array, colour: Color) -> void:
	var n := shape.size()
	if n < 3:
		return
	if not _fans.has(n):
		var places := PackedInt32Array()
		for i in range(1, n - 1):
			places.append_array([0, i, i + 1])
		_fans[n] = places
	shapes.append([_fans[n], shape, PackedColorArray([colour])])


## The strip between two lines with the same number of points.
func band(a: PackedVector2Array, b: PackedVector2Array, colour: Color) -> void:
	var n := a.size()
	if n < 2:
		return
	if not _bands.has(n):
		var places := PackedInt32Array()
		for i in n - 1:
			places.append_array([i, i + 1, n + i + 1, i, n + i + 1, n + i])
		_bands[n] = places
	shapes.append([_bands[n], a + b, PackedColorArray([colour])])


func flush(on: CanvasItem) -> void:
	for s in shapes:
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), s[0], s[1], s[2])
	shapes = []


## A soft line through `p`, `n` places between two points.
static func smooth(p: PackedVector2Array, n: int = 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in p.size() - 1:
		var before := p[i - 1] if i > 0 else p[0] * 2.0 - p[1]
		var after := p[i + 2] if i + 2 < p.size() else p[i + 1] * 2.0 - p[i]
		out.append(p[i])
		for k in range(1, n):
			out.append(p[i].cubic_interpolate(p[i + 1], before, after, float(k) / n))
	out.append(p[-1])
	return out

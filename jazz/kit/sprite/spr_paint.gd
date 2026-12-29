class_name SprPaint
extends RefCounted
## Small pictures from lines of text, one letter a pixel, and ground tiles whose edges are found by themselves.
##   var heart := SprPaint.texture([".r.r.", "rrrrr", ".rrr.", "..r.."], {"r": Color.RED})
## Empty: "." and " ". One drawing of two by two tiles, with an edge all round it, gives all 16 tiles.

const UP: int = 1
const RIGHT: int = 2
const DOWN: int = 4
const LEFT: int = 8


static func image(lines: PackedStringArray, key: Dictionary) -> Image:
	var wide := 1
	for line in lines:
		wide = maxi(wide, line.length())
	var out := Image.create_empty(wide, maxi(lines.size(), 1), false, Image.FORMAT_RGBA8)
	for y in lines.size():
		for x in lines[y].length():
			var c := lines[y][x]
			if c != "." and c != " ":
				if not key.has(c):
					push_error("SprPaint: the letter '%s' has no colour" % c)
					return out
				out.set_pixel(x, y, Color(key[c]))
	return out


static func texture(lines: PackedStringArray, key: Dictionary) -> ImageTexture:
	return ImageTexture.create_from_image(image(lines, key))


## A dark line round a picture, one pixel bigger on every side.
static func outlined(from: Image, line: Color) -> Image:
	var out := Image.create_empty(from.get_width() + 2, from.get_height() + 2, false, Image.FORMAT_RGBA8)
	for y in from.get_height():
		for x in from.get_width():
			if from.get_pixel(x, y).a > 0.5:
				for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]:
					out.set_pixel(x + d.x, y + d.y, line)
	out.blend_rect(from, Rect2i(Vector2i.ZERO, from.get_size()), Vector2i.ONE)
	return out


## Which neighbours are solid too: the sum of UP, RIGHT, DOWN, LEFT. solid: func(x, y) -> bool.
static func mask(solid: Callable, x: int, y: int) -> int:
	return (UP if solid.call(x, y - 1) else 0) | (RIGHT if solid.call(x + 1, y) else 0) | (DOWN if solid.call(x, y + 1) else 0) | (LEFT if solid.call(x - 1, y) else 0)


## One tile for a mask, put together from quarters of the drawing (2 x 2 tiles). Where there is no neighbour the
## quarter with the edge is taken, where there is one the quarter from the middle of the drawing.
static func tile(drawing: Image, neighbours: int) -> Image:
	var n := drawing.get_width() / 2
	var q := n / 2
	var out := Image.create_empty(n, n, false, drawing.get_format())
	for i in 4:
		var right := i % 2 == 1
		var below := i >= 2
		var beside := neighbours & (RIGHT if right else LEFT) != 0
		var over := neighbours & (DOWN if below else UP) != 0
		# Columns of the drawing in quarters: 0 left edge, 1 and 2 middle, 3 right edge. The same for rows.
		var column := (1 if right else 2) if beside else (3 if right else 0)
		var row := (1 if below else 2) if over else (3 if below else 0)
		out.blit_rect(drawing, Rect2i(column * q, row * q, q, q), Vector2i(q if right else 0, q if below else 0))
	return out


## All 16 in a square of four by four; the tile for a mask stands at coords(mask).
static func tiles16(drawing: Image) -> Image:
	var n := drawing.get_width() / 2
	var out := Image.create_empty(n * 4, n * 4, false, drawing.get_format())
	for m in 16:
		out.blit_rect(tile(drawing, m), Rect2i(0, 0, n, n), coords(m) * n)
	return out


static func coords(neighbours: int) -> Vector2i:
	return Vector2i(neighbours % 4, neighbours / 4)

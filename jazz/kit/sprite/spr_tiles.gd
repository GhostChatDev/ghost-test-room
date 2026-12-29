class_name SprTiles
extends RefCounted
## Tiles of 16 x 16 px for the six places of SprScene, in the same colours. One picture of 8 x 4 tiles for each place:
## on the left the 16 ground tiles in the order of SprPaint.coords(mask), on the right the tiles with names (NAMES).
##   var tiles := SprTiles.tile_set("castle")          for a TileMapLayer, source 0
##   layer.set_cell(at, 0, SprTiles.ground(SprPaint.mask(solid, at.x, at.y)))      layer.set_cell(at, 0, SprTiles.NAMES.ladder)

const SIZE: int = 16
const COLUMNS: int = 8
const ROWS: int = 4
const FOLDER: String = "res://kit/sprite/scenes/"
const NAMES: Dictionary = {
	"plank_left": Vector2i(4, 0), "plank": Vector2i(5, 0), "plank_right": Vector2i(6, 0), "plank_single": Vector2i(7, 0),
	"ladder_top": Vector2i(4, 1), "ladder": Vector2i(5, 1), "spikes": Vector2i(6, 1), "crate": Vector2i(7, 1),
	"deco_a": Vector2i(4, 2), "deco_b": Vector2i(5, 2), "deco_c": Vector2i(6, 2), "lamp": Vector2i(7, 2),
	"wall": Vector2i(4, 3), "wall_top": Vector2i(5, 3), "wall_window": Vector2i(6, 3), "chain": Vector2i(7, 3)}

## What differs between the places. face, light, dark, deep: the ground; cap: its upper edge from top to bottom;
## wood: planks, ladder, crate from light to dark; metal: spikes and chains.
const STYLES: Dictionary = {
	"ruins": {"body": "brick", "face": 9, "light": 10, "dark": 1, "deep": 0, "cap": [12, 11, 10], "wood": [12, 11, 13, 1], "metal": [12, 11, 10, 0], "lamp": [15, 7]},
	"jungle": {"body": "earth", "face": 12, "light": 13, "dark": 12, "deep": 0, "cap": [6, 5, 4], "wood": [14, 13, 12, 0], "metal": [11, 10, 9, 1], "lamp": [15, 7], "grass": true},
	"castle": {"body": "block", "face": 3, "light": 4, "dark": 2, "deep": 0, "cap": [6, 5, 4], "wood": [12, 11, 8, 7], "metal": [6, 5, 4, 0], "lamp": [14, 13]},
	"desert": {"body": "block", "face": 4, "light": 5, "dark": 3, "deep": 1, "cap": [7, 6, 5], "wood": [5, 13, 12, 1], "metal": [7, 13, 12, 0], "lamp": [7, 6], "drift": true},
	"factory": {"body": "plate", "face": 3, "light": 4, "dark": 2, "deep": 0, "cap": [6, 5, 4], "wood": [6, 5, 4, 1], "metal": [6, 5, 4, 0], "lamp": [12, 11], "stripes": true},
	"harbour": {"body": "brick", "face": 2, "light": 3, "dark": 1, "deep": 0, "cap": [7, 15, 14], "wood": [15, 14, 13, 0], "metal": [12, 11, 10, 0], "lamp": [8, 7]},
}
static var _pictures: Dictionary = {}


static func ground(neighbours: int) -> Vector2i:
	return SprPaint.coords(neighbours)


## The whole picture of a place: from disk if it was made, else painted now (about 20 ms).
static func texture(place: String) -> Texture2D:
	if not _pictures.has(place):
		var path := "%s%s_tiles.png" % [FOLDER, place]
		_pictures[place] = load(path) if ResourceLoader.exists(path) else ImageTexture.create_from_image(paint(place))
	return _pictures[place]


static func region(at: Vector2i) -> Rect2:
	return Rect2(at * SIZE, Vector2i(SIZE, SIZE))


## A TileSet with all tiles in source 0. Solid tiles have a full collision shape and planks one from above, on
## physics layer 0 with `collision_layer`; 0 = no shapes.
static func tile_set(place: String, collision_layer: int = 0) -> TileSet:
	var out := TileSet.new()
	out.tile_size = Vector2i(SIZE, SIZE)
	if collision_layer != 0:
		out.add_physics_layer()
		out.set_physics_layer_collision_layer(0, collision_layer)
		out.set_physics_layer_collision_mask(0, 0)
	var source := TileSetAtlasSource.new()
	source.texture = texture(place)
	source.texture_region_size = Vector2i(SIZE, SIZE)
	out.add_source(source, 0)
	for y in ROWS:
		for x in COLUMNS:
			var at := Vector2i(x, y)
			source.create_tile(at)
			var from_above := y == 0 and x >= 4
			if collision_layer != 0 and (x < 4 or from_above or at == NAMES.crate):
				var tile := source.get_tile_data(at, 0)
				var low := 0.0 if from_above else SIZE * 0.5
				tile.add_collision_polygon(0)
				tile.set_collision_polygon_points(0, 0, [Vector2(-8, -8), Vector2(8, -8), Vector2(8, low), Vector2(-8, low)])
				tile.set_collision_polygon_one_way(0, 0, from_above)
	return out


static func paint(place: String) -> Image:
	var s: Dictionary = STYLES[place]
	var colors := SprPalette.colors(place)
	var out := Image.create_empty(COLUMNS * SIZE, ROWS * SIZE, false, Image.FORMAT_RGBA8)
	out.blit_rect(SprPaint.tiles16(drawing(s).image(colors)), Rect2i(0, 0, 64, 64), Vector2i.ZERO)
	for name: String in NAMES:
		var c := SprCanvas.new(SIZE, SIZE, hash(name) % 1000)
		c.solid_sides = true
		_named(name, c, s)
		out.blit_rect(c.image(colors), Rect2i(0, 0, SIZE, SIZE), NAMES[name] * SIZE)
	return out


## The drawing of two by two tiles from which SprPaint makes the 16. What is inside comes again every 16 px.
static func drawing(s: Dictionary) -> SprCanvas:
	var body := _body(s, false)
	var c := SprCanvas.new(32, 32, 3)
	c.solid_sides = true
	for y in 32:
		for x in 32:
			c.put(x, y, body.at(x % 16, y % 16))
	var deep: int = s.deep
	c.change(24, 0, 8, 32, {s.light: s.face, s.face: s.dark}, 0.6)     # the side away from the light
	c.change(0, 26, 32, 6, {s.light: s.face, s.face: s.dark, s.dark: deep}, 0.7)
	c.rect(0, 0, 1, 32, deep)
	c.rect(31, 0, 1, 32, deep)
	c.rect(0, 31, 32, 1, deep)
	c.rect(1, 1, 1, 30, s.light)
	c.rect(30, 1, 1, 30, s.dark)
	var cap: Array = s.cap
	if s.has("grass"):
		for x in 32:
			var hang: int = 4 + [1, 3, 4, 2, 0, 2, 3, 1][x % 8]
			c.rect(x, 0, 1, hang, cap[2])
			c.rect(x, 0, 1, hang - 3, cap[1])
			c.put(x, hang, deep)
			if x % 8 in [1, 2, 6]:
				c.put(x, 0, cap[0])
			if x % 8 in [2, 5]:
				c.put(x, hang - 1, 2)
	else:
		c.rect(0, 0, 32, 1, cap[0])
		c.rect(0, 1, 32, 2, cap[1])
		c.rect(0, 3, 32, 1, cap[2])
		c.rect(0, 4, 32, 1, deep)
		for x in range(7, 32, 8):
			if not s.has("drift"):
				c.put(x, 1, cap[2])
				c.put(x, 2, cap[2])
		if s.has("drift"):
			for x in 32:
				var hang: int = [4, 5, 6, 6, 5, 4, 3, 3][x % 8]
				c.rect(x, 1, 1, hang - 1, cap[1])
				c.put(x, hang, cap[2])
				c.put(x, hang + 1, deep if x % 8 < 5 else s.dark)
		if s.has("stripes"):
			for y in range(5, 8):
				for x in 32:
					c.put(x, y, 11 if (x + y) % 8 < 4 else 0)
			c.rect(0, 8, 32, 1, 0)
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(31, 0), Vector2i(0, 31), Vector2i(31, 31)]:
		c.put(corner.x, corner.y, SprCanvas.NONE)
	return c


## 16 x 16 px that fit to themselves on every side. behind = the same stuff as a wall in the background, darker.
static func _body(s: Dictionary, behind: bool) -> SprCanvas:
	var c := SprCanvas.new(16, 16, 11)
	var face: int = s.dark if behind else s.face
	var light: int = s.face if behind else s.light
	var dark: int = s.deep if behind else s.dark
	match s.body as String:
		"brick":
			c.rect(0, 0, 16, 16, face)
			for row in 2:
				var x := 5 + row * 8
				c.rect(0, row * 8, 16, 1, light)
				c.rect(0, row * 8 + 7, 16, 1, dark)
				c.rect(x, row * 8, 1, 8, dark)
				c.rect(x + 1, row * 8 + 1, 1, 5, light)
				c.dots(x + 9, row * 8 + 4, 5, 3, dark, 0.4)
		"block":
			c.rect(0, 0, 16, 16, face)
			c.rect(0, 0, 16, 1, light)
			c.rect(0, 0, 1, 15, light)
			c.rect(0, 15, 16, 1, dark)
			c.rect(15, 0, 1, 16, dark)
			c.dots(8, 9, 7, 6, dark, 0.35)
			c.dots(1, 1, 9, 4, light, 0.3)
			for p: Vector2i in [Vector2i(4, 9), Vector2i(5, 10), Vector2i(5, 11), Vector2i(6, 12), Vector2i(11, 4), Vector2i(12, 4)]:
				c.put(p.x, p.y, dark)
				c.put(p.x + 1, p.y + 1, light if p.y > 5 else face)
		"plate":
			c.rect(0, 0, 16, 16, face)
			c.rect(0, 0, 16, 1, light)
			c.rect(0, 0, 1, 16, light)
			c.rect(0, 15, 16, 1, dark)
			c.rect(15, 0, 1, 16, dark)
			for p: Vector2i in [Vector2i(2, 2), Vector2i(12, 2), Vector2i(2, 12), Vector2i(12, 12)]:
				c.rect(p.x, p.y, 2, 2, light)
				c.put(p.x + 1, p.y + 1, dark)
			for k in 6:
				c.put(5 + k, 10 - k, light)
				c.put(6 + k, 11 - k, light)
			c.dots(6, 10, 8, 4, dark, 0.4)
		"earth":
			c.rect(0, 0, 16, 16, face)
			c.dots(0, 0, 16, 16, dark if behind else s.deep, 0.12)
			for stone: Array in [[2, 3, 5, 3], [10, 1, 4, 3], [7, 8, 6, 4], [1, 11, 4, 3], [13, 12, 4, 2]]:
				c.rect(stone[0], stone[1], stone[2], stone[3], light)
				c.rect(stone[0], stone[1] + stone[3], stone[2], 1, s.deep)
				c.put(stone[0], stone[1], face)
				c.put(stone[0] + stone[2] - 1, stone[1] + stone[3] - 1, face)
				if not behind:
					c.rect(stone[0] + 1, stone[1], 2, 1, 14)
	return c


static func _named(name: String, c: SprCanvas, s: Dictionary) -> void:
	var wood: Array = s.wood
	var metal: Array = s.metal
	match name:
		"plank_left", "plank", "plank_right", "plank_single":
			c.rect(0, 0, 16, 7, wood[1])
			c.rect(0, 0, 16, 1, wood[0])
			c.rect(0, 5, 16, 1, wood[2])
			c.rect(0, 6, 16, 1, wood[3])
			c.rect(7, 1, 1, 5, wood[2])
			c.rect(2, 3, 4, 1, wood[2])
			c.rect(10, 2, 3, 1, wood[2])
			if name in ["plank_left", "plank_single"]:
				c.rect(0, 0, 1, 7, wood[3])
				c.rect(3, 7, 3, 3, wood[2])
				c.poly([Vector2(3, 7), Vector2(8, 7), Vector2(3, 12)], wood[2])
				c.rect(2, 2, 1, 1, wood[3])
			if name in ["plank_right", "plank_single"]:
				c.rect(15, 0, 1, 7, wood[3])
				c.poly([Vector2(8, 7), Vector2(13, 7), Vector2(13, 12)], wood[3])
		"ladder", "ladder_top":
			var from := 0
			for y in range(from + (3 if name == "ladder_top" else 1), 16, 5):
				c.rect(3, y, 10, 2, wood[1])
				c.rect(3, y, 10, 1, wood[0])
				c.rect(3, y + 2, 10, 1, wood[3])
			for x: int in [2, 12]:
				c.rect(x, 0, 2, 16, wood[1])
				c.rect(x, 0, 1, 16, wood[0])
				c.rect(x + 2, 0, 1, 16, wood[3])
			if name == "ladder_top":
				c.rect(1, 0, 14, 2, wood[0])
				c.rect(1, 2, 14, 1, wood[3])
		"spikes":
			for k in 2:          # broad at the foot, one bright point: light left, dark right, a dark line round it
				for y in range(3, 16):
					var half := (y - 1) / 4
					c.rect(k * 8 + 3 - half, y, half * 2 + 2, 1, metal[3])
					c.rect(k * 8 + 4 - half, y, half, 1, metal[1])
					c.rect(k * 8 + 4, y, half, 1, metal[2])
					c.put(k * 8 + 4 - half, y, metal[0])
				c.put(k * 8 + 3, 2, metal[0])
				c.put(k * 8 + 3, 3, metal[0])
		"crate":
			c.rect(0, 0, 16, 16, wood[2])
			for y in range(3, 14, 3):
				c.rect(2, y, 12, 1, wood[3])
			for k in 10:
				c.rect(3 + k, 12 - k, 2, 1, wood[1])
			for r: Rect2i in [Rect2i(0, 0, 16, 3), Rect2i(0, 13, 16, 3), Rect2i(0, 0, 3, 16), Rect2i(13, 0, 3, 16)]:
				c.rect(r.position.x, r.position.y, r.size.x, r.size.y, wood[1])
			c.rect(0, 0, 16, 1, wood[0])
			c.rect(0, 0, 1, 16, wood[0])
			c.rect(15, 0, 1, 16, wood[3])
			c.rect(0, 15, 16, 1, wood[3])
			for p: Vector2i in [Vector2i(1, 1), Vector2i(14, 1), Vector2i(1, 14), Vector2i(14, 14)]:
				c.put(p.x, p.y, wood[3])
		"deco_a":              # what grows or lies there: grass, or small stones
			if s.has("grass"):
				for k in 8:
					var foot := Vector2(1 + k * 2, 15)
					c.rope(foot, foot + Vector2(c.rng.randf_range(-3, 3), -c.rng.randf_range(4, 11)), -1.0, s.cap[k % 3])
			else:
				for k in 4:
					c.rect(1 + k * 4, 13 + k % 2, 3, 3, s.face)
					c.rect(1 + k * 4, 13 + k % 2, 2, 1, s.cap[1])
		"deco_b":              # a larger stone
			c.poly([Vector2(1, 16), Vector2(2, 9), Vector2(6, 5), Vector2(11, 6), Vector2(15, 11), Vector2(15, 16)], s.face)
			c.poly([Vector2(1, 16), Vector2(2, 9), Vector2(6, 5), Vector2(7, 9), Vector2(5, 16)], s.light)
			c.line(Vector2(6, 5), Vector2(10, 6), s.cap[0])
			c.line(Vector2(10, 7), Vector2(9, 12), s.dark)
			c.dots(9, 10, 6, 6, s.dark, 0.6)
		"deco_c":              # a jar
			c.stamp(3, 3, ["..aaaaa...", "..bccdd...", "...bcd....", "..abccd...", ".abbccdd..", "abbbcccdd.", "abbbcccdd.", "aeeeeeeee.", "abbbcccdd.", ".bbbcccd..", ".bbccddd..", "..bccdd...", "..ddddd..."],
				{"a": wood[0], "b": wood[1], "c": wood[2], "d": wood[3], "e": s.lamp[1]})
		"lamp":
			c.rect(7, 0, 2, 4, metal[2])
			c.rect(4, 4, 8, 2, metal[1])
			c.rect(4, 4, 8, 1, metal[0])
			c.rect(5, 6, 6, 6, s.lamp[1])
			c.rect(6, 7, 4, 4, s.lamp[0])
			c.rect(4, 6, 1, 6, metal[3])
			c.rect(11, 6, 1, 6, metal[3])
			c.rect(4, 12, 8, 1, metal[2])
		"wall", "wall_top", "wall_window":
			var body := _body(s, true)
			for y in 16:
				for x in 16:
					c.put(x, y, body.at(x, y))
			if name == "wall_top":
				c.rect(0, 0, 16, 3, s.face)
				c.rect(0, 0, 16, 1, s.light)
				c.rect(0, 3, 16, 1, s.deep)
			if name == "wall_window":
				c.rect(3, 2, 10, 12, s.face)
				c.rect(3, 13, 10, 1, s.light)
				c.rect(4, 3, 8, 10, s.deep)
				c.rect(5, 4, 6, 8, s.lamp[1])
				c.rect(5, 4, 6, 3, s.lamp[0])
				c.rect(7, 3, 1, 10, s.deep)
				c.rect(4, 7, 8, 1, s.deep)
		"chain":
			for y in range(0, 16, 4):
				c.rect(7, y, 2, 1, metal[1])
				c.rect(6, y + 1, 1, 2, metal[0])
				c.rect(9, y + 1, 1, 2, metal[2])
				c.rect(7, y + 3, 2, 1, metal[2])

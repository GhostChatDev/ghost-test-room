extends TestKit
## The canvas for backgrounds, and the tiles of the six places: only palette colours, edges on the right sides, no seams.

const S: int = 16


func run() -> void:
	_canvas()
	for place: String in SprTiles.STYLES:
		_place(place)
	_tile_set()


func _canvas() -> void:
	var c := SprCanvas.new(40, 20)
	c.rect(36, 5, 8, 2, 4)
	check(c.at(39, 5) == 4 and c.at(3, 5) == 4 and c.at(4, 5) == SprCanvas.NONE, "a canvas runs round from right to left")
	c.solid_sides = true
	c.rect(36, 10, 8, 2, 4)
	check(c.at(39, 10) == 4 and c.px[10 * 40] == 0, "a tile canvas does not")
	var n := 0
	for y in 16:
		for x in 16:
			n += 1 if SprCanvas.dot(x, y, 0.5) else 0
	check(n == 128, "half of the dots at 0.5: %d of 256" % n)
	var line_of := SprCanvas.new(320, 10).hills(50, 3, 0.6)
	var top := 0
	var widest := 0
	var jump := absi(line_of[0] - line_of[319])
	for i in line_of.size():
		top = maxi(top, line_of[i])
		widest += 1 if line_of[i] == 50 else 0
	check(top == 50 and widest < 24, "hills reach their height and are not cut flat (%d px at the top)" % widest)
	check(jump <= 4, "hills meet themselves at the end: step of %d px" % jump)


func _place(place: String) -> void:
	var img := SprTiles.paint(place)
	check(img.get_size() == Vector2i(SprTiles.COLUMNS, SprTiles.ROWS) * S, "%s: 8 x 4 tiles" % place)
	check(img.get_data() == SprTiles.paint(place).get_data(), "%s: the same tiles every time" % place)
	var path := "%s%s_tiles.png" % [SprTiles.FOLDER, place]
	var kept := (load(path) as Texture2D).get_image()
	kept.convert(Image.FORMAT_RGBA8)
	check(_same(kept, img), "%s: the file on disk is what the code paints" % place)
	var colors := {}
	for c in SprPalette.colors(place):
		colors[c.to_rgba32()] = true
	var strange := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			strange += 1 if c.a > 0.0 and not colors.has(c.to_rgba32()) else 0
	check(strange == 0, "%s: only colours of its palette" % place)
	var filled := 0
	for at: Vector2i in SprTiles.NAMES.values():
		var used := img.get_region(Rect2i(at * S, Vector2i(S, S))).get_used_rect()
		filled += 1 if used.get_area() >= 40 else 0
	check(filled == SprTiles.NAMES.size(), "%s: all %d named tiles have a picture" % [place, filled])
	# The dark line stands exactly where there is no neighbour.
	var deep := SprPalette.colors(place)[SprTiles.STYLES[place].deep]
	var cap := SprPalette.colors(place)[SprTiles.STYLES[place].cap[1]]
	var wrong := 0
	for m in 16:
		var t := img.get_region(Rect2i(SprTiles.ground(m) * S, Vector2i(S, S)))
		wrong += 1 if (_share(t, Rect2i(0, 9, 1, 6), deep) > 0.9) == (m & SprPaint.LEFT != 0) else 0
		wrong += 1 if (_share(t, Rect2i(15, 9, 1, 6), deep) > 0.9) == (m & SprPaint.RIGHT != 0) else 0
		wrong += 1 if (_share(t, Rect2i(2, 15, 12, 1), deep) > 0.9) == (m & SprPaint.DOWN != 0) else 0
		wrong += 1 if (_share(t, Rect2i(2, 1, 12, 2), cap) > 0.4) == (m & SprPaint.UP != 0) else 0
	check(wrong == 0, "%s: every one of 16 ground tiles has its edges on the free sides only (%d wrong)" % [place, wrong])


func _tile_set() -> void:
	var tiles := SprTiles.tile_set("castle", 4)
	var source: TileSetAtlasSource = tiles.get_source(0)
	check(source.get_tiles_count() == 32 and tiles.tile_size == Vector2i(S, S), "a tile set has 32 tiles of 16 px")
	check(tiles.get_physics_layer_collision_layer(0) == 4, "on the wanted physics layer")
	check(source.get_tile_data(SprTiles.ground(15), 0).get_collision_polygons_count(0) == 1, "ground is solid")
	check(source.get_tile_data(SprTiles.NAMES.plank, 0).is_collision_polygon_one_way(0, 0), "a plank is solid from above only")
	check(source.get_tile_data(SprTiles.NAMES.ladder, 0).get_collision_polygons_count(0) == 0, "a ladder is not solid")
	check(SprTiles.tile_set("castle").get_physics_layers_count() == 0, "no shapes if not asked for")


func _share(t: Image, r: Rect2i, c: Color) -> float:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			n += 1 if t.get_pixel(x, y).to_rgba32() == c.to_rgba32() else 0
	return float(n) / r.get_area()


static func _same(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	if a.get_format() == b.get_format() and a.get_data() == b.get_data():
		return true
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if p.a8 != q.a8 or (p.a8 > 0 and p.to_rgba32() != q.to_rgba32()):
				return false
	return true

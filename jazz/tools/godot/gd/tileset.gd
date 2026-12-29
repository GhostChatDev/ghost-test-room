extends RefCounted
## A TileSet from a sheet, and which sign stands for which tile. Every tile that has a sign keeps it as custom data "sign".
##   signs: {"#": {"cells": "0-15", "terrain": "ground", "solid": true}, "-": {"cells": 16, "oneway": true}, "^": {"cells": [3, 2], "data": {"hurts": 1}}}
##   cells     a number along the rows from 0, [column, row], or a list "0-15" (all of them get the sign; the first is painted)
##   solid     true, or points of the shape in px of the tile from its upper left corner: a slope is [[0, 16], [16, 0], [16, 16]]
##   terrain   16 cells: number = up 1 + right 2 + down 4 + left 8, where the same ground goes on; or 9 cells: a block of 3 x 3 with its edges

const GtMakers := preload("makers.gd")
const GtThings := preload("things.gd")
const SIDES: Array[int] = [TileSet.CELL_NEIGHBOR_TOP_SIDE, TileSet.CELL_NEIGHBOR_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_LEFT_SIDE]
const STEPS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const BLOCK: Array[int] = [6, 14, 12, 7, 15, 13, 3, 11, 9]        # the sides of the nine tiles of a block
const KEYS: Array[String] = ["cells", "solid", "oneway", "terrain", "data"]

var things: GtThings
var wrong: String = ""
var notes: PackedStringArray = []
var many: int = 0


func _init(all: GtThings) -> void:
	things = all


func _no(why: String) -> GtThings.GtThing:
	if wrong == "":
		wrong = why
	return null


func make(data: Dictionary) -> GtThings.GtThing:
	var path: String = "res://" + data.sheet.trim_prefix("res://")
	var sheet := ResourceLoader.load(path) as Texture2D if ResourceLoader.exists(path) else null
	if sheet == null:
		return _no("there is no picture %s" % path)
	var size := Vector2i(int(data.size[0]), int(data.size[1]))
	var gap := int(data.gap)
	if size.x < 1 or size.y < 1 or (int(sheet.get_width()) + gap) % (size.x + gap) or (int(sheet.get_height()) + gap) % (size.y + gap):
		return _no("the sheet is %d x %d, so tiles of %d x %d%s do not fill it; asset op=slice finds the size" % [sheet.get_width(), sheet.get_height(), size.x, size.y, " with %d px between them" % gap if gap else ""])
	var grid := Vector2i((int(sheet.get_width()) + gap) / (size.x + gap), (int(sheet.get_height()) + gap) / (size.y + gap))
	var thing := things.make("TileSet")
	var out: TileSet = thing.object
	out.tile_size = size
	out.add_physics_layer()
	var bits: Variant = things.fit.value(data.layer, {"type": TYPE_INT, "hint": PROPERTY_HINT_LAYERS_2D_PHYSICS})
	if things.fit.wrong != "":
		return _no("layer: %s" % things.fit.wrong)
	out.set_physics_layer_collision_layer(0, bits)
	_data_layer(out, "sign", TYPE_STRING)
	var source: TileSetAtlasSource = things.make("TileSetAtlasSource").object
	source.texture = sheet
	source.texture_region_size = size
	source.separation = Vector2i(gap, gap)
	out.add_source(source, 0)
	var said: Dictionary[int, String] = {}
	var cells: Dictionary[String, Array] = {}
	for sign: String in data.signs:
		cells[sign] = _cells(sign, data.signs[sign], grid)
		for cell: int in cells[sign]:
			if said.has(cell):
				return _no("cell %d is \"%s\" and \"%s\"" % [cell, said[cell], sign])
			said[cell] = sign
	if wrong != "":
		return null
	var picture := sheet.get_image()
	for i in grid.x * grid.y:
		var at := Vector2i(i % grid.x, i / grid.x)
		var empty := picture != null and picture.get_region(Rect2i(at * (size + Vector2i(gap, gap)), size)).is_invisible()
		if said.has(i) or not empty and grid.x * grid.y <= 4096:
			source.create_tile(at)
			many += 1
		if said.has(i) and empty:
			notes.append("cell %d of \"%s\" is empty in the sheet" % [i, said[i]])
	for sign in cells:
		_sign(out, source, sign, data.signs[sign], cells[sign].map(func(i: int) -> Vector2i: return Vector2i(i % grid.x, i / grid.x)))
	return thing if wrong == "" else null


func _data_layer(out: TileSet, name: String, type: int) -> void:
	if out.get_custom_data_layer_by_name(name) < 0:
		out.add_custom_data_layer()
		out.set_custom_data_layer_name(out.get_custom_data_layers_count() - 1, name)
		out.set_custom_data_layer_type(out.get_custom_data_layers_count() - 1, type)


func _cells(sign: String, said: Variant, grid: Vector2i) -> Array:
	var wish: Variant = said.get("cells") if said is Dictionary else said
	for key: String in said if said is Dictionary else {}:
		if not key in KEYS:
			_no("\"%s\": there is no \"%s\"; a sign has %s" % [sign, key, ", ".join(KEYS)])
	if sign.length() != 1 or sign == "." or sign == " ":
		_no("\"%s\" can not be a sign: one letter or mark, and . and the space are empty" % sign)
	var out: Array = [int(wish[0]) + int(wish[1]) * grid.x] if wish is Array and wish.size() == 2 else GtMakers._cells(wish if wish is String else str(int(wish)) if wish is float else "").map(func(i: Variant) -> int: return int(i))
	if out.is_empty() or out.any(func(i: int) -> bool: return i < 0 or i >= grid.x * grid.y):
		_no("\"%s\": cells are a number, [column, row] or \"0-15\"; the sheet has %d x %d, 0 to %d" % [sign, grid.x, grid.y, grid.x * grid.y - 1])
	return out


func _sign(out: TileSet, source: TileSetAtlasSource, sign: String, said: Variant, at: Array) -> void:
	var how: Dictionary = said if said is Dictionary else {}
	var ground := -1
	if how.has("terrain"):
		if not at.size() in [9, 16]:
			_no("\"%s\": a terrain has 16 cells (number = up 1 + right 2 + down 4 + left 8) or 9 (a block of 3 x 3); these are %d" % [sign, at.size()])
			return
		if out.get_terrain_sets_count() == 0:
			out.add_terrain_set()
			out.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_SIDES)
		ground = out.get_terrains_count(0)
		out.add_terrain(0)
		out.set_terrain_name(0, ground, str(how.terrain))
		out.set_terrain_color(0, ground, Color.from_hsv(ground * 0.29, 0.7, 0.9))
	for i in at.size():
		var tile := source.get_tile_data(at[i], 0)
		tile.set_custom_data("sign", sign)
		for name: String in how.get("data", {}):
			var value: Variant = things.fit.value(how.data[name], {"type": TYPE_NIL})
			_data_layer(out, name, typeof(value))
			tile.set_custom_data(name, value)
		if how.get("solid", false) or how.get("oneway", false):
			_shape(tile, sign, how, out.tile_size)
		if ground >= 0:
			tile.terrain_set = 0
			tile.terrain = ground
			for side in 4:
				if (i if at.size() == 16 else BLOCK[i]) & (1 << side):
					tile.set_terrain_peering_bit(SIDES[side] as TileSet.CellNeighbor, ground)


func _shape(tile: TileData, sign: String, how: Dictionary, size: Vector2i) -> void:
	var half := Vector2(size) / 2
	var points: Array = [[0, 0], [size.x, 0], [size.x, size.y / 2 if how.get("oneway", false) else size.y], [0, size.y / 2 if how.get("oneway", false) else size.y]]
	points = how.solid if how.get("solid") is Array else points
	var shape: Variant = things.fit.value(points, {"type": TYPE_PACKED_VECTOR2_ARRAY})
	if things.fit.wrong != "" or shape.size() < 3:
		_no("\"%s\": solid is true, or at least 3 points like [[0, 16], [16, 0], [16, 16]]" % sign)
		return
	tile.add_collision_polygon(0)
	tile.set_collision_polygon_points(0, 0, Array(shape).map(func(p: Vector2) -> Vector2: return p - half))
	tile.set_collision_polygon_one_way(0, 0, how.get("oneway", false))


## Which sign is which tile: [column, row], [column, row, source] or [column, row, source, alternative].
class GtSigns:
	var wrong: String = ""
	var tiles: Dictionary[String, Array] = {}
	var grows: Dictionary[String, Vector2i] = {}      # signs whose tile joins its neighbours: [set, terrain]
	var _set: TileSet
	var _known: bool = false                          # the tiles say their sign themselves
	var _said: Dictionary[Array, String] = {}

	func _init(of_set: TileSet, legend: Dictionary) -> void:
		_set = of_set
		_known = _set.get_custom_data_layer_by_name("sign") >= 0
		for i in _set.get_source_count():
			var id := _set.get_source_id(i)
			var source := _set.get_source(id) as TileSetAtlasSource
			for k in source.get_tiles_count() if source and _known else 0:
				var at := source.get_tile_id(k)
				var sign := str(source.get_tile_data(at, 0).get_custom_data("sign"))
				if sign.length() == 1 and not tiles.has(sign):
					_take(sign, [at.x, at.y, id, 0])
		for sign: String in legend:
			var at: Variant = legend[sign]
			if at is float and _set.get_source_count():
				var first := _set.get_source(_set.get_source_id(0)) as TileSetAtlasSource
				var wide := first.get_atlas_grid_size().x if first else 1
				at = [int(at) % wide, int(at) / wide]
			if sign.length() != 1 or not at is Array or at.size() < 2 or at.size() > 4:
				wrong = "legend: \"%s\" is no sign with a tile; like {\"#\": 0, \"-\": [4, 0], \"b\": [1, 2, 1]}: a number, or column, row, source, alternative" % sign
				return
			var tile := [int(at[0]), int(at[1]), int(at[2]) if at.size() > 2 else _set.get_source_id(0), int(at[3]) if at.size() > 3 else 0]
			var from := _set.get_source(tile[2]) if _set.has_source(tile[2]) else null
			if from == null or from is TileSetAtlasSource and not from.has_tile(Vector2i(tile[0], tile[1])):
				wrong = "legend: \"%s\": the TileSet has no tile %s" % [sign, tile]
				return
			_take(sign, tile)
			_said[tile] = sign

	func _take(sign: String, tile: Array) -> void:
		tiles[sign] = tile
		grows.erase(sign)
		var source := _set.get_source(tile[2]) as TileSetAtlasSource
		var about := source.get_tile_data(Vector2i(tile[0], tile[1]), tile[3]) if source and source.has_alternative_tile(Vector2i(tile[0], tile[1]), tile[3]) else null
		if about and about.terrain_set >= 0 and about.terrain >= 0:
			grows[sign] = Vector2i(about.terrain_set, about.terrain)

	func lay(layer: TileMapLayer, cell: Vector2i, sign: String) -> void:
		layer.set_cell(cell, tiles[sign][2], Vector2i(tiles[sign][0], tiles[sign][1]), tiles[sign][3])

	func place(layer: TileMapLayer, cell: Vector2i) -> Array:
		var at := layer.get_cell_atlas_coords(cell)
		return [at.x, at.y, layer.get_cell_source_id(cell), layer.get_cell_alternative_tile(cell)]

	func of(layer: TileMapLayer, cell: Vector2i) -> String:
		var tile := place(layer, cell)
		if _said.has(tile):
			return _said[tile]
		var about := layer.get_cell_tile_data(cell)
		var sign := str(about.get_custom_data("sign")) if about and _known else ""
		return sign if sign.length() == 1 else ""

	## The tile of a ground whose sides fit best, for a place that Godot leaves empty because no tile fits.
	func nearest(layer: TileMapLayer, cell: Vector2i, ground: Vector2i, same: Array[Vector2i]) -> void:
		var best := -1
		for i in _set.get_source_count():
			var id := _set.get_source_id(i)
			var source := _set.get_source(id) as TileSetAtlasSource
			for k in source.get_tiles_count() if source else 0:
				var at := source.get_tile_id(k)
				var tile := source.get_tile_data(at, 0)
				if tile.terrain_set == ground.x and tile.terrain == ground.y:
					var right := 0
					for side in 4:
						right += int((tile.get_terrain_peering_bit(SIDES[side] as TileSet.CellNeighbor) == ground.y) == (cell + STEPS[side] in same)) if tile.is_valid_terrain_peering_bit(SIDES[side] as TileSet.CellNeighbor) else 0
					if right > best:
						best = right
						layer.set_cell(cell, id, at)

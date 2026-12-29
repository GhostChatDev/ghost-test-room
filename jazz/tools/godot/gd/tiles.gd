extends "inside.gd"
## Rooms as rows of signs, for tools/tiles.mjs. A sign belongs to a tile through the text "sign" that the tile has in its TileSet; where
## it has none, the caller says a legend.
##   {do: "paint", root, path, node, tileset, rows, at, legend, marks, joined, clear}   -> {text, ...}
##   {do: "autotile", root, path, node}      {do: "read", root, path, node, legend}      {do: "set", ...}: tileset.gd

const GtDoc := preload("doc.gd")
const GtLike := preload("like.gd")
const GtNodes := preload("nodes.gd")
const GtPlace := preload("place.gd")
const GtThings := preload("things.gd")
const GtTileSet := preload("tileset.gd")
const GtTres := preload("tres.gd")
const LETTERS: String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const EMPTY: Array[String] = [".", " "]
const MOST: int = 200000

var doc: GtDoc
var tree: GtNodes
var things: GtThings
var spot: GtNodes.GtSpot
var layer: TileMapLayer
var thing: GtThings.GtThing
var signs: GtTileSet.GtSigns
var notes: PackedStringArray = []


func work(data: Dictionary) -> Variant:
	if data.do == "set":
		return _set_make(data)
	doc = GtDoc.of(FileAccess.get_file_as_string(data.root.path_join(data.path.trim_prefix("res://"))))
	doc.path = data.path
	if doc.wrong != "":
		return no("%s can not be read: %s" % [data.path, doc.wrong])
	tree = GtNodes.new(data.root, true)
	tree.read(doc)
	things = GtThings.new(doc, ears)
	var before := Array(trial(doc.text(), "tscn")) if data.do != "read" else []
	var why := _open(data)
	var out: Variant = no(why) if why != "" else {"paint": _paint, "autotile": _autotile, "read": _read}[data.do].call(data)
	things.free_all()
	if data.do == "read" or out.has(NO):
		return out
	doc.tidy()
	out.text = GtTres.whole(doc)
	var new := Array(trial(out.text, "tscn")).filter(func(e: String) -> bool: return not e in before)
	return no("The scene would not load any more, so nothing was saved:\n%s" % "\n".join(new.slice(0, 5))) if new else out


func _set_make(data: Dictionary) -> Variant:
	things = GtThings.new(GtDoc.of("[gd_resource]\n"), ears)
	var maker := GtTileSet.new(things)
	var made := maker.make(data)
	if maker.wrong != "":
		things.free_all()
		return no(maker.wrong)
	var text := GtTres.page(things, made, data.uid)
	var new := trial(text, "tres")
	return no("The TileSet would not load, so nothing was saved:\n%s" % "\n".join(new.slice(0, 5))) if new else {"text": text, "notes": maker.notes, "tiles": maker.many}


## The layer: the one that is said, the only one there is, or a new one when a TileSet is said.
func _open(data: Dictionary) -> String:
	var layers := tree.spots.values().filter(func(s: GtNodes.GtSpot) -> bool: return s.type == "TileMapLayer")
	if data.node != "":
		spot = tree.find(data.node)
	elif layers.size() == 1:
		spot = layers[0]
	elif layers or data.tileset == "":
		return "say which TileMapLayer (node); there is: %s" % ", ".join(layers.map(func(s: GtNodes.GtSpot) -> String: return s.path)) if layers else "the scene has no TileMapLayer; say a tileset, and op paint makes one"
	var place := GtPlace.new(doc, tree, things)
	if spot == null:
		if data.tileset == "":
			return tree.wrong
		var name: String = data.node if data.node != "" else "Ground"
		var path := place._plant({"name": name.get_file(), "in": name.get_base_dir() if "/" in name else "."}, "Ground", {"type": "\"TileMapLayer\""})
		if place.wrong != "":
			return place.wrong
		spot = tree.find(path)
		notes.append("%s is a new TileMapLayer" % path)
	if spot.type != "TileMapLayer":
		return "%s is a %s, no TileMapLayer" % [spot.path, spot.type]
	if data.get("tileset", "") != "":
		place.change(spot, {"tile_set": data.tileset})
	thing = place.thing(spot)
	if place.wrong != "":
		return place.wrong
	layer = thing.object
	if layer.tile_set == null:
		return "%s has no TileSet; say one: tileset=game/tiles.tres (op set_make makes it from a sheet)" % spot.path
	signs = GtTileSet.GtSigns.new(layer.tile_set, data.get("legend", {}))
	return signs.wrong


func _store() -> void:
	var was := _raw()
	thing.lines.clear()
	var place := GtPlace.new(doc, tree, things)
	place.write(spot, thing, {"tile_map_data": was})


func _raw() -> String:
	return "PackedByteArray(\"%s\")" % Marshalls.raw_to_base64(layer.tile_map_data) if layer.get_used_cells() else ""


func _paint(data: Dictionary) -> Variant:
	var from := Vector2i(int(data.at[0]), int(data.at[1]))
	var wide := 0
	for row: String in data.rows:
		wide = maxi(wide, row.length())
	if wide * data.rows.size() > MOST:
		return no("%d x %d cells are too many at once; paint in parts with at=" % [wide, data.rows.size()])
	if data.clear:
		layer.clear()
	var found := {}
	var grown: Dictionary[Vector2i, Array] = {}       # [set, terrain] -> cells
	for y: int in data.rows.size():
		for x in data.rows[y].length():
			var sign: String = data.rows[y][x]
			var cell := from + Vector2i(x, y)
			if sign in data.marks:
				found.get_or_add(sign, []).append([cell.x, cell.y])
			if sign in data.marks or sign in EMPTY and not signs.tiles.has(sign):
				layer.erase_cell(cell)
			elif not signs.tiles.has(sign):
				return no("row %d, sign %d: there is no tile for \"%s\"; there is: %s. What is no tile (a door, the hero) goes into marks." % [y + 1, x + 1, sign, " ".join(signs.tiles.keys())])
			elif signs.grows.has(sign):
				grown.get_or_add(signs.grows[sign], []).append(cell)
			else:
				signs.lay(layer, cell, sign)
	for ground: Vector2i in grown:
		_grow(grown[ground], ground, Rect2i(from, Vector2i(wide, data.rows.size())) if data.joined else Rect2i())
	_store()
	var marks := {}
	var size := layer.tile_set.tile_size
	for sign: String in found:
		marks[sign] = found[sign].map(func(c: Array) -> Dictionary:
			var middle := layer.map_to_local(Vector2i(c[0], c[1]))
			return {"cell": c, "middle": [middle.x, middle.y], "feet": [middle.x, middle.y + size.y / 2.0]})
	return _said({"marks": marks})


func _said(more: Dictionary) -> Dictionary:
	var used := layer.get_used_rect()
	more.merge({"node": spot.path, "many": layer.get_used_cells().size(), "from": [used.position.x, used.position.y], "size": [used.size.x, used.size.y], "notes": notes})
	return more


## Ground that joins its neighbours. `whole`: what lies outside of it counts as the same ground, so a wall has no edge there.
func _grow(cells: Array, ground: Vector2i, whole: Rect2i) -> void:
	var ring: Array[Vector2i] = []
	if whole.has_area():
		for cell: Vector2i in cells:
			for step: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
				if not whole.has_point(cell + step) and layer.get_cell_source_id(cell + step) < 0 and not cell + step in ring:
					ring.append(cell + step)
	var all: Array[Vector2i] = []
	all.assign(cells)
	layer.set_cells_terrain_connect(all + ring, ground.x, ground.y, false)
	for cell in all:
		if layer.get_cell_source_id(cell) < 0:      # the set has no tile for this place: the one with the most right sides
			signs.nearest(layer, cell, ground, all + ring)
	for cell in ring:
		layer.erase_cell(cell)


func _autotile(_data: Dictionary) -> Variant:
	var grown: Dictionary[Vector2i, Array] = {}
	for cell in layer.get_used_cells():
		var tile := layer.get_cell_tile_data(cell)
		if tile and tile.terrain_set >= 0 and tile.terrain >= 0:
			grown.get_or_add(Vector2i(tile.terrain_set, tile.terrain), []).append(cell)
	if grown.is_empty():
		return no("no tile of %s belongs to a terrain; op set_make makes one: {\"#\": {\"cells\": \"0-15\", \"terrain\": \"ground\"}}" % spot.path)
	for ground in grown:
		_grow(grown[ground], ground, Rect2i())
	_store()
	return _said({"marks": {}})


func _read(_data: Dictionary) -> Variant:
	var used := layer.get_used_rect()
	var rows: PackedStringArray = []
	var new := {}
	for y in range(used.position.y, used.end.y):
		var row := ""
		for x in range(used.position.x, used.end.x):
			row += _sign(Vector2i(x, y), new)
		rows.append(row)
	return _said({"rows": rows, "legend": new, "tile": [layer.tile_set.tile_size.x, layer.tile_set.tile_size.y], "tileset": layer.tile_set.resource_path})


func _sign(cell: Vector2i, new: Dictionary) -> String:
	if layer.get_cell_source_id(cell) < 0:
		return "."
	var sign := signs.of(layer, cell)
	if sign != "":
		return sign
	var tile := signs.place(layer, cell)
	for one: String in new:
		if new[one] == tile:
			return one
	for letter in LETTERS:
		if not new.has(letter) and not signs.tiles.has(letter):
			new[letter] = tile
			return letter
	return "?"

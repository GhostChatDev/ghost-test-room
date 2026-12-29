extends "job.gd"
## What is in a picture, for tools/asset.mjs. It reads the file itself, so nothing is imported and no code of the game runs.
##   {do: "info", path}                size, colours, half see-through pixels, the empty border, and the cells of a sheet
##   {do: "palette", path, most}       the colours by how much of the picture they cover
##   {do: "slice", path, size, gap}    the cells row by row; without a size the size is found

const LEAST: int = 4                                 # px; no cell is smaller
const MOST: int = 4000000

var picture: Image
var wide: int
var high: int


func work(data: Dictionary) -> Variant:
	picture = Image.load_from_file(data.path)
	if picture == null or picture.is_empty():
		return no("Godot can not read %s as a picture" % data.path.get_file())
	picture.convert(Image.FORMAT_RGBA8)
	wide = picture.get_width()
	high = picture.get_height()
	match data.do:
		"palette": return _palette(int(data.most))
		"slice": return _slice(data)
	var out := _palette(6)
	var used := picture.get_used_rect()
	out.merge({"size": [wide, high], "border": [used.position.x, used.position.y, wide - used.end.x, high - used.end.y] if used.has_area() else null})
	out.zoom = mini(_zoom(_lines(wide, high, false)), _zoom(_lines(high, wide, true)))
	var found := _guess()
	if found.how != "":
		out.cells = found
	return out


## Of a big picture only every second, third ... pixel is counted.
func _palette(most: int) -> Dictionary:
	var pixels := picture.get_data().to_int32_array()
	var step := maxi(1, ceili(float(pixels.size()) / MOST))
	var many: Dictionary[int, int] = {}
	for i in range(0, pixels.size(), step):
		many[pixels[i]] = many.get(pixels[i], 0) + 1
	var seen := 0
	var soft := 0
	var clear := 0
	var colors: Dictionary[int, int] = {}
	for pixel in many:
		var alpha := pixel >> 24 & 255
		if alpha == 0:
			clear += many[pixel]
			continue
		seen += many[pixel]
		soft += many[pixel] if alpha < 255 else 0
		colors[pixel] = many[pixel]
	var order := colors.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return colors[a] > colors[b] or colors[a] == colors[b] and a < b)
	return {
		"many": colors.size(), "part": step, "clear": float(clear) / maxi(1, seen + clear), "soft": float(soft) / maxi(1, seen),
		"colors": order.slice(0, most).map(func(p: int) -> Array: return ["#%02x%02x%02x%s" % [p & 255, p >> 8 & 255, p >> 16 & 255, "" if p >> 24 & 255 == 255 else "%02x" % (p >> 24 & 255)], float(colors[p]) / maxi(1, seen)]),
	}


## -- cells of a sheet -----------------------------------------------------------------------------------------------------------------

func _slice(data: Dictionary) -> Variant:
	var size := Vector2i(int(data.size[0]), int(data.size[1])) if data.size else Vector2i.ZERO
	var gap := int(data.gap)
	var how := "said"
	if size == Vector2i.ZERO:
		var found := _guess()
		if found.how == "":
			return no("The picture shows no cells: nothing empty and no change of colour comes back at even steps. Say a size.")
		size = Vector2i(found.size[0], found.size[1])
		how = found.how
	if size.x < 1 or size.y < 1 or (wide + gap) % (size.x + gap) or (high + gap) % (size.y + gap):
		return no("The picture is %d x %d, so cells of %d x %d%s do not fill it." % [wide, high, size.x, size.y, " with %d px between them" % gap if gap else ""])
	var grid := Vector2i((wide + gap) / (size.x + gap), (high + gap) / (size.y + gap))
	var rows := []
	var cut: Array[int] = []                         # cells whose drawing touches the edge: the size may be wrong, or the drawing is cut
	for y in grid.y:
		var cells: Array[int] = []
		var all := Rect2i()
		var feet := {}
		for x in grid.x:
			var used := picture.get_region(Rect2i(Vector2i(x, y) * (size + Vector2i(gap, gap)), size)).get_used_rect()
			if used.has_area():
				cells.append(y * grid.x + x)
				all = all.merge(used) if all.has_area() else used
				feet[used.end.y] = true
				if used.size != size and (used.position.x == 0 or used.end.x == size.x):
					cut.append(y * grid.x + x)
		if cells:
			rows.append({"cells": cells, "box": [all.position.x, all.position.y, all.size.x, all.size.y], "feet": feet.keys()})
	return {"size": [size.x, size.y], "grid": [grid.x, grid.y], "how": how, "rows": rows, "cut": cut}


## The size of the cells: the smallest one that cuts no drawing, with something in every cell up to the last ("empty lines"). When little
## speaks for it, the colours are asked, and without them it is told as a guess ("smallest").
func _guess() -> Dictionary:
	var across := _lines(wide, high, false)
	var down := _lines(high, wide, true)
	var found := _by_empty(across, down)
	if found.how == "empty lines":
		return found
	var other := _by_colours(across, down)
	return other if other.how != "" else found


func _by_empty(across: Array[Vector3], down: Array[Vector3]) -> Dictionary:
	var x := _empty(across, wide)
	var y := _empty(down, high)
	if x.size == 0 and y.size == 0:
		return {"how": ""}
	var size := Vector2i(x.size if x.size else _other(across, wide, y.size), y.size if y.size else _other(down, high, x.size))
	var long := float(maxi(size.x, size.y)) / mini(size.x, size.y)
	if long > 4:                                     # drawings of any size, packed side by side
		return {"how": ""}
	var sure: bool = x.sure and y.sure and not x.touched and x.many * y.many > 2 and (x.size or size.x == wide) and (y.size or size.y == high) and long <= 2.5
	return {"size": [size.x, size.y], "how": "empty lines" if sure else "smallest"}


## Where all is painted, as in tiles: the smallest square on whose lines the colours change clearly more than elsewhere. Always a guess.
func _by_colours(across: Array[Vector3], down: Array[Vector3]) -> Dictionary:
	var fits: Dictionary[int, float] = {}
	var drawn := 0.0
	for line in across:
		drawn += line.z / across.size()
	for size in range(2 * LEAST, maxi(wide, high) / 2 + 1):
		if wide % size == 0 and high % size == 0 and wide * high / size / size <= 4096 and (drawn > 0.5 or maxi(wide, high) >= 8 * size):      # the outline of one drawing fits to something by chance
			var one := _change(across, wide, size)
			var two := _change(down, high, size)
			var sure := [one if wide / size > 3 else INF, two if high / size > 3 else INF]       # one or two lines may be chance: they must fit, but prove nothing
			fits[size] = sure.min() if minf(one, two) > 1.35 and sure.min() < INF else 0.0
	for size in fits:
		if fits[size] > 1.35 and fits[size] > 0.75 * float(fits.values().max()):
			return {"size": [size, size], "how": "colours"}
	return {"how": ""}


## For each column (or row), seen against the one before it: how many pixels are drawn in both, how much the colour changes, and which
## part of it is drawn.
func _lines(length: int, side: int, turned: bool) -> Array[Vector3]:
	var data := picture.get_data()
	var out: Array[Vector3] = []
	var step := maxi(1, side / 256)
	for i in length:
		var both := 0
		var change := 0
		var drawn := 0
		for k in range(0, side, step):
			var b := (i * wide + k if turned else k * wide + i) * 4
			var a := b if i == 0 else b - (wide * 4 if turned else 4)
			var seen_a := data[a + 3] > 0
			var seen_b := data[b + 3] > 0
			drawn += int(seen_b)
			both += int(seen_a and seen_b and i > 0)
			change += absi(data[a] - data[b]) + absi(data[a + 1] - data[b + 1]) + absi(data[a + 2] - data[b + 2]) if seen_a and seen_b else 200 if seen_a != seen_b else 0
		out.append(Vector3(both, change, float(drawn * step) / side))
	return out


## {size, sure, many, touched}: how many cells have something in them, and whether a drawing goes to the very edge of one. The size is 0
## when no empty line lies between two drawings.
func _empty(lines: Array[Vector3], length: int) -> Dictionary:
	if lines.any(func(line: Vector3) -> bool: return line.x > 0):        # else there are only loose dots, and every size would fit
		for size in range(LEAST, length / 2 + 1):
			var cells := _cells(lines, length, size)
			var last := cells.rfind_custom(func(c: Vector2i) -> bool: return c.y > 0)
			if last > 0 and cells.find(Vector2i.ZERO) in [-1, last + 1]:
				# The drawings of a move stand alike in their cells; blocks of tiles do not. Two halves of one drawing look like two cells
				# too: then cells twice as wide are much more alike than these.
				var spread := _spread(cells)
				var pairs := _cells(lines, length, 2 * size) if last > 2 and length % (2 * size) == 0 else cells
				return {
					"size": size, "many": last + 1, "sure": 3 * spread <= size and 2 * _spread(pairs) >= spread and last == cells.size() - 1,
					"touched": spread > 0 and cells.any(func(c: Vector2i) -> bool: return c.y == size or c.x == 0),
				}
	return {"size": 0, "sure": true, "many": 1, "touched": false}


## Nothing proves a size this way: the one of the other way if it cuts nothing, else the smallest that cuts nothing.
func _other(lines: Array[Vector3], length: int, like: int) -> int:
	for size: int in [like] + range(LEAST, length / 2 + 1):
		var cells := _cells(lines, length, size)
		if cells and cells[0].y > 0:
			return size
	return length


## Where the drawing begins and ends in each cell; (0, 0) in an empty one. [] when cells of this size would cut a drawing.
func _cells(lines: Array[Vector3], length: int, size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if length % size or range(size, length, size).any(func(i: int) -> bool: return lines[i].x > 0):
		return out
	for from in range(0, length, size):
		var drawn := range(size).filter(func(i: int) -> bool: return lines[from + i].z > 0)
		out.append(Vector2i(drawn[0], drawn[-1] + 1) if drawn else Vector2i.ZERO)
	return out


static func _spread(cells: Array[Vector2i]) -> int:
	var full := cells.filter(func(c: Vector2i) -> bool: return c.y > 0)
	var from := full.map(func(c: Vector2i) -> int: return c.x)
	var to := full.map(func(c: Vector2i) -> int: return c.y)
	return from.max() - from.min() + to.max() - to.min()


## How much more the colours change on the lines of cells of this size than between them. One row of cells has no lines, so it is good.
func _change(lines: Array[Vector3], length: int, size: int) -> float:
	var zoom := _zoom(lines)
	var here := 0.0
	var rest := 0.0
	for i in range(1, length):
		if i % size == 0:
			here += lines[i].y
		else:
			rest += lines[i].y
	var many := length / size - 1
	return INF if many == 0 else 0.0 if size % zoom else here / many / maxf(1, rest / maxi(1, (length - 1) / zoom - many))


## A picture that was made larger: its colours change only at every 2nd, 3rd, 4th ... line.
static func _zoom(lines: Array[Vector3]) -> int:
	var all := 0.0
	for line in lines:
		all += line.y
	for zoom: int in [8, 6, 5, 4, 3, 2]:
		var on := 0.0
		for i in range(0, lines.size(), zoom):
			on += lines[i].y
		if all > 0 and on > 0.98 * all:
			return zoom
	return 1

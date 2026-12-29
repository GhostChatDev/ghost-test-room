class_name ActMap
extends Node2D
## A level from lines of text. One sign is one tile:
##   #  solid      -  one-way platform      |  ladder      ^  spikes on the floor      v  spikes under a ceiling
##   %  weak wall, breaks under blows       =  moving platform (a run of = is one platform, see `ways`)
##   .  or a space: air                     letters and digits: places for the game, see spawns (P is where the hero starts)
## var map := ActMap.make(["....P...", "########"]); world.add_child(map); hero.place(map.spawn("P"))

signal broke(cell: Vector2i)

enum { AIR, SOLID, ONE_WAY, LADDER, SPIKES, SPIKES_DOWN, WEAK }
const SIGNS: Dictionary = {"#": SOLID, "-": ONE_WAY, "|": LADDER, "^": SPIKES, "v": SPIKES_DOWN, "%": WEAK, ".": AIR, " ": AIR, "=": AIR}
const LAYER_WORLD: int = 1       # physics layer value of the walls, for bodies that are not ActBody
const CHUNK: int = 24            # columns drawn as one picture, so far ones cost nothing
const WAY: Dictionary = {"by": Vector2i(64, 0), "steps": 120, "wait": 30}

var tile: int = 16
var cols: int = 0
var rows: int = 0
var cells: PackedByteArray = []
var spawns: Dictionary = {}      # letter -> Array[Vector2]: middle of the bottom edge of the tile
var movers: Array[ActSolid] = []
var weak_hp: int = 1
var hurts: Dictionary = {}       # cell -> damage a weak wall took
var colours: Dictionary = {"wall": Color("#3d4663"), "edge": Color("#8b9bc4"), "deep": Color("#2b3149"), "wood": Color("#b27a45"), "spike": Color("#d5dbe8"), "weak": Color("#6b5a6e")}
var painter: Callable = Callable()   # func(canvas: Node2D, map: ActMap, cell: Vector2i, kind: int, at: Vector2) -> bool; true: drawn
var _bodies: Array[StaticBody2D] = []
var _chunks: Array[Node2D] = []


## `ways`: one Dictionary for each run of = in reading order: {"by": Vector2i px, "steps": int, "wait": int}.
static func make(lines: Array, tile_px: int = 16, ways: Array = []) -> ActMap:
	var m := ActMap.new()
	m.tile = tile_px
	m.rows = lines.size()
	for line: String in lines:
		m.cols = maxi(m.cols, line.length())
	m.cells.resize(m.cols * m.rows)
	for y in m.rows:
		var line: String = lines[y]
		var run := 0
		for x in m.cols + 1:
			var c := line[x] if x < line.length() else "."
			if c == "=":
				run += 1
				continue
			if run > 0:
				var way: Dictionary = WAY.merged(ways[m.movers.size()] if m.movers.size() < ways.size() else {}, true)
				var plate := ActSolid.make(Rect2i((x - run) * tile_px, y * tile_px, run * tile_px, tile_px / 2), true)
				m.movers.append(plate.travel(way.by, way.steps, way.wait))
				run = 0
			if x == m.cols:
				break
			m.cells[y * m.cols + x] = SIGNS.get(c, AIR)
			if not SIGNS.has(c):
				if not m.spawns.has(c):
					m.spawns[c] = []
				m.spawns[c].append(Vector2(x * tile_px + tile_px / 2, (y + 1) * tile_px))
	return m


## What is wrong with the lines, in plain words.
static func problems(lines: Array) -> Array[String]:
	var out: Array[String] = []
	if lines.is_empty():
		return ["the level has no lines"]
	var wide: int = lines[0].length()
	var starts := 0
	for y in lines.size():
		var line: String = lines[y]
		if line.length() != wide:
			out.append("line %d has %d signs, line 1 has %d" % [y + 1, line.length(), wide])
		for x in line.length():
			var c := line[x]
			if c == "P":
				starts += 1
			elif not SIGNS.has(c) and not c.is_valid_ascii_identifier() and not c.is_valid_int():
				out.append("line %d, sign %d: nobody knows '%s'" % [y + 1, x + 1, c])
	if starts != 1:
		out.append("the hero needs one start P, there are %d" % starts)
	return out


func _enter_tree() -> void:
	ActWorld.maps.append(self)


func _exit_tree() -> void:
	ActWorld.maps.erase(self)


func _ready() -> void:
	for m in movers:
		if m.get_parent() == null:
			add_child(m)
	for i in ceili(float(cols) / CHUNK):
		var chunk := Node2D.new()
		chunk.draw.connect(_draw_chunk.bind(chunk, i))
		chunk.show_behind_parent = true
		add_child(chunk)
		_chunks.append(chunk)
	_build_bodies()


func area() -> Rect2i:
	return Rect2i(Vector2i(position), Vector2i(cols, rows) * tile)


func spawn(letter: String, n: int = 0) -> Vector2:
	var all: Array = spawns.get(letter, [])
	return position + (all[n] if n < all.size() else Vector2.ZERO)


## Air above and below the map. Its left and right end are walls, unless there are more maps to walk to.
func kind(x: int, y: int) -> int:
	if y < 0 or y >= rows:
		return AIR
	if x < 0 or x >= cols:
		return SOLID if ActWorld.maps.size() <= 1 else AIR
	return cells[y * cols + x]


func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(((p - position) / tile).floor())


func _span(r: Rect2i) -> Rect2i:
	var at := r.position - Vector2i(position)
	var a := Vector2i(floori(float(at.x) / tile), floori(float(at.y) / tile))
	var b := Vector2i(floori(float(at.x + r.size.x - 1) / tile), floori(float(at.y + r.size.y - 1) / tile))
	return Rect2i(a, b - a + Vector2i.ONE)


func solid(r: Rect2i) -> bool:
	var s := _span(r)
	for y in range(s.position.y, s.end.y):
		for x in range(s.position.x, s.end.x):
			var k := kind(x, y)
			if k == SOLID or k == WEAK:
				return true
	return false


func one_way(y: int, x0: int, x1: int) -> bool:
	var local := y - int(position.y)
	if posmod(local, tile) != 0:
		return false
	var row := local / tile
	for x in range(floori(float(x0 - int(position.x)) / tile), floori(float(x1 - 1 - int(position.x)) / tile) + 1):
		var k := kind(x, row)
		if k == ONE_WAY or (k == LADDER and kind(x, row - 1) != LADDER):
			return true
	return false


## The first cell of that kind that r touches, or (-1, -1).
func first(r: Rect2i, wanted: int) -> Vector2i:
	var s := _span(r)
	for y in range(s.position.y, s.end.y):
		for x in range(s.position.x, s.end.x):
			if kind(x, y) == wanted:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func touches(r: Rect2i, wanted: int) -> bool:
	return first(r, wanted).x >= 0


## Spikes are kind: only their inner half hurts.
func spikes(r: Rect2i) -> bool:
	var s := _span(r)
	for y in range(s.position.y, s.end.y):
		for x in range(s.position.x, s.end.x):
			var k := kind(x, y)
			if k == SPIKES or k == SPIKES_DOWN:
				var at := Vector2i(position) + Vector2i(x, y) * tile
				var core := Rect2i(at.x + 2, at.y + (tile / 2 if k == SPIKES else 0), tile - 4, tile / 2)
				if core.intersects(r):
					return true
	return false


## A blow against weak walls. Returns how many it touched.
func strike(r: Rect2i, damage: int) -> int:
	var n := 0
	var s := _span(r)
	for y in range(s.position.y, s.end.y):
		for x in range(s.position.x, s.end.x):
			if kind(x, y) == WEAK:
				n += 1
				var c := Vector2i(x, y)
				hurts[c] = int(hurts.get(c, 0)) + damage
				if hurts[c] >= weak_hp:
					change(c, AIR)
					ActJuice.burst(position + (Vector2(c) + Vector2(0.5, 0.5)) * tile, 6, colours.weak)
					broke.emit(c)
	return n


func change(c: Vector2i, to: int) -> void:
	cells[c.y * cols + c.x] = to
	_build_bodies.call_deferred()
	for i in _chunks.size():
		if absi(c.x - i * CHUNK - CHUNK / 2) <= CHUNK / 2 + 1:
			_chunks[i].queue_redraw()


## Walls for engine bodies (loose stones, rays): runs of tiles as few boxes as possible.
func _build_bodies() -> void:
	for b in _bodies:
		b.queue_free()
	_bodies.clear()
	if not is_inside_tree():
		return
	for way in 2:
		var body := StaticBody2D.new()
		body.collision_layer = LAYER_WORLD
		body.collision_mask = 0
		var open: Dictionary = {}    # (x, width) -> shape rect that may grow down
		for y in rows:
			var next: Dictionary = {}
			var x := 0
			while x < cols:
				var from := x
				while x < cols and (kind(x, y) == ONE_WAY if way == 1 else kind(x, y) in [SOLID, WEAK]):
					x += 1
				if x > from:
					var key := Vector2i(from, x - from)
					var r: Rect2i = open.get(key, Rect2i(from, y, x - from, 0)) if way == 0 else Rect2i(from, y, x - from, 0)
					r.size.y += 1
					next[key] = r
					open.erase(key)
				else:
					x += 1
			for r: Rect2i in open.values():
				_add_shape(body, r, way == 1)
			open = next
		for r: Rect2i in open.values():
			_add_shape(body, r, way == 1)
		add_child(body)
		_bodies.append(body)


func _add_shape(body: StaticBody2D, r: Rect2i, one_way_top: bool) -> void:
	var c := CollisionShape2D.new()
	var s := RectangleShape2D.new()
	s.size = Vector2(r.size) * tile
	if one_way_top:
		s.size.y = 4.0
	c.shape = s
	c.position = Vector2(r.position) * tile + s.size * 0.5
	c.one_way_collision = one_way_top
	body.add_child(c)


func _draw_chunk(canvas: Node2D, i: int) -> void:
	for y in rows:
		for x in range(i * CHUNK, mini((i + 1) * CHUNK, cols)):
			var k := kind(x, y)
			var at := Vector2(x, y) * tile
			if k == AIR or (painter.is_valid() and painter.call(canvas, self, Vector2i(x, y), k, at)):
				continue
			_draw_tile(canvas, x, y, k, at)


func _draw_tile(canvas: Node2D, x: int, y: int, k: int, at: Vector2) -> void:
	var t := float(tile)
	match k:
		SOLID, WEAK:
			var hidden := func(dx: int, dy: int) -> bool: return kind(x + dx, y + dy) in [SOLID, WEAK] or y + dy < 0 or y + dy >= rows
			var inside: bool = hidden.call(0, -1) and hidden.call(1, 0) and hidden.call(-1, 0) and hidden.call(0, 1)
			canvas.draw_rect(Rect2(at, Vector2(t, t)), colours.weak if k == WEAK else (colours.deep if inside else colours.wall))
			if k == WEAK:
				canvas.draw_polyline([at + Vector2(t * 0.6, 0), at + Vector2(t * 0.35, t * 0.4), at + Vector2(t * 0.65, t * 0.6), at + Vector2(t * 0.4, t)], colours.deep, 1.0)
			elif (x * 7 + y * 13) % 5 == 0:
				canvas.draw_rect(Rect2(at + Vector2(t * 0.25, t * 0.5), Vector2(t * 0.4, 1)), colours.deep if not inside else colours.wall)
			if not hidden.call(0, -1):
				canvas.draw_rect(Rect2(at, Vector2(t, 2)), colours.edge)
			for side: int in [-1, 1]:
				if not hidden.call(side, 0):
					canvas.draw_rect(Rect2(at + Vector2(0.0 if side < 0 else t - 1.0, 0), Vector2(1, t)), (colours.edge as Color).darkened(0.35))
		ONE_WAY:
			canvas.draw_rect(Rect2(at, Vector2(t, 4)), (colours.wood as Color).darkened(0.3))
			canvas.draw_rect(Rect2(at, Vector2(t, 2)), colours.wood)
		LADDER:
			for side: float in [3.0, t - 5.0]:
				canvas.draw_rect(Rect2(at + Vector2(side, 0), Vector2(2, t)), (colours.wood as Color).darkened(0.2))
			for rung in range(2, tile, 5):
				canvas.draw_rect(Rect2(at + Vector2(3, rung), Vector2(t - 6, 1)), colours.wood)
		SPIKES, SPIKES_DOWN:
			var n := maxi(tile / 5, 2)
			for i in n:
				var w := t / n
				var tip := 3.0 if k == SPIKES else t - 3.0
				var foot := t if k == SPIKES else 0.0
				canvas.draw_colored_polygon([at + Vector2(i * w, foot), at + Vector2((i + 0.5) * w, tip), at + Vector2((i + 1) * w, foot)], colours.spike)

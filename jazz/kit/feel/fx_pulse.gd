class_name FxPulse
extends Node2D
## Light that a great blow throws on the wall: whole stones of it are one, two or three steps brighter, nearest to the way of the blade most. One
## short flash, also while the hit holds the time. Never on solid ground, and FxFeel hangs it behind all actors, so foe and hero stay as they are.
##   pulse.flash([contact, places of the light of the blade ...], 1.0, ramp)      pulse.step() in every step

const STONE: Vector2i = Vector2i(10, 6)          # px of one, every second row is moved by half
const REACH: Array[float] = [15.0, 32.0, 54.0]   # px from the way of the blade: a stone nearer than all three gets three steps
const SEEN: Array[int] = [3, 3, 2, 2, 1, 1]      # how many of them are lit, by step; the widest goes first
const STEP: float = 0.17                         # of the second colour of the ramp, added

var tall: float = 1.0
var colour: Color = Color.WHITE
var t: int = 99
var rows: Array[Array] = []            # [stones side by side, as a Rect2i, and which of REACH]


func _init() -> void:
	material = CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


func flash(way: PackedVector2Array, how: float, ramp: PackedColorArray) -> void:
	if how <= 0.0 or way.is_empty():
		return
	colour = Color(ramp[1] * STEP * how, 1.0)
	t = 0
	rows = []
	var size := STONE * maxi(roundi(tall), 1)
	var top := INF
	var low := -INF
	for p in way:
		top = minf(top, p.y - REACH[2] * tall)
		low = maxf(low, p.y + REACH[2] * tall)
	for row in range(floori(top / size.y), ceili(low / size.y)):
		var by := posmod(row, 2) * size.x / 2
		var solid: Dictionary = {}     # stones of this row that are ground
		for k: int in [2, 1, 0]:
			for r in _near(way, (row + 0.5) * size.y, REACH[k] * tall, size.x, by):
				if k == 2 and ActWorld.solid(Rect2i(r.x * size.x + by, row * size.y, (r.y - r.x) * size.x, size.y)):
					for column in range(r.x, r.y):
						if ActWorld.solid(Rect2i(column * size.x + by, row * size.y, size.x, size.y)):
							solid[column] = true
				var from := r.x
				for column in range(r.x, r.y + 1) if not solid.is_empty() else [r.y]:
					if column == r.y or solid.has(column):
						if column > from:
							rows.append([Rect2i(from * size.x + by, row * size.y, (column - from) * size.x, size.y), k])
						from = column + 1


## Which stones of a row are nearer than `reach` to the way: from, to (not included), side by side ones together.
func _near(way: PackedVector2Array, y: float, reach: float, wide: int, by: int) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	for p in way:
		var half := reach * reach - (p.y - y) * (p.y - y)
		if half > 0.0:
			half = sqrt(half)
			all.append(Vector2i(roundi((p.x - half - by) / wide), roundi((p.x + half - by) / wide)))
	all.sort()
	var out: Array[Vector2i] = []
	for r in all:
		if not out.is_empty() and r.x <= out[-1].y:
			out[-1].y = maxi(out[-1].y, r.y)
		elif r.y > r.x:
			out.append(r)
	return out


func step() -> void:
	if t < SEEN.size():
		t += 1
		queue_redraw()


func _draw() -> void:
	for r in rows if t < SEEN.size() else []:
		if r[1] < SEEN[t]:
			draw_rect(r[0], colour)

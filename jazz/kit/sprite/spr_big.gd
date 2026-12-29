class_name SprBig
extends RefCounted
## The big things on the screen of a game: titles and counters with a shine and a line round them, health bars that
## show the loss for a moment, and pips for won rounds. All drawn on whole pixels, from _draw of any CanvasItem.

const STYLES: Dictionary = {      # from top to bottom, then the line round it
	"gold": ["#fffbd0", "#ffe06a", "#f2a93a", "#c2602c", "#3a1420"],
	"fire": ["#fff3b0", "#ffc04a", "#f0622c", "#a8243a", "#240a1c"],
	"ice": ["#ffffff", "#c4f0ff", "#62b4ec", "#2f5fb8", "#0e1638"],
	"steel": ["#ffffff", "#d0dae0", "#8a9cb0", "#4e5c78", "#12141f"],
	"venom": ["#f6ffc0", "#b8ec5a", "#4aac4a", "#1f6a58", "#0a1f24"],
	"rose": ["#fff0ee", "#ffb0b8", "#e85a8c", "#8a2c78", "#210c2c"],
}
static var _made: Dictionary = {}


## Big letters. size 2, 3 or 4 = a capital is 14, 21 or 28 px high. align as in SprFont. Gives the size drawn.
static func text(on: CanvasItem, what: String, at: Vector2, size: int = 3, style: String = "gold", align: float = 0.5, zoom: float = 1.0) -> Vector2:
	var t := picture(what, size, style)
	var s := t.get_size() * zoom
	on.draw_texture_rect(t, Rect2((at - Vector2(s.x * align, 0)).floor(), s), false)
	return s


## The same as a texture, for a sprite or a label that moves. Kept after the first time.
static func picture(what: String, size: int = 3, style: String = "gold") -> Texture2D:
	var key := "%s|%d|%s" % [what, size, style]
	if not _made.has(key):
		if _made.size() > 400:         # counters make many
			_made.clear()
		_made[key] = ImageTexture.create_from_image(_letters(what, size, style))
	return _made[key]


static func _letters(what: String, size: int, style: String) -> Image:
	var joined: PackedStringArray = []
	joined.resize(SprFont.CELL.y)
	for c in what:
		var r := SprFont.rows(c) if c != " " else PackedStringArray()
		for y in SprFont.CELL.y:
			joined[y] += (r[y] if c != " " else "...") + "."
	var w := joined[0].length()
	var h := joined.size()
	var on := PackedByteArray()
	for line in joined:
		for c in line:
			on.append(1 if c == "#" else 0)
	var pad := 2
	var big := Vector2i(w * size + pad * 2, h * size + pad * 2)
	var full := PackedByteArray()
	full.resize(big.x * big.y)
	for y in h:
		for x in w:
			_corner(on, w, h, x, y, size, full, big.x, pad)
	if size >= 3:                          # heavy strokes: as wide again by half, to the right
		var thin := full.duplicate()
		for i in full.size():
			for d in range(1, size / 2 + 1):
				if i % big.x >= d and thin[i - d] == 1:
					full[i] = 1
	var colors: Array[Color] = []
	for c: String in STYLES[style]:
		colors.append(Color(c))
	var image := Image.create_empty(big.x, big.y, false, Image.FORMAT_RGBA8)
	var top := pad + SprFont.ROOM * size
	var tall := SprFont.HEIGHT * size
	for y in big.y:
		var part := clampf(float(y - top) / (tall - 1), 0.0, 1.0)
		var band := mini(int(part * 4.0), 3)
		for x in big.x:
			var at := y * big.x + x
			if full[at] == 1:
				# A light upper edge and a dark lower edge make it stand out like metal.
				var c := band
				if y > 0 and full[at - big.x] == 0:
					c = maxi(0, band - 1)
				elif y + 1 < big.y and full[at + big.x] == 0:
					c = mini(3, band + 1)
				elif (x + y) % 2 == 0 and part * 4.0 - band < 0.3 and band > 0:
					c = band - 1                  # the bands run into each other
				image.set_pixel(x, y, colors[c])
			else:
				for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(0, -2), Vector2i(-1, -2)]:
					var q := Vector2i(x, y) + d
					if q.x >= 0 and q.y >= 0 and q.x < big.x and q.y < big.y and full[q.y * big.x + q.x] == 1:
						image.set_pixel(x, y, colors[4])
						break
	return image


## Makes one pixel `size` pixels big and cuts or fills its corners, so slanted strokes run smoothly.
static func _corner(on: PackedByteArray, w: int, h: int, x: int, y: int, size: int, full: PackedByteArray, wide: int, pad: int) -> void:
	var at := func(dx: int, dy: int) -> int:
		return on[(y + dy) * w + x + dx] if x + dx >= 0 and x + dx < w and y + dy >= 0 and y + dy < h else 0
	var me: int = at.call(0, 0)
	for sy in size:
		for sx in size:
			var dx := -1 if sx * 2 < size - 1 else 1 if sx * 2 > size - 1 else 0
			var dy := -1 if sy * 2 < size - 1 else 1 if sy * 2 > size - 1 else 0
			var value := me
			if dx != 0 and dy != 0:
				var from_corner := mini(sx, size - 1 - sx) + mini(sy, size - 1 - sy)
				var a: int = at.call(dx, 0)
				var b: int = at.call(0, dy)
				# Round where nothing touches; a bridge where two pixels meet only at their corners.
				if at.call(dx, dy) == 0 and a == b and a != me and from_corner < (maxi(1, size / 2) if me == 1 else size - 1):
					value = a
			full[(pad + y * size + sy) * wide + pad + x * size + sx] = value


## A health bar. part = what is left 0..1, lost = what was there before the blow (see Meter). from_right: it empties
## towards the right side, for the fighter on the right. colors: full, low, loss, back, frame.
static func bar(on: CanvasItem, r: Rect2, part: float, lost: float = 0.0, from_right: bool = false,
		colors: Array = [Color("#ffd84a"), Color("#f0483c"), Color("#ffffff"), Color("#3a1a2c"), Color("#fff6d8")]) -> void:
	on.draw_rect(r.grow(2), Color("#120c18"))
	on.draw_rect(r.grow(1), colors[4])
	on.draw_rect(r, colors[3])
	var now := roundf(r.size.x * clampf(part, 0.0, 1.0))
	var was := roundf(r.size.x * clampf(maxf(lost, part), 0.0, 1.0))
	var main: Color = colors[0] if part > 0.25 else colors[1]
	if was > now:
		on.draw_rect(_side(r, was, from_right), colors[2])
	if now > 0.0:
		var full := _side(r, now, from_right)
		on.draw_rect(full, main)
		if r.size.y >= 4.0:
			var low := maxf(1.0, floorf(r.size.y / 4.0))
			on.draw_rect(Rect2(full.position, Vector2(now, 1)), main.lerp(Color.WHITE, 0.6))
			on.draw_rect(Rect2(full.position.x, r.end.y - low, now, low), main.darkened(0.3).lerp(Color("#5a1040"), 0.15))


static func _side(r: Rect2, wide: float, from_right: bool) -> Rect2:
	return Rect2(r.end.x - wide if from_right else r.position.x, r.position.y, wide, r.size.y)


## Won rounds as small lamps.
static func pips(on: CanvasItem, at: Vector2, won: int, needed: int, from_right: bool = false, color: Color = Color("#ffd84a")) -> void:
	for i in needed:
		var x := at.x + (-9 * i - 7 if from_right else 9 * i)
		on.draw_rect(Rect2(x, at.y, 7, 7), Color("#120c18"))
		on.draw_rect(Rect2(x + 1, at.y + 1, 5, 5), color if i < won else Color("#4a3c50"))
		if i < won:
			on.draw_rect(Rect2(x + 1, at.y + 1, 3, 1), Color.WHITE)


## What a bar shows after a blow: `part` at once, `lost` waits and then runs after it. Call step once a step.
class Meter:
	const WAIT: int = 35           # steps the loss stays
	const RUN: float = 0.012       # of the whole bar in a step
	var part: float = 1.0
	var lost: float = 1.0
	var _wait: int = 0

	func step(value: float) -> void:
		if value < part:
			_wait = WAIT
		part = value
		lost = maxf(lost, part)
		if _wait > 0:
			_wait -= 1
		else:
			lost = move_toward(lost, part, RUN)

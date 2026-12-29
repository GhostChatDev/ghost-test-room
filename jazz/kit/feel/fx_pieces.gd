class_name FxPieces
extends Node2D
## Whoever is beaten flies apart into the blocks he is drawn of. They wait while the hit holds the time, fly along the blow, bounce, lie and are gone.
##   foe.moved.connect(func(what: String, how: Dictionary) -> void:
##       if what == "die": FxPieces.shatter(foe, how.at, how.push))
## The blocks are found in the picture he shows in that step (a Sprite2D: every SprSkin): parts with a dark line round them. A body of one
## lump breaks into uneven ones. Words of `how`: "cord": colours that only hold the blocks together, they vanish; "lie": steps they lie there;
## "fast": 1 as usual. `bounced` is for the sound of a stone that comes down.

signal bounced(at: Vector2, speed: float)

const MOST: int = 28                   # blocks; the smallest are left out
const LEAST: int = 14                  # px a block has at least
const DARK: float = 0.17               # a px darker than this is a line between blocks
const PULL: float = 0.40               # px a step and step, all of this for a body of 60 px
const HOP: float = 0.42                # of its speed a block keeps when it bounces
const HOPS: int = 4
const LIE: int = 80

var pieces: Array[Dictionary] = []     # {at, v, turn, spin, size, picture, hops}, `at` is its middle in the world
var how: Dictionary = {}
var _who: ActBody
var _from: Vector2
var _push: Vector2
var _flip: bool = false
var _tall: float = 1.0
var _left: int = -1                    # steps they still lie, from when the last one rests
var _dice := RandomNumberGenerator.new()                     # only for the picture

static var _images: Dictionary = {}    # texture -> its Image, read once


static func shatter(who: ActBody, at: Vector2, push: Vector2, words: Dictionary = {}) -> FxPieces:
	var p := FxPieces.new()
	p._who = who
	p._from = at
	p._push = push.normalized()
	p.how = words
	who.get_parent().add_child.call_deferred(p)
	return p


## Reads the picture of a sheet before it is needed, so that the great moment does not wait for it.
static func warm(texture: Texture2D) -> Image:
	if not _images.has(texture):
		var img := texture.get_image()
		if img.is_compressed():
			img.decompress()
		_images[texture] = img
	return _images[texture]


func _init() -> void:
	process_physics_priority = 84          # after the actors: they show already what everybody sees in the freeze


func _physics_process(_delta: float) -> void:
	if _who != null:
		if not is_instance_valid(_who):
			return queue_free()
		if pieces.is_empty():
			_take_apart()
		if not ActStep.running():
			return
		_who.look_body().visible = false
		_who = null
	if not ActStep.running():
		return
	for p in pieces:
		_fall(p)
	if _left < 0 and pieces.all(func(p: Dictionary) -> bool: return p.hops >= HOPS):
		_left = how.get("lie", LIE)
	_left = maxi(_left - 1, -1)
	if _left == 0 or pieces.is_empty():
		queue_free()
	queue_redraw()


func _take_apart() -> void:
	var s := _who.look_body() as Sprite2D
	if s == null or s.texture == null:
		return push_warning("FxPieces: his picture is no Sprite2D, it can't be taken apart")
	var img := warm(s.texture)
	if s.region_enabled:
		img = img.get_region(s.region_rect)
	_flip = s.flip_h
	_tall = _who.size.y / 60.0
	var fast: float = how.get("fast", 1.0) * _tall
	for b in blocks(img, how.get("cord", [])):
		var at: Vector2 = b.middle
		at.x = img.get_width() - at.x if _flip else at.x
		b.dots = s.scale.x                  # a sheet may have more than one dot in a px (SprSheet.grain)
		b.size = Vector2(b.size) * s.scale.x
		b.at = s.global_position + (s.offset + at) * s.scale
		for px in 60:                      # his edge may stand in a wall
			if _stone(b.at):
				b.at.x += signf(_from.x - b.at.x)
		var away: Vector2 = (b.at - _from).normalized()
		var light := clampf(16.0 / maxf(Vector2(b.size).length(), 1.0), 0.45, 1.3)          # a small one flies farther
		b.v = (_push * _dice.randf_range(2.5, 7.0) + away * _dice.randf_range(1.0, 4.0) + Vector2(0, -_dice.randf_range(1.0, 4.5))) * light * fast
		b.merge({"turn": 0.0, "spin": _dice.randf_range(0.02, 0.09) * (-1.0 if b.v.x < 0.0 else 1.0) * light, "hops": 0})
		pieces.append(b)


func _fall(p: Dictionary) -> void:
	if p.hops >= HOPS:
		return
	p.v.y += PULL * _tall
	if _stone(p.at + Vector2(p.v.x, 0)) and not _stone(p.at):        # a wall throws it back. Asked at the height it comes from: lower, the floor is stone too
		p.v.x *= -HOP
	else:
		p.at.x += p.v.x
	p.at.y += p.v.y
	p.turn += p.spin
	var foot := half(p)
	var under := Vector2i(roundi(p.at.x), roundi(p.at.y + foot))
	if p.v.y <= 0.0 or not (ActWorld.solid(Rect2i(under, Vector2i.ONE)) or ActWorld.one_way(under.y, under.x, under.x + 1)):
		return
	while ActWorld.solid(Rect2i(under - Vector2i(0, 1), Vector2i.ONE)) and under.y > p.at.y - foot:
		under.y -= 1
	var speed: float = p.v.y
	p.hops = p.hops + 1 if speed > 1.6 else HOPS
	p.v = Vector2(p.v.x * 0.6, -speed * HOP)
	p.spin *= -0.5 if _dice.randf() < 0.3 else 0.7
	if p.hops >= HOPS:                     # it comes to rest on one of its sides
		p.turn = roundf(p.turn / (PI / 2.0)) * PI / 2.0
	p.at.y = under.y - half(p)
	bounced.emit(p.at, speed)


static func _stone(at: Vector2) -> bool:
	return ActWorld.solid(Rect2i(Vector2i(at.round()), Vector2i.ONE))


## px from its middle to its lowest corner, less the corners that no stone has.
static func half(p: Dictionary) -> float:
	return (absf(p.size.x * sin(p.turn)) + absf(p.size.y * cos(p.turn))) * 0.5 - 0.15 * absf(sin(2.0 * p.turn)) * minf(p.size.x, p.size.y)


func _draw() -> void:
	if _who != null or (_left >= 0 and _left < 16 and _left % 4 < 2):
		return
	for p in pieces:
		draw_set_transform((p.at as Vector2).round(), snappedf(p.turn, PI / 16.0), Vector2(-1.0 if _flip else 1.0, 1.0) * p.dots)
		draw_texture(p.picture, -(p.picture.get_size() * 0.5).floor())
	draw_set_transform(Vector2.ZERO)


## The blocks of a picture: [{"picture": Texture2D, "size": Vector2i, "middle": Vector2 in the picture}], the big ones first.
static func blocks(img: Image, cord: Array = []) -> Array[Dictionary]:
	var wide := img.get_width()
	var high := img.get_height()
	var of := PackedInt32Array()           # 0 nothing, -1 line, -2 stone nobody has asked yet, else the number of its block
	of.resize(wide * high)
	for y in high:
		for x in wide:
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and not cord.any(func(k: Color) -> bool: return absf(k.r - c.r) + absf(k.g - c.g) + absf(k.b - c.b) < 0.02):
				of[y * wide + x] = -1 if c.get_luminance() < DARK else -2
	var parts: Array[PackedInt32Array] = []
	for i in of.size():
		if of[i] == -2:
			var part := _flood(of, i, parts.size() + 1, wide, high)
			parts.append(part)
	parts.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return a.size() > b.size())
	if parts.size() < 3 and not parts.is_empty():
		parts = _crack(parts, wide)
	parts = parts.slice(0, MOST).filter(func(p: PackedInt32Array) -> bool: return p.size() >= LEAST)
	of.fill(0)
	for n in parts.size():
		for i in parts[n]:
			of[i] = n + 1
	for ring in 2:                         # each takes the dark line round it along
		for n in parts.size():
			for i in parts[n].duplicate():
				for by: int in [1, -1, wide, -wide]:
					var j: int = i + by
					if j >= 0 and j < of.size() and of[j] == 0 and absi(j % wide - i % wide) <= 1 and img.get_pixel(j % wide, j / wide).a > 0.5 and img.get_pixel(j % wide, j / wide).get_luminance() < DARK:
						of[j] = n + 1
						parts[n].append(j)
	var out: Array[Dictionary] = []
	for part in parts:
		var box := Rect2i(part[0] % wide, part[0] / wide, 1, 1)
		for i in part:
			box = box.expand(Vector2i(i % wide, i / wide)).expand(Vector2i(i % wide + 1, i / wide + 1))
		var own := Image.create_empty(box.size.x, box.size.y, false, Image.FORMAT_RGBA8)
		for i in part:
			own.set_pixel(i % wide - box.position.x, i / wide - box.position.y, img.get_pixel(i % wide, i / wide))
		out.append({"picture": ImageTexture.create_from_image(own), "size": box.size, "middle": Vector2(box.position) + Vector2(box.size) * 0.5})
	return out


static func _flood(of: PackedInt32Array, start: int, number: int, wide: int, high: int) -> PackedInt32Array:
	var part := PackedInt32Array([start])
	of[start] = number
	var i := 0
	while i < part.size():
		var x := part[i] % wide
		var y := part[i] / wide
		for to: Vector2i in [Vector2i(x + 1, y), Vector2i(x - 1, y), Vector2i(x, y + 1), Vector2i(x, y - 1)]:
			if to.x >= 0 and to.y >= 0 and to.x < wide and to.y < high and of[to.y * wide + to.x] == -2:
				of[to.y * wide + to.x] = number
				part.append(to.y * wide + to.x)
		i += 1
	return part


## One lump, broken: every px goes to the nearest of some places that lie unevenly.
static func _crack(parts: Array[PackedInt32Array], wide: int) -> Array[PackedInt32Array]:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var out: Array[PackedInt32Array] = []
	for part in parts:
		var seeds: Array[Vector2] = []
		for k in clampi(part.size() / 110, 2, 18):
			var i := part[dice.randi() % part.size()]
			seeds.append(Vector2(i % wide, i / wide))
		var cells: Array[PackedInt32Array] = []
		cells.resize(seeds.size())
		for i in part:
			var best := 0
			for k in seeds.size():
				if seeds[k].distance_squared_to(Vector2(i % wide, i / wide)) < seeds[best].distance_squared_to(Vector2(i % wide, i / wide)):
					best = k
			cells[best].append(i)
		out.append_array(cells)
	return out

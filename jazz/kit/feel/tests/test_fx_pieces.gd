extends TestKit
## Whoever is beaten flies apart into the blocks he is drawn of: FxPieces finds them in his picture, they fall, bounce and are gone.

const FLOOR: float = 320.0


func run() -> void:
	await frames(2)
	_found()
	await _fall()
	await _wall()


## Three stones with dark lines, held together by a bright cord; and a man of one lump.
func _picture(stones: bool) -> Image:
	var img := Image.create_empty(40, 60, false, Image.FORMAT_RGBA8)
	for i in 3:
		if stones:
			img.fill_rect(Rect2i(4, i * 20, 30, 18), Color("#150a1e"))
			img.fill_rect(Rect2i(6, i * 20 + 2, 26, 14), Color("#786a86"))
			img.fill_rect(Rect2i(18, i * 20 + 16, 3, 6), Color("#ffb94a"))
	if not stones:
		img.fill_rect(Rect2i(10, 0, 20, 60), Color("#cc3329"))
	return img


func _found() -> void:
	var stones := FxPieces.blocks(_picture(true), [Color("#ffb94a")])
	check(stones.size() == 3, "three stones on a cord are three blocks: %d" % stones.size())
	check(stones.all(func(b: Dictionary) -> bool: return b.size == Vector2i(30, 18)), "each with its dark line: %s" % [stones.map(func(b: Dictionary) -> Vector2i: return b.size)])
	check(stones.any(func(b: Dictionary) -> bool: return b.middle == Vector2(19, 29)), "and each where it is in the picture")
	var lump := FxPieces.blocks(_picture(false))
	check(lump.size() >= 5 and lump.size() <= FxPieces.MOST, "a man of one lump breaks too, into %d" % lump.size())


func _fall() -> void:
	var map := ActMap.make(range(20).map(func(_i: int) -> String: return ".".repeat(40)) + ["#".repeat(40)])
	root.add_child(map)
	var foe := ActFoe.make("walker", {"hp": 1, "size": Vector2i(30, 60)})
	root.add_child(foe)
	foe.place(Vector2(300, FLOOR))
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(_picture(true))
	sprite.centered = false
	sprite.offset = Vector2(-20, -60)
	foe.set_skin(sprite)
	var p := FxPieces.shatter(foe, Vector2(290, 290), Vector2(1, -0.4), {"cord": [Color("#ffb94a")]})
	ActStep.freeze(5)
	await frames(4)
	check(p.pieces.size() == 3 and sprite.visible, "from the picture he shows: 3 blocks; while the time stands still he is seen whole")
	var from: Vector2 = p.pieces.filter(func(b: Dictionary) -> bool: return b.middle.y == 29)[0].at if p.pieces.size() == 3 else Vector2.ZERO
	check(from == Vector2(299, 289), "they begin where they were: %s" % from)
	await frames(3)
	check(not sprite.visible, "then he is gone")
	var hops := 0
	var low := 0.0
	for i in 80:
		await frames(1)
		hops = maxi(hops, p.pieces[0].hops)
		for b: Dictionary in p.pieces:
			low = maxf(low, b.at.y)
	var far: Array = p.pieces.map(func(b: Dictionary) -> int: return int(b.at.x - from.x))
	check(far.reduce(func(sum: int, d: int) -> int: return sum + d, 0) > 60, "they fly along the blow: %s px" % [far])
	check(hops >= 2, "and bounce: %d times" % hops)
	check(low <= FLOOR, "none sinks into the floor: %.1f" % low)
	await frames(FxPieces.LIE + 60)
	check(not is_instance_valid(p), "then nothing is left of them")
	foe.free()
	map.free()


## Beaten at a wall: no block hangs in it, all come down on the floor in front of it.
func _wall() -> void:
	var map := ActMap.make(range(20).map(func(_i: int) -> String: return ".".repeat(20) + "#".repeat(20)) + ["#".repeat(40)])
	root.add_child(map)
	var foe := ActFoe.make("walker", {"hp": 1, "size": Vector2i(30, 60)})
	root.add_child(foe)
	foe.place(Vector2(300, FLOOR))
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(_picture(false))
	sprite.centered = false
	sprite.offset = Vector2(6, -60)
	foe.set_skin(sprite)
	var throws: Array[FxPieces] = []       # many throws, each with dice of its own that fall the same way in every run
	for k: int in range(36) + [131, 158, 418, 666, 819]:      # these five once left a stone in the wall
		throws.append(FxPieces.shatter(foe, Vector2(290, 290), Vector2(1, -0.4), {"lie": 300}))
		throws[-1]._dice.seed = k
	await frames(120)
	var all: Array = throws.reduce(func(sum: Array, p: FxPieces) -> Array: return sum + p.pieces, [])
	var hang: Array = all.filter(func(b: Dictionary) -> bool: return b.at.x > 320.0 or b.at.y < FLOOR - 25.0).map(func(b: Dictionary) -> Vector2: return b.at.round())
	check(all.size() >= 200 and hang.is_empty(), "at a wall all %d blocks come down in front of it, these do not: %s" % [all.size(), hang])
	for p in throws:
		p.queue_free()
	foe.free()
	map.free()

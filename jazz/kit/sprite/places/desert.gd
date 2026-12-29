extends RefCounted
## A desert that covers an old city. Colours: palette "desert".

const LAYERS: Array = [["sky", 0.0], ["far", 0.12], ["mid", 0.35], ["near", 0.65]]


static func paint(layer: String, c: SprCanvas) -> void:
	match layer:
		"sky": _sky(c)
		"far": _far(c)
		"mid": _mid(c)
		"near": _near(c)


static func _sky(c: SprCanvas) -> void:
	c.sky(0, int(c.h * 0.74), [8, 9, 9, 10, 11, 7], 0.3)
	c.rect(0, int(c.h * 0.74), c.w, c.h, 7)
	var sun := Vector2(c.w * 0.24, c.h * 0.25)
	c.glow(sun.x, sun.y, 40, 11, 0.9)
	c.disc(sun.x, sun.y, 15, 11)
	c.disc(sun.x, sun.y, 13, 7)
	for i in 8:
		var x := c.rng.randi() % c.w
		var y := int(c.h * (0.12 + 0.065 * i))
		var long := c.rng.randi_range(36, 110)
		for k in long:
			var thick := roundi(sin(PI * k / long) * (1.6 + 1.4 * sin(k * 0.13 + i)))
			if thick > 0:
				c.rect(x + k, y - thick, 1, thick, 11 if i < 5 else 7)
				c.put(x + k, y, 10)


static func _far(c: SprCanvas) -> void:
	var ground := int(c.h * 0.72)
	for i in 5:           # table mountains with layers of rock
		var mid := c.w * (0.09 + 0.205 * i) + c.rng.randf_range(-9, 9)
		var high: float = c.h * [0.40, 0.24, 0.33, 0.18, 0.36][i]
		var half: float = [44, 30, 26, 38, 33][i]
		for y in range(int(ground - high), ground + 2):
			var down: float = (y - ground + high) / high
			var skirt: float = half * (0.62 if down < 0.42 else 0.62 + pow((down - 0.42) / 0.58, 1.5) * 0.75)
			var a := int(mid - skirt + sin(y * 0.8 + i) * 1.7)
			var b := int(mid + skirt + sin(y * 0.6) * 1.7)
			var layer := int(down * 11.0 + sin(i) * 2.0)
			for x in range(a, b):
				var side := float(x - a) / maxf(b - a, 1.0)
				var groove: bool = sin(x * 0.55 + sin(y * 0.11) * 1.3) > 0.55 and down > 0.03
				var tone := 5 if side < 0.36 else 13
				if layer % 4 == 1:
					tone = 4 if side < 0.36 else 12
				if groove or side > 0.9:
					tone = 13 if tone == 5 else 12
				c.put(x, y, tone)
			if y - int(ground - high) < 2:
				c.rect(a, y, b - a, 1, 6)
	c.fill_hills(int(c.h * 0.77), c.hills(c.h * 0.07, 3, 0.3), 5, 6)
	c.change(0, int(c.h * 0.55), c.w, c.h, {13: 5, 12: 13}, 0.35)


## A dune: a sharp winding crest, light on the side of the sun, wind lines on it.
static func _dune(c: SprCanvas, mid: float, base: float, high: float, half: float, colors: Array) -> void:
	for x in range(int(mid - half), int(mid + half)):
		var u := clampf((x - mid) / half, -1.0, 1.0)
		var top := base - high * pow(1.0 - absf(u), 1.35 if u < 0.0 else 0.8)
		for y in range(int(top), c.h):
			var split := mid + sin((y - base + high) * 0.055) * high * 0.33 + (y - base + high) * 0.35       # where the light ends
			var lit := x < split
			var c1: int = colors[1] if lit else colors[2]
			if lit and SprCanvas.dot(x, y, clampf((split - x) / 34.0 - 0.15, 0.0, 0.85)):
				c1 = colors[0]
			elif not lit and SprCanvas.dot(x, y, clampf((x - split) / 46.0, 0.0, 0.9)):
				c1 = colors[3]
			if lit and int(y + sin(x * 0.13) * 2.6 + x * 0.12) % 9 == 0 and y - top > 5:
				c1 = colors[2] if (x / 5) % 4 else colors[1]
			c.put(x, y, c1)
		c.put(x, int(top), 7 if u < 0.05 else colors[1])


static func _mid(c: SprCanvas) -> void:
	for i in 4:           # columns of a temple; some have fallen
		var x := int(c.w * 0.40) + i * 23
		var high := int(c.h * [0.42, 0.42, 0.25, 0.36][i])
		var top := int(c.h * 0.84) - high
		c.tube(x, top, 12, c.h - top, [6, 5, 13, 13, 12, 1])
		for y in range(top + 12, c.h, 13):
			c.rect(x, y, 12, 1, 12)
		for f: int in [3, 6, 9]:
			c.change(x + f, top + 6, 1, c.h, {6: 5, 5: 13, 13: 12, 12: 1})
		if i < 2 or i == 3:
			c.rect(x - 3, top - 5, 18, 5, 13)
			c.rect(x - 3, top - 5, 18, 1, 7)
			c.rect(x + 11, top - 4, 4, 4, 12)
		else:
			c.stamp(x, top - 3, ["....##......", ".######..#..", "##########.#"], {"#": 13})
	var beam := int(c.h * 0.42)
	c.rect(int(c.w * 0.40) - 6, beam - 14, 47, 10, 13)
	c.rect(int(c.w * 0.40) - 6, beam - 14, 47, 1, 7)
	c.rect(int(c.w * 0.40) - 6, beam - 6, 47, 2, 12)
	for k in 7:
		c.rect(int(c.w * 0.40) - 2 + k * 6, beam - 11, 3, 4, 12)
	# A stone face, up to its chin in sand.
	var head := Vector2(c.w * 0.79, c.h * 0.60)
	c.poly([head + Vector2(-37, 30), head + Vector2(-33, -6), head + Vector2(-26, -32), head + Vector2(-9, -44), head + Vector2(10, -44),
		head + Vector2(27, -32), head + Vector2(34, -6), head + Vector2(38, 30), head + Vector2(38, 60), head + Vector2(-37, 60)], 5)
	for k in range(-36, 40, 4):          # the folds of its headcloth
		c.change(int(head.x) + k, int(head.y) - 44, 2, 110, {5: 13})
	c.rect(int(head.x) - 21, int(head.y) - 17, 42, 34, 5)
	c.disc(head.x, head.y + 13, 21, 5, 0.95)
	c.rect(int(head.x) - 22, int(head.y) - 21, 44, 5, 13)
	c.rect(int(head.x) - 22, int(head.y) - 22, 44, 1, 6)
	c.disc(head.x, head.y - 22, 4, 6)
	for side: int in [-15, 5]:
		c.rect(int(head.x) + side, int(head.y) - 8, 11, 2, 12)
		c.rect(int(head.x) + side + 1, int(head.y) - 2, 9, 4, 1)
		c.rect(int(head.x) + side + 4, int(head.y) - 2, 3, 3, 7)
		c.rect(int(head.x) + side, int(head.y) + 2, 11, 1, 13)
	c.poly([head + Vector2(-2, -7), head + Vector2(-5, 13), head + Vector2(6, 13), head + Vector2(3, -7)], 6)
	c.rect(int(head.x) + 2, int(head.y) - 6, 3, 18, 13)
	c.rect(int(head.x) - 5, int(head.y) + 13, 11, 2, 12)
	c.rect(int(head.x) - 8, int(head.y) + 19, 16, 2, 13)
	c.rect(int(head.x) - 9, int(head.y) + 21, 18, 1, 1)
	c.rect(int(head.x) - 7, int(head.y) + 22, 14, 3, 13)
	c.change(int(head.x) + 11, int(head.y) - 46, 40, 120, {13: 12, 5: 13, 6: 5})
	c.change(int(head.x) + 6, int(head.y) - 46, 5, 120, {13: 12, 5: 13, 6: 5}, 0.5)
	c.line(head + Vector2(10, -40), head + Vector2(5, -20), 12)
	c.line(head + Vector2(5, -20), head + Vector2(12, -9), 12)
	for d: Array in [[0.12, 0.30, 0.17], [0.62, 0.26, 0.15], [0.94, 0.33, 0.16], [0.36, 0.20, 0.13], [0.80, 0.16, 0.12]]:
		_dune(c, d[0] * c.w, c.h * 1.02, d[1] * c.h, d[2] * c.w, [6, 5, 4, 3])
	c.fill_hills(c.h, c.hills(c.h * 0.05, 5, 0.3), 5, 6)


static func _cactus(c: SprCanvas, x: int, y: int, high: int) -> void:
	var colors := [15, 14, 14, 8]
	c.tube(x, y - high, 7, high, colors)
	c.disc(x + 3.5, y - high + 1, 3.5, 14)
	c.rect(x + 1, y - high - 1, 3, 2, 15)
	for arm: Vector3 in [Vector3(-9, 0.45, 13), Vector3(10, 0.62, 18)]:
		var ay := y - int(high * arm.y)
		c.tube(mini(x + int(arm.x), x + 3), ay, absi(int(arm.x)) + 3, 5, [15, 14, 8], true)
		c.tube(x + int(arm.x), ay - int(arm.z) + 5, 5, int(arm.z), colors)
		c.rect(x + int(arm.x) + 1, ay - int(arm.z) + 4, 3, 1, 15)
	for k in range(4, high, 5):
		c.put(x + 2 + k % 3, y - k, 7)
	c.stamp(x + 1, y - high - 4, [".a.a.", "aabaa", ".aaa."], {"a": 3, "b": 6})


static func _near(c: SprCanvas) -> void:
	for i in 4:
		_dune(c, c.w * (0.14 + 0.26 * i), c.h * 1.05, c.h * (0.17 + 0.05 * (i % 2)), c.w * 0.18, [4, 4, 3, 2])
	c.fill_hills(c.h, c.hills(c.h * 0.05, 4, 0.4), 3, 4)
	for i in 4:
		_cactus(c, int(c.w * (0.09 + 0.24 * i)), c.h - 6, [44, 62, 36, 53][i])
	for i in 5:            # dark rocks
		var p := Vector2(c.w * (0.18 + 0.2 * i), c.h + 2)
		var s := c.rng.randf_range(15, 28)
		c.poly([p + Vector2(-s, 0), p + Vector2(-s * 0.7, -s * 0.7), p + Vector2(-s * 0.1, -s), p + Vector2(s * 0.5, -s * 0.8), p + Vector2(s, 0)], 1)
		c.poly([p + Vector2(-s, 0), p + Vector2(-s * 0.7, -s * 0.7), p + Vector2(-s * 0.1, -s), p + Vector2(-s * 0.3, -s * 0.3), p + Vector2(-s * 0.5, 0)], 2)
		c.line(p + Vector2(-s * 0.7, -s * 0.7), p + Vector2(-s * 0.1, -s), 4)
		c.line(p + Vector2(-s * 0.1, -s), p + Vector2(s * 0.5, -s * 0.8), 3)
	var bones := Vector2(c.w * 0.47, c.h - 5)       # what is left of something large
	c.rope(bones + Vector2(2, -17), bones + Vector2(58, -8), -11, 7, 3)
	for k in 6:
		var from := bones + Vector2(7 + k * 8, -17 - sin(PI * (k + 1.5) / 7.0) * 9)
		var low := bones + Vector2(12 + k * 8, -4)
		for i in 9:           # a rib bends out and comes back
			var t := i / 8.0
			var q := from.lerp(low, t) + Vector2(-9.0 * sin(PI * t), 0)
			c.rect(int(q.x), int(q.y), 2, 4, 7)
			c.rect(int(q.x) + 2, int(q.y), 1, 4, 5)
	c.disc(bones.x + 64, bones.y - 5, 9, 7, 0.8)
	c.disc(bones.x + 66, bones.y - 7, 2.5, 1)
	c.poly([bones + Vector2(68, -8), bones + Vector2(84, -2), bones + Vector2(82, 3), bones + Vector2(66, 2)], 7)
	c.rope(bones + Vector2(60, -11), bones + Vector2(50, -24), 4, 5, 2)
	for k in 5:
		c.rect(int(bones.x) + 71 + k * 3, int(bones.y) + 2, 1, 2, 1)

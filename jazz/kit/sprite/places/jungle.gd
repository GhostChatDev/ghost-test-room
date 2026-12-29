extends RefCounted
## A wet jungle with an old temple in it. Colours: palette "jungle".

const LAYERS: Array = [["sky", 0.0], ["far", 0.12], ["mid", 0.35], ["near", 0.65]]


static func paint(layer: String, c: SprCanvas) -> void:
	match layer:
		"sky": _sky(c)
		"far": _far(c)
		"mid": _mid(c)
		"near": _near(c)


static func _sky(c: SprCanvas) -> void:
	c.sky(0, int(c.h * 0.8), [9, 10, 11, 7], 0.3)
	c.rect(0, int(c.h * 0.8), c.w, c.h, 7)
	for i in 5:         # clouds as heaps of balls
		var x := c.w * (0.1 + 0.22 * i)
		var y := c.h * (0.12 + 0.07 * (i * 2 % 3))
		for k in 7:
			var r := 5.0 + 6.0 * sin(PI * (k + 0.7) / 7.0)
			c.disc(x + k * 7 - 20, y - r * 0.4 + 2, r + 1.0, 11, 0.7)
		for k in 7:
			var r := 5.0 + 6.0 * sin(PI * (k + 0.7) / 7.0)
			c.disc(x + k * 7 - 21, y - r * 0.4, r - 1.0, 7, 0.65)
	var ridge := c.hills(c.h * 0.34, 2, 0.55)
	c.fill_hills(int(c.h * 0.74), ridge, 10)
	for x in c.w:        # rock faces: light where the ridge climbs to the right
		var up := ridge[(x + 3) % c.w] - ridge[x]
		if up > 0:
			c.dots(x, int(c.h * 0.74) - ridge[x], 1, 9 + up * 7, 11, 0.6)
	c.fill_hills(int(c.h * 0.80), c.hills(c.h * 0.2, 3, 0.5), 9, 10)


static func _far(c: SprCanvas) -> void:
	# The temple: steps up to a dark door, one stair in the middle.
	for t in 2:
		var mid := int(c.w * (0.27 + 0.5 * t))
		var base := int(c.h * 0.86)
		var size := 1.0 if t == 0 else 0.7
		for step in 7:
			var half := int((66 - step * 8) * size)
			var high := int(11 * size)
			var y := base - (step + 1) * high
			c.rect(mid - half, y, half * 2, high, 9)
			c.rect(mid - half, y, half * 2, 1, 11)
			c.rect(mid - half, y + 1, half * 2, 1, 10)
			c.dots(mid + half / 3, y + 2, half * 2 / 3, high - 2, 8, 0.6)
			c.rect(mid + half - 3, y + 1, 3, high - 1, 8)
			for k in range(mid - half + 5, mid + half - 4, 9):
				c.rect(k + (step % 2) * 4, y + 3, 1, high - 4, 8)
		var top := base - 7 * int(11 * size)
		var half := int(12 * size)
		c.rect(mid - half, top - 15, half * 2, 15, 9)
		c.rect(mid - half - 3, top - 19, half * 2 + 6, 4, 10)
		c.rect(mid - half - 3, top - 19, half * 2 + 6, 1, 11)
		c.rect(mid - 5, top - 11, 9, 11, 1)
		for y in range(top, base):
			c.rect(mid - 7, y, 13, 1, 10 if (y - top) % 3 else 8)
			c.put(mid - 8, y, 11)
			c.put(mid + 6, y, 8)
	for i in 26:
		c.leaves(i * c.w / 26.0 + c.rng.randf_range(-6, 6), c.h * 0.86 + c.rng.randf_range(-5, 5), 21, 13, [8, 9, 9, 10], 5.0, 0.7)
	c.rect(0, int(c.h * 0.88), c.w, c.h, 8)
	for i in 7:      # palms above the roof of leaves
		var foot := Vector2(c.w * (0.05 + i * 0.145), c.h * 0.88)
		var crown := foot + Vector2(c.rng.randf_range(-12, 12), -c.h * c.rng.randf_range(0.30, 0.46))
		c.rope(foot, crown, 1.5, 8, 2)
		for k in 9:
			var a := PI + PI * k / 8.0
			var tip := crown + Vector2(cos(a) * 21, sin(a) * 15 + 9)
			c.rope(crown, tip, -3.0, 8 if k % 2 else 9, 2)
	c.change(0, int(c.h * 0.72), c.w, c.h, {8: 9, 9: 10}, 0.3)


static func _trunk(c: SprCanvas, x: int, wide: int, colors: Array) -> void:
	for y in c.h:
		var root := maxf(0.0, y - c.h * 0.8) / (c.h * 0.2)
		var grow := int(root * root * wide * 0.6)
		var lean := int(sin(y * 0.02 + x) * 3.0)
		var from := x + lean - grow
		var full := wide + grow * 2
		for k in full:
			var v := (k + 0.5) / full * colors.size() + sin(y * 0.09 + k * 0.8) * 0.35
			var band := clampi(int(v), 0, colors.size() - 1)
			var next := mini(band + 1, colors.size() - 1)
			c.put(from + k, y, colors[next] if SprCanvas.dot(from + k, y, clampf(v - band - 0.4, 0.0, 1.0)) else colors[band])
	for k in 9:       # bark
		var y := c.rng.randi_range(0, c.h)
		c.rect(x + c.rng.randi_range(2, wide - 5), y, 1, c.rng.randi_range(5, 14), colors[-1])


static func _mid(c: SprCanvas) -> void:
	for i in 7:
		_trunk(c, int(c.w * (0.04 + i / 7.0 + c.rng.randf_range(-0.025, 0.025))), c.rng.randi_range(11, 21), [3, 2, 1, 1])
	for i in 9:       # vines
		var a := Vector2(c.w * i / 9.0, -4)
		c.rope(a, a + Vector2(c.w / 9.0, 0), c.h * c.rng.randf_range(0.08, 0.17), 1, 2)
		c.rope(a, a + Vector2(c.w / 9.0, 0), c.h * 0.10, 2)
	for i in 14:      # the roof of leaves
		c.leaves(i * c.w / 14.0, c.h * 0.02 + c.rng.randf_range(-3, 7), 31, c.h * c.rng.randf_range(0.10, 0.19), [1, 2, 3, 4], 5.5)
	for i in 14:
		var x := c.rng.randi() % c.w
		var y := int(c.h * 0.13)
		for k in c.rng.randi_range(9, int(c.h * 0.32)):
			c.put(x + int(sin(k * 0.12) * 1.5), y + k, 2)
			if k % 4 == 0:
				c.rect(x - 1 + (k / 4 % 2) * 2, y + k, 2, 2, 3 if k % 8 else 4)
	for i in 12:
		c.leaves(i * c.w / 12.0 + c.rng.randf_range(-9, 9), c.h * 0.97, 27, c.h * c.rng.randf_range(0.09, 0.16), [1, 2, 3, 4], 4.5)
	c.rect(0, int(c.h * 0.95), c.w, c.h, 1)


static func _fern(c: SprCanvas, foot: Vector2, size: float, colors: Array) -> void:
	for k in 9:
		var a := PI + PI * (k + 0.5) / 9.0
		var tip := foot + Vector2(cos(a) * size, sin(a) * size * 0.75 + size * 0.22 * absf(cos(a)))
		var last := foot
		for i in range(1, 13):
			var t := i / 12.0
			var p := foot.lerp(tip, t) + Vector2(0, -size * 0.55 * t * (1.0 - t) * 2.0)
			c.line(last, p, colors[0])
			if i % 2 == 1:
				last = p
				continue
			var leaf := size * 0.17 * sin(PI * minf(t + 0.12, 1.0))
			var side := (p - last).orthogonal().normalized() * leaf
			c.line(p, p + side + (p - last) * 0.8, colors[2] if side.y < 0 else colors[1])
			c.line(p, p - side + (p - last) * 0.8, colors[1] if side.y < 0 else colors[2])
			last = p
		c.put(int(tip.x), int(tip.y), colors[2])


static func _near(c: SprCanvas) -> void:
	for i in 3:
		var x := int(c.w * (0.09 + 0.335 * i))
		_trunk(c, x, 27 + i * 4, [13, 12, 12, 0])
		for k in 5:      # moss, and a plant that lives on the trunk
			c.leaves(x + c.rng.randf_range(2, 24), c.h * c.rng.randf_range(0.2, 0.85), c.rng.randf_range(4, 9), c.rng.randf_range(3, 5), [1, 2, 3, 4], 2.5)
		for k in 3:
			c.rope(Vector2(x + 4 + k * 9, -3), Vector2(x + 48 + k * 14, -3), c.h * (0.16 + 0.05 * k), 0, 2)
	for i in 5:           # stones the temple lost
		var x := int(c.w * (0.22 + 0.17 * i))
		var y := c.h - 25
		if i % 2 == 0:
			c.rect(x, y, 25, 19, 8)
			c.rect(x, y, 25, 2, 10)
			c.rect(x, y, 1, 19, 9)
			c.rect(x + 22, y + 2, 3, 17, 1)
			c.stamp(x + 5, y + 5, [".#####..", "#.....#.", "#.##..#.", "#..#..#.", "#..####.", "#.......", ".######."], {"#": 1})
			c.leaves(x + 4, y, 7, 3, [1, 2, 3, 4], 2.5)
	for i in 15:
		_fern(c, Vector2(i * c.w / 15.0 + c.rng.randf_range(-8, 8), c.h - 3), c.rng.randf_range(16, 30), [0, 2, 3] if i % 3 else [1, 3, 4])
	for i in 8:
		var p := Vector2(i * c.w / 8.0 + c.rng.randf_range(-20, 20), c.h - c.rng.randf_range(13, 24))
		c.line(p, Vector2(p.x + 2, c.h), 2)
		c.stamp(int(p.x) - 3, int(p.y) - 3, ["..#.#..", ".#####.", "##oOo##", ".#oOo#.", "..###.."], {"#": 15, "o": 6, "O": 7})
	c.fill_hills(c.h, c.hills(6, 11, 0.7), 0, 2, 2)

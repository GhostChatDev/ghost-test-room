extends RefCounted
## A bombed city at dusk. Colours: palette "ruins".

const LAYERS: Array = [["sky", 0.0], ["far", 0.12], ["mid", 0.35], ["near", 0.65]]


static func paint(layer: String, c: SprCanvas) -> void:
	match layer:
		"sky": _sky(c)
		"far": _far(c)
		"mid": _mid(c)
		"near": _near(c)


static func _sky(c: SprCanvas) -> void:
	c.sky(0, int(c.h * 0.86), [1, 2, 3, 4, 5, 6, 7], 0.3)
	c.rect(0, int(c.h * 0.86), c.w, c.h, 7)
	var sun := Vector2(c.w * 0.66, c.h * 0.56)
	c.glow(sun.x, sun.y, 52, 7, 0.75)
	c.disc(sun.x, sun.y, 21, 7)
	c.disc(sun.x, sun.y, 19, 8)
	# Torn clouds: long, flat, dark above and burning below.
	for i in 15:
		var y := int(c.h * (0.10 + 0.045 * i)) + c.rng.randi_range(-3, 3)
		var x := c.rng.randi_range(0, c.w)
		var long := c.rng.randi_range(40, 120)
		var body: int = [2, 2, 3, 3, 4][mini(i / 3, 4)]
		for k in long:
			var thick := roundi(sin(PI * k / long) * (2.6 + 2.0 * sin(k * 0.21 + i)))
			if thick > 0:
				c.rect(x + k, y - thick, 1, thick + 1, body)
				c.put(x + k, y + 1, body + 2)


static func _far(c: SprCanvas) -> void:
	var ground := int(c.h * 0.80)
	for row in 2:
		var x := -10 + row * 9
		var face := 4 if row == 0 else 3
		while x < c.w - 12:
			var wide := c.rng.randi_range(14, 32)
			var high := int(c.h * c.rng.randf_range(0.14, 0.46) * (1.0 if row == 0 else 0.7))
			var top := ground - high
			for k in wide:      # a torn upper edge
				var bite := int(absf(sin(k * 0.9 + x)) * 3.0) + (int(pow(maxf(0.0, float(k) / wide - 0.55), 1.4) * high * 0.9) if (x + row) % 3 == 0 else 0)
				c.rect(x + k, top + bite, 1, c.h - top, face)
				c.put(x + k, top + bite, face + 1)
			for wy in range(top + 8, ground - 4, 6):
				for wx in range(x + 3, x + wide - 3, 5):
					if c.at(wx, wy - 3) == face and c.rng.randf() < 0.75:
						c.rect(wx, wy, 2, 3, 7 if c.rng.randf() < 0.05 else face - 1)
			if c.rng.randf() < 0.3:
				c.line(Vector2(x + wide * 0.4, top), Vector2(x + wide * 0.4 + 2, top - 13), face)
			x += wide + c.rng.randi_range(0, 9)
	for i in 3:       # smoke
		var x := c.w * (0.2 + 0.31 * i)
		for y in range(0, ground - 20):
			var up := float(ground - 20 - y) / ground
			var mid := x + sin(y * 0.045 + i) * 7.0 * up + up * up * 46.0
			var half := 2.0 + up * 15.0
			for k in range(int(-half), int(half)):
				if SprCanvas.dot(int(mid) + k, y, (0.75 - up * 0.72) * (1.0 - absf(k) / half * 0.7)):
					c.put(int(mid) + k, y, 2)
	c.change(0, ground - 16, c.w, 60, {3: 4, 4: 5, 2: 3}, 0.45)
	c.change(0, ground, c.w, 60, {3: 4, 2: 3})


## A block of flats with floors that hang open on one side.
static func _block(c: SprCanvas, x: int, top: int, wide: int, broken: float) -> void:
	var storey := 17
	var side := 9
	for yy in range(top, c.h):
		var floor_no := (yy - top) / storey
		var cut := int(maxf(0.0, broken * wide - floor_no * 9 - (absf(sin(yy * 0.7 + x)) * 4.0)))
		var from := x
		var to := x + wide - cut
		c.rect(from, yy, to - from, 1, 9)
		c.rect(from, yy, side, 1, 10)                       # the wall towards the sun
		c.put(from, yy, 11)
		if cut > 0:
			c.rect(to - 3, yy, 3, 1, 1)                     # the open rooms
			if (yy - top) % storey < 2:
				c.rect(to - 1, yy, c.rng.randi_range(4, 12), 1, 10 if (yy - top) % storey == 0 else 1)
		if (yy - top) % storey == 0:
			c.rect(from, yy, to - from, 1, 10)
		if (yy - top) % storey == 1:
			c.rect(from, yy, to - from, 1, 1)
	for floor_no in range(0, (c.h - top) / storey + 1):
		var wy := top + floor_no * storey + 5
		for wx in range(x + side + 5, x + wide - 8, 12):
			if c.at(wx, wy) == 9 and c.at(wx + 7, wy) == 9:
				var lit := c.rng.randf() < 0.07
				c.rect(wx - 1, wy - 1, 9, 10, 10)
				c.rect(wx, wy, 7, 8, 15 if lit else 0)
				c.rect(wx, wy, 7, 2, 7 if lit else 1)
				c.rect(wx + 3, wy, 1, 8, 5 if lit else 9)
				if c.rng.randf() < 0.3:
					c.dots(wx - 1, wy - 5, 9, 5, 1, 0.55)        # soot
				if c.rng.randf() < 0.25:
					c.line(Vector2(wx, wy), Vector2(wx + 6, wy + 7), 13)
	for i in wide * 2:            # chipped plaster
		var p := Vector2i(x + c.rng.randi_range(side, wide), c.rng.randi_range(top, c.h))
		if c.at(p.x, p.y) == 9:
			c.rect(p.x, p.y, c.rng.randi_range(1, 4), 1, [10, 1, 1][c.rng.randi() % 3])


static func _mid(c: SprCanvas) -> void:
	var places := [[0.02, 0.30, 78, 0.0], [0.17, 0.46, 60, 0.7], [0.36, 0.22, 66, 0.55], [0.53, 0.52, 84, 0.3], [0.72, 0.28, 58, 0.0], [0.86, 0.44, 70, 0.8]]
	for p: Array in places:
		_block(c, int(p[0] * c.w), int(p[1] * c.h), p[2], p[3])
	# A crane that will not lift anything again.
	var base := Vector2(c.w * 0.325, c.h)
	for k in range(0, int(c.h * 0.86), 8):
		var y := base.y - k
		c.line(Vector2(base.x, y), Vector2(base.x + 7, y - 8), 1)
		c.line(Vector2(base.x + 7, y), Vector2(base.x, y - 8), 1)
	c.rect(int(base.x), int(c.h * 0.14), 1, c.h, 9)
	c.rect(int(base.x) + 7, int(c.h * 0.14), 1, c.h, 1)
	var tip := Vector2(base.x + 92, c.h * 0.22)
	c.line(Vector2(base.x - 24, c.h * 0.15), tip, 9)
	c.line(Vector2(base.x - 24, c.h * 0.15 + 5), tip + Vector2(0, 3), 1)
	for k in 14:
		var a := Vector2(base.x - 24, c.h * 0.15).lerp(tip, k / 14.0)
		c.line(a, a + Vector2(4, 5), 1)
	c.line(tip - Vector2(12, 0), tip + Vector2(-12, 38), 1)
	c.rect(int(tip.x) - 15, int(tip.y) + 38, 7, 4, 9)
	c.change(0, int(c.h * 0.82), c.w, c.h, {9: 1, 10: 9, 11: 10}, 0.5)


static func _near(c: SprCanvas) -> void:
	var ground := c.h - 18
	var i := 0
	var x := 6
	while x < c.w - 60:
		match i % 4:
			0:       # a wall with two arches that lead nowhere
				var top := int(c.h * 0.50)
				for k in 62:
					var bite := int(sin(k / 5 * 2.3) * 2.0) * 2 + (k / 5 * 2 if k > 34 else 0)
					c.rect(x + k, top + bite, 1, c.h, 1)
					c.rect(x + k, top + bite, 1, 2, 10)
					c.put(x + k, top + bite, 11)
				c.change(x, top + 8, 62, c.h, {1: 0}, 0.25)
				for k in 26:
					var b := Vector2i(x + c.rng.randi_range(2, 56), c.rng.randi_range(top + 10, ground))
					if c.at(b.x, b.y) != SprCanvas.NONE and c.at(b.x + 5, b.y) != SprCanvas.NONE:
						c.rect(b.x, b.y, 6, 3, 9)
						c.rect(b.x, b.y, 6, 1, 10)
				for a in 2:
					var ax := x + 9 + a * 26
					c.disc(ax + 8, top + 30, 9, 10)
					c.rect(ax - 1, top + 30, 18, c.h, 10)
					c.disc(ax + 8, top + 30, 8, SprCanvas.NONE)
					c.clear(ax, top + 30, 16, c.h)
				x += 82
			1:       # a street lamp that bends
				c.rect(x - 1, ground, 5, 18, 0)
				c.rect(x, ground, 1, 18, 10)
				for k in int(c.h * 0.42):
					c.rect(x + int(k * k * 0.0022), ground - k, 2, 1, 0)
					c.put(x + int(k * k * 0.0022), ground - k, 10)
				var top := Vector2(x + pow(c.h * 0.42, 2.0) * 0.0022, ground - c.h * 0.42)
				c.line(top, top + Vector2(12, 4), 0, 2)
				c.rect(int(top.x) + 9, int(top.y) + 5, 8, 3, 0)
				c.rect(int(top.x) + 10, int(top.y) + 8, 6, 1, 15)
				c.glow(top.x + 13, top.y + 9, 9, 15, 0.6)
				x += 66
			2:       # a heap of stones with iron in it
				for k in 6:
					var from := Vector2(x + 10 + k * 9, ground - 12)
					c.rope(from, from + Vector2(-6 + k * 3, -18 - (k * 7) % 13), -2.0, 13)
				for row in range(4, -1, -1):            # flat broken slabs, the lower ones in front
					var many := 9 - row * 2
					for k in many:
						var p := Vector2(x + 6 + row * 8 + k * 8 + c.rng.randf_range(-2.0, 2.0), ground + 8 - row * 6 + c.rng.randf_range(-1.5, 1.5))
						var s := c.rng.randf_range(5.0, 8.0)
						var tilt := c.rng.randf_range(-3.0, 3.0)
						var a := p + Vector2(-s, -3 - tilt)
						var b := p + Vector2(s, -3 + tilt)
						c.poly([a, b, b + Vector2(-1, 6), a + Vector2(2, 6)], 9 if (k + row) % 3 else 1)
						c.line(a + Vector2(2, 5), b + Vector2(-2, 5), 0)
						c.line(a, b, 11 if (k + row) % 3 else 10)
				x += 96
			3:       # a burnt car
				var y := ground - 9
				c.poly([Vector2(x, y + 9), Vector2(x + 9, y + 7), Vector2(x + 16, y), Vector2(x + 35, y), Vector2(x + 43, y + 7), Vector2(x + 53, y + 9), Vector2(x + 54, y + 17), Vector2(x, y + 17)], 1)
				c.line(Vector2(x + 16, y), Vector2(x + 35, y), 10)
				c.line(Vector2(x, y + 9), Vector2(x + 9, y + 7), 10)
				c.line(Vector2(x + 43, y + 7), Vector2(x + 53, y + 9), 10)
				c.poly([Vector2(x + 14, y + 7), Vector2(x + 18, y + 2), Vector2(x + 25, y + 2), Vector2(x + 25, y + 7)], 4)
				c.poly([Vector2(x + 28, y + 7), Vector2(x + 28, y + 2), Vector2(x + 34, y + 2), Vector2(x + 39, y + 7)], 3)
				c.rect(x + 3, y + 12, 46, 1, 13)
				for wheel: int in [10, 43]:
					c.disc(x + wheel, y + 17, 5, 0)
					c.disc(x + wheel, y + 17, 2, 10)
				x += 78
		i += 1
	c.fill_hills(c.h - 4, c.hills(9, 9, 0.6), 0, 9)
	for k in c.w / 5:
		var p := Vector2i(c.rng.randi() % c.w, c.h - c.rng.randi_range(2, 9))
		c.rect(p.x, p.y, c.rng.randi_range(2, 5), 2, 1)
		c.put(p.x, p.y, 10)

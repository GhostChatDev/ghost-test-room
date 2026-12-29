extends RefCounted
## A castle hall at night; the moon stands behind the windows. Colours: palette "castle".

const LAYERS: Array = [["sky", 0.0], ["wall", 0.3], ["near", 0.65]]


static func paint(layer: String, c: SprCanvas) -> void:
	match layer:
		"sky": _sky(c)
		"wall": _wall(c)
		"near": _near(c)


static func _sky(c: SprCanvas) -> void:
	c.sky(0, c.h, [0, 1, 2, 3, 15], 0.3)
	for i in c.w / 5:
		var p := Vector2i(c.rng.randi() % c.w, int(c.h * 0.7 * c.rng.randf()))
		c.put(p.x, p.y, [4, 5, 6][c.rng.randi() % 3])
	var moon := Vector2(c.w * 0.40, c.h * 0.33)
	c.glow(moon.x, moon.y, 58, 4, 0.8)
	c.disc(moon.x, moon.y, 27, 5)
	c.disc(moon.x - 1, moon.y - 1, 25, 6)
	for crater: Vector3 in [Vector3(-9, -6, 5), Vector3(7, 4, 7), Vector3(-5, 11, 4), Vector3(9, -12, 3)]:
		c.disc(moon.x + crater.x, moon.y + crater.y, crater.z, 5, 0.9)
	for i in 9:
		var y := int(c.h * (0.22 + 0.06 * i))
		var x := c.rng.randi() % c.w
		var long := c.rng.randi_range(50, 130)
		for k in long:
			var thick := roundi(sin(PI * k / long) * (3.0 + 2.0 * sin(k * 0.17 + i)))
			c.rect(x + k, y - thick, 1, thick * 2, 2 if i % 2 else 1)
			if thick > 0:
				c.put(x + k, y - thick, 4 if i % 2 else 3)
	for i in 6:       # other towers of the castle
		var x := int(c.w * (0.02 + i * 0.175))
		var top := int(c.h * [0.62, 0.45, 0.70, 0.52, 0.66, 0.40][i])
		c.rect(x, top, 15, c.h, 0)
		c.poly([Vector2(x - 3, top), Vector2(x + 7.5, top - 22), Vector2(x + 18, top)], 0)
		c.rect(x + 6, top + 7, 3, 6, 13)
		c.rect(x + 1, top, 1, c.h, 1)


static func _wall(c: SprCanvas) -> void:
	var count := 5
	var step := c.w / count
	var top := int(c.h * 0.13)
	var sill := int(c.h * 0.64)
	var half := 17
	var hole := func(x: int, y: int) -> bool:         # a pointed arch: two circles that cross
		var dx := absf(posmod(x, step) - step / 2 + 0.5)
		if y >= sill or dx > half:
			return false
		var spring := top + 34
		return y > spring or Vector2(dx + half * 0.7, (y - spring) * 0.85).length() < half * 1.7
	c.bricks(0, 0, c.w, c.h, 16, 8, 2, 3, 1, 8, hole)
	c.dots(0, 0, c.w, int(c.h * 0.10), 1, 0.7)
	c.dots(0, int(c.h * 0.10), c.w, int(c.h * 0.10), 1, 0.35)
	for y in range(0, c.h):           # stone frames round the windows
		for x in range(step):
			var inside: bool = hole.call(x, y)
			if not inside:
				var edge := 0
				for d in range(1, 5):
					if hole.call(x + d, y) or hole.call(x - d, y) or hole.call(x, y + d) or hole.call(x, y - d):
						edge = d
						break
				if edge > 0:
					var left := x < step / 2
					var tone: int = [4, 4, 3, 1][edge - 1] if not left else [3, 5, 4, 1][edge - 1]
					if y % 13 == 0:
						tone = 1
					for k in count:
						c.put(x + k * step, y, tone)
	for k in count:
		var mid := k * step + step / 2
		for y in range(top, sill):                   # lead and stone between the panes
			for x in range(mid - half, mid + half + 1):
				if hole.call(x, y):
					var dx := x - mid
					if absi(dx) <= 1 and y > top + 20:
						c.put(x, y, [3, 2, 1][dx + 1])
					elif (dx + y) % 9 == 0 or posmod(dx - y, 9) == 0:
						c.put(x, y, 1)
		var ring := Vector2(mid, top + 17)
		for a in 40:
			var p := ring + Vector2.from_angle(TAU * a / 40.0) * 7.5
			c.rect(int(p.x), int(p.y), 2, 1, 3)
		c.rect(mid - half - 6, sill, half * 2 + 12, 3, 4)
		c.rect(mid - half - 6, sill, half * 2 + 12, 1, 5)
		c.rect(mid - half - 4, sill + 3, half * 2 + 8, 2, 1)
		# Moonlight on the wall and floor below.
		for y in range(sill + 5, c.h):
			var slide := (y - sill) / 2
			c.change(mid - half + slide, y, half * 2, 1, {2: 3, 3: 4, 1: 2, 8: 3}, 0.6)
	for k in count:                                  # banners between the windows
		var x := k * step - 11
		var y := int(c.h * 0.17)
		var long := int(c.h * 0.40)
		c.rect(x - 4, y - 3, 30, 2, 12)
		c.rect(x - 4, y - 3, 30, 1, 13)
		for yy in long:
			for xx in 22:
				var tail := yy - (long - 9)
				if tail > 0 and absi(xx - 11) < tail:
					continue
				var fold := sin(xx * 0.75 + yy * 0.05)
				c.put(x + xx, y + yy, 13 if (xx == 1 or xx == 20) else 10 if fold > 0.45 else 8 if fold < -0.55 else 9)
		c.stamp(x + 4, y + int(long * 0.32), [".....##.....", "....#..#....", "#...#..#...#", "##.##..##.##", "#.#..##..#.#", "#..######..#", ".#.##..##.#.", "..########..", "...#.##.#...", "....####....", ".....##....."], {"#": 13})
	c.rect(0, int(c.h * 0.06), c.w, 5, 3)
	c.rect(0, int(c.h * 0.06), c.w, 1, 5)
	c.rect(0, int(c.h * 0.06) + 5, c.w, 2, 0)
	for x in range(0, c.w, 12):
		c.rect(x, int(c.h * 0.06) + 7, 6, 4, 3)
		c.rect(x + 5, int(c.h * 0.06) + 7, 1, 4, 1)
	c.rect(0, int(c.h * 0.86), c.w, 4, 11)           # a wooden rail
	c.rect(0, int(c.h * 0.86), c.w, 1, 12)
	c.rect(0, int(c.h * 0.86) + 4, c.w, c.h, 7)
	for x in range(0, c.w, 20):
		c.rect(x + 2, int(c.h * 0.86) + 7, 16, c.h, 8)
		c.rect(x + 2, int(c.h * 0.86) + 7, 16, 1, 11)
		c.rect(x + 2, int(c.h * 0.86) + 7, 1, c.h, 11)


static func _near(c: SprCanvas) -> void:
	var count := 4
	var step := c.w / count
	var roof := int(c.h * 0.10)
	for x in c.w:         # round arches from column to column
		var dx := absf(posmod(x, step) - step / 2.0) / (step / 2.0)
		var y := roof + int((1.0 - sqrt(maxf(0.0, 1.0 - dx * dx))) * c.h * 0.17)
		c.rect(x, 0, 1, y, 0)
		c.rect(x, y - 5, 1, 4, 2)
		c.put(x, y - 5, 4)
		c.put(x, y - 1, 1)
		if posmod(x, step) % 11 == 0:
			c.rect(x, y - 4, 1, 3, 0)
	for k in count:
		var x := k * step - 13
		var top := int(c.h * 0.27)
		var wide := 26
		c.tube(x, top, wide, c.h - top, [4, 5, 4, 3, 2, 2, 1, 1, 0])
		for f in range(3, wide - 2, 4):              # grooves
			c.change(x + f, top + 10, 1, c.h - top - 32, {5: 3, 4: 2, 3: 1, 2: 1, 1: 0})
		c.tube(x - 5, top - 9, wide + 10, 5, [5, 4, 4, 3, 2, 1, 1])
		c.tube(x - 3, top - 4, wide + 6, 4, [4, 3, 3, 2, 1, 0])
		c.tube(x - 1, top, wide + 2, 4, [5, 4, 3, 3, 2, 1, 0])
		c.rect(x - 5, top - 9, wide + 10, 1, 6)
		c.tube(x - 3, c.h - 24, wide + 6, 8, [5, 4, 3, 2, 1, 0])
		c.tube(x - 6, c.h - 16, wide + 12, 16, [4, 4, 3, 2, 1, 0])
		c.rect(x - 6, c.h - 16, wide + 12, 1, 6)
		c.rect(x - 3, c.h - 24, wide + 6, 1, 5)
	for k in count:                                  # stands with candles
		var x := k * step + step / 2 + (17 if k % 2 else -21)
		var y := int(c.h * 0.62)
		c.glow(x + 1, y - 9, 34, 11, 0.45)
		c.glow(x + 1, y - 9, 19, 12, 0.6)
		c.rect(x, y, 3, c.h - y, 12)
		c.rect(x + 2, y, 1, c.h - y, 11)
		c.rect(x, y, 1, c.h - y, 13)
		c.poly([Vector2(x - 8, c.h), Vector2(x + 1, c.h - 12), Vector2(x + 11, c.h)], 12)
		c.rope(Vector2(x - 12, y), Vector2(x + 14, y), 7, 12, 2)
		c.rope(Vector2(x - 12, y), Vector2(x + 14, y), 6, 13)
		for arm: int in [-13, 0, 13]:
			var up := 0 if arm else 3
			c.rect(x + arm - 1, y - 1 - up, 5, 2, 13)
			c.rect(x + arm, y - 8 - up, 3, 7, 6)
			c.rect(x + arm + 2, y - 8 - up, 1, 7, 5)
			c.stamp(x + arm, y - 13 - up, [".o.", ".O.", "oOo", ".o."], {"o": 13, "O": 14})
	for k in 2:                                      # a chandelier
		var mid := int(k * c.w / 2.0 + step * 1.0 + step / 2.0)
		var y := int(c.h * 0.27)
		c.rect(mid, 0, 1, y - 9, 12)
		c.line(Vector2(mid, y - 9), Vector2(mid - 21, y), 11)
		c.line(Vector2(mid, y - 9), Vector2(mid + 21, y), 11)
		c.glow(mid, y - 5, 37, 11, 0.45, true)
		c.rect(mid - 23, y, 47, 3, 11)
		c.rect(mid - 23, y, 47, 1, 13)
		for a in range(-21, 22, 7):
			c.rect(mid + a, y - 4, 2, 4, 6)
			c.rect(mid + a, y - 7, 2, 2, 14)
			c.put(mid + a, y - 8, 13)

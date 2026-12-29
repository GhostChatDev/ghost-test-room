extends RefCounted
## A harbour while the sun goes into the sea. Colours: palette "harbour".

const LAYERS: Array = [["sky", 0.0], ["far", 0.10], ["mid", 0.35], ["near", 0.65]]


static func paint(layer: String, c: SprCanvas) -> void:
	match layer:
		"sky": _sky(c)
		"far": _far(c)
		"mid": _mid(c)
		"near": _near(c)


static func _sky(c: SprCanvas) -> void:
	var sea := int(c.h * 0.62)
	c.sky(0, sea, [1, 2, 3, 4, 5, 6, 7], 0.3)
	var sun := Vector2(c.w * 0.58, sea - 5)
	c.glow(sun.x, sun.y, 64, 7, 0.8)
	c.disc(sun.x, sun.y, 25, 7)
	c.disc(sun.x, sun.y, 23, 8)
	for i in 12:
		var x := c.rng.randi() % c.w
		var y := int(c.h * (0.08 + 0.043 * i))
		var long := c.rng.randi_range(50, 150)
		for k in long:
			var thick := roundi(sin(PI * k / long) * (2.4 + 2.2 * sin(k * 0.15 + i * 2.0)))
			if thick > 0:
				c.rect(x + k, y - thick, 1, thick + 1, [2, 3, 3, 4][mini(i / 3, 3)])
				c.put(x + k, y + 1, [4, 5, 6, 7][mini(i / 3, 3)])
	c.sky(sea, c.h, [4, 3, 10, 9, 9], 0.2)
	c.rect(0, sea, c.w, 1, 6)
	for y in range(sea + 1, c.h):         # the sun on the water: dashes, longer towards us
		var down := float(y - sea) / (c.h - sea)
		var half := 24.0 + down * 26.0 + sin(y * 1.7) * 9.0
		if y % 2 == 0 or down < 0.15:
			var x := -half
			while x < half:
				var long := c.rng.randf_range(2.0, 5.0 + down * 13.0)
				if c.rng.randf() < 0.78 - absf(x) / half * 0.45:
					c.rect(int(sun.x + x), y, int(long), 1, 8 if absf(x) < half * 0.3 else 7 if absf(x) < half * 0.65 else 5)
				x += long + c.rng.randf_range(1.0, 5.0)
	for i in c.w / 3:
		var y := sea + 3 + int(pow(c.rng.randf(), 1.3) * (c.h - sea))
		c.rect(c.rng.randi() % c.w, y, c.rng.randi_range(3, 4 + (y - sea) / 5), 1, [5, 4, 11][c.rng.randi() % 3] if y < sea + 24 else [11, 10, 3][c.rng.randi() % 3])
	for i in 9:           # gulls
		var p := Vector2i(int(c.w * c.rng.randf()), int(c.h * c.rng.randf_range(0.12, 0.42)))
		c.stamp(p.x, p.y, [["##...##", "..#.#..", "...#..."], [".#...#.", "#.#.#.#", "...#..."]][i % 2], {"#": 1})


static func _far(c: SprCanvas) -> void:
	var sea := int(c.h * 0.62)
	var land := c.hills(c.h * 0.14, 2, 0.5)
	for x in c.w:
		var high := land[x] - int(c.h * 0.035)
		if high > 0:
			c.rect(x, sea - high, 1, high, 3)
			c.put(x, sea - high, 4)
	for i in 60:          # a town with its lamps on
		var x := c.rng.randi() % c.w
		if land[x] > c.h * 0.07:
			var y := sea - c.rng.randi_range(2, 9)
			c.rect(x, y - 3, c.rng.randi_range(4, 8), 5, 2)
			c.put(x + 2, y - 1, 7)
			c.put(x + 2, sea + 2, 6)
	var rock := Vector2(c.w * 0.21, sea)        # a lighthouse on its rock
	c.poly([rock + Vector2(-24, 3), rock + Vector2(-14, -8), rock + Vector2(8, -11), rock + Vector2(26, 3)], 2)
	c.line(rock + Vector2(-14, -8), rock + Vector2(8, -11), 4)
	for y in 46:
		var half := 4 + y / 12
		var red := y / 9 % 2 == 0
		c.rect(int(rock.x) - half, int(rock.y) - 55 + y, half * 2, 1, 4 if red else 6)
		c.rect(int(rock.x) - half, int(rock.y) - 55 + y, half, 1, 3 if red else 4)
	c.rect(int(rock.x) - 6, int(rock.y) - 57, 12, 2, 2)
	c.rect(int(rock.x) - 3, int(rock.y) - 63, 6, 6, 8)
	c.poly([Vector2(rock.x - 5, rock.y - 63), Vector2(rock.x, rock.y - 69), Vector2(rock.x + 5, rock.y - 63)], 2)
	for side: float in [-1.0, 1.0]:
		for k in 70:
			var half := 1 + k / 9
			for q in range(-half, half + 1):
				var p := Vector2i(int(rock.x + side * (5 + k)), int(rock.y) - 60 + q)
				if SprCanvas.dot(p.x, p.y, 0.5 * (1.0 - k / 70.0)):
					c.put(p.x, p.y, 7)
	for s: Array in [[0.44, 1.0, 2], [0.72, 0.72, 3], [0.90, 1.15, 2]]:       # ships that leave
		var p := Vector2(c.w * s[0], sea + 2)
		var k: float = s[1]
		var tone: int = s[2]
		c.poly([p + Vector2(-40, -9) * k, p + Vector2(42, -11) * k, p + Vector2(35, 2) * k, p + Vector2(-35, 2) * k], tone)
		c.rect(int(p.x - 30 * k), int(p.y - 24 * k), int(17 * k), int(16 * k), tone)
		c.rect(int(p.x - 25 * k), int(p.y - 32 * k), int(5 * k), int(9 * k), tone)
		c.rect(int(p.x - 26 * k), int(p.y - 29 * k), int(7 * k), 2, 5)
		for q in 5:
			c.rect(int(p.x + (-8 + q * 9) * k), int(p.y - (17 if q % 3 else 13) * k), int(8 * k), int(8 * k), tone)
			c.put(int(p.x + (-28 + q * 3) * k), int(p.y - 20 * k), 7)
		c.rope(p + Vector2(-22, -36) * k, p + Vector2(38, -11) * k, 3, tone)
		c.dots(int(p.x - 36 * k), int(p.y + 2), int(72 * k), 5, tone, 0.5)


static func _crane(c: SprCanvas, x: int, ground: int, high: int) -> void:
	for leg: int in [0, 34]:
		c.rect(x + leg, ground - int(high * 0.55), 5, int(high * 0.55), 2)
		c.rect(x + leg, ground - int(high * 0.55), 1, int(high * 0.55), 5)
	c.line(Vector2(x + 4, ground - 4), Vector2(x + 34, ground - high * 0.52), 2, 2)
	c.line(Vector2(x + 34, ground - 4), Vector2(x + 4, ground - high * 0.52), 1, 2)
	c.rect(x - 5, ground - int(high * 0.6), 49, 7, 2)
	c.rect(x - 5, ground - int(high * 0.6), 49, 1, 6)
	c.rect(x + 8, ground - int(high * 0.6) - 15, 23, 15, 13)
	c.rect(x + 8, ground - int(high * 0.6) - 15, 23, 2, 14)
	c.rect(x + 9, ground - int(high * 0.6) - 11, 9, 7, 7)
	c.rect(x + 13, ground - int(high * 0.6) - 11, 1, 7, 13)
	var from := Vector2(x + 22, ground - high * 0.6 - 13)
	var tip := Vector2(x + 86, ground - high)
	c.line(from, tip, 1, 3)
	c.line(from, tip, 5)
	c.line(from + Vector2(2, 9), tip + Vector2(0, 2), 2, 2)
	for k in 10:
		c.line(from.lerp(tip, k / 10.0), (from + Vector2(2, 9)).lerp(tip, (k + 0.6) / 10.0), 2)
	c.line(Vector2(x + 14, ground - high * 0.6 - 26), tip, 1)
	c.rect(x + 13, ground - int(high * 0.6) - 28, 3, 14, 2)
	c.line(tip, tip + Vector2(0, high * 0.42), 1)
	c.rect(int(tip.x) - 9, int(tip.y + high * 0.42), 19, 9, 14)
	c.rect(int(tip.x) - 9, int(tip.y + high * 0.42), 19, 1, 15)
	for k in range(-7, 9, 3):
		c.rect(int(tip.x) + k, int(tip.y + high * 0.42) + 2, 1, 6, 13)


static func _mid(c: SprCanvas) -> void:
	var quay := int(c.h * 0.84)
	_crane(c, int(c.w * 0.03), quay, int(c.h * 0.72))
	_crane(c, int(c.w * 0.53), quay, int(c.h * 0.60))
	# A freighter at the quay.
	var ship := Vector2(c.w * 0.21, quay + 2)
	c.poly([ship + Vector2(-8, -36), ship + Vector2(160, -40), ship + Vector2(147, 0), ship + Vector2(6, 0)], 9)
	c.poly([ship + Vector2(2, -13), ship + Vector2(151, -13), ship + Vector2(147, 0), ship + Vector2(6, 0)], 13)
	c.line(ship + Vector2(2, -13), ship + Vector2(151, -13), 7)
	c.line(ship + Vector2(-8, -36), ship + Vector2(160, -40), 11, 2)
	c.change(int(ship.x) + 95, int(ship.y) - 38, 70, 40, {9: 10, 13: 14}, 0.6)
	for k in 9:
		c.rect(int(ship.x) + 14 + k * 9, int(ship.y) - 26, 3, 3, 7 if k % 4 else 1)
	for k in 6:
		c.rect(int(ship.x) + 5 + k * 26, int(ship.y) - 33, 1, 30, 1)
	for part: Array in [[4, 58, 16], [8, 48, 28], [13, 34, 40]]:       # its cabin
		c.rect(int(ship.x) + part[0], int(ship.y) - 37 - part[2], part[1], part[2], 12 if part[2] != 28 else 11)
		c.rect(int(ship.x) + part[0], int(ship.y) - 37 - part[2], part[1], 2, 8)
		for k in range(4, part[1] - 4, 7):
			c.rect(int(ship.x) + part[0] + k, int(ship.y) - 32 - part[2], 4, 4, 9 if k % 3 else 7)
	c.tube(int(ship.x) + 22, int(ship.y) - 97, 14, 20, [6, 14, 14, 13, 1])
	c.rect(int(ship.x) + 22, int(ship.y) - 91, 14, 5, 8)
	c.rect(int(ship.x) + 21, int(ship.y) - 98, 16, 2, 1)
	for k in 12:                          # boxes on deck
		var colors: Array = [[5, 4, 3], [11, 10, 9], [15, 14, 13]][(k * 7 + k / 6) % 3]
		var p := Vector2i(int(ship.x) + 68 + k % 4 * 21, int(ship.y) - 50 - k / 4 * 12)
		if k == 11:
			continue
		c.rect(p.x, p.y, 20, 11, colors[1])
		c.rect(p.x, p.y, 20, 1, colors[0])
		c.rect(p.x + 19, p.y, 1, 11, 1)
		for q in range(2, 18, 3):
			c.rect(p.x + q, p.y + 2, 1, 8, colors[2])
	for i in 2:                           # sheds
		var x := int(c.w * (0.66 + 0.17 * i))
		var top := quay - int(c.h * (0.27 - 0.05 * i))
		var wide := 98 - i * 14
		c.poly([Vector2(x - 4, top), Vector2(x + wide * 0.5, top - 17), Vector2(x + wide + 4, top)], 1)
		c.line(Vector2(x - 4, top), Vector2(x + wide * 0.5, top - 17), 5)
		c.line(Vector2(x + wide * 0.5, top - 17), Vector2(x + wide + 4, top), 3)
		c.rect(x, top, wide, quay - top, 13)
		for k in range(0, wide, 5):
			c.rect(x + k, top, 1, quay - top, 1)
			c.rect(x + k + 1, top, 1, quay - top, 14)
		for k in 3:
			c.rect(x + 9 + k * 27, top + 7, 12, 9, 1)
			c.rect(x + 10 + k * 27, top + 8, 10, 7, 7 if (k + i) % 3 else 2)
			c.rect(x + 15 + k * 27, top + 7, 1, 9, 1)
		c.rect(x + wide / 2 - 11, quay - 23, 24, 23, 0)
		c.rect(x + wide / 2 - 9, quay - 21, 20, 21, 14 if i else 2)
		for k in range(0, 21, 4):
			c.rect(x + wide / 2 - 9, quay - 21 + k, 20, 1, 1)
	c.rect(0, quay, c.w, c.h, 2)
	c.bricks(0, quay, c.w, c.h - quay, 14, 7, 2, 3, 1)
	c.rect(0, quay, c.w, 2, 5)
	c.rect(0, quay + 2, c.w, 1, 1)
	for x in range(20, c.w, 64):
		c.tube(x, quay - 7, 7, 8, [4, 3, 2, 1])
		c.rect(x - 1, quay - 8, 9, 2, 5)


static func _near(c: SprCanvas) -> void:
	var deck := c.h - 16
	var step := c.w / 5
	for i in 5:           # posts with ropes from one to the next
		var x := i * step + 14
		c.tube(x, deck - 30, 13, c.h, [15, 14, 14, 13, 13, 0])
		c.disc(x + 6.5, deck - 30, 6.5, 15, 0.35)
		c.disc(x + 6.5, deck - 30, 4.5, 14, 0.3)
		for k in 3:
			c.tube(x - 1, deck - 21 + k * 3, 15, 3, [8, 7, 15, 14, 13])
			c.rect(x - 1, deck - 19 + k * 3, 15, 1, 13)
		c.rope(Vector2(x + 13, deck - 17), Vector2(x + step, deck - 17), 9, 13, 3)
		c.rope(Vector2(x + 13, deck - 17), Vector2(x + step, deck - 17), 9, 15)
	for i in 3:           # lamps
		var x := int(c.w * (0.17 + 0.333 * i))
		var top := int(c.h * 0.30)
		c.glow(x + 2, top + 8, 25, 7, 0.55)
		c.rect(x, top + 14, 4, deck - top, 1)
		c.rect(x, top + 14, 1, deck - top, 4)
		c.rect(x - 3, deck - 9, 10, 9, 1)
		c.rect(x - 3, deck - 9, 10, 1, 4)
		c.poly([Vector2(x - 6, top + 3), Vector2(x + 2, top - 4), Vector2(x + 10, top + 3)], 1)
		c.rect(x - 4, top + 3, 12, 11, 7)
		c.rect(x - 2, top + 5, 8, 7, 8)
		for k: int in [-4, 1, 7]:
			c.rect(x + k, top + 3, 1, 11, 1)
		c.rect(x - 5, top + 13, 14, 2, 1)
	for i in 4:           # cargo
		var x := int(c.w * (0.055 + 0.25 * i)) + 22
		var y := deck - 25
		if i % 2 == 0:
			for k in 2:
				var q := Vector2i(x + k * 11, y + 3 - k * 21)
				c.rect(q.x, q.y, 26, 22, 14)
				c.rect(q.x, q.y, 26, 1, 7)
				for m in range(4, 22, 6):
					c.rect(q.x + 1, q.y + m, 24, 1, 13)
				for edge: Array in [[0, 0, 3, 22], [23, 0, 3, 22], [0, 0, 26, 3], [0, 19, 26, 3]]:
					c.rect(q.x + edge[0], q.y + edge[1], edge[2], edge[3], 15)
				c.line(Vector2(q.x + 4, q.y + 17), Vector2(q.x + 21, q.y + 4), 15, 2)
				c.rect(q.x + 25, q.y, 1, 22, 13)
				c.rect(q.x, q.y + 21, 26, 1, 0)
		else:
			for k in 2:
				c.tube(x + k * 20, y + 3, 18, 22, [15, 14, 14, 13, 13, 0])
				for m: int in [4, 16]:
					c.rect(x + k * 20, y + 3 + m, 18, 2, 1)
					c.rect(x + k * 20 + 2, y + 3 + m, 4, 1, 11)
				c.rect(x + k * 20, y + 3, 18, 1, 7)
	c.rect(0, deck, c.w, c.h, 13)
	c.rect(0, deck, c.w, 1, 15)
	c.rect(0, deck + 1, c.w, 2, 14)
	c.rect(0, deck + 7, c.w, 1, 0)
	for x in range(0, c.w, 23):
		c.rect(x, deck + 1, 1, 6, 0)
		c.put(x + 3, deck + 3, 0)
	c.rect(0, deck + 8, c.w, c.h, 1)

extends RefCounted
## A steel works at night. Colours: palette "factory".

const LAYERS: Array = [["sky", 0.0], ["far", 0.12], ["mid", 0.35], ["near", 0.65]]
const ROUND: Array = [6, 5, 4, 3, 2, 1]                 # a pipe from its light side to its dark side
const RUST: Array = [11, 10, 9, 9, 8, 7]
const GREEN: Array = [6, 14, 14, 13, 13, 1]


static func paint(layer: String, c: SprCanvas) -> void:
	match layer:
		"sky": _sky(c)
		"far": _far(c)
		"mid": _mid(c)
		"near": _near(c)


static func _sky(c: SprCanvas) -> void:
	c.sky(0, int(c.h * 0.92), [0, 1, 2, 7, 8, 9, 10], 0.3)
	c.rect(0, int(c.h * 0.92), c.w, c.h, 10)
	for i in 13:          # smoke that the fires light from below
		var x := c.rng.randi() % c.w
		var y := int(c.h * (0.08 + 0.055 * i))
		for k in 8:
			var r := (5.0 + i * 0.35) * sin(PI * (k + 0.6) / 8.2)
			c.disc(x + k * 9, y + sin(k * 2.0) * 2.0, r + 1.0, [1, 1, 2, 7, 8][mini(i / 3, 4)], 0.62)
		for k in range(1, 7):
			var r := (5.0 + i * 0.35) * sin(PI * (k + 0.6) / 8.2)
			c.dots(int(x + k * 9 - r), int(y + r * 0.35), int(r * 2.0), 2, [2, 7, 8, 9, 10][mini(i / 3, 4)], 0.5)


static func _far(c: SprCanvas) -> void:
	var ground := int(c.h * 0.90)
	for i in 9:           # chimneys
		var x := int(c.w * (0.02 + i * 0.111)) + c.rng.randi_range(-6, 6)
		var wide := c.rng.randi_range(9, 14)
		var top := int(c.h * c.rng.randf_range(0.20, 0.52))
		for y in range(top, ground):
			var spread := int(pow(float(y - top) / (ground - top), 3.0) * 6.0)
			c.rect(x - spread, y, wide + spread * 2, 1, 1)
			c.rect(x + wide + spread - 2, y, 2, 1, 8)             # the glow of the fires on the right side
		c.rect(x - 2, top, wide + 4, 3, 1)
		c.rect(x, top + 9, wide, 2, 2)
		c.rect(x, top + 24, wide, 2, 2)
		c.rect(x + wide / 2, top - 2, 2, 2, 15)
		if i % 2 == 0:
			for k in 17:
				var up := k / 17.0
				c.disc(x + wide * 0.5 + up * up * 44.0 + sin(k * 1.3) * 2.0, top - 4 - k * 4, 4.0 + up * 8.0, 2 if k % 3 else 1, 0.8)
	for i in 6:           # halls with saw-tooth roofs and lit windows
		var x := int(i * c.w / 6.0)
		var wide := int(c.w / 6.0) + 1
		var top := int(c.h * (0.66 + 0.05 * (i % 3)))
		for k in wide:
			c.rect(x + k, top - (k % 21) * 9 / 21, 1, c.h, 1)
			c.put(x + k, top - (k % 21) * 9 / 21, 3)
		for y in range(top + 6, ground - 2, 9):
			for k in range(6, wide - 7, 8):
				var lit := c.rng.randf()
				c.rect(x + k, y, 5, 5, 11 if lit < 0.35 else 10 if lit < 0.5 else 2)
				if lit < 0.35:
					c.rect(x + k, y, 5, 1, 12)
				c.rect(x + k + 2, y, 1, 5, 1)
	c.change(0, int(c.h * 0.80), c.w, c.h, {1: 7, 2: 8, 3: 8}, 0.4)


static func _gear(c: SprCanvas, mid: Vector2, r: float, teeth: int, colors: Array) -> void:
	for y in range(int(mid.y - r - 6), int(mid.y + r + 7)):
		for x in range(int(mid.x - r - 6), int(mid.x + r + 7)):
			var v := Vector2(x + 0.5, y + 0.5) - mid
			var far := v.length()
			var edge := r + (5.0 if cos(v.angle() * teeth) > 0.1 else 0.0)
			if far > edge or far < r * 0.16:
				continue
			var spoke := absf(sin(v.angle() * 2.5)) * far < 3.5
			if far > r * 0.34 and far < r * 0.72 and not spoke:
				continue
			var lit := v.dot(Vector2(-0.6, -0.8)) / far
			var rim := far > edge - 1.6 or absf(far - r * 0.72) < 1.0 or absf(far - r * 0.34) < 1.0
			c.put(x, y, colors[0] if rim and lit > 0.25 else colors[3] if rim or lit < -0.45 else colors[2] if lit < 0.35 else colors[1])


static func _pipe(c: SprCanvas, x: int, y: int, long: int, thick: int, colors: Array, lying: bool, gap: int) -> void:
	c.tube(x, y, long if lying else thick, thick if lying else long, colors, lying)
	for k in range(gap / 2, long, gap):      # flanges with bolts
		if lying:
			c.tube(x + k, y - 2, 5, thick + 4, colors, true)
			c.rect(x + k + 4, y - 1, 1, thick + 3, 0)
		else:
			c.tube(x - 2, y + k, thick + 4, 5, colors)
			c.rect(x - 2, y + k + 4, thick + 4, 1, 0)


static func _mid(c: SprCanvas) -> void:
	c.rect(0, int(c.h * 0.93), c.w, c.h, 1)
	_gear(c, Vector2(c.w * 0.13, c.h * 0.56), c.h * 0.21, 14, [5, 4, 3, 2])
	_gear(c, Vector2(c.w * 0.13 + c.h * 0.33, c.h * 0.76), c.h * 0.11, 8, [11, 10, 9, 8])
	_gear(c, Vector2(c.w * 0.63, c.h * 0.50), c.h * 0.17, 12, [11, 10, 9, 8])
	for i in 2:            # boilers
		var x := int(c.w * (0.32 + 0.5 * i))
		var top := int(c.h * 0.42)
		var wide := 54
		var colors := GREEN if i == 0 else ROUND
		c.disc(x + wide / 2.0, top + 3, wide / 2.0, colors[1], 0.45)
		c.tube(x, top, wide, c.h - top, colors)
		for y in range(top, c.h, 26):
			c.rect(x, y, wide, 1, 0)
			c.rect(x, y + 1, wide, 1, colors[1])
			for k in range(2, wide, 6):
				c.put(x + k, y + 3, colors[0])
				c.put(x + k + 1, y + 4, 0)
		var dial := Vector2(x + 17, top + 16)
		c.disc(dial.x, dial.y, 7, 0)
		c.disc(dial.x, dial.y, 6, 5)
		c.disc(dial.x, dial.y, 5, 12)
		c.line(dial, dial + Vector2(3, -3), 15)
		c.rect(x + 29, top + 34, 17, 12, 0)           # a fire behind a grate
		c.rect(x + 30, top + 35, 15, 10, 10)
		c.rect(x + 31, top + 38, 13, 7, 11)
		c.rect(x + 34, top + 41, 7, 4, 12)
		for k in range(32, 45, 3):
			c.rect(x + k, top + 35, 1, 10, 0)
		_pipe(c, x + 20, 0, top - 8, 11, RUST if i == 0 else GREEN, false, 30)
	var beam := int(c.h * 0.20)          # a crane rail with crosses in it
	c.rect(0, beam, c.w, 3, 4)
	c.rect(0, beam, c.w, 1, 5)
	c.rect(0, beam + 15, c.w, 3, 3)
	c.rect(0, beam + 15, c.w, 1, 4)
	c.rect(0, beam + 18, c.w, 1, 0)
	for x in range(0, c.w, 16):
		c.line(Vector2(x, beam + 3), Vector2(x + 16, beam + 14), 3, 2)
		c.line(Vector2(x + 16, beam + 3), Vector2(x, beam + 14), 2, 2)
		c.rect(x, beam + 3, 2, 12, 4)
	_pipe(c, 0, int(c.h * 0.36), c.w, 9, ROUND, true, 64)
	_pipe(c, 0, int(c.h * 0.86), c.w, 13, RUST, true, 80)
	for i in 5:
		_pipe(c, int(c.w * (0.05 + 0.2 * i)), int(c.h * 0.36) + 9, int(c.h * 0.5), 8, ROUND if i % 2 else RUST, false, 34)
	var hook := Vector2(c.w * 0.49, beam + 18)
	c.rect(int(hook.x) - 8, int(hook.y) - 20, 18, 8, 11)
	c.rect(int(hook.x) - 8, int(hook.y) - 20, 18, 1, 12)
	for y in range(int(hook.y), int(hook.y) + 34, 4):
		c.rect(int(hook.x), y, 2, 3, 5)
		c.rect(int(hook.x) + (y / 4 % 2), y + 3, 1, 1, 3)
	c.stamp(int(hook.x) - 5, int(hook.y) + 34, ["...###....", "...###....", "....##....", ".....##...", "......##..", "#.....##..", "##....##..", ".##..##...", "..####...."], {"#": 5})


static func _near(c: SprCanvas) -> void:
	var step := c.w / 4
	for i in 4:
		var x := i * step + 20
		for part: Array in [[0, 4, 3], [4, 9, 1], [13, 4, 2]]:       # an H beam
			c.rect(x + part[0], 0, part[1], c.h, part[2])
		c.rect(x, 0, 1, c.h, 5)
		c.rect(x + 13, 0, 1, c.h, 4)
		c.rect(x + 16, 0, 1, c.h, 0)
		for y in range(8, c.h, 22):
			for k: int in [1, 14]:
				c.rect(x + k, y, 2, 2, 5)
				c.put(x + k + 1, y + 1, 1)
			c.rect(x + 4, y + 10, 9, 2, 0)
		for y in range(int(c.h * 0.58), int(c.h * 0.58) + 26):      # stripes: look out
			for k in 17:
				c.put(x + k, y, 0 if posmod(k + y, 12) < 6 else 11 if k < 13 else 10)
		c.rect(x + 1, int(c.h * 0.58), 1, 26, 12)
	c.rect(0, 0, c.w, 11, 1)                         # the ceiling beam
	c.rect(0, 10, c.w, 1, 0)
	c.rect(0, 8, c.w, 1, 3)
	for x in range(4, c.w, 14):
		c.rect(x, 3, 2, 2, 3)
	for i in 4:                                      # lamps
		var x := i * step + step / 2 + 32
		var y := int(c.h * 0.17)
		c.rect(x, 11, 1, y - 11, 0)
		for k in range(0, int(c.h * 0.42)):          # a cone of light
			var half := 9 + k / 2
			for q in range(-half, half):
				if SprCanvas.dot(x + q, y + 6 + k, 0.36 * (1.0 - k / (c.h * 0.42)) * (1.0 - absf(q) / half * 0.5)):
					c.put(x + q, y + 6 + k, 12)
		c.poly([Vector2(x - 4, y), Vector2(x + 5, y), Vector2(x + 11, y + 6), Vector2(x - 10, y + 6)], 3)
		c.line(Vector2(x - 4, y), Vector2(x - 10, y + 6), 5)
		c.rect(x - 5, y + 6, 11, 2, 12)
	var rail := c.h - 34                             # a walkway
	c.rect(0, rail, c.w, 2, 4)
	c.rect(0, rail, c.w, 1, 6)
	c.rect(0, rail + 11, c.w, 1, 3)
	for x in range(0, c.w, 28):
		c.rect(x, rail, 2, 24, 4)
		c.rect(x, rail, 1, 24, 5)
	c.rect(0, c.h - 11, c.w, 11, 1)
	c.rect(0, c.h - 11, c.w, 2, 5)
	c.rect(0, c.h - 9, c.w, 1, 3)
	for x in range(0, c.w, 6):
		c.rect(x, c.h - 6, 3, 2, 0)
	for i in 3:                                      # barrels
		var x := int(c.w * (0.16 + 0.33 * i))
		for k in 2 + i % 2:
			var y := c.h - 32
			c.tube(x + k * 17, y, 15, 21, [RUST, GREEN, [15, 15, 9, 8, 7]][(i + k) % 3])
			c.rect(x + k * 17, y, 15, 1, 6)
			c.rect(x + k * 17, y + 7, 15, 1, 0)
			c.rect(x + k * 17, y + 14, 15, 1, 0)

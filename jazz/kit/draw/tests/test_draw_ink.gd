extends TestKit
## The painter alone: hard pixels in the colours of the ramp, light from one side, a seam where a nearer part lies over another.

const RAMP: Array[String] = ["#120e28", "#211e47", "#333a70", "#4d6c99", "#9ed2c6"]


func run() -> void:
	_touch()
	var ink := DrwInk.new(48, 48)
	ink.part([DrwInk.circle(Vector2(24, 24), 12.0)], DrwInk.ramp(RAMP), 8.0)
	var ball := ink.image()
	var used := ball.get_used_rect()
	check(absi(used.size.x - 24) <= 1 and absi(used.size.y - 24) <= 1, "a circle of radius 12 is about 24 px wide: %s" % used.size)
	var colours := {}
	var half := 0
	for y in 48:
		for x in 48:
			var c := ball.get_pixel(x, y)
			half += int(c.a > 0.0 and c.a < 1.0)
			if c.a > 0.0:
				colours[c.to_html(false)] = true
	check(half == 0 and colours.size() == 5 and colours.keys().all(func(c: String) -> bool: return "#" + c in RAMP), "all five tones of the ramp and nothing else, no half-clear pixel: %s" % [colours.keys()])
	check(_light(ball, Vector2i(29, 19)) > _light(ball, Vector2i(24, 24)) and _light(ball, Vector2i(24, 24)) > _light(ball, Vector2i(18, 30)), "bright towards the lamp (above, in front), dark away from it")
	check(_lonely(ball) == 0, "no tone stands alone")
	# A second part over it: a seam in the darkest tone of the one below, on the pixels round it.
	ink.part([PackedVector2Array([Vector2(20, 20), Vector2(28, 20), Vector2(28, 28), Vector2(20, 28)])], DrwInk.ramp(["#ff0000"]), 2.0, {"flat": 0.0})
	var both := ink.image()
	check(both.get_pixel(24, 24) == Color("#ff0000") and both.get_pixel(24, 19).to_html(false) == RAMP[0].trim_prefix("#"), "a flat part, and a dark line round it on what lies behind")
	ink.outline()
	ink.dot(Vector2(1.9, 1.2), "#ffffff")
	ink.stamp(["a.", ".b"], Vector2(2, 2), {"a": "#00ff00", "b": "#0000ff"})
	var done := ink.image()
	check(done.get_pixel(used.position.x - 1, 24).to_abgr32() == ink.line and done.get_pixel(1, 1) == Color.WHITE and done.get_pixel(3, 3) == Color.BLUE and done.get_pixel(3, 2).a == 0.0, "the outline, a dot and a stamp")
	var out := DrwInk.new(20, 20)
	out.part([DrwInk.limb(Vector2(-10, 10), Vector2(40, 12), 4.0, 2.0, 1.0)], DrwInk.ramp(RAMP), 3.0)
	out.part([DrwInk.circle(Vector2(60, 60), 4.0)], DrwInk.ramp(RAMP), 3.0)
	check(out.image().get_used_rect().size.x == 20, "a part may leave the picture")
	var elbow := DrwInk.knee(Vector2.ZERO, Vector2(12, 0), 10.0, 9.0, 1.0)
	near(elbow.length(), 10.0, 0.01, "the upper bone keeps its length")
	near(elbow.distance_to(Vector2(12, 0)), 9.0, 0.01, "and the lower one")
	var bent := DrwInk.knee(Vector2.ZERO, Vector2(50, 0), 10.0, 9.0, 1.0)
	check(bent.is_finite() and absf(bent.y) < 1.0, "too far away: the limb is straight")


func _light(i: Image, at: Vector2i) -> int:
	return RAMP.find("#" + i.get_pixelv(at).to_html(false))


func _lonely(i: Image) -> int:
	var n := 0
	for y in range(1, 47):
		for x in range(1, 47):
			var c := i.get_pixel(x, y)
			var beside := [i.get_pixel(x - 1, y), i.get_pixel(x + 1, y), i.get_pixel(x, y - 1), i.get_pixel(x, y + 1)].filter(func(o: Color) -> bool: return o.a > 0.0)
			n += int(c.a > 0.0 and beside.size() > 1 and not beside.has(c))
	return n


## White touches: on the edge that looks to the lamp, never on the shaded one, and few of them.
func _touch() -> void:
	var ink := DrwInk.new(40, 40)
	ink.part([PackedVector2Array([Vector2(8, 10), Vector2(30, 10), Vector2(30, 30), Vector2(8, 30)])] as Array[PackedVector2Array], DrwInk.ramp(["#101010", "#202020", "#303030", "#404040", "#505050"]))
	var plain := ink.pixels.duplicate()
	ink.touch("#ffffff")
	var white: Array[Vector2i] = []
	for i in plain.size():
		if ink.pixels[i] != plain[i]:
			white.append(Vector2i(i % 40, i / 40))
	check(white.size() >= 8 and white.size() <= 24 and white.all(func(p: Vector2i) -> bool: return p.y == 10 or p.x == 8), "touches of white lie along the upper and the left edge only (%d px)" % white.size())
	var small := DrwInk.new(12, 12)
	small.part([PackedVector2Array([Vector2(4, 4), Vector2(8, 4), Vector2(8, 8), Vector2(4, 8)])] as Array[PackedVector2Array], DrwInk.ramp(["#101010", "#202020", "#303030"]))
	var before := small.pixels.duplicate()
	small.touch("#ffffff")
	check(small.pixels == before, "a small thing gets none")

extends TestKit
## Palettes: enough of them, light and shade in order, nearest colour, swap in a picture.


func run() -> void:
	check(SprPalette.ALL.size() >= 14, "%d palettes" % SprPalette.ALL.size())
	for name in SprPalette.names():
		var p := SprPalette.colors(name)
		var different := {}
		for c in p:
			different[c.to_rgba32()] = true
		check(p.size() == 16 and different.size() == 16, "%s: 16 different colours" % name)
		var dark := SprPalette.lab(p[0]).x
		check(Array(p).all(func(c: Color) -> bool: return SprPalette.lab(c).x >= dark - 0.0001) and dark < 0.25, "%s: colour 0 is the darkest (%.2f)" % [name, dark])
		var bright := 0.0
		for i in 16:
			bright = maxf(bright, SprPalette.lab(p[i]).x)
			if SprPalette.nearest(p, p[i]) != i:
				check(false, "%s: colour %d is not nearest to itself" % [name, i])
		check(bright - dark > 0.6, "%s: from dark to light %.2f" % [name, bright - dark])
	for c: Color in [Color("#c23b3a"), Color("#2f4a86"), Color("#e0a67c"), Color("#808080"), Color("#3a2430")]:
		var back := SprPalette.from_lab(SprPalette.lab(c))
		check(back.is_equal_approx(c), "%s goes to Oklab and back" % c.to_html(false))
		var four := SprPalette.tones(c)
		var l := Array(four).map(func(x: Color) -> float: return SprPalette.lab(x).x)
		check(l[0] < l[1] and l[1] < l[2] and l[2] < l[3], "%s: line, shade, middle, light in order" % c.to_html(false))
		var own := SprPalette.of_figure([c, Color("#f0e0a0")], [0.7, 0.3])
		var r := SprPalette.ramp(own, c)
		check(r[0] < r[1] and r[1] < r[2] and r[2] < r[3], "%s: four steps in its own palette %s" % [c.to_html(false), r])
	var many: PackedColorArray = []
	var weights: PackedFloat32Array = []
	for i in 12:
		many.append(Color.from_hsv(i / 12.0, 0.7, 0.8))
		weights.append(1.0)
	check(SprPalette.of_figure(many, weights).size() == 16, "twelve paints with four tones each still make 16 colours")
	var red := SprPalette.colors("ember")
	var blue := SprPalette.colors("frost")
	var image := Image.create_empty(17, 1, false, Image.FORMAT_RGBA8)
	for i in 16:
		image.set_pixel(i, 0, red[i])
	var swapped := SprPalette.recolour(image, red, blue)
	var right := true
	for i in 16:
		right = right and swapped.get_pixel(i, 0).to_rgba32() == blue[i].to_rgba32()
	check(right and swapped.get_pixel(16, 0).a == 0.0, "a swap changes every colour and leaves the empty pixel")
	var m := SprPalette.swap_material(red, blue)
	check(m.shader != null and (m.get_shader_parameter("to_colors") as PackedColorArray)[3] == blue[3], "the swap material has the colours")
	var shader := FileAccess.get_file_as_string(m.shader.resource_path)
	check(shader.contains("from_colors[%d]" % SprPalette.MOST) and (m.get_shader_parameter("to_colors") as PackedColorArray).size() == SprPalette.MOST, "shader and palettes agree on the most colours")
	check(not shader.contains("* COLOR"), "the texture is not multiplied in twice")
	var other := SprPalette.turned(red, 0.5)
	near(SprPalette.lab(other[4]).x, SprPalette.lab(red[4]).x, 0.05, "a turned palette keeps its lightness")

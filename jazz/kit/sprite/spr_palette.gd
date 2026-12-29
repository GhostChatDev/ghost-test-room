class_name SprPalette
extends RefCounted
## Palettes of 16 colours: moods for places, colours for people. Finds the nearest colour the way an eye sees it
## (Oklab), makes light and shade for a colour, and swaps one palette for another, in a picture or in a shader.
## In every palette colour 0 is the darkest, for lines.

const SWAP: String = "res://kit/sprite/spr_swap.gdshader"
const SIZE: int = 16
const MOST: int = 32               # colours the swap shader can take; a big fighter may use more than 16

## Places first, then people. The places are painted by SprPlaces with exactly these colours.
const ALL: Dictionary = {
	"ruins": "17101f 2c1d33 47294a 6d3a58 9c4a55 cf6a4c ee9a55 fbd07c fff1bd 3d3648 5e5260 8a7674 b9a18c 5b3a2e 8fb0a8 ffdf6b",
	"jungle": "0c1a1c 12302c 1d4a38 2f6b3e 53913f 8bba4a c9df72 f2f7bd 2a5a5e 4a8a88 86bfae c4e6d0 3a2a22 6a4a30 9a7446 e2594a",
	"castle": "0d0b17 1a1830 2a2a4c 40446e 5f6a94 8f9fc0 cfdcea 2c1a2a 4a2633 7a2f3a b5443f 6b4a3a a87a48 e6b45a fff0a8 3f6f86",
	"desert": "24151f 4a2430 7a3a3a a85a40 cf8248 e8ac5c f6d284 fff0be 2f4a6a 4f7f9a 8abcc4 c8e4d6 6a4a52 95706a 5c7a48 9aa862",
	"factory": "0b0d14 151b28 222e3f 35465a 53697c 7f98a4 b8ccd0 2a1a1c 52292a 8a3f2e c96a34 f2a944 ffe58a 2f5a52 58a084 d8433e",
	"harbour": "120f22 231b3e 3b2a5a 63407a 9a5688 d4727f f59a78 fdc98a fff0c0 1c3350 2f5676 5688a0 9cc4c4 4a2f36 85543e c48a54",
	"ember": "1a0f18 3a1a28 6a2030 a52f34 dc4f3a f58a4c ffc27a fff0d0 2a2038 463a5a 6e6484 a8a0b8 7a4a38 b8785a e8ae88 ffe06a",
	"frost": "0c1224 1a2548 2a4480 3f70b8 62a4dc 9cd4f0 e0f8ff 22283a 3f4a62 68788e a2b2bc 5a3a42 9a6a60 d8a48c f8d4b8 f2c84a",
	"moss": "10160f 1f2f1c 35502a 567838 86a24a c0cc74 eef0b8 2a1e1a 4e3626 7c5a38 ae8a58 5e3a34 a06c50 dca27c 8a3a5a f0a03c",
	"violet": "150c20 2e1844 502a70 7e42a0 b067c8 dc9ce4 f8dcf8 1a2230 32465a 587c8c 94b8b8 6a3c48 a86e6c e4b094 f0dc6a 4adca0",
	"iron": "0e0f14 1e2129 343a46 545d6b 7d8894 adb6ba e2e6de 3a2820 6a4630 9c7048 ccA070 5c1f24 a03630 e0703c f8c858 4a7c8c",
	"rose": "1c0e1a 40182e 74264a b03c64 e0688a f8a4b0 ffe0dc 24243a 44486a 70789a acb4c8 703c34 b47050 ecb084 fff4a0 3c9c94",
	"bone": "120e14 2a2230 4a3c48 74626a a08c8a ccbcac f0e6cc 1e2a2a 3a5450 648a7c 9cc4a8 56202c 963440 d8605a f4a868 6a5aa0",
	"sunny": "1a1428 3a2c50 2c5c94 4a9cd0 8cdcec f4fcf0 2c6a4a 58a850 a8dc58 f8ec70 f0a83c d8583c 8c2c44 7c4a34 c08850 f4c89c",
}

static var _cache: Dictionary = {}


static func names() -> Array[String]:
	var out: Array[String] = []
	out.assign(ALL.keys())
	return out


## The 16 colours of a palette, by name or from a list of "#rrggbb".
static func colors(from: Variant) -> PackedColorArray:
	if from is PackedColorArray:
		return from
	if from is String and _cache.has(from):
		return _cache[from]
	var out: PackedColorArray = []
	var parts: Array = Array((ALL[from] as String).split(" ")) if from is String else from
	for p: Variant in parts:
		out.append(p if p is Color else Color(p as String))
	if from is String:
		_cache[from] = out
	return out


## Oklab: x lightness 0..1, y green to red, z blue to yellow. Equal steps look equally far apart.
static func lab(c: Color) -> Vector3:
	var s := c.srgb_to_linear()
	var l := pow(0.4122214708 * s.r + 0.5363325363 * s.g + 0.0514459929 * s.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * s.r + 0.6806995451 * s.g + 0.1073969566 * s.b, 1.0 / 3.0)
	var k := pow(0.0883024619 * s.r + 0.2817188376 * s.g + 0.6299787005 * s.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * k,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * k, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * k)


static func from_lab(v: Vector3) -> Color:
	var l := pow(maxf(v.x + 0.3963377774 * v.y + 0.2158037573 * v.z, 0.0), 3.0)
	var m := pow(maxf(v.x - 0.1055613458 * v.y - 0.0638541728 * v.z, 0.0), 3.0)
	var k := pow(maxf(v.x - 0.0894841775 * v.y - 1.2914855480 * v.z, 0.0), 3.0)
	var c := Color(clampf(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * k, 0, 1),
		clampf(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * k, 0, 1), clampf(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * k, 0, 1))
	c = c.linear_to_srgb()
	return Color8(c.r8, c.g8, c.b8)


static func nearest(palette: PackedColorArray, c: Color) -> int:
	return _nearest_lab(palette, lab(c), -1.0, 2.0)


## Line, shade, middle, light and deep shade for a colour, before any palette. Shade turns to blue, light to yellow.
static func tones(c: Color) -> PackedColorArray:
	var v := lab(c)
	var line := Vector3(v.x * 0.36 + 0.03, v.y * 0.55 + 0.012, v.z * 0.45 - 0.02)
	var shade := Vector3(v.x * 0.74, v.y * 0.95 + 0.006, v.z * 0.85 - 0.022)
	var light := Vector3(minf(v.x * 0.9 + 0.2, 0.98), v.y * 0.85, v.z * 0.88 + 0.018)
	var deep := Vector3(v.x * 0.53, v.y * 0.8 + 0.008, v.z * 0.62 - 0.03)
	return [from_lab(line), from_lab(shade), c, from_lab(light), from_lab(deep)]


## The same as places in a palette. They are different colours whenever the palette allows it.
static func ramp(palette: PackedColorArray, c: Color) -> PackedInt32Array:
	var want := tones(c)
	var mid := _nearest_lab(palette, lab(want[2]), -1.0, 2.0)
	var l := lab(palette[mid]).x
	var light := _nearest_lab(palette, lab(want[3]), l + 0.04, 2.0)
	var shade := _nearest_lab(palette, lab(want[1]), -1.0, l - 0.04)
	light = mid if light < 0 or lab(palette[light]).distance_to(lab(want[3])) > 0.2 else light
	shade = mid if shade < 0 else shade
	var line := _nearest_lab(palette, lab(want[0]), -1.0, lab(palette[shade]).x - 0.03)
	line = shade if line < 0 else line
	var deep := _nearest_lab(palette, lab(want[4]), lab(palette[line]).x + 0.01, lab(palette[shade]).x - 0.03)
	return [line, shade, mid, light, shade if deep < 0 else deep]


## A palette of its own for a figure: the tones of all its colours, the closest two made one until `colours` are left.
## `weights` says how much of the figure each colour covers.
static func of_figure(main: PackedColorArray, weights: PackedFloat32Array, colours: int = SIZE, steps: int = 3) -> PackedColorArray:
	var points: Array[Vector3] = []
	var w: Array[float] = []
	for i in main.size():
		var four := tones(main[i])
		for k in steps + 1:
			points.append(lab(four[k]))
			w.append(sqrt(weights[i]) * (0.5 if k == 0 or k == 4 else 1.0))
	while points.size() > colours:
		var best := INF
		var pair := Vector2i.ZERO
		for i in points.size():
			for j in i:
				var d := points[i].distance_squared_to(points[j]) * minf(w[i], w[j])
				if d < best:
					best = d
					pair = Vector2i(i, j)
		var sum := w[pair.x] + w[pair.y]
		points[pair.y] = (points[pair.x] * w[pair.x] + points[pair.y] * w[pair.y]) / sum
		w[pair.y] = sum
		points.remove_at(pair.x)
		w.remove_at(pair.x)
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var out: PackedColorArray = []
	for p in points:
		out.append(from_lab(p))
	return out


## A copy of a picture with palette `from` changed into `to`, colour by colour.
static func recolour(image: Image, from: PackedColorArray, to: PackedColorArray) -> Image:
	var map := {}
	for i in mini(from.size(), to.size()):
		map[from[i].to_rgba32()] = to[i].to_abgr32()
	var out := image.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	var data := out.get_data()
	for i in range(0, data.size(), 4):
		if data[i + 3] == 255:
			var key := data.decode_u32(i)
			key = ((key & 255) << 24) | ((key >> 8 & 255) << 16) | ((key >> 16 & 255) << 8) | 255
			if map.has(key):
				data.encode_u32(i, map[key])
	return Image.create_from_data(out.get_width(), out.get_height(), false, Image.FORMAT_RGBA8, data)


## A material that does the same while drawing, for second players, poison, ice. `flash` 0..1 turns it to `flash_color`.
static func swap_material(from: PackedColorArray, to: PackedColorArray) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SWAP)
	m.set_shader_parameter("count", mini(from.size(), to.size()))
	m.set_shader_parameter("from_colors", _padded(from))
	m.set_shader_parameter("to_colors", _padded(to))
	return m


## The palette with every colour turned (0..1 is a full circle) and its strength changed: an easy second costume.
static func turned(palette: PackedColorArray, turn: float, strength: float = 1.0) -> PackedColorArray:
	var out: PackedColorArray = []
	for c in palette:
		var v := lab(c)
		var ab := Vector2(v.y, v.z).rotated(turn * TAU) * strength
		out.append(from_lab(Vector3(v.x, ab.x, ab.y)))
	return out


static func _padded(c: PackedColorArray) -> PackedColorArray:
	var out := c.duplicate()
	while out.size() < MOST:
		out.append(Color.BLACK)
	return out


static func _nearest_lab(palette: PackedColorArray, want: Vector3, above: float, below: float) -> int:
	var best := INF
	var found := -1
	for i in palette.size():
		var v := lab(palette[i])
		if v.x <= above or v.x >= below:
			continue
		# Colour counts more than lightness: a red must not become a grey of the same lightness.
		var d := (v.x - want.x) * (v.x - want.x) + 2.0 * ((v.y - want.y) * (v.y - want.y) + (v.z - want.z) * (v.z - want.z))
		if d < best:
			best = d
			found = i
	return found

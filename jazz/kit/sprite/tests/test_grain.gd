extends TestKit
## A sheet with two dots for each px ("grain": 2) lies in the world exactly where the plain one lies: twice as sharp, not twice as big.

const FROM: String = "res://kit/sprite/tests/sworder"
const TO: String = "user://test_grain"


func run() -> void:
	var from := FROM if FileAccess.file_exists(FROM + ".json") else "res://proof/arcade/kit/sprite/tests/sworder"
	var plain := SprSheet.open(from)
	var fine := _twice(from)
	check(plain.grain == 1 and fine.grain == 2, "the JSON says how sharp it is; one that says nothing has one dot in a px")
	var a := Sprite2D.new()
	var b := Sprite2D.new()
	for clip: String in plain.clips:
		for phase: String in plain.clips[clip]:
			for flip: bool in [false, true]:
				plain.show_on(a, clip, phase, 0.4, flip)
				fine.show_on(b, clip, phase, 0.4, flip)
				var one := a.transform * a.get_rect()
				var two := b.transform * b.get_rect()
				check(one.is_equal_approx(two), "%s %s, looks %s: %s and %s" % [clip, phase, "left" if flip else "right", one, two])
	a.free()
	b.free()


## The same sheet, each dot four times.
func _twice(from: String) -> SprSheet:
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + ".json"))
	var picture := SprSheet.open(from).texture.get_image()
	if picture.is_compressed():
		picture.decompress()
	picture.resize(picture.get_width() * 2, picture.get_height() * 2, Image.INTERPOLATE_NEAREST)
	for clip: String in json.clips:
		for phase: String in json.clips[clip]:
			json.clips[clip][phase] = json.clips[clip][phase].map(func(f: Array) -> Array: return f.map(func(n: float) -> float: return n * 2.0))
	json.grain = 2
	picture.save_png(TO + ".png")
	FileAccess.open(TO + ".json", FileAccess.WRITE).store_string(JSON.stringify(json))
	return SprSheet.open(TO)

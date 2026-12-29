extends "job.gd"
## Two pictures: how much differs, where, and one picture with both side by side and the difference as the third.

const WIDE: int = 1560                         # px, the whole result at most
const SEEN: float = 0.02                       # a smaller difference of a colour is no difference for an eye


func work(data: Dictionary) -> Variant:
	var both: Array[Image] = []
	for path: String in [data.a, data.b]:
		var image := Image.load_from_file(path)
		if image == null or image.is_empty():
			return no("%s is no picture that Godot can read." % path)
		image.convert(Image.FORMAT_RGBA8)
		both.append(image)
	var sizes := both.map(func(i: Image) -> Array: return [i.get_width(), i.get_height()])
	var size := both[0].get_size()
	if both[1].get_size() != size:
		both[1].resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var one := both[0].get_data()
	var two := both[1].get_data()
	var dots := PackedByteArray()
	dots.resize(one.size())
	var count := 0
	var worst := 0
	var box := Rect2i()
	for i in range(0, one.size(), 4):
		var most := maxi(maxi(absi(one[i] - two[i]), absi(one[i + 1] - two[i + 1])), maxi(absi(one[i + 2] - two[i + 2]), absi(one[i + 3] - two[i + 3])))
		dots[i + 3] = 255
		if most > SEEN * 255.0:
			var at := Rect2i(i / 4 % size.x, i / 4 / size.x, 1, 1)
			box = at if count == 0 else box.merge(at)
			count += 1
			worst = maxi(worst, most)
			dots[i] = 255
			dots[i + 1] = 255 - most
		else:                                  # the old picture, dark, so that one sees where the change is
			dots[i] = one[i] / 4
			dots[i + 1] = one[i + 1] / 4
			dots[i + 2] = one[i + 2] / 4
	both.append(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, dots))
	var cell := Vector2i(Vector2(size) * minf((WIDE - 8) / 3.0 / size.x, 1.0)) if size.x * 3 + 8 > WIDE else size * maxi((WIDE - 8) / 3 / size.x, 1)
	var sheet := Image.create_empty(cell.x * 3 + 8, cell.y, false, Image.FORMAT_RGBA8)
	for i in 3:
		both[i].resize(cell.x, cell.y, Image.INTERPOLATE_NEAREST if cell.x >= size.x else Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(both[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i * (cell.x + 4), 0))
	sheet.save_png(data.to)
	return {"sizes": sizes, "part": float(count) / (size.x * size.y), "worst": worst / 255.0, "box": [box.position.x, box.position.y, box.size.x, box.size.y]}

class_name StgView
extends RefCounted
## A picture of a room without a screen: the painted layers in their light, as the shader shows them. For the baking tool and for tests.
## Hanging things, dust and mirrors are not in it (water stays the darkest step); to see all of it use a screen (tools/film.gd).
##   StgView.picture(room).save_png("hall.png")


static func picture(room: StgRoom, part: Rect2i = Rect2i()) -> Image:
	if not part.has_area():
		part = Rect2i(Vector2i.ZERO, room.view.size)
	var out := Image.create_empty(part.size.x, part.size.y, false, Image.FORMAT_RGB8)
	var painted: Array[Dictionary] = []
	for l in room.layers:
		if l.get("texture") != null:
			var im: Image = l.texture.get_image()
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_RGB8)
			painted.push_front({"layer": l, "art": im.get_data(), "size": im.get_size(), "from": room.light.at(l)})
	for y in part.size.y:
		for x in part.size.x:
			var here := Vector2(part.position + Vector2i(x, y)) + Vector2(0.5, 0.5)
			var number := 0
			for p in painted:
				var there := number_at(room, p, here)
				if there != StgInk.EMPTY:
					number = there
					break
			out.set_pixel(x, y, room.colour(number & 15, number >> 4))
	return out


static func number_at(room: StgRoom, p: Dictionary, here: Vector2) -> int:
	var l: Dictionary = p.layer
	var at := here + Vector2(l.shift)
	var place := at
	if l.has("light"):
		place = ((at - p.from).rotated(room.light.angle) * StgBake.ZOOM - Vector2(l.light[0], l.light[1]) * StgBake.ZOOM).floor()
		if place.x < 0 or place.y < 0 or place.x >= p.size.x or place.y >= p.size.y:
			return StgInk.EMPTY
	elif l.drift != 0.0:
		place.x = fposmod(place.x, p.size.x)
	var q := Vector2i(place).clamp(Vector2i.ZERO, p.size - Vector2i.ONE)
	var i: int = (q.y * p.size.x + q.x) * 3
	var number: int = p.art[i + (0 if p.from.x < at.x else 1)]
	if p.art[i + 2] != StgInk.EMPTY and room.light.is_far(at, l):
		number = p.art[i + 2]
	return number if number == StgInk.EMPTY else room.light.lit(number, l, at, here + Vector2(room.view.position))

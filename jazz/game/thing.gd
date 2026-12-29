class_name GameThing
extends Sprite2D
## A picture that somebody drew and put into the room: it stands there, behind everybody, in the light of the place. Nobody walks against it.
## It lies in GameData.THINGS as text: colours, and rows in which each sign is one px ("." nothing, 0 to e a colour). x, y: the tile on which it stands.
##   {"name": "Lamp", "x": 9, "y": 21, "colours": ["10142a", "ffd15c"], "rows": ["..00..", ".0110.", "..00.."]}


static func at(thing: Dictionary, tile: int) -> GameThing:
	var t := GameThing.new()
	var size := Vector2i((thing.rows[0] as String).length(), thing.rows.size())
	var im := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var sign_: String = thing.rows[y][x]
			if sign_ != ".":
				im.set_pixel(x, y, Color(thing.colours[sign_.hex_to_int()]))
	t.texture = ImageTexture.create_from_image(im)
	t.centered = false
	t.position = Vector2i((int(thing.x) * 2 + 1) * tile / 2 - size.x / 2, (int(thing.y) + 1) * tile - size.y)
	return t

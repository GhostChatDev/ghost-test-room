extends SceneTree
## Asked by tools/apps/games.mjs, inside a copy of the game: what it is called, how wide its picture is, and its icon in the sizes that phones want.
##   godot --headless --path <copy> -s facts.gd -- <folder for facts.json and the pictures>
## An icon on Android lies in a frame of which each phone shows another part (round, square, drop). So it is drawn at two thirds on a ground
## of its own colour; and once in one colour, for phones that paint all icons alike.

const FRAME: int = 432
const INSIDE: float = 0.70


func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var icon := _icon(ProjectSettings.get_setting("application/config/icon", ""))
	var facts := {"name": ProjectSettings.get_setting("application/config/name", ""), "version": ProjectSettings.get_setting("application/config/version", ""), "icon": icon != null,
		"wide": ProjectSettings.get_setting("display/window/size/viewport_width") >= ProjectSettings.get_setting("display/window/size/viewport_height")}
	if icon != null:
		var ground := _ground(icon)
		var small := icon.duplicate() as Image
		var side := roundi(FRAME * INSIDE)
		small.resize(side, side, Image.INTERPOLATE_LANCZOS)
		var front := Image.create_empty(FRAME, FRAME, false, Image.FORMAT_RGBA8)
		front.blit_rect(small, Rect2i(0, 0, side, side), Vector2i.ONE * ((FRAME - side) / 2))
		var back := Image.create_empty(FRAME, FRAME, false, Image.FORMAT_RGBA8)
		back.fill(ground)
		var one := Image.create_empty(FRAME, FRAME, false, Image.FORMAT_RGBA8)
		for y in FRAME:
			for x in FRAME:
				var c := front.get_pixel(x, y)
				var far := absf(c.r - ground.r) + absf(c.g - ground.g) + absf(c.b - ground.b)
				one.set_pixel(x, y, Color(1, 1, 1, c.a * clampf(far * 1.3 - 0.1, 0.0, 1.0)))
		icon.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		for part: Array in [["main", icon], ["front", front], ["back", back], ["one", one]]:
			(part[1] as Image).save_png(out.path_join("%s.png" % part[0]))
	var file := FileAccess.open(out.path_join("facts.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(facts))
	file.close()
	quit()


## Large enough for every use. null: none, or one that can not be read.
func _icon(path: String) -> Image:
	if path.begins_with("uid://"):
		path = ResourceUID.get_id_path(ResourceUID.text_to_id(path)) if ResourceUID.has_id(ResourceUID.text_to_id(path)) else ""
	if not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	if path.get_extension() == "svg":
		var text := FileAccess.get_file_as_bytes(path)
		if image.load_svg_from_buffer(text) != OK:
			return null
		image.load_svg_from_buffer(text, 512.0 / maxi(image.get_width(), 1))
	elif image.load(ProjectSettings.globalize_path(path)) != OK:
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


## The colour in the middle of its four edges; a dark one when the icon has no ground there.
func _ground(icon: Image) -> Color:
	var w := icon.get_width() - 1
	var h := icon.get_height() - 1
	var sum := Color(0, 0, 0, 0)
	for at: Vector2i in [Vector2i(w / 2, h / 40), Vector2i(w / 2, h - h / 40), Vector2i(w / 40, h / 2), Vector2i(w - w / 40, h / 2)]:
		sum += icon.get_pixelv(at) * 0.25
	return Color(sum.r, sum.g, sum.b) if sum.a > 0.98 else Color("#14161f")

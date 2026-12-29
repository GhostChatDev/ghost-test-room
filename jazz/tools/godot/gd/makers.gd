extends RefCounted
## Resources that are long to write by hand, made from a few words. Each gives a thing (things.gd) or null, and then `wrong` says why.

const GtThings := preload("things.gd")
const GtFit := preload("fit.gd")
const GtLike := preload("like.gd")
const LOOPS: Dictionary[String, bool] = {"true": true, "yes": true, "false": false, "no": false}

var things: GtThings
var wrong: String = ""
var notes: PackedStringArray = []


func _init(all: GtThings) -> void:
	things = all


func _no(why: String) -> GtThings.GtThing:
	if wrong == "":
		wrong = why
	return null


func _fit(said: Variant, type: int) -> Variant:
	var value: Variant = things.fit.value(said, {"type": type})
	if things.fit.wrong != "":
		_no(things.fit.wrong)
	return value


## Godot shows no emission before emission_enabled is on, no normal map before normal_enabled: whoever sets the one wants the other.
func switched(thing: GtThings.GtThing, values: Dictionary) -> Dictionary:
	var out := values.duplicate()
	for info in thing.infos():
		var part: String = info.name.trim_suffix("_enabled")
		if info.name.ends_with("_enabled") and info.type == TYPE_BOOL and not values.has(info.name) and not thing.object.get(info.name):
			for name: String in values:
				if name == part or name.begins_with(part + "_"):
					out[info.name] = true
	for name: String in out:
		if not values.has(name):
			notes.append("%s is on now, or nothing of it would be seen" % name)
	return out


## -- pictures from a sheet ------------------------------------------------------------------------------------------------------------

## moves: {"run": {"cells": "0-5", "fps": 12, "loop": true}}, or only "0-5" or [0, 1, [2, 1.5]]; cells count along the rows from 0.
func frames(data: Dictionary) -> GtThings.GtThing:
	var path: String = "res://" + data.sheet.trim_prefix("res://")
	var sheet := ResourceLoader.load(path) as Texture2D if ResourceLoader.exists(path) else null
	if sheet == null:
		return _no("there is no picture %s" % path)
	var size: Vector2i = Vector2i(int(data.size[0]), int(data.size[1]))
	if size.x < 1 or size.y < 1 or int(sheet.get_width()) % size.x or int(sheet.get_height()) % size.y:
		return _no("the sheet is %d x %d, so cells of %d x %d do not fill it; asset op=slice finds the size" % [sheet.get_width(), sheet.get_height(), size.x, size.y])
	var across := int(sheet.get_width()) / size.x
	var many := across * (int(sheet.get_height()) / size.y)
	var picture := sheet.get_image()
	var thing := things.make("SpriteFrames")
	var out: SpriteFrames = thing.object
	out.remove_animation(&"default")
	var cut: Dictionary[int, AtlasTexture] = {}
	for name: String in data.moves:
		var said: Dictionary = data.moves[name] if data.moves[name] is Dictionary else {"cells": data.moves[name]}
		for key: String in said:
			if not key in ["cells", "fps", "loop"]:
				return _no("%s: there is no \"%s\"; a move has cells, fps and loop" % [name, key])
		var fps := float(str(said.get("fps", 10)))
		if fps <= 0:
			return _no("%s: fps is a number above 0, not %s" % [name, JSON.stringify(said.fps)])
		if not LOOPS.has(str(said.get("loop", true))):
			return _no("%s: loop is true or false, not %s" % [name, JSON.stringify(said.loop)])
		out.add_animation(name)
		out.set_animation_speed(name, fps)
		out.set_animation_loop(name, LOOPS[str(said.get("loop", true))])
		for one: Variant in _cells(said.get("cells", [])):
			var cell := int(one[0] if one is Array else one)
			if cell < 0 or cell >= many:
				return _no("%s: there is no cell %d; the sheet has 0 to %d, %d in a row" % [name, cell, many - 1, across])
			var region := Rect2i(Vector2i(cell % across, cell / across) * size, size)
			if picture and picture.get_region(region).is_invisible():
				notes.append("%s: cell %d is empty" % [name, cell])
			if not cut.has(cell):
				cut[cell] = things.make("AtlasTexture").object
				cut[cell].atlas = sheet
				cut[cell].region = Rect2(region)
			out.add_frame(name, cut[cell], float(one[1]) if one is Array else 1.0)
		if out.get_frame_count(name) == 0:
			return _no("%s has no cells; say \"0-5\" or [0, 1, 2]" % name)
	return thing


static func _cells(said: Variant) -> Array:
	if said is Array:
		return said
	var out := []
	for part in str(said).replace(" ", "").split(",", false):
		if RegEx.create_from_string("^\\d+(-\\d+)?$").search(part) == null:
			return []
		var first := int(part.get_slice("-", 0))
		var last := int(part.get_slice("-", 1)) if "-" in part else first
		out.append_array(range(first, last + 1) if last >= first else range(first, last - 1, -1))
	return out


## -- theme ----------------------------------------------------------------------------------------------------------------------------

## set: {"default_font_size": 8, "Button": {"font_color": "#fff", "normal": {"new": "StyleBoxFlat"}}, "Big": {"base": "Button"}}.
## Whether a name is a colour, a size or a box is looked up in Godot's own theme.
func theme(data: Dictionary) -> GtThings.GtThing:
	var thing := things.make("Theme")
	var out: Theme = thing.object
	for type: String in data.set:
		if not data.set[type] is Dictionary or data.set[type].has("new"):
			things.change(thing, type, data.set[type])
			if things.wrong != "":
				return _no(things.wrong)
			continue
		var like: String = str(data.set[type].get("base", type))
		if like != type:
			out.set_type_variation(type, like)
		elif not ClassDB.class_exists(type):
			return _no("\"%s\" is no class; a look of your own says what it builds on: {\"%s\": {\"base\": \"Button\", ...}}" % [type, type])
		for name: String in data.set[type]:
			if name != "base" and not _item(out, type, like, name, data.set[type][name]):
				return null
	return thing


func _item(out: Theme, type: String, like: String, name: String, said: Variant) -> bool:
	var usual := ThemeDB.get_default_theme()
	var known: PackedStringArray = []
	var at := like
	while at != "":
		for kind in [Theme.DATA_TYPE_COLOR, Theme.DATA_TYPE_CONSTANT, Theme.DATA_TYPE_FONT, Theme.DATA_TYPE_FONT_SIZE, Theme.DATA_TYPE_ICON, Theme.DATA_TYPE_STYLEBOX]:
			var names := usual.get_theme_item_list(kind, at)          # has_theme_item() says yes to every font: there is a standard one
			known.append_array(names)
			if name in names:
				var info: Dictionary = {
					Theme.DATA_TYPE_COLOR: {"type": TYPE_COLOR}, Theme.DATA_TYPE_CONSTANT: {"type": TYPE_INT}, Theme.DATA_TYPE_FONT_SIZE: {"type": TYPE_INT}, Theme.DATA_TYPE_FONT: {"type": TYPE_OBJECT, "hint_string": "Font"},
					Theme.DATA_TYPE_ICON: {"type": TYPE_OBJECT, "hint_string": "Texture2D"}, Theme.DATA_TYPE_STYLEBOX: {"type": TYPE_OBJECT, "hint_string": "StyleBox"}}[kind]
				var value: Variant = things.fit.value(said, info)
				if things.fit.wrong != "":
					return _no("%s/%s: %s" % [type, name, things.fit.wrong]) != null
				out.set_theme_item(kind, name, type, value)
				return true
		at = ClassDB.get_parent_class(at)
	return _no("%s has nothing called \"%s\"%s" % [like, name, GtLike.of(name, Array(known)) if GtLike.of(name, Array(known)) != "" else "; it has " + ", ".join(known.slice(0, 30))]) != null


## -- small ones -----------------------------------------------------------------------------------------------------------------------

## colors with their places from 0 to 1; with a size it is a picture, "radial" from the middle outwards.
func gradient(data: Dictionary) -> GtThings.GtThing:
	var colors: PackedColorArray = []
	for one: Variant in data.colors:
		colors.append(_fit(one, TYPE_COLOR) if wrong == "" else Color())
	var at := PackedFloat32Array(data.at if data.at else range(colors.size()).map(func(i: int) -> float: return i / maxf(1.0, colors.size() - 1)))
	if wrong != "" or colors.is_empty() or at.size() != colors.size():
		return _no("say as many places (at) as colors, each from 0 to 1")
	var thing := things.make("Gradient")
	thing.object.offsets = at
	thing.object.colors = colors
	if not data.size:
		return thing
	var picture := things.make("GradientTexture2D")
	picture.object.gradient = thing.object
	picture.object.width = int(data.size[0])
	picture.object.height = int(data.size[1])
	if data.kind == "radial":
		picture.object.fill = GradientTexture2D.FILL_RADIAL
		picture.object.fill_from = Vector2(0.5, 0.5)
		picture.object.fill_to = Vector2(1, 0.5)
	return picture


## points [[0, 0], [0.5, 1], [1, 0]]; soft, or straight lines between them with kind "straight".
func curve(data: Dictionary) -> GtThings.GtThing:
	var thing := things.make("Curve")
	var out: Curve = thing.object
	var points: Array = data.points.map(func(p: Variant) -> Variant: return _fit(p, TYPE_VECTOR2))
	if wrong != "" or points.is_empty():
		return _no("points are like [[0, 0], [0.5, 1], [1, 0]]")
	out.max_value = points.reduce(func(m: float, p: Vector2) -> float: return maxf(m, p.y), 1.0)
	out.min_value = points.reduce(func(m: float, p: Vector2) -> float: return minf(m, p.y), 0.0)
	out.max_domain = points.reduce(func(m: float, p: Vector2) -> float: return maxf(m, p.x), 1.0)
	var mode := Curve.TANGENT_LINEAR if data.kind == "straight" else Curve.TANGENT_FREE
	for point: Vector2 in points:
		out.add_point(point, 0, 0, mode, mode)
	return thing


## FastNoiseLite by the name of its kind; with a size a picture that fits to itself at the edges.
func noise(data: Dictionary) -> GtThings.GtThing:
	var thing := things.make("FastNoiseLite")
	var values := {"seed": data.seed}
	if data.kind != "":
		values.noise_type = data.kind
	things.change_all(thing, values)
	if things.wrong != "" or not data.size:
		return thing
	things.change_all(thing, data.set)
	data.set = {}
	var picture := things.make("NoiseTexture2D") if things.wrong == "" else null
	if picture:
		picture.object.width = int(data.size[0])
		picture.object.height = int(data.size[1])
		picture.object.seamless = true
		picture.object.noise = thing.object
	return picture


## A material for a shader of ours; its uniforms by their own names.
func shader(data: Dictionary) -> GtThings.GtThing:
	var path: String = "res://" + data.shader.trim_prefix("res://")
	things.ears.take()
	var code := ResourceLoader.load(path) as Shader if ResourceLoader.exists(path) else null
	var names := code.get_shader_uniform_list().map(func(u: Dictionary) -> String: return u.name) if code else []       # only now it is compiled
	var said: PackedStringArray = things.ears.take()
	if code == null or said:
		return _no("%s %s" % [path, "has a mistake: " + said[0] if said else "is no shader"])
	var thing := things.make("ShaderMaterial")
	thing.object.shader = code
	var values := {}
	for name: String in data.set:
		if not name in names and not name in thing.object:
			return _no("the shader has no uniform \"%s\"%s" % [name, "; it has " + ", ".join(names) if names else ""])
		values["shader_parameter/" + name if name in names else name] = data.set[name]
	data.set = values
	return thing

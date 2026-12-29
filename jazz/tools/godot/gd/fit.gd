extends RefCounted
## A value from JSON as the type that a property has, or a line that says what would fit.
##   var value: Variant = fit.value(said, info)      info: one entry of get_property_list(); fit.wrong is "" when it is good
##   Vector2  [1, 2] or "Vector2(1, 2)"      Color  "#ff8800", "red" or [1, 0.5, 0]      NodePath  "../Hero"
##   a choice or a flag  by its name         layers  8 (the bits), or a list of numbers and names: [1, "world"]
##   a resource  "res://art/hero.png", or a new one inside: {"new": "CircleShape2D", "radius": 6}

const GtLike := preload("like.gd")
const PARTS: Dictionary[int, Array] = {
	TYPE_VECTOR2: [2], TYPE_VECTOR2I: [2], TYPE_VECTOR3: [3], TYPE_VECTOR3I: [3], TYPE_VECTOR4: [4], TYPE_VECTOR4I: [4], TYPE_RECT2: [4], TYPE_RECT2I: [4],
	TYPE_COLOR: [3, 4], TYPE_QUATERNION: [4], TYPE_PLANE: [4], TYPE_AABB: [6], TYPE_TRANSFORM2D: [6], TYPE_BASIS: [9], TYPE_TRANSFORM3D: [12], TYPE_PROJECTION: [16],
}
const LIKE: Dictionary[int, String] = {
	TYPE_BOOL: "true", TYPE_INT: "3", TYPE_FLOAT: "0.5", TYPE_VECTOR2: "[1, 2]", TYPE_VECTOR2I: "[1, 2]", TYPE_VECTOR3: "[1, 2, 3]", TYPE_VECTOR3I: "[1, 2, 3]",
	TYPE_RECT2: "[x, y, width, height]", TYPE_RECT2I: "[x, y, width, height]", TYPE_COLOR: "\"#ff8800\"", TYPE_NODE_PATH: "\"../Hero\"", TYPE_ARRAY: "[...]", TYPE_DICTIONARY: "{...}",
}
const LAYERS: Dictionary[int, String] = {
	PROPERTY_HINT_LAYERS_2D_PHYSICS: "2d_physics", PROPERTY_HINT_LAYERS_2D_RENDER: "2d_render", PROPERTY_HINT_LAYERS_2D_NAVIGATION: "2d_navigation",
	PROPERTY_HINT_LAYERS_3D_PHYSICS: "3d_physics", PROPERTY_HINT_LAYERS_3D_RENDER: "3d_render", PROPERTY_HINT_LAYERS_3D_NAVIGATION: "3d_navigation",
}

var wrong: String = ""
var maker: Callable                                 # (said: Dictionary, wanted: String) -> Resource, for {"new": ...}; things.gd gives it


func value(said: Variant, info: Dictionary) -> Variant:
	wrong = ""
	return _fit(said, info)


func _no(said: Variant, info: Dictionary, why: String = "") -> Variant:
	if wrong == "":
		wrong = why if why != "" else "%s does not fit; it is %s" % [shown(said), type_text(info)]
	return null


## JSON as it was said: 1, not 1.0.
static func shown(said: Variant, most: int = 80) -> String:
	var text := RegEx.create_from_string("(\\d)\\.0(?=[,\\]}]|$)").sub(JSON.stringify(said), "$1", true)
	return text if text.length() <= most else text.left(most) + "..."


## "Vector2, like [1, 2]" or "int, one of: Wood, Iron": what a property is, for the reader.
static func type_text(info: Dictionary) -> String:
	var hint: int = info.get("hint", 0)
	var names := choices(info)
	if hint in [PROPERTY_HINT_ENUM, PROPERTY_HINT_ENUM_SUGGESTION] and names:
		return "%s, one of: %s" % [type_string(info.type), ", ".join(names.keys())]
	if hint == PROPERTY_HINT_FLAGS:
		return "int, the sum of flags or a list of: %s" % ", ".join(names.keys())
	if LAYERS.has(hint):
		return "int, the bits of layers, or a list of their numbers and names: [1, \"world\"]"
	if info.type == TYPE_OBJECT:
		var what := wanted(info)
		return "a node (%s), said by its path" % what if hint == PROPERTY_HINT_NODE_TYPE else "%s: a file \"res://...\" or a new one {\"new\": \"%s\", ...}" % [what, what.get_slice(",", 0)]
	if info.type in [TYPE_ARRAY, TYPE_DICTIONARY] and hint == PROPERTY_HINT_TYPE_STRING:
		return "%s of %s" % [type_string(info.type), " to ".join(Array(info.hint_string.split(";")).map(func(h: String) -> String: return type_text(inner(h)).get_slice(",", 0).get_slice(":", 0)))]
	var ranged: String = " (%s to %s)" % [info.hint_string.get_slice(",", 0), info.hint_string.get_slice(",", 1)] if hint == PROPERTY_HINT_RANGE and info.type in [TYPE_INT, TYPE_FLOAT] and not "or_greater" in info.hint_string else ""
	return type_string(info.type) + ranged + (", like " + LIKE[info.type] if LIKE.has(info.type) else "") if info.type != TYPE_NIL else "any value"


## The names of an enum or of flags: {"Wood": 0, "Iron": 1}. A text with choices has the text itself as value.
static func choices(info: Dictionary) -> Dictionary:
	var out := {}
	if not info.get("hint", 0) in [PROPERTY_HINT_ENUM, PROPERTY_HINT_ENUM_SUGGESTION, PROPERTY_HINT_FLAGS]:
		return out
	var next := 1 if info.hint == PROPERTY_HINT_FLAGS else 0
	for one: String in String(info.hint_string).split(",", false):
		var name := one.get_slice(":", 0).strip_edges()
		var number := int(one.get_slice(":", 1)) if ":" in one else next
		out[name] = number if info.type == TYPE_INT else (one.get_slice(":", 1) if ":" in one else name)
		next = number * 2 if info.hint == PROPERTY_HINT_FLAGS else number + 1
	return out


static func wanted(info: Dictionary) -> String:
	return str(info.get("hint_string", "")) if info.get("hint_string", "") != "" else str(info.get("class_name", "Resource"))


## "24/17:Texture2D" from the hint of a typed list: the info of one thing in it.
static func inner(text: String) -> Dictionary:
	var first := text.get_slice(":", 0)
	return {"type": int(first.get_slice("/", 0)), "hint": int(first.get_slice("/", 1)) if "/" in first else 0, "hint_string": text.substr(first.length() + 1), "class_name": ""}


## "@export var target: Node2D", or a list of such.
static func is_node(info: Dictionary) -> bool:
	return info.get("hint", 0) == PROPERTY_HINT_NODE_TYPE or info.get("type", 0) == TYPE_ARRAY and info.get("hint", 0) == PROPERTY_HINT_TYPE_STRING and ("/%d:" % PROPERTY_HINT_NODE_TYPE) in info.hint_string


static func _plain(word: String) -> String:
	return word.to_lower().replace(" ", "").replace("_", "").replace("-", "").trim_prefix("preset")


func _chosen(said: Variant, names: Dictionary) -> Variant:
	for name: String in names:
		if said is String and _plain(name) == _plain(said):
			return names[name]
	return null


func _fit(said: Variant, info: Dictionary) -> Variant:
	var type: int = info.type
	var hint: int = info.get("hint", 0)
	if type == TYPE_OBJECT:
		return _resource(said, info)
	if type == TYPE_NIL:
		return _free(said)
	if type == TYPE_INT and (said is String or said is Array) and (LAYERS.has(hint) or hint == PROPERTY_HINT_FLAGS):
		return _bits(said if said is Array else [said], info)
	if hint in [PROPERTY_HINT_ENUM, PROPERTY_HINT_ENUM_SUGGESTION] and said is String:
		var chosen: Variant = _chosen(said, choices(info))
		if chosen != null:
			return type_convert(chosen, type)
		if hint == PROPERTY_HINT_ENUM and type != TYPE_INT or type == TYPE_INT and not said.is_valid_int():
			return _no(said, info)
	if said is float or said is int:
		match type:
			TYPE_INT: return int(said) if said == floorf(said) else _no(said, info)
			TYPE_FLOAT: return float(said)
			TYPE_BOOL: return said != 0.0 if said in [0.0, 1.0] else _no(said, info)
			TYPE_STRING, TYPE_STRING_NAME: return type_convert(str(int(said)) if said == floorf(said) else str(said), type)
	if type == TYPE_ARRAY and said is Array:
		return _list(said, info)
	if type == TYPE_DICTIONARY and said is Dictionary:
		return _bag(said, info)
	if typeof(said) == type:
		return said
	if said is Array:
		return _parts(said, info)
	if said is Dictionary and PARTS.has(type) and said.has("x") and said.has("y"):
		return _parts(["x", "y", "z", "w"].filter(func(k: String) -> bool: return said.has(k)).map(func(k: String) -> Variant: return said[k]), info)
	if said is String:
		return _text(said, info)
	return _no(said, info)


func _text(said: String, info: Dictionary) -> Variant:
	var type: int = info.type
	if type in [TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH]:
		return type_convert(said, type)
	if type == TYPE_COLOR:
		if Color.html_is_valid(said):
			return Color.html(said)
		var named := Color.from_string(said, Color(-1, 0, 0))
		if named.r >= 0:
			return named
	if not "Object(" in said and not "Resource(" in said:
		var read: Variant = str_to_var(said)
		if typeof(read) == type or type == TYPE_FLOAT and read is int:
			return type_convert(read, type)
	return _no(said, info)


func _numbers(said: Array) -> bool:
	return said.all(func(x: Variant) -> bool: return x is float or x is int)


func _parts(said: Array, info: Dictionary) -> Variant:
	var type: int = info.type
	if type >= TYPE_PACKED_BYTE_ARRAY and type < TYPE_MAX:
		var part := {TYPE_PACKED_VECTOR2_ARRAY: TYPE_VECTOR2, TYPE_PACKED_VECTOR3_ARRAY: TYPE_VECTOR3, TYPE_PACKED_COLOR_ARRAY: TYPE_COLOR, TYPE_PACKED_STRING_ARRAY: TYPE_STRING, TYPE_PACKED_VECTOR4_ARRAY: TYPE_VECTOR4}
		var one := {"type": part.get(type, TYPE_FLOAT if type in [TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY] else TYPE_INT)}
		var all := said.map(func(x: Variant) -> Variant: return _fit(x, one) if wrong == "" else null)
		return type_convert(all, type) if wrong == "" else null
	if not PARTS.has(type) or not said.size() in PARTS[type] or not _numbers(said):
		return _no(said, info)
	if type == TYPE_COLOR and said.any(func(x: float) -> bool: return x > 16):
		return _no(said, info, "%s does not fit; the parts of a colour go from 0 to 1, or say \"#ff8800\"" % shown(said))
	if type in [TYPE_VECTOR2I, TYPE_VECTOR3I, TYPE_VECTOR4I, TYPE_RECT2I] and said.any(func(x: float) -> bool: return x != floorf(x)):
		return _no(said, info)
	var numbers := said + [1.0] if type == TYPE_COLOR and said.size() == 3 else said
	return str_to_var("%s(%s)" % [type_string(type), ", ".join(numbers.map(func(x: float) -> String: return var_to_str(x)))])


func _bits(said: Array, info: Dictionary) -> Variant:
	var out := 0
	var names := choices(info)
	var kind: String = LAYERS.get(info.hint, "")
	for i in range(1, 33):
		var name := str(ProjectSettings.get_setting("layer_names/%s/layer_%d" % [kind, i], "")) if kind != "" else ""
		if name != "":
			names[name] = 1 << (i - 1)
	for one: Variant in said:
		var bit: Variant = _chosen(one, names)
		if bit == null and kind != "" and str(one).is_valid_float() and float(one) >= 1 and float(one) <= 32:
			bit = 1 << (int(float(one)) - 1)
		if bit == null:
			return _no(one, info, "there is no %s %s; %s" % ["flag" if kind == "" else "layer", shown(one), "there is: " + ", ".join(names.keys()) if names else "no layer has a name yet. Say its number, 1 to 32, or name it: project op=set name=layer_names/%s/layer_1" % kind])
		out |= int(bit)
	return out


func _list(said: Array, info: Dictionary) -> Variant:
	var one := inner(info.hint_string) if info.get("hint", 0) in [PROPERTY_HINT_TYPE_STRING, PROPERTY_HINT_ARRAY_TYPE] and ":" in info.hint_string else {"type": TYPE_NIL}
	if info.get("hint", 0) == PROPERTY_HINT_ARRAY_TYPE and one.type == TYPE_NIL:
		one = {"type": TYPE_OBJECT, "hint": PROPERTY_HINT_RESOURCE_TYPE, "hint_string": info.hint_string} if ClassDB.class_exists(info.hint_string) else one
	var out := []
	for i in said.size():
		out.append(_fit(said[i], one))
		if wrong != "":
			wrong = "number %d of the list: %s" % [i + 1, wrong.trim_prefix("number ")]
			return null
	return out


func _bag(said: Dictionary, info: Dictionary) -> Variant:
	var kinds: PackedStringArray = info.hint_string.split(";") if info.get("hint", 0) == PROPERTY_HINT_TYPE_STRING else PackedStringArray()
	var key := inner(kinds[0]) if kinds.size() == 2 else {"type": TYPE_NIL}
	var one := inner(kinds[1]) if kinds.size() == 2 else {"type": TYPE_NIL}
	var out := {}
	for k: String in said:
		var name: Variant = _fit(float(k) if k.is_valid_float() and key.type in [TYPE_INT, TYPE_FLOAT] else k, key)
		out[name] = _fit(said[k], one) if wrong == "" else null
		if wrong != "":
			wrong = "\"%s\": %s" % [k, wrong]
			return null
	return out


## A place without a type: a whole number is an int, "Vector2(1, 2)" is one, all else stays what it was in JSON.
func _free(said: Variant) -> Variant:
	if said is float:
		return int(said) if said == floorf(said) and absf(said) < 1e15 else said
	if said is Array:
		return _list(said, {"hint": 0})
	if said is Dictionary:
		return maker.call(said, "Resource") if said.has("new") and maker.is_valid() else _bag(said, {"hint": 0})
	if said is String and said.get_slice("(", 0) in PARTS.keys().map(type_string) and said.ends_with(")"):
		var read: Variant = str_to_var(said)
		return read if read != null else said
	return said


func _resource(said: Variant, info: Dictionary) -> Variant:
	var want := wanted(info)
	if said is Dictionary and said.has("new") and maker.is_valid():
		return maker.call(said, want)
	if not said is String or said == "":
		return _no(said, info)
	var path: String = said if "://" in said else "res://" + said
	if not ResourceLoader.exists(path):
		return _no(said, info, "there is no file %s%s" % [path, _twin(path)])
	var res := ResourceLoader.load(path)
	if res == null:
		return _no(said, info, "%s can not be loaded; what is wrong with it: project op=broken" % path)
	if not is_a(res, want):
		return _no(said, info, "%s is a %s, but this wants %s" % [path, name_of(res), want])
	return res


## Files of that name elsewhere, or names like it in the same folder.
static func _twin(path: String) -> String:
	var near := GtLike.near(path.get_file(), Array(ResourceLoader.list_directory(path.get_base_dir())), 3)
	return "; like it: %s" % ", ".join(near.map(func(f: String) -> String: return path.get_base_dir().path_join(f))) if near else ""


static func name_of(object: Object) -> String:
	var script: Script = object if object is Script and object.get_global_name() != &"" else object.get_script()
	return script.get_global_name() if script and script.get_global_name() != &"" else object.get_class()


## Is it one of these classes ("Shape2D" or "CanvasItemMaterial,ShaderMaterial")? Classes of the game's scripts count too.
static func is_a(object: Object, wanted_text: String, script: Script = null) -> bool:
	for want in wanted_text.split(",", false):
		want = want.strip_edges()
		if want in ["", "Resource", "Object"] or ClassDB.class_exists(want) and ClassDB.is_parent_class(object.get_class(), want):
			return true
		var s: Script = script if script else object.get_script()
		while s:
			if s.get_global_name() == want or s.resource_path == want:
				return true
			s = s.get_base_script()
	return false

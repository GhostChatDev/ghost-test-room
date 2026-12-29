@tool
extends RefCounted
## A value from JSON as the type that a property of a node has.
##   var it := value.fit([1, 2], info)          info: one entry of get_property_list(); value.wrong is "" when it is good
## [1, 2] for vectors, rects and colours (or "#ff8800", "red"), "Vector2(1, 2)" for all of them, "res://art/hero.png" for a file,
## {"new": "CircleShape2D", "radius": 6} for a resource inside the scene, the name for a choice: "Center".
@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us

const PARTS: Dictionary[int, Array] = {
	TYPE_VECTOR2: [2], TYPE_VECTOR2I: [2], TYPE_VECTOR3: [3], TYPE_VECTOR3I: [3], TYPE_VECTOR4: [4], TYPE_VECTOR4I: [4], TYPE_RECT2: [4], TYPE_RECT2I: [4],
	TYPE_COLOR: [3, 4], TYPE_QUATERNION: [4], TYPE_PLANE: [4], TYPE_AABB: [6], TYPE_TRANSFORM2D: [6], TYPE_BASIS: [9], TYPE_TRANSFORM3D: [12],
}

var wrong: String = ""


func fit(said: Variant, info: Dictionary) -> Variant:
	wrong = ""
	return _fit(said, info)


## The entry of a property, or {} and in `wrong` the names that come near.
func about(object: Object, name: String) -> Dictionary:
	wrong = ""
	var names := {}
	for info in object.get_property_list():
		if info.usage & (PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_STORAGE):
			names[info.name] = info
	if not names.has(name):
		wrong = "%s has no property %s%s" % [_name(object), name, near(name, names.keys())]
	return names.get(name, {})


static func near(word: String, all: Array) -> String:
	var hits := all.filter(func(n: String) -> bool: return n.similarity(word) > 0.4 or word.length() > 2 and word.to_lower() in n.to_lower())
	hits.sort_custom(func(a: String, b: String) -> bool: return a.similarity(word) > b.similarity(word))
	return "; near: " + ", ".join(hits.slice(0, 4)) if hits else ""


static func _name(object: Object) -> String:
	var script: Script = object.get_script()
	return str(script.get_global_name()) if script and script.get_global_name() != &"" else object.get_class()


func _no(said: Variant, info: Dictionary, why: String = "") -> Variant:
	if wrong == "":
		wrong = why if why != "" else "%s does not fit %s, a %s" % [JSON.stringify(said).left(80), info.get("name", "it"), info.hint_string if info.type == TYPE_OBJECT else type_string(info.type)]
	return null


func _fit(said: Variant, info: Dictionary) -> Variant:
	var type: int = info.type
	if type == TYPE_OBJECT:
		return _resource(said, info)
	if type == TYPE_NIL:
		return int(said) if said is float and said == floorf(said) else said
	if said is String and info.get("hint", 0) in [PROPERTY_HINT_ENUM, PROPERTY_HINT_FLAGS] and not said.is_valid_int():
		return _choice(said, info)
	if said is float:
		match type:
			TYPE_INT: return int(said) if said == floorf(said) else _no(said, info)
			TYPE_FLOAT: return said
			_: return _no(said, info)
	if typeof(said) == type and type != TYPE_ARRAY:
		return said
	if said is Array and type == TYPE_ARRAY:
		return _list(said, info)
	if said is Array and PARTS.has(type) and said.size() in PARTS[type] and said.all(func(x: Variant) -> bool: return x is float):
		return str_to_var("%s(%s)" % [type_string(type), ", ".join((said + [1.0] if type == TYPE_COLOR and said.size() == 3 else said).map(func(x: float) -> String: return var_to_str(x)))])
	if said is Array and type >= TYPE_PACKED_BYTE_ARRAY and type < TYPE_MAX:
		var part: int = {TYPE_PACKED_STRING_ARRAY: TYPE_STRING, TYPE_PACKED_VECTOR2_ARRAY: TYPE_VECTOR2, TYPE_PACKED_VECTOR3_ARRAY: TYPE_VECTOR3, TYPE_PACKED_COLOR_ARRAY: TYPE_COLOR}.get(type, TYPE_FLOAT)
		return type_convert(said.map(func(x: Variant) -> Variant: return _fit(x, {"type": part, "name": info.get("name", "")})), type) if wrong == "" else null
	if said is String:
		return _text(said, info)
	return _no(said, info)


func _text(said: String, info: Dictionary) -> Variant:
	if info.type in [TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH]:
		return type_convert(said, info.type)
	if info.type == TYPE_COLOR and (Color.html_is_valid(said) or Color.from_string(said, Color(-1, 0, 0)).r >= 0):
		return Color.from_string(said, Color.WHITE)
	var read: Variant = str_to_var(said) if not "Object(" in said and not "Resource(" in said else null
	return type_convert(read, info.type) if typeof(read) == info.type or info.type == TYPE_FLOAT and read is int else _no(said, info)


func _choice(said: String, info: Dictionary) -> Variant:
	var names: PackedStringArray = []
	var next := 1 if info.hint == PROPERTY_HINT_FLAGS else 0
	for one: String in String(info.hint_string).split(",", false):
		var name := one.get_slice(":", 0).strip_edges()
		var number := int(one.get_slice(":", 1)) if ":" in one else next
		if name.to_lower().replace(" ", "") == said.to_lower().replace(" ", "").replace("_", ""):
			return number if info.type == TYPE_INT else name
		names.append(name)
		next = number * 2 if info.hint == PROPERTY_HINT_FLAGS else number + 1
	return _no(said, info, "%s is none of %s" % [said, ", ".join(names)])


func _list(said: Array, info: Dictionary) -> Variant:
	var kind := {"type": TYPE_NIL, "name": info.get("name", "")}
	if info.get("hint", 0) == PROPERTY_HINT_TYPE_STRING and ":" in info.hint_string:            # "24/17:Texture2D"
		var first: String = info.hint_string.get_slice(":", 0)
		kind = {"type": int(first.get_slice("/", 0)), "hint": int(first.get_slice("/", 1)), "hint_string": info.hint_string.substr(first.length() + 1), "name": info.get("name", "")}
	var out := said.map(func(x: Variant) -> Variant: return _fit(x, kind) if wrong == "" else null)
	return out if wrong == "" else null


func _resource(said: Variant, info: Dictionary) -> Variant:
	var want: String = info.get("hint_string", "")
	if info.get("hint", 0) == PROPERTY_HINT_NODE_TYPE:
		return _no(said, info, "%s is a node; that can not be set here, scene op=edit can" % info.name)
	var it: Resource = null
	if said is Dictionary and said.get("new") is String:
		if not ClassDB.is_parent_class(said.new, "Resource") or not ClassDB.can_instantiate(said.new):
			return _no(said, info, "%s is no resource that can be made" % said.new)
		it = ClassDB.instantiate(said.new)
		for key: String in said:
			if key != "new":
				var inner := about(it, key)
				var value: Variant = _fit(said[key], inner) if wrong == "" else null
				if wrong != "":
					return null
				it.set(key, value)
	elif said is String and said != "":
		var path: String = said if "://" in said else "res://" + said
		if not ResourceLoader.exists(path):
			return _no(said, info, "there is no file %s" % path)
		it = ResourceLoader.load(path)
	if it == null:
		return _no(said, info)
	if want != "" and not Array(want.split(",")).any(func(w: String) -> bool: return it.is_class(w) or it.get_script() and it.get_script().get_global_name() == w):
		return _no(said, info, "%s is a %s, but %s wants a %s" % [said if said is String else said.new, it.get_class(), info.get("name", "it"), want])
	return it

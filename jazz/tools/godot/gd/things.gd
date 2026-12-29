extends RefCounted
## The objects that a file describes, as engine objects WITHOUT their script: no code of the game runs, and what a broken script would
## lose is still in the text. The variables of the script are read from its list and kept as text.
##   var things := GtThings.new(doc, ears)
##   var thing := things.make("CircleShape2D")          or a class_name, or "res://game/weapon.gd"; null: things.wrong says why
##   things.change(thing, "position", [1, 2])           {"position": "Vector2(1, 2)"}: every line that must change; {} when nothing does
##   things.sub("CircleShape2D_x1")                     the thing behind a sub_resource of the file
##   things.text(value)                                 the value as Godot writes it; new resources become sections of the file

const GtDoc := preload("doc.gd")
const GtFit := preload("fit.gd")
const GtLike := preload("like.gd")
const NEVER: Array[String] = ["name", "owner", "script", "scene_file_path", "multiplayer", "resource_path", "resource_scene_unique_id"]

var doc: GtDoc
var ears: Logger
var fit := GtFit.new()
var wrong: String = ""
var _ids: Dictionary[Object, String] = {}            # which sub_resource of the file it is
var _made: Dictionary[Object, GtThing] = {}
var _subs: Dictionary[String, GtThing] = {}
var _mark: String = "res://%d.tres::" % randi()      # resources from the file are found again under this name


class GtThing:
	var object: Object
	var code: Script = null
	var broken: String = ""                         # why its script can not be read
	var lines: Dictionary[String, String] = {}      # variables of the script that are set, as text

	## All that can be set, in the order in which Godot writes it.
	func infos() -> Array[Dictionary]:
		var out := object.get_property_list()
		if code:
			out.append_array(code.get_script_property_list().filter(func(p: Dictionary) -> bool: return p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE))
		return out.filter(func(p: Dictionary) -> bool: return p.usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_CATEGORY | PROPERTY_USAGE_SUBGROUP) == 0)

	func info(name: String) -> Dictionary:
		if name.begins_with("metadata/"):
			return {"name": name, "type": TYPE_NIL, "usage": PROPERTY_USAGE_DEFAULT}
		for p in infos():
			if p.name == name:
				return p
		if name.begins_with("libraries/") and object is AnimationMixer:       # it knows only those it has
			return {"name": name, "type": TYPE_OBJECT, "hint_string": "AnimationLibrary", "usage": PROPERTY_USAGE_DEFAULT}
		return {}

	func order() -> PackedStringArray:
		return PackedStringArray(infos().filter(func(p: Dictionary) -> bool: return p.usage & PROPERTY_USAGE_STORAGE).map(func(p: Dictionary) -> String: return p.name))

	func settable() -> Array:
		return infos().filter(func(p: Dictionary) -> bool: return p.usage & (PROPERTY_USAGE_STORAGE | PROPERTY_USAGE_EDITOR) and not p.name in NEVER).map(func(p: Dictionary) -> String: return p.name)

	func ours(name: String) -> bool:
		return code != null and not name in object and info(name).get("usage", 0) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0


func _init(to: GtDoc, hears: Logger) -> void:
	doc = to
	ears = hears
	fit.maker = _new


func _no(why: String) -> Variant:
	if wrong == "":
		wrong = why
	return null


func free_all() -> void:
	for object: Object in _made:
		if object is Node:
			object.free()


## -- making ---------------------------------------------------------------------------------------------------------------------------

func script_at(path: String) -> Script:
	ears.take()
	var script := ResourceLoader.load(path) as Script if ResourceLoader.exists(path) else null
	var said: PackedStringArray = ears.take()
	if script == null or script.get_instance_base_type() == &"":
		said = said if said or script == null else ears.against(path)
		return _no("%s %s" % [path, "has a mistake, mend it first: " + (said[0] if said else "it can not be read") if ResourceLoader.exists(path) else "is not there"])
	return script


func make(kind: String, below: String = "Resource") -> GtThing:
	wrong = ""
	var thing := GtThing.new()
	var type := kind
	if not ClassDB.class_exists(kind):
		var path := kind if kind.begins_with("res://") else ""
		for one in ProjectSettings.get_global_class_list():
			path = one.path if one["class"] == kind else path
		if path == "":
			return _no("there is no class \"%s\"%s" % [kind, GtLike.of(kind, Array(ClassDB.get_inheriters_from_class(below.get_slice(",", 0))) + ProjectSettings.get_global_class_list().map(func(c: Dictionary) -> String: return c["class"]))])
		thing.code = script_at(path)
		if thing.code == null:
			return null
		type = thing.code.get_instance_base_type()
	if not ClassDB.can_instantiate(type):
		return _no("%s can not be made itself; one of: %s" % [type, ", ".join(Array(ClassDB.get_inheriters_from_class(type)).filter(ClassDB.can_instantiate).slice(0, 12))])
	thing.object = ClassDB.instantiate(type)
	_made[thing.object] = thing
	return thing


## {"new": "CircleShape2D", "radius": 6} for fit.gd.
func _new(said: Dictionary, want: String) -> Variant:
	var thing := make(str(said.new), want)
	if thing == null or not thing.object is Resource:
		fit.wrong = wrong if thing == null else "%s is no resource" % said.new
		wrong = ""
		return null
	if not GtFit.is_a(thing.object, want, thing.code):
		fit.wrong = "%s does not fit; this wants %s%s" % [said.new, want, GtLike.of(str(said.new), ClassDB.get_inheriters_from_class(want.get_slice(",", 0)))]
		return null
	var rest := said.duplicate()
	rest.erase("new")
	change_all(thing, rest)
	fit.wrong = "" if wrong == "" else "{\"new\": \"%s\"}: %s" % [said.new, wrong]
	wrong = ""                                      # the one who asked says it, with the name of the property before it
	return thing.object if fit.wrong == "" else null


## The thing behind a sub_resource, with all its lines.
func sub(id: String) -> GtThing:
	if _subs.has(id):
		return _subs[id]
	var section: GtDoc.GtSection = doc.by_id("sub_resource", id)
	if section == null:
		return _no("the file has no sub_resource \"%s\"" % id)
	var thing := make(section.word("type"))
	if thing:
		_subs[id] = thing
		_ids[thing.object] = id
		(thing.object as Resource).take_over_path(_mark + id)
		fill(thing, doc, section)
	return thing


## Puts the lines of a section into a thing. What does not work is left out: the text still has it.
func fill(thing: GtThing, from: GtDoc, section: GtDoc.GtSection) -> void:
	if section.has("script"):
		var path := path_in(from, section.value("script"))
		wrong = ""
		thing.code = script_at(path) if path != "" else null
		thing.broken = wrong
		wrong = ""
	for line in section.lines:
		if line.name != "script":
			if thing.ours(line.name):
				thing.lines[line.name] = line.raw
				continue
			thing.object.set(line.name, read(from, line.raw))
			if thing.object.get(line.name) == null and thing.info(line.name).is_empty():
				thing.lines[line.name] = line.raw       # nobody knows it, for now
	ears.take()


static func path_in(from: GtDoc, raw: String) -> String:
	for ref: Array in GtDoc.refs(raw):
		var section: GtDoc.GtSection = from.by_id("ext_resource", ref[1]) if ref[0] == "Ext" else null
		return GtDoc.goal(section)
	return ""


## A value from the text of a file. Only for our own file its sub_resources are real.
func read(from: GtDoc, raw: String) -> Variant:
	var text := raw
	for ref: Array in GtDoc.refs(raw):
		var path := ""
		if ref[0] == "Ext":
			path = path_in(from, "ExtResource(\"%s\")" % ref[1])
			path = path if ResourceLoader.exists(path) else ""
		elif from == doc:
			path = _mark + ref[1] if sub(ref[1]) else ""
		var regex := RegEx.create_from_string("%sResource\\(\\s*\"%s\"\\s*\\)" % [ref[0], ref[1]])
		text = regex.sub(text, "Resource(\"%s\")" % path if path != "" else "null", true)
	return str_to_var(text)


## -- changing -------------------------------------------------------------------------------------------------------------------------

func _stored(thing: GtThing) -> Dictionary:
	var out := {}
	for p in thing.object.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE:
			out[p.name] = thing.object.get(p.name)
	return out


static func same(a: Variant, b: Variant) -> bool:
	if a is Object or b is Object or a == null or b == null:
		return is_same(a, b)
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(a, b)
	return typeof(a) == typeof(b) and (a.is_equal_approx(b) if typeof(a) in [TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4, TYPE_COLOR, TYPE_RECT2, TYPE_TRANSFORM2D, TYPE_TRANSFORM3D, TYPE_BASIS, TYPE_QUATERNION] else a == b)


## Does Godot still take a name that it does not list any more? A player with  libraries = {...}  works, but its list says "libraries/walk".
func old_name(type: String, line: GtDoc.GtLine) -> bool:
	var fresh := GtThing.new()
	fresh.object = ClassDB.instantiate(type)
	_made[fresh.object] = fresh
	var was := _stored(fresh)
	fresh.object.set(line.name, read(doc, line.raw))
	var now := _stored(fresh)
	return now.keys().any(func(name: String) -> bool: return not was.has(name) or not same(was[name], now[name]))


## Several at once. What Godot does not take at first (a frame before the number of frames is known) is tried again after the others.
func change_all(thing: GtThing, values: Dictionary, before: GtDoc.GtSection = null) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var left := values.keys()
	while left:
		var again := []
		var first := ""
		for name: String in left:
			var lines := change(thing, name, values[name], before)
			if wrong != "":
				again.append(name)
				first = wrong if first == "" else first
			out.merge(lines, true)
		if again.size() == left.size():
			wrong = first
			return {}
		left = again
	wrong = ""
	return out


func change(thing: GtThing, name: String, said: Variant, before: GtDoc.GtSection = null) -> Dictionary[String, String]:
	wrong = ""
	var none: Dictionary[String, String] = {}
	if ":" in name and not name.begins_with("metadata/"):
		return _part(thing, name.get_slice(":", 0), name.get_slice(":", 1), said, before)
	var info := thing.info(name)
	var kind := GtFit.name_of(thing.code if thing.code else thing.object) if not thing.code or thing.code.get_global_name() != &"" else thing.code.resource_path.get_file()
	if name in NEVER or info.is_empty():
		_no(thing.broken if thing.broken != "" else "%s has no \"%s\"%s" % [kind, name, GtLike.of(name, thing.settable())])
		return none
	if name.begins_with("global_"):
		_no("%s is only known in a running game; set %s" % [name, name.trim_prefix("global_")])
		return none
	if said == null:
		return _back(thing, name)
	var value: Variant = fit.value(said, info)
	if fit.wrong != "":
		_no("%s: %s" % [name, fit.wrong])
		return none
	if thing.ours(name):
		if info.usage & PROPERTY_USAGE_STORAGE == 0:
			_no("%s is a variable of %s without @export, so a scene can not set it" % [name, kind])
			return none
		thing.lines[name] = text(value, info, before)
		return {name: thing.lines[name]}
	return _give(thing, info, value, before)


## "position:x": one number of a value.
func _part(thing: GtThing, name: String, part: String, said: Variant, before: GtDoc.GtSection) -> Dictionary[String, String]:
	var none: Dictionary[String, String] = {}
	var held: Variant = str_to_var(thing.lines.get(name, "null")) if thing.ours(name) else thing.object.get(name)
	if held == null and not thing.info(name).is_empty():
		held = type_convert(null, thing.info(name).type)
	var parts: Array = {TYPE_COLOR: ["r", "g", "b", "a"], TYPE_VECTOR2: ["x", "y"], TYPE_VECTOR2I: ["x", "y"], TYPE_VECTOR3: ["x", "y", "z"], TYPE_VECTOR3I: ["x", "y", "z"], TYPE_VECTOR4: ["x", "y", "z", "w"], TYPE_RECT2: ["position", "size"]}.get(typeof(held), [])
	if not part in parts:
		_no("%s has no \"%s:%s\"%s" % [thing.object.get_class(), name, part, "; it has %s" % ", ".join(parts.map(func(p: String) -> String: return name + ":" + p)) if parts else ""])
		return none
	var value: Variant = fit.value(said, {"type": TYPE_VECTOR2 if typeof(held) == TYPE_RECT2 else TYPE_INT if typeof(held) in [TYPE_VECTOR2I, TYPE_VECTOR3I] else TYPE_FLOAT})
	if fit.wrong != "":
		_no("%s:%s: %s" % [name, part, fit.wrong])
		return none
	held[part] = value
	return change(thing, name, var_to_str(held), before)


## Sets it in the engine object and looks what really changed: size of a Control moves its offsets, rotation_degrees becomes rotation.
func _give(thing: GtThing, info: Dictionary, value: Variant, before: GtDoc.GtSection) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var was := _stored(thing)
	ears.take()
	thing.object.set(info.name, value)
	var got: Variant = thing.object.get(info.name)
	var said: PackedStringArray = ears.take()
	if said or not (same(got, value) or typeof(value) >= TYPE_CALLABLE and typeof(got) == typeof(value)):
		_no("Godot does not take %s = %s: %s" % [info.name, _short(value), said[0] if said else "it makes %s of it" % _short(got)])
		return out
	var now := _stored(thing)
	for name: String in now:
		if not was.has(name) or not same(was[name], now[name]):
			out[name] = text(value if name == info.name else now[name], info if name == info.name else {}, before)
	for name: String in was:
		if not now.has(name):
			out[name] = ""
	return out


func _back(thing: GtThing, name: String) -> Dictionary[String, String]:
	if thing.lines.erase(name) or thing.ours(name):
		return {name: ""}
	thing.object.set(name, ClassDB.class_get_property_default_value(thing.object.get_class(), name))
	ears.take()
	return {name: ""}


static func _short(value: Variant) -> String:
	return GtFit.name_of(value) if value is Object else var_to_str(value).left(80)


## Is it what Godot would have without the line?
func standard(thing: GtThing, name: String, raw: String) -> bool:
	if thing.ours(name):
		return "Resource(" not in raw and same(str_to_var(raw), thing.code.get_property_default_value(name))
	var usual: Variant = ClassDB.class_get_property_default_value(thing.object.get_class(), name)
	return raw == "null" and usual == null or usual != null and same(thing.object.get(name), usual)


## -- writing --------------------------------------------------------------------------------------------------------------------------

## Something inside must be written by us, not by Godot: a resource, or in a Windows file a text with a line break.
func _by_hand(value: Variant) -> bool:
	return value is Object or value is String and doc.windows and "\n" in value or value is Array and value.any(_by_hand) or value is Dictionary and (_by_hand(value.keys()) or _by_hand(value.values()))


func text(value: Variant, info: Dictionary = {}, before: GtDoc.GtSection = null) -> String:
	if value is Object:
		return _object(value, before)
	var label := _label(value, info)
	if value is String and _by_hand(value):
		return var_to_str(value).replace("\n", "\\n")                    # a real one would come back as \r\n
	if not value is Array and not value is Dictionary or label == "" and not _by_hand(value):
		return var_to_str(value)
	var inside := ""
	if value is Array:
		inside = "[%s]" % ", ".join(value.map(func(x: Variant) -> String: return text(x, {}, before)))
	else:
		inside = "{\n%s\n}" % ",\n".join(value.keys().map(func(k: Variant) -> String: return "%s: %s" % [text(k, {}, before), text(value[k], {}, before)])) if value else "{}"
	return "%s(%s)" % [label, inside] if label != "" else inside


## "Array[Texture2D]" for a list that only takes these.
func _label(value: Variant, info: Dictionary) -> String:
	if value is Array and value.is_typed() and value.get_typed_class_name() != &"" and value.get_typed_script() == null:
		return "Array[%s]" % value.get_typed_class_name()
	if not (value is Array or value is Dictionary) or info.get("hint", 0) != PROPERTY_HINT_TYPE_STRING or info.hint_string == "":
		return ""
	var names := Array(info.hint_string.split(";")).map(func(h: String) -> String:
		var one := GtFit.inner(h)
		if one.type != TYPE_OBJECT:
			return type_string(one.type) if one.type != TYPE_NIL else "Variant"
		if one.hint == PROPERTY_HINT_NODE_TYPE:
			return ""
		for c in ProjectSettings.get_global_class_list():
			if c["class"] == one.hint_string:
				return "ExtResource(\"%s\")" % doc.external(c.path, "Script")
		return one.hint_string)
	return "" if "" in names else "%s[%s]" % ["Array" if value is Array else "Dictionary", ", ".join(names)]


func _object(object: Object, before: GtDoc.GtSection) -> String:
	if object == null:
		return "null"
	var res := object as Resource
	if not _ids.has(res) and res.resource_path != "" and not "::" in res.resource_path:
		return "ExtResource(\"%s\")" % doc.external(res.resource_path, _kind(res))
	return "SubResource(\"%s\")" % (_ids[res] if _ids.has(res) else _write(res, before))


static func _kind(res: Resource) -> String:
	for kind: String in ["Script", "Texture2D", "AudioStream"]:
		if ClassDB.is_parent_class(res.get_class(), kind) and (kind == "Script" or FileAccess.file_exists(res.resource_path + ".import")):
			return kind
	return res.get_class()


## A new resource becomes a section of its own, before the one that uses it.
func _write(res: Resource, before: GtDoc.GtSection) -> String:
	var id := doc.new_id(res.get_class())
	_ids[res] = id
	var section := doc.fresh("sub_resource", {"type": JSON.stringify(res.get_class()), "id": JSON.stringify(id)}, before)
	pour(_made.get(res), res, section)
	return id


## All that is not standard, as lines of a section.
func pour(thing: GtThing, res: Resource, section: GtDoc.GtSection) -> void:
	for p in res.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.name != "script":
			var value: Variant = res.get(p.name)
			var usual: Variant = ClassDB.class_get_property_default_value(res.get_class(), p.name)
			if value != null and (usual == null or not same(value, usual)):
				section.put(p.name, text(value, {}, section))
	if thing and thing.code:
		section.put("script", "ExtResource(\"%s\")" % doc.external(thing.code.resource_path, "Script"))
		for name in thing.lines:
			section.put(name, thing.lines[name], thing.order())

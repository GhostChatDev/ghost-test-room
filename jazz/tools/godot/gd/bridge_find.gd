@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## Finds nodes by the words a reader has, and reads and writes what is in them.
##   hero                  the one node called so, or with a script hero.gd or a class Hero; big and small letters are the same
##   foe#2                 the second of several      Room/Hero   from the scene      /root/Save   from the root      a name of an autoload
##   hero.velocity.x       a property, and what is inside it; list.0 and dictionary keys too

const PARTS: Dictionary[int, String] = {
	TYPE_VECTOR2: "x y", TYPE_VECTOR2I: "x y", TYPE_VECTOR3: "x y z", TYPE_VECTOR3I: "x y z", TYPE_VECTOR4: "x y z w", TYPE_QUATERNION: "x y z w",
	TYPE_RECT2: "position size end", TYPE_RECT2I: "position size end", TYPE_AABB: "position size end", TYPE_COLOR: "r g b a h s v",
	TYPE_TRANSFORM2D: "x y origin", TYPE_TRANSFORM3D: "basis origin", TYPE_BASIS: "x y z", TYPE_PLANE: "x y z d normal",
}

var why: String = ""                            # why the last one() or read() gave nothing

var _tree: SceneTree
var _seen: Dictionary[String, Array] = {}       # word -> the ids of all nodes that ever had it


func _init(tree: SceneTree) -> void:
	_tree = tree


func all(from: Node = _tree.root) -> Array[Node]:
	var out: Array[Node] = [from]
	for i in 1000000:
		if i >= out.size():
			break
		out.append_array(out[i].get_children())
	return out


func one(words: String) -> Node:
	why = ""
	var name := words.strip_edges()
	if name in ["", "scene", "root"]:
		return _tree.root if name == "root" else _tree.current_scene
	for from: Node in [_tree.current_scene, _tree.root]:
		if from != null and not "#" in name and from.has_node(name):
			return from.get_node(name)
	var number := int(name.get_slice("#", 1)) if "#" in name else 0
	var word := name.get_slice("#", 0)
	var some := many(word)
	if number > 0:
		var ids := _numbers(word, some)
		if number <= ids.size() and is_instance_id_valid(ids[number - 1]):
			return instance_from_id(ids[number - 1]) as Node
		why = "%s is gone." % name if number <= ids.size() else "There is no %s." % name
		if not some.is_empty():
			why += " There is: %s." % ", ".join(some.slice(0, 8).map(func(n: Node) -> String: return way(n)))
	elif some.is_empty():
		why = "%s is gone." % name if _seen.has(word.to_lower()) else "There is no node \"%s\".%s" % [words, _like(name)]
	elif some.size() > 1:
		var paths := some.slice(0, 8).map(func(n: Node) -> String: return way(n))
		why = "\"%s\" fits %d nodes: %s%s. Say one of them." % [name, some.size(), ", ".join(paths), " ..." if some.size() > 8 else ""]
	else:
		return some[0]
	return null


## The numbers behind # stay with their nodes: foe#2 is still foe#2 when foe#1 is gone.
func _numbers(word: String, some: Array[Node]) -> Array:
	var ids: Array = _seen.get_or_add(word.to_lower(), [])
	for n in some:
		if not n.get_instance_id() in ids:
			ids.append(n.get_instance_id())
	return ids


## All nodes that a word fits, the best kind of fit only: name, script, class of Godot, part of a name, group.
func many(word: String) -> Array[Node]:
	var kinds: Array = [[], [], [], [], []]
	var w := word.to_lower()
	for n in all():
		var script := n.get_script() as Script
		var name := n.name.to_lower()
		if name == w:
			kinds[0].append(n)
		elif script != null and w in [script.get_global_name().to_lower(), script.resource_path.get_file().get_basename().to_lower()]:
			kinds[1].append(n)
		elif n.get_class().to_lower() == w:
			kinds[2].append(n)
		elif w.length() > 2 and w in name:
			kinds[3].append(n)
		elif n.is_in_group(word):
			kinds[4].append(n)
	var out: Array[Node] = []
	for kind: Array in kinds:
		if out.is_empty():
			out.assign(kind)
	return out


func _like(word: String) -> String:
	var best := ""
	var most := 0.5
	for n in all():
		var script := n.get_script() as Script
		for name: String in [str(n.name), script.resource_path.get_file().get_basename() if script != null else ""]:
			if name != "" and name.to_lower().similarity(word.to_lower()) > most:
				most = name.to_lower().similarity(word.to_lower())
				best = name
	return " Did you mean \"%s\"?" % best if best != "" else " All of them: game op=tree."


## As short as it can be and still found by one().
func way(n: Node) -> String:
	var scene := _tree.current_scene
	if n == scene:
		return "scene"
	if "@" in str(n.get_path()):                     # a name that Godot made up: its script or class says more
		var script := n.get_script() as Script
		var word := script.resource_path.get_file().get_basename() if script != null and script.resource_path != "" else n.get_class()
		var some := many(word)
		if n in some:
			var ids := _numbers(word, some)
			return word if ids.size() == 1 else "%s#%d" % [word, ids.find(n.get_instance_id()) + 1]
	return str(scene.get_path_to(n)) if scene != null and scene.is_ancestor_of(n) else str(n.get_path())


## The value of "hero.velocity.x"; look at `why` afterwards. chain: every owner on the way, for writing back.
func read(words: String, chain: Array = []) -> Variant:
	var parts := words.strip_edges().split(".")
	var value: Variant = one(parts[0])
	if value == null:
		return null
	for i in range(1, parts.size()):
		chain.append([value, _key(value, parts[i])])
		if not has(value, parts[i]):
			why = "%s has no \"%s\".%s" % [".".join(parts.slice(0, i)), parts[i], _names(value, parts[i])]
			return null
		value = value[_key(value, parts[i])]
	return value


func _key(owner: Variant, word: String) -> Variant:
	if owner is Array or typeof(owner) >= TYPE_PACKED_BYTE_ARRAY:
		return int(word)
	if owner is Dictionary and not (owner as Dictionary).has(word):
		for key: Variant in owner:
			if str(key) == word:
				return key
	return word


func has(owner: Variant, word: String) -> bool:
	if owner is Object:
		return is_instance_valid(owner) and word in owner
	if owner is Dictionary:
		return (owner as Dictionary).has(_key(owner, word))
	if owner is Array or typeof(owner) >= TYPE_PACKED_BYTE_ARRAY:
		return word.is_valid_int() and int(word) >= 0 and int(word) < len(owner)
	return word in PARTS.get(typeof(owner), "").split(" ")


func _names(owner: Variant, word: String) -> String:
	var names: Array = []
	if owner is Object and is_instance_valid(owner):
		names = (owner as Object).get_property_list().filter(func(p: Dictionary) -> bool: return not p.usage & (PROPERTY_USAGE_CATEGORY | PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP)).map(func(p: Dictionary) -> String: return p.name)
		names.sort_custom(func(a: String, b: String) -> bool: return a.similarity(word) > b.similarity(word))
	elif owner is Dictionary:
		names = (owner as Dictionary).keys()
	elif typeof(owner) in PARTS:
		names = Array(PARTS[typeof(owner)].split(" "))
	elif owner is Array:
		return " It is a list of %d." % (owner as Array).size()
	return "" if names.is_empty() else " Near it: %s." % ", ".join(names.slice(0, 6).map(func(n: Variant) -> String: return str(n)))


## Writes; gives {was, now} as text, or {no}.
func write(words: String, value: Variant) -> Dictionary:
	if not "." in words:
		return {"no": "Say the property too: %s.position" % words}
	var chain: Array = []
	var was: Variant = read(words, chain)
	if why != "":
		return {"no": why}
	var before := said(was)
	var new: Variant = fit(value, was)
	if why != "":
		return {"no": why}
	for i in range(chain.size() - 1, -1, -1):        # a Vector2 is a copy: it goes back into its owner, and so on up to an object
		var owner: Variant = chain[i][0]
		if owner is Array and (owner as Array).is_read_only() or owner is Dictionary and (owner as Dictionary).is_read_only():
			return {"no": "%s is a constant and can not be changed." % words}
		owner[chain[i][1]] = new
		if owner is Object:
			break
		new = owner
	return {"was": before, "now": said(read(words))}


## A value from JSON or a shell as the kind that `like` is.
func fit(value: Variant, like: Variant) -> Variant:
	why = ""
	var type := typeof(like)
	if value is String and not type in [TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH, TYPE_COLOR]:
		var text: String = value
		if text.begins_with("res://"):
			return load(text)
		var made: Variant = str_to_var(text)
		value = made if made != null or text == "null" else value
	if type == TYPE_NIL or typeof(value) == type:
		return int(value) if type == TYPE_NIL and value is float and value == floorf(value) else value
	if value is Array and type in PARTS:
		var n: Array = value
		match type:
			TYPE_VECTOR2 when n.size() == 2: return Vector2(n[0], n[1])
			TYPE_VECTOR2I when n.size() == 2: return Vector2i(int(n[0]), int(n[1]))
			TYPE_VECTOR3 when n.size() == 3: return Vector3(n[0], n[1], n[2])
			TYPE_VECTOR3I when n.size() == 3: return Vector3i(int(n[0]), int(n[1]), int(n[2]))
			TYPE_RECT2 when n.size() == 4: return Rect2(n[0], n[1], n[2], n[3])
			TYPE_COLOR when n.size() in [3, 4]: return Color(n[0], n[1], n[2], n[3] if n.size() == 4 else 1.0)
	elif type == TYPE_COLOR and value is String and Color.html_is_valid(value) or type == TYPE_COLOR and value is String and Color.from_string(value, Color(0, 0, 0, 0)).a > 0.0:
		return Color.from_string(value, Color.WHITE)
	elif type == TYPE_ARRAY and value is Array:
		return value
	elif type_convert(value, type) != null and (type in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] and typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] or type in [TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH] or typeof(value) >= TYPE_ARRAY and type >= TYPE_ARRAY):
		return type_convert(value, type)
	elif type == TYPE_OBJECT and value == null:
		return null
	why = "%s does not fit: here stands %s (%s)." % [said(value), said(like), type_string(type)]
	return null


## A value in words, numbers to the last digit.
func said(value: Variant, deep: int = 0) -> String:
	if typeof(value) >= TYPE_PACKED_BYTE_ARRAY:
		value = Array(value)
	match typeof(value):
		TYPE_OBJECT:
			if not is_instance_valid(value):
				return "null" if value == null else "(freed)"
			if value is Node:
				return "%s (%s)" % [way(value), kind(value)]
			var path := (value as Resource).resource_path if value is Resource else ""
			return "<%s%s>" % [kind(value), " " + path if path != "" else ""]
		TYPE_ARRAY, TYPE_DICTIONARY when deep > 2:
			return "%s of %d" % ["list" if value is Array else "dictionary", len(value)]
		TYPE_ARRAY:
			var some := (value as Array).slice(0, 20).map(func(v: Variant) -> String: return said(v, deep + 1))
			return "[%s%s]" % [", ".join(some), ", ... %d in all" % len(value) if len(value) > 20 else ""]
		TYPE_DICTIONARY:
			var some := (value as Dictionary).keys().slice(0, 20).map(func(k: Variant) -> String: return "%s: %s" % [k, said(value[k], deep + 1)])
			return "{%s%s}" % [", ".join(some), ", ... %d in all" % len(value) if len(value) > 20 else ""]
		TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return "(%s)" % type_string(typeof(value)).to_lower()
	var text := var_to_str(value)
	return text if text.length() < 400 else text.left(400) + " ..."


## "ActHero, CharacterBody2D"
func kind(o: Object) -> String:
	var script := o.get_script() as Script
	if script == null:
		return o.get_class()
	var name := str(script.get_global_name())
	return "%s, %s" % [name if name != "" else script.resource_path.get_file(), o.get_class()]

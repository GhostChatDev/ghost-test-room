@tool
extends "nodes.gd"
## The steps of `editor op=edit`, with the words of `scene op=edit`: {"do": "set", "node": "Hero", "set": {"speed": 90}}.
## _step() does one at once and gives it back in words; `wrong` says why not.
@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us

const KEYS: Dictionary[String, Array] = {
	"add": ["type", "name", "in", "at", "set", "script"], "instance": ["scene", "name", "in", "at", "set"], "set": ["node", "set"], "remove": ["node"],
	"move": ["node", "in", "at"], "rename": ["node", "name"], "attach": ["node", "script", "set"],
}
const NEEDS: Dictionary[String, Array] = {
	"add": ["type"], "instance": ["scene"], "set": ["node", "set"], "remove": ["node"], "move": ["node"], "rename": ["node", "name"], "attach": ["node", "script"],
}


func _step(step: Dictionary) -> String:
	var what := str(step.get("do", ""))
	if not KEYS.has(what):
		return _no("there is no step \"%s\"; there is %s. Signals and groups: save, then scene op=edit and editor op=reload" % [what, ", ".join(KEYS.keys())])
	for key: String in step:
		if key != "do" and not key in KEYS[what]:
			return _no("%s takes no \"%s\"; it takes %s" % [what, key, ", ".join(KEYS[what])])
	for key: String in NEEDS[what]:
		if not step.has(key):
			return _no("%s needs \"%s\"" % [what, key])
	if step.has("set") and not step.set is Dictionary:
		return _no("\"set\" is like {\"position\": [1, 2]}")
	var node: Node = null
	if step.has("node"):
		node = find(str(step.node))
		if node == null:
			return ""
	return call("_do_" + what, node, step)


func _do_add(_node: Node, step: Dictionary) -> String:
	var type := str(step.type)
	var script: Script = null
	for one in ProjectSettings.get_global_class_list():
		if one["class"] == type:
			script = load(one.path)
			type = script.get_instance_base_type()
	if not ClassDB.is_parent_class(type, "Node") or not ClassDB.can_instantiate(type) or script and script.is_abstract():
		return _no("%s is no node that can be made%s" % [step.type, Value.near(str(step.type), Array(ClassDB.get_inheriters_from_class("Node")))])
	var node: Node = ClassDB.instantiate(type)
	node.name = str(step.type)
	if script:
		node.set_script(script)
	return _plant(node, step, "add %s" % step.type)


func _do_instance(_node: Node, step: Dictionary) -> String:
	var path: String = step.scene if "://" in str(step.scene) else "res://" + str(step.scene)
	var scene: PackedScene = load(path) if ResourceLoader.exists(path, "PackedScene") else null
	if scene == null:
		return _no("there is no scene %s" % path)
	if _within(path, _root().scene_file_path, {}):
		return _no("%s has this scene in it, so it can not go into it" % path)
	return _plant(scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE), step, "place %s" % path.get_file())


func _within(path: String, wanted: String, done: Dictionary) -> bool:
	done[path] = true
	return path == wanted or Array(ResourceLoader.get_dependencies(path)).any(func(need: String) -> bool:
		var file := need.get_slice("::", 2) if "::" in need else need
		return file.get_extension() in ["tscn", "scn"] and not done.has(file) and _within(file, wanted, done))


func _plant(node: Node, step: Dictionary, said: String) -> String:
	var parent := find(str(step.get("in", ".")))
	if parent == null or not _ours(parent):
		node.free()
		return _no("%s belongs to another scene; open that one" % step.get("in"))
	if step.has("name"):
		if not _named(parent, str(step.name)):
			node.free()
			return ""
		node.name = str(step.name)
	_go(parent, ["add_child", node, true], ["remove_child", node], node)
	if step.has("at"):
		_go(parent, ["move_child", node, clampi(int(step.at), 0, parent.get_child_count() - 1)], [])
	_go(node, ["set_owner", _root()], [])
	if step.has("script"):
		_do_attach(node, step)
	elif step.has("set"):
		_do_set(node, step)
	return "%s as %s" % [said, _path(node)]


func _named(parent: Node, name: String) -> bool:
	if name == "" or name.validate_node_name() != name:
		_no("\"%s\" can not be the name of a node" % name)
	elif parent.has_node(NodePath(name)):
		_no("%s has a node %s already" % [_path(parent), name])
	return wrong == ""


func _do_set(node: Node, step: Dictionary) -> String:
	if not _ours(node):
		return _no("%s belongs to %s; open that scene" % [_path(node), node.owner.scene_file_path])
	var said: PackedStringArray = []
	for name: String in step.set:
		if name in ["script", "name", "owner"]:
			return _no("%s is no value; there is the step %s" % [name, {"script": "attach", "name": "rename"}.get(name, "move")])
		var info := _value.about(node, name)
		var value: Variant = _value.fit(step.set[name], info) if info else null
		if _value.wrong != "":
			return _no(_value.wrong)
		var old: Variant = node.get(name)
		_go(node, ["set", name, value], ["set", name, old])
		var now: Variant = node.get(name)
		if var_to_str(now) == var_to_str(old) and var_to_str(now) != var_to_str(value):
			return _no("%s does not take %s; it stays %s" % [name, JSON.stringify(step.set[name]), var_to_str(old).left(80)])
		said.append("%s = %s" % [name, step.set[name] if now is Object else var_to_str(now).left(60)])
	return "set %s: %s" % [_path(node), ", ".join(said)]


## Everything below a node that is saved in this scene; the owner is lost when the node leaves the scene.
func _owned(node: Node) -> Array[Node]:
	return _all(node).filter(func(n: Node) -> bool: return n.owner == _root())


func _leave(node: Node, gone: Node) -> void:
	for one in _owned(node):
		_go(one, [], ["set_owner", _root()])
	_go(node.get_parent(), [], ["move_child", node, node.get_index()])
	_go(node.get_parent(), ["remove_child", node], ["add_child", node, true], null, gone)


func _do_remove(node: Node, _step_said: Dictionary) -> String:
	if not _mine(node, "removed"):
		return ""
	var path := _path(node)
	var inside := _all(node)
	for one: Array in _pointers():
		if one[2] in inside and not one[0] in inside:
			_notes.append("%s of %s pointed to %s" % [one[1], _path(one[0]), path])
	for one in inside:
		EditorInterface.get_selection().remove_node(one)
	if EditorInterface.get_inspector().get_edited_object() in inside:
		EditorInterface.inspect_object(null)
	_leave(node, node)
	return "remove %s" % path


func _do_move(node: Node, step: Dictionary) -> String:
	var parent := find(str(step.get("in", _path(node.get_parent()) if node != _root() else ".")))
	if parent == null or not _mine(node, "moved"):
		return ""
	if parent == node or node.is_ancestor_of(parent):
		return _no("%s can not go into itself" % _path(node))
	if not _ours(parent):
		return _no("%s belongs to another scene; open that one" % _path(parent))
	var from := _path(node)
	var last := parent.get_child_count() - (1 if parent == node.get_parent() else 0)
	var at := clampi(int(step.get("at", last)), 0, last)
	if parent == node.get_parent():
		_go(parent, ["move_child", node, at], ["move_child", node, node.get_index()])
		return "move %s to place %d" % [from, at]
	if not _named(parent, str(node.name)):
		return ""
	var pointers := _pointers()
	var owned := _owned(node)
	_leave(node, null)
	_go(parent, ["add_child", node, true], ["remove_child", node])
	_go(parent, ["move_child", node, at], [])
	for one in owned:
		_go(one, ["set_owner", _root()], [])
	_follow(pointers)
	_notes.append("the place of %s is now counted from %s" % [node.name, _path(parent) if parent != _root() else str(parent.name)])
	return "move %s to %s" % [from, _path(node)]


func _do_rename(node: Node, step: Dictionary) -> String:
	var from := _path(node) if node != _root() else str(node.name)
	if node != _root() and not _mine(node, "renamed") or not _named(node.get_parent(), str(step.name)):
		return ""
	var pointers := _pointers()
	_go(node, ["set_name", str(step.name)], ["set_name", str(node.name)])
	_follow(pointers)
	return "rename %s to %s" % [from, step.name]


func _do_attach(node: Node, step: Dictionary) -> String:
	var path: String = step.script if "://" in str(step.script) else "res://" + str(step.script)
	var script: Script = load(path) if ResourceLoader.exists(path, "Script") else null
	if script == null or not _ours(node):
		return _no("there is no script %s" % path if script == null else "%s belongs to another scene; open that one" % _path(node))
	if not ClassDB.is_parent_class(node.get_class(), script.get_instance_base_type()):
		return _no("%s is for a %s, and %s is a %s" % [path, script.get_instance_base_type(), _path(node), node.get_class()])
	for info in node.get_property_list():       # the values of the old script would be lost with it
		if info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and info.usage & PROPERTY_USAGE_STORAGE:
			_go(node, [], ["set", info.name, node.get(info.name)])
	_go(node, ["set_script", script], ["set_script", node.get_script()])
	if step.has("set"):
		_do_set(node, step)
	return "attach %s to %s" % [path.get_file(), _path(node)]

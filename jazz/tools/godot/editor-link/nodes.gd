@tool
extends RefCounted
## The nodes of the open scene, for steps.gd: finding one, whose it is, who points to it, and doing a thing together with its way back.
@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us

const Value := preload("value.gd")

var wrong: String = ""
var _value := Value.new()
var _acts: Array[Act] = []
var _notes: PackedStringArray = []


## One thing done and its way back, each [method, argument, ...]; empty: nothing to do in this direction.
class Act:
	var object: Object
	var go: Array
	var back: Array
	var born: Node                             # came into the world with it
	var gone: Node                             # left the scene with it


func _no(why: String) -> String:
	if wrong == "":
		wrong = why
	return ""


func _root() -> Node:
	return EditorInterface.get_edited_scene_root()


func _run(object: Object, call: Array) -> void:
	if call:
		object.callv(call[0], call.slice(1))


func _go(object: Object, go: Array, back: Array, born: Node = null, gone: Node = null) -> void:
	var act := Act.new()
	act.object = object
	act.go = go
	act.back = back
	act.born = born
	act.gone = gone
	_run(object, go)
	_acts.append(act)


## -- finding ----------------------------------------------------------------------------------------------------------------------

func _path(node: Node) -> String:
	return str(_root().get_path_to(node))


func _all(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child in node.get_children():
		out.append_array(_all(child))
	return out


func find(path: String) -> Node:
	var root := _root()
	if path in [".", "", str(root.name)]:
		return root
	var clean := path.trim_prefix("./").trim_prefix(str(root.name) + "/")
	var node: Node = null
	for one in _all(root):
		if _path(one) == clean or clean.begins_with("%") and one.unique_name_in_owner and one.name == clean.substr(1):
			node = one
	if node == null:
		_no("there is no node %s%s" % [path, Value.near(clean, _all(root).map(_path))])
	return node


## A node inside a scene that is only placed here is changed in its own scene, or the change would not be saved.
func _ours(node: Node) -> bool:
	return node == _root() or node.owner == _root() or node.owner and _root().is_editable_instance(node.owner)


func _mine(node: Node, what: String) -> bool:
	if node == _root():
		_no("the root can not be %s here" % what)
	elif node.owner != _root():
		_no("%s belongs to %s; open that scene" % [_path(node), node.owner.scene_file_path if node.owner else "another scene"])
	elif _inherited(node):
		_no("%s comes from the scene that this one builds on; it can only be %s there" % [_path(node), what])
	return wrong == ""


func _inherited(node: Node) -> bool:
	var file: PackedScene = load(_root().scene_file_path) if _root().scene_file_path != "" else null
	var base := file.get_state().get_base_scene_state() if file else null
	if base == null:
		return false
	for i in base.get_node_count():
		if str(base.get_node_path(i)).trim_prefix("./") == _path(node):
			return true
	return false


## -- paths from one node to another ------------------------------------------------------------------------------------------------

## [node, property, the node it points to, what stands behind the colon]
func _pointers() -> Array[Array]:
	var out: Array[Array] = []
	for node in _all(_root()):
		if not _ours(node):
			continue
		for info in node.get_property_list():
			if info.type != TYPE_NODE_PATH or not info.usage & PROPERTY_USAGE_STORAGE:
				continue
			var path: NodePath = node.get(info.name)
			var to := node.get_node_or_null(NodePath(path.get_concatenated_names())) if path.get_name_count() and not path.is_absolute() else null
			if to:
				out.append([node, info.name, to, path.get_concatenated_subnames()])
	return out


func _follow(pointers: Array[Array]) -> void:
	for one in pointers:
		var node: Node = one[0]
		var old: NodePath = node.get(one[1])
		if node.get_node_or_null(NodePath(old.get_concatenated_names())) != one[2]:
			var new := NodePath(str(node.get_path_to(one[2])) + (":" + one[3] if one[3] != "" else ""))
			_go(node, ["set", one[1], new], ["set", one[1], old])
			_notes.append("%s of %s is %s now" % [one[1], _path(node), new])
	if _all(_root()).any(func(n: Node) -> bool: return n is AnimationPlayer) and not "tracks" in "".join(_notes):
		_notes.append("the tracks of animations and paths in code are not looked at")

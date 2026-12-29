@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## The questions about a standing game: tree, get, set, call, eval. No step passes in any of them.

const LONG: int = 160                           # signs of one value in the overview of a node

var _find: RefCounted
var _code: RefCounted


func _init(find: RefCounted, code: RefCounted) -> void:
	_find = find
	_code = code


func ops() -> Dictionary[String, Callable]:
	return {"tree": _tree, "get": _get_, "set": _set_, "call": _call_, "eval": _eval}


## One value for a reader: "hero.velocity.x", or a piece of code. {text} or {no}
func value(words: String) -> Dictionary:
	if RegEx.create_from_string("^[@%\\w/]+(#\\d+)?(\\.\\w+)*$").search(words) != null and not words.is_valid_float():
		var got: Variant = _find.read(words)
		if _find.why == "":
			return {"text": _find.said(got)}
		if not (ClassDB.class_exists(words.get_slice(".", 0)) and "." in words):          # Engine.time_scale is no node
			return {"no": _find.why}
	return _eval({"code": words})


func _get_(order: Dictionary) -> Dictionary:
	var out: PackedStringArray = []
	for words: String in order.what:
		if not "." in words and not " " in words and not "(" in words:
			var node: Node = _find.one(words)
			if node == null:
				return {"no": _find.why}
			out.append(_overview(node))
			continue
		var one := value(words)
		if one.has("no"):
			return one
		out.append("%s = %s" % [words, one.text])
	return {"text": "\n".join(out)}


## Where a node is, and every variable of its own scripts.
func _overview(node: Node) -> String:
	var out: PackedStringArray = ["%s  %s%s" % [_find.way(node), _find.kind(node), _script(node)]]
	for name: String in ["position", "global_position", "rotation", "scale", "size", "velocity", "text", "visible", "process_mode"]:
		var is_plain: bool = name in node and (node.get(name) == ClassDB.class_get_property_default_value(node.get_class(), name) or name == "global_position" and node.get(name) == node.get("position"))
		if name in node and not is_plain:
			out.append("  %s = %s" % [name, _find.said(node.get(name))])
	if not node.get_groups().is_empty():
		out.append("  groups: %s" % ", ".join(node.get_groups().map(func(g: StringName) -> String: return g)))
	var hidden: PackedStringArray = []
	for p: Dictionary in node.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name.begins_with("_"):
			hidden.append(p.name)
		elif p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var text: String = _find.said(node.get(p.name), 1)
			out.append("  %s = %s" % [p.name, text if text.length() <= LONG else text.left(LONG) + " ..."])
	if not hidden.is_empty():
		out.append("  and %s" % ", ".join(hidden))
	return "\n".join(out)


func _script(node: Node) -> String:
	var script := node.get_script() as Script
	return "  %s" % script.resource_path.trim_prefix("res://") if script != null and script.resource_path != "" else ""


func _tree(order: Dictionary) -> Dictionary:
	var top: Node = _find.one(order.get("node", ""))
	if top == null:
		return {"no": _find.why if _find.why != "" else "There is no scene now. Try node=root."}
	var out: PackedStringArray = []
	var word: String = str(order.get("match", "")).to_lower()
	if word != "":
		for node: Node in _find.all(top):
			var line := _line(node, _find.way(node))
			if word in line.to_lower() or node.is_in_group(order.match):
				out.append(line)
	else:
		_branch(top, 0, int(order.depth), out)
	return {"text": "\n".join(out) if not out.is_empty() else "Nothing here has \"%s\" in its name, class, script or groups." % order.get("match", "")}


func _branch(node: Node, deep: int, most: int, out: PackedStringArray) -> void:
	var below := node.get_child_count()
	out.append("  ".repeat(deep) + _line(node, str(node.name)) + ("  (%d below, not shown)" % below if deep == most and below > 0 else ""))
	if deep < most:
		for child in node.get_children():
			_branch(child, deep + 1, most, out)


func _line(node: Node, name: String) -> String:
	var at := ""
	if node is Node2D or node is Node3D or node is Control:
		at = "  at %s%s" % [_find.said((node.get("global_position") as Variant)), "" if node.call("is_visible_in_tree") else "  hidden"]
	var groups := node.get_groups().filter(func(g: StringName) -> bool: return not g.begins_with("_"))
	return "%s  %s%s%s" % [name, _find.kind(node), at, "  [%s]" % ", ".join(groups.map(func(g: StringName) -> String: return g)) if not groups.is_empty() else ""]


func _set_(order: Dictionary) -> Dictionary:
	var done: Dictionary = _find.write(order.what, order.get("value"))
	return done if done.has("no") else {"text": "%s: %s -> %s" % [order.what, done.was, done.now]}


func _call_(order: Dictionary) -> Dictionary:
	var words: String = order.what
	var dot := words.rfind(".")
	if dot < 0:
		return {"no": "Say the node and its function: hero.take_hit"}
	var owner: Variant = _find.read(words.left(dot))
	if _find.why != "":
		return {"no": _find.why}
	var name := words.substr(dot + 1)
	if not owner is Object or not (owner as Object).has_method(name):
		return {"no": "%s has no function \"%s\".%s" % [words.left(dot), name, _functions(owner)]}
	var wants: Array = []
	for m: Dictionary in (owner as Object).get_method_list():
		if m.name == name:
			wants = m.args
			if order.with.size() > m.args.size() and not m.flags & METHOD_FLAG_VARARG or order.with.size() < m.args.size() - m.default_args.size():
				return {"no": "%s takes %s, not %d." % [name, "(%s)" % ", ".join(m.args.map(func(a: Dictionary) -> String: return "%s: %s" % [a.name, type_string(a.type)])), order.with.size()]}
	var given: Array = []
	for i in order.with.size():
		var kind: int = wants[i].type if i < wants.size() else TYPE_NIL
		given.append(_argument(order.with[i], kind))
		if _find.why != "":
			return {"no": _find.why}
	return {"text": _said((owner as Object).callv(name, given))}


## An argument may be a node: "$foe#2"
func _argument(value: Variant, kind: int) -> Variant:
	if value is String and (value as String).begins_with("$"):
		return _find.one((value as String).substr(1))
	return _find.fit(value, type_convert(null, kind) if kind != TYPE_OBJECT else null)


func _functions(owner: Variant) -> String:
	var script := (owner as Object).get_script() as Script if owner is Object else null
	if script == null:
		return ""
	var names := script.get_script_method_list().map(func(m: Dictionary) -> String: return m.name).filter(func(n: String) -> bool: return not n.begins_with("_") and not n.begins_with("@"))
	return " It has: %s." % ", ".join(names.slice(0, 30)) if not names.is_empty() else ""


func _eval(order: Dictionary) -> Dictionary:
	var made: Object = _code.make(order.code)
	return {"no": _code.why} if made == null else {"text": _said(made.call("run"))}


func _said(value: Variant) -> String:
	if value is Object and (value as Object).get_class() == "GDScriptFunctionState":
		return "It waits for something (await); go on with step."
	return _find.said(value)

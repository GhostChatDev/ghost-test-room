extends RefCounted
## Signals and methods as facts, for the steps that connect them and for the check of a scene.
##   GtWires.signal_of(type, script, "body_entered")       its MethodInfo, {} when there is none; method_of() the same for a method
##   GtWires.fits(signal_info, method_info, binds, unbinds)      "" or what is wrong with the number of values
##   GtWires.header("_on_door", signal_info, binds, unbinds)     "func _on_door(body: Node2D) -> void:"


static func signals(type: String, script: Script) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if script:
		out.append_array(script.get_script_signal_list())
	out.append_array(ClassDB.class_get_signal_list(type))
	return out


static func signal_of(type: String, script: Script, name: String) -> Dictionary:
	for one in signals(type, script):
		if one.name == name:
			return one
	return {}


static func method_of(type: String, script: Script, name: String) -> Dictionary:
	for one in (script.get_script_method_list() if script else [] as Array[Dictionary]) + ClassDB.class_get_method_list(type):
		if one.name == name:
			return one
	return {}


static func names(type: String, script: Script) -> Array:
	return ((script.get_script_method_list() if script else [] as Array[Dictionary]) + ClassDB.class_get_method_list(type)).map(func(m: Dictionary) -> String: return m.name)


static func fits(sent: Dictionary, method: Dictionary, binds: int, unbinds: int) -> String:
	var given: int = maxi(0, sent.args.size() - unbinds) + binds
	var most: int = method.args.size()
	var least: int = most - method.default_args.size()
	if given >= least and (given <= most or method.flags & METHOD_FLAG_VARARG):
		return ""
	return "%s gives %d value%s, but %s takes %s" % [sent.name, given, "" if given == 1 else "s", method.name, str(most) if least == most else "%d to %d" % [least, most]]


static func header(name: String, sent: Dictionary, binds: Array, unbinds: int) -> String:
	var args: PackedStringArray = []
	for one: Dictionary in sent.args.slice(0, maxi(0, sent.args.size() - unbinds)):
		args.append("%s: %s" % [one.name, one["class_name"] if one.type == TYPE_OBJECT and one["class_name"] != &"" else type_string(one.type) if one.type != TYPE_NIL else "Variant"])
	for i in binds.size():
		args.append("extra%s: %s" % ["" if i == 0 else str(i + 1), type_string(typeof(binds[i]))])
	return "func %s(%s) -> void:" % [name, ", ".join(args)]

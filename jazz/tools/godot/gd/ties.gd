extends "place.gd"
## The steps that tie nodes together: scripts, signals and groups. steps.gd has the others.

const GtWires := preload("wires.gd")


## -- scripts --------------------------------------------------------------------------------------------------------------------------

func do_attach(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	var path := "res://" + str(step.script).trim_prefix("res://")
	var script: Script = things.script_at(path)
	if script == null:
		return no(things.wrong)
	if not ClassDB.is_parent_class(spot.type, script.get_instance_base_type()):
		return no("%s extends %s, but %s is a %s" % [path, script.get_instance_base_type(), spot.path, spot.type])
	if script.is_abstract():
		return no("%s is abstract; attach one that extends it" % path)
	var section := _place(spot)
	var old := thing(spot)
	if old == null:
		return ""
	old.code = script
	section.put("script", "ExtResource(\"%s\")" % doc.external(path, "Script"), old.order())
	for line: GtDoc.GtLine in section.lines.duplicate():
		if line.name != "script" and old.info(line.name).is_empty():
			section.drop(line.name)
			notes.append("%s has no %s, so that line went out" % [path.get_file(), line.name])
	tree.read(doc)
	if step.get("set"):
		change(tree.spots[spot.path], step.set)
	return "%s has the script %s" % [spot.path if spot.path != "." else tree.title(), path]


func do_detach(spot: GtNodes.GtSpot, _step: Dictionary) -> String:
	if spot.code == "":
		return no("%s has no script" % spot.path)
	var it := thing(spot)
	var section := _place(spot)
	for line: GtDoc.GtLine in section.lines.duplicate():
		if it and it.lines.has(line.name) and not line.name.begins_with("metadata/"):
			section.drop(line.name)
	if spot.foreign or spot.scene != "":
		section.put("script", "null")
	else:
		section.drop("script")
	section.unsay("node_paths")
	for one: GtDoc.GtSection in doc.all("connection"):
		if tree.follow(".", one.word("to")) == spot.path or tree.follow(".", one.word("from")) == spot.path:
			notes.append("a signal still goes from %s to %s of %s" % [one.word("from"), one.word("method"), one.word("to")])
	return "%s has no script any more" % spot.path


## -- signals and groups ---------------------------------------------------------------------------------------------------------------

func _wires(from: String, name: String, to: String, method: String) -> Array[GtDoc.GtSection]:
	return doc.all("connection").filter(func(c: GtDoc.GtSection) -> bool: return c.word("signal") == name and tree.follow(".", c.word("from")) == from and (to == "" or tree.follow(".", c.word("to")) == to) and (method == "" or c.word("method") == method))


func do_connect(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	var to: GtNodes.GtSpot = tree.find(str(step.get("to", ".")))
	if to == null:
		return no(tree.wrong)
	var scripts: Array = [spot, to].map(func(one: GtNodes.GtSpot) -> Script: return things.script_at(one.code) if one.code != "" else null)
	if things.wrong != "":
		return no(things.wrong)
	var sent := GtWires.signal_of(spot.type, scripts[0], str(step["signal"]))
	if sent.is_empty():
		return no("%s (%s) has no signal \"%s\"%s" % [spot.path, spot.type, step["signal"], GtLike.of(str(step["signal"]), GtWires.signals(spot.type, scripts[0]).map(func(o: Dictionary) -> String: return o.name))])
	var binds: Array = things.fit.value(step.get("binds", []), {"type": TYPE_ARRAY})
	var unbinds := int(step.get("unbinds", 0))
	var method := GtWires.method_of(to.type, scripts[1], str(step.method))
	var line := GtWires.header(str(step.method), sent, binds, unbinds)
	if method.is_empty():
		return no("%s has no method \"%s\". %s\n%s" % [to.path if to.path != "." else tree.title(), step.method, "Write it in %s first:" % to.code if to.code != "" else "It has no script yet; write one with this and attach it:", line])
	var bad := GtWires.fits(sent, method, binds.size(), unbinds)
	if bad != "":
		return no("%s. It fits like this (or say unbinds):\n%s" % [bad, line])
	if _wires(spot.path, sent.name, to.path, method.name) or [spot.path, sent.name, to.path, method.name] in tree.wires:
		return no("%s of %s already goes to %s of %s" % [sent.name, spot.path, method.name, to.path])
	var words: Dictionary[String, String] = {"signal": JSON.stringify(sent.name), "from": JSON.stringify(spot.path), "to": JSON.stringify(to.path), "method": JSON.stringify(method.name)}
	var flags := Object.CONNECT_PERSIST | (Object.CONNECT_DEFERRED if step.get("deferred") else 0) | (Object.CONNECT_ONE_SHOT if step.get("once") else 0)
	if flags != Object.CONNECT_PERSIST:
		words.flags = str(flags)
	if unbinds > 0:
		words.unbinds = str(unbinds)
	if binds:
		words.binds = things.text(binds)
	doc.fresh("connection", words)
	for one: GtNodes.GtSpot in [spot, to]:
		_open(one.path, false)
	return "%s of %s goes to %s of %s" % [sent.name, spot.path, method.name, to.path if to.path != "." else tree.title()]


func do_disconnect(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	var to := tree.find(str(step.to)) if step.has("to") else null
	if step.has("to") and to == null:
		return no(tree.wrong)
	var there := _wires(spot.path, str(step["signal"]), to.path if to else "", str(step.get("method", "")))
	if there.is_empty():
		var all := doc.all("connection").filter(func(c: GtDoc.GtSection) -> bool: return tree.follow(".", c.word("from")) == spot.path).map(func(c: GtDoc.GtSection) -> String: return "%s to %s %s" % [c.word("signal"), c.word("to"), c.word("method")])
		return no("no such connection is written in this scene. From %s: %s" % [spot.path, ", ".join(all) if all else "none"])
	for one in there:
		doc.sections.erase(one)
	return "%s of %s is cut (%d)" % [step["signal"], spot.path, there.size()]


func do_group(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	return _group(spot, step.groups if step.groups is Array else [step.groups], true)


func do_ungroup(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	return _group(spot, step.groups if step.groups is Array else [step.groups], false)


func _group(spot: GtNodes.GtSpot, names: Array, enter: bool) -> String:
	var section := _place(spot)
	var now: Array = str_to_var(section.words.groups) if section.words.has("groups") else []
	for name: Variant in names:
		if enter and not str(name) in spot.groups:
			now.append(str(name))
		elif not enter and not str(name) in now:
			return no("%s is not in the group \"%s\"%s" % [spot.path, name, " here, but in the scene it comes from" if str(name) in spot.groups else "; it is in: %s" % ", ".join(now) if now else ""])
		elif not enter:
			now.erase(str(name))
	if now:
		section.say("groups", var_to_str(now))
	else:
		section.unsay("groups")
	if spot.foreign and section.lines.is_empty() and now.is_empty():
		doc.sections.erase(section)
	return "%s is %s %s" % [spot.path if spot.path != "." else tree.title(), "in" if enter else "no more in", ", ".join(names.map(str))]

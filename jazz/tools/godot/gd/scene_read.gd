extends "inside.gd"
## What is in a scene, for tools/scene.mjs. It reads text only, so it runs in the empty project and no code of the game runs; see look()
## in lib/scenes.mjs for what is no text.
##   {do: "tree", root, path, node, depth, match, inside}      nodes with type, script and groups, and the signals
##   {do: "get", root, path, node, prop}                      what a node says in its files
##   {do: "resource", root, path, prop}                       what a .tres says

const GtDoc := preload("doc.gd")
const GtNodes := preload("nodes.gd")


func work(data: Dictionary) -> Variant:
	var out: Variant = _look(data)
	return {"unread": true} if GtNodes.unread else out


func _look(data: Dictionary) -> Variant:
	GtDoc.know(data.get("uids", {}))
	var doc: GtDoc = GtDoc.of(FileAccess.get_file_as_string(data.root.path_join(data.path.trim_prefix("res://"))))
	if doc.wrong != "":
		return no("%s can not be read: %s" % [data.path, doc.wrong])
	if data.do == "resource":
		return _resource(doc, data.prop)
	var tree: GtNodes = GtNodes.new(data.root, data.get("loads", false))
	tree.read(doc)
	var spot := tree.find(data.node)
	if spot == null:
		return no("%s: %s" % [data.path, tree.wrong])
	return _tree(doc, tree, spot, data) if data.do == "tree" else _get_node(doc, tree, spot, data.prop)


func _tree(doc: GtDoc, tree: GtNodes, top: GtNodes.GtSpot, data: Dictionary) -> Dictionary:
	var out: PackedStringArray = []
	var hidden := _branch(tree, top.path, 0, data, out, top.path.get_base_dir(), 0)
	var wires := doc.all("connection").map(func(c: GtDoc.GtSection) -> String:
		return "%s  %s -> %s  %s()%s%s" % [c.word("from"), c.word("signal"), c.word("to"), c.word("method"), " binds " + c.words.binds if c.words.has("binds") else "", " flags " + c.words.flags if c.words.has("flags") else ""])
	return {"lines": out, "wires": wires if top.path == "." and data.match == "" else [], "hidden": hidden, "troubles": tree.troubles}


## `above` is the last node that was shown, `level` how far in the next one stands: a node below a hidden one says its way from there.
func _branch(tree: GtNodes, path: String, deep: int, data: Dictionary, out: PackedStringArray, above: String, level: int) -> int:
	var spot: GtNodes.GtSpot = tree.spots[path]
	var closed: bool = spot.foreign and spot.own == null and not data.inside
	var hidden := int(closed)
	var words := " ".join([path, spot.type, spot.code, spot.scene, " ".join(spot.groups)]).to_lower()
	var shown: bool = data.match == "" and not closed
	if shown or data.match != "" and data.match.to_lower() in words:
		var line: String = "  ".repeat(level) + (tree.title() if path == "." else path.trim_prefix(above + "/")) if shown else path
		line += "  " + (spot.type if spot.type != "" else "?")
		for pair: Array in [["scene", spot.scene], ["script", spot.code], ["groups", ",".join(spot.groups)]]:
			line += "  %s=%s" % [pair[0], pair[1].trim_prefix("res://")] if pair[1] != "" else ""
		if spot.layers.any(func(l: Array) -> bool: return l[0] and l[1].value("unique_name_in_owner") == "true"):
			line += "  %"
		if spot.foreign and spot.own:
			line += "  (changed here: %s)" % ", ".join(spot.own.lines.map(func(l: GtDoc.GtLine) -> String: return l.name))
		out.append(line)
	if deep < data.depth or data.match != "":
		for name: String in tree.kids[path]:
			hidden += _branch(tree, GtNodes.join(path, name), deep + 1, data, out, path if shown else above, level + int(shown))
	elif tree.kids[path]:
		out.append("  ".repeat(level + int(shown)) + "... %d more below" % tree.kids[path].size())
	return hidden


## A value for the reader: files by their path, a resource of the file with what is in it.
func _plain(doc: GtDoc, raw: String, most: int = 300) -> String:
	var out := raw
	for ref: Array in GtDoc.refs(raw):
		var from: GtDoc.GtSection = doc.by_id("ext_resource" if ref[0] == "Ext" else "sub_resource", ref[1])
		var text := "?" if from == null else GtDoc.goal(from) if ref[0] == "Ext" else "%s{%s}" % [from.word("type"), ", ".join(from.lines.map(func(l: GtDoc.GtLine) -> String: return "%s = %s" % [l.name, _plain(doc, l.raw, most if most >= 5000 else 80)]))]
		out = out.replace("%sResource(\"%s\")" % ref, text)
	if most < 5000:                                  # for an overview each value on one line
		out = out.replace("{\n", "{").replace(",\n", ", ").replace("\n}", "}")
	return out if out.length() <= most else out.left(most) + " ... (%d characters; prop= shows it whole)" % out.length()


func _resource(doc: GtDoc, prop: String) -> Dictionary:
	var top := doc.sections[0]
	var main := doc.all("resource")
	var lines: Array = main[0].lines if main else []
	return {
		"type": top.word("script_class") if top.words.has("script_class") else top.word("type"),
		"lines": lines.filter(func(l: GtDoc.GtLine) -> bool: return prop == "" or l.name == prop).map(func(l: GtDoc.GtLine) -> String: return "%s = %s" % [l.name, _plain(doc, l.raw, 300 if prop == "" else 5000)]),
	}


## The values of a node in a model, as lines. Its bones are told as one number: they are many, and asset op=info has their names.
func _of_model(values: Dictionary) -> Array[GtDoc.GtLine]:
	var out: Array[GtDoc.GtLine] = []
	var bones := values.keys().filter(func(n: String) -> bool: return n.begins_with("bones/") and n.ends_with("/name")).size()
	for name: String in values.keys().filter(func(n: String) -> bool: return not n.begins_with("bones/")) + (["bones"] if bones else []):
		var line := GtDoc.GtLine.new()
		line.name = name
		line.raw = str(bones) if name == "bones" else values[name].get_class() if values[name] is Object else var_to_str(values[name])
		out.append(line)
	return out


func _get_node(doc: GtDoc, tree: GtNodes, spot: GtNodes.GtSpot, prop: String) -> Variant:
	var out: PackedStringArray = []
	var seen := {}
	for i in range(spot.layers.size() - 1, -1, -1):
		var layer: Array = spot.layers[i]
		for line: GtDoc.GtLine in layer[1].lines if layer[0] else _of_model(layer[1]):
			if not seen.has(line.name) and (prop == "" or line.name == prop):
				seen[line.name] = true
				if line.raw.begins_with("Transform3D("):
					var t: Transform3D = str_to_var(line.raw)
					out.append("position = %s, rotation_degrees = %s, scale = %s" % [t.origin.snappedf(0.001), (t.basis.get_euler() * 180 / PI).snappedf(0.01), t.basis.get_scale().snappedf(0.001)])
				out.append("%s = %s%s" % [line.name, _plain(layer[0] if layer[0] else doc, line.raw, 300 if prop == "" else 5000), "" if layer[0] and layer[1] == spot.own else "   (from another scene)"])
	var free: PackedStringArray = []
	if spot.code != "":
		for hit in RegEx.create_from_string("(?m)^@export[^\\n]*?\\bvar\\s+(\\w+)[^\\n]*").search_all(FileAccess.get_file_as_string(tree.file(spot.code))):
			if not seen.has(hit.get_string(1)):
				free.append(hit.get_string())
	var wires := doc.all("connection").filter(func(c: GtDoc.GtSection) -> bool: return spot.path in [tree.follow(".", c.word("from")), tree.follow(".", c.word("to"))]).map(func(c: GtDoc.GtSection) -> String: return "%s of %s -> %s of %s" % [c.word("signal"), c.word("from"), c.word("method"), c.word("to")])
	return {"path": spot.path, "type": spot.type, "script": spot.code, "scene": spot.scene, "groups": spot.groups, "lines": out, "free": free, "wires": wires}

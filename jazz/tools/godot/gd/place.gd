extends RefCounted
## Where things stand in the text of a scene, and how a value gets there. steps.gd builds on it.
##   thing(spot)              the node as an engine object with all its values, from this and other scenes
##   change(spot, {...})      puts values into its lines: only what really changed, in the place where Godot would write it
##   _plant(step, ...)        a new node, in the right place of the file

const GtDoc := preload("doc.gd")
const GtNodes := preload("nodes.gd")
const GtThings := preload("things.gd")
const GtFit := preload("fit.gd")
const GtLike := preload("like.gd")
const GtMoves := preload("moves.gd")
const GtTres := preload("tres.gd")

var doc: GtDoc
var tree: GtNodes
var things: GtThings
var wrong: String = ""
var notes: PackedStringArray = []


func _init(a: GtDoc, b: GtNodes, c: GtThings) -> void:
	doc = a
	tree = b
	things = c


func no(why: String) -> String:
	if wrong == "":
		wrong = why
	return ""


## -- sections -------------------------------------------------------------------------------------------------------------------------

func _own_in(path: String) -> Array[GtDoc.GtSection]:
	return doc.sections.filter(func(s: GtDoc.GtSection) -> bool: return tree.spots.values().any(func(t: GtNodes.GtSpot) -> bool: return t.own == s and GtMoves.within(t.path, path)))


## Behind this section a new node stands right: after all that the file has of the brothers before it, or of its parent.
func _behind(parent: String, brothers: Array) -> GtDoc.GtSection:
	for i in range(brothers.size() - 1, -1, -1):
		var own := _own_in(GtNodes.join(parent, brothers[i]))
		if own:
			return own[-1]
	var at := parent
	while tree.spots[at].own == null:
		var up := at.get_base_dir() if "/" in at else "."
		var before: Array = tree.kids[up]
		return _behind(up, before.slice(0, before.find(at.get_file())))
	return tree.spots[at].own


func _insert(section: GtDoc.GtSection, behind: GtDoc.GtSection) -> void:
	doc.sections.insert(doc.sections.find(behind) + 1, section)


func _from_elsewhere(parent: String) -> bool:
	return tree.spots[parent].scene != "" or tree.spots[parent].foreign


func _name(parent: String, wish: String, said: bool) -> String:
	var name := wish.validate_node_name()
	if said and name != wish or name == "":
		return no("\"%s\" can not be the name of a node: no . : @ / \" %%" % wish)
	if not name in tree.kids[parent]:
		return name
	if said:
		return no("%s already has a node \"%s\"" % [parent if parent != "." else tree.title(), name])
	var n := 2
	while "%s%d" % [name, n] in tree.kids[parent]:
		n += 1
	return "%s%d" % [name, n]


## Makes the first line of a new node and puts it in its place.
func _plant(step: Dictionary, wish: String, words: Dictionary) -> String:
	var parent := tree.find(str(step.get("in", ".")))
	if parent == null:
		return no(tree.wrong)
	var name := _name(parent.path, str(step.get("name", wish)), step.has("name"))
	if name == "":
		return ""
	var brothers: Array = tree.kids[parent.path]
	var at := clampi(int(step.get("at", brothers.size())), 0, brothers.size())
	var section := GtDoc.GtSection.new()
	section.tag = "node"
	section.words = {"name": JSON.stringify(name), "parent": JSON.stringify(parent.path)}
	if _from_elsewhere(parent.path):
		section.say("index", "\"%d\"" % at)
	section.say("unique_id", str(randi_range(1, 0x7fffffff)))
	for word: String in words:
		section.say(word, words[word])
	_insert(section, _behind(parent.path, brothers.slice(0, at)))
	_open(parent.path, true)
	tree.read(doc)
	return GtNodes.join(parent.path, name)


## What lies inside an instance is only kept by the editor when the instance is open there: [editable path="Gate"].
func _open(path: String, itself: bool) -> void:
	var parts := path.split("/")
	for i in range(1, parts.size() + (1 if itself else 0)):
		var one := "/".join(parts.slice(0, i))
		if tree.spots.has(one) and tree.spots[one].scene != "" and path != "." and (one != path or tree.spots[one].foreign) and not doc.all("editable").any(func(s: GtDoc.GtSection) -> bool: return s.word("path") == one):
			doc.fresh("editable", {"path": JSON.stringify(one)})


## The lines of a node in this file; a node from another scene gets a place for its changes.
func _place(spot: GtNodes.GtSpot) -> GtDoc.GtSection:
	if spot.own:
		return spot.own
	var parent := spot.path.get_base_dir() if "/" in spot.path else "."
	var brothers: Array = tree.kids[parent]
	var section := GtDoc.GtSection.new()
	section.tag = "node"
	section.words = {"name": JSON.stringify(spot.name), "parent": JSON.stringify(parent), "index": "\"%d\"" % brothers.find(spot.name)}
	var first: GtDoc.GtSection = spot.layers[0][1] if spot.layers and spot.layers[0][0] else null
	if first and first.words.has("unique_id"):
		section.say("unique_id", first.words.unique_id)
	_insert(section, _behind(parent, brothers.slice(0, brothers.find(spot.name))))
	spot.own = section
	spot.layers.append([doc, section])
	_open(spot.path, false)
	return section


## -- values ---------------------------------------------------------------------------------------------------------------------------

## The node as an object, with all its values from this and other scenes.
func thing(spot: GtNodes.GtSpot) -> GtThings.GtThing:
	if spot.type == "":
		no("%s belongs to %s, and that is gone or can not be read" % [spot.path, spot.scene if spot.scene != "" else "another scene"])
		return null
	var out := things.make(spot.type, "Node")
	if out == null:
		no(things.wrong)
		return null
	for layer: Array in spot.layers:
		if layer[0]:
			things.fill(out, layer[0], layer[1])
		else:
			for name: String in layer[1]:
				if name != "script":
					out.object.set(name, layer[1][name])
	if out.code == null and spot.code != "":
		out.code = things.script_at(spot.code)
	return out


## A value of another layer below this file, so a line that says the standard value still means something.
static func _below(spot: GtNodes.GtSpot, name: String) -> bool:
	return spot.layers.any(func(l: Array) -> bool: return (l[0] == null or l[1] != spot.own) and l[1].has(name))


func change(spot: GtNodes.GtSpot, values: Dictionary, of: GtThings.GtThing = null) -> String:
	var it := of if of else thing(spot)
	if it == null:
		return ""
	var plain := {}
	var lines: Dictionary[String, String] = {}
	for name: String in values:
		if name in ["name", "groups", "script"]:
			return no("%s has a step of its own: %s" % [name, {"name": "rename", "groups": "group", "script": "attach"}[name]])
		var info := it.info(name)
		if ":" in name and not name.begins_with("metadata/"):
			_deep(spot, it, name, values[name])
			if wrong != "":
				return ""
		elif GtFit.is_node(info):
			var raw: String = _node_text(spot, name, info, values[name])
			if wrong != "":
				return ""
			lines[name] = raw
		else:
			plain[name] = _path_value(spot, name, values[name]) if info.get("type", 0) == TYPE_NODE_PATH else values[name]
	if wrong != "" or plain.has("anchors_preset") and not _anchors(spot, it):
		return ""
	lines.merge(things.change_all(it, plain), true)
	if things.wrong != "":
		return no("%s: %s" % [spot.path if spot.path != "." else tree.title(), things.wrong])
	write(spot, it, lines)
	return ", ".join(values.keys().map(func(k: String) -> String: return "%s = %s" % [k, GtFit.shown(values[k])]))


## Puts lines into the section of a node; one that only says the standard goes.
func write(spot: GtNodes.GtSpot, it: GtThings.GtThing, lines: Dictionary[String, String]) -> void:
	var section := _place(spot)
	var order := it.order()
	for name in lines:
		if lines[name] == "" or not _below(spot, name) and not GtFit.is_node(it.info(name)) and things.standard(it, name, lines[name]):
			section.drop(name)
		else:
			section.put(name, lines[name], order)
	if spot.foreign and section.lines.is_empty() and not section.words.has("groups"):
		doc.sections.erase(section)


## "shape:radius": a value inside a resource of the node; "position:x": a part of a value; "mesh:material:albedo_color:r" is fine too.
func _deep(spot: GtNodes.GtSpot, it: GtThings.GtThing, name: String, said: Variant) -> void:
	var first := name.get_slice(":", 0)
	if not it.info(first).get("type", TYPE_OBJECT) == TYPE_OBJECT:
		write(spot, it, things.change(it, name, said))
	elif it.info(first).is_empty():
		no("%s has no \"%s\"" % [it.object.get_class(), first])
	else:
		var refs := GtDoc.refs(spot.own.value(first)) if spot.own else []
		if refs and refs[0][0] == "Sub":
			_inner(refs[0][1], name.substr(first.length() + 1), said, spot)
		elif refs:
			no("%s of %s is the file %s; change it there: resource op=set" % [first, spot.path, GtThings.path_in(doc, spot.own.value(first))])
		else:
			no("%s has no %s of its own%s; give it one: {\"%s\": {\"new\": ...}}" % [spot.path, first, ", it comes from another scene" if _below(spot, first) else "", first])
	if things.wrong != "":
		no("%s: %s" % [spot.path, things.wrong])


func _inner(id: String, name: String, said: Variant, spot: GtNodes.GtSpot) -> void:
	for one in GtTres.change(things, doc.by_id("sub_resource", id), things.sub(id), {name: said}):
		var users := tree.spots.values().filter(func(t: GtNodes.GtSpot) -> bool: return t.own and t != spot and t.own.lines.any(func(l: GtDoc.GtLine) -> bool: return "\"%s\"" % one in l.raw)).map(func(t: GtNodes.GtSpot) -> String: return t.path)
		if users:
			var kind: String = things.sub(one).object.get_class()
			notes.append("%s has the same %s, so it changed there too; one of its own: {\"new\": \"%s\", ...}" % [", ".join(users), kind, kind])


## A node is said from the node itself ("../Hero") or, as in all steps, from the scene ("Hero"). The file wants the first.
func _path_value(spot: GtNodes.GtSpot, name: String, said: Variant) -> Variant:
	if not said is String or said == "" or said.begins_with("/"):
		return said
	if tree.follow(spot.path, said) != "":
		return said
	var end: String = said.substr(said.find(":")) if ":" in said else ""
	var there := tree.find(said.get_slice(":", 0)) if not said.begins_with(":") else spot
	if there:
		return GtNodes.way(spot.path, there.path) + end
	notes.append("%s: %s points to \"%s\", and nothing is there yet" % [spot.path, name, said])
	return said


func _node_text(spot: GtNodes.GtSpot, name: String, info: Dictionary, said: Variant) -> String:
	var many: bool = info.type == TYPE_ARRAY
	var want := GtFit.inner(info.hint_string) if many else info
	var list: Array = said if said is Array else [] if said == null else [said]
	var out: PackedStringArray = []
	for one: Variant in list:
		var goal := tree.follow(spot.path, str(one))
		var there: GtNodes.GtSpot = tree.spots[goal] if goal != "" else tree.find(str(one))
		if there == null:
			return no("%s: %s" % [name, tree.wrong])
		var script: Script = things.script_at(there.code) if there.code != "" else null
		var stand := things.make(there.type, "Node") if there.type != "" else null
		if stand and not GtFit.is_a(stand.object, GtFit.wanted(want), script):
			return no("%s wants a %s, and %s is a %s" % [name, GtFit.wanted(want), there.path, there.type])
		out.append("NodePath(%s)" % JSON.stringify(GtNodes.way(spot.path, there.path)))
	var section := _place(spot)
	var words := section.words
	var names: PackedStringArray = str_to_var(words.node_paths) if words.has("node_paths") else PackedStringArray()
	var at := names.find(name)
	if out and at < 0:
		names.append(name)
	elif out.is_empty() and at >= 0:
		names.remove_at(at)
	if names:
		section.say("node_paths", var_to_str(names))
	else:
		section.unsay("node_paths")
	return ("[%s]" % ", ".join(out) if many else out[0]) if out else ""


## How a Control lies, which the editor writes by itself: 2 a container places it, 3 its parent is no Control, else 0, or 1 by anchors.
func _mode(spot: GtNodes.GtSpot) -> int:
	var up: String = tree.spots[spot.path.get_base_dir() if "/" in spot.path else "."].type if spot.path != "." else ""
	return 2 if ClassDB.is_parent_class(up, "Container") else 0 if ClassDB.is_parent_class(up, "Control") else 3


func _lay(spot: GtNodes.GtSpot) -> void:
	if not ClassDB.is_parent_class(spot.type, "Control"):
		return
	var it := thing(spot)
	var mode := _mode(spot)
	it.object.set("layout_mode", mode)
	spot.own.put("layout_mode", str(mode), it.order())
	if mode == 3 and not spot.own.has("anchors_preset"):
		spot.own.put("anchors_preset", str(it.object.get("anchors_preset")), it.order())


func _anchors(spot: GtNodes.GtSpot, it: GtThings.GtThing) -> bool:
	var mode := _mode(spot)
	if mode == 2:
		return no("%s lies in a container, and that places it; use size_flags_horizontal, size_flags_vertical or custom_minimum_size" % spot.path) != ""
	it.object.set("layout_mode", mode if mode == 3 else 1)
	_place(spot).put("layout_mode", str(mode if mode == 3 else 1), it.order())
	return true

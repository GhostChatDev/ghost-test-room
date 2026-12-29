extends "ties.gd"
## The steps of `scene edit`, done on the text of a scene. One step: {"do": "set", "node": "Hero", "set": {"speed": 90}}.
##   var steps := GtSteps.new(doc, tree, things)
##   steps.go({...})       what was done, in one line; steps.wrong says why not
##   steps.notes           what the reader should know, for example who still points to a node that is gone


const KEYS: Dictionary[String, Array] = {
	"add": ["type", "name", "in", "at", "set", "groups", "script"], "instance": ["scene", "name", "in", "at", "set", "groups"], "set": ["node", "set"],
	"remove": ["node"], "move": ["node", "in", "at"], "rename": ["node", "name"], "duplicate": ["node", "name", "in", "set"],
	"attach": ["node", "script", "set"], "detach": ["node"], "group": ["node", "groups"], "ungroup": ["node", "groups"],
	"connect": ["node", "signal", "to", "method", "binds", "unbinds", "deferred", "once"], "disconnect": ["node", "signal", "to", "method"],
}
const NEEDS: Dictionary[String, Array] = {
	"add": ["type"], "instance": ["scene"], "set": ["node", "set"], "remove": ["node"], "move": ["node"], "rename": ["node", "name"], "duplicate": ["node"],
	"attach": ["node", "script"], "detach": ["node"], "group": ["node", "groups"], "ungroup": ["node", "groups"], "connect": ["node", "signal", "method"], "disconnect": ["node", "signal"],
}


func go(step: Dictionary) -> String:
	wrong = ""
	tree.wrong = ""
	var what: String = str(step.get("do", ""))
	if not KEYS.has(what):
		return no("%s. A step begins with \"do\": %s" % ["there is no step \"%s\"" % what if what != "" else "\"do\" is missing", ", ".join(KEYS.keys())])
	for key: String in step:
		if key != "do" and not key in KEYS[what]:
			return no("%s takes no \"%s\"; it takes %s" % [what, key, ", ".join(KEYS[what])])
	for key: String in NEEDS[what]:
		if not step.has(key):
			return no("%s needs \"%s\"; it takes %s" % [what, key, ", ".join(KEYS[what])])
	if step.has("set") and not step.set is Dictionary:
		return no("\"set\" is like {\"position\": [1, 2]}")
	var spot: GtNodes.GtSpot = null
	if step.has("node"):
		spot = tree.find(str(step.node))
		if spot == null:
			return no(tree.wrong)
	var said: String = call("do_" + what, spot, step)
	tree.read(doc)
	return "" if wrong != "" else said


## -- steps ----------------------------------------------------------------------------------------------------------------------------

func do_add(_spot: GtNodes.GtSpot, step: Dictionary) -> String:
	var it := things.make(str(step.type), "Node")
	if it == null or not it.object is Node:
		return no(things.wrong if it == null else "%s is no node; a resource goes into a property: {\"new\": \"%s\"}" % [step.type, step.type])
	var path := _plant(step, GtFit.name_of(it.code if it.code else it.object), {"type": JSON.stringify(it.object.get_class())})
	if path == "":
		return ""
	var spot: GtNodes.GtSpot = tree.spots[path]
	if step.has("script") or it.code:
		do_attach(spot, {"script": step.get("script", it.code.resource_path if it.code else "")})
		tree.read(doc)
	_lay(tree.spots[path])
	return _finish(path, step, "added %s (%s)" % [path, step.type])


func _finish(path: String, step: Dictionary, said: String) -> String:
	if step.has("groups") and wrong == "":
		do_group(tree.spots[path], step)
	if step.has("set") and wrong == "":
		change(tree.spots[path], step.set)
	return said


func do_instance(_spot: GtNodes.GtSpot, step: Dictionary) -> String:
	var scene := "res://" + str(step.scene).trim_prefix("res://")
	var below := tree.below(scene) if ResourceLoader.exists(scene) else null
	if below == null:
		return no("there is no scene %s" % scene)
	if scene == doc.path or below.spots.values().any(func(s: GtNodes.GtSpot) -> bool: return s.scene == doc.path):
		return no("%s has this scene inside, so it can not lie in it" % scene)
	var path := _plant(step, below.title() if below.title() != "" else scene.get_file().get_basename(), {"instance": "ExtResource(\"%s\")" % doc.external(scene, "PackedScene")})
	return _finish(path, step, "added %s (instance of %s)" % [path, scene]) if path != "" else ""


func do_set(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	return "%s: %s" % [spot.path if spot.path != "." else tree.title(), change(spot, step.set)]


## Scripts of this scene that name a node by its path ($Body, "Hero/Body"): the reader must change these himself.
func _spoken(name: String) -> void:
	var shape := RegEx.create_from_string("[$%%/\"]%s\\b" % name)
	var seen: PackedStringArray = []
	for spot: GtNodes.GtSpot in tree.spots.values():
		if spot.code != "" and not spot.code in seen:
			seen.append(spot.code)
			var lines := FileAccess.get_file_as_string(spot.code).split("\n")
			for i in lines.size():
				if shape.search(lines[i]):
					notes.append("%s:%d still says %s: %s" % [spot.code, i + 1, name, lines[i].strip_edges().left(100)])


func _mine(spot: GtNodes.GtSpot, what: String) -> bool:
	if spot.path == "." or spot.foreign:
		no("%s can not be %s here: %s" % [spot.path, what, "it is the scene itself" if spot.path == "." else "it was made in another scene, change it there"])
	return wrong == ""


func do_remove(spot: GtNodes.GtSpot, _step: Dictionary) -> String:
	if not _mine(spot, "removed"):
		return ""
	for who in GtMoves.pointing(doc, tree, spot.path):
		notes.append("%s pointed to %s" % [who, spot.path])
	var gone := _own_in(spot.path)
	gone.append_array(doc.sections.filter(func(s: GtDoc.GtSection) -> bool: return s.tag == "connection" and (GtMoves.within(s.word("from"), spot.path) or GtMoves.within(s.word("to"), spot.path)) or s.tag == "editable" and GtMoves.within(s.word("path"), spot.path)))
	for section in gone:
		if section.tag == "connection" and not GtMoves.within(section.word("from"), spot.path):
			notes.append("the signal %s of %s went to it and is gone too" % [section.word("signal"), section.word("from")])
		doc.sections.erase(section)
	_spoken(spot.name)
	return "removed %s" % spot.path


func do_move(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	if not _mine(spot, "moved"):
		return ""
	var old_parent := spot.path.get_base_dir() if "/" in spot.path else "."
	var parent := tree.find(str(step.get("in", old_parent)))
	if parent == null:
		return no(tree.wrong)
	if GtMoves.within(parent.path, spot.path):
		return no("%s can not go into itself" % spot.path)
	if parent.path != old_parent and spot.name in tree.kids[parent.path]:
		return no("%s already has a node \"%s\"; rename one first" % [parent.path, spot.name])
	var to := GtNodes.join(parent.path, spot.name)
	var brothers: Array = tree.kids[parent.path].filter(func(n: String) -> bool: return GtNodes.join(parent.path, n) != spot.path)
	var at := clampi(int(step.get("at", brothers.size())), 0, brothers.size())
	var behind := _behind(parent.path, brothers.slice(0, at))
	var block := _own_in(spot.path)
	_carry(block, spot.path, to)
	spot.own.unsay("index")
	if _from_elsewhere(parent.path):
		spot.own.say("index", "\"%d\"" % at)
	for section in block:
		doc.sections.erase(section)
	var i := doc.sections.find(behind) + 1
	for section in block:
		doc.sections.insert(i, section)
		i += 1
	_open(parent.path, true)
	tree.read(doc)
	if parent.path != old_parent:
		_lay(tree.spots[to])
		notes.append("the place of %s is now counted from %s" % [spot.name, parent.path if parent.path != "." else tree.title()])
		_spoken(spot.name)
	return "moved %s to %s" % [spot.path, to]


func _carry(block: Array[GtDoc.GtSection], from: String, to: String) -> void:
	GtMoves.follow(doc, tree, from, to)
	for section in block:
		if section == tree.spots[from].own:
			section.say("name", JSON.stringify(to.get_file()))
			section.say("parent", JSON.stringify(to.get_base_dir() if "/" in to else "."))
		else:
			section.say("parent", JSON.stringify(GtMoves.moved(section.word("parent"), from, to)))


func do_rename(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	if spot.path == ".":
		var plain := str(step.name).validate_node_name()
		if plain != step.name or plain == "":
			return no("\"%s\" can not be the name of a node" % step.name)
		spot.own.say("name", JSON.stringify(plain))
		return "the scene is called %s" % plain
	var parent := spot.path.get_base_dir() if "/" in spot.path else "."
	var name := _name(parent, str(step.name), true)
	if name == "" or not _mine(spot, "renamed"):
		return ""
	_carry(_own_in(spot.path), spot.path, GtNodes.join(parent, name))
	_spoken(spot.name)
	return "renamed %s to %s" % [spot.path, name]


func do_duplicate(spot: GtNodes.GtSpot, step: Dictionary) -> String:
	if not _mine(spot, "duplicated"):
		return ""
	var old_parent := spot.path.get_base_dir() if "/" in spot.path else "."
	var parent := tree.find(str(step.get("in", old_parent)))
	if parent == null:
		return no(tree.wrong)
	var name := _name(parent.path, str(step.get("name", spot.name)), step.has("name"))
	if name == "":
		return ""
	var to := GtNodes.join(parent.path, name)
	var behind := _behind(parent.path, tree.kids[parent.path])
	for section in _own_in(spot.path):
		var path: String = tree.spots.values().filter(func(s: GtNodes.GtSpot) -> bool: return s.own == section)[0].path
		var copy := section.copy()
		var there := GtMoves.moved(path, spot.path, to)
		copy.say("name", JSON.stringify(there.get_file()))
		copy.say("parent", JSON.stringify(there.get_base_dir() if "/" in there else "."))
		if not tree.spots[path].foreign:
			copy.say("unique_id", str(randi_range(1, 0x7fffffff)))
			copy.drop("unique_name_in_owner")
		for line in copy.lines:
			line.raw = GtMoves.turn(line.raw, tree, path, there, spot.path, to)
		_insert(copy, behind)
		behind = copy
	for section: GtDoc.GtSection in doc.all("connection") + doc.all("editable"):
		var from := section.word("from" if section.tag == "connection" else "path")
		if GtMoves.within(from, spot.path):
			var words := section.words.duplicate()
			for word: String in ["from", "to", "path"]:
				if words.has(word):
					words[word] = JSON.stringify(GtMoves.moved(section.word(word), spot.path, to))
			doc.fresh(section.tag, words)
	tree.read(doc)
	return _finish(to, step, "copied %s to %s" % [spot.path, to])

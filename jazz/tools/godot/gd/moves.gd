extends RefCounted
## When a node gets another name or parent, all that points to it goes with it: NodePaths of nodes, tracks of animations, signals.
##   GtMoves.follow(doc, tree, "Hero/Body", "Hero/Skin")      before the sections themselves change; `tree` is the scene as it was
##   GtMoves.turn(raw, tree, base, new_base, from, to)        one text with NodePaths in it, seen from another place
##   GtMoves.pointing(doc, tree, "Hero")                      who points into it from outside: ["Camera: target"]

const GtDoc := preload("doc.gd")
const GtNodes := preload("nodes.gd")

static var _paths: RegEx = RegEx.create_from_string("NodePath\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"\\s*\\)")


static func within(path: String, top: String) -> bool:
	return top == "." or path == top or path.begins_with(top + "/")


static func moved(path: String, from: String, to: String) -> String:
	return to + path.substr(from.length()) if from != "." and within(path, from) else path


static func turn(raw: String, tree: GtNodes, base: String, new_base: String, from: String, to: String) -> String:
	if not "NodePath(" in raw:
		return raw
	var out := raw
	for hit in _paths.search_all(raw):
		var said := hit.get_string(1).c_unescape()
		var goal := tree.follow(base, said)
		if goal == "":
			continue
		var new_goal := moved(goal, from, to)
		if new_goal == goal and new_base == base:
			continue
		var end := said.substr(said.find(":")) if ":" in said else ""
		var way := GtNodes.way(new_base, new_goal)
		if said.begins_with("%"):                    # it stays a unique name
			var first := tree.follow(base, said.get_slice("/", 0).get_slice(":", 0))
			var rest := GtNodes.way(moved(first, from, to), new_goal)
			way = "%" + moved(first, from, to).get_file() + ("" if rest == "." else "/" + rest)
		out = out.replace(hit.get_string(), "NodePath(\"%s\")" % (way + end).c_escape())
	return out


## [[section of an animation, the node from which its tracks are seen]]
static func animations(doc: GtDoc, tree: GtNodes) -> Array:
	var out := []
	for path: String in tree.spots:
		var own: GtDoc.GtSection = tree.spots[path].own
		if own == null or not ClassDB.is_parent_class(tree.spots[path].type, "AnimationMixer"):
			continue
		var base := tree.follow(path, str(str_to_var(own.value("root_node"))) if own.has("root_node") else "..")
		for line in own.lines:
			if not line.name.begins_with("libraries"):
				continue
			for ref: Array in GtDoc.refs(line.raw):
				var library: GtDoc.GtSection = doc.by_id("sub_resource", ref[1]) if ref[0] == "Sub" else null
				for inner: Array in GtDoc.refs(library.value("_data")) if library else []:
					var one: GtDoc.GtSection = doc.by_id("sub_resource", inner[1]) if inner[0] == "Sub" else null
					if one and base != "":
						out.append([one, base])
	return out


static func follow(doc: GtDoc, tree: GtNodes, from: String, to: String) -> void:
	for path: String in tree.spots:
		if tree.spots[path].own:
			for line in tree.spots[path].own.lines:
				line.raw = turn(line.raw, tree, path, moved(path, from, to), from, to)
	for pair: Array in animations(doc, tree):
		for line: GtDoc.GtLine in pair[0].lines:
			if line.name.begins_with("tracks/") and line.name.ends_with("/path"):
				line.raw = turn(line.raw, tree, pair[1], moved(pair[1], from, to), from, to)
	for section: GtDoc.GtSection in doc.sections:
		for word: String in {"connection": ["from", "to"], "editable": ["path"]}.get(section.tag, []):
			section.say(word, JSON.stringify(moved(section.word(word), from, to)))


static func pointing(doc: GtDoc, tree: GtNodes, top: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for path: String in tree.spots:
		var own: GtDoc.GtSection = tree.spots[path].own
		for line in own.lines if own and not within(path, top) else []:
			for hit in _paths.search_all(line.raw):
				if within(tree.follow(path, hit.get_string(1).c_unescape()), top) and tree.follow(path, hit.get_string(1).c_unescape()) != "":
					out.append("%s: %s" % [path, line.name])
	for pair: Array in animations(doc, tree):
		for line: GtDoc.GtLine in pair[0].lines:
			for hit in _paths.search_all(line.raw) if line.name.ends_with("/path") else []:
				if tree.follow(pair[1], hit.get_string(1).c_unescape()) != "" and within(tree.follow(pair[1], hit.get_string(1).c_unescape()), top) and not "an animation" in out:
					out.append("an animation")
	return out

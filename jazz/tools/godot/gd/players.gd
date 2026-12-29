extends RefCounted
## Where the animations of a file are: in the libraries of the AnimationPlayers of a scene, or in a library or an animation of its own.
##   var players := GtPlayers.new(doc, tree)      for a .tres the tree is empty
##   players.pick("Hero/Moves")                   the player, or null and players.wrong; "" is the only one of the scene
##   players.moves(spot)                          [GtMove]: name, section, doc; file when it lies in a file that is no text here
##   players.base(spot)                           the node from which its tracks are seen

const GtDoc := preload("doc.gd")
const GtNodes := preload("nodes.gd")

var doc: GtDoc
var tree: GtNodes
var wrong: String = ""
var libraries: Dictionary[String, Array] = {}       # after moves(): name of the library -> [doc, section, file]; the file is "" when it is here


class GtMove:
	var name: String = ""                           # "walk", or "lib/walk" when the library has a name
	var doc: GtDoc
	var section: GtDoc.GtSection = null             # null: it can not be read as text
	var library: GtDoc.GtSection = null
	var file: String = ""                           # the other file it lies in
	var object: Animation = null                    # in a model (.glb) or a .res, which is no text


func _init(a: GtDoc, b: GtNodes) -> void:
	doc = a
	tree = b


func all() -> Array:
	return tree.spots.values().filter(func(s: GtNodes.GtSpot) -> bool: return s.type == "AnimationPlayer")


func ours() -> Array:
	return all().filter(func(s: GtNodes.GtSpot) -> bool: return not s.foreign)


func pick(said: String) -> GtNodes.GtSpot:
	var spots := all()
	if said != "":
		var spot := tree.find(said)
		if spot in spots:
			return spot
		wrong = tree.wrong if spot == null else "%s is a %s, no AnimationPlayer%s" % [spot.path, spot.type, _which(spots)]
	elif ours().size() == 1 or spots.size() == 1:    # one inside an instance is meant only when it is the only one
		return ours()[0] if ours().size() == 1 else spots[0]
	else:
		wrong = "the scene has no AnimationPlayer" if spots.is_empty() else "say which player%s" % _which(spots)
	return null


static func _which(spots: Array) -> String:
	return "; there is: %s" % ", ".join(spots.map(func(s: GtNodes.GtSpot) -> String: return s.path)) if spots else ""


func value(spot: GtNodes.GtSpot, name: String) -> Array:
	for i in range(spot.layers.size() - 1, -1, -1):
		var layer: Array = spot.layers[i]
		if layer[1].has(name):
			return [layer[0], layer[1].value(name) if layer[0] else var_to_str(layer[1][name])]
	return []


func base(spot: GtNodes.GtSpot) -> String:
	var said := value(spot, "root_node")
	return tree.follow(spot.path, str(str_to_var(said[1])) if said else "..")


## "../Hero:position" as seen from the scene: "Hero:position". What points to nothing stays as it is.
static func seen(in_tree: GtNodes, from: String, path: String) -> String:
	var goal := in_tree.follow(from, path) if in_tree and from != "" else ""
	return path if goal == "" else goal + (path.substr(path.find(":")) if ":" in path else "")


## All animations of a player, or of a .tres when `spot` is null.
func moves(spot: GtNodes.GtSpot = null) -> Array[GtMove]:
	libraries = {}
	var out: Array[GtMove] = []
	if spot == null:
		_library("", doc, doc.all("resource")[0], "", out)
		return out
	for layer: Array in spot.layers:
		for name: String in layer[1] if layer[0] == null else {}:
			if name.begins_with("libraries/"):
				_loaded(name.trim_prefix("libraries/"), layer[1][name], layer[2], out)
		for line: GtDoc.GtLine in layer[1].lines if layer[0] else []:
			if line.name == "libraries":              # as Godot 4.0 to 4.4 wrote it
				for hit in entries(line.raw):
					_from(hit[0], layer[0], hit[1], out)
			elif line.name.begins_with("libraries/"):
				_from(line.name.trim_prefix("libraries/"), layer[0], line.raw, out)
	return out


## {&"walk": SubResource("a")} as [["walk", "SubResource(\"a\")"]]
static func entries(raw: String) -> Array:
	return RegEx.create_from_string("&?\"((?:[^\"\\\\]|\\\\.)*)\"\\s*:\\s*((?:Ext|Sub)Resource\\([^)]*\\))").search_all(raw).map(func(m: RegExMatch) -> Array: return [m.get_string(1).c_unescape(), m.get_string(2)])


func _from(name: String, from: GtDoc, raw: String, out: Array[GtMove]) -> void:
	var got := _goal(from, raw)
	if got[1]:
		_library(name, got[0], got[1], got[2], out)
	else:
		libraries[name] = got
		GtNodes.unread = GtNodes.unread or not tree.loads and FileAccess.file_exists(tree.file(got[2]))
		if tree.loads and ResourceLoader.exists(got[2]):
			_loaded(name, ResourceLoader.load(got[2]) as AnimationLibrary, got[2], out)


## A library that Godot has loaded.
func _loaded(name: String, library: AnimationLibrary, file: String, out: Array[GtMove]) -> void:
	libraries[name] = [null, null, file]
	for one in library.get_animation_list() if library else []:
		out.append(_move((name + "/" if name != "" else "") + one, [null, null, file], null))
		out[-1].object = library.get_animation(one)


## Where a resource lies: [its doc, its section, the other file].
func _goal(from: GtDoc, raw: String) -> Array:
	var ref: Array = GtDoc.refs(raw)[0] if GtDoc.refs(raw) else ["", ""]
	if ref[0] == "Sub":
		return [from, from.by_id("sub_resource", ref[1]), from.path if from != doc else ""]
	var link: GtDoc.GtSection = from.by_id("ext_resource", ref[1]) if ref[0] == "Ext" else null
	var path := GtDoc.goal(link)
	var other: GtDoc = GtDoc.of(FileAccess.get_file_as_string(tree.file(path))) if path.ends_with(".tres") else null
	if other:
		other.path = path
	return [other, other.all("resource")[0] if other and other.wrong == "" and other.all("resource") else null, path]


func _library(name: String, from: GtDoc, section: GtDoc.GtSection, file: String, out: Array[GtMove]) -> void:
	libraries[name] = [from, section, file]
	if section.tag == "resource" and from.sections[0].word("type") == "Animation":
		out.append(_move(section.word("resource_name") if section.has("resource_name") else from.path.get_file().get_basename(), [from, section, file], null))
	for hit: Array in entries(section.value("_data")):
		var got := _goal(from, hit[1])
		out.append(_move((name + "/" if name != "" else "") + hit[0], [got[0], got[1], got[2] if got[2] != "" else file], section))


static func _move(name: String, at: Array, library: GtDoc.GtSection) -> GtMove:
	var out := GtMove.new()
	out.name = name
	out.doc = at[0]
	out.section = at[1]
	out.file = at[2]
	out.library = library
	return out

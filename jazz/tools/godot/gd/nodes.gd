extends RefCounted
## All nodes of a scene file, with those that come from an instanced or inherited scene. It only reads text, so nothing of the game runs;
## a scene that is no text (.glb, .scn) is asked through Godot when `loads` is true.
##   var tree := GtNodes.new(folder_of_the_project, loads)
##   tree.read(doc)                    tree.spots: path -> GtSpot, "." is the scene itself; tree.kids: path -> names in their order
##   tree.find("Hero/Body")            the GtSpot, or null and tree.wrong with names like it; "%Body" and the name of the scene work too
##   tree.follow("Door", "../Hero:x")  a NodePath seen from a node: "Hero"; "" when nothing is there
##   tree.lost("Door", "../Hero/Body") it would lie in a scene that is gone, so nobody can say what is there
##   GtNodes.way("Door", "Hero")          "../Hero"
##   GtNodes.unread                    true when there was a file that is no text and `loads` is false, so the tree is not whole

const GtDoc := preload("doc.gd")
const GtLike := preload("like.gd")

static var unread: bool = false

var spots: Dictionary[String, GtSpot] = {}
var kids: Dictionary[String, Array] = {}
var wrong: String = ""
var folder: String
var loads: bool
var wires: Array[Array] = []                        # signals of the instanced scenes: [from, signal, to, method]
var troubles: PackedStringArray = []                # what does not fit together, found while reading
var _known: Dictionary[String, RefCounted] = {}     # scene file -> its tree, shared by all trees of a job


class GtSpot:
	var path: String
	var type: String = ""                           # its engine class; "" when nobody knows
	var code: String = ""                           # the path of its script
	var scene: String = ""                          # it is an instance of this file
	var foreign: bool = false                       # it was made in another scene
	var own: GtDoc.GtSection = null                     # its lines in this file
	var layers: Array = []                          # [doc, section] from the first scene to this one; [null, {values}, file] for a .glb
	var groups: Array = []
	var name: String:
		get: return path.get_file()


func _init(in_folder: String, may_load: bool, known: Dictionary[String, RefCounted] = {}) -> void:
	folder = in_folder
	loads = may_load
	_known = known


func file(path: String) -> String:
	return folder.path_join(path.trim_prefix("res://"))


func read(doc: GtDoc) -> void:
	spots = {}
	kids = {}
	wires = []
	troubles = []
	for section: GtDoc.GtSection in doc.sections:
		if section.tag == "node":
			_take(doc, section)


## All signals, with those of this file: how an instance of this scene brings them along.
func all_wires(doc: GtDoc) -> Array[Array]:
	var out := wires.duplicate()
	for section in doc.all("connection"):
		out.append([section.word("from"), section.word("signal"), section.word("to"), section.word("method")])
	return out


func title() -> String:
	return spots["."].own.word("name") if spots.has(".") and spots["."].own else ""


func _take(doc: GtDoc, section: GtDoc.GtSection) -> void:
	var parent := section.word("parent")
	var path := "." if not section.words.has("parent") else join(parent, section.word("name"))
	if section.words.has("instance"):
		var id: String = GtDoc.refs(section.words.instance)[0][1] if GtDoc.refs(section.words.instance) else ""
		var from: GtDoc.GtSection = doc.by_id("ext_resource", id)
		_instance(path, GtDoc.goal(from), section)
	elif section.words.has("type") or section.words.has("instance_placeholder"):
		if spots.has(path):
			troubles.append("two nodes are called %s" % path)
		_add(path, section.word("type") if section.words.has("type") else "Node").own = section
	elif not spots.has(path):
		path = _by_number(section, parent)
	var known := not lost(path)
	if known and path != "." and not spots.has(parent):
		troubles.append("%s: its parent %s is gone, so Godot leaves it out" % [path, parent])
	var spot: GtSpot = spots.get(path)
	if spot == null:
		spot = _add(path, "")
		if known:
			troubles.append("%s was changed here, but the scene it came from has it no more; the changes are lost" % path)
	spot.own = section
	spot.layers.append([doc, section])
	spot.groups.append_array(str_to_var(section.words.groups) if section.words.has("groups") else [])
	if section.has("script"):
		var refs := GtDoc.refs(section.value("script"))
		var script: GtDoc.GtSection = doc.by_id("ext_resource", refs[0][1]) if refs else null
		spot.code = GtDoc.goal(script)
	var index := section.word("index")
	if index.is_valid_int() and path != "." and section.words.has("type") and spots.has(parent) and int(index) < kids[parent].size():
		kids[parent].erase(path.get_file())
		kids[parent].insert(int(index), path.get_file())


## A node of an instanced scene that got another name there is still known by its number.
func _by_number(section: GtDoc.GtSection, parent: String) -> String:
	for path: String in spots:
		if section.words.has("unique_id") and path.get_base_dir() == parent.trim_prefix(".") and spots[path].layers and spots[path].layers[0][0] and spots[path].layers[-1][1].words.get("unique_id", "") == section.words.unique_id:
			return path
	return join(parent, section.word("name"))


func _add(path: String, type: String) -> GtSpot:
	var spot := GtSpot.new()
	spot.path = path
	spot.type = type
	spots[path] = spot
	kids[path] = kids.get(path, [])
	if path != ".":
		var up := path.get_base_dir() if "/" in path else "."
		kids.get_or_add(up, []).append(path.get_file())
	return spot


func _instance(path: String, scene: String, section: GtDoc.GtSection) -> void:
	var base := below(scene)
	if base == null or not base.spots.has("."):
		troubles.append("%s: the scene %s is gone or can not be read" % [path, scene])
		_add(path, "").scene = scene
		return
	for one: String in base.spots:
		var from: GtSpot = base.spots[one]
		var spot := _add(path if one == "." else join(path, one), from.type)
		spot.code = from.code
		spot.layers = from.layers.duplicate()
		spot.groups = from.groups.duplicate()
		spot.scene = scene if one == "." else from.scene
		spot.foreign = one != "."
	for wire: Array in base.wires:
		wires.append([wire[0] if path == "." else join(path, wire[0]).trim_suffix("/."), wire[1], wire[2] if path == "." else join(path, wire[2]).trim_suffix("/."), wire[3]])
	for one: String in base.kids:
		kids[path if one == "." else join(path, one)] = base.kids[one].duplicate()


## The tree of another scene; null when it is not there.
func below(scene: String) -> RefCounted:
	if _known.has(scene):
		return _known[scene]
	_known[scene] = null                             # a scene inside itself ends here
	var tree: RefCounted = (get_script() as GDScript).new(folder, loads, _known)
	if scene.get_extension() == "tscn":
		var doc := GtDoc.of(FileAccess.get_file_as_string(file(scene)))
		doc.path = scene
		if doc.wrong != "":
			return null
		tree.read(doc)
		tree.wires = tree.all_wires(doc)
	elif loads and ResourceLoader.exists(scene) and ResourceLoader.load(scene) is PackedScene:
		tree.ask((ResourceLoader.load(scene) as PackedScene).get_state(), scene)
	else:
		unread = unread or not loads and FileAccess.file_exists(file(scene))
		return null
	_known[scene] = tree
	return tree


## The same from a loaded scene, for a .glb.
func ask(state: SceneState, from: String) -> void:
	for i in state.get_node_count():
		var path := str(state.get_node_path(i)).trim_prefix("./")
		var values := {}
		for k in state.get_node_property_count(i):
			values[str(state.get_node_property_name(i, k))] = state.get_node_property_value(i, k)
		var spot := _add(path, str(state.get_node_type(i)))
		spot.layers = [[null, values, from]]
		spot.groups = Array(state.get_node_groups(i)).map(str)
		spot.code = values.script.resource_path if values.get("script") else ""


## -- paths ----------------------------------------------------------------------------------------------------------------------------

static func join(parent: String, name: String) -> String:
	return name if parent in [".", ""] else parent + "/" + name


func find(said: String) -> GtSpot:
	var path := said.strip_edges().trim_suffix("/").trim_prefix("/root/").trim_prefix("./")
	if path in ["", ".", title()] and not spots.has(path):
		path = "."
	if not spots.has(path) and path.begins_with(title() + "/"):
		path = path.trim_prefix(title() + "/")
	if path.begins_with("%"):
		path = follow(".", path)
	if spots.has(path):
		return spots[path]
	var like := GtLike.of(said.trim_prefix("%"), spots.keys(), 4)
	wrong = "there is no node \"%s\"%s" % [said, like if like != "" else "; op tree shows all"]
	return null


func unique(name: String) -> String:
	for path: String in spots:
		for layer: Array in spots[path].layers:
			if path.get_file() == name and layer[0] and layer[1].value("unique_name_in_owner") == "true":
				return path
	return ""


func follow(from: String, way_text: String) -> String:
	var at := from
	for step in way_text.get_slice(":", 0).split("/", false):
		if step.begins_with("%"):
			at = unique(step.trim_prefix("%"))
		elif step == "..":
			at = "" if at == "." else at.get_base_dir() if "/" in at else "."
		elif step != ".":
			at = join(at, step)
		if at == "" or not spots.has(at):
			return ""
	return "" if way_text.begins_with("/") else at


func lost(from: String, way_text: String = "") -> bool:
	var at := join(from, way_text.get_slice(":", 0)).simplify_path() if way_text != "" else from
	while not spots.has(at) and at != ".":
		at = at.get_base_dir() if "/" in at else "."
	return spots.has(at) and spots[at].type == ""


static func way(from: String, to: String) -> String:
	var a := PackedStringArray() if from == "." else from.split("/")
	var b := PackedStringArray() if to == "." else to.split("/")
	var same := 0
	while same < mini(a.size(), b.size()) and a[same] == b[same]:
		same += 1
	var out: PackedStringArray = []
	for i in a.size() - same:
		out.append("..")
	out.append_array(b.slice(same))
	return "/".join(out) if out else "."

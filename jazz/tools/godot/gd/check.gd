extends "inside.gd"
## What is broken in scenes, found without starting them:  {root, paths} -> [{path, bad: [...], notes: [...]}]
## Files and scripts that are gone, scripts with a mistake, nodes that lost their parent or their scene, signals that go nowhere or do
## not fit, values that nobody has any more, paths to nodes that are not there, and what Godot itself says when it loads the scene.

const GtDoc := preload("doc.gd")
const GtNodes := preload("nodes.gd")
const GtThings := preload("things.gd")
const GtFit := preload("fit.gd")
const GtWires := preload("wires.gd")
const SHAPES: Dictionary[String, Array] = {"CollisionObject2D": ["CollisionShape2D", "CollisionPolygon2D", "TileMapLayer"], "CollisionObject3D": ["CollisionShape3D", "CollisionPolygon3D"]}

var bad: Array[String] = []
var notes: Array[String] = []
var doc: GtDoc
var tree: GtNodes
var things: GtThings
var scripts: Dictionary[String, Script] = {}        # path -> script; null when it has a mistake


func work(data: Dictionary) -> Variant:
	var out := []
	for path: String in data.paths:
		bad = []
		notes = []
		_check(data.root, path)
		out.append({"path": path, "bad": bad, "notes": notes})
	return out


func _check(root_folder: String, path: String) -> void:
	doc = GtDoc.of(FileAccess.get_file_as_string(root_folder.path_join(path.trim_prefix("res://"))))
	doc.path = path
	if doc.wrong != "":
		bad.append(doc.wrong)
		return
	tree = GtNodes.new(root_folder, true)
	tree.read(doc)
	things = GtThings.new(doc, ears)
	_files()
	for trouble in tree.troubles:
		if not bad.any(func(b: String) -> bool: return "the scene %s is gone" % b.get_slice(" ", 0) in trouble):
			bad.append(trouble)
	for one: String in tree.spots:
		if tree.spots[one].own and tree.spots[one].type != "":
			_node(tree.spots[one])
	for wire in doc.all("connection"):
		_wire(wire)
	things.free_all()
	ears.take()
	var got := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)
	for said: String in ears.take():
		if not "[ext_resource]" in said and not bad.any(func(b: String) -> bool: return b.get_slice(" ", 0) in said) and not said in bad and not "Failed loading resource" in said and not "Error loading resource" in said:
			bad.append(said)
	if got == null and bad.is_empty():
		bad.append("Godot can not load it, and does not say why")


func _script(path: String) -> Script:
	if not scripts.has(path):
		scripts[path] = things.script_at(path)
		if scripts[path] == null:
			bad.append(things.wrong)
			things.wrong = ""
	return scripts[path]


func _users(id: String) -> String:
	var who := tree.spots.values().filter(func(s: GtNodes.GtSpot) -> bool: return s.own and ("\"%s\"" % id in s.own.words.get("instance", "") or s.own.lines.any(func(l: GtDoc.GtLine) -> bool: return "ExtResource(\"%s\")" % id in l.raw))).map(func(s: GtNodes.GtSpot) -> String: return s.path)
	return " (%s)" % ", ".join(who.slice(0, 4)) if who else ""


func _files() -> void:
	for one in doc.all("ext_resource"):
		var path := one.word("path")
		if ResourceLoader.exists(path):
			if one.word("type") == "Script":
				_script(path)
			continue
		var uid := ResourceUID.text_to_id(one.word("uid")) if one.words.has("uid") else ResourceUID.INVALID_ID
		if uid != ResourceUID.INVALID_ID and ResourceUID.has_id(uid) and ResourceLoader.exists(ResourceUID.get_id_path(uid)):
			notes.append("%s is now %s; Godot still finds it by its uid" % [path, ResourceUID.get_id_path(uid)])
			continue
		var there := path.get_extension() in ["png", "jpg", "webp", "svg", "wav", "ogg", "mp3", "glb"] and FileAccess.file_exists(path)
		bad.append("%s %s%s" % [path, "was never imported" if there else "is gone", _users(one.word("id"))])


func _node(spot: GtNodes.GtSpot) -> void:
	if spot.code != "" and not ResourceLoader.exists(spot.code):
		return
	var script := _script(spot.code) if spot.code != "" else null
	if spot.code != "" and script == null:
		return
	var it := things.make(spot.type, "Node")
	if it == null:
		bad.append("%s: %s" % [spot.path, things.wrong])
		things.wrong = ""
		return
	if script and not ClassDB.is_parent_class(spot.type, script.get_instance_base_type()):
		bad.append("%s is a %s, but %s extends %s" % [spot.path, spot.type, spot.code, script.get_instance_base_type()])
	for layer: Array in spot.layers:
		if layer[0]:
			things.fill(it, layer[0], layer[1])
	it.code = script
	var free := script != null and script.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name in ["_set", "_get", "_get_property_list"])
	for line in spot.own.lines:
		var info := it.info(line.name)
		if info.is_empty() and it.object.get(line.name) == null and line.raw != "null" and not free and not things.old_name(spot.type, line):
			bad.append("%s has no \"%s\" any more; the line %s = %s does nothing" % [spot.path, line.name, line.name, line.raw.left(40)])
		elif GtFit.is_node(info) or info.get("type", 0) == TYPE_NODE_PATH:
			_points(spot, line)
	_empty(spot, it)


func _points(spot: GtNodes.GtSpot, line: GtDoc.GtLine) -> void:
	for hit in RegEx.create_from_string("NodePath\\(\"([^\"]*)\"\\)").search_all(line.raw):
		var way := hit.get_string(1)
		if way == "" or way.begins_with("/") or way.begins_with(":") or tree.follow(spot.path, way) != "" or tree.lost(spot.path, way):
			continue
		if not GtNodes.join(spot.path, way.get_slice(":", 0)).simplify_path().begins_with(".."):
			bad.append("%s: %s points to %s, and nothing is there" % [spot.path, line.name, way])
		elif line.name != "skeleton":                # Godot itself writes that one into meshes that have no skeleton
			notes.append("%s: %s points to %s, outside of this scene: it works only where that node is there too" % [spot.path, line.name, way])


## Not wrong for Godot, but nearly always forgotten. A script may do it later, so then nothing is said.
func _empty(spot: GtNodes.GtSpot, it: GtThings.GtThing) -> void:
	if spot.code != "":
		return
	if spot.type in ["CollisionShape2D", "CollisionShape3D"] and it.object.get("shape") == null and not spot.own.has("shape"):
		notes.append("%s has no shape, so nothing touches it" % spot.path)
	for body in SHAPES:
		if ClassDB.is_parent_class(spot.type, body) and not tree.kids[spot.path].any(func(k: String) -> bool: return tree.spots[GtNodes.join(spot.path, k)].type in SHAPES[body]):
			notes.append("%s (%s) has no %s below it, so nothing touches it" % [spot.path, spot.type, SHAPES[body][0]])
	if spot.type.begins_with("AnimatedSprite") and not spot.own.has("sprite_frames") and it.object.get("sprite_frames") == null:
		notes.append("%s has no sprite_frames, so nothing is seen" % spot.path)


func _wire(wire: GtDoc.GtSection) -> void:
	var what := "signal %s from %s to %s of %s" % [wire.word("signal"), wire.word("from"), wire.word("method"), wire.word("to")]
	var ends: Array = ["from", "to"].map(func(w: String) -> GtNodes.GtSpot: return tree.spots.get(tree.follow(".", wire.word(w))))
	if null in ends:
		if ["from", "to"].any(func(w: String) -> bool: return tree.lost(".", wire.word(w))):
			return
		bad.append("%s: there is no node %s" % [what, wire.word("from") if ends[0] == null else wire.word("to")])
		return
	if ends.any(func(s: GtNodes.GtSpot) -> bool: return s.type == "" or s.code != "" and (not ResourceLoader.exists(s.code) or _script(s.code) == null)):
		return                                      # the broken script or scene is said already
	var sent := GtWires.signal_of(ends[0].type, scripts.get(ends[0].code), wire.word("signal"))
	var method := GtWires.method_of(ends[1].type, scripts.get(ends[1].code), wire.word("method"))
	if sent.is_empty():
		bad.append("%s: there is no such signal" % what)
	elif method.is_empty():
		bad.append("%s: the method is gone%s" % [what, " from " + ends[1].code if ends[1].code != "" else "; the node has no script"])
	else:
		var binds: Variant = str_to_var(wire.words.binds) if wire.words.has("binds") and not "Resource(" in wire.words.binds else []
		var fault := GtWires.fits(sent, method, binds.size() if binds else 0, int(wire.words.get("unbinds", "0")))
		if fault != "" and not wire.words.has("binds"):
			bad.append("%s: %s" % [what, fault])

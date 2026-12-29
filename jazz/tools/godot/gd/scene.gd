extends "inside.gd"
## A new scene, or a scene changed by steps, for tools/scene.mjs. It gives back text and writes nothing: all steps or none.
##   {root, path, steps, type, name, from}      -> {text, said, notes}; with a type the scene is new, `from` is a scene it builds on

const GtDoc := preload("doc.gd")
const GtNodes := preload("nodes.gd")
const GtThings := preload("things.gd")
const GtSteps := preload("steps.gd")
const GtTres := preload("tres.gd")


func work(data: Dictionary) -> Variant:
	if data.has("type"):
		return _new(data)
	var doc: GtDoc = GtDoc.of(FileAccess.get_file_as_string(data.root.path_join(data.path.trim_prefix("res://"))))
	doc.path = data.path
	return _edit(data, doc, true)


func _new(data: Dictionary) -> Variant:
	var doc: GtDoc = GtDoc.of("[gd_scene format=3 uid=\"%s\"]\n" % ResourceUID.id_to_text(ResourceUID.create_id()))
	doc.path = data.path
	var name: String = data.name if data.name != "" else data.path.get_file().get_basename().to_pascal_case()
	if name.validate_node_name() != name:
		return no("\"%s\" can not be the name of a node" % name)
	var words: Dictionary[String, String] = {"name": JSON.stringify(name), "unique_id": str(randi_range(1, 0x7fffffff))}
	var first := []
	if data.from != "":
		var from: String = "res://" + data.from.trim_prefix("res://")
		if not ResourceLoader.exists(from) or not ResourceLoader.load(from) is PackedScene:
			return no("there is no scene %s" % from)
		words.instance = "ExtResource(\"%s\")" % doc.external(from, "PackedScene")
	else:
		var things := GtThings.new(doc, ears)
		var it := things.make(data.type, "Node")
		if it == null or not it.object is Node:
			return no(things.wrong if it == null else "%s is no node" % data.type)
		words.type = JSON.stringify(it.object.get_class())
		if it.code:
			first = [{"do": "attach", "node": ".", "script": it.code.resource_path}]
		things.free_all()
	var top := doc.fresh("node", {})
	for word in words:
		top.say(word, words[word])
	return _edit({"path": data.path, "root": data.root, "steps": first + data.steps, "quiet": first.size()}, doc, false)


func _edit(data: Dictionary, doc: GtDoc, old: bool) -> Variant:
	if doc.wrong != "":
		return no("%s can not be read: %s" % [data.path, doc.wrong])
	var before := trial(doc.text(), "tscn") if old else PackedStringArray()
	var used := doc.used()
	var ids := doc.sections.map(func(s: GtDoc.GtSection) -> String: return s.word("id"))
	var tree: GtNodes = GtNodes.new(data.root, true)
	tree.read(doc)
	var things := GtThings.new(doc, ears)
	var steps := GtSteps.new(doc, tree, things)
	var said: PackedStringArray = []
	var quiet: int = data.get("quiet", 0)
	for i: int in data.steps.size():
		if not data.steps[i] is Dictionary:
			return no("step %d is no step; one is like {\"do\": \"set\", \"node\": \"Hero\", \"set\": {\"visible\": false}}" % (i + 1))
		var one := steps.go(data.steps[i])
		if steps.wrong != "":
			things.free_all()
			return no("Step %d (%s): %s\nNothing was saved." % [i + 1 - quiet, str(data.steps[i].get("do", "?")) + (" " + str(data.steps[i].node) if data.steps[i].has("node") else ""), steps.wrong])
		if i >= quiet:
			said.append(one)
	things.free_all()
	doc.sweep(used, ids)
	doc.tidy()
	var text := GtTres.whole(doc)
	var new := Array(trial(text, "tscn")).filter(func(e: String) -> bool: return not e in before)
	if new:
		return no("The scene would not load any more, so nothing was saved:\n%s" % "\n".join(new.slice(0, 5)))
	return {"text": text, "said": said, "notes": steps.notes, "troubles": tree.troubles}

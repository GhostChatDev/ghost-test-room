extends "inside.gd"
## Resources as files, for tools/resource.mjs. It gives back text and writes nothing.
##   {do: "new", path, type, set}       {do: "set", path, set}       {do: "kinds", type, match}
##   {do: "frames" | "theme" | "gradient" | "curve" | "noise" | "shader", ...}      helpers for what is long by hand; makers.gd has them
##   data.uid: the uid of the file that this one takes the place of

const GtDoc := preload("doc.gd")
const GtFit := preload("fit.gd")
const GtLike := preload("like.gd")
const GtThings := preload("things.gd")
const GtTres := preload("tres.gd")
const GtMakers := preload("makers.gd")


func work(data: Dictionary) -> Variant:
	match data.do:
		"kinds": return _kinds(data)
		"set": return _set_in(data)
	var doc: GtDoc = GtDoc.of("[gd_resource]\n")
	var things := GtThings.new(doc, ears)
	var maker := GtMakers.new(things)
	var thing: GtThings.GtThing = things.make(data.type) if data.do == "new" else maker.call(data.do, data)
	var why: String = things.wrong if things.wrong != "" else maker.wrong
	if why == "" and thing and not thing.object is Resource:
		why = "%s is a node; it goes into a scene: the tool scene" % data.type
	if why == "" and data.get("set") and data.do != "theme":
		things.change_all(thing, maker.switched(thing, data.set))
		why = things.wrong
	if why != "":
		things.free_all()
		return no(why)
	return _tried(GtTres.page(things, thing, data.uid), maker.notes, [])


func _tried(text: String, notes: PackedStringArray, before: Array) -> Variant:
	var new := Array(trial(text, "tres")).filter(func(e: String) -> bool: return not e in before)
	return no("The file would not load, so nothing was saved:\n%s" % "\n".join(new.slice(0, 5))) if new else {"text": text, "notes": notes}


func _set_in(data: Dictionary) -> Variant:
	var doc: GtDoc = GtDoc.of(FileAccess.get_file_as_string(data.root.path_join(data.path.trim_prefix("res://"))))
	var main := doc.all("resource")
	if doc.wrong != "" or main.is_empty():
		return no("%s can not be read: %s" % [data.path, doc.wrong if doc.wrong != "" else "it has no [resource]"])
	doc.path = data.path
	var before := Array(trial(doc.text(), "tres"))
	var used := doc.used()
	var ids := doc.sections.map(func(s: GtDoc.GtSection) -> String: return s.word("id"))
	var things := GtThings.new(doc, ears)
	var thing := things.make(doc.sections[0].word("type"))
	if thing == null:
		return no(things.wrong)
	things.fill(thing, doc, main[0])
	var maker := GtMakers.new(things)
	GtTres.change(things, main[0], thing, maker.switched(thing, data.set))
	if things.wrong != "":
		return no("%s\nNothing was saved." % things.wrong)
	doc.sweep(used, ids)
	doc.tidy()
	return _tried(GtTres.whole(doc), maker.notes, before)


## Without a type the classes that are resources; with one its properties, their types and standard values.
func _kinds(data: Dictionary) -> Variant:
	if data.type == "":
		var words: PackedStringArray = data.match.to_lower().split(" ", false)
		var names := Array(ClassDB.get_inheriters_from_class("Resource")).filter(func(n: String) -> bool: return ClassDB.can_instantiate(n) and not n.begins_with("Editor") and Array(words).all(func(w: String) -> bool: return w in n.to_lower()))
		for one in ProjectSettings.get_global_class_list():
			var script := ResourceLoader.load(one.path) as Script
			if script and ClassDB.is_parent_class(script.get_instance_base_type(), "Resource") and Array(words).all(func(w: String) -> bool: return w in String(one["class"]).to_lower()):
				names.append("%s (%s)" % [one["class"], one.path])
		return names
	var things := GtThings.new(GtDoc.of("[gd_resource]\n"), ears)
	var thing := things.make(data.type)
	if thing == null:
		return no(things.wrong)
	var out := [] 
	for info in thing.infos():
		if info.usage & PROPERTY_USAGE_STORAGE and not info.name in ["script", "resource_local_to_scene", "resource_name"] and (data.match == "" or data.match.to_lower() in String(info.name).to_lower()):
			var usual: Variant = thing.code.get_property_default_value(info.name) if thing.ours(info.name) else thing.object.get(info.name)
			out.append("%s: %s%s" % [info.name, GtFit.type_text(info), "   (standard %s)" % var_to_str(usual).left(60) if usual != null and not usual is Object else ""])
	things.free_all()
	return out

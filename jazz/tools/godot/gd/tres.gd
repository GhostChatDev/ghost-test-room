extends RefCounted
## Values that go into the section of a resource, in a scene (sub_resource) or in a file of its own ([resource]).
##   GtTres.change(things, section, thing, {"size": [1, 2], "material:roughness": 0.5})     the ids of the resources that changed

const GtDoc := preload("doc.gd")
const GtThings := preload("things.gd")


static func change(things: GtThings, section: GtDoc.GtSection, thing: GtThings.GtThing, values: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	var plain := {}
	for name: String in values:
		var first := name.get_slice(":", 0)
		var refs := GtDoc.refs(section.value(first)) if ":" in name and not name.begins_with("metadata/") else []
		if refs and refs[0][0] == "Sub":
			var inner: String = refs[0][1]
			ids.append_array(change(things, things.doc.by_id("sub_resource", inner), things.sub(inner), {name.substr(first.length() + 1): values[name]}))
		elif refs:
			things.wrong = "%s is the file %s; change it there" % [first, GtThings.path_in(things.doc, section.value(first))]
		else:
			plain[name] = values[name]
		if things.wrong != "":
			return []
	var lines := things.change_all(thing, plain, section)
	for name in lines:
		if lines[name] == "" or things.standard(thing, name, lines[name]):
			section.drop(name)
		else:
			section.put(name, lines[name], thing.order())
	if plain:
		ids.append(section.word("id"))
	return ids


## A resource as the text of a file.
static func page(things: GtThings, thing: GtThings.GtThing, uid: String) -> String:
	var doc := things.doc
	var head := doc.sections[0]
	head.say("type", JSON.stringify(thing.object.get_class()))
	if thing.code and thing.code.get_global_name() != &"":
		head.say("script_class", JSON.stringify(thing.code.get_global_name()))
	head.say("format", "3")
	head.say("uid", "\"%s\"" % (uid if uid != "" else ResourceUID.id_to_text(ResourceUID.create_id())))
	things.pour(thing, thing.object as Resource, doc.fresh("resource", {}))
	doc.tidy()
	return whole(doc)


## The text of a file; one with packed bytes in it is of format 4.
static func whole(doc: GtDoc) -> String:
	var text := doc.text()
	if "PackedByteArray(\"" in text and doc.sections[0].word("format") == "3":
		doc.sections[0].say("format", "4")
		text = doc.text()
	return text

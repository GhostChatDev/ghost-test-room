extends RefCounted
## A .tscn or .tres as text: sections with lines. A change of one value changes one line, all else stays to the letter.
## Godot's own saving writes the whole file anew and drops what it does not know just now (a script with a mistake, a comment).
##   var doc := GtDoc.of(text)              doc.wrong says what is not right with the text, "" when it is good
##   doc.sections                         [GtSection]; doc.text() puts all together again
##   section.word("name")                 a word of its first line: [node name="Hero"] gives "Hero"
##   section.value("speed")               the text behind "speed = ", "" when it is not there; put() and drop() change it
##   GtDoc.goal(section)                  the file that an ext_resource means, also when it was moved
##   doc.external("res://a.png", "Texture2D")      the id of an ext_resource; made when it is new
##   doc.fresh("sub_resource", {...}, before)      a new section; doc.sweep(old) takes out resources that nobody uses any more

const TOGETHER: Array[String] = ["ext_resource", "connection", "editable"]           # these stand without an empty line between them
const ORDER: Array[String] = ["gd_scene", "gd_resource", "ext_resource", "sub_resource", "resource", "node", "connection", "editable"]
const NODE_WORDS: Array[String] = ["name", "type", "parent", "parent_id_path", "owner", "owner_uid_path", "index", "unique_id", "node_paths", "groups", "instance_placeholder", "instance"]

var sections: Array[GtSection] = []
var wrong: String = ""
var path: String = ""
var tail: String = ""
var windows: bool = false                           # its lines end with \r\n; here they are \n, and lib/scenes.mjs puts them back
static var _refs: RegEx = RegEx.create_from_string("(Ext|Sub)Resource\\(\\s*\"([^\"]*)\"\\s*\\)")


class GtSection:
	var tag: String = ""
	var words: Dictionary[String, String] = {}      # the first line: name -> its text, "\"Hero\""
	var lead: String = ""                           # empty lines and comments before it
	var head: String = ""                           # the first line as it was read; "" when it must be written anew
	var lines: Array[GtLine] = []
	var follows: GtSection = null                     # the one before it when it was read; null for a new one

	func word(name: String) -> String:
		var raw: String = words.get(name, "")
		return str_to_var(raw) if raw.begins_with("\"") or raw.begins_with("&\"") else raw

	func say(name: String, raw: String) -> void:
		if words.get(name, "") == raw:
			return
		head = ""
		var fresh := not words.has(name)
		words[name] = raw
		if fresh and tag == "node":
			var old := words.duplicate()
			words.clear()
			for one: String in NODE_WORDS + old.keys():
				if old.has(one):
					words[one] = old[one]

	func unsay(name: String) -> void:
		if words.erase(name):
			head = ""

	func at(name: String) -> int:
		for i in lines.size():
			if lines[i].name == name:
				return i
		return -1

	func has(name: String) -> bool:
		return at(name) >= 0

	func value(name: String) -> String:
		var i := at(name)
		return lines[i].raw if i >= 0 else ""

	## `order`: all names in the order in which Godot writes them; a new line goes where Godot would put it.
	func put(name: String, raw: String, order: PackedStringArray = []) -> void:
		var i := at(name)
		if i >= 0:
			lines[i].raw = raw
			return
		var line := GtLine.new()
		line.name = name
		line.start = (JSON.stringify(name) if " " in name or "=" in name or "\"" in name else name) + " = "
		line.raw = raw
		var place := order.find(name)
		i = lines.size()
		while place >= 0 and i > 0 and order.find(lines[i - 1].name) > place:
			i -= 1
		lines.insert(i, line)

	func drop(name: String) -> bool:
		var i := at(name)
		if i >= 0:
			lines.remove_at(i)
		return i >= 0

	func copy() -> GtSection:
		var out := GtSection.new()
		out.tag = tag
		out.words = words.duplicate()
		for line in lines:
			var one := GtLine.new()
			one.name = line.name
			one.start = line.start
			one.raw = line.raw
			out.lines.append(one)
		return out

	func text() -> String:
		var out: PackedStringArray = [lead, head if head != "" else "[" + " ".join([tag] + words.keys().map(func(k: String) -> String: return "%s=%s%s" % [k, " " if k == "binds" else "", words[k]])) + "]", "\n"]
		for line in lines:
			out.append_array([line.start, line.raw, "\n"])
		return "".join(out)


class GtLine:
	var name: String = ""
	var start: String = ""                          # all before the value, with comments and empty lines above
	var raw: String = ""


static func of(text: String) -> RefCounted:
	var doc: RefCounted = new()
	doc.windows = text.get_slice("\n", 0).ends_with("\r")
	doc._read(text.replace("\r\n", "\n") if doc.windows else text)        # one that is only inside of a value belongs to it
	return doc


func text() -> String:
	return "".join(sections.map(func(s: GtSection) -> String: return s.text())) + tail


func _read(text: String) -> void:
	var from := 0                                   # where the part begins that belongs to no line yet
	var at := 0
	while at < text.length():
		var end := text.find("\n", at)
		end = text.length() if end < 0 else end
		var line := text.substr(at, end - at)
		if line.strip_edges() == "" or line.begins_with(";"):
			at = end + 1
			continue
		if line.begins_with("["):
			end = _end(text, at)
			var section := GtSection.new()
			section.lead = text.substr(from, at - from)
			section.head = text.substr(at, end - at)
			_words(section)
			section.follows = sections[-1] if sections else section
			sections.append(section)
		else:
			var sign := line.find("=")
			if sign < 1 or sections.is_empty():
				wrong = "line %d can not be read: %s" % [text.count("\n", 0, at) + 1, line.left(60)]
				return
			while sign + 1 < line.length() and line[sign + 1] == " ":
				sign += 1
			end = _end(text, at + sign + 1)
			var one := GtLine.new()
			one.name = line.get_slice("=", 0).strip_edges()
			if one.name.begins_with("\""):
				one.name = str_to_var(one.name)
			one.start = text.substr(from, at + sign + 1 - from)
			one.raw = text.substr(at + sign + 1, end - at - sign - 1)
			sections[-1].lines.append(one)
		at = end + 1
		from = at
	tail = text.substr(from)
	if sections.is_empty() or not sections[0].tag in ["gd_scene", "gd_resource"]:
		wrong = "it does not begin with [gd_scene] or [gd_resource]"


## Where a value ends: at the end of a line, when no bracket and no text is open any more.
static func _end(text: String, from: int) -> int:
	var deep := 0
	var quoted := false
	var at := from
	while at < text.length():
		var end := text.find("\n", at)
		end = text.length() if end < 0 else end
		var line := text.substr(at, end - at)
		if quoted or "\"" in line:
			var bare: PackedStringArray = []
			var parts := line.split("\"")
			for i in parts.size():
				if not quoted:
					bare.append(parts[i])
				if i < parts.size() - 1:
					var odd := (parts[i].length() - parts[i].rstrip("\\").length()) % 2 == 1
					quoted = quoted if quoted and odd else not quoted
			line = "".join(bare)
		for sign: String in ["(", "[", "{"]:
			deep += line.count(sign)
		for sign: String in [")", "]", "}"]:
			deep -= line.count(sign)
		if deep <= 0 and not quoted:
			return end
		at = end + 1
	return text.length()


## [node name="Hero" groups=["a", "b"] instance=ExtResource("1")]
static func _words(section: GtSection) -> void:
	var line := section.head.strip_edges().trim_prefix("[").trim_suffix("]")
	section.tag = line.get_slice(" ", 0)
	var at := section.tag.length()
	while at < line.length():
		var sign := line.find("=", at)
		if sign < 0:
			return
		var from := sign + 1
		while from < line.length() and line[from] == " ":
			from += 1
		var end := from
		var deep := 0
		var quoted := false
		while end < line.length() and (deep > 0 or quoted or line[end] != " "):
			var c := line[end]
			if quoted and c == "\\":
				end += 1
			elif c == "\"":
				quoted = not quoted
			elif not quoted:
				deep += int(c in "([{") - int(c in ")]}")
			end += 1
		section.words[line.substr(at, sign - at).strip_edges()] = line.substr(from, end - from)
		at = end


func all(tag: String) -> Array[GtSection]:
	return sections.filter(func(s: GtSection) -> bool: return s.tag == tag)


func by_id(tag: String, id: String) -> GtSection:
	for s in sections:
		if s.tag == tag and s.word("id") == id:
			return s
	return null


## The ids that a text names: [["Ext", "1_abcde"], ["Sub", "Shape_x"]].
static func refs(raw: String) -> Array:
	if not "Resource(" in raw:
		return []
	return _refs.search_all(raw).map(func(m: RegExMatch) -> Array: return [m.get_string(1), m.get_string(2)])


## A new section behind the last one of its kind, or before `before`.
func fresh(tag: String, words: Dictionary[String, String], before: GtSection = null) -> GtSection:
	var section := GtSection.new()
	section.tag = tag
	section.words = words
	var i := sections.find(before) if before else -1
	if i < 0:
		i = sections.size()
		while i > 0 and ORDER.find(sections[i - 1].tag) > ORDER.find(tag):
			i -= 1
	sections.insert(i, section)
	return section


## Between two sections stands an empty line, but not between two of the same short kind. Only where something came or went.
func tidy() -> void:
	for i in range(1, sections.size()):
		var close := sections[i].tag == sections[i - 1].tag and sections[i].tag in TOGETHER
		if sections[i].follows != sections[i - 1] and sections[i].lead.strip_edges() == "":
			sections[i].lead = "" if close else "\n"


## Godot goes by the uid first and takes the path only when nobody has that uid. Here a file that is there wins over one that is not.
static func goal(link: GtSection) -> String:
	var path := link.word("path") if link else ""
	var uid := ResourceUID.text_to_id(link.word("uid")) if link and link.words.has("uid") else ResourceUID.INVALID_ID
	if uid == ResourceUID.INVALID_ID or not ResourceUID.has_id(uid):
		return path
	return ResourceUID.get_id_path(uid) if FileAccess.file_exists(ResourceUID.get_id_path(uid)) or not FileAccess.file_exists(path) else path


## For a job in the empty project, where Godot does not know the files of the game: {"uid://b1": "game/hero.tscn"}.
static func know(uids: Dictionary) -> void:
	for uid: String in uids:
		if not ResourceUID.has_id(ResourceUID.text_to_id(uid)):
			ResourceUID.add_id(ResourceUID.text_to_id(uid), "res://" + uids[uid])


func new_id(kind: String) -> String:
	while true:
		var id := kind + "_"
		for i in 5:
			id += "abcdefghijklmnopqrstuvwxy012345678"[randi() % 34]
		if by_id("sub_resource", id) == null and by_id("ext_resource", id) == null:
			return id
	return ""


func external(file: String, type: String) -> String:
	var ours := all("ext_resource")
	for s in ours:
		if file in [s.word("path"), goal(s)]:
			return s.word("id")
	var id := new_id(str(ours.size() + 1))
	var words: Dictionary[String, String] = {"type": JSON.stringify(type)}
	var uid := ResourceLoader.get_resource_uid(file)
	if ResourceUID.has_id(uid):                     # one that no import has seen yet would only make Godot warn
		words.uid = "\"%s\"" % ResourceUID.id_to_text(uid)
	words.path = JSON.stringify(file)
	words.id = "\"%s\"" % id
	fresh("ext_resource", words)
	return id


## How often each ext_resource and sub_resource is named: {"Sub Shape_x": 2}.
func used() -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for s in sections:
		var texts: Array = s.words.values() + s.lines.map(func(l: GtLine) -> String: return l.raw)
		for raw: String in texts:
			for ref: Array in refs(raw):
				var key := "%s %s" % ref
				out[key] = out.get(key, 0) + 1
	return out


## Takes out resources that were used in `old` (used() before the change) or are new, and that nobody names now.
func sweep(old: Dictionary[String, int], ids: Array) -> void:
	while true:
		var now := used()
		var gone := sections.filter(func(s: GtSection) -> bool:
			if not s.tag in ["ext_resource", "sub_resource"]:
				return false
			var key := ("Ext " if s.tag == "ext_resource" else "Sub ") + s.word("id")
			return not now.has(key) and (old.has(key) or not s.word("id") in ids))
		if gone.is_empty():
			return
		for s: GtSection in gone:
			sections.erase(s)

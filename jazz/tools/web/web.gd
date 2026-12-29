extends RefCounted
## The small web templates of the studio (web_2d.zip, web_3d.zip): the engine for a browser without the parts our games do not use.
## With one of them in tools/web an export for the web needs nothing but the Godot program. tools/studio.gd calls this:
##   studio.gd -- web          which template this game is exported with, and whether it has all the game names
##   studio.gd -- web small    takes the smallest that has everything: 2d for a game without 3D, else 3d
##   studio.gd -- web full     takes the official template again (Godot editor: Editor > Manage Export Templates)
## What a template lacks stands in the json beside it: "gone" (classes), "members" (of classes that stayed) and "words"
## (what names no class: calls of a part that is out, and settings).
## Only what the game can reach from its first scene and its autoloads counts, not the tools and tests that lie beside it.

const FOLDER: String = "tools/web"
const SMALL: Array[String] = ["2d", "3d"]                                       # the smallest first
const CHANGE: String = "godot --headless -s tools/studio.gd -- web "
const PLACE: String = "Editor > Manage Export Templates in the Godot editor"
const ALSO: Array[String] = ["LICENSE.txt", "COPYRIGHT.txt", "web.gd", ".gdignore"]

var names: Dictionary[String, String] = {}                                       # class_name -> file
var uids: Dictionary[String, String] = {}
var files: Dictionary[String, bool] = {}
static var texts: RegEx = RegEx.create_from_string("\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'|#.*")


## `studio`: where all templates lie. Returns the exit code.
func run(studio: String, folder: String, words: Array) -> int:
	var preset := FileAccess.get_file_as_string(folder.path_join("export_presets.cfg"))
	var now := _taken(preset)
	if now == "?":
		print("REFUSED: export_presets.cfg has no preset for the web. Copy the one of a starter")
		return 1
	var wish: String = words[1] if words.size() > 1 else ""
	if words.size() > 2 or not wish in ["", "small", "full", "2d", "3d"]:
		return 2
	if wish == "":
		print("web: " + ("the official template" if now == "" else now))
		return _tell(faults(folder))
	if wish == "full":
		_take(folder, preset, "")
		print("web: the official template from now on. Without it on this machine: %s, or `%ssmall`" % [PLACE, CHANGE])
		return 0
	var why: Array[String] = []
	for kind in (SMALL if wish == "small" else [wish]):
		var from := folder if FileAccess.file_exists(folder.path_join(_zip(kind))) else studio
		if not FileAccess.file_exists(from.path_join(_zip(kind))):
			print("      %s is neither here nor in the studio" % _zip(kind))
			continue
		var lacks := missing(folder, _json(from.path_join(_zip(kind).get_basename() + ".json")))
		if lacks.is_empty():
			bring(from, folder, kind)
			_take(folder, preset, "res://" + _zip(kind))
			print("web: %s from now on. It has everything this game names" % _zip(kind))
			return 0
		print("      not %s, %d thing(s) are missing there, for example %s" % [_zip(kind), lacks.size(), lacks[0]])
		why = lacks
	return _tell(why)


## Copies one template with its papers into a game.
static func bring(from: String, folder: String, kind: String) -> void:
	if from == folder:
		return
	DirAccess.make_dir_recursive_absolute(folder.path_join(FOLDER))
	for file: String in ALSO + ["web_%s.zip" % kind, "web_%s.json" % kind]:
		DirAccess.copy_absolute(from.path_join(FOLDER).path_join(file), folder.path_join(FOLDER).path_join(file))


## What stands between this game and its export: an empty list when all is well or the official template is taken.
func faults(folder: String) -> Array[String]:
	var now := _taken(FileAccess.get_file_as_string(folder.path_join("export_presets.cfg"))).trim_prefix("res://")
	if not now.begins_with(FOLDER):
		return []
	if not FileAccess.file_exists(folder.path_join(now)):
		return ["%s is missing. `%ssmall` brings it back, `%sfull` takes the official one" % [now, CHANGE, CHANGE]]
	return missing(folder, _json(folder.path_join(now.get_basename() + ".json")))


## Everything the game names and this template lacks, as "file:line  name".
func missing(folder: String, about: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var gone: Array = about.get("gone", [])
	var words: Array = about.get("words", [])
	if gone.is_empty():
		return ["the json beside the template says nothing about its classes"]
	var plain := words.filter(func(w: String) -> bool: return not "=" in w)
	var members: Array = about.get("members", ["-"])
	var code := RegEx.create_from_string("\\b(%s)\\b|\\.(%s)\\b" % ["|".join(gone + plain), "|".join(members)])
	var typed := RegEx.create_from_string("type=\"(%s)\"|^(%s) = " % ["|".join(gone), "|".join(members)])
	for file in reached(folder):
		var kind := file.get_extension()
		if kind in ["gd", "tscn", "tres"]:
			var lines := FileAccess.get_file_as_string(folder.path_join(file)).split("\n")
			for i in lines.size():
				for found in (code.search_all(bare(lines[i])) if kind == "gd" else typed.search_all(lines[i])):
					out.append("%s:%d  %s" % [file, i + 1, found.get_string(1) + found.get_string(2)])
		var brought := FileAccess.get_file_as_string(folder.path_join(file + ".import")) if FileAccess.file_exists(folder.path_join(file + ".import")) else ""
		if "importer=\"scene\"" in brought and "Node3D" in gone:
			out.append("%s  Node3D (an imported model)" % file)
		for word: String in words:
			if "=" in word and (word in brought or (file == "project.godot" and word in FileAccess.get_file_as_string(folder.path_join(file)))):
				out.append("%s  %s" % [file, word])
	return out


## A line of a script without its texts and its remark.
static func bare(line: String) -> String:
	return texts.sub(line, "", true)


## Every file the running game can come to: from the first scene and the autoloads along paths and class names.
## A path with a blank in it ("res://rooms/%s.tscn") counts for the whole folder.
func reached(folder: String) -> Array[String]:
	for file in _all(folder, ""):
		files[file] = true
	var known := RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
	for file in files:
		var beside := folder.path_join(file + ".uid")
		if FileAccess.file_exists(beside):
			uids[FileAccess.get_file_as_string(beside).strip_edges()] = file
		if file.get_extension() == "gd":
			for found in known.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
				names[found.get_string(1)] = file
		elif file.get_extension() in ["tscn", "tres"]:
			var own := RegEx.create_from_string("^\\[gd_\\w+ [^\\n]*uid=\"([^\"]+)\"").search(FileAccess.get_file_as_string(folder.path_join(file)))
			if own != null:
				uids[own.get_string(1)] = file
	var ours := RegEx.create_from_string("\\b(%s)\\b" % "|".join(names.keys())) if not names.is_empty() else null
	var open: Array[String] = ["project.godot"]
	var out: Dictionary[String, bool] = {"project.godot": true}
	while not open.is_empty():
		var file: String = open.pop_back()
		if not file.get_extension() in ["gd", "tscn", "tres", "godot", "json", "txt", "cfg", "gdshader", "gdshaderinc"]:
			continue
		var text := FileAccess.get_file_as_string(folder.path_join(file))
		var next := _paths(text, file)
		if file.get_extension() == "gd" and ours != null:
			for line in text.split("\n"):
				next.append_array(ours.search_all(bare(line)).map(func(m: RegExMatch) -> String: return names[m.get_string()]))
		for other: String in next:
			if not out.has(other):
				out[other] = true
				open.append(other)
	return out.keys()


func _paths(text: String, file: String) -> Array:
	var out := []
	for found in RegEx.create_from_string("[\"'*](res://[^\"'\\n]*|uid://\\w+)|(?:pre)?load\\(\"([^\"]+)\"").search_all(text):
		var path := found.get_string(1) + found.get_string(2)
		path = uids.get(path, path).trim_prefix("res://")
		if path in files:
			out.append(path)
		elif file.get_base_dir().path_join(path) in files:
			out.append(file.get_base_dir().path_join(path))
		elif "%" in path or "{" in path or path.ends_with("/"):
			var start := path.get_slice("%", 0).get_slice("{", 0)
			if start != "":
				out.append_array(files.keys().filter(func(f: String) -> bool: return f.begins_with(start)))
	return out


func _all(folder: String, below: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(folder.path_join(below))
	if dir == null or FileAccess.file_exists(folder.path_join(below).path_join(".gdignore")):
		return out
	for file in dir.get_files():
		if not file.get_extension() in ["import", "uid"]:
			out.append(below.path_join(file))
	for sub in dir.get_directories():
		if not sub in [".godot", "tests", "tools", "build", "shots"]:      # the presets leave them out
			out.append_array(_all(folder, below.path_join(sub)))
	return out


func _tell(faults_now: Array[String]) -> int:
	for line in faults_now.slice(0, 12):
		print("  " + line)
	if faults_now.is_empty():
		print("web: it has everything this game names")
		return 0
	print("REFUSED: the small template lacks %d thing(s) this game names. `%sfull` takes the official one, which has all" % [faults_now.size(), CHANGE])
	return 1


static func _zip(kind: String) -> String:
	return "%s/web_%s.zip" % [FOLDER, kind]


## The template of the web preset; "" is the official one, "?" no preset for the web.
static func _taken(preset: String) -> String:
	var found := _line().search(preset)
	return "?" if found == null else found.get_string(2)


static func _take(folder: String, preset: String, path: String) -> void:
	var file := FileAccess.open(folder.path_join("export_presets.cfg"), FileAccess.WRITE)
	file.store_string(_line().sub(preset, "$1" + path + "$3"))


static func _line() -> RegEx:
	return RegEx.create_from_string("(?s)(platform=\"Web\".*?custom_template/release=\")([^\"]*)(\")")


static func _json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}

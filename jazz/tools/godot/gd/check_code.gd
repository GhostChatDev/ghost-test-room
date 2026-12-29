extends "job.gd"
## Reads scripts and shaders and gives back what Godot has to say about them, for the tool script. It runs in the project, one start for all.
##   {files: ["game/hero.gd", "art/glow.gdshader"], warnings: true}
##   -> {errors: [{file, line, text}], warnings: [the same]}
## First every script is loaded as in the game: these are the errors. Then once more with all warnings turned into errors, because
## without a debugger Godot keeps its warnings to itself. The two answers together are the same as those of the editor.
## Godot says the errors of a script only at its first loading, and loads the autoloads before a job begins. Those are not heard here;
## tools/script.mjs takes them from what Godot printed before.

const WARN: String = "debug/gdscript/warnings/"
const MARK: String = " (Warning treated as error.)"
const OPEN: Array[String] = ["Variant", "JavaScriptObject", "JavaObject", "JavaClass"]     # these may have any name
const UNSAFE: Array[String] = ["unsafe_method_access", "unsafe_property_access"]


class Ear extends Logger:
	var heard: Array[Dictionary] = []
	var now: String = ""                     # the file that is just being read; a shader error does not name its file
	var lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		lock.lock()
		heard.append({"file": file, "line": line, "text": rationale if rationale != "" else code, "type": type, "now": now})
		lock.unlock()


var ear := Ear.new()


func work(data: Dictionary) -> Variant:
	OS.add_logger(ear)
	_read(data.files, ResourceLoader.CACHE_MODE_REUSE)
	var errors := _sorted_out(ear.heard)
	var warnings: Array[Dictionary] = []
	ear.heard = []
	await _strict(data.warnings)
	_read(data.files.filter(func(f: String) -> bool: return f.ends_with(".gd")), ResourceLoader.CACHE_MODE_IGNORE)
	for one in _sorted_out(ear.heard):
		if one.text.ends_with(MARK) and not one in errors:                          # the project itself may call a warning an error
			one.text = one.text.trim_suffix(MARK)
			var lost := _lost(one)
			if lost.kind == "sure":
				errors.append({"file": one.file, "line": one.line, "text": lost.text})
			elif lost.kind == "" and data.warnings:
				warnings.append(one)
	OS.remove_logger(ear)
	return {"errors": errors, "warnings": warnings}


func _read(files: Array, mode: int) -> void:
	for file: String in files:
		ear.now = "res://" + file
		var got := ResourceLoader.load("res://" + file, "", mode if file.ends_with(".gd") else ResourceLoader.CACHE_MODE_IGNORE)
		if got is Shader:
			got.get_rid()                     # only now it is compiled


## What was heard, once each, with the file it is about.
func _sorted_out(heard: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one in heard:
		var text: String = one.text.trim_prefix("Parse Error: ")
		if one.file.begins_with("modules/gdscript/") or text == "Shader compilation failed.":
			continue                          # only says once more that the file could not be loaded
		var own: bool = one.file.begins_with("res://")
		var line := {"file": one.file if own else one.now, "line": one.line if own or one.type == Logger.ERROR_TYPE_SHADER else 0, "text": text}
		if not line in out:
			out.append(line)
	return out


## The two warnings about a name that a type does not have become errors, and with `all` every other one that the project wants to see.
func _strict(all: bool) -> void:
	seen_by_project = {}
	for name in UNSAFE:
		seen_by_project[name] = ProjectSettings.get_setting(WARN + name) == 1
	for about in ProjectSettings.get_property_list():
		if about.name.begins_with(WARN) and about.type == TYPE_INT and ((all and ProjectSettings.get_setting(about.name) == 1) or about.name.get_file() in UNSAFE):
			ProjectSettings.set_setting(about.name, 2)
	await process_frame                       # the parser learns of the change with the next frame


var seen_by_project := {}
var names := {}                               # every name that a script of the project declares


## `sprite.set_flip(true)` passes as "may be there in a subtype". When neither Godot nor any script has a subtype with that name, it is an error.
func _lost(one: Dictionary) -> Dictionary:
	var said := RegEx.create_from_string("^The (method|property) \"(.+?)(?:\\(\\))?\" is not present on the inferred type \"(.+?)\"").search(one.text)
	if said == null:
		return {"kind": ""}
	var maybe := {"kind": "" if seen_by_project["unsafe_%s_access" % said.get_string(1)] else "maybe"}
	var name := said.get_string(2)
	var type := said.get_string(3)
	if names.is_empty():
		_collect("res://")
	var code := FileAccess.get_file_as_string(one.file)
	var asked := "\"%s\"" % name in code                                          # has_method("name"), "name" in thing: the author knows
	if asked or _optional(code) or type in OPEN or names.has(name) or (names.has("_get") and said.get_string(1) == "property"):
		return maybe
	var native := ClassDB.class_exists(type)
	if native:
		for below in ClassDB.get_inheriters_from_class(type):
			if _has(below, name):
				return maybe
	var near := ""
	for other: String in _members(type) if native else names.keys():
		if other.similarity(name) > maxf(near.similarity(name), 0.5):
			near = other
	return {"kind": "sure", "text": "%s has no %s \"%s\", and nothing in the project adds one.%s" % [type, said.get_string(1), name, " Did you mean \"%s\"?" % near if near != "" else ""]}


## Speaks of a file that is not here: `if ResourceLoader.exists("res://kit/sprite/bake.gd")`. The name may be in that part.
func _optional(code: String) -> bool:
	return RegEx.create_from_string("\"(res://[^\"%{]+\\.(?:gd|tscn|tres))\"").search_all(code).any(func(m: RegExMatch) -> bool: return not ResourceLoader.exists(m.get_string(1)))


func _has(type: String, name: String) -> bool:
	return ClassDB.class_has_method(type, name, true) or ClassDB.class_has_signal(type, name) or ClassDB.class_has_integer_constant(type, name) or ClassDB.class_has_enum(type, name, true) or _properties(type).has(name)


var known := {}


func _properties(type: String) -> Dictionary:
	if not known.has(type):
		known[type] = {}
		for about in ClassDB.class_get_property_list(type, true):
			known[type][about.name] = true
	return known[type]


func _members(type: String) -> Array:
	var out := ClassDB.class_get_property_list(type) + ClassDB.class_get_method_list(type) + ClassDB.class_get_signal_list(type)
	return out.map(func(about: Dictionary) -> String: return about.name)


func _collect(folder: String) -> void:
	names[""] = true
	var shape := RegEx.create_from_string("(?m)(?:^|[^\\w.])(?:func|var|const|signal|enum|class|class_name)[ \\t]+(\\w+)")
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			for found in shape.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
				names[found.get_string(1)] = true
	for sub in DirAccess.get_directories_at(folder):
		if not sub.begins_with("."):
			_collect(folder.path_join(sub))

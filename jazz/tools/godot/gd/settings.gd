extends "job.gd"
## project.godot, read and prepared for lib/settings.mjs. It never writes: it gives back the text of a value, and Node puts it in its line.
## It reads the file as data (ConfigFile) in an empty project, so no code of the game runs and a broken game can be read too.
##   {do: "read", file, names}        what these settings are; a name that ends with / gives all below it that the file sets
##   {do: "text", file, values}       {name: value} turned into the text of the right type
##   {do: "input", file, action, keys, dead, add}      the text for an action of the input map
##   {do: "same", before, after, changed}              does the new file read well, and is all else as it was
##   {do: "info", file, version}      the facts for `project info`

const Names: GDScript = preload("names.gd")

var file := ConfigFile.new()


func work(data: Dictionary) -> Variant:
	if data.do == "same":
		return _same(data.before, data.after, data.changed)
	if file.load(data.file) != OK:
		return no("project.godot can not be read: a line in it is broken")
	match data.do:
		"read": return _read(data.names)
		"text": return _texts(data["values"], data.get("fresh", false))
		"input": return _input(data)
		"info": return _info()
		"presets": return _presets(data.presets)
	return no("unknown job")


## "display/window/size/viewport_width" is the key window/size/viewport_width in the section [display].
func _has(name: String) -> bool:
	return "/" in name and file.has_section_key(name.get_slice("/", 0), name.substr(name.find("/") + 1))


func _get_setting(name: String) -> Variant:
	if _has(name):
		return file.get_value(name.get_slice("/", 0), name.substr(name.find("/") + 1))
	return ProjectSettings.get_setting(name) if ProjectSettings.has_setting(name) else null


func _about(name: String) -> Dictionary:
	for about in ProjectSettings.get_property_list():
		if about.name == name:
			return about
	return _about(name.get_slice(".", 0)) if "." in name.get_file() else {}         # rendering_method.mobile: like the one without a tag


func _names_like(name: String) -> Array:
	var all := ProjectSettings.get_property_list().map(func(p: Dictionary) -> String: return p.name).filter(func(n: String) -> bool: return "/" in n and not n.begins_with("input/"))
	var word := name.get_file().to_lower()
	var hits := all.filter(func(n: String) -> bool: return word != "" and word in n.to_lower())
	if hits.is_empty():
		hits = all.duplicate()
		hits.sort_custom(func(a: String, b: String) -> bool: return a.similarity(name) > b.similarity(name))
	return hits.slice(0, 8)


func _shown(name: String) -> Dictionary:
	var about := _about(name)
	return {
		"name": name, "text": var_to_str(_get_setting(name)), "set": _has(name), "type": type_string(typeof(_get_setting(name))),
		"choices": about.hint_string if about.get("hint", 0) == PROPERTY_HINT_ENUM else "",
		"standard": var_to_str(ProjectSettings.get_setting(name)) if not about.is_empty() and ProjectSettings.has_setting(name) else "",
	}


func _read(names: Array) -> Variant:
	var out := []
	for name: String in names:
		if name.ends_with("/") or name == "":
			for section in file.get_sections():
				for key in file.get_section_keys(section):
					if section != "" and (section + "/" + key).begins_with(name) and section != "input":
						out.append(_shown(section + "/" + key))
		elif _has(name) or ProjectSettings.has_setting(name):
			out.append(_shown(name))
		else:
			return no("There is no setting \"%s\". Like it: %s" % [name, ", ".join(_names_like(name))])
	return out


func _texts(values: Dictionary, fresh: bool) -> Variant:
	var out := {}
	for name: String in values:
		var about := _about(name)
		if not "/" in name:
			return no("\"%s\" is no whole name of a setting, like display/window/size/viewport_width" % name)
		if about.is_empty() and not _has(name) and not fresh:
			return no("There is no setting \"%s\". Like it: %s. A new one of your own: fresh=true" % [name, ", ".join(_names_like(name))])
		var type: int = about.type if not about.is_empty() else (typeof(_get_setting(name)) if _has(name) else TYPE_NIL)
		var fit: Variant = _fit(name, values[name], type, about)
		if fit is Dictionary and fit.has(NO):
			return fit
		out[name] = var_to_str(fit)
	return out


## A value from JSON as the type that the setting has. Texts like "Vector2(0, 1)" and "#1b1c2e" are understood.
func _fit(name: String, value: Variant, type: int, about: Dictionary) -> Variant:
	var choices: PackedStringArray = about.get("hint_string", "").split(",") if about.get("hint", 0) == PROPERTY_HINT_ENUM else PackedStringArray()
	var bad := no("%s is of type %s; %s does not fit%s" % [name, type_string(type), JSON.stringify(value), ". Choices: " + ", ".join(choices) if not choices.is_empty() else ""])
	if type == TYPE_INT and value is String and not choices.is_empty():
		for i in choices.size():
			if choices[i].get_slice(":", 0).nocasecmp_to(value) == 0:
				return int(choices[i].get_slice(":", 1)) if ":" in choices[i] else i
	if type == TYPE_STRING and not choices.is_empty() and not value in choices:
		return bad
	if type == TYPE_NIL:
		return int(value) if value is float and value == floorf(value) else value
	if value is float:
		match type:
			TYPE_INT: return int(value) if value == floorf(value) else bad
			TYPE_FLOAT: return value
			TYPE_BOOL: return value != 0.0 if value in [0.0, 1.0] else bad
			TYPE_STRING: return String.num(value)
	if typeof(value) == type:
		return value
	if value is Array:
		match type:
			TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY: return type_convert(value, type)
			TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_COLOR:
				if value.size() in ([3, 4] if type == TYPE_COLOR else [2] if type in [TYPE_VECTOR2, TYPE_VECTOR2I] else [3]) and value.all(func(x: Variant) -> bool: return x is float):
					return str_to_var("%s(%s)" % [type_string(type), ", ".join(value.map(func(x: float) -> String: return str(x)))])
	if value is String:
		if type == TYPE_COLOR and Color.html_is_valid(value):
			return Color.html(value)
		if type in [TYPE_STRING_NAME, TYPE_NODE_PATH]:
			return type_convert(value, type)
		if not "Object(" in value and not "Resource(" in value:
			var read: Variant = str_to_var(value)
			if typeof(read) == type or (type == TYPE_FLOAT and read is int):
				return type_convert(read, type)
	return bad


func _action(name: String) -> Dictionary:
	var there: Variant = _get_setting("input/" + name)
	return there if there is Dictionary else {"deadzone": 0.2, "events": []}


func _input(data: Dictionary) -> Variant:
	var there := _action(data.action)
	var events: Array = there.get("events", []).duplicate() if data.add or data.take else []
	var names := events.map(func(e: Variant) -> String: return Names.name_of(e) if e is InputEvent else "")
	for said: String in data["keys"]:
		var event: InputEvent = Names.event(said)
		if event == null:
			return no("There is no key or button \"%s\".%s Like: space, a, left, ctrl+s, mouse_left, pad_a, pad_left_x-" % [said, Names.like(said)])
		var at := names.find(Names.name_of(event))
		if data.take:
			if at < 0:
				return no("%s has no \"%s\". It has: %s" % [data.action, said, ", ".join(names)])
			events.remove_at(at)
			names.remove_at(at)
		elif at < 0:
			events.append(event)
			names.append(Names.name_of(event))
	return {"text": var_to_str({"deadzone": data.dead if data.dead != null else there.get("deadzone", 0.2), "events": events}), "names": names}


func _inputs(all: bool) -> Array:
	var names: Array = Array(file.get_section_keys("input")) if file.has_section("input") else []
	if all:
		for about in ProjectSettings.get_property_list():
			if about.name.begins_with("input/") and not about.name.trim_prefix("input/") in names:
				names.append(about.name.trim_prefix("input/"))
	return names.map(func(name: String) -> Dictionary: return {
		"name": name, "dead": _action(name).get("deadzone", 0.2), "own": _has("input/" + name),
		"keys": _action(name).get("events", []).map(func(e: Variant) -> String: return Names.name_of(e) if e is InputEvent else "?"),
	})


func _same(before: String, after: String, changed: Array) -> Variant:
	var a := ConfigFile.new()
	var b := ConfigFile.new()
	if b.load(after) != OK:
		return no("the new project.godot could not be read")
	a.load(before)
	for pair: Array in [[a, b], [b, a]]:
		for section: String in pair[0].get_sections():
			for key: String in pair[0].get_section_keys(section):
				if not section + "/" + key in changed and var_to_str(pair[0].get_value(section, key)) != var_to_str(pair[1].get_value(section, key, null)):
					return no("the change would also touch %s/%s" % [section, key])
	return true


func _info() -> Dictionary:
	var out := {"loads": {}, "inputs": _inputs(false), "all_inputs": _inputs(true), "version": _version(), "templates": _templates()}
	for name: String in ["application/config/name", "application/config/version", "application/run/main_scene", "display/window/size/viewport_width", "display/window/size/viewport_height", "display/window/stretch/mode", "display/window/stretch/aspect", "rendering/renderer/rendering_method", "rendering/renderer/rendering_method.mobile", "physics/common/physics_ticks_per_second", "rendering/textures/canvas_textures/default_texture_filter"]:
		out[name] = _get_setting(name)
	for name in file.get_section_keys("autoload") if file.has_section("autoload") else PackedStringArray():
		out.loads[name] = file.get_value("autoload", name)
	return out


func _version() -> String:
	var v := Engine.get_version_info()
	return "%d.%d%s.%s" % [v.major, v.minor, ".%d" % v.patch if v.patch > 0 else "", v.status]


## The folder where Godot looks for export templates, and what lies there.
func _templates() -> Dictionary:
	var folder := OS.get_data_dir().path_join("godot" if OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"] else "Godot").path_join("export_templates").path_join(_version())
	return {"folder": folder, "files": Array(DirAccess.get_files_at(folder)) if DirAccess.dir_exists_absolute(folder) else []}


## Which templates of its own a preset names (custom_template) that are really there, such as the small one in tools/web.
func _own(all: ConfigFile, options: String, folder: String) -> Array:
	return ["debug", "release"].filter(func(kind: String) -> bool:
		var file: String = all.get_value(options, "custom_template/" + kind, "")
		return file != "" and FileAccess.file_exists(file if file.is_absolute_path() and not file.begins_with("res://") else folder.path_join(file.trim_prefix("res://"))))


func _presets(path: String) -> Variant:
	var all := ConfigFile.new()
	if all.load(path) != OK:
		return no("export_presets.cfg can not be read: a line in it is broken")
	var out := []
	for section in all.get_sections():
		if section.begins_with("preset.") and not section.ends_with(".options"):
			out.append({"name": all.get_value(section, "name", ""), "platform": all.get_value(section, "platform", ""), "path": all.get_value(section, "export_path", ""), "own": _own(all, section + ".options", path.get_base_dir())})
	return {"presets": out, "templates": _templates()}

@tool
extends RefCounted
## What the tools may ask of an open editor: look, open, reload, save. Changes of the scene are in changes.gd.
## work(order) gives {"ok": value} or {"no": "why not"}. It never closes a dialog and never throws away what the person has not saved.
@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us

const Changes := preload("changes.gd")

var _link: EditorPlugin
var _changes: Changes
var _seen: Dictionary[String, String] = {}     # open scene -> what its files looked like when the editor read them


func _init(link: EditorPlugin) -> void:
	_link = link
	_changes = Changes.new(link.get_undo_redo())


func work(order: Dictionary) -> Dictionary:
	match order.get("op"):
		"state": return {"ok": _state()}
		"selection": return {"ok": _selection()}
		"open_scene": return await _open(order.path, order.get("node", ""))
		"reload": return await _reload()
		"save": return await _save(order.path)
		"edit": return _front(order.path, func() -> Dictionary: return _changes.edit(order.steps))
		"undo": return _changes.undo()
		"shot": return await _shot()
	return {"no": "This editor knows no op \"%s\"; it runs an older or newer copy of the link. Restart it." % order.get("op")}


func _frame() -> void:
	await _link.get_tree().process_frame


func _root() -> Node:
	return EditorInterface.get_edited_scene_root()


func _path() -> String:
	return _root().scene_file_path if _root() else ""


## Runs `then` only when the person has exactly this scene in front; else we would change something nobody spoke of.
func _front(path: String, then: Callable) -> Dictionary:
	if _path() == path:
		return then.call()
	return {"no": "In front is %s, not %s. editor op=open_scene brings it to the front." % [_path() if _path() != "" else "no scene that has a file", path]}


func _state() -> Dictionary:
	var scripts := EditorInterface.get_script_editor()
	return {
		"godot": Engine.get_version_info().string, "scene": _path(), "root": str(_root().name) if _root() else "", "open": EditorInterface.get_open_scenes(),
		"unsaved": EditorInterface.get_unsaved_scenes(), "scripts": scripts.get_unsaved_files(), "script": scripts.get_current_script().resource_path if scripts.get_current_script() else "",
		"playing": EditorInterface.get_playing_scene(), "selected": EditorInterface.get_selection().get_selected_nodes().size(), "newer": _seen.keys().filter(func(p: String) -> bool: return _seen[p] != _print(p)),
	}


func _selection() -> Dictionary:
	var out := {"scene": _path(), "nodes": [], "files": EditorInterface.get_selected_paths(), "code": null}
	for node in EditorInterface.get_selection().get_selected_nodes():
		out.nodes.append(_about(node))
	var script := EditorInterface.get_script_editor().get_current_script()
	var page := EditorInterface.get_script_editor().get_current_editor()
	if script and page and page.get_base_editor() is CodeEdit:
		var text: CodeEdit = page.get_base_editor()
		out.code = {"file": script.resource_path, "line": text.get_caret_line() + 1, "text": text.get_selected_text().left(1500)}
	return out


func _about(node: Node) -> Dictionary:
	var values := {}
	for info in node.get_property_list():
		if not info.usage & PROPERTY_USAGE_STORAGE or info.name in ["script", "owner"] or info.name.begins_with("metadata/"):
			continue
		var value: Variant = node.get(info.name)
		var usual: Variant = ClassDB.class_get_property_default_value(node.get_class(), info.name)
		if typeof(value) == typeof(usual) and value == usual:
			continue
		if value != null and values.size() < 16:
			values[info.name] = value.resource_path if value is Resource and value.resource_path != "" else "a " + value.get_class() if value is Object else var_to_str(value).left(100)
	var script: Script = node.get_script()
	return {"path": str(_root().get_path_to(node)) if _root() else str(node.name), "name": str(node.name), "type": node.get_class(), "script": script.resource_path if script else "", "scene": node.scene_file_path if node != _root() else "", "values": values}


func _open(path: String, node: String) -> Dictionary:
	EditorInterface.open_scene_from_path(path)
	for i in 120:
		await _frame()
		if _path() == path:
			break
	if _path() != path:
		return {"no": "The editor did not open %s. Perhaps it shows a dialog that waits for the person; editor op=shot shows the window." % path}
	look()
	if node != "":
		_changes.wrong = ""
		var it := _changes.find(node)
		if it == null:
			return {"no": "%s is open, but %s" % [path, _changes.wrong]}
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(it)
		EditorInterface.edit_node(it)
	return {"ok": str(_root().name)}


## -- files that others have changed -----------------------------------------------------------------------------------------------

## A mark for a scene file with all scenes and resources it stands on: a changed coin counts for every room that has coins.
func _print(path: String) -> String:
	var all: Dictionary[String, bool] = {path: true}
	var out: PackedStringArray = []
	var open: Array[String] = [path]
	while open:
		var one: String = open.pop_back()
		out.append(FileAccess.get_md5(one))
		for need in ResourceLoader.get_dependencies(one):
			var file := need.get_slice("::", 2) if "::" in need else need
			if file.get_extension() in ["tscn", "tres"] and not all.has(file):
				all[file] = true
				open.append(file)
	return "".join(out)


## Now and then: which scenes are open, and what did their files look like then.
func look() -> void:
	var open := EditorInterface.get_open_scenes()
	for path: String in _seen.keys():
		if not path in open:
			_seen.erase(path)
	for path in open:
		if path != "" and not _seen.has(path):
			_seen[path] = _print(path)


func saw(path: String) -> void:
	_seen[path] = _print(path)


func _reload() -> Dictionary:
	var files := EditorInterface.get_resource_filesystem()
	var stale := _seen.keys().filter(func(p: String) -> bool: return _seen[p] != _print(p))
	files.scan()
	await _frame()
	while files.is_scanning() or files.is_importing():
		await _frame()
	await _frame()
	var out := {"scenes": [], "kept": [], "gone": [], "scripts": []}
	var done := {}
	for path: String in stale:
		if FileAccess.file_exists(path):
			_fresh(path, done)
	for path: String in stale:
		if not FileAccess.file_exists(path):
			out.gone.append(path)
		elif path in EditorInterface.get_unsaved_scenes():
			out.kept.append(path)
		else:
			EditorInterface.reload_scene_from_path(path)
			await _frame()
			saw(path)
			out.scenes.append(path)
	out.scripts = EditorInterface.get_script_editor().get_unsaved_files()
	if out.scripts.is_empty():
		EditorInterface.get_script_editor().reload_open_files()                 # only the ones whose file is newer
	return {"ok": out}


## The scenes and resources below it are read again, each once and the deepest first; else the editor takes them out of its memory.
## A scene that is read again has lost its list of nodes, and every open scene that has it in it needs that list; making it once fills it.
func _fresh(path: String, done: Dictionary) -> void:
	done[path] = true
	for need in ResourceLoader.get_dependencies(path):
		var file := need.get_slice("::", 2) if "::" in need else need
		if file.get_extension() in ["tscn", "tres"] and not done.has(file) and ResourceLoader.exists(file):
			_fresh(file, done)
			var it := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
			if it is PackedScene and it.can_instantiate():
				it.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE).free()


func _save(path: String) -> Dictionary:
	if _path() != path:
		return _front(path, Callable())
	if _seen.has(path) and FileAccess.file_exists(path) and _seen[path] != _print(path):
		return {"no": "%s was changed on disk after the editor read it. Saving would throw that away. editor op=undo takes back your steps, then op=reload." % path}
	var error := EditorInterface.save_scene()
	await _frame()
	if error != OK or path in EditorInterface.get_unsaved_scenes():
		return {"no": "The editor did not save %s: %s" % [path, error_string(error)]}
	return {"ok": path}


## The window as the person sees it. A dialog in a window of its own is not in it.
func _shot() -> Dictionary:
	var base := EditorInterface.get_base_control()
	await _frame()
	RenderingServer.force_draw(false)          # an editor in which nothing moves draws nothing by itself
	var image := base.get_window().get_texture().get_image()
	if image == null or image.is_empty():
		return {"no": "The editor gave no picture; perhaps its window is minimized."}
	if image.get_width() > 1600:
		image.resize(1600, image.get_height() * 1600 / image.get_width(), Image.INTERPOLATE_LANCZOS)
	return {"ok": Marshalls.raw_to_base64(image.save_png_to_buffer()), "size": [image.get_width(), image.get_height()]}

extends "job.gd"
## The manual that the installed Godot carries in itself, all classes with all texts, for lib/manual.mjs.
## `--doctool` gives the names but leaves the texts empty, so we take the copy that the editor makes for its help window:
## every start of the editor, also `--import` without a screen, writes it into the cache folder of the user when it is not there yet.


func work(_data: Dictionary) -> Variant:
	var v := Engine.get_version_info()
	var home := "godot" if OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"] else "Godot"
	var path := OS.get_cache_dir().path_join(home).path_join("editor_doc_cache-%d.%d.res" % [v.major, v.minor])
	var copy: Resource = ResourceLoader.load(path) if FileAccess.file_exists(path) else null
	if copy == null or not copy.has_meta("classes"):
		return no("Godot has not written its manual to %s. Without it the tool docs can not work; docs.godotengine.org has the same texts." % path)
	return {"version": v.string, "classes": copy.get_meta("classes")}

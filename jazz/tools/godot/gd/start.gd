extends SceneTree
## Starts every job (lib/godot.mjs, job()). A game may call an untyped line or an unsafe call an error; that rule is for its own code,
## and with it our jobs could not start there. So it is off, in memory only, while the job is read, and on again before the job works.

const RULES: String = "debug/gdscript/warnings/enable"


func _initialize() -> void:
	var path: String = OS.get_environment("STUDIO_JOB_FILE")
	var rules: Variant = ProjectSettings.get_setting(RULES, true)
	_rule(false)
	var job: GDScript = ResourceLoader.load(path) as GDScript
	_rule(rules)
	if job == null or not job.can_instantiate():
		quit(1)
		return
	var base: Script = job
	while base != null:
		if base.resource_path.get_file() == "inside.gd":
			for child: Node in root.get_children():        # now, before the autoloads of the game are ready
				child.free()
		base = base.get_base_script()
	set_script.call_deferred(job)                          # not at once: this function still belongs to the old one
	call_deferred(&"_initialize")


func _rule(on: Variant) -> void:
	ProjectSettings.set_setting(RULES, on)
	ProjectSettings.settings_changed.emit()                # else GDScript would hear of it only after this frame

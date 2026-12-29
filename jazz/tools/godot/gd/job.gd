extends SceneTree
## The base of every job that a tool gives to Godot (lib/godot.mjs, job()). A job is one file:
##   extends "job.gd"
##   func work(data: Dictionary) -> Variant:
##       if not data.has("name"): return no("which one?")      a refusal, said to the reader as it is
##       return {"size": 3}                                    anything JSON can hold
## `data` came as JSON, so its numbers are floats. work() may use await.

const NO: String = "__no__"
const NOW: String = "STUDIO: now the job"      # what Godot said before this line came from the start of the game: its autoloads. lib/godot.mjs looks for it


func _initialize() -> void:
	printerr(NOW)
	var desk := OS.get_environment("STUDIO_JOB")
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(desk.path_join("in.json")))
	@warning_ignore("redundant_await")
	var value: Variant = await work(data)
	var answer := {"no": value[NO]} if value is Dictionary and value.has(NO) else {"value": value}
	var out := FileAccess.open(desk.path_join("out.part"), FileAccess.WRITE)
	out.store_string(JSON.stringify(answer))
	out.close()
	DirAccess.rename_absolute(desk.path_join("out.part"), desk.path_join("out.json"))      # whole or not at all
	quit()


func work(_data: Dictionary) -> Variant:
	return null


func no(why: String) -> Dictionary:
	return {NO: why}

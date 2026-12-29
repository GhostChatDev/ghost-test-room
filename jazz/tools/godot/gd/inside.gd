@abstract
extends "job.gd"
## The base of a job that reads scenes and resources of the game (ctx.job(..., { inside: true })). It needs the classes, scripts and
## pictures of the project, but its code should not run: the autoloads go before they are ready (start.gd frees them, it is there
## first), and no object ever gets a script. What is left: _init() of the autoloads and static variables.
## `ears` hears every error; ears.take() gives the new ones.
## trial(text, "tscn") says what Godot has against a file before it is written.

const GtEars := preload("ears.gd")

var ears: Logger = GtEars.new()


func _initialize() -> void:
	OS.add_logger(ears)
	super()


## What Godot says when it loads this text as a file. The numbers of lines are left out: they move.
func trial(text: String, ending: String) -> PackedStringArray:
	var path := OS.get_environment("STUDIO_JOB").path_join("try." + ending)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	ears.take()
	var got := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var out: PackedStringArray = []
	for one: String in ears.take():
		out.append(RegEx.create_from_string("[^ ]*try\\.%s(:\\d+)?" % ending).sub(one, "the file", true))
	if got is PackedScene and got.get_state().get_node_count() != text.count("\n[node "):
		out.append("not every node came back")
	return out if got else out + PackedStringArray(["it can not be read"])

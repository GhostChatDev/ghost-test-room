extends Logger
## Hears every error while a job works, so that a job can say "Godot did not take it" and why.
##   ears.take()              the new ones
##   ears.against(path)       why a script does not work

var _heard: PackedStringArray = []
var _one_at_a_time := Mutex.new()


func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
	if kind == ERROR_TYPE_WARNING:
		return
	var text := rationale if rationale != "" else code
	_one_at_a_time.lock()
	_heard.append("%s%s" % ["%s:%d  " % [file, line] if file.begins_with("res://") else "", text])
	_one_at_a_time.unlock()


func take() -> PackedStringArray:
	_one_at_a_time.lock()
	var out := _heard.duplicate()
	_heard.clear()
	_one_at_a_time.unlock()
	return out


## A script that an autoload needs was read before anyone heard, and Godot says a mistake only once. So it is read once more.
func against(path: String) -> PackedStringArray:
	take()
	ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	return take()

@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends Logger
## Hears every error, warning and print of the game, also those of other threads. An error is kept once, with the number of times.

const MOST: int = 200                          # different errors, as many warnings, and lines printed
const HERE: Array[String] = ["bridge", "job.gd"]          # our own files, left out of the way that led to an error

var step: int = 0                              # set by bridge.gd before each step
var yours: int = 0                             # errors in code that came with an order (bridge_code.gd)
var code_from: int = 0                         # its first line in the script around it
var catching: bool = false                     # errors go to `caught`: they belong to the code of an order, not to the game
var caught: Array[Dictionary] = []

var _lock := Mutex.new()
var _errors: Dictionary = {}                   # key -> {kind, file, line, text, back, times, step}, since the last take()
var _kinds: Dictionary[String, int] = {"error": 0, "warning": 0}      # how many different ones of each kind are in _errors
var _others: Dictionary = {}                   # key -> true: came when _errors was full
var _told: Dictionary = {}                     # key -> true: was said once in an answer
var _news: Array[Dictionary] = []
var _again: int = 0
var _prints: PackedStringArray = []
var _printed: int = 0                          # lines since the last take()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, backs: Array[ScriptBacktrace]) -> void:
	var one := {"kind": "warning" if type == ERROR_TYPE_WARNING else "error", "file": file, "line": line, "text": rationale if rationale != "" else code, "back": _way(backs), "times": 1, "step": step}
	if one.back.size() > 0 and not file.begins_with("res://"):       # push_error() and the engine name their own C++ file
		var place: String = one.back[0].get_slice(" in ", 0)
		if one.text.is_empty():
			one.text = function
		one.file = place.left(place.rfind(":"))
		one.line = int(place.substr(place.rfind(":") + 1))
	if one.file.begins_with("gdscript://") and not catching:
		one.file = "your code"
		one.line -= code_from
	if one.file == "your code" and one.text.begins_with("Trying to get a return value of a method that returns"):
		return                                 # it was called all the same; that it gives nothing is no mistake
	if one.file == "your code" and not catching:
		yours += 1
	_lock.lock()
	if catching:
		caught.append(one)
	else:
		_keep(one)
	_lock.unlock()


func _log_message(message: String, _error: bool) -> void:
	_lock.lock()
	var lines := message.strip_edges(false, true).split("\n")
	_printed += lines.size()
	_prints.append_array(lines)
	if _prints.size() > MOST:
		_prints = _prints.slice(-MOST)
	_lock.unlock()


func _keep(one: Dictionary) -> void:
	var key := "%s:%d %s" % [one.file, one.line, one.text]
	if _errors.has(key):
		_errors[key].times += 1
	elif _kinds[one.kind] < MOST:
		_errors[key] = one
		_kinds[one.kind] += 1
	else:
		_others[key] = true
	if _told.has(key):
		_again += 1
	else:
		_told[key] = true
		_news.append(one)


func _way(backs: Array[ScriptBacktrace]) -> PackedStringArray:
	var out: PackedStringArray = []
	for back in backs:
		for i in back.get_frame_count():
			var file := back.get_frame_file(i)
			if file.begins_with("gdscript://"):
				out.append("your code:%d" % (back.get_frame_line(i) - code_from))
			elif not HERE.any(func(name: String) -> bool: return file.get_file().begins_with(name)):
				out.append("%s:%d in %s" % [file, back.get_frame_line(i), back.get_frame_function(i)])
	return out


## What no answer has said yet: {errors, again: how often old ones came back}. For the end of every answer.
func news() -> Dictionary:
	_lock.lock()
	var out := {"errors": _news.duplicate(), "again": _again}
	_news.clear()
	_again = 0
	_lock.unlock()
	return out


## Everything since the last take(), for the op `errors`.
func take() -> Dictionary:
	_lock.lock()
	var out := {"errors": _errors.values(), "others": _others.size(), "prints": _prints, "printed": _printed}
	_errors = {}
	_kinds = {"error": 0, "warning": 0}
	_others = {}
	_prints = []
	_printed = 0
	_news.clear()
	_again = 0
	_lock.unlock()
	return out


func last_prints(n: int) -> PackedStringArray:
	_lock.lock()
	var out := _prints.slice(-n)
	_lock.unlock()
	return out


func catch_errors(on: bool) -> void:
	_lock.lock()
	catching = on
	if on:
		caught = []
	_lock.unlock()

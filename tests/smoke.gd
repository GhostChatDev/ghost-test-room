# tests/smoke.gd: loads the main scene, runs it for a fixed number of frames and prints ONE result line:
#   SMOKE: PASS (300 frames, 0 errors, res://main.tscn)    or    SMOKE: FAIL (why)    exit code 0 or 1
# Run after an import: godot --headless --path . --fixed-fps 60 -s res://tests/smoke.gd
# Every error Godot reports while the scene loads and runs counts (a script error, push_error, a missing file); warnings do not.
# It never opens a window and never waits for input. Needs Godot 4.5 or newer.
extends SceneTree

const FRAMES := 300
const MAX_MSEC := 45000


class Catcher extends Logger:
	const MAX_SHOWN := 5
	var lock := Mutex.new()
	var count := 0
	var shown: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		var what := rationale if rationale != "" else code
		lock.lock()
		count += 1
		if shown.size() < MAX_SHOWN:
			shown.append("%s:%d %s" % [file.get_file(), line, what.left(160)])
		lock.unlock()


var _catcher := Catcher.new()
var _frames := 0
var _start := 0
var _scene := ""
var _done := false


func _initialize() -> void:
	_start = Time.get_ticks_msec()
	OS.add_logger(_catcher)
	_scene = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if _scene == "":
		_finish(false, "no main scene: set application/run/main_scene in project.godot")
		return
	var method := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	if method != "gl_compatibility":
		_finish(false, 'the renderer is %s: set rendering/renderer/rendering_method="gl_compatibility" in project.godot (the Web export needs it)' % method)
		return
	var packed := load(_scene) as PackedScene
	if packed == null:
		_finish(false, "the main scene did not load: " + _scene)
		return
	var err := change_scene_to_packed(packed)
	if err != OK:
		_finish(false, "the main scene did not start (error %d): %s" % [err, _scene])


func _process(_delta: float) -> bool:
	if _done:
		return true
	_frames += 1
	if _frames >= FRAMES:
		_finish(true, "")
	elif Time.get_ticks_msec() - _start > MAX_MSEC:
		_finish(false, "only %d of %d frames in %d ms" % [_frames, FRAMES, MAX_MSEC])
	return _done


func _finish(passed: bool, why: String) -> void:
	if _done:
		return
	_done = true
	OS.remove_logger(_catcher)
	_catcher.lock.lock()
	var errors := _catcher.count
	var shown := _catcher.shown.duplicate()
	_catcher.lock.unlock()
	var ok := passed and errors == 0
	var text := why
	if text == "":
		text = "%d frames, %d errors, %s" % [_frames, errors, _scene] if ok else "%d errors while it ran" % errors
	for s in shown:
		print("  ERROR " + str(s))
	print("SMOKE: %s (%s)" % ["PASS" if ok else "FAIL", text])
	quit(0 if ok else 1)

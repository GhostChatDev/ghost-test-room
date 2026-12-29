@tool
extends "steps.gd"
## Steps on the open scene, all of them or none, as one action of the editor: one Ctrl+Z of the person takes them back.
##   edit([{"do": "set", "node": "Hero", "set": {"speed": 90}}, ...])      {"ok": {said, notes}} or {"no": "Step 2 (set): ..."}
##   undo()                                                               takes back the last edit, if nothing came after it
## A step is done at once and written down with its way back, so that the next step sees it.
@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us

var _undo: EditorUndoRedoManager
var _done: Array[Dictionary] = []              # our edits, the last one at the end: {root, acts, name, before, after}


func _init(undo: EditorUndoRedoManager) -> void:
	_undo = undo


func _version(root: Node) -> int:
	return _undo.get_history_undo_redo(_undo.get_object_history_id(root)).get_version()


func edit(steps: Array) -> Dictionary:
	wrong = ""
	_acts = []
	_notes = []
	var root := _root()
	var said: PackedStringArray = []
	for i in steps.size():
		var step: Variant = steps[i]
		var one := _step(step) if step is Dictionary else _no("a step is like {\"do\": \"set\", \"node\": \"Hero\", \"set\": {\"visible\": false}}")
		if wrong != "":
			_take_back()
			return {"no": "Step %d%s: %s\nNothing was changed." % [i + 1, " (%s)" % step.get("do", "?") if step is Dictionary else "", wrong]}
		said.append(one)
	if _acts.is_empty():
		return {"no": "There was nothing to do."}
	_commit(root, _acts, "AI: " + (said[0] if said.size() == 1 else "%s and %d more" % [said[0], said.size() - 1]), false)
	return {"ok": {"said": said, "notes": _notes}}


func _take_back() -> void:
	for i in range(_acts.size() - 1, -1, -1):
		_run(_acts[i].object, _acts[i].back)
	for act in _acts:
		if act.born:
			act.born.free()
	_acts = []


func _commit(root: Node, acts: Array[Act], name: String, run: bool) -> void:
	var before := _version(root)
	_undo.create_action(name.left(80), UndoRedo.MERGE_DISABLE, root, true)     # true: back in the opposite order
	_undo.force_fixed_history()
	for act in acts:
		if act.go:
			_undo.callv("add_do_method", [act.object] + act.go)
		if act.back:
			_undo.callv("add_undo_method", [act.object] + act.back)
		if act.born:
			_undo.add_do_reference(act.born)
		if act.gone:
			_undo.add_undo_reference(act.gone)
	_undo.commit_action(run)
	_done.append({"root": root, "acts": acts, "name": name, "before": before, "after": _version(root)})


## The way back is an action too, so the editor's own list stays whole, and the person can take even this back.
func undo() -> Dictionary:
	_done = _done.filter(func(d: Dictionary) -> bool: return is_instance_valid(d.root))
	var root := _root()
	var mine := _done.filter(func(d: Dictionary) -> bool: return d.root == root)
	if root == null or mine.is_empty():
		return {"no": "There is no edit of yours to take back in this scene."}
	var last: Dictionary = mine.back()
	if last.after != _version(root):
		return {"no": "Something was changed after your edit \"%s\", or it is taken back already. Ctrl+Z in the editor goes back step by step." % last.name}
	var back: Array[Act] = []
	for i in range(last.acts.size() - 1, -1, -1):
		var act := Act.new()
		act.object = last.acts[i].object
		act.go = last.acts[i].back
		act.back = last.acts[i].go
		act.born = last.acts[i].gone
		act.gone = last.acts[i].born
		back.append(act)
	_commit(root, back, "AI: undo " + last.name.trim_prefix("AI: "), true)
	_done.pop_back()
	_done.erase(last)
	if mine.size() > 1 and mine[-2].after == last.before:
		mine[-2].after = _version(root)        # now the scene stands as it did after the edit before
	return {"ok": last.name}

@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## Buttons, fields and words on the screen: which there are, and the click on one by its word.

var _find: RefCounted
var _eye: RefCounted
var _hand: RefCounted


func _init(find: RefCounted, eye: RefCounted, hand: RefCounted) -> void:
	_find = find
	_eye = eye
	_hand = hand


## Everything with a word, and everything that can be pressed or filled in, as it stands in the tree.
func _seen() -> Array[Control]:
	var out: Array[Control] = []
	var view := Rect2(Vector2.ZERO, _eye.size())
	for node: Node in _find.all():
		var c := node as Control
		if c != null and c.is_visible_in_tree() and (_word(c) != "" or _hands(c)) and c.modulate.a > 0.01:
			var at: Vector2 = _eye.place(c)
			if not is_nan(at.x) and view.has_point(at):
				out.append(c)
	return out


func _title(c: Control) -> String:
	return (_word(c) if _word(c) != "" else str(c.name)).left(200).replace("\n", " / ")


func _hands(c: Control) -> bool:
	return c is BaseButton or c is LineEdit or c is TextEdit or c is Range and not c is ProgressBar


func _word(c: Control) -> String:
	for name: String in ["text", "placeholder_text", "tooltip_text"]:
		if name in c and str(c.get(name)).strip_edges() != "":
			return str(c.get(name)).strip_edges()
	return ""


## What lies over the middle of it and would take the click, or null. Only for choosing and for telling; the real click asks Godot itself.
func _over(c: Control, all: Array) -> Control:
	var here := c.get_global_transform_with_canvas() * (c.size * 0.5)
	var top := _layer(c)
	var out: Control = null
	for o: Control in all:
		if o != c and o.get_viewport() == c.get_viewport() and not c.is_ancestor_of(o) and (_layer(o) > top or _layer(o) == top and o.is_greater_than(c)):
			if Rect2(Vector2.ZERO, o.size).has_point(o.get_global_transform_with_canvas().affine_inverse() * here):
				out = o
	return out


func _layer(c: Control) -> int:
	var layer := c.get_canvas_layer_node()
	return layer.layer if layer != null else 0


func _walls() -> Array:
	return _find.all().filter(func(n: Node) -> bool: return n is Control and n.is_visible_in_tree() and n.mouse_filter == Control.MOUSE_FILTER_STOP)


func ui(_order: Dictionary) -> Dictionary:
	var out: PackedStringArray = []
	var walls := _walls()
	for c in _seen():
		var at: Vector2 = _eye.place(c)
		var more: PackedStringArray = []
		if c is BaseButton and (c as BaseButton).disabled:
			more.append("disabled")
		if c is BaseButton and (c as BaseButton).button_pressed:
			more.append("pressed")
		if c is Range:
			more.append("%s of %s" % [(c as Range).value, (c as Range).max_value])
		if _hands(c) and _over(c, walls) != null:
			more.append("covered")
		if c.has_focus():
			more.append("has the focus")
		out.append("%s \"%s\" at %d %d%s" % [c.get_class(), _title(c), at.x, at.y, "  (%s)" % ", ".join(more) if not more.is_empty() else ""])
	return {"text": "\n".join(out) if not out.is_empty() else "No buttons, fields or labels (Control nodes) are in the picture. A menu that is drawn by code can only be seen: op=shot."}


## Finds the button, puts the mouse on it and looks whether it is really there to be pressed. The place, or {no}.
func aim(word: String) -> Dictionary:
	var name := word.get_slice("#", 0) if word.get_slice("#", 1).is_valid_int() else word
	var number := int(word.get_slice("#", 1)) if name != word else 1
	var hit: Array = [[], [], []]
	for c in _seen():
		var text := _word(c).to_lower()
		var fits := 0 if text == name.to_lower() else 1 if str(c.name).to_lower() == name.to_lower() else 2 if name.to_lower() in text else -1
		if fits >= 0:
			hit[fits].append(c)
	var some: Array = []
	for kind: Array in hit:
		kind.sort_custom(func(a: Control, b: Control) -> bool: return _hands(a) and not _hands(b))
		some = kind if some.is_empty() else some
	if some.size() < number:
		return {"no": "There is no \"%s\" in the picture. There is:\n%s" % [word, ui({}).text]}
	var walls := _walls()
	var free := some.filter(func(one: Control) -> bool: return _over(one, walls) == null)
	var c: Control = free[0] if number == 1 and name == word and not free.is_empty() else some[number - 1]
	if c is BaseButton and (c as BaseButton).disabled:
		return {"no": "\"%s\" is disabled." % word}
	var at: Vector2 = _eye.place(c)
	_hand.put_mouse(at)
	var over := c.get_viewport().gui_get_hovered_control()
	if over != null and over != c and not c.is_ancestor_of(over) and not (over.is_ancestor_of(c) and c.mouse_filter != Control.MOUSE_FILTER_STOP):
		return {"no": "\"%s\" is covered by %s: a click there would hit that." % [word, _find.said(over)]}
	return {"at": at, "text": "Clicked %s \"%s\" at %d %d." % [c.get_class(), _title(c), at.x, at.y]}

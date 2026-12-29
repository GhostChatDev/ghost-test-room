@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## Makes a piece of GDScript that came as text runnable. In it:
##   scene  root  tree      the running scene, the root window, the SceneTree; autoloads and classes of the game by their names
##   $hero  $"Room/Hero"    a node, found as everywhere here (bridge_find.gd); node("foe#2") is the same
## One line gives its value; of several lines the last one, or `return`.

const HEAD: String = "@warning_ignore_start(\"untyped_declaration\", \"unsafe_method_access\", \"unsafe_property_access\", \"unsafe_call_argument\", \"unsafe_cast\", \"inferred_declaration\", \"return_value_discarded\", \"unused_variable\", \"standalone_expression\", \"shadowed_global_identifier\", \"integer_division\", \"narrowing_conversion\")
extends RefCounted
var _find
var tree:
	get: return _find._tree
var root:
	get: return _find._tree.root
var scene:
	get: return _find._tree.current_scene
func node(words):
	var got = _find.one(words)
	if got == null: push_error(_find.why)
	return got
func run():
"
const NO_VALUE: PackedStringArray = ["return", "pass", "var ", "const ", "if ", "elif ", "else", "for ", "while ", "match ", "break", "continue", "assert"]

var why: String = ""

var _find: RefCounted
var _ear: Logger
var _lines: int = HEAD.count("\n")


func _init(find: RefCounted, ear: Logger) -> void:
	_find = find
	_ear = ear
	_ear.code_from = _lines


## Something with run(), or null and `why`. A bare hero, where nothing is called so, is taken as $hero.
func make(code: String) -> Object:
	var made := _make(code)
	var bare := RegEx.create_from_string("Identifier \"(\\w+)\" not declared")
	for i in 8:
		var name := bare.search(why)
		if made != null or name == null or _find.many(name.get_string(1)).is_empty():
			break
		code = RegEx.create_from_string("(?<![\\w.$\"'/])%s\\b(?![\"'])" % name.get_string(1)).sub(code, "$" + "$" + name.get_string(1), true)
		made = _make(code)
	return made


func _make(code: String) -> Object:
	var lines := _tabs(_nodes(code))
	if lines.is_empty():
		why = "There is no code."
		return null
	var last := lines[-1]
	var plain := last.strip_edges(false, true) == last.strip_edges() and not Array(NO_VALUE).any(func(w: String) -> bool: return last.begins_with(w))
	if plain:
		var with := lines.slice(0, -1)
		with.append("return (" + last + ")")
		var made := _compile(with)
		if made != null:
			return made
	var first := why
	var bare := _compile(lines)
	if bare == null and plain:
		why = first                              # the value was wanted: its error says more
	return bare


func _compile(lines: PackedStringArray) -> Object:
	why = ""
	var script := GDScript.new()
	script.source_code = HEAD + "\n".join(Array(lines).map(func(l: String) -> String: return "\t" + l)) + "\n"
	_ear.catch_errors(true)
	var code := script.reload()
	_ear.catch_errors(false)
	if code != OK:
		var said: Array = _ear.caught.filter(func(e: Dictionary) -> bool: return e.kind == "error" and e.line > _lines).map(func(e: Dictionary) -> String: return "line %d: %s" % [e.line - _lines, e.text.trim_prefix("Parse Error: ")])
		why = "This is no right GDScript. %s" % "\n".join(said if not said.is_empty() else [error_string(code)])
		return null
	var made: Object = script.new()
	made.set("_find", _find)
	return made


## $hero becomes node("hero"), outside of quotes.
func _nodes(code: String) -> String:
	var parts := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"|'(?:[^'\\\\]|\\\\.)*'|#[^\\n]*|\\$\"([^\"]+)\"|\\$([%A-Za-z_/@][\\w%/@]*(?:#\\d+)?)")
	var out := ""
	var at := 0
	for m in parts.search_all(code):
		var name := m.get_string(1) + m.get_string(2)
		out += code.substr(at, m.get_start() - at) + ("node(\"%s\")" % name if name != "" else m.get_string())
		at = m.get_end()
	return out + code.substr(at)


## Lines with tabs in front, whatever stood there.
func _tabs(code: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var unit := 0
	for line in code.dedent().split("\n"):
		if line.strip_edges() == "":
			continue
		var spaces := line.length() - line.lstrip(" ").length()
		if spaces > 0:
			unit = spaces if unit == 0 else unit
			line = "\t".repeat(roundi(float(spaces) / unit)) + line.lstrip(" ")
		out.append(line.rstrip(" \t\r"))
	return out

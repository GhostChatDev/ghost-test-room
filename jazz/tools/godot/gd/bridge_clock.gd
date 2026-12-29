@warning_ignore_start("inferred_declaration", "untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument", "unsafe_cast", "return_value_discarded", "integer_division", "narrowing_conversion", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "static_called_on_instance", "unused_parameter")          # a strict project must not stop us
extends RefCounted
## Time: which steps are drawn, and how long they take.
## Drawing one step without a graphics card costs as much as forty steps of rules, so a walk is only drawn when it matters: some nodes
## learn from the drawing (is it on the screen?), particles of the graphics card live by it, and code may wait for a drawn picture.
## Everything else looks the same when the picture is drawn at the end, when somebody asks for it.

const LAST: int = 90                            # steps before the end of a walk that are drawn when there are such particles

var _tree: SceneTree
var _all: bool = true
var _asks: bool = false                         # there are nodes that ask whether they are seen
var _dust: bool = false                         # there are particles of the graphics card
var _times: Array[Vector3] = []                 # ms of each step: rules, _process, picture (of the step before)
var _marks: Array[int] = [0, 0, 0, 0]
var _on: bool = false


func _init(tree: SceneTree) -> void:
	_tree = tree


func watch(all: bool) -> void:
	_all = all or DisplayServer.get_name() == "headless"          # there it costs nothing
	if not _all:
		_tree.node_added.connect(_look_at)


func _look_at(node: Node) -> void:
	_asks = _asks or node is VisibleOnScreenNotifier2D or node is VisibleOnScreenNotifier3D
	_dust = _dust or node is GPUParticles2D or node is GPUParticles3D


## Right before a step; `left`: how many are still to come, 0 when nobody knows.
func before(left: int) -> void:
	if not _all:
		var wanted := RenderingServer.frame_post_draw.has_connections() or RenderingServer.frame_pre_draw.has_connections()
		RenderingServer.render_loop_enabled = _on or _asks or wanted or (_dust and left <= LAST)
	_marks[3] = Time.get_ticks_usec()


## The three places in a step that the bridge sees: it begins, its rules are over, its _process is over.
func mark(which: int) -> void:
	_marks[which] = Time.get_ticks_usec()
	if _on and which == 2:
		_times.append(Vector3(_marks[1] - _marks[0], _marks[2] - _marks[1], _marks[0] - _marks[3]) / 1000.0)


func start() -> void:
	_times.clear()
	_on = true


func facts() -> Dictionary:
	_on = false
	var out := {}
	for part in 3:
		var some := _times.map(func(t: Vector3) -> float: return t[part])
		some.sort()
		out[["rules", "process", "picture"][part]] = [some.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxi(some.size(), 1), some[int(some.size() * 0.95)], some[-1]]
	for name: String in ["OBJECT_NODE_COUNT", "OBJECT_ORPHAN_NODE_COUNT", "OBJECT_COUNT", "MEMORY_STATIC", "RENDER_TOTAL_DRAW_CALLS_IN_FRAME", "RENDER_TOTAL_PRIMITIVES_IN_FRAME", "RENDER_VIDEO_MEM_USED", "PHYSICS_2D_ACTIVE_OBJECTS", "PHYSICS_3D_ACTIVE_OBJECTS"]:
		out[name] = Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", name) as Performance.Monitor)
	out.device = RenderingServer.get_video_adapter_name()
	return out

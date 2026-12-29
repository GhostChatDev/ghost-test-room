class_name StgRoom
extends Node2D
## A lit room. Put it once into the world of the picture; it follows the camera by itself, and actors with z_index 0 stand in it:
##   var room := StgRoom.open("res://art/hall")          baked by kit/stage/tools/stage.gd; StgRoom.make(place) paints it now, for trying
##   view.world.add_child(room)
##   room.light.swing = 0.7; room.light.power = 1.0      the light and all its shafts and shadows; room.light.push(0.6) lets it swing by itself
##   room.light_on(hero)                                 the same light on an actor: shafts run over him, his edge shines on the side of the light
##   room.answer(place, 1.0)                             a blow or a landing: light runs over the stones, dust flies, chains swing, water rings
##   FxFeel.of(hero).lit.connect(room.answer)            every great blow by itself
##   room.level = true                                   a camera that rises over a lake: near and far rise together
## `back` lies behind the actors, `front` before them; both are Node2D and may hold things of your own. How a place is written: StgBake.
## A camera of your own: call at_camera(rect) in every step. Colours come from the ramps of the place only; whole pixels only.

const BACK: int = -100
const FRONT: int = 60
const WET: int = 35                    # water before the actors: after them, before the sparks (as FxWet)
const PULSE: int = 16                  # steps an answer runs over the stones
const LAYER: Shader = preload("stg_layer.gdshader")
const WATER: Shader = preload("stg_water.gdshader")
const ACTOR: Shader = preload("stg_actor.gdshader")

var light: StgLight
var back := Node2D.new()
var front := Node2D.new()
var data: Dictionary
var ramps: Array[PackedColorArray] = []
var layers: Array[Dictionary] = []     # as in the data, painted ones with "texture", "node", "shift"
var problems: Array[String] = []
var view := Rect2i(0, 0, 480, 270)     # what is seen of the world
var colours: ImageTexture
var level: bool = false                # near and far go up and down as one: every shore stays on the water it stands in
var _by_hand: bool = false
var _pulse := Vector4.ZERO
var _pulse_age: int = PULSE
var _drops: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _worn: Array[Dictionary] = []      # {who, m}: actors in the light


## The path has no ending: art/hall means art/hall.json and art/hall_<layer>.png.
static func open(path: String) -> StgRoom:
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".json")) if FileAccess.file_exists(path + ".json") else null
	var room := StgRoom.new()
	if not json is Dictionary or not json.has("layers"):
		room.problems.append("%s.json is missing or no place; bake it with kit/stage/tools/stage.gd" % path)
		push_error("StgRoom: " + room.problems[0])
		json = {"picture": [480, 270], "size": [480, 270], "ramps": {"none": ["#000000"]}, "light": {}, "layers": []}
	room._build(json, func(name_: String) -> Texture2D:
		var file := "%s_%s.png" % [path, name_]
		if ResourceLoader.exists(file):
			return load(file)
		room.problems.append("%s is missing, or not imported yet" % file)
		push_error("StgRoom: " + room.problems[-1])
		return null)
	return room


## Paints a place now: some seconds. For trying and for tests; a game opens the baked one.
static func make(place: Dictionary) -> StgRoom:
	var made := StgBake.bake(place)
	var room := StgRoom.new()
	room.problems.assign(made.problems)
	for p: String in made.problems:
		push_warning("StgRoom: " + p)
	room._build(made.json, func(name_: String) -> Texture2D: return ImageTexture.create_from_image(made.images[name_]))
	return room


func _init() -> void:
	name = "Room"
	process_physics_priority = 200     # after the camera
	back.name = "Back"
	back.z_index = BACK
	front.name = "Front"
	front.z_index = FRONT
	add_child(back)
	add_child(front)


func _build(json: Dictionary, texture_of: Callable) -> void:
	data = json
	view.size = Vector2i(json.picture[0], json.picture[1])
	light = StgLight.new(json.light)
	var im := Image.create_empty(16, json.ramps.size(), false, Image.FORMAT_RGB8)
	for r: Array in json.ramps.values():
		var row := PackedColorArray()
		for c: String in r:
			row.append(Color(c))
		for x in 16:
			im.set_pixel(x, ramps.size(), row[mini(x, row.size() - 1)])
		ramps.append(row)
	colours = ImageTexture.create_from_image(im)
	var into := back
	for l: Dictionary in json.layers:
		var layer := {"name": "", "depth": 1.0, "top": 8, "low": -2, "pool": [], "drift": 0.0}.merged(l, true)
		var takes: Array = l.get("takes", ["glow", "ray"])
		layer.takes = {"glow": "glow" in takes and not l.has("light"), "ray": "ray" in takes and not l.has("light")}
		layer.shift = Vector2i.ZERO
		layer.front = into == front
		layers.append(layer)
		if l.has("actors"):
			into = front
			_fresh_mirror()
		elif l.has("water"):
			layer.node = _water(layer)
		elif l.has("hang"):
			layer.node = StgHang.make(self, layer)
		elif l.has("dust"):
			layer.node = StgDust.make(self, layer)
		else:
			layer.texture = texture_of.call(layer.name)
			if layer.texture != null:
				layer.node = _picture(layer)
		if layer.has("node"):
			layer.node.name = layer.name
			into.add_child(layer.node)
			if l.has("water") and into == front:
				layer.node.z_as_relative = false
				layer.node.z_index = WET
	at_camera(Rect2(view))
	_by_hand = false


## Water behind the actors reads the finished picture; who reads it again before them (FxWet, water in front) needs a fresh copy.
func _fresh_mirror() -> void:
	if layers.any(func(l: Dictionary) -> bool: return l.has("water")):
		var again := BackBufferCopy.new()
		again.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		again.z_as_relative = false
		again.z_index = WET - 1
		add_child(again)


func _quad(shader: Shader, size: Vector2) -> Polygon2D:
	var q := Polygon2D.new()
	q.polygon = [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("ramps", colours)
	light.tell_once(m)
	q.material = m
	return q


func _picture(l: Dictionary) -> Polygon2D:
	var q := _quad(LAYER, view.size)
	var m: ShaderMaterial = q.material
	m.set_shader_parameter("art", l.texture)
	m.set_shader_parameter("size", l.texture.get_size())
	m.set_shader_parameter("top", int(l.top))
	m.set_shader_parameter("low", int(l.low))
	m.set_shader_parameter("warm", float(l.get("warm", light.data.rings[1])))
	m.set_shader_parameter("wraps", l.drift != 0.0)
	m.set_shader_parameter("takes_glow", l.takes.glow)
	m.set_shader_parameter("takes_ray", l.takes.ray)
	if not l.pool.is_empty():
		m.set_shader_parameter("pool", Vector4(l.pool[0], l.pool[1], l.pool[2], l.pool[3]))
		m.set_shader_parameter("pool_more", Vector4(l.pool[4], l.pool[5], l.pool[6], l.pool[7]))
	if l.has("light"):
		m.set_shader_parameter("zoom", float(StgBake.ZOOM))
		m.set_shader_parameter("middle", -Vector2(l.light[0], l.light[1]) * StgBake.ZOOM)
	return q


func _water(l: Dictionary) -> Polygon2D:
	var q := _quad(WATER, Vector2(view.size.x, l.water[1]))
	var m: ShaderMaterial = q.material
	m.set_shader_parameter("line", float(l.water[0]))
	m.set_shader_parameter("deep", float(l.water[1]))
	m.set_shader_parameter("squeeze", l.get("squeeze", 2.8))
	m.set_shader_parameter("stroke", float(l.get("stroke", 6)))
	m.set_shader_parameter("darker", int(l.get("darker", 1)))
	m.set_shader_parameter("hold", l.get("hold", 1.0))
	m.set_shader_parameter("glitter", data.ramps.keys().find(l.glitter) if l.has("glitter") else -1)
	return q


func _physics_process(_delta: float) -> void:
	if ActStep.running():
		light.step()
	if not _by_hand:
		var cam := get_viewport().get_camera_2d()
		if cam != null:
			_stand(Rect2(cam.get_screen_center_position() - Vector2(view.size) * 0.5, view.size))
	_answer_step()
	_tell()
	for l in layers:
		if l.has("hang") or l.has("dust"):
			l.node.step()


## What is seen of the world. Only needed with a camera that is no Camera2D, or without one.
func at_camera(rect: Rect2) -> void:
	_by_hand = true
	_stand(rect)
	light.changed = true
	_tell()


func _stand(rect: Rect2) -> void:
	view.position = Vector2i((rect.position + Vector2(0.01, 0.01)).floor())
	light.camera_at(view.position)
	if level:
		light.air.y = 0.0
	var clock := Engine.get_physics_frames()
	for l in layers:
		var to := Vector2i((Vector2(view.position) * float(l.depth)).round())
		if level:
			to.y = view.position.y
		if l.drift != 0.0 and not ActJuice.calm:
			to.x += roundi(clock * float(l.drift))
		l.shift = to
		if l.has("node"):
			l.node.position = Vector2(view.position) if not l.has("water") else Vector2(view.position.x, l.water[0])


func _tell() -> void:
	for l in layers:
		if not l.has("node") or not l.node.material is ShaderMaterial:
			continue
		var m: ShaderMaterial = l.node.material
		m.set_shader_parameter("shift", Vector2(l.shift))
		m.set_shader_parameter("camera", Vector2(view.position))
		m.set_shader_parameter("air", light.air)
		var from := light.at(l)
		if light.changed or from != l.get("from"):
			light.tell(m, from)
			l.from = from
		if l.has("water"):
			m.set_shader_parameter("clock", 0.0 if ActJuice.calm else float(Engine.get_physics_frames()))
		if l.has("takes") and (l.takes.glow or l.takes.ray):
			m.set_shader_parameter("pulse", _pulse)
	_worn = _worn.filter(func(w: Dictionary) -> bool: return is_instance_valid(w.who))
	for w in _worn:
		w.m.set_shader_parameter("air", light.air)
		light.tell(w.m)
	light.changed = false


## The room feels a blow. strength 1: a heavy one; 2: the greatest; below 0.5, a step or a light landing: only water, dust and what hangs.
func answer(at: Vector2, strength: float = 1.0) -> void:
	strength = clampf(strength, 0.0, 2.0) if is_finite(strength) else 0.0
	if strength <= 0.0 or not at.is_finite():
		return
	if strength >= 0.5:
		_pulse = Vector4(at.x, at.y, 0.0, 1.0 if strength < 1.5 else 2.0)
		_pulse_age = 0
	_drops = [_drops[1], _drops[2], Vector3(at.x, Engine.get_physics_frames(), strength)]
	for l in layers:
		if l.has("hang") or l.has("dust"):
			l.node.blow(at, strength)
		elif l.has("water"):
			(l.node.material as ShaderMaterial).set_shader_parameter("drops", _drops)


func _answer_step() -> void:
	if _pulse_age >= PULSE:
		return
	_pulse_age += 1
	var k := float(_pulse_age) / PULSE
	_pulse.z = (150.0 if _pulse.w > 1.0 else 90.0) * (sin(k * PI) if k > 0.5 else 1.0 - pow(1.0 - k * 2.0, 3.0))
	if _pulse_age == PULSE or ActJuice.calm:
		_pulse = Vector4.ZERO


## Where a px of a layer is seen now, as a place of the world: for a thing of the game that begins in a layer, a statue that steps down.
func place_of(layer: String, px: Vector2) -> Vector2:
	for l in layers:
		if l.name == layer:
			return px - Vector2(l.shift) + Vector2(view.position)
	push_warning("StgRoom: there is no layer '%s'" % layer)
	return px


## Light of the room on an actor dressed with SprSkin, or on any CanvasItem that shows a texture.
func light_on(who: CanvasItem) -> void:
	var m := ShaderMaterial.new()
	m.shader = ACTOR
	light.tell_once(m)
	light.tell(m)
	var items: Array = []
	for ask: String in ["look_body", "look_over"]:
		if who.has_method(ask):
			items.append(who.call(ask))
	for item: Variant in items if not items.is_empty() else [who]:
		if item is CanvasItem:
			item.material = m
	_worn.append({"who": who, "m": m})


## The colour of a step after the light, for things that are drawn and not painted: ramp 0 is the first.
func colour(step: int, ramp: int = 0) -> Color:
	return ramps[ramp][clampi(step, 0, ramps[ramp].size() - 1)]

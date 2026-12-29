class_name GameImpact
extends Node2D
## The end of a whole row (combos.gd): a white star with a ring that bursts, splinters, a line of light along the way he came, and smoke that stays a moment.
## Only light and dust: no rule asks for it.   GameImpact.burst(hero, where, Vector2(1, -0.2), colours)

const LIFE: int = 34                    # steps
const RAYS: int = 11

var _t: int = 0
var _way: Vector2
var _ramp: PackedColorArray             # five colours, dark to light
var _big: float
var _rays: Array[Vector3] = []          # angle, length, half width
var _bits: Array[Dictionary] = []
var _smoke: Array[Vector4] = []         # x, y, radius, how fast it goes up
var _floor: float = 1000.0              # px down to the ground: the ring ends there
var _back := Node2D.new()               # smoke and the line of light lie behind him: nothing covers his face


static func burst(by: Node2D, where: Vector2, way: Vector2, ramp: PackedColorArray, big: float = 1.0) -> GameImpact:
	var n := GameImpact.new()
	n.position = where.round()
	n._way = way.normalized()
	n._ramp = ramp
	n._big = big
	n.z_index = 20
	var dice := RandomNumberGenerator.new()
	dice.seed = int(where.x) * 31 + int(where.y)
	for i in RAYS:
		n._rays.append(Vector3(TAU * i / RAYS + dice.randf_range(-0.2, 0.2), dice.randf_range(20.0, 46.0) * big, dice.randf_range(1.5, 3.5)))
	for i in 10:
		var a := way.angle() + dice.randf_range(-1.1, 1.1)
		n._bits.append({"at": Vector2.ZERO, "v": Vector2.from_angle(a) * dice.randf_range(2.5, 7.0) * big, "long": dice.randf_range(3.0, 8.0)})
	for i in 7:
		n._smoke.append(Vector4(-way.x * dice.randf_range(4.0, 62.0) * big, dice.randf_range(-12.0, 16.0), dice.randf_range(5.0, 11.0) * big, dice.randf_range(0.15, 0.5)))
	n._floor = maxf(by.position.y - where.y, 12.0)
	by.get_parent().add_child(n)
	n._back.position = n.position
	n._back.draw.connect(n._draw_back)
	by.get_parent().add_child(n._back)
	by.get_parent().move_child(n._back, by.get_index())
	return n


func _physics_process(_delta: float) -> void:
	if ActStep.running() or _t < 3:         # the star stands while the world holds its breath
		_t += 1
		for b in _bits:
			b.at += b.v
			b.v = b.v * 0.9 + Vector2(0, 0.22)
	if _t >= LIFE:
		_back.queue_free()
		queue_free()
	queue_redraw()
	_back.queue_redraw()


func _draw_back() -> void:
	var u := _t / float(LIFE)
	for s in _smoke:                        # smoke, smaller as it goes
		var r := s.z * (0.6 + 1.1 * u) * (1.0 - maxf(u - 0.55, 0.0) * 2.0)
		if r > 1.0:
			var at := Vector2(s.x - _way.x * u * 10.0, s.y - s.w * _t)
			at.y = minf(at.y, _floor - r)
			_back.draw_circle(at.round(), r, _ramp[0].lerp(Color("#7c8494"), 0.55))
			_back.draw_circle((at + Vector2(-r * 0.2, -r * 0.25)).round(), r * 0.68, _ramp[1].lerp(Color("#c4cad4"), 0.72))
	if _t < 11:                             # the way he came: one long line of light
		var thin := (1.0 - _t / 11.0) * 4.0 * _big
		var far := -_way * (96.0 + _t * 3.0) * _big
		var side := _way.orthogonal() * thin
		_back.draw_colored_polygon(PackedVector2Array([far, side, _way * 14.0, -side]), _ramp[3])
		_back.draw_colored_polygon(PackedVector2Array([far * 0.8, side * 0.45, _way * 12.0, -side * 0.45]), Color.WHITE)


func _draw() -> void:
	if _t < 9:                              # the star
		var k := 1.0 - _t / 9.0
		for r in _rays:
			var d := Vector2.from_angle(r.x)
			var o := d.orthogonal() * r.z * k
			var tip := d * r.y * (0.7 + _t * 0.09)
			draw_colored_polygon(PackedVector2Array([o + d * _t * 2.0, tip, -o + d * _t * 2.0]), Color.WHITE if _t < 5 else _ramp[4])
		if _t < 5:
			draw_circle(Vector2.ZERO, (9.0 - _t * 1.5) * _big, Color.WHITE)
	if _t < 18:                             # the ring, flat along the blow
		var wide := (8.0 + 38.0 * (1.0 - pow(1.0 - _t / 18.0, 2.4))) * _big
		var line := PackedVector2Array()
		for i in 37:
			var a := TAU * i / 36.0
			var at := _way * cos(a) * wide * 0.42 + _way.orthogonal() * sin(a) * wide
			line.append(Vector2(at.x, minf(at.y, _floor)))
		draw_polyline(line, Color(Color.WHITE if _t < 8 else _ramp[3], 1.0 - _t / 18.0), maxf(3.5 * (1.0 - _t / 18.0), 1.0))
	for b in _bits:                         # splinters
		if _t < 26:
			draw_line(b.at, b.at - b.v.normalized() * b.long * (1.0 - _t / 30.0), _ramp[4] if _t < 10 else _ramp[2], 1.5)

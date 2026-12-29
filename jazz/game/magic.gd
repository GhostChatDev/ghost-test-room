class_name GameMagic
extends Node2D
## What the two blades of light do besides cutting: light, lightning and shadow round the one who holds them. Only pictures: what hits, and how far, stands in
## armory.gd and combos.gd. A weapon has it with "magic" in GameArmory.STYLES: "storm" or "star".
## Each picture is worked out anew from the step of the blow, so it looks the same whenever the blow is the same.

const FADE: float = 9.0                 # steps in which it goes out after the blow

var _who: GameHero
var _back := Node2D.new()               # what lies behind him
var _flat := Node2D.new()               # his shadows: all of him in one colour
var _c: PackedColorArray                # five colours, dark to light
var _shades: Array[Dictionary] = []     # his shadows: {at, state, left}
var _round: int = 0
var _fell: int = 99                     # steps since he came down with the blade first
var _repelled: int = 99
var _stood: Vector2


static func wear(who: GameHero) -> GameMagic:
	var m := GameMagic.new()
	m._who = who
	m.z_index = 9
	who.add_child(m)
	m._back.show_behind_parent = true
	m._back.draw.connect(m._behind)
	who.add_child(m._back)
	who.move_child(m._back, 0)
	m._flat.show_behind_parent = true
	m._flat.material = ShaderMaterial.new()
	(m._flat.material as ShaderMaterial).shader = preload("res://kit/feel/fx_flat.gdshader")
	(m._flat.material as ShaderMaterial).set_shader_parameter("rows", 1.0)
	m._flat.draw.connect(m._shadows)
	who.add_child(m._flat)
	who.move_child(m._flat, 0)
	who.moved.connect(m._told)
	who.parried.connect(func(_from: Node) -> void: m._repelled = 0)
	return m


func kind() -> String:
	return GameArmory.style(_who.arm.id).get("magic", "") if _who.arm != null else ""


func _told(what: String, _how: Dictionary) -> void:
	if what == "land" and _who.attack != null and _who.attack.name == "drop":
		_fell = 0
		_stood = _who.position


func _physics_process(_delta: float) -> void:
	if ActStep.running():
		_round += 1
		_fell += 1
		_repelled += 1
		for s in _shades:
			s.left -= 1
		_shades = _shades.filter(func(s: Dictionary) -> bool: return s.left > 0)
		if kind() == "star" and _round % 4 == 0 and (_who.st == "dash" or _blow() in ["rush", "fury"]):
			_shades.append({"at": _who.position, "state": (_who.skin as SprSkin).shown.duplicate(), "left": 18})
	_c = FxStyle.ramp(GameArmory.style(_who.arm.id).get("light", GameData.FEEL.blade)) if _who.arm != null else _c
	queue_redraw()
	_back.queue_redraw()
	_flat.queue_redraw()


func _blow() -> String:
	return _who.attack.name if _who.st == "attack" and _who.attack != null else ""


## How far the blow is, 0 to 1 while it hits, and how much of its light is left after that. [-1, 0]: it has not begun.
func _when() -> Array:
	var a := _who.attack
	var n := _who.t - a.startup
	if n < 0:
		return [-1.0, 0.0]
	return [minf(n / float(maxi(a.active, 1)), 1.0), 1.0 if n <= a.active else maxf(1.0 - (n - a.active) / FADE, 0.0)]


# --- the pieces: all in px from his feet, looking right -------------------------------------------------------------------------------

## A band of light along a part of an ellipse, thin at both ends: dark outside, white in the middle. rough: tongues like a flame.
func _arc(on: Node2D, middle: Vector2, r: Vector2, from: float, to: float, thick: float, tilt: float = 0.0, rough: float = 0.0) -> void:
	if thick < 0.6:
		return
	for layer in 3:
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var n := 26
		for i in n + 1:
			var u := i / float(n)
			var a := lerpf(from, to, u)
			var fat: float = thick * sin(PI * pow(u, 0.7)) * [1.0, 0.66, 0.30][layer]
			var out: float = fat * (0.5 + (rough * (0.5 + 0.5 * sin(i * 2.4 + _round * 0.9)) * [1.0, 0.7, 0.0][layer]))
			var d := Vector2(cos(a), sin(a))
			outer.append(middle + (d * (r + Vector2(out, out))).rotated(tilt))
			inner.append(middle + (d * (r - Vector2(fat, fat) * 0.5)).rotated(tilt))
		inner.reverse()
		_fill(on, outer + inner, [_c[1], _c[2], _c[4]][layer])


## A bolt from a to b that jumps about, another one every second step.
func _bolt(on: Node2D, a: Vector2, b: Vector2, wild: float, seed_: int, color: Color, thick: float = 1.0) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_ * 7919 + _round / 2
	var line := PackedVector2Array([a])
	var n := maxi(int(a.distance_to(b) / 7.0), 2)
	for i in range(1, n):
		line.append((a.lerp(b, i / float(n)) + (b - a).orthogonal().normalized() * dice.randf_range(-wild, wild)).round())
	line.append(b)
	on.draw_polyline(line, color, thick)


func _fill(on: Node2D, shape: PackedVector2Array, color: Color) -> void:
	for i in shape.size() / 2 - 1:                # strip by strip: a long thin shape that crosses itself cannot be filled in one
		var j := shape.size() - 1 - i
		var quad := PackedVector2Array([shape[i], shape[i + 1], shape[j - 1], shape[j]])
		if absf((quad[2] - quad[0]).cross(quad[3] - quad[1])) > 0.2:
			on.draw_primitive(quad, PackedColorArray([color, color, color, color]), PackedVector2Array())


## A spike of light from a, that way, so long and so wide.
func _spike(on: Node2D, a: Vector2, way: Vector2, wide: float, color: Color) -> void:
	var o := way.orthogonal().normalized() * wide
	on.draw_primitive(PackedVector2Array([a + o, a + way, a - o]), PackedColorArray([color, color, color]), PackedVector2Array())


# --- drawing --------------------------------------------------------------------------------------------------------------------------

func _side(on: Node2D) -> void:
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2(_who.facing, 1.0))


## Where he was: at first bright, then dark, then gone.
func _shadows() -> void:
	for s in _shades:
		var st: Dictionary = s.state
		var u: float = s.left / 18.0
		(_who.skin as SprSkin).sheet.draw(_flat, st.clip, st.phase, st.t, s.at - _who.position, st.facing < 0, Color(_c[0].lerp(_c[1], clampf(u * 1.6 - 0.4, 0.0, 1.0)), minf(u * 2.5, 0.92)))


func _behind() -> void:
	if kind() == "":
		return
	_side(_back)
	var name_ := _blow()
	if name_ == "":
		return
	var w: Array = _when()
	if w[1] <= 0.0:
		return
	match name_:
		"low_ring", "leg_sweep", "fury":                     # the half of the ring that goes round behind him
			_arc(_back, Vector2(4, -26), Vector2(66, 17), PI + 0.1 + w[0], TAU - 0.1 + w[0], 13.0 * w[1])
		"air_1", "air_2":
			if kind() == "star":
				_arc(_back, Vector2(4, -52), Vector2(58, 15), PI, TAU, 10.0 * w[1])


func _draw() -> void:
	if kind() == "" or _c.is_empty():
		return
	_side(self)
	if kind() == "storm":
		_crackle()
	if _who.st == "parry" and kind() == "star" or _repelled < 14:
		_shield()
	if _fell < 16:
		draw_set_transform(_stood - _who.position, 0.0, Vector2(_who.facing, 1.0))
		_crash(_fell / 16.0)
		_side(self)
	var name_ := _blow()
	if name_ == "":
		return
	var w: Array = _when()
	if name_ == "drop" and not _who.on_floor and w[0] >= 0.0:
		_plunge()
	if w[1] <= 0.0:
		return
	var u: float = w[0]
	var k: float = w[1]
	match name_:
		"cut_3":
			if kind() == "storm":                            # a flame along the way of the blade
				_arc(self, Vector2(-6, -46), Vector2(82, 78), -2.7 + u, 1.0, 26.0 * k, 0.0, 0.9)
			else:                                            # a crescent that goes ahead
				_arc(self, Vector2(18 + 34 * u, -46), Vector2(48, 58), -1.35, 1.35, 30.0 * k)
		"cut_1", "cut_2":
			if kind() == "star":
				_arc(self, Vector2(2, -46), Vector2(74, 24), -0.5 - 1.4 * (1.0 - u), 2.3, 13.0 * k, -0.18 if name_ == "cut_1" else 0.22)
			elif name_ == "cut_2":
				_fan(u, k, 5)
		"sign":
			if kind() == "storm":
				_fan(fmod(u * 3.0, 1.0), k, 7)
		"low_ring", "leg_sweep":
			_arc(self, Vector2(4, -26), Vector2(66, 17), 0.0 + u, PI + u, 15.0 * k)
			_whirl(k)
		"rush":
			_rush(u, k)
		"air_1", "air_2":
			if kind() == "star":
				_arc(self, Vector2(4, -52), Vector2(58, 15), 0.0, PI, 13.0 * k)
			else:
				_arc(self, Vector2(0, -50), Vector2(64, 60), -2.4 + u, 1.2, 16.0 * k, 0.0, 0.5)
		"air_3":
			_arc(self, Vector2(0, -50), Vector2(66, 64), -2.8 + u, 1.4, 20.0 * k, 0.0, 0.8 if kind() == "storm" else 0.0)
		"fury":
			_arc(self, Vector2(4, -26), Vector2(70, 18), u * 9.0, PI + u * 9.0, 14.0 * k)
			_arc(self, Vector2(4, -52), Vector2(74, 46), u * 19.0, u * 19.0 + 2.2, 20.0 * k, 0.5, 0.4)
			_arc(self, Vector2(4, -52), Vector2(68, 56), -u * 15.0, -u * 15.0 + 1.8, 15.0 * k, -0.6)
			_whirl(k)
			if u > 0.8:
				_thorns((u - 0.8) * 5.0, k)


## Lightning along the blade out of the bare hand, always.
func _crackle() -> void:
	var p := _who.look_points()
	if not p.has("hand") or _who.st == "dead":
		return
	var here := func(at: Vector2) -> Vector2: return (at - _who.position) * Vector2(_who.facing, 1.0)
	var a: Vector2 = here.call(p.hand)
	var b: Vector2 = here.call(_who.arm.tip())
	_bolt(self, a, a.lerp(b, 0.75), 6.0, 1, _c[4])
	if _round % 6 < 3:
		_bolt(self, a.lerp(b, 0.2), b, 9.0, 2, _c[3])
	_bolt(self, a, a + Vector2(-9, -9), 4.0, 3, _c[3])


## Beams from the hand like the ribs of a fan, with lightning between them.
func _fan(u: float, k: float, ribs: int) -> void:
	var middle := Vector2(4, -50)
	var last := lerpf(-1.25, 1.05, clampf(u * 1.8 + 0.25, 0.0, 1.0))
	var far := func(a: float) -> float: return 96.0 if sin(a) <= 0.0 else minf(96.0, (-middle.y - 2.0) / sin(a))      # no beam goes into the floor
	for i in ribs:
		var a := lerpf(-1.25, 1.05, i / float(ribs - 1))
		if a > last:
			break
		var d := Vector2.from_angle(a)
		for layer in 3:
			_spike(self, middle + d * far.call(a), -d * (far.call(a) - 22.0), [4.5, 3.0, 1.4][layer] * k, [_c[1], _c[2], _c[4]][layer])
		if i > 0:
			var before := Vector2.from_angle(lerpf(-1.25, 1.05, (i - 1) / float(ribs - 1)))
			_bolt(self, middle + before * (46.0 + 9.0 * (i % 3)), middle + d * (52.0 + 11.0 * (i % 2)), 7.0, i, _c[4])
	var bow := PackedVector2Array()
	for i in 25:
		var a := lerpf(-1.3, last, i / 24.0)
		bow.append(middle + Vector2.from_angle(a) * (far.call(a) + 1.0))
	draw_polyline(bow, _c[2], 2.0 * k)
	draw_arc(middle, 28.0, -1.3, last, 12, _c[2], 1.0)


## Torn ribbons of light that fly round him.
func _whirl(k: float) -> void:
	for i in 5:
		var a := _round * 0.34 + i * 1.3
		_arc(self, Vector2(2, -44), Vector2(50 + 9 * (i % 3), 40 + 6 * (i % 2)), a, a + 0.75, (4.0 + 2.0 * (i % 2)) * k, 0.35 * (i - 2))


## A dash that cuts: a long arrow of light where he goes.
func _rush(u: float, k: float) -> void:
	var tip := Vector2(100, -44)
	for layer in 3:
		_spike(self, tip - Vector2(16, 0), Vector2(-190 * minf(u * 2.0 + 0.4, 1.0), 0), [7.0, 4.5, 2.0][layer] * k, [_c[1], _c[2], _c[4]][layer])
		_spike(self, tip - Vector2(20, 0), Vector2(26, 0), [13.0, 9.0, 4.0][layer] * k, [_c[1], _c[2], _c[4]][layer])
	for i in 4:
		_spike(self, tip - Vector2(18 + 13 * i, 0), Vector2(-20, -9.0 - 5.0 * (i % 2)) * (1 if i % 2 == 0 else -1) * Vector2(1 if i % 2 == 0 else -1, 1), 2.0 * k, _c[3])
	if kind() == "storm":
		_bolt(self, Vector2(-60, -44), tip, 10.0, 5, _c[4], 1.5)


## Straight down: the light runs ahead of the blade.
func _plunge() -> void:
	for layer in 3:
		_spike(self, Vector2(10, -34), Vector2(0, 62), [15.0, 10.0, 4.5][layer], [_c[1], _c[2], _c[4]][layer])
		for s: float in [-1.0, 1.0]:
			_spike(self, Vector2(10 + s * (10 - 2 * layer), 6), Vector2(s * (12 - 3 * layer), -56 + 9 * layer - 6 * (_round % 3)), [6.0, 4.0, 2.0][layer], [_c[1], _c[2], _c[3]][layer])


## And where it lands the ground breaks into spikes of light.
func _crash(u: float) -> void:
	for i in 9:
		var s := (i - 4) / 4.0
		var way := Vector2(s * 54.0, -(64.0 - absf(s) * 34.0) * (0.75 + 0.25 * (i % 2))) * minf(u * 4.0 + 0.3, 1.0)
		for layer in 3:
			_spike(self, Vector2(s * 26.0, 0), way * [1.0, 0.8, 0.5][layer], [7.0, 4.8, 2.0][layer] * (1.0 - u), [_c[1], _c[2], _c[4]][layer])


func _thorns(u: float, k: float) -> void:
	for i in 11:
		var d := Vector2.from_angle(-PI * i / 10.0)
		for layer in 3:
			_spike(self, Vector2(6, -10) + d * Vector2(26, 14), d * (58.0 + 26.0 * (i % 2)) * minf(u + 0.4, 1.0) * [1.0, 0.8, 0.5][layer], [8.0, 5.5, 2.4][layer] * k, [_c[1], _c[2], _c[4]][layer])


## Four small stars that run round him, then a shell of light; a blow thrown back leaves it as splinters.
func _shield() -> void:
	var middle := Vector2(4, -44)
	var up := minf(_who.t / 6.0, 1.0) if _who.st == "parry" else 0.0
	if up > 0.0:
		var r := Vector2(44, 52) * (0.7 + 0.3 * up)
		var shell := PackedVector2Array()
		for i in 33:
			shell.append(middle + Vector2.from_angle(TAU * i / 32.0) * r)
		draw_colored_polygon(shell.slice(0, 32), Color(_c[1], 0.16))
		draw_polyline(shell, _c[1], 3.0)
		draw_polyline(shell, _c[3], 1.0)
		_arc(self, middle, r * 0.92, -0.9, 0.9, 7.0 * up)
		for i in 4:
			var at := middle + Vector2.from_angle(_round * 0.09 + TAU * i / 4.0) * r
			draw_circle(at, 5.0, _c[0])
			draw_circle(at, 3.8, _c[2])
			draw_circle(at + Vector2(-1, -1), 1.6, _c[4])
	if _repelled < 14:
		var u := _repelled / 14.0
		_arc(self, middle + Vector2(10 + 18 * u, 0), Vector2(42, 58) * (1.0 + 0.3 * u), -1.2, 1.2, 14.0 * (1.0 - u))
		for i in 7:
			var y := (i - 3) * 13.0
			_spike(self, middle + Vector2(50 + 74 * u + 5 * (i % 2), y * (1.0 + u)), Vector2(-15, 0), 3.0 * (1.0 - u) + 0.5, _c[3])

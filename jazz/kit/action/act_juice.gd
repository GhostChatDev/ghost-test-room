class_name ActJuice
extends Node2D
## What makes a hit felt: shake with trauma, sparks, damage numbers, a kick of the camera, a flash over the picture.
## Put one into the world. Everything can be called from anywhere (ActJuice.hit(...)); without one, nothing happens.
## ActJuice.calm = true (a setting for the player): no shake, no kick, no flash over the picture, fewer sparks.

const SHAKE_MAX: float = 4.0         # px at most on a picture of 180 lines; on a taller one the same part of its height
const SPRING: float = 0.25           # how hard the pushed picture is pulled back, how much of its speed it keeps:
const KEEP: float = 0.7              # it comes back in 4 steps and swings a little over
const FADE: float = 0.05             # trauma lost in a step
const SPARKS_MAX: int = 160
const NUMBER_STEPS: int = 36

static var calm: bool = false
static var current: ActJuice = null

var trauma: float = 0.0              # 0..1, the shake is its square
var kick: Vector2 = Vector2.ZERO     # px at 180 lines, swings back quickly
var shift: Vector2 = Vector2.ZERO    # what the camera adds, exact
var offset: Vector2i = Vector2i.ZERO # the same in whole px
var numbers: bool = true             # damage numbers on or off
var veil: float = 0.0                # flash over the picture, 0..1
var veil_colour: Color = Color.WHITE
var sparks: Array[Dictionary] = []   # {at, v, left, all, colour, size, fall}
var texts: Array[Dictionary] = []    # {at, left, text, colour}
var felt: int = 0                    # weight of the heaviest hit since somebody set it back to 0: the motion viewer asks
var painter: Callable = Callable()   # func(what: String, at: Vector2, weight: int, dir: Vector2): draws the sparks of hits and the dust instead (kit feel)
var _dice := RandomNumberGenerator.new()
var _back: Vector2 = Vector2.ZERO    # speed of the kick
var _clock: int = _dice.randi_range(0, 9999)


func _init() -> void:
	z_index = 50
	process_physics_priority = 90    # after the actors, before the camera


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


## The usual answer to a hit. `weight` 1..4 (ActWeight); `dir` is where the blow goes.
static func hit(at: Vector2, weight: int, dir: Vector2 = Vector2.RIGHT, damage: int = 0, colour: Color = Color("#ffe9a8")) -> void:
	if current == null:
		return
	current.felt = maxi(current.felt, weight)
	shake(ActWeight.SHAKE[weight])
	push(dir.normalized() * ActWeight.KICK[weight])
	if current.painter.is_valid():
		current.painter.call("hit", at, weight, dir)
	else:
		current._spray(at, 3 + 3 * weight, colour, dir, 1.0 + 0.6 * weight)
		current.sparks.append({"at": at, "v": Vector2.ZERO, "left": 5, "all": 5, "colour": Color.WHITE, "size": 3 + 2 * weight, "fall": 0.0})
	if damage > 0 and current.numbers:
		number(at + Vector2(0, -10), str(damage))


static func shake(amount: float) -> void:
	if current != null and not calm:
		current.trauma = minf(current.trauma + amount, 1.0)


static func push(by: Vector2) -> void:
	if current != null and not calm:
		current.kick = (current.kick + by).limit_length(SHAKE_MAX)


static func flash(strength: float, colour: Color = Color.WHITE) -> void:
	if current != null and not calm:
		current.veil = clampf(strength, 0.0, 0.7)
		current.veil_colour = colour


## Pieces that fly to all sides: a broken wall, a beaten foe.
static func burst(at: Vector2, count: int, colour: Color) -> void:
	if current != null:
		current._spray(at, count, colour, Vector2.ZERO, 2.0)


## A little dust at the feet.
static func dust(at: Vector2, dir: float = 0.0) -> void:
	if current != null and current.painter.is_valid():
		current.painter.call("dust", at, 0, Vector2(dir, 0))
	elif current != null:
		current._spray(at, 3, Color(0.8, 0.82, 0.9, 0.7), Vector2(dir, -0.3), 0.7, 0.02)


static func number(at: Vector2, text: String, colour: Color = Color.WHITE) -> void:
	if current != null:
		current.texts.append({"at": at, "left": NUMBER_STEPS, "text": text, "colour": colour})


func _spray(at: Vector2, count: int, colour: Color, dir: Vector2, speed: float, fall: float = 0.12) -> void:
	for i in (ceili(count / 2.0) if calm else count):
		if sparks.size() >= SPARKS_MAX:
			sparks.pop_front()
		var angle := _dice.randf_range(-PI, PI) if dir == Vector2.ZERO else dir.angle() + _dice.randf_range(-0.8, 0.8)
		var steps := _dice.randi_range(10, 22)
		sparks.append({"at": at, "v": Vector2.from_angle(angle) * speed * _dice.randf_range(0.4, 1.3), "left": steps, "all": steps, "colour": colour, "size": _dice.randi_range(1, 2), "fall": fall})


## How many px of this picture are one px of a picture of 180 lines.
static func unit() -> float:
	return ActWorld.camera.unit() if is_instance_valid(ActWorld.camera) else 1.0


## A slow, smooth to and fro between -1 and 1. Chance in every step would only rattle.
func _wave(of: int) -> float:
	return 0.6 * sin(_clock * 0.61 + of * 2.4) + 0.4 * sin(_clock * 1.07 + of * 4.1)


## The shake goes on while everyone is frozen: that is what sells the freeze. Shown first, then faded, so the first step is the strongest.
## Trauma counts partly straight and partly squared: squared alone, light blows are less than half a pixel and nobody sees them.
func _tremble() -> void:
	if calm:
		trauma = 0.0
		kick = Vector2.ZERO
		_back = Vector2.ZERO
	_clock += 1
	var power := SHAKE_MAX * trauma * (0.4 + 0.6 * trauma) * (1.0 - minf(kick.length() / SHAKE_MAX, 1.0))   # first the push, then the tremble
	shift = (kick + Vector2(_wave(0), _wave(1)) * power).limit_length(SHAKE_MAX) * unit()
	offset = Vector2i(shift.round())
	trauma = maxf(trauma - FADE, 0.0)
	_back = (_back - kick * SPRING) * KEEP
	kick += _back
	if kick.length_squared() + _back.length_squared() < 0.01:
		kick = Vector2.ZERO
		_back = Vector2.ZERO


func _physics_process(_delta: float) -> void:
	_tremble()
	veil = 0.0 if calm else maxf(veil - 0.06, 0.0)
	if ActStep.running():
		for s in sparks:
			s.at += s.v * unit()
			s.v.y += s.fall
			s.left -= 1
		sparks = sparks.filter(func(s: Dictionary) -> bool: return s.left > 0)
		for t in texts:
			t.left -= 1
			t.at.y -= (0.8 if t.left > NUMBER_STEPS - 14 else 0.1) * unit()
		texts = texts.filter(func(t: Dictionary) -> bool: return t.left > 0)
	queue_redraw()


func _draw() -> void:
	var big := unit()
	for s in sparks:
		var at: Vector2 = s.at.round()
		if s.size > 2:       # the star of a hit
			var r: float = s.size * big * (0.6 + 0.4 * s.left / s.all)
			draw_colored_polygon([at + Vector2(-r, 0), at + Vector2(0, -r * 0.3), at + Vector2(r, 0), at + Vector2(0, r * 0.3)], s.colour)
			draw_colored_polygon([at + Vector2(0, -r), at + Vector2(r * 0.3, 0), at + Vector2(0, r), at + Vector2(-r * 0.3, 0)], s.colour)
		else:
			draw_rect(Rect2(at, (Vector2(s.size, s.size) * big).round()), s.colour)
	for t in texts:
		draw_set_transform(t.at.round(), 0.0, Vector2.ONE * maxf(floorf(big), 1.0))
		ActText.write(self, Vector2.ZERO, t.text, t.colour if t.left > 8 or t.left % 2 == 0 else Color.TRANSPARENT, true)
	draw_set_transform(Vector2.ZERO)
	if veil > 0.0:
		draw_rect(Rect2(ActWorld.view()).grow(8), Color(veil_colour, veil))

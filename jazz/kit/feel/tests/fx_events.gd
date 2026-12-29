class_name FxEvents
extends Node
## Stand-in for tests: tells the moves of a hero or foe with the signal moved(what, how), if the action kit does not do it itself.
##   FxEvents.give(hero)      before FxFeel.wear(hero)

const STRIDE: float = 0.5              # of a loop of the run, for a foot

static var ground: String = "stone"    # what everybody stands on
var who: ActBody
var _was: String = ""
var _way: int = 1
var _fall: float = 0.0
var _foot: int = 0
var _swung: bool = false
var _slow: bool = true


static func give(to: ActBody) -> void:
	if to.has_signal("moved"):
		return
	to.add_user_signal("moved", [{"name": "what", "type": TYPE_STRING}, {"name": "how", "type": TYPE_DICTIONARY}])
	var e := FxEvents.new()
	e.who = to
	to.add_child(e)
	if to is ActHero:
		e._listen(to as ActHero)
	elif to is ActFoe:
		(to as ActFoe).warned.connect(func(type: String) -> void: e.say("warn", {"type": type}))
		(to as ActFoe).died.connect(func(_f: ActFoe) -> void: e.say("die", {"at": to.middle(), "push": Vector2(signf(to.vel.x), -0.4)}))


func _init() -> void:
	process_physics_priority = 20


func say(what: String, how: Dictionary = {}) -> void:
	who.emit_signal("moved", what, {"ground": ground}.merged(how, true))


func _listen(h: ActHero) -> void:
	h.jumped.connect(func(kind: String) -> void: say("jump", {"kind": "ground" if kind in ["floor", "dash"] else kind}))
	h.landed.connect(func(speed: float) -> void: say("land", {"speed": speed, "weight": clampi(1 + int(speed / (0.075 * h.size.y)), 1, 4)}))
	h.dashed.connect(func(kind: String) -> void: say("dash", {"kind": kind}))
	h.attacked.connect(func(move: String) -> void:
		_swung = false
		say("wind", {"move": move, "weight": h.attack.weight}))
	h.connected_hit.connect(func(move: String, result: String) -> void: _hit(h, move, result))
	h.was_hurt.connect(func(damage: int) -> void: say("hurt", {"damage": damage, "push": Vector2(h.vel.x, -0.5)}))
	h.died.connect(func() -> void: say("die"))


func _hit(h: ActHero, move: String, result: String) -> void:
	_swing(h)
	var a: ActAttack = h.feel.attacks[move]
	var r := a.box_at(maxi(h.t, a.startup), h.position, h.facing) if h.attack != null else Rect2i(h.box())
	for b in ActBox.all:
		if b.team == ActBox.FOE and b.rect().intersects(r):
			say("hit", {"move": move, "weight": a.weight, "at": Vector2(b.rect().intersection(r).get_center()), "push": Vector2(h.facing, -0.5 if a.launch > 0.0 else -0.1), "result": result, "other": b.body, "combo": 1})
			return


func _swing(h: ActHero) -> void:
	if not _swung and h.attack != null:
		_swung = true
		say("swing", {"move": h.attack.name, "weight": h.attack.weight})


func _physics_process(_delta: float) -> void:
	if not who is ActHero or not ActStep.running():
		return
	var h := who as ActHero
	if h.st == "attack" and h.t >= h.attack.startup:
		_swing(h)
	if _was in ["dash", "roll", "backdash"] and h.st != _was:
		say("dash_end")
	_was = h.st
	if h.on_floor and h.st == "stand":
		var speed := absf(h.vel.x)
		if h.facing != _way and speed > 0.4 * h.feel.run_speed:
			say("turn", {"speed": speed})
		if _slow and speed > 0.1:
			say("start")
		elif not _slow and speed < 0.9 * h.feel.run_speed and h.stick.x == 0 and _fall > 0.9 * h.feel.run_speed:
			say("skid", {"speed": _fall})
		_slow = speed <= 0.1
		_fall = speed
		var foot := int(h.walked / (h.feel.run_speed * 22.0 * STRIDE))
		if foot != _foot:
			say("step", {"foot": foot % 2, "speed": speed})
		_foot = foot
	_way = h.facing

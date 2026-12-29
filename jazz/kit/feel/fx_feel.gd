class_name FxFeel
extends Node2D
## All of the feel for a hero, with one line in its _init() or wherever it is made:
##   FxFeel.wear(hero, FxStyle.from({...}))
## It listens to the hero's signal moved(what, how) and reads look_points() (see "Events" and "Points" in CONTRACT.md); it changes nothing in the rules.
## Switches for tests, settings and taste:  FxFeel.off("ghost")   FxFeel.on("ghost")      less or more of it: "amount" in FxStyle.
## ActJuice.calm ("less motion") is obeyed: CALM says what is left of each layer.

## trail: light of the blade. star, spark, debris: where a blow lands. white: the picture of who is hit.
## ghost: after-images of a dash, a launcher, a signature move. cloth: hair and cloth of the style.
## dust: of the ground, at steps, start, turn, skid, jump, landing (with small stones at weight 4) and wall. squash: body lower or higher for some steps.
## camera: a lean to the contact of a great blow. slow: slow motion for the last foe of a fight. rumble: the controller.
## light: what a great blow throws on the wall. wet: the mirror of FxWet.
const LAYERS: Array[String] = ["trail", "star", "spark", "debris", "white", "ghost", "cloth", "dust", "squash", "camera", "slow", "rumble", "light", "wet"]
const CALM: Dictionary = {"spark": 0.5, "debris": 0.5, "ghost": 0.0, "dust": 0.5, "squash": 0.0, "camera": 0.0, "light": 0.0}      # layer -> what is left of it with less motion; not named: all
const LAUNCH: float = 0.15             # body heights a step up: a blow that throws higher is a launcher
const FULL: float = 0.8                # of the speed of a run: from here on steps raise dust
const BRAKE: int = 7                   # steps a skid raises dust at least; while he still slides it goes on
const LAST_OF: int = 2                 # so many foes at least, or a boss, make a fight whose end is slow
const FIGHT: int = 900                 # steps after which a foe of before does not count any more
const LAST: Vector2 = Vector2(44, 0.35)          # steps and speed of the slow motion
const BODY: float = 60.0               # px of the body for which all numbers of this kit are written

signal lit(at: Vector2, strength: float)         # a great blow lights the room: let lamps and windows answer too

static var _off: Dictionary = {}

var hero: ActBody
var style: FxStyle
var tall: float = 1.0                  # times BODY
var at: Dictionary = {}                # look_points() of this step, with a guess for what is missing
var ghosts: FxGhosts                   # these two hang in the world, behind all actors: _wall
var light: FxPulse
var trail := FxTrail.new()
var dust := FxDust.new()
var contact := FxHit.new()
var white := FxWhite.new()
var squash := FxSquash.new()
var camera := FxCamera.new()
var loose: Array[Node2D] = []          # FxRope and FxCloth, as the style names them
var _wall: Node2D
var _back: Array[Node2D] = []          # they hang on the hero and draw in the world, behind him
var _clock: int = 0                    # steps that were not frozen
var _fast: String = ""                 # what leaves after-images now: "dash", "blow" or nothing
var _whip: float = 0.0                 # a blow will throw hair and cloth when it is over
var _brake: int = 0                    # steps of a skid that are left
var _ground: String = "stone"          # under him, as the last event of his feet said
var _beaten: Array[int] = []           # when foes were beaten
var _landed: Array[Vector2] = []       # contacts that the events of this step have told
var _flash: Vector2 = Vector2.INF      # a great blow of this step lights the wall from here
var _others: Array[Dictionary] = []    # contacts that only the juice knows: shots, guards, blows against the hero


static func wear(who: ActBody, look: FxStyle = FxStyle.new()) -> FxFeel:
	var f := FxFeel.new()
	f.hero = who
	f.style = look
	f.tall = who.size.y / BODY
	f._dress()
	who.add_child(f)
	return f


## The feel that a hero wears, or null. For the motion viewer:  func look_smear() -> CanvasItem: return FxFeel.of(self).trail
static func of(who: Node) -> FxFeel:
	for n in who.get_children():
		if n is FxFeel:
			return n
	return null


static func off(layer: String) -> void:
	if _named(layer):
		_off[layer] = true


static func on(layer: String) -> void:
	if _named(layer):
		_off.erase(layer)


static func is_off(layer: String) -> bool:
	return _off.has(layer)


static func _named(layer: String) -> bool:
	if not layer in LAYERS:
		push_error("FxFeel: there is no layer '%s', only %s" % [layer, ", ".join(LAYERS)])
	return layer in LAYERS


## How much of a layer there is now: 0 nothing, 1 as usual.
func much(layer: String) -> float:
	return 0.0 if _off.has(layer) else float(style.amount.get(layer, 1.0)) * (float(CALM.get(layer, 1.0)) if ActJuice.calm else 1.0)


func _init() -> void:
	top_level = true                   # drawn in the world, before everybody, not blinking with him
	z_index = 40
	process_physics_priority = 85      # after the actors, before shake and camera


func _enter_tree() -> void:
	get_tree().node_added.connect(_meet)
	for b in ActBox.all:
		_meet(b.body)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_meet)
	if is_instance_valid(_wall):
		_wall.queue_free()
	if ActJuice.current != null and ActJuice.current.painter == _juice:
		ActJuice.current.painter = Callable()


## Everybody else who tells his moves is heard too, whenever he comes.
func _meet(n: Node) -> void:
	if n is ActBody and n != hero and n.has_signal("moved") and not n.is_connected("moved", _foe_heard.bind(n)):
		n.connect("moved", _foe_heard.bind(n))


func _dress() -> void:
	trail.colours = style.blade
	dust.tall = tall
	_behind(dust)
	_behind(trail)
	squash.tall = tall
	contact.tall = tall
	add_child(camera)
	add_child(contact)
	add_child(white)
	if hero.has_signal("moved"):
		hero.connect("moved", heard)
	else:
		push_warning("FxFeel: the hero has no signal moved(what, how), so nothing is felt")


func _behind(n: Node2D) -> void:
	n.show_behind_parent = true
	hero.add_child(n)
	_back.append(n)


## Light on the wall and after-images lie in the world before its first actor, so they cover nobody. New in every room he comes to.
func _stand_back() -> void:
	_wall = Node2D.new()
	light = FxPulse.new()
	light.tall = tall
	ghosts = FxGhosts.new()
	_wall.add_child(light)
	_wall.add_child(ghosts)
	hero.get_parent().add_child(_wall)
	for n in hero.get_parent().get_children():
		if n is ActBody or n.get_children().any(func(c: Node) -> bool: return c is ActBody):
			hero.get_parent().move_child(_wall, n.get_index())
			return


## Hair and cloth of the style. "place": "behind" the body; "mid": between it and the front arm, if the hero has a look_over(), else behind;
## "front": the same, else before him. In the first step, because now the hero has all his pictures.
func _hang_all() -> void:
	var arm := over()
	for what in style.loose:
		for part in FxCloth.parts(what):
			var n: Node2D = FxCloth.make(part, tall) if FxCloth.KINDS.has(part.kind) else FxRope.make(part, tall)
			loose.append(n)
			var place: String = n.data.get("place", "behind")
			if place == "behind" or place == "mid" and arm == null:
				_behind(n)
				continue
			_back.append(n)
			(arm.get_parent() if arm != null else hero as Node).add_child(n)
			if arm != null:
				n.get_parent().move_child(n, arm.get_index())


func _physics_process(_delta: float) -> void:
	if loose.is_empty() and not style.loose.is_empty():
		_hang_all()
	if not is_instance_valid(_wall) or _wall.is_queued_for_deletion():
		_stand_back()
	squash.step(pictures(), hero.drawn_at(), hero.size.y, much("squash"))
	at = points()
	for n in _back:
		n.global_transform = Transform2D.IDENTITY
	if ActStep.running():
		_clock += 1
		_light()
		_images()
		_drags()
		dust.step()
	else:
		trail.wait()
	_sway()
	if ActJuice.current != null:
		ActJuice.current.painter = _juice
	for o in _others:
		if not _landed.any(func(p: Vector2) -> bool: return p.distance_to(o.at) < hero.size.y):
			_strike(o.at, o.push, o.weight, style.spark)
	_others = []
	_landed = []
	if _flash != Vector2.INF and much("light") > 0.0:
		light.flash(trail.places(5) + PackedVector2Array([_flash]), much("light"), style.blade)
		lit.emit(_flash, much("light"))
	_flash = Vector2.INF
	light.step()
	contact.step()
	white.step()


## Where things are in the picture of this step, in world px: also when it is squashed. An actor that does not say it gets a guess from its box, so that everything works a little at once.
func points() -> Dictionary:
	var p: Dictionary = hero.call("look_points") if hero.has_method("look_points") else {}
	var feet := hero.drawn_at()
	var h := float(hero.size.y)
	var ahead := Vector2(hero.facing, 0)
	var out := {"feet": feet, "neck": feet + ahead * h * -0.05 - Vector2(0, h * 0.85), "hip": feet - Vector2(0, h * 0.48), "head": feet - Vector2(0, h * 0.97),
		"foot_l": feet - ahead * h * 0.1, "foot_r": feet + ahead * h * 0.1, "base": p.get("hand", feet - Vector2(0, h * 0.6))}.merged(p, true)
	if not squash.changed.is_empty():
		var by := FxSquash.shape(squash.rows, h, feet)
		for id: String in out:
			out[id] = by * (out[id] as Vector2) if id != "feet" else feet
	return out


func heard(what: String, how: Dictionary) -> void:
	if FxSquash.PLAYS.has(what):
		squash.play(what, how.get("weight", 1))
	match what:
		"hurt": FxCamera.rumble(3, much("rumble"))
		"swing": _swing(how)
		"hit": _hit(how)
		"dash":
			_fast = "dash"
			_puff("start", how, 1.7)
		"dash_end": _fast = ""
		"step":
			if how.get("speed", 0.0) >= FULL * _run():
				_puff("step", how)
		"start", "turn", "jump": _puff(what, how)
		"land":
			_puff(what, how)
			_throw(Vector2(0, -3.0 * how.get("weight", 1)))
			if how.get("weight", 1) >= 3:
				FxCamera.rumble(how.weight - 1, much("rumble"))
		"skid":
			_brake = BRAKE
			_ground = how.get("ground", "stone")


func _foe_heard(what: String, how: Dictionary, foe: ActBody) -> void:
	match what:
		"land": _puff("land", how, 1.0, foe)
		"bounce": _puff("land", {"weight": 2}, 1.0, foe)
		"die":
			_break(foe, how.get("at", foe.middle()), how.get("push", Vector2.UP), 12)
			_end_of_fight(foe)


## The last one of a fight falls slowly.
func _end_of_fight(foe: ActBody) -> void:
	var now := Engine.get_physics_frames()
	_beaten = _beaten.filter(func(t: int) -> bool: return now - t < FIGHT)
	_beaten.append(now)
	var others := ActBox.all.any(func(b: ActBox) -> bool: return b.team == ActBox.FOE and b.body != foe and is_instance_valid(b.body) and int(b.body.get("hp")) > 0)
	if much("slow") > 0.0 and not others and (_beaten.size() >= LAST_OF or foe is ActBoss):
		ActStep.slow(ActStep.left() + int(LAST.x * much("slow")), LAST.y)
		_beaten = []


func _juice(what: String, where: Vector2, weight: int, push: Vector2) -> void:
	if what == "dust":                 # that of the hero is told by his events already
		if where.distance_to(hero.position) > hero.size.y * 0.75:
			dust.ball(where, push * 0.8 + Vector2(0, -0.3), 2.8, _dust_of(_ground))
		return
	_others.append({"at": where, "push": push, "weight": weight})


func _run() -> float:
	var f: Variant = hero.get("feel")
	return f.run_speed if f is ActFeel else 0.03 * hero.size.y


## Makes the dust ready for a ground.
func _dust_of(ground: String) -> PackedColorArray:
	dust.amount = much("dust")
	dust.splash = ground in FxStyle.SPLASHES
	return FxStyle.of(style.dust, ground)


func _puff(what: String, how: Dictionary, hard: float = 1.0, who: ActBody = hero) -> void:
	var ground: String = how.get("ground", "stone")
	_ground = ground if who == hero else _ground
	var ramp := _dust_of(ground)
	var feet := who.position
	if dust.amount <= 0.0 or not (who.on_floor or what == "jump"):
		return
	match what:
		"step": dust.step_of(Vector2(at.get("foot_l" if how.get("foot", 0) == 0 else "foot_r", feet).x, feet.y), who.facing, ramp)
		"start": dust.start(feet, who.facing, ramp, hard)
		"turn": dust.start(feet, who.facing, ramp, 1.3)
		"jump":
			if how.get("kind", "ground") == "ground":
				dust.jump(feet, who.facing, ramp)
		"land":
			var weight: int = clampi(how.get("weight", 1), 1, 4)
			dust.land(feet, weight, ramp)
			FxWind.blow(feet.x, 0.5 * weight)
			var clods := style.clods(ground)
			if weight == 4 and not clods.is_empty():
				contact.break_off(feet - Vector2(0, 2), Vector2.UP, roundi(7 * much("debris")), clods, hero.size.y * 0.5)


## What goes on for many steps: a skid until he stands, a slide down a wall.
func _drags() -> void:
	var speed := absf(hero.vel.x)
	if _brake > 0:
		_brake = maxi(_brake - 1, 2 + _clock % 2 if speed > 0.3 * tall else 0) if hero.on_floor else 0
	if _brake % 2 == 1 and much("dust") > 0.0:
		var way := int(signf(hero.vel.x)) if hero.vel.x != 0.0 else hero.facing
		dust.skid(Vector2(maxf(at.foot_l.x * way, at.foot_r.x * way) * way, hero.position.y), way, _dust_of(_ground), speed)
	var wall: Variant = hero.get("wall_side")
	if _clock % 5 == 0 and hero.get("st") == "wall" and wall is int and wall != 0 and hero.vel.y > 0.0 and much("dust") > 0.0:
		dust.wall(hero.position + Vector2(wall * hero.size.x * 0.5, -hero.size.y * 0.1), -wall, _dust_of("stone"))


func _swing(how: Dictionary) -> void:
	trail.over = style.way.get(how.get("move", ""), "over" if trail.hand_was().y < at.get("neck", Vector2.ZERO).y + 0.12 * hero.size.y else "under")     # it began above the shoulder, or below
	if much("trail") > 0.0:
		trail.begin(how.get("weight", 1))
	_whip = 0.7 + 0.15 * float(how.get("weight", 1))
	_throw(Vector2(-12, -7) * _whip)
	if _is_big(how):
		_fast = "blow"


## A signature move by the style, a finisher or a launcher.
func _is_big(how: Dictionary) -> bool:
	var a: Variant = hero.get("attack")
	return how.get("move", "") in style.signature or how.get("weight", 1) == 4 or (a is ActAttack and a.launch > LAUNCH * hero.size.y)


func _images() -> void:
	if _fast == "blow" and not _hitting():
		_fast = ""
	ghosts.step(hero.drawn_at())
	if _fast != "" and much("ghost") > 0.0:
		ghosts.leave(body(), hero, style.ghost)


## Hair and cloth go on, slowly, while a hit holds the time. A blow blows them back; when it is over the body stands, but they do not know it
## yet: they whip up and past him.
func _sway() -> void:
	if _whip > 0.0 and ActStep.running() and hero.state().phase != "active":
		_throw(Vector2(8, -20) * _whip)
		_whip = 0.0
	var ground := hero.position.y if hero.on_floor else INF
	for n in loose:
		n.visible = much("cloth") > 0.0
		if n.visible and (ActStep.running() or Engine.get_physics_frames() % 4 == 0):
			n.step(FxRope.root_of(n.data, at, hero.facing, tall), hero.facing, ground)


## Air on all hair and cloth, px a step, to the front and down.
func _throw(v: Vector2) -> void:
	for n in loose:
		n.kick(Vector2(v.x * hero.facing, v.y) * minf(much("cloth"), 2.0))


## The picture that lies over cloth, front arm and weapon, or null.
func over() -> CanvasItem:
	var o: Variant = hero.call("look_over") if hero.has_method("look_over") else null
	return o if o is CanvasItem else null


## All nodes that draw him, none of them below another one.
func pictures() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	var b := body()
	var o := over()
	if b != null:
		out.append(b)
	if o != null and o != b and (b == null or not b.is_ancestor_of(o)):
		out.append(o)
	return out


## The node that draws the hero, or null when he draws himself.
func body() -> CanvasItem:
	var b: Variant = hero.call("look_body") if hero.has_method("look_body") else hero.skin
	return b if b is CanvasItem and b != hero else null


func _hit(how: Dictionary) -> void:
	var weight: int = how.get("weight", 1)
	var push: Vector2 = how.get("push", Vector2(hero.facing, 0))
	var where: Vector2 = how.get("at", at.get("tip", hero.middle()))
	_landed.append(where)
	ghosts.clear_at(where - Vector2(0, -0.4 * hero.size.y), 0.5 * hero.size.y)
	if how.get("result", "hit") != "hit":
		return _strike(where, -push, 1, style.guard)
	_strike(where, push, weight, style.spark)
	FxCamera.rumble(weight, much("rumble"))
	if weight == 4 or how.get("move", "") in style.signature:
		camera.lean(where, much("camera"))
		_flash = where
	var other: Variant = how.get("other")
	if is_instance_valid(other) and other is ActBody:
		_break(other, where, push, FxHit.PIECES[weight])
		if much("white") > 0.0:
			white.strike(other, weight)


func _strike(where: Vector2, push: Vector2, weight: int, ramp: PackedColorArray) -> void:
	contact.strike(where, push, weight, ramp, much("star"), much("spark"))


func _break(who: ActBody, where: Vector2, push: Vector2, count: int) -> void:
	var of: Variant = who.get("material_name")
	var data: Variant = who.get("data")
	var what: String = of if of is String else (data.get("material", style.material) if data is Dictionary else style.material)
	contact.break_off(where, push, roundi(count * much("debris")), FxStyle.of(style.debris, what), 10.0 if count > 10 else 5.0)


## In the part of a blow that hits. Rising in a jump is "active" for the picture too: a blow that throws him up is over.
func _hitting() -> bool:
	return hero.state().phase == "active" and hero.get("st") in ["attack", null]


func _light() -> void:
	trail.ground = hero.position.y if hero.on_floor else INF
	if at.has("tip"):
		trail.step(at.base, at.tip, _hitting())
	else:
		trail.forget()

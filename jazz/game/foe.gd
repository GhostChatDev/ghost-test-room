class_name GameFoe
extends ActFoe
## The foe. Numbers in GameData.FOE, rules in kit/action/act_foe.gd (st: sleep, move, warn, attack, recover, stun, fly, down, dead),
## looks like foe_body.gd baked into art/foe.


const LIGHT: Array = ["3a2018", "7a4a30", "c08a58", "ecd0a0", "fff6e0"]      # of the way that its hammer goes, dark to light
const MET: int = 26                    # steps in which its blow, turned away, throws it back

var balance: int = GameArts.BALANCE.full      ## what blows cost it: arts.gd
var open_left: int = 0                 ## steps that it stands open
var _calm: int = 0                     # steps until its balance comes back
var _scale: Node2D = null              # shows it over its head
var _answer: String = ""               # how it takes the last blow: a picture of moves.gd
var _struck: int = 99                  # steps since then
var _shade: int = 0                    # steps in which it is a dark shape: somebody slips past it
var _missed: bool = false              # and the hammer has not come down yet
var _swing: FxTrail = null             # the way of its hammer through the air


## The first blow jolts it, the second one of a row spins it, a heavy one folds it.
func take(hit: Dictionary) -> String:
	var weight := ActWeight.of(hit.get("weight", 1))
	if weight >= ActWeight.HEAVY and hit.has("dir") and st in ["dizzy", "recover", "attack"]:
		facing = -int(hit.dir)                                      # a great blow turns it round: it falls on its back, away from whoever struck
	_answer = "hit_fold" if weight >= ActWeight.HEAVY else "hit_spin" if weight == ActWeight.MID else ""
	_struck = 0
	_shade = 0
	var answer := super(hit)
	if answer == "hit":
		lose_balance(GameArts.BALANCE.hit[clampi(weight, 0, 4)])
	var who: Variant = hit.get("from")
	if answer == "hit" and who is GameHero and (who as GameHero).attack != null and (who as GameHero).attack.name == "hook" and st in ["stun", "fly", "dizzy"]:
		vel.x = signf((who as GameHero).position.x - position.x) * GameArmory.PULLS      # the scythe draws it in
	if answer == "hit" and st == "fly" and who is GameHero and (who as GameHero).attack != null and (who as GameHero).attack.name == "hip_throw":
		vel = Vector2(-(who as GameHero).facing, 1.0) * GameArts.OVER
	return answer


## A blow costs a little, a blow thrown back much. At nothing it stands open: whoever is beside it now may end it.
func lose_balance(much: int) -> void:
	if st == "dead" or open_left > 0 or much <= 0:
		return
	_calm = GameArts.BALANCE.calm
	balance = maxi(balance - much, 0)
	if balance > 0 or not on_floor or st == "fly":
		return
	balance = GameArts.BALANCE.full
	open_left = GameArts.BALANCE.open
	stagger(open_left)
	ActStep.freeze(8)
	ActJuice.shake(0.35)
	ActJuice.burst(middle(), 10, GameData.COLOURS.goal)


## The last blow is on its way: it does not come to itself before that.
func held_open() -> void:
	open_left = maxi(open_left, 40)
	stun_len = maxi(stun_len, t + 40)


## Over its head, only while it has lost some: from both ends to the middle; and when it stands open a ring that closes, as long as there is time.
func _draw_scale() -> void:
	var y := -size.y - 16.0
	if st == "dead":
		return
	if open_left > 0:
		var u := open_left / float(GameArts.BALANCE.open)
		var at := middle() - position
		_scale.draw_arc(at, 9.0 + 20.0 * u, 0.0, TAU, 28, Color(GameData.COLOURS.line, 0.8), 5.0)
		_scale.draw_arc(at, 9.0 + 20.0 * u, 0.0, TAU, 28, GameData.COLOURS.goal if open_left / 4 % 2 else Color.WHITE, 2.0)
		return
	if balance >= GameArts.BALANCE.full:
		return
	var half := 20.0 * (1.0 - balance / float(GameArts.BALANCE.full))
	_scale.draw_rect(Rect2(-22, y - 1, 44, 5), Color(GameData.COLOURS.line, 0.8))
	_scale.draw_rect(Rect2(-half, y, half * 2.0, 3), GameData.COLOURS.goal if balance > 35 else GameData.COLOURS.health)
	_scale.draw_rect(Rect2(-1, y - 2, 2, 7), Color.WHITE)


## Somebody went through its blow: for a moment the light is his.
func passed_by() -> void:
	_shade = 20
	_missed = true


func _process(_delta: float) -> void:
	modulate = Color(0.42, 0.5, 0.72) if _shade > 0 else Color.WHITE
	z_index = int(st == "attack" and _shade == 0 and (_has_him() or _met_by_guard()))      # its hammer is seen where it hits: before him, not behind


func _physics_process(delta: float) -> void:
	super(delta)
	if _swing == null:
		return
	var at := look_points()
	if not ActStep.running():
		_swing.wait()
	elif at.has("tip") and at.has("base"):
		if st == "attack" and t <= 1:
			_swing.begin(2)
		_swing.ground = position.y
		_swing.step(at.base, at.tip, st == "attack" and t < 8)
	else:
		_swing.forget()


func _think() -> void:
	_struck += 1
	open_left = maxi(open_left - 1, 0) if st == "dizzy" else 0
	_calm = maxi(_calm - 1, 0)
	if _calm == 0:
		balance = mini(balance + GameArts.BALANCE.back, GameArts.BALANCE.full)
	if _scale == null:
		_scale = Node2D.new()
		_scale.z_index = 20
		_scale.draw.connect(_draw_scale)
		add_child(_scale)
	_scale.queue_redraw()
	_shade = maxi(_shade - 1, 0)
	if _missed and (st != "attack" or _shade <= 12):                # the blow that he slipped through hits the floor behind him
		_missed = false
		var where := position + Vector2(facing * size.y * 1.05, 0.0)
		for side: float in [-1.0, 1.0]:
			ActJuice.dust(where + Vector2(side * 8.0, 0.0), side)
			ActJuice.dust(where + Vector2(side * 22.0, 0.0), side)
		ActJuice.shake(0.35)
	super()
	_make_way()


## Two who stand on the floor never stand in each other: the foe gives way, only a dash goes through.
func _make_way() -> void:
	var room := get_parent() as GameRoom
	if room == null or not on_floor or st in ["dead", "fly", "down"] or not room.hero.on_floor or room.hero.st in ["dash", "dead"]:
		return
	var way := position.x - room.hero.position.x
	var lacks := (size.x + room.hero.size.x) * 0.5 + 6.0 - absf(way)
	if lacks > 0.0 and absf(position.y - room.hero.position.y) < size.y * 0.5:
		move(Vector2((signf(way) if way != 0.0 else -float(facing)) * minf(lacks, 5.0), 0.0))


## Who is down is left alone: it steps back until he has room, lowers its hammer and looks.
func _brain() -> void:
	var him := _beaten()
	if him == null:
		super()
		return
	var way := him.position.x - position.x
	_turn_to(1 if way > 0.0 else -1)
	vel.x = -signf(way) * float(data.speed) if absf(way) < him.size.y * 1.6 and on_floor and ground_ahead(-signi(roundi(way)), px(4)) else 0.0
	fall_and_move()


func _ready_to_attack() -> bool:
	return _beaten() == null and super()


func _met_by_guard() -> bool:
	var room := get_parent() as GameRoom
	return room != null and room.hero.st == "parry" and room.hero.t < room.hero.feel.parry and signf(room.hero.position.x - position.x) == facing


func _has_him() -> bool:
	var room := get_parent() as GameRoom
	return room != null and room.hero.st in ["hurt", "dead"]


func _beaten() -> GameHero:
	var room := get_parent() as GameRoom
	return room.hero if room != null and room.hero.st == "dead" else null


func state() -> Dictionary:
	var s := super()
	if st == "move" and absf(vel.x) < 0.1 and _beaten() != null and shows("rests"):
		s.merge({"clip": "rests", "phase": "loop", "t": round_at("rests", steps, 90.0)}, true)
	elif st == "stun":                                              # bent until the next blow is there
		s.t = float(s.t) * 0.7
		if _answer != "" and shows(_answer):
			s.clip = _answer
	elif st == "attack" and _shade > 12 and shows("just_over"):     # he shoots through below it: a hand's breadth over his hair
		s.merge({"clip": "just_over", "phase": "stun", "t": 1.0 - (_shade - 12) / 8.0}, true)
	elif st == "attack" and ActStep.left() > 0 and _has_him() and shows("just_over"):      # it hit: the world stands still with the hammer at his ribs
		s.merge({"clip": "into_him", "phase": "stun", "t": 0.0}, true)
	elif st == "attack" and _met_by_guard():                        # the blade is there before the hammer is down
		s.merge({"phase": "startup", "t": 0.95}, true)
	elif st == "dizzy" and _struck < 14:                            # it reels, and still feels each blow
		s.merge({"clip": _answer if _answer != "" and shows(_answer) else picture_of("hit_mid"), "phase": "stun", "t": _struck / 14.0}, true)
	elif st == "dizzy" and open_left == 0 and t < MET and shows("met_blow"):
		s.merge({"clip": "met_blow", "phase": "stun", "t": t / float(MET)}, true)
	if not shows(s.clip):                               # a kind whose move the pictures lack (a flyer's dive) strikes with the blow they have
		s.clip = "hook"
	return s


## `who`: a name of game/cast.json; "": the foe of GameData.FOE.
static func make_at(place_: Vector2, who: String = "") -> GameFoe:
	var f := GameFoe.new()
	var added: Dictionary = GameCast.of("foes").get(who, {})
	var kind_: String = added.get("kind", GameData.FOE.kind)
	f.setup(kind_, KINDS[kind_])
	f.scaled(GameData.feel().tall())                       # the kinds are written for small heroes: now for ours
	var own: Dictionary = GameData.FOE.duplicate(true)      # and our own numbers in px of this picture
	if kind_ != GameData.FOE.kind:                         # another kind keeps its own way of fighting
		own = {"size": own.size, "hp": own.hp, "touch": own.touch, "material": own.material}
	f.setup(f.kind, f.data.merged(own, true).merged(GameCast.typed(added.get("data", {})), true))
	f.set_meta("who", who)
	SprSkin.wear(f, SprSheet.open("res://art/" + (who if who != "" else "foe")))
	f._swing = FxTrail.new()
	f._swing.colours = FxStyle.ramp(LIGHT)
	f._swing.top_level = true                               # it lies in the room where the hammer went, and does not walk with him
	f.add_child(f._swing)
	SndLayers.listen(f, {"as": "foe"})
	f.position = place_
	f.died.connect(func(_foe: ActFoe) -> void:
		ActStep.freeze(10)
		ActJuice.shake(0.5))
	return f

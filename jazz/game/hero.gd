class_name GameHero
extends ActHero
## The hero. Moves and fights by GameData (rules: kit/action), looks like hero_body.gd baked into art/hero. Everything one sees and hears of it is one
## line each: skin, feel, sound, music. They listen to what the hero tells (signal moved) and never change a rule. A rule of your own goes in here.
##
## His own rule: the last moment pays. A blow turned away (guard tapped just before it lands: ActFeel.parry steps), or dashed through while it is there,
## gives him an EDGE: his next blow hits harder, and the time goes slowly for a moment. Numbers: GameData.EDGE.

var arm: GameArm                      # what he holds
var there: bool = false               # has reached the goal: nothing hurts any more
var edge: int = 0                     ## steps in which his next blow hits harder
var _gold := Node2D.new()             # a line of gold round him while he has the edge
var _ring: int = 0                    # steps that one still sees how he turned the blow away
var _slipped: bool = false            # this dash went through a blow already
var _past: Node2D = null              # whose blow it was
var _braked: int = -1                 # steps since he turned round to it, in the dash still
var _framed: int = 0                  # steps in which the picture still holds him and the one he slipped past
var _golden: bool = false             # the blow that spends the edge
var _down_for: int = 0
var _slides: float = 0.0              # px that a blow still pushes him to where it lands
var _calls: int = 0                   # steps in which the name of his own blow stands over him
var _says := Node2D.new()
var _there_for: int = 0               # steps in which he has stood in the light
var row: String = ""                  ## the light and heavy blows of the row he is in: "LLH" (combos.gd)
var fury_wait: int = 0                ## steps until down + V is his again (only who has magic)
var low: bool = false                 ## under the blow, not back from it (state "weave")
var _ducked: bool = false              # a blow went past him in this weave
var _holding: int = 0                  # steps that X is held
var _drawn: bool = false               # the drawn cut has all its force
var _wheeled: bool = false             # once in a jump
var guard: int = GameCombos.GUARD.holds      ## blows that his held guard still stops
var _named: String = ""               # what is called out over his head
var _guard_back: int = 0
var _since_tap: int = 999             # steps since the guard went up last
var _window: int = 0                  # steps in which this guard throws a blow back
var _held_blow: int = 0               # steps in which one still sees a blow on his held guard
var _was_held: bool = false            # the guard is up longer than its first moment
var _met: Vector2 = Vector2.ZERO       # where his last blow hit
var _told: String = ""                # the row whose name was called out in this blow


## How each row of light and heavy went that hit to its end: for the game, for tests, for a list on the screen.
signal combo_done(name: String, row: String)


func _init() -> void:
	super()
	set_feel(GameData.feel())
	SprSkin.wear(self, SprSheet.open(GameCast.sheet()))
	arm = GameArm.give(self, GameCast.weapon())             # what he holds: game/arms.json
	FxFeel.wear(self, FxStyle.from(GameData.FEEL))         # light of the blade, sparks, dust, after-images, squash, camera
	SndLayers.listen(self, GameArmory.voice({}))           # steps, jumps, blows, landings
	SndBand.listen(self)                                   # the music rises with the fight
	parried.connect(_turned)
	GameMagic.wear(self)                                   # light and shadow of the two blades that have it: magic.gd
	_gold.show_behind_parent = true
	_gold.material = ShaderMaterial.new()
	(_gold.material as ShaderMaterial).shader = preload("res://kit/feel/fx_flat.gdshader")
	(_gold.material as ShaderMaterial).set_shader_parameter("rows", 1.0)
	_gold.draw.connect(_draw_gold)
	add_child(_gold)
	_says.z_index = 30
	_says.draw.connect(_draw_call)
	add_child(_says)


## The tip is that of what he holds: the light of the blade ends there.
func look_points() -> Dictionary:
	var p := super()
	if p.has("tip") and arm != null and arm.reach() > 0.0:
		p.tip = arm.tip()
	var limb: Array = GameCombos.LIMB.get(attack.name, GameArts.LIMB.get(attack.name, [])) if st == "attack" and attack != null else []
	if not limb.is_empty() and p.has(limb[0]):                # a kick: the light goes with the foot
		p.tip = p[limb[0]]
		p.base = p[limb[1]]
	return p


## His weapon has a pace, a reach and a row of blows of its own: armory.gd.
func set_feel(f: ActFeel) -> void:
	GameArmory.fit(f, GameCast.weapon())
	var own: Dictionary = GameCast.typed(GameCast.of("heroes").get(GameCast.playing, {}).get("data", {}))
	for key: String in own:
		if key in f:
			f.set(key, own[key])
	GameCombos.fit(f)
	GameArts.fit(f)
	super(f)


## For the motion viewer: his weapon is a node of its own, and belongs to his body.
func look_held() -> Array:
	return [arm, arm.top] if arm != null else []


func look_points_bare() -> Dictionary:
	return super.look_points()


func show_picture() -> void:
	super()
	if arm != null:
		arm.follow()


func take(hit: Dictionary) -> String:
	if there:
		return "miss"
	if st == "weave" and t < GameArts.WEAVE.safe and hit.get("kind", "") != "spikes":
		_slipped_under(hit)
		return "miss"
	if st == "attack" and attack.name == "run_through":        # nobody comes between them
		return "miss"
	if st == "parry":
		var side := signf(((hit.from as Node2D).position.x if is_instance_valid(hit.get("from")) and hit.from is Node2D else position.x - int(hit.get("dir", -facing))) - position.x)
		if t >= _window and held & ActInput.SPECIAL != 0 and not hit.get("pierces_guard", false) and side != -facing:
			return _stop(hit)
		if t >= _window:
			t = maxi(t, feel.parry)            # the moment is over
	var before := st
	var answer := super(hit)
	if answer == "miss" and before == "dash" and hit.get("kind", "") != "spikes" and not _slipped:
		_slipped = true
		_past = hit.get("from") as Node2D if is_instance_valid(hit.get("from")) else null
		if _past != null and _past.has_method("passed_by"):
			_past.call("passed_by")
		ActStep.freeze(4)
		_gain(22, 0.45)
		tell("slip", {"at": hit.get("at", middle())})
	if answer == "hit":
		_to_the_blow(hit)
	if answer == "hit" and hp <= 0:              # the last one: the world holds its breath, and he flies clear of whoever it was
		var side := int(hit.get("dir", -facing))
		vel = Vector2(side * size.x * 0.24, -size.y * 0.075)
		_flash = 12
		ActStep.freeze(16)
		ActStep.slow(34, 0.45)
	return answer


## His held guard stops a blow: it pushes him back and costs one of his holds. Without any it breaks.
func _stop(hit: Dictionary) -> String:
	guard -= 1
	_guard_back = GameCombos.GUARD.back
	_held_blow = 14
	vel.x = int(hit.get("dir", -facing)) * GameCombos.GUARD.push
	hurt.safe = 10
	ActStep.freeze(4)
	var where := position + Vector2(facing * size.x * 0.8, -size.y * 0.8)
	ActJuice.burst(where, 6, GameData.COLOURS.soft)
	tell("hit", {"move": "held", "weight": 2, "at": where, "push": Vector2(-facing, 0), "result": "parry", "other": hit.get("from"), "combo": 1})
	if guard <= 0:                         # broken: he stands open
		guard = GameCombos.GUARD.holds
		ActJuice.shake(0.4)
		_call("GUARD BROKEN")
		go("hurt")
		on_floor = true
		vel = Vector2(-facing * GameCombos.GUARD.push * 0.8, 0.0)
		hurt.safe = 0
	return "parry"


## Held longer than the moment in which a blow is thrown back, the guard stays up until he lets go, strikes, or dashes out of it.
func _parry() -> void:
	if t < feel.parry or held & ActInput.SPECIAL == 0 or not on_floor:
		if t >= feel.parry and _was_held:
			_was_held = false
			return go("stand" if on_floor else "air")
		return super()
	_was_held = true
	t = feel.parry
	vel.x = move_toward(vel.x, 0.0, 0.5)
	move(Vector2(vel.x, 0.0))
	if stick.x != 0:
		facing = stick.x
	if may("weave") and stick.y != 0:
		low = stick.y > 0
		_was_held = false
		return go("weave")
	if may("hands") and (buf[ActInput.ATTACK] > 0 or buf[ActInput.SHOOT] > 0):
		var who := _beside(GameArts.NEAR, true)
		if who != null and float(who.data.weight) > 0.0:
			var hand := "hip_throw" if buf[ActInput.ATTACK] > 0 else "shove"
			press(ActInput.ATTACK)
			press(ActInput.SHOOT)
			_was_held = false
			return start_attack(hand)
	if buf[ActInput.ATTACK] > 0 or buf[ActInput.SHOOT] > 0 or buf[ActInput.DASH] > 0 or buf[ActInput.JUMP] > 0:
		_was_held = false
		go("stand")


## Has he this art of arts.gd, and is it painted for whoever he looks like?
func may(art: String) -> bool:
	return art in feel.get_meta("arts", []) and shows(GameArts.ALL[art])


## The nearest foe so many body heights away, on the floor like him. ahead: only before him. what: "open" or "down", only one that is so.
func _beside(far: float, ahead: bool, what: String = "") -> GameFoe:
	var best: GameFoe = null
	for b: ActBox in ActBox.all:
		var foe := b.body as GameFoe if is_instance_valid(b) and is_instance_valid(b.body) else null
		if foe == null or foe.st == "dead" or absf(foe.position.y - position.y) > size.y * 0.5:
			continue
		var way := foe.position.x - position.x
		if ahead and way * facing < 0.0 or absf(way) > far * size.y or what == "open" and foe.open_left <= 0 or what == "down" and foe.st != "down":
			continue
		if best == null or absf(way) < absf(best.position.x - position.x):
			best = foe
	return best


func _do_state() -> void:
	match st:
		"weave": _weave()
		"sheath": _sheath()
		_: super()


## Under the blow or back from it, his feet where they are.
func _weave() -> void:
	vel.x = facing * GameArts.WEAVE.go * (1.0 if low else -0.5) if t < GameArts.WEAVE.free else move_toward(vel.x, 0.0, 0.3)
	move(Vector2(vel.x, 0.0))
	if not on_floor:
		return go("air")
	if t >= GameArts.WEAVE.steps or t >= GameArts.WEAVE.free and (buf[ActInput.ATTACK] > 0 or buf[ActInput.SHOOT] > 0 or buf[ActInput.DASH] > 0 or buf[ActInput.JUMP] > 0):
		go("stand")


func _slipped_under(hit: Dictionary) -> void:
	if _ducked:                            # the same blow, one step later
		return
	_ducked = true
	var from := hit.get("from") as Node2D if is_instance_valid(hit.get("from")) else null
	if from != null and from.has_method("passed_by"):
		from.call("passed_by")
	if from != null and from.has_method("lose_balance"):
		from.call("lose_balance", GameArts.BALANCE.slipped)
	ActStep.freeze(4)
	_gain(16, 0.45)
	tell("slip", {"at": hit.get("at", middle())})


## Low, the blade behind him: as long as X is held. A glint says that it has all its force.
func _sheath() -> void:
	vel.x = _low_pace()
	move(Vector2(vel.x, 0.0))
	if stick.x != 0:
		facing = stick.x
	if not on_floor:
		return go("air")
	if t == GameArts.SHEATH.full:
		var light: Array = GameArmory.style(arm.id).get("light", GameData.FEEL.blade)
		ActJuice.burst(position + Vector2(-facing * size.x * 0.7, -size.y * 0.55), 7, FxStyle.ramp(light)[4])
		ActStep.freeze(2)
		_flash = 4
	if buf[ActInput.DASH] > 0 or buf[ActInput.JUMP] > 0 or buf[ActInput.SPECIAL] > 0:
		return go("stand")
	if held & ActInput.ATTACK == 0:
		if t < GameArts.SHEATH.least:
			return go("stand")
		_drawn = t >= GameArts.SHEATH.full
		start_attack("draw_cut")


## With the blade behind him he comes to a stand. Who runs by himself (runner.gd) runs on.
func _low_pace() -> float:
	return move_toward(vel.x, 0.0, 0.5)


## The arts that begin with a blow: the end of whoever stands open, a fist to whoever lies there, the wheel in the air. True: that was one.
func _try_art(heavy: bool) -> bool:
	if not (can("attack") or st == "attack" and connected and attack.allows("next", t, connected)):
		return false
	var art := ""
	var who: GameFoe = _beside(GameArts.BALANCE.reach, false, "open") if on_floor and may("end") else null
	if who != null:
		art = "run_through"
	elif heavy and on_floor and stick.y == 0 and may("fist"):
		who = _beside(1.3, true, "down")
		art = "ground_fist" if who != null else ""
	elif heavy and not on_floor and not _wheeled and may("wheel"):
		art = "wheel_kick"
		_wheeled = true
	if art == "":
		return false
	press(ActInput.SHOOT)
	press(ActInput.ATTACK)
	row = ""
	start_attack(art)
	if who != null:
		facing = 1 if who.position.x >= position.x else -1
	if art == "run_through":
		who.held_open()
		_call(GameArts.NAMES.run_through)
		ActStep.slow(26, 0.42)
	elif art == "ground_fist":
		who.hurt.safe = 0
	return true


## Whoever only taps and taps has less and less of a moment.
func go(to: String) -> void:
	if to == "weave":
		_ducked = false
	if to == "parry":
		_window = GameCombos.GUARD.late if _since_tap < GameCombos.GUARD.quick else feel.parry
		_since_tap = 0
		_was_held = false
	super(to)


func _call(what: String) -> void:
	_named = what
	_calls = 54


## Light and heavy: what comes next stands in combos.gd. Everything else - up, down, dash, in the air, the row of the weapon - as in the kit.
func _try_attack() -> void:
	if st != "attack" and chain_left <= 0:
		row = ""
	var heavy: bool = buf[ActInput.SHOOT] > 0 and (feel.has_meta("combos") or not on_floor and may("wheel"))
	var light: bool = buf[ActInput.ATTACK] > 0
	if not heavy and not light:
		return
	if feel.has_meta("arts") and armed == "" and _try_art(heavy):
		return
	if heavy and on_floor and stick.y > 0 and fury_wait == 0 and feel.attacks.has("fury") and (can("attack") or st == "attack" and connected):
		press(ActInput.SHOOT)
		row = ""
		fury_wait = GameArmory.REST
		start_attack("fury")
		_call(GameArmory.FURIES[arm.id])
		ActStep.slow(10, 0.5)
		return
	var plain := on_floor and st in ["stand", "crouch", "attack"] and (heavy or stick.y == 0)
	if not plain or not feel.has_meta("combos") or armed != "":
		row = ""
		return super()
	var then := GameCombos.next(row, "H" if heavy else "L")
	if then.has("blow"):
		if st == "attack" and not (attack.allows("next", t, connected) or connected and t >= attack.startup + attack.active):      # also after a blow that ends the row of a weapon
			return
		if st != "attack" and not can("attack"):
			return
		press(ActInput.SHOOT if heavy else ActInput.ATTACK)
		start_attack(then.blow)
		row = then.row
		chain_left = feel.chain_wait
		return
	if heavy:
		if st != "attack" and can("attack"):      # the row is over: a new one
			row = ""
			_try_attack()
		return
	if row != "" and row.trim_prefix("L").trim_prefix("L").trim_prefix("L") != "":      # light after the end of a mixed row
		if st == "attack":
			return
		row = ""
		chain_i = 0
	var was := attack
	var at := t
	super()
	if st == "attack" and (attack != was or t < at):
		row = "L".repeat(clampi(chain_i, 1, 3))


func tell(what: String, how: Dictionary = {}) -> void:
	if what == "hit" and how.has("at"):
		_met = how.at
	super(what, how)


## The last blow of a row hit: its name, once.
func _row_done() -> void:
	if st != "attack" or not connected or _told == row or not GameCombos.ROWS.has(row) or not GameCombos.ROWS[row].has("name"):
		return
	if row == "LLL" and chain_i < feel.chain.size():
		return
	_told = row
	combo_done.emit(GameCombos.ROWS[row].name, row)
	_call(GameCombos.ROWS[row].name)
	var light: Array = GameArmory.style(arm.id).get("light", GameData.FEEL.blade)
	GameImpact.burst(self, _met, Vector2(facing, -0.25 if attack.launch > 5.0 else -0.05), FxStyle.ramp(light), 1.0 if row.length() < 3 else 1.3)


## Whoever is struck is where the head of the hammer lands, not in the arms of the one who swings it.
func _to_the_blow(hit: Dictionary) -> void:
	var from := hit.get("from") as Node2D if is_instance_valid(hit.get("from")) else null
	if from == null or hit.get("kind", "") in ["shot", "touch"]:
		return
	var side := int(hit.get("dir", -facing))
	var lacks := size.y * 0.92 - (position.x - from.position.x) * side
	if lacks > 0.0:
		_slides = side * minf(lacks, size.y * 0.6)


## He is pushed there in some steps, also while the world holds its breath. In one he would leap.
func _physics_process(delta: float) -> void:
	super(delta)
	if _slides != 0.0:
		var now := clampf(_slides, -6.0, 6.0)
		_slides = move_toward(_slides, 0.0, 6.0)
		move(Vector2(now, 0.0))


func _turned(from: Node) -> void:
	_ring = 18
	vel.x = -facing * size.x * 0.2         # it pushes him back a little
	hurt.safe = 0                          # nothing happened to him: he does not flicker
	_gain(10, 0.5)
	if from != null and from.has_method("lose_balance"):
		from.call("lose_balance", GameArts.BALANCE.turned)
	var where := position + Vector2(facing * size.x * 0.95, -size.y * 1.05)      # where hammer and blade meet
	var feel_ := FxFeel.of(self)
	if feel_ != null:                      # metal on metal: as great a star as a heavy blow has
		feel_.contact.strike(where, Vector2(facing, -0.6).normalized(), 4, feel_.style.guard, feel_.much("star"), feel_.much("spark"))
	tell("hit", {"move": "turned", "weight": 3, "at": where, "push": Vector2(facing, -0.3).normalized(), "result": "parry", "other": from, "combo": 1})


func _gain(steps_: int, slowly: float) -> void:
	edge = GameData.EDGE.steps
	ActStep.slow(steps_, slowly)


## The blow after it: once, and one weight heavier.
func start_attack(attack_name: String) -> void:
	super(attack_name)
	_told = ""
	if attack_name == "sign":
		_call(GameArmory.SIGNS[arm.id].call)
		ActJuice.burst(position + Vector2(0, -size.y * 0.5), 8, FxStyle.ramp(GameArmory.style(arm.id).get("light", GameData.FEEL.blade))[3])
		ActStep.slow(8, 0.6)
	if attack_name == "draw_cut" and _drawn:
		attack = attack.duplicate() as ActAttack
		attack.damage = ceili(attack.damage * GameArts.SHEATH.damage)
		attack.weight = ActWeight.FINISHER
		_call(GameArts.NAMES.draw_cut)
	_drawn = false
	_golden = edge > 0
	if edge > 0:
		edge = 0
		attack = attack.duplicate() as ActAttack
		attack.freeze = ActWeight.freeze(mini(attack.felt() + 1, ActWeight.FINISHER)) + 3
		attack.damage = ceili(attack.damage * GameData.EDGE.damage)
		attack.weight = mini(attack.felt() + 1, ActWeight.FINISHER)
		if on_floor and attack_name in feel.chain:         # with both hands from above, and it throws whoever it hits
			attack.clip = "sword_3"
			attack.knock = maxf(attack.knock, GameData.EDGE.knock)
			attack.launch = maxf(attack.launch, GameData.EDGE.launch)


func _step() -> void:
	edge = maxi(edge - 1, 0)
	_ring = maxi(_ring - 1, 0)
	_calls = maxi(_calls - 1, 0)
	_since_tap += 1
	fury_wait = maxi(fury_wait - 1, 0)
	_wheeled = _wheeled and not on_floor
	_holding = _holding + 1 if held & ActInput.ATTACK else 0
	if _holding >= GameArts.SHEATH.held and on_floor and may("draw") and armed == "" and stick.y == 0 and (st == "stand" or st == "attack" and attack.name in feel.chain and t >= attack.startup + attack.active + 2):
		_holding = 0
		buf[ActInput.ATTACK] = 0
		row = ""
		go("sheath")
	_held_blow = maxi(_held_blow - 1, 0)
	_guard_back = maxi(_guard_back - 1, 0)
	if _guard_back == 0 and guard < GameCombos.GUARD.holds:
		guard += 1
		_guard_back = GameCombos.GUARD.back / 2
	_says.queue_redraw()
	_there_for = _there_for + 1 if there and on_floor else 0
	_golden = _golden and st == "attack"
	_down_for = _down_for + 1 if st == "dead" else 0
	var before := st
	super()
	_row_done()
	_brake(before)
	_frame_both()
	if there and on_floor:                                     # beside the flame, never before it
		var room := get_parent() as GameRoom
		var place := room.goal.x + (1.0 if position.x >= room.goal.x else -1.0) * size.x * 1.1
		move(Vector2(clampf(place - position.x, -2.0, 2.0), 0.0))
	var feels := FxFeel.of(self)
	if feels != null:
		var light: Array = GameArmory.style(arm.id).get("light", [])
		feels.trail.colours = FxStyle.ramp(GameData.EDGE.light if _golden else light) if _golden or not light.is_empty() else feels.style.blade
	if st == "attack" and attack.name == "sign":
		_sign()
	if st == "attack" and on_floor and t == attack.startup + 1 and GameArmory.style(arm.id).get("ground", false) and attack.clip in ["sword_3", "sword_2"]:
		_heavy_head()


## His own blow: its name over his head, light on him while he winds up, and what it sends off.
func _sign() -> void:
	var sign: Dictionary = GameArmory.SIGNS[arm.id]
	if t == attack.startup + 1 and sign.has("wave"):
		GameWave.send(self, sign.wave)


## It comes down: the floor shakes, dust goes off to both sides, and light runs over the stones.
func _heavy_head() -> void:
	var where := Vector2(position.x + facing * arm.reach() * 0.9, position.y)
	for side: float in [-1.0, 1.0]:
		for far: float in [6.0, 22.0, 40.0]:
			ActJuice.dust(where + Vector2(side * far, 0.0), side)
	ActJuice.shake(0.3)


## While he slips past somebody and strikes back, the picture holds both.
func _frame_both() -> void:
	var camera := ActWorld.camera as ActCamera
	if camera == null:
		return
	if _slipped and is_instance_valid(_past):
		camera.compose((position + _past.position) * 0.5, Vector2(0.5, 0.72), 10)
		_framed = 34
	elif _framed > 0:
		_framed -= 1
		if _framed == 0:
			camera.let_go(24)


## Past the blow he turns round while he still slides: whoever struck stands before his blade.
func _brake(before: String) -> void:
	if st == "dash" and _slipped:
		if _braked >= 0:
			_braked += 1
		elif is_instance_valid(_past) and (position.x - _past.position.x) * dash_dir > size.x * 1.6 and t >= 9 and stick.x != dash_dir:
			_braked = 0
			dash_len = mini(dash_len, t + 9)       # no further than he has to
		return
	if before == "dash" and _braked >= 0 and st in ["stand", "attack"]:
		facing = -dash_dir
	if st != "dash":
		_slipped = false
		_braked = -1


func state() -> Dictionary:
	var s := super()
	if _braked >= 0 and st == "dash" and shows("slip_past"):
		s.merge({"clip": "slip_past", "phase": "active", "t": minf(_braked / 11.0, 1.0), "facing": -dash_dir}, true)
	elif st == "dead" and shows("flung_down"):
		s.merge({"clip": "flung_down", "phase": "stun", "t": minf(_down_for / 84.0, 1.0)}, true)
	elif there and on_floor and shows("lift_light"):
		var up := _there_for < 48
		s.merge({"clip": "lift_light" if up else "in_light", "phase": "active" if up else "loop", "t": _there_for / 48.0 if up else round_at("in_light", steps, 90.0)}, true)
	elif st == "attack" and attack.name == "fury" and s.phase == "active":
		var part: float = float(s.t) * GameArmory.FURY.size()
		s.merge({"clip": GameArmory.FURY[mini(int(part), GameArmory.FURY.size() - 1)], "t": fmod(part, 1.0)}, true)
	elif st == "attack" and attack.name == "sign" and arm.id == "twins" and s.phase == "active":      # five cuts, each a picture of its own
		var part: float = float(s.t) * 5.0
		s.merge({"clip": ["flick_1", "flick_2", "mow", "flick_2", "flick_1"][mini(int(part), 4)], "t": fmod(part, 1.0)}, true)
	elif st == "weave":
		s.merge({"clip": "duck_under" if low else "lean_back", "phase": "active", "t": minf(t / float(GameArts.WEAVE.steps - 1), 1.0)}, true)
	elif st == "sheath":
		s.merge({"clip": "sheathed", "phase": "loop", "t": round_at("sheathed", steps, 50.0)}, true)
	elif st == "parry" and (_was_held or _held_blow > 0) and shows("hold_guard"):
		s.merge({"clip": "held_blow", "phase": "stun", "t": 1.0 - _held_blow / 14.0} if _held_blow > 0 else {"clip": "hold_guard", "phase": "loop", "t": round_at("hold_guard", steps, 60.0)}, true)
	elif st == "parry" and shows("turn_away"):
		s.merge({"clip": "turn_away", "phase": "active" if t < feel.parry else "recovery", "t": clampf(t / float(feel.parry) if t < feel.parry else (t - feel.parry) / float(feel.parry_recovery), 0.0, 1.0)}, true)
	elif _ring > 0 and st == "stand" and stick.x == 0 and shows("turned"):
		s.merge({"clip": "turned", "phase": "active", "t": 1.0 - _ring / 18.0}, true)
	if get("glad") == true and (s.clip in ["idle", "land"] or _there_for > 66) and shows("cheer"):      # in Remi Studio he can dance: when the light is his
		s.merge({"clip": "cheer", "phase": "loop", "t": round_at("cheer", steps, 100.0)}, true)
	return s


## Also while the time stands still: his picture trembles on then.
func _process(_delta: float) -> void:
	_gold.queue_redraw()


func _draw_gold() -> void:
	if not skin is SprSkin:
		return
	if edge <= 0 and not _golden:
		return
	var s: Dictionary = (skin as SprSkin).shown
	_gold.draw_set_transform_matrix((skin as SprSkin).transform)        # as he is pressed and pushed
	for off: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		(skin as SprSkin).sheet.draw(_gold, s.clip, s.phase, s.t, off, s.facing < 0, GameData.COLOURS.goal)


func _draw_call() -> void:
	if _calls > 0:
		var light: PackedColorArray = FxStyle.ramp(GameArmory.style(arm.id).get("light", GameData.FEEL.blade))
		_says.scale = Vector2(2, 2)
		ActText.write(_says, Vector2(0, roundf((-size.y * 1.72 - minf(54 - _calls, 8)) * 0.5)), _named, light[4] if _calls > 46 else light[3], true)

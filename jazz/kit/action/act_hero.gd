class_name ActHero
extends ActHeroMove
## The hero of a 2D action game: ActHeroMove for the legs, and here blades, guns, health, parry and what a hit does to it.
##   var hero := ActHero.new(); hero.feel = ActFeel.preset("blade"); view.world.add_child(hero); hero.place(map.spawn("P"))
##   var art := SprSheet.open("res://art/hero"); hero.wears(art)      once; then show it by s = hero.state() in every step:
##   art.show_on(sprite, s.clip, s.phase, s.t, s.facing < 0)          sound, dust and light listen to the signal moved (chapter 36)

signal attacked(attack_name: String)
signal connected_hit(attack_name: String, result: String)
signal shot(charged: bool)
signal was_hurt(damage: int)
signal healed(amount: int)
signal parried(attacker: Node)
signal died

const SHOOT_POSE: int = 16             # steps the arm stays up after a shot
const GUN_KEYS: Array[String] = ["every", "max", "auto", "charge", "charged"]   # about the gun, not about its shots
const COMBO_WAIT: int = 50             # steps without a hit after which a new row of hits begins
const SEARCH: int = 600                # places looked at for a floor when the last safe one is taken

var hp: int = 1
var hurt: ActBox
var attack: ActAttack = null
var connected: bool = false            # this attack has hit something
var chain_i: int = 0
var chain_left: int = 0
var armed: String = ""                 # the attack that comes next, whatever way he presses: a meter is full, the story wants it. "": the one he asks for
var combo: int = 0                     # blows and shots that hit, one after the other; being hurt ends the row
var combo_left: int = 0
var lost: int = 0                      # health that hitting back can still return
var regain_left: int = 0
var gun_wait: int = 0
var charge: int = 0
var shoot_t: int = 0
var aim: Vector2 = Vector2.RIGHT
var god: bool = false                  # training: is hit, loses nothing
var spike_damage: int = 4
var fall_damage: int = 4
var safe_ground: Vector2 = Vector2.ZERO
var colours: Dictionary = ActDoll.COLOURS.duplicate()
var _done: Dictionary = {}
var _air_attack: bool = false
var _spring: float = 0.0               # px a step up in the next step
var _flash: int = 0
var _parts: int = 0


func _init() -> void:
	super()
	hurt = ActBox.make(self, ActBox.HERO, take, Vector2i(2, 2))
	add_child(hurt)
	squashed.connect(_out_of_the_world)
	fell_out.connect(_out_of_the_world)
	hp = feel.max_hp


func _enter_tree() -> void:
	super()
	ActWorld.hero = self


func _exit_tree() -> void:
	super()
	if ActWorld.hero == self:
		ActWorld.hero = null


func set_feel(f: ActFeel) -> void:
	super(f)
	hp = f.max_hp
	attack = null


func place(at: Vector2) -> void:
	super(at)
	safe_ground = position


## Back to life at a place, with all health.
func revive(at: Vector2) -> void:
	hp = feel.max_hp
	lost = 0
	vel = Vector2.ZERO
	attack = null
	_spring = 0.0
	go("air")
	place(at)
	hurt.safe = feel.safe_steps


func can(action: String) -> bool:
	if st == "attack":
		return feel.has(action) and attack.allows(action, t, connected)
	return super(action)


func go(to: String) -> void:
	if st == "attack" and to != "attack":
		attack = null
		chain_left = feel.chain_wait
	super(to)


func _step() -> void:
	chain_left = maxi(chain_left - 1, 0)
	gun_wait = maxi(gun_wait - 1, 0)
	shoot_t = maxi(shoot_t - 1, 0)
	_flash = maxi(_flash - 1, 0)
	regain_left = maxi(regain_left - 1, 0)
	combo_left = maxi(combo_left - 1, 0)
	if regain_left == 0:
		lost = 0
	if _spring > 0.0:
		_spring_up()
	super()
	if st == "dead":
		return
	if on_floor and st == "stand" and t > 8 and ActWorld.solid(Rect2i(box().position.x, box().end.y, size.x, 1)) and ground_ahead(1, 8) and ground_ahead(-1, 8) \
			and not ActWorld.in_the_way(box().grow(1)):
		safe_ground = position
	if hurt.safe <= 0 and ActWorld.spikes(hurt.rect()):
		take({"damage": spike_damage, "dir": -facing, "kind": "spikes", "pierces_guard": true})


func _try_actions() -> void:
	if st == "dead":
		return
	if feel.parry > 0 and on_floor and can("parry") and press(ActInput.SPECIAL):
		go("parry")
	_try_attack()
	if _follows() and held & ActInput.JUMP:
		buf[ActInput.JUMP] = maxi(buf[ActInput.JUMP], 1)      # held is enough
	super()
	_try_shoot()


## A launcher that hit lets him go up behind.
func _follows() -> bool:
	return attack != null and attack.follow > 0.0 and connected and on_floor


func jump(height: float, kind: String) -> void:
	var up := attack.follow if _follows() else 0.0
	super(up if up > 0.0 else height, kind)
	_cut = _cut and up <= 0.0


func _do_state() -> void:
	match st:
		"attack":
			if t == attack.startup:
				tell("swing", {"move": attack.name, "weight": attack.felt()})
			_attack()
		"parry": _parry()
		"hurt": _helpless()
		"dead": _helpless()
		_: super()


func _try_attack() -> void:
	if buf[ActInput.ATTACK] <= 0 or feel.attacks.is_empty():
		return
	if armed != "":
		if can("attack") or (st == "attack" and attack.name != armed and attack.opens(t, connected)):
			start_attack(armed)
		return
	var way := ""
	if st == "dash" and on_floor:
		way = "dash"
	elif stick.y != 0:
		way = ("up" if stick.y < 0 else "crouch") if on_floor else ("air_up" if stick.y < 0 else "air_down")
	var special: String = feel.specials.get(way, "")
	if special != "" and not feel.has(special):
		special = ""
	if st == "attack":
		if special != "" and (attack.allows(way, t, connected) or attack.allows(special, t, connected)):
			start_attack(special)
			return
		if not attack.allows("next", t, connected):
			return
	elif not can("attack"):
		return
	if special != "":
		start_attack(special)
		return
	var list := feel.chain if on_floor else feel.air_chain
	if chain_left <= 0 and st != "attack":
		chain_i = 0
	if chain_i >= list.size():
		if st == "attack":
			return                    # the chain is over: wait for its end
		chain_i = 0
	if list.is_empty() or not feel.has(list[chain_i]):
		return
	var next := chain_i + 1
	start_attack(list[chain_i])
	chain_i = next


func start_attack(attack_name: String) -> void:
	press(ActInput.ATTACK)
	if stick.x != 0 and st != "wall":
		facing = stick.x
	if st == "wall":
		facing = -wall_side
	go("attack")
	attack = feel.attacks[attack_name]
	connected = false
	chain_i = 0
	_done = {}
	_parts = 0
	_air_attack = not on_floor
	attacked.emit(attack_name)
	tell("wind", {"move": attack_name, "weight": attack.felt(), "startup": attack.startup})


func _attack() -> void:
	var busy := t < attack.startup + attack.active
	var down := vel.y
	var staged := attack.stage != Vector2.ZERO and t < attack.startup and _take_stage()
	if staged:
		pass
	elif attack.slam > 0.0 and not on_floor:
		vel = Vector2(_over(), 0.0) if t < attack.startup else Vector2(0.0, attack.slam)
	elif on_floor:
		vel = Vector2(_lunge(busy), 0.0)
	else:
		if t == attack.startup and attack.hop > 0.0:
			vel.y = -attack.hop
		_steer()
		if attack.still and busy:
			vel = Vector2.ZERO
			_fresh = false
		elif attack.hang and busy:
			vel.y = clampf(vel.y, -1.5 * feel.tall(), 0.6 * feel.tall())
			_fresh = false
		else:
			_fall()
		down = vel.y
	move(vel)
	if attack.is_active(t):
		_hit_with(attack.box_at(t, position, facing))
		if st != "attack":
			return
	if _air_attack and on_floor and not staged:
		if attack.slam > 0.0 and t < attack.startup + attack.active:
			t = attack.startup + attack.active - 1
			_slam_down()
		elif attack.slam <= 0.0:
			_land(down)
			return
		_air_attack = false
	if t >= attack.length() - 1:
		go("stand" if on_floor else "air")


## Everybody will look at this blow: while he winds up the two come to stand as ActAttack.stage says. He goes there; the foe only rises off its
## floor, and goes back when he has a wall behind him. False: there is nobody.
func _take_stage() -> bool:
	var foe := _nearest_foe(attack.stage.x * 3.0)
	if foe == null:
		return false
	if t == 0 and (foe.position.x - position.x) * facing < 0.0:
		facing = -facing
	var data: Variant = foe.get("data")
	var light: bool = data is Dictionary and float(data.get("weight", 1.0)) > 0.0
	if light:
		foe.vel = Vector2.ZERO
		if ActWorld.solid(Rect2i(Vector2i(foe.position), Vector2i(1, int(attack.stage.y)))):
			foe.pushed(Vector2i(0, -ceili(attack.stage.y / attack.startup) - 1))
	vel = (foe.position - Vector2(attack.stage.x * facing, 0) - position) / (attack.startup - t)
	if light and vel.x * facing < 0.0 and wall_near(-facing, ceili(absf(vel.x))):
		foe.pushed(Vector2i(ceili(absf(vel.x)) * facing, 0))
	on_floor = false
	return true


## The nearest foe within `reach` px on all sides; one behind him counts as twice as far.
func _nearest_foe(reach: float) -> ActBody:
	var best: ActBody = null
	for b: ActBox in ActBox.all:
		if b.team == ActBox.HERO or not b.on:
			continue
		var way := b.body.position - position
		var far := maxf(absf(way.x) * (1.0 if way.x * facing >= 0.0 else 2.0), absf(way.y))
		if far <= reach:
			reach = far
			best = b.body
	return best


## Forward with a blow: up to the foe before him and not into it, if ActFeel.apart says so. Too near he steps back: his blade needs the room.
func _lunge(busy: bool) -> float:
	var to_go := attack.startup - t
	if attack.lunge <= 0.0 or not busy or (attack.lunge_in > 0 and to_go > attack.lunge_in):
		return _speed(vel.x, 0.0, 1, feel.stop_steps, feel.run_speed)
	if attack.lunge_in > 0 and to_go <= 0:
		return 0.0
	var foe := _foe_ahead(box().end.y) if feel.apart >= 0 else Rect2i()
	return clampf(_room(foe), -attack.lunge, attack.lunge) * facing if foe.has_area() else attack.lunge * facing


## px he may still come nearer to this foe.
func _room(foe: Rect2i) -> float:
	return absf(foe.get_center().x - position.x) - (foe.size.x + size.x) * 0.5 - feel.apart


## A slam slides over the foe before him while he winds up, and comes down on it. With nobody there it goes straight down.
func _over() -> float:
	var foe := _foe_ahead(ActWorld.bottom()) if attack.lunge > 0.0 else Rect2i()
	var way := absf(foe.get_center().x - position.x) if foe.has_area() else INF
	return minf(way, attack.lunge) * facing if way <= attack.lunge * (attack.startup - t) else 0.0


## The nearest foe before him that is not above him and begins higher than `lowest`; no size: nobody.
func _foe_ahead(lowest: int) -> Rect2i:
	var best := Rect2i()
	for b: ActBox in ActBox.all:
		var r := b.rect()
		var far := (r.get_center().x - position.x) * facing
		if b.team != ActBox.HERO and b.on and far > 0.0 and r.end.y > box().position.y and r.position.y < lowest and (not best.has_area() or far < absf(best.get_center().x - position.x)):
			best = r
	return best


func _hit_with(r: Rect2i) -> void:
	var part := (t - attack.startup) * attack.hits / attack.active
	if part != _parts:                     # an attack of several hits may hit again
		_parts = part
		_done = {}
	if attack.cuts_shots and ActShots.current != null and ActShots.current.cut(ActBox.HERO, r) > 0:
		ActStep.freeze(1)
	if attack.breaks and not _done.has("walls") and ActWorld.strike_walls(r, attack.damage) > 0:
		_done["walls"] = true
		connected = true
		ActStep.freeze(2)
		ActJuice.shake(0.25)
	_answer(ActBox.strike(ActBox.HERO, r, attack.hit(self, facing).merged({"blade": blade()}), _done))


func _answer(results: Array[Dictionary]) -> void:
	if results.is_empty():
		return
	connected = true
	tell_hits(attack.name, attack.felt(), results)
	if attack.hold > 0 and not on_floor:
		vel.y = 0.0
		for r in results:
			vel.y = minf(vel.y, ((r.box as ActBox).body.position.y - position.y) / attack.hold)
		if feel.apart >= 0:               # as fast as runs out when he is there
			vel.x = facing * sqrt(2.0 * maxf(_room((results[0].box as ActBox).rect()), 0.0) * feel.run_speed / feel.air_stop)
	for r in results:
		var body_: ActBody = (r.box as ActBox).body
		if feel.apart >= 0 and on_floor and r.result == "hit" and body_ is ActFoe:
			(body_ as ActFoe).make_room(-_room((r.box as ActBox).rect()), facing)
		connected_hit.emit(attack.name, r.result)
		if r.result == "hit" and lost > 0:
			var back := mini(lost, ceili(attack.damage * feel.regain_part))
			lost -= back
			heal(back)
	if attack.bounce > 0.0 and not on_floor:
		_spring = attack.bounce


## Off the head it hit, in the step after: while the time stands still everybody sees the blow, not a jump.
func _spring_up() -> void:
	air_jumps = feel.air_jumps
	air_dashes = feel.air_dashes
	go("air")
	vel.y = -_spring
	_spring = 0.0
	_fresh = true
	_cut = false


## Says who was hit by one blow or shot. All of them carry the same number of the row.
func tell_hits(move_name: String, weight: int, results: Array[Dictionary]) -> void:
	if results.any(func(r: Dictionary) -> bool: return r.result == "hit"):
		combo = combo + 1 if combo_left > 0 else 1
		combo_left = COMBO_WAIT
	for r in results:
		tell("hit", {"move": move_name, "weight": weight, "at": r.at, "push": r.push, "result": r.result, "other": (r.box as ActBox).body, "combo": combo})


## Down with a slam it is never a light landing.
func _came_down(speed: float, weight: int) -> void:
	super(speed, maxi(weight, attack.felt()) if attack != null and attack.slam > 0.0 else weight)


func _slam_down() -> void:
	ActJuice.shake(attack.shake + 0.3)
	ActJuice.dust(position, -1.5)
	ActJuice.dust(position, 1.5)
	landed.emit(attack.slam)
	if attack.land_box.has_area():
		var r := ActAttack.turned(attack.land_box, position, facing)
		if attack.breaks:
			ActWorld.strike_walls(r, attack.damage)
		_answer(ActBox.strike(ActBox.HERO, r, attack.hit(self, facing), _done))


func _parry() -> void:
	vel = Vector2.ZERO
	move(vel)
	if t >= feel.parry + feel.parry_recovery - 1 or not on_floor:
		go("stand" if on_floor else "air")


func _helpless() -> void:
	if on_floor:
		vel.x = move_toward(vel.x, 0.0, 0.12 * feel.tall())
	_fall()
	move(vel)
	if st == "hurt" and t >= feel.hurt_steps - 1:
		go("stand" if on_floor else "air")


## Everything that hits the hero comes in here. Returns "hit", "parry" or "miss".
func take(hit: Dictionary) -> String:
	if st == "dead" or (st in ["dash", "roll", "backdash"] and t >= feel.dash_safe.x and t < feel.dash_safe.y and hit.get("kind", "") != "spikes"):
		return "miss"
	var from: Variant = hit.get("from")       # may be gone already: a shot outlives who fired it
	if st == "parry" and t < feel.parry and not hit.get("pierces_guard", false):
		go("stand")
		hurt.safe = 12
		if is_instance_valid(from) and from.has_method("stagger") and hit.get("kind") != "shot":
			from.call("stagger")
		parried.emit(from if is_instance_valid(from) else null)
		return "parry"
	var damage: int = hit.get("damage", 1)
	if not god:
		hp = maxi(hp - damage, 0)
	if feel.regain_steps > 0 and hp > 0:
		lost = damage
		regain_left = feel.regain_steps
	go("hurt" if hp > 0 else "dead")
	hurt.safe = feel.safe_steps
	_spring = 0.0
	charge = 0
	carry = false
	lock = 0
	on_floor = false
	_fresh = true
	_cut = false
	_flash = 4
	facing = -int(hit.get("dir", -facing))
	vel = Vector2(-facing * feel.hurt_knock.x, -feel.hurt_knock.y)
	combo_left = 0
	was_hurt.emit(damage)
	tell("hurt", {"damage": damage, "push": vel.normalized()})
	if hp <= 0:
		died.emit()
		tell("die")
	return "hit"


func heal(amount: int) -> void:
	var before := hp
	hp = mini(hp + amount, feel.max_hp)
	if hp > before:
		ActJuice.number(position - Vector2(0, size.y + 8), "+%d" % (hp - before), Color("#8df0a0"))
		healed.emit(hp - before)


## Below the map or squashed: loses health and stands on its last safe ground again.
func _out_of_the_world() -> void:
	if st == "dead":
		return
	hurt.safe = 0
	take({"damage": fall_damage, "kind": "spikes"})
	if hp > 0:
		vel = Vector2.ZERO
		go("air")
		super.place(_safe_place())


## The last safe ground, or the nearest floor that can be reached from it when a moving block is there or comes through.
func _safe_place() -> Vector2:
	var from := box().position - Vector2i(position)
	var free := func(p: Vector2i) -> bool:
		var r := Rect2i(p + from, size)
		return not ActWorld.solid(r) and not ActWorld.in_the_way(r.grow(1)) and not ActWorld.spikes(r)
	var at := Vector2i(safe_ground)
	if free.call(at):
		return safe_ground
	var open: Array[Vector2i] = [at]
	var seen := {at: true}
	while not open.is_empty() and seen.size() < SEARCH:
		var p: Vector2i = open.pop_front()
		var low := p
		while low.y < p.y + 160 and free.call(low):
			if ActWorld.fixed(Rect2i(low.x + from.x, low.y, size.x, 1)):
				return low
			low.y += 1
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := p + way * 8
			if not seen.has(next) and not ActWorld.fixed(Rect2i(next + from, size)):
				seen[next] = true
				open.append(next)
	return safe_ground


## Gun data (ActFeel.gun): speed px a step, every (steps between shots), max (own shots in the air), auto (holding fires on),
## damage, size, count and spread, pierce ... all that ActShots knows, and charge (steps to hold) with charged (what is different then).
func _try_shoot() -> void:
	var gun := feel.gun
	if gun.is_empty() or not feel.has("gun") or ActShots.current == null:
		return
	var trigger := held & ActInput.SHOOT != 0
	var full: bool = gun.has("charge") and charge >= int(gun.charge)
	charge = charge + 1 if trigger else 0
	if not can("shoot"):
		return
	if full and not trigger:
		shoot(true)
	elif gun_wait <= 0 and (buf[ActInput.SHOOT] > 0 or (trigger and gun.get("auto", false))):
		press(ActInput.SHOOT)
		shoot(false)


func shoot(charged: bool) -> void:
	var gun := feel.gun
	var shots := ActShots.current
	if shots.count_of(self) >= int(gun.get("max", 99)):
		return
	aim = aim_way()
	var data := gun.duplicate()
	if charged:
		data.merge(gun.get("charged", {}), true)
	for key in GUN_KEYS:
		data.erase(key)
	data["owner"] = self
	var from := muzzle()
	if shots.fan(ActBox.HERO, from, from + aim * 100.0, data.merged({"count": 1})) > 0:
		gun_wait = gun.get("every", 8)
		shoot_t = SHOOT_POSE
		shot.emit(charged)


## Where a shot would go now: eight ways with the stick, or straight ahead.
func aim_way() -> Vector2:
	var side := -wall_side if st == "wall" else facing
	if not feel.eight_ways or st == "crouch" or stick == Vector2i.ZERO:
		return Vector2(side, 0)
	if stick.x == 0:
		return Vector2(0, stick.y)
	return Vector2(stick).normalized()


func muzzle() -> Vector2:
	var hand := position - Vector2(0, roundi(size.y * 0.6))
	var at := (hand + aim * (size.x * 0.5 + 5.0 * feel.tall())).round()
	return hand if ActWorld.solid(Rect2i(Vector2i(at) - Vector2i(2, 2), Vector2i(4, 4))) else at


## clip (its names: ActClips; one that his picture has, see wears), phase, t and facing by the contract; more for those who want it: aim, shooting, flash, charge 0..1, attack, state.
func state() -> Dictionary:
	var s := {"clip": "idle", "phase": "loop", "t": -1.0, "facing": facing, "aim": aim_way(), "shooting": shoot_t > 0, "flash": _flash > 0, "state": st,
		"attack": attack.name if attack != null else "", "charge": clampf(float(charge) / int(feel.gun.get("charge", 1000000)), 0.0, 1.0)}
	match st:
		"stand":
			if absf(vel.x) > 0.3 or _pushed_on:         # turning round, his speed goes through nothing
				s.clip = "run"
				s.t = fmod(walked / stride(), 1.0)
			elif land_t > 0:
				s.merge({"clip": "land", "phase": "recovery", "t": 1.0 - float(land_t) / LAND_STEPS}, true)
			elif shoot_t > 0 or _aim_only():
				s.clip = "aim_up" if s.aim.y < -0.1 else ("aim_down" if s.aim.y > 0.1 else "aim_f")
		"crouch": s.clip = "crouch_aim" if shoot_t > 0 else "crouch"
		"air":
			if vel.y < 0.0:
				s.merge({"clip": "jump", "phase": "active", "t": clampf(1.0 + vel.y / feel.speed_for(feel.jump_height), 0.0, 1.0)}, true)
			else:
				s.clip = "fall"
			var slow := ActClips.APEX * feel.speed_for(feel.jump_height)
			if absf(vel.y) < slow and _top < _left and shows("apex"):
				s.merge({"clip": "apex", "phase": "active", "t": 0.5 + 0.5 * vel.y / slow}, true)
		"wall": s.clip = "wall_slide"
		"ladder", "ledge", "climb_up":
			s.clip = "climb"
			s.t = fmod(walked / float(strides.get("climb", 24.0 * feel.tall())), 1.0) if st == "ladder" else (0.0 if st == "ledge" else float(t) / feel.ledge_steps)
		"dash", "roll", "backdash":
			s.merge({"clip": st, "phase": "active", "t": clampf(float(t + 1) / dash_len, 0.0, 1.0)}, true)
		"attack":
			s.clip = attack.clip
			s.merge(attack.phase_at(t), true)
		"parry": s.clip = "block_high"
		"hurt": s.merge({"clip": "hurt" if shows("hurt") else "hit_mid", "phase": "stun", "t": clampf(float(t + 1) / feel.hurt_steps, 0.0, 1.0)}, true)
		"dead": s.merge({"clip": "ko", "phase": "stun", "t": clampf(t / 30.0, 0.0, 1.0)}, true)
	if _short != "" and st in ["stand", "air"]:
		s.merge({"clip": _short, "phase": ActClips.SHORT[_short][0], "t": ActClips.place(_short, _short_t, _pushed_on)}, true)
	s.clip = picture_of(s.clip)
	if s.t < 0.0:
		s.t = round_at(s.clip, steps, 48.0)
	return s


## Blinks while nothing can hurt him, but never in a blow of his own nor while the time stands still: that picture is the one everybody looks at.
func show_picture() -> void:
	var blink := hurt.safe > 0 and st not in ["hurt", "dead", "attack"] and ActStep.running()
	modulate.a = (0.55 if ActJuice.calm else (0.25 if hurt.safe / 3 % 2 == 0 else 1.0)) if blink else 1.0
	super()


func draw_shape() -> void:
	ActDoll.draw(self, state(), size, colours)

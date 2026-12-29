class_name ActFoe
extends ActBody
## A foe made of data: it moves by its kind, sees the hero, warns, attacks with an ActPattern, and is open while it recovers.
## It never begins an attack, and never fires, while the player can not see it.
##   var foe := ActFoe.make("walker", {"hp": 8}); world.add_child(foe); foe.place(map.spawn("w"))
## For a bigger picture, beside a hero of ActFeel.scaled(1.5):  ActFoe.make("walker", {"hp": 8}).scaled(1.5)

signal warned(type: String)
signal attacked(type: String)
signal fired(type: String)
signal was_hit(damage: int, result: String)
signal died(foe: ActFoe)

const REST: Dictionary = {"size": Vector2i(14, 16), "hp": 6, "damage": 2, "touch": true, "speed": 0.6, "pull": 0.22, "fall_max": 5.0, "sight": 90, "sight_y": 40, "near": 12, "rest": 40, "poise": 0, "weight": 1.0,
	"juggle": 6, "bounce": 0.0, "guard": false, "turn": 1, "flies": false, "sees_first": true, "dead_steps": 24, "dizzy": 70, "colour": Color("#c2566b")}
## What each kind changes. `brain`: how it moves while it does not attack.
const KINDS: Dictionary = {
	"walker": {"brain": "walk", "sight": 40, "pattern": {"type": "strike", "warn": 22, "active": 6, "lunge": 1.8, "recover": 34}},
	"shooter": {"brain": "stand", "size": Vector2i(14, 22), "sight": 150, "sight_y": 70, "rest": 70, "colour": Color("#d08a3e"), "pattern": {"type": "aimed", "warn": 28, "shots": 3, "every": 12, "recover": 30, "shot": {"speed": 2.0}}},
	"flyer": {"brain": "hover", "size": Vector2i(16, 12), "hp": 4, "flies": true, "speed": 0.7, "sight": 110, "sight_y": 110, "rest": 60, "colour": Color("#8a5fd0"), "pattern": {"type": "swoop", "warn": 24, "speed": 3.0, "steps": 36, "recover": 30}},
	"charger": {"brain": "walk", "size": Vector2i(24, 20), "hp": 12, "speed": 0.5, "sight": 140, "sight_y": 24, "rest": 50, "weight": 0.6, "poise": 5, "colour": Color("#a8483f"), "pattern": {"type": "charge", "warn": 34, "speed": 3.2, "steps": 80, "recover": 30, "dizzy": 80, "damage": 4}},
	"shield": {"brain": "walk", "size": Vector2i(16, 24), "hp": 10, "speed": 0.4, "sight": 36, "guard": true, "turn": 26, "colour": Color("#4f7fb8"), "pattern": {"type": "strike", "warn": 26, "active": 6, "lunge": 1.4, "recover": 44, "damage": 3}},
	"jumper": {"brain": "hop", "size": Vector2i(16, 14), "hp": 6, "sight": 110, "sight_y": 80, "rest": 50, "colour": Color("#5fa84a"), "pattern": {"type": "leap", "warn": 20, "steps": 36, "recover": 28}},
}

const SLIDE: float = 0.12          # px a step and step: how soon who was hit stands again

## Its lengths and speeds, in px: they grow in scaled().
const PX: Array[String] = ["size", "speed", "pull", "fall_max", "sight", "sight_y", "stay", "near"]

var kind: String = "walker"
var data: Dictionary = REST.duplicate()
var hp: int = 6
var hurt: ActBox
var st: String = "sleep"          # sleep, move, warn, attack, recover, stun, fly, down, dizzy, dead
var t: int = 0
var rest_left: int = 30
var pattern: Dictionary = {}      # the one that runs now
var mem: Dictionary = {}          # what the pattern keeps
var children: Array = []          # foes it called
var juggled: int = 0              # hits in the air since it stood
var steps: int = 0
var paced: float = 0.0            # px, for the legs of a picture that knows its stride
var home: Vector2 = Vector2.ZERO
var stun_len: int = 0
var poise_left: int = 0
var tall: float = 1.0             # times as tall as its data was written for, see scaled()
var hit_weight: int = 1           # of the last blow, for its sound (ActWeight.sound)
var _turn_t: int = 0
var _flash: int = 0


static func make(which: String, over: Dictionary = {}) -> ActFoe:
	var f := ActFoe.new()
	if not KINDS.has(which):
		push_error("ActFoe: there is no kind '%s'" % which)
		return f
	f.setup(which, (KINDS[which] as Dictionary).merged(over, true))
	return f


func _init() -> void:
	super()
	process_physics_priority = 10
	facing = -1
	hurt = ActBox.make(self, ActBox.FOE, take)
	add_child(hurt)
	squashed.connect(func() -> void: take({"damage": 999, "dir": 1}))


func setup(which: String, with: Dictionary) -> void:
	kind = which
	data = REST.duplicate(true).merged(with.duplicate(true), true)
	size = data.size
	hp = data.hp
	poise_left = data.poise


## The same foe for a bigger picture: everything in px grows k times, with its patterns, their shots and the foes they call.
## Steps, health and damage stay. Call it before place(). An own pattern (ActPattern.extra) reads px() or `tall`.
func scaled(k: float) -> ActFoe:
	tall *= k
	ActAttack.grow(data, PX, k)
	for p: Variant in data.values() + (data.get("patterns", {}) as Dictionary).values():
		if p is Dictionary and p.has("type"):
			ActPattern.grow(p, k)
	for part_: Dictionary in data.get("phases", []):
		ActAttack.grow(part_, ["speed"], k)
	size = data.size
	return self


## n px of a small picture, for this foe.
func px(n: float) -> int:
	return roundi(n * tall)


func place(at: Vector2) -> void:
	super(at)
	home = position


func flies() -> bool:
	return data.flies


func pull() -> float:
	return data.pull


func go(to: String) -> void:
	st = to
	t = 0


func target() -> ActBody:
	var h := ActWorld.hero
	return h if is_instance_valid(h) and h.get("st") != "dead" else null


func target_feet() -> Vector2:
	return target().position if target() != null else position + Vector2(facing * px(60), 0)


func target_middle() -> Vector2:
	return target().middle() if target() != null else middle() + Vector2(facing * px(60), 0)


func target_facing() -> int:
	return target().facing if target() != null else 1


func face_target() -> void:
	var dx := target_feet().x - position.x
	if absf(dx) > 2.0:
		facing = signi(roundi(signf(dx)))


func muzzle() -> Vector2:
	return position + Vector2(facing * (size.x / 2 + px(3)), -roundi(size.y * 0.6))


## At least three quarters of it are inside the picture.
func on_picture() -> bool:
	var seen := ActWorld.view().intersection(box())
	return seen.get_area() * 4 >= box().get_area() * 3


func _physics_process(_delta: float) -> void:
	if not ActStep.running():
		show_picture()                           # hit in this very step: seen now, not when the time goes on
		return
	t += 1
	steps += 1
	rest_left = maxi(rest_left - 1, 0)
	_flash = maxi(_flash - 1, 0)
	_think()
	if data.touch and st not in ["dead", "down", "stun", "fly", "dizzy", "sleep"] and hurt.on:
		var side := signi(roundi(target_feet().x - position.x))
		ActBox.strike(hurt.team, hurt.rect(), {"name": "touch", "damage": data.damage, "dir": side if side != 0 else facing, "kind": "touch", "from": self, "weight": ActWeight.LIGHT}, {})
	if position.y - size.y > ActWorld.bottom() + 40:
		died.emit(self)
		queue_free()
	show_picture()


func _think() -> void:
	match st:
		"sleep":
			if on_picture():
				go("move")
		"move":
			_brain()
			if _ready_to_attack():
				_warn(_choose())
		"warn":
			vel.x = 0.0
			fall_and_move()
			if not on_picture():               # the player lost sight of it: no attack from nowhere
				rest_left = 20
				go("move")
			elif t >= int(pattern.get("warn", 24)):
				go("attack")
				attacked.emit(pattern.type)
				_run_pattern()
		"attack": _run_pattern()
		"recover":
			vel.x = move_toward(vel.x, 0.0, 0.3 * tall)
			_return_home()
			if t >= int(pattern.get("recover", 30)):
				rest_left = data.rest
				go("move")
		"stun":
			vel.x = move_toward(vel.x, 0.0, SLIDE * tall)
			fall_and_move()
			if t >= stun_len:
				go("move")
		"dizzy":
			vel.x = move_toward(vel.x, 0.0, 0.3 * tall)
			fall_and_move()
			if t >= stun_len:
				go("move")
		"fly": _fly()
		"down":
			vel.x = move_toward(vel.x, 0.0, 0.3 * tall)
			fall_and_move()
			if t >= 26:
				juggled = 0
				hurt.safe = 0
				go("move")
		"dead":
			vel.y = minf(vel.y + pull(), data.fall_max)
			move(vel)
			if t >= data.dead_steps:
				queue_free()


func _run_pattern() -> void:
	if t == ActPattern.first(pattern):
		tell("swing", {"type": pattern.type})
	if ActPattern.run(self, pattern, t) and st == "attack":
		visible = true
		hurt.on = true
		go("recover")


func _choose() -> Dictionary:
	return data.pattern


func _ready_to_attack() -> bool:
	if rest_left > 0 or target() == null or not on_picture() or not (on_floor or flies()):
		return false
	var way := target_feet() - position
	return absf(way.x) <= data.sight and absf(way.y) <= data.sight_y and (signf(way.x) == facing or not data.guard)


func _warn(p: Dictionary) -> void:
	pattern = p
	go("warn")
	ActPattern.begin(self, p)
	warned.emit(p.type)
	tell("warn", {"type": p.type, "startup": int(p.get("warn", 24)) + ActPattern.first(p)})


## Falls (or hangs in the air when it flies) and moves by its speed.
func fall_and_move() -> void:
	if flies() and st not in ["dizzy", "dead"]:
		vel.y = move_toward(vel.y, 0.0, 0.2 * tall)
	else:
		vel.y = minf(vel.y + pull(), data.fall_max)
	move(vel)
	paced += absf(vel.x)


func _brain() -> void:
	match data.get("brain", "stand"):
		"walk":
			var near: bool = target() != null and absf(target_feet().x - position.x) < data.sight * 1.5 and absf(target_feet().y - position.y) < data.sight_y
			if near:
				_turn_to(signi(roundi(target_feet().x - position.x)))
			elif on_floor and (wall_near(facing, px(2)) or not ground_ahead(facing, px(4))):
				facing = -facing
			vel.x = facing * float(data.speed) if on_floor and ground_ahead(facing, px(4)) and not wall_near(facing) and not (near and absf(target_feet().x - position.x) < data.near) else 0.0
			fall_and_move()
		"hop":
			if on_floor:
				vel.x = 0.0
				if t % 70 == 40:
					if target() != null:
						face_target()
					if not ground_ahead(facing, px(26)) or wall_near(facing, px(8)):
						facing = -facing
					vel = Vector2(facing * 0.9, -2.6) * tall
					on_floor = false
			fall_and_move()
		"hover": _return_home()
		_:
			if target() != null:
				_turn_to(signi(roundi(target_feet().x - position.x)))
			vel.x = 0.0
			fall_and_move()


## Slow ones need some steps to turn: that is the way behind a shield.
func _turn_to(side: int) -> void:
	_turn_t = _turn_t + 1 if side != 0 and side != facing else 0
	if _turn_t >= int(data.turn):
		facing = side
		_turn_t = 0


func _return_home() -> void:
	if not flies():
		fall_and_move()
		return
	var goal := home + Vector2(sin(steps / 40.0) * 24.0, sin(steps / 17.0) * 5.0) * tall
	vel = vel.lerp(((goal - position) * 0.05).limit_length(data.speed * 2.5), 0.2)
	if target() != null:
		_turn_to(signi(roundi(target_feet().x - position.x)))
	move(vel)


## Thrown into the air: everyone may keep it there, each hit weighs more, and after `juggle` hits it falls untouchable.
## With `bounce` (0.5: half of the speed it came down with) it springs off the floor until it is slow, still in reach.
func _fly() -> void:
	var down := vel.y
	vel.y = maxf(vel.y, minf(vel.y + _fly_pull(), data.fall_max))     # thrown down it may be faster
	var x := vel.x
	move(vel)
	if wall != 0:
		vel.x = -x * 0.4
		tell("bounce", {"speed": absf(x)})
	if on_floor and down >= 0.0:
		ActJuice.dust(position, 0.0)
		if _springs(down):
			vel.y = -down * float(data.bounce)
			on_floor = false
			tell("bounce", {"speed": down})
			return
		hurt.safe = 30
		go("down")


func _fly_pull() -> float:
	return pull() * (1.0 + 0.12 * juggled)


func _springs(down: float) -> bool:
	return st == "fly" and down * float(data.bounce) > 1.5 * tall


func _came_down(speed: float, weight: int) -> void:
	if not _springs(speed):
		super(speed, weight)


## Everything that hits it comes in here.
func take(hit: Dictionary) -> String:
	if st == "dead":
		return "miss"
	var dir: int = hit.get("dir", 1)
	if data.guard and dir == -facing and st in ["sleep", "move", "warn"] and not hit.get("pierces_guard", false):
		was_hit.emit(0, "block")
		return "block"
	var damage: int = hit.get("damage", 1)
	hit_weight = ActWeight.of(hit.get("weight", hit.get("strength", ActWeight.LIGHT)))
	hp -= damage
	_flash = 5
	was_hit.emit(damage, "hit")
	var where := {"at": hit.get("at", middle()), "push": hit.get("push", ActBox.push_of(hit))}
	tell("hurt", where.merged({"weight": hit_weight}))
	if hp <= 0:
		_die(dir)
		tell("die", where)
		return "hit"
	poise_left -= damage
	if data.poise > 0 and poise_left > 0 and st != "fly" and st != "dizzy":
		return "hit"                             # it feels it, but goes on
	poise_left = data.poise
	visible = true
	hurt.on = true
	var up: float = hit.get("launch", 0.0)
	var by: Variant = hit.get("from")
	var held: bool = int(hit.get("hold", 0)) > 0 and st == "fly" and by is ActBody and not by.on_floor
	vel.x = float(hit.get("knock", 0.0)) * float(data.weight)
	if data.weight > 0.0 and (up > 0.0 or st == "fly" or (up < 0.0 and not on_floor)):
		juggled += 1
		vel.y = -up if up < 0.0 else -maxf(up, 2.0 * tall) * float(data.weight) * pow(0.92, juggled - 1)
		on_floor = false
		go("fly")
		if juggled >= int(data.juggle):
			hurt.safe = 600                      # until it lands
		elif held:                               # as fast as brings it back to the height of the higher one in time
			vel.y = -(maxf(position.y - by.position.y, 0.0) / hit.hold + _fly_pull() * (hit.hold + 1) * 0.5) * float(data.weight)
	elif st != "dizzy":
		stun_len = hit.get("stun", 12)
		go("stun")
	return "hit"


## Hit from so near that the fist met it and not the blade: it slides at least so many px back, so that the next blow has its room.
func make_room(way: float, dir: int) -> void:
	if st == "stun" and data.weight > 0.0 and way > 0.0:
		vel.x = dir * maxf(absf(vel.x), sqrt(2.0 * SLIDE * tall * way))


## Turned away or run into a wall: open for a long time.
func stagger(for_steps: int = 0) -> void:
	if st == "dead":
		return
	stun_len = for_steps if for_steps > 0 else int(data.dizzy)
	vel = Vector2(-facing * 1.2 * tall, 0.0)
	visible = true
	hurt.on = true
	go("dizzy")


func _die(dir: int) -> void:
	go("dead")
	visible = true
	hurt.on = false
	vel = Vector2(dir * 1.4, -2.4) * tall
	ActJuice.burst(middle(), 12, data.colour)
	died.emit(self)


func state() -> Dictionary:
	var s := {"clip": "idle", "phase": "loop", "t": -1.0, "facing": facing, "flash": _flash > 2, "state": st, "kind": kind, "pattern": pattern.get("type", "")}
	match st:
		"move":
			if absf(vel.x) > 0.1:
				s.clip = "walk_f"
		"warn": s.merge({"clip": ActPattern.clip(pattern), "phase": "startup", "t": clampf(float(t) / int(pattern.get("warn", 24)), 0.0, 1.0)}, true)
		"attack": s.merge({"clip": ActPattern.clip(pattern), "phase": "active", "t": clampf(t / float(maxi(int(pattern.get("active", 21)) - 1, 1)), 0.0, 1.0)}, true)
		"recover": s.merge({"clip": ActPattern.clip(pattern), "phase": "recovery", "t": clampf(float(t) / int(pattern.get("recover", 30)), 0.0, 1.0)}, true)
		"stun": s.merge({"clip": "hit_mid", "phase": "stun", "t": clampf(float(t) / maxi(stun_len, 1), 0.0, 1.0)}, true)
		"fly": s.merge({"clip": "launched", "phase": "stun", "t": clampf(0.5 + vel.y / 10.0, 0.0, 1.0)}, true)
		"down": s.merge({"clip": "knockdown", "phase": "stun", "t": clampf(t / 26.0, 0.0, 1.0)}, true)
		"dizzy": s.clip = "dizzy"
		"dead": s.merge({"clip": "ko", "phase": "stun", "t": clampf(float(t) / int(data.dead_steps), 0.0, 1.0)}, true)
	s.clip = picture_of(s.clip)
	if s.t < 0.0:
		s.t = fmod(paced / strides[s.clip], 1.0) if strides.has(s.clip) else round_at(s.clip, steps, 40.0)
	return s


func draw_shape() -> void:
	ActFoeDoll.draw(self)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if st == "warn":
		ActPattern.mark(self, pattern, clampf(float(t) / int(pattern.get("warn", 24)), 0.0, 1.0))
	elif st == "attack" and pattern.type == "beam":
		var r := ActPattern.beam_box(self, pattern)
		draw_rect(Rect2(Vector2(r.position) - position, r.size), ActPattern.RED)
		draw_rect(Rect2(Vector2(r.position) - position, r.size).grow_individual(0, -2, 0, -2), Color.WHITE)
	super()
	if st == "warn":
		draw_set_transform(Vector2(0, -size.y), 0.0, Vector2.ONE * tall)
		var up := Vector2(0, -11 - (t / 3 % 2))
		draw_rect(Rect2(up + Vector2(-2, -1), Vector2(4, 9)), Color("#2a0f1c"))
		draw_rect(Rect2(up + Vector2(-1, 0), Vector2(2, 4)), Color("#ffe27a"))
		draw_rect(Rect2(up + Vector2(-1, 5), Vector2(2, 2)), Color("#ffe27a"))

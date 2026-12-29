class_name ActHeroMove
extends ActBody
## How a hero moves: every number comes from its ActFeel. ActHero adds fighting on top.
## The buttons are read in every step, also while the time stands still, so a press during a hit freeze is never lost.
## The state is a word (`st`) and the steps spent in it (`t`, the first step is 0). Which action may start where: ActFeel.table.

signal jumped(kind: String)      # "floor", "wall", "air", "dash"
signal landed(speed: float)      # px a step it came down with
signal dashed(kind: String)      # "dash", "air", "backdash", "roll"
signal entered(state_name: String)
signal fell_out                  # below the map

const LAND_STEPS: int = 5        # the picture bends its knees that long
const WALL_LET_GO: int = 5       # steps the stick may leave the wall before the hero does
const LEDGE_REACH: int = 5       # px between the hands and the edge, at least; a fifth of a taller body
const LEDGE_REST: int = 14       # steps before it holds an edge again after letting go
const SKID: float = 0.7          # part of the full speed from which letting go of the stick makes it skid
const DASHES: Array[String] = ["dash", "roll", "backdash"]

var feel: ActFeel = ActFeel.preset("blade"): set = set_feel
var control: Callable = ActInput.read   # func() -> int, bits of ActInput
var held: int = 0
var stick: Vector2i = Vector2i.ZERO
var buf: Dictionary = {ActInput.JUMP: 0, ActInput.DASH: 0, ActInput.ATTACK: 0, ActInput.SHOOT: 0, ActInput.SPECIAL: 0}
var st: String = "air"
var t: int = 0
var coyote: int = 0
var lock: int = 0                # steps without steering after a wall kick
var carry: bool = false          # keeps the dash speed in the air
var air_jumps: int = 0
var air_dashes: int = 0
var dash_rest: int = 0
var dash_dir: int = 1
var dash_len: int = 0
var wall_side: int = 0
var shaken: int = 0              # steps after a hard landing without the stick, see ActFeel.hard_rest
var land_t: int = 0
var let_go: int = 0
var ledge_rest: int = 0
var steps: int = 0               # steps lived, for loops of the picture
var walked: float = 0.0          # px run, for the legs: one foot comes down at every half stride()
var _before: int = 0
var _fresh: bool = false         # the first step of a jump has its full speed
var _cut: bool = false           # letting go may still shorten the jump
var _ledge: Vector2i = Vector2i.ZERO
var _short: String = ""          # the short picture on top of standing, running or falling: see ActClips.SHORT
var _short_t: int = 0
var _pushed_on: bool = false     # the stick was held to a side in the last step on the feet, since it stands there
var _rising: bool = false


func height() -> float:
	return feel.size.y


## px of two steps of the run: as his picture was drawn (see wears), or 22 steps at full speed. Feet, their sound and their dust go by it.
func stride() -> float:
	return strides.get("run", feel.run_speed * 22.0)


func set_feel(f: ActFeel) -> void:
	feel = f
	size = f.size
	corner = f.corner
	if st != "dead":
		go("air")


## A short picture begins with its word. The run that follows always begins at the same place, so the last picture can lead into it.
func tell(what: String, how: Dictionary = {}) -> void:
	var clip := "land_hard" if what == "land" and how.weight >= ActClips.HARD else what
	if ActClips.SHORT.has(clip) and shows(clip):
		_short = clip
		_short_t = 0
		walked = 0.0
	super(what, how)


func _physics_process(_delta: float) -> void:
	var run := ActStep.running()
	if run:
		for b: int in buf:
			buf[b] = maxi(buf[b] - 1, 0)
	_listen()
	if run:
		_step()
	show_picture()


func _listen() -> void:
	held = int(control.call())
	var pressed := held & ~_before
	_before = held
	stick = Vector2i(int(held & ActInput.RIGHT != 0) - int(held & ActInput.LEFT != 0), int(held & ActInput.DOWN != 0) - int(held & ActInput.UP != 0))
	for b: int in buf:
		if pressed & b:
			buf[b] = (feel.attack_buffer if b == ActInput.ATTACK else feel.buffer) + 1


## True once for a press that still waits; the press is used up.
func press(b: int) -> bool:
	var there: bool = buf[b] > 0
	buf[b] = 0
	return there


func can(action: String) -> bool:
	return feel.has(action) and action in feel.table.get(st, [])


func go(to: String) -> void:
	var was := st
	st = to
	t = 0
	_pushed_on = false
	if _short != "land_hard" or to != "stand":
		_short = ""
	_stand_tall()
	entered.emit(to)
	if was in DASHES and not to in DASHES:
		tell("dash_end")


## Full height again as soon as there is room for it.
func _stand_tall() -> void:
	if size != feel.size and st not in ["crouch", "roll"] and can_stand():
		size = feel.size


func _step() -> void:
	t += 1
	_short_t += 1
	shaken = maxi(shaken - 1, 0)
	_stand_tall()
	steps += 1
	drop = maxi(drop - 1, 0)
	dash_rest = maxi(dash_rest - 1, 0)
	land_t = maxi(land_t - 1, 0)
	let_go = maxi(let_go - 1, 0)
	ledge_rest = maxi(ledge_rest - 1, 0)
	if on_floor or st in ["wall", "ladder", "ledge"]:
		air_jumps = feel.air_jumps
		air_dashes = feel.air_dashes
	_try_actions()
	if not on_floor:
		coyote = maxi(coyote - 1, 0)
	_do_state()
	_know_the_top()
	if _short != "" and ActClips.place(_short, _short_t, _pushed_on) < 0.0:
		_short = ""
	if on_floor:
		coyote = feel.coyote
	if position.y - size.y > ActWorld.bottom() + 24:
		fell_out.emit()


func _know_the_top() -> void:
	if _rising and vel.y >= 0.0 and st in ["air", "attack", "wall"]:
		tell("apex")
	_rising = vel.y < 0.0 and st in ["air", "attack"]


## Order matters: on the floor a dash comes before a jump, so both together make a dash jump.
func _try_actions() -> void:
	if on_floor:
		_try_dash()
		_try_jump()
	else:
		_try_jump()
		_try_dash()
	_try_ladder()


func _do_state() -> void:
	match st:
		"stand": _stand()
		"crouch": _crouch()
		"air": _air()
		"wall": _wall()
		"dash", "roll", "backdash": _dash()
		"ladder": _ladder()
		"ledge": _hang()
		"climb_up": _climb_up()


func _speed(from: float, wanted: float, up_steps: int, down_steps: int, top: float) -> float:
	var n := up_steps if wanted != 0.0 and (from == 0.0 or signf(from) == signf(wanted)) else mini(up_steps, down_steps) if wanted != 0.0 else down_steps
	var v := move_toward(from, wanted, top / maxi(n, 1))
	return 0.0 if absf(v) < 0.001 else v


func _aim_only() -> bool:
	return held & ActInput.AIM != 0 and not feel.gun.is_empty()


func _stand() -> void:
	if stick.x != 0 and stick.x != facing:
		facing = stick.x
		tell("turn", {"speed": absf(vel.x)})
	if stick.y > 0 and can("crouch") and not _aim_only():
		go("crouch")
		size = Vector2i(feel.size.x, feel.crouch_height)
		return _crouch()
	var walled := stick.x != 0 and wall_near(stick.x)
	var push := 0.0 if walled or shaken > 0 or _aim_only() else stick.x * feel.run_speed
	var before := vel.x
	vel = Vector2(_speed(vel.x, push, feel.run_steps, feel.stop_steps, feel.run_speed), 0.0)
	if push != 0.0 and before == 0.0 and not _pushed_on:
		tell("start")
	elif push == 0.0 and _pushed_on and not walled and absf(before) >= SKID * feel.run_speed:
		tell("skid", {"speed": absf(before)})
	_pushed_on = push != 0.0
	_walk()
	_off_the_edge()


func _walk() -> void:
	var from := position.x
	var foot := int(walked / (stride() * 0.5))
	move(vel)
	walked += absf(position.x - from)
	if int(walked / (stride() * 0.5)) != foot:
		tell("step", {"foot": (foot + 1) % 2, "speed": absf(vel.x)})


func _off_the_edge() -> void:
	if not on_floor:
		go("air")


func _crouch() -> void:
	if stick.x != 0:
		facing = stick.x
	vel = Vector2(_speed(vel.x, 0.0, 1, feel.stop_steps, feel.run_speed), 0.0)
	if t > 0 and (stick.y <= 0 or _aim_only()) and can_stand():
		go("stand")
	move(vel)
	_off_the_edge()


func can_stand() -> bool:
	var b := box()
	return not ActWorld.solid(Rect2i(b.position.x, b.end.y - feel.size.y, b.size.x, feel.size.y))


func _try_jump() -> void:
	if buf[ActInput.JUMP] <= 0 or not can("jump") or (st in ["crouch", "roll"] and not can_stand()):
		return
	if on_floor and held & ActInput.DOWN and not ActWorld.solid(Rect2i(box().position.x, box().end.y, size.x, 1)):
		press(ActInput.JUMP)          # down and jump: through the platform
		drop = 4
		go("air")
		vel = Vector2(vel.x, 1.0)
		coyote = 0
		on_floor = false
	elif on_floor or (coyote > 0 and st != "ladder"):
		carry = st == "dash" and feel.dash_jump
		jump(feel.jump_height, "dash" if carry else "floor")
	elif st == "ledge":
		press(ActInput.JUMP)
		go("climb_up")
	elif st == "ladder":
		jump(feel.jump_height * 0.5, "floor")
		vel.x = stick.x * feel.run_speed
	elif _kick_side() != 0:
		var side := _kick_side()
		carry = held & ActInput.DASH != 0 and feel.dash == "dash" and feel.dash_jump and feel.has("dash")
		jump(feel.kick_height, "wall")
		lock = feel.kick_lock
		facing = -side
		vel.x = -side * (feel.dash_speed if carry else feel.kick_speed)
	elif air_jumps > 0 and feel.has("air_jump") and st != "dash":
		air_jumps -= 1
		jump(feel.air_jump_height, "air")


## Leaves the ground with exactly the speed that reaches this height.
func jump(height: float, kind: String) -> void:
	press(ActInput.JUMP)
	go("air")
	vel.y = -feel.speed_for(height)
	on_floor = false
	rest.y = 0.0
	coyote = 0
	lock = 0
	_fresh = true
	_cut = feel.jump_cut < 1.0
	ActJuice.dust(position, 0.0)
	jumped.emit(kind)
	tell("jump", {"kind": kind if kind in ["wall", "air"] else "ground"})


func _kick_side() -> int:
	if feel.wall_slide <= 0.0 or not feel.has("wall") or st == "dash":
		return 0
	if st == "wall":
		return wall_side
	for side: int in ([stick.x, -stick.x] if stick.x != 0 else [facing, -facing]):
		if wall_near(side, feel.wall_reach):
			return side
	return 0


func _fall(part: float = 1.0) -> void:
	if _cut and vel.y < 0.0 and held & ActInput.JUMP == 0:
		vel.y *= feel.jump_cut
		_cut = false
	if not _fresh:
		var g := feel.gravity()
		var floats := feel.apex_part < 1.0 and held & ActInput.JUMP and st in ["air", "attack"] and absf(vel.y) <= g * ActFeel.APEX
		vel.y = minf(vel.y + g * part * (feel.apex_part if floats else feel.fall_ratio if vel.y >= 0.0 else 1.0), feel.fall_max)
	_fresh = false


func _steer() -> void:
	if lock > 0:
		lock -= 1
		return
	var top := feel.dash_speed if carry else feel.run_speed
	vel.x = _speed(vel.x, stick.x * top, feel.air_steps, feel.air_stop, top)


func _air() -> void:
	if stick.x != 0 and lock <= 0:
		facing = stick.x
	_steer()
	_fall()
	var down := vel.y
	move(vel)
	if on_floor:
		_land(down)
	elif vel.y > 0.0 and stick.x != 0 and lock <= 0 and wall_near(stick.x):
		if not _try_ledge(stick.x) and feel.wall_slide > 0.0 and feel.has("wall"):
			wall_side = stick.x
			carry = false
			vel.x = 0.0
			go("wall")


func _land(down: float) -> void:
	carry = false
	lock = 0
	land_t = LAND_STEPS
	go("stand")
	if down > 2.5 * feel.tall():
		ActJuice.dust(position, -1.0)
		ActJuice.dust(position, 1.0)
	landed.emit(down)


func _came_down(speed: float, weight: int) -> void:
	shaken = feel.hard_rest + 1 if weight >= ActClips.HARD and feel.hard_rest > 0 else 0
	super(speed, weight)


func _wall() -> void:
	facing = wall_side
	let_go = WALL_LET_GO if stick.x == wall_side else let_go
	vel = Vector2(0.0, minf(vel.y + feel.gravity(), feel.wall_slide))
	_top = position.y - LANDING[0] * height()     # to slide down and arrive is a landing, a light one
	move(vel)
	if t % 8 == 4:
		ActJuice.dust(position + Vector2(wall_side * size.x / 2, -size.y * 0.7), -wall_side)
	if on_floor:
		_land(0.0)
	elif stick.x == wall_side and _try_ledge(wall_side):
		return
	elif let_go <= 0 or not wall_near(wall_side):
		go("air")


func _try_dash() -> void:
	if buf[ActInput.DASH] <= 0 or feel.dash == "none" or not can("dash") or dash_rest > 0:
		return
	var in_air := not on_floor
	if in_air and (feel.dash != "dash" or air_dashes <= 0 or not feel.has("air_dash")):
		return
	press(ActInput.DASH)
	if in_air:
		air_dashes -= 1
	if st == "wall":
		facing = -wall_side
	elif stick.x != 0 and feel.dash != "backdash":
		facing = stick.x
	dash_dir = -facing if feel.dash == "backdash" else facing
	dash_len = feel.air_dash_steps if in_air else feel.dash_steps
	carry = false
	go(feel.dash)
	if st == "roll":
		size = Vector2i(feel.size.x, feel.crouch_height)
	ActJuice.dust(position, -dash_dir)
	dashed.emit("air" if in_air else feel.dash)
	tell("dash", {"kind": "air" if in_air else feel.dash})


func _dash() -> void:
	vel = Vector2(dash_dir * feel.dash_speed, 0.0)
	var was_floor := on_floor
	move(vel)
	var early := feel.dash_hold and held & ActInput.DASH == 0 and t > 4
	if st != "dash" and was_floor and not on_floor:
		early = true
	if t < dash_len - 1 and not early and wall == 0:
		return
	dash_rest = feel.dash_rest
	vel.x = dash_dir * feel.run_speed if stick.x == dash_dir else 0.0
	if not on_floor:
		go("air")
	elif can_stand():
		go("stand")
	else:
		go("crouch")
		size = Vector2i(feel.size.x, feel.crouch_height)


func _try_ladder() -> void:
	if feel.ladder_speed <= 0.0 or stick.y == 0 or not can("ladder") or _aim_only() or (st == "air" and vel.y < -feel.tall()):
		return
	var b := box()
	var slim := Rect2i(int(position.x) - 2, b.position.y, 4, b.size.y)
	if stick.y > 0:
		slim = Rect2i(int(position.x) - 2, b.end.y, 4, 1)
	if ActWorld.ladder(slim):
		position.x = ActWorld.ladder_x(slim)
		carry = false
		go("ladder")
		on_floor = false


func _ladder() -> void:
	drop = 2                          # its top holds only who stands on it
	vel = Vector2(0.0, stick.y * feel.ladder_speed)
	if stick.x != 0:
		facing = stick.x
	move(vel)
	_aloft = false                    # held by its hands: to step off is no landing
	walked += absf(vel.y)
	if on_floor or not ActWorld.ladder(Rect2i(int(position.x) - 2, box().position.y, 4, size.y)):
		drop = 0
		vel = Vector2.ZERO
		on_floor = _floor_below()
		go("stand" if on_floor else "air")


## Holds an edge that the hands pass while falling, when there is room to stand on it.
func _try_ledge(side: int) -> bool:
	if not feel.ledge or not feel.has("ledge") or ledge_rest > 0:
		return false
	var b := box()
	var x := b.end.x if side > 0 else b.position.x - 1
	for y in range(b.position.y - 1, b.position.y + maxi(LEDGE_REACH, size.y / 5)):
		var on_top := Rect2i(x if side > 0 else x - size.x + 1, y - size.y, size.x, size.y)
		if ActWorld.solid(Rect2i(x, y, 1, 1)) and not ActWorld.solid(Rect2i(x, y - 1, 1, 1)) and not ActWorld.solid(on_top):
			_ledge = Vector2i(on_top.position.x + size.x / 2, y)
			position.y = y + size.y
			vel = Vector2.ZERO
			rest = Vector2.ZERO
			carry = false
			wall_side = side
			go("ledge")
			return true
	return false


func _hang() -> void:
	_aloft = false
	facing = wall_side
	vel = Vector2.ZERO
	if stick.y > 0 or stick.x == -wall_side:
		ledge_rest = LEDGE_REST
		go("air")
	elif stick.y < 0 or (stick.x == wall_side and t > 8):
		go("climb_up")
	elif not _edge_there():
		go("air")


## A block can travel away from under the hands.
func _edge_there() -> bool:
	var x := _ledge.x - size.x / 2 + (0 if wall_side > 0 else size.x - 1)
	return ActWorld.solid(Rect2i(x, _ledge.y, 1, 1)) and not ActWorld.solid(Rect2i(x, _ledge.y - 1, 1, 1))


func _climb_up() -> void:
	var part := float(t + 1) / feel.ledge_steps
	var from := Vector2(_ledge.x - wall_side * size.x, _ledge.y + size.y)
	var before := position
	position = Vector2(lerpf(from.x, _ledge.x, clampf(part * 2.0 - 1.0, 0.0, 1.0)), lerpf(from.y, _ledge.y, clampf(part * 2.0, 0.0, 1.0))).round()
	if ActWorld.solid(box()):         # a block came in between
		position = before
		return go("air")
	if part >= 1.0:
		on_floor = _floor_below()
		go("stand")

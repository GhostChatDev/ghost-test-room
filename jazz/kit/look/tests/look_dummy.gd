extends Node2D
## A drawn swordsman and his victim for the tests of the motion viewer. "clean" is a sound blow; each other move has one planted fault;
## "button" is the clean blow, but only when ui_accept is pressed (press=ui_accept:3-2). In the moves of INSIDE the smear hangs on the hero and he
## does not name it: "inside" is right, "inside_off" floats; "early" shows the strike from the 3rd step of the wind-up on; "painted": he draws it himself;
## "named": it hangs on him, floats and he names it; "sheathed": at rest there is no blade, it is a child that is shown with the blow.
##   kit/look/film.sh clean torn smear hidden no_windup slide stage=kit/look/tests/look_dummy.gd

const MOVES: Array[String] = ["clean", "torn", "smear", "hidden", "no_windup", "slide", "button", "inside", "inside_off", "early", "painted", "sheathed", "named"]
const INSIDE: Array[String] = ["inside", "inside_off", "early", "painted", "sheathed"]
const STARTUP: int = 8
const ACTIVE: int = 4
const RECOVERY: int = 14
const HIT: int = 11                      # the step that lands
const FREEZE: int = 5
const REST: Array = [30.0, 0.0, 6.0, 6.0]        # degrees of the blade (up = plus), lean, front foot, back foot
const WIND: Array = [150.0, -7.0, 6.0, 9.0]
const DONE: Array = [-40.0, 9.0, 15.0, 9.0]

var hero: Hero
var on_him: bool = false              # the smear is a child of the hero
var foe := Foe.new()
var smear := Smear.new()
var flash := Flash.new()


class Hero extends Node2D:
	var move: String = ""
	var step: int = 0                    # of the game, stands still in the freeze
	var pause: int = 0
	var held: bool = false
	var sword: Node2D                    # null: he draws his blade himself
	var clock: int = 0
	var pose: Array = REST.duplicate()
	var before: Array = REST.duplicate()

	func _init() -> void:
		add_to_group("look")

	func look_moves() -> Array[String]:
		return MOVES

	func look_play(which: String) -> void:
		move = which if which != "button" else ""
		step = 0

	func look_busy() -> bool:
		return move != ""

	func look_frozen() -> bool:
		return held

	func look_phase() -> String:
		return "loop" if move == "" else "startup" if step <= STARTUP else "active" if step <= STARTUP + ACTIVE else "recovery"

	func neck() -> Vector2:
		return Vector2(pose[1], -44)

	func hand(p: Array = pose) -> Vector2:
		return Vector2(p[1], -40) + Vector2.from_angle(-deg_to_rad(p[0])) * 14.0

	func tip(p: Array = pose) -> Vector2:
		return hand(p) + Vector2.from_angle(-deg_to_rad(p[0])) * 30.0

	func ribbon() -> Vector2:                # moves on while he stands
		return neck() + Vector2(-20, 6.0 * sin(clock * 0.5) + 4)

	func look_points() -> Dictionary:
		return {"tip": position + tip(), "hand": position + hand(), "feet": position, "loose_ribbon": position + ribbon()}

	func _physics_process(_delta: float) -> void:
		clock += 1
		held = pause > 0
		queue_redraw()
		if sword != null:
			sword.queue_redraw()
		if held:
			pause -= 1
			return
		before = pose.duplicate()
		if move == "" and Input.is_action_just_pressed("ui_accept"):
			look_play("clean")
		if move == "":
			return
		step += 1
		if step > STARTUP + ACTIVE + RECOVERY:
			move = ""
			step = 0
			pose = REST.duplicate()
			return
		var from := REST
		var to := WIND
		var t := sin(minf(step / 6.0, 1.0) * PI * 0.5)
		if step > STARTUP:
			from = WIND
			to = DONE
			t = float(step - STARTUP) / ACTIVE
		if step > STARTUP + ACTIVE:
			from = DONE
			to = REST
			t = smoothstep(0.2, 1.0, float(step - STARTUP - ACTIVE) / RECOVERY)
		if move == "no_windup" and step <= STARTUP:
			t = 0.0
		if move == "early" and step <= STARTUP + 1:
			to = lerp_all(WIND, DONE, 1.0 / ACTIVE) if step > 2 else WIND
			from = to if step > 2 else REST
		for i in 4:
			pose[i] = lerpf(from[i], to[i], t)
		if move == "slide" and step > STARTUP and step <= STARTUP + ACTIVE + RECOVERY:
			position.x += 1.5              # both feet stand, and he glides
		if step == HIT:
			pause = FREEZE

	func lerp_all(a: Array, b: Array, t: float) -> Array:
		return range(4).map(func(i: int) -> float: return lerpf(a[i], b[i], t))

	func _draw() -> void:
		var hip := Vector2(pose[1] * 0.4, -24)
		var blue := Color("3a6ad0")
		for foot: float in [-pose[3], pose[2]]:
			draw_line(hip, Vector2(foot, -2), Color("2a3f80"), 6.0)
			draw_rect(Rect2(foot - 4, -4, 9, 4), Color("f0f0f0"))
		draw_line(hip, neck(), blue, 11.0)
		draw_circle(neck() + Vector2(1, -8), 7.0, Color("e0a880"))
		draw_line(neck() + Vector2(-3, 0), ribbon(), Color("e05030"), 4.0)
		var torn := Vector2(16, -9) if move == "torn" and step > STARTUP and step <= STARTUP + ACTIVE else Vector2.ZERO
		draw_line(Vector2(pose[1], -40), hand(), blue.lightened(0.2), 5.0)
		if sword == null:
			draw_line(hand() + torn, tip() + torn, Color("d8e8f0"), 4.0)
		if move == "painted" and step > STARTUP and step <= STARTUP + ACTIVE:
			Smear.arc(self, self, Vector2.ZERO)


class Named extends Hero:                      # says who draws his smear
	func look_smear() -> CanvasItem:
		return get_parent().smear


class Foe extends Node2D:
	func _init() -> void:
		add_to_group("look_foe")

	func _draw() -> void:
		draw_line(Vector2(0, -22), Vector2(0, -44), Color("607048"), 12.0)
		draw_circle(Vector2(0, -52), 7.0, Color("90a070"))
		for x: float in [-5.0, 5.0]:
			draw_line(Vector2(0, -24), Vector2(x, 0), Color("405030"), 6.0)


class Smear extends Node2D:                    # an arc between the last and this place of the blade
	var hero: Hero

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if hero.move in ["", "painted"] or hero.step <= STARTUP or hero.step > STARTUP + ACTIVE:
			return
		arc(self, hero, (hero.position if get_parent() != hero else Vector2.ZERO) + (Vector2(20, -20) if hero.move in ["smear", "inside_off", "named"] else Vector2.ZERO))

	static func arc(on: CanvasItem, hero: Hero, off: Vector2) -> void:
		var fan := PackedVector2Array()
		var back := PackedVector2Array()
		for i in 7:
			var p: Array = hero.pose.duplicate()
			p[0] = lerpf(hero.before[0], hero.pose[0], i / 6.0)
			fan.append(hero.tip(p) + off)
			back.append(hero.tip(p).lerp(hero.hand(p), 0.5 * i / 6.0 + 0.1) + off)
		back.reverse()
		on.draw_colored_polygon(fan + back, Color("fff0a0"))


class Flash extends Node2D:                    # a small light where it lands, or one that swallows him
	var hero: Hero

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if hero.move != "" and hero.step == HIT:
			draw_circle(hero.position + Vector2(40, -40), 5.0, Color.WHITE)
			if hero.move == "hidden":
				draw_circle(hero.position + Vector2(8, -32), 26.0, Color("ffe8b0"))


func look_for(move: String) -> void:
	hero = Hero.new() if move in INSIDE else Named.new()
	on_him = move in INSIDE or move == "named"
	if move == "sheathed":
		var sword := Node2D.new()
		hero.sword = sword
		hero.add_child(sword)
		sword.draw.connect(func() -> void:
			if hero.move != "":
				sword.draw_line(hero.hand(), hero.tip(), Color("d8e8f0"), 4.0))


func _ready() -> void:
	if hero == null:
		look_for("")
	smear.hero = hero
	flash.hero = hero
	foe.position.x = 44
	for n: Node2D in [foe, hero, smear, flash]:
		n.position += Vector2(200, 200)
		add_child(n)
	if on_him:
		smear.reparent(hero)
	for n: Node2D in [smear, flash]:
		n.position = Vector2.ZERO


func _draw() -> void:
	draw_rect(Rect2(-400, -400, 1600, 600), Color("30384a"))
	draw_rect(Rect2(-400, 200, 1600, 300), Color("20242e"))


func _physics_process(_delta: float) -> void:
	if hero.pause == FREEZE:                   # it lands with two sounds
		var box := LookEye.kit_class("SndBox")
		if box != null:
			for id: String in ["look_swing", "look_thud"]:
				box.get("counts")[id] = box.get("counts").get(id, 0) + 1

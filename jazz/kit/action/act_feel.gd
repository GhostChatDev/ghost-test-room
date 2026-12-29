class_name ActFeel
extends Resource
## How a hero moves and fights, as numbers. Start from a preset and change what you like:
##   var feel := ActFeel.preset("blade"); feel.run_speed = 2.2; feel.lock("air_dash"); ... feel.unlock("air_dash")
## Lengths in px, speeds in px per step, times in steps (60 a second).
## A px means little by itself: 2 px a step is fast for a hero of 26 px and slow motion for one of 240. in_bodies() gives the
## numbers in body heights, the same measure for every picture. scaled(k) makes the same hero k times as tall.

@export var title: String = "blade"
@export_group("Body")
@export var size: Vector2i = Vector2i(12, 26)
@export var crouch_height: int = 16
@export var max_hp: int = 16
@export var grown: float = 1.0            # times as tall as the small heroes; scaled() counts along
@export_group("Run")
@export var run_speed: float = 2.0
@export var run_steps: int = 4            # from rest to full speed
@export var stop_steps: int = 3           # from full speed to rest
@export var look_ahead: float = 0.0       # part of the picture's width the ActCamera sees more of the way at full run, 0.15 to 0.25; 0: always 28 px of 180 lines
@export var air_steps: int = 5            # from rest to full speed in the air
@export var air_stop: int = 6             # and to rest; high numbers keep the swing
@export_group("Jump")
@export var jump_height: float = 50.0
@export var rise_steps: int = 20          # to the top
@export var fall_ratio: float = 1.0       # how much heavier it falls than it rises
@export var fall_max: float = 5.0
@export var apex_part: float = 1.0        # pull near the top while the button is held: at 0.5 it floats a moment there; the height stays the same
@export var hard_rest: int = 0            # steps after a hard landing (weight 3 and 4) in which the stick is not heard; every button is
@export var jump_cut: float = 0.35        # what is left of the rise when the button is let go; 1 is a fixed jump
@export var coyote: int = 6               # steps after an edge in which a jump still counts
@export var buffer: int = 5               # steps a press waits for its moment
@export var attack_buffer: int = 12       # the same for an attack, so a chain needs no exact fingers
@export var corner: int = 4               # px of help at corners
@export var air_jumps: int = 0
@export var air_jump_height: float = 40.0
@export_group("Dash")
@export_enum("none", "dash", "backdash", "roll") var dash: String = "dash"
@export var dash_speed: float = 3.5
@export var dash_steps: int = 24
@export var dash_rest: int = 4            # steps until the next one
@export var dash_safe: Vector2i = Vector2i.ZERO   # from step x to step y of it nothing hurts
@export var dash_hold: bool = false       # letting go ends it early
@export var dash_jump: bool = true        # a jump out of it keeps the speed until the floor
@export var air_dashes: int = 1
@export var air_dash_steps: int = 18
@export_group("Walls and ledges")
@export var wall_slide: float = 1.2       # fastest slide down; 0: no walls
@export var wall_reach: int = 3           # px from which a kick still counts
@export var kick_height: float = 42.0
@export var kick_speed: float = 2.4
@export var kick_lock: int = 7            # steps in which the stick is not heard
@export var ledge: bool = false
@export var ledge_steps: int = 14         # to climb up
@export var ladder_speed: float = 1.5     # 0: no ladders
@export_group("Being hurt")
@export var hurt_steps: int = 18          # helpless
@export var hurt_knock: Vector2 = Vector2(1.6, 2.2)
@export var safe_steps: int = 60          # nothing hurts again, counted from the hit
@export var regain_steps: int = 0         # steps in which hitting back returns lost health; 0: off
@export var regain_part: float = 0.5      # health returned for each point of damage
@export var parry: int = 0                # steps in which a blow is turned away; 0: off
@export var parry_recovery: int = 16
@export_group("Attacks")
@export var attacks: Dictionary = {}      # name -> ActAttack
@export var chain: Array[String] = []     # on the ground, one after the other
@export var air_chain: Array[String] = []
@export var specials: Dictionary = {}     # "up", "crouch" (down on the ground), "dash", "air_up", "air_down" -> name of an attack
@export var apart: int = -1               # px of air a blow leaves between him and the foe before him when it carries him forward; -1: he goes on, into it
@export var chain_wait: int = 10          # steps after an attack in which the chain still goes on
@export var gun: Dictionary = {}          # see ActHero.shoot; empty: no gun
@export var eight_ways: bool = false      # aims with the stick
@export_group("What is not there yet")
@export var off: Array[String] = []       # "dash", "air_dash", "wall", "air_jump", "ledge", "ladder", "parry", "gun", "crouch", or an attack

## Which action may start in which state. An attack has its own table (ActAttack.cancel). Change it for one feel with `table`.
const TABLE: Dictionary = {
	"stand": ["jump", "dash", "attack", "shoot", "parry", "crouch", "ladder"],
	"crouch": ["jump", "dash", "attack", "shoot", "parry"],
	"air": ["jump", "dash", "attack", "shoot", "ladder"],
	"wall": ["jump", "dash", "attack", "shoot"],
	"dash": ["jump", "attack", "shoot"],
	"roll": [],
	"backdash": ["jump", "attack"],
	"ladder": ["jump", "attack", "shoot"],
	"ledge": ["jump"],
	"climb_up": [], "parry": [], "hurt": [], "dead": [], "attack": [],
}
@export var table: Dictionary = TABLE.duplicate(true)


const APEX: int = 4                       # near the top: as slow as in the last 4 steps of the rise


## Pull per step while rising: after a jump speed of rise_steps times this, step n moves (rise_steps - n + 1) times this,
## so the top is exactly jump_height after exactly rise_steps.
func gravity() -> float:
	return 2.0 * jump_height / (rise_steps * (rise_steps + 1))


## How much taller than the small heroes it is; never below 1. For the few px that no preset names.
func tall() -> float:
	return maxf(grown, size.y / 34.0)


## Speed up for a jump of that height under the same pull.
func speed_for(height: float) -> float:
	var g := gravity()
	var h := maxf(height - 0.5 * APEX * APEX * g * (1.0 / apex_part - 1.0), height * 0.5)     # less what the slow top adds
	return g * (sqrt(1.0 + 8.0 * h / g) - 1.0) / 2.0


func has(skill: String) -> bool:
	return not skill in off


func lock(skill: String) -> void:
	if not skill in off:
		off.append(skill)


func unlock(skill: String) -> void:
	off.erase(skill)


func add(list: Array) -> void:
	for data: Dictionary in list:
		attacks[data.name] = ActAttack.from(data)


func problems() -> Array[String]:
	var out: Array[String] = []
	for key: String in attacks:
		out.append_array((attacks[key] as ActAttack).problems())
	for key: String in chain + air_chain + specials.values():
		if not attacks.has(key):
			out.append("%s: there is no attack '%s'" % [title, key])
	if rise_steps < 1 or jump_height <= 0.0:
		out.append("%s: a jump needs a height and at least 1 step" % title)
	return out


## Run in body heights a second; jump, reach of the first blow and way of one dash in body heights.
func in_bodies() -> Dictionary:
	var first: ActAttack = attacks[chain[0]] if not chain.is_empty() else null
	return {"run": run_speed * 60.0 / size.y, "jump": jump_height / size.y,
		"reach": float(first.box.end.x) / size.y if first != null else 0.0, "dash": dash_speed * dash_steps / size.y if dash != "none" else 0.0}


## The same hero for another picture: every px grows, every step stays. ActFeel.preset("blade").scaled(1.5) is 39 px tall, for 480 x 270.
func scaled(k: float) -> ActFeel:
	var f := duplicate(true) as ActFeel
	f.size = Vector2i((Vector2(size) * k).round())
	f.grown = grown * k
	for px: String in ["crouch_height", "corner", "wall_reach"]:
		f.set(px, roundi(int(get(px)) * k))
	f.apart = roundi(apart * k) if apart >= 0 else apart
	for px: String in ["run_speed", "jump_height", "air_jump_height", "fall_max", "dash_speed", "wall_slide", "kick_height", "kick_speed", "ladder_speed"]:
		f.set(px, float(get(px)) * k)
	f.hurt_knock = hurt_knock * k
	f.attacks = {}
	for key: String in attacks:
		f.attacks[key] = (attacks[key] as ActAttack).scaled(k)
	for shot: Dictionary in [f.gun, f.gun.get("charged", {})]:
		ActAttack.grow(shot, ActPattern.SHOT_PX, k)
	return f


## The heroes of a small picture, 24 to 28 px tall. "pixel480" is one of 72 px for 480 x 270, "painted" one of 240 px for 1920 x 1080.
static func names() -> Array[String]:
	return ["blade", "gunner", "hunter", "runner"]


## A fresh copy every time.
static func preset(which: String) -> ActFeel:
	var f := ActFeel.new()
	f.title = which
	match which:
		"blade": _blade(f)
		"gunner": _gunner(f)
		"hunter": _hunter(f)
		"runner": _runner(f)
		"painted": _painted(f)
		"pixel480": _pixel480(f)
		_: push_error("ActFeel: there is no preset '%s'" % which)
	return f


## Dash, keep the speed in the jump, climb by kicks, cut and be gone.
static func _blade(f: ActFeel) -> void:
	f.add([
		{"name": "slash_1", "clip": "sword_1", "startup": 3, "active": 4, "recovery": 12, "box": Rect2i(2, -26, 32, 22), "weight": "mid", "damage": 2, "lunge": 0.6, "cuts_shots": true,
			"cancel": {"next": 9, "dash": 10, "jump": 10}, "cancel_hit": {"next": 7, "dash": 6, "jump": 6}},
		{"name": "slash_2", "clip": "sword_2", "startup": 3, "active": 4, "recovery": 13, "box": Rect2i(0, -24, 34, 20), "weight": "mid", "damage": 2, "lunge": 0.8, "cuts_shots": true,
			"cancel": {"next": 9, "dash": 11, "jump": 11}, "cancel_hit": {"next": 7, "dash": 6, "jump": 6}},
		{"name": "slash_3", "clip": "sword_3", "startup": 6, "active": 5, "recovery": 18, "box": Rect2i(-6, -34, 44, 36), "weight": "heavy", "damage": 5, "knock": 3.0, "launch": 2.5, "lunge": 1.4, "cuts_shots": true,
			"cancel": {"dash": 22}, "cancel_hit": {"dash": 10, "jump": 12}},
		{"name": "rise", "clip": "sword_up", "startup": 4, "active": 7, "recovery": 14, "box": Rect2i(-2, -44, 28, 42), "weight": "mid", "damage": 3, "knock": 0.4, "launch": 5.2, "stun": 30,
			"cancel_hit": {"jump": 7, "dash": 8}},
		{"name": "air_slash", "clip": "sword_air", "startup": 3, "active": 5, "recovery": 9, "box": Rect2i(-8, -32, 40, 36), "weight": "mid", "damage": 2, "knock": 0.8, "launch": 2.8, "stun": 26, "hang": true, "cuts_shots": true,
			"cancel": {"next": 10, "dash": 9}, "cancel_hit": {"next": 8, "dash": 6, "jump": 6}},
		{"name": "dash_cut", "clip": "sword_2", "startup": 2, "active": 6, "recovery": 14, "box": Rect2i(0, -22, 36, 18), "weight": "mid", "damage": 3, "knock": 2.0, "lunge": 2.6, "cuts_shots": true, "cancel_hit": {"jump": 5, "next": 8}},
	])
	f.chain = ["slash_1", "slash_2", "slash_3"]
	f.air_chain = ["air_slash", "air_slash"]
	f.specials = {"up": "rise", "dash": "dash_cut"}
	f.gun = {"speed": 5.0, "every": 9, "max": 3, "damage": 1, "auto": false, "size": 5, "charge": 45, "charged": {"damage": 5, "weight": "heavy", "size": 12, "pierce": true, "speed": 5.5, "freeze": 5}}


## For a painted picture of 1920 x 1080: 240 px tall, as fast as the small ones when you measure in body heights. Four blows
## that grow, a launcher and a long time in the air (recipe 3 of chapter 18). Its foes: ActFoe.make(...).scaled(9.2); the numbers
## of the small ones let them sail away.
static func _painted(f: ActFeel) -> void:
	f.max_hp = 100
	f.size = Vector2i(104, 240)
	f.grown = 9.2
	f.crouch_height = 148
	f.run_speed = 16.0
	f.run_steps = 5
	f.jump_height = 408.0
	f.fall_ratio = 1.8
	f.fall_max = 46.0
	f.jump_cut = 0.4
	f.corner = 36
	f.air_jumps = 1
	f.air_jump_height = 340.0
	f.dash = "roll"
	f.dash_speed = 22.0
	f.dash_steps = 18
	f.dash_rest = 6
	f.dash_safe = Vector2i(1, 11)
	f.dash_jump = false
	f.air_dashes = 0
	f.wall_slide = 0.0
	f.wall_reach = 24
	f.kick_height = 340.0
	f.kick_speed = 20.0
	f.ladder_speed = 13.0
	f.hurt_knock = Vector2(15.0, 20.0)
	f.chain_wait = 18
	f.add([
		{"name": "cut_1", "clip": "sword_1", "startup": 4, "active": 3, "recovery": 8, "box": Rect2i(10, -224, 300, 190), "weight": "mid", "damage": 8, "knock": 12.0, "lunge": 7.0, "cancel": {"next": 10, "dash": 10, "jump": 11}, "cancel_hit": {"next": 8, "up": 7, "dash": 7, "jump": 8}},
		{"name": "cut_2", "clip": "sword_2", "startup": 4, "active": 3, "recovery": 8, "box": Rect2i(0, -216, 310, 180), "weight": "mid", "damage": 8, "knock": 12.0, "lunge": 7.0, "cancel": {"next": 10, "dash": 10, "jump": 11}, "cancel_hit": {"next": 8, "up": 7, "dash": 7, "jump": 8}},
		{"name": "cut_3", "clip": "sword_1", "startup": 5, "active": 3, "recovery": 10, "box": Rect2i(0, -240, 330, 210), "weight": "heavy", "damage": 10, "knock": 16.0, "lunge": 9.0, "cancel": {"next": 12, "dash": 13}, "cancel_hit": {"next": 9, "up": 8, "dash": 8, "jump": 9}},
		{"name": "cut_4", "clip": "sword_3", "startup": 8, "active": 4, "recovery": 18, "box": Rect2i(-40, -330, 420, 340), "weight": "finisher", "damage": 18, "knock": 28.0, "launch": 22.0, "lunge": 12.0, "cancel": {"dash": 24}, "cancel_hit": {"dash": 13, "jump": 16}},
		{"name": "launcher", "clip": "sword_up", "startup": 8, "active": 5, "recovery": 12, "box": Rect2i(-20, -400, 280, 390), "weight": "heavy", "damage": 8, "knock": 3.0, "launch": 41.0, "stun": 40, "cancel_hit": {"jump": 9, "dash": 13}},
		{"name": "air_cut", "clip": "sword_air", "startup": 4, "active": 4, "recovery": 9, "box": Rect2i(-60, -300, 380, 330), "weight": "mid", "damage": 8, "knock": 5.0, "launch": 20.0, "stun": 30, "hang": true, "cancel": {"next": 11, "dash": 11, "jump": 10}, "cancel_hit": {"next": 8, "dash": 8, "jump": 8}},
		{"name": "slam", "clip": "axe_kick", "startup": 8, "active": 60, "recovery": 14, "box": Rect2i(-90, -170, 180, 200), "weight": "finisher", "damage": 12, "slam": 68.0, "launch": 26.0, "knock": 14.0, "land_box": Rect2i(-280, -130, 560, 150), "shake": 0.2},
	])
	f.chain = ["cut_1", "cut_2", "cut_3", "cut_4"]
	f.air_chain = ["air_cut", "air_cut", "air_cut"]
	f.specials = {"up": "launcher", "air_down": "slam"}


## For a drawn hero of 72 px in a picture of 480 x 270: the blade hero in body heights, with a float at the top of the jump and blows that
## climb in weight. Three cuts; up + blow lifts the foe and holding jump goes up behind it; three cuts in the air hold both there; down +
## blow drops on it, throws it to the floor and bounces off. "final" is the one blow for which the world stops 12 steps: down + blow on the
## floor, up + blow in the air, or feel.lock("final") until the game gives it away. Its foes: ActFoe.make(kind, {"bounce": 0.5}).scaled(feel.grown).
static func _pixel480(f: ActFeel) -> void:
	f.max_hp = 20
	f.size = Vector2i(28, 72)
	f.grown = 2.77
	f.crouch_height = 44
	f.run_speed = 5.75
	f.run_steps = 5
	f.stop_steps = 4
	f.look_ahead = 0.22
	f.air_steps = 6
	f.air_stop = 8
	f.jump_height = 138.0
	f.fall_ratio = 1.5
	f.fall_max = 15.0
	f.apex_part = 0.5
	f.buffer = 6
	f.corner = 11
	f.dash_speed = 10.0
	f.dash_steps = 18
	f.dash_safe = Vector2i(1, 10)
	f.air_dash_steps = 14
	f.wall_slide = 3.3
	f.wall_reach = 8
	f.kick_height = 116.0
	f.kick_speed = 6.6
	f.ladder_speed = 4.2
	f.hurt_knock = Vector2(4.4, 6.1)
	f.chain_wait = 14
	f.apart = 26
	f.add([
		{"name": "cut_1", "clip": "sword_1", "startup": 3, "active": 4, "recovery": 12, "box": Rect2i(4, -66, 88, 52), "weight": "light", "damage": 2, "knock": 2.5, "lunge": 4.7, "lunge_in": 3, "cuts_shots": true,
			"cancel": {"next": 9, "dash": 10, "jump": 10}, "cancel_hit": {"next": 7, "up": 6, "dash": 5, "jump": 6}},
		{"name": "cut_2", "clip": "sword_2", "startup": 3, "active": 4, "recovery": 13, "box": Rect2i(0, -62, 94, 52), "weight": "mid", "damage": 2, "knock": 3.0, "lunge": 5.7, "lunge_in": 3, "cuts_shots": true,
			"cancel": {"next": 9, "dash": 10, "jump": 10}, "cancel_hit": {"next": 7, "up": 6, "dash": 5, "jump": 6}},
		{"name": "cut_3", "clip": "sword_3", "startup": 6, "active": 5, "recovery": 17, "box": Rect2i(-14, -92, 118, 96), "weight": "heavy", "damage": 4, "knock": 4.0, "stun": 24, "lunge": 9.0, "lunge_in": 3, "cuts_shots": true,
			"cancel": {"dash": 20}, "cancel_hit": {"up": 9, "crouch": 9, "dash": 9, "jump": 11}},
		{"name": "lift", "clip": "sword_up", "startup": 4, "active": 7, "recovery": 14, "box": Rect2i(-8, -130, 88, 126), "weight": "heavy", "damage": 3, "knock": 0.3, "launch": 12.0, "stun": 30, "follow": 118.0, "lunge": 8.0, "lunge_in": 3,
			"cancel_hit": {"jump": 7, "dash": 8}},
		{"name": "air_1", "clip": "sword_air", "startup": 3, "active": 4, "recovery": 9, "box": Rect2i(-14, -84, 104, 92), "weight": "light", "damage": 2, "knock": 0.3, "launch": 5.5, "stun": 26, "hold": 10, "hang": true, "cuts_shots": true,
			"cancel": {"next": 10, "dash": 9}, "cancel_hit": {"next": 8, "air_down": 7, "dash": 6, "jump": 6}},
		{"name": "air_2", "clip": "sword_air_2", "startup": 3, "active": 4, "recovery": 9, "box": Rect2i(-14, -96, 104, 100), "weight": "mid", "damage": 2, "knock": 0.3, "launch": 5.5, "stun": 26, "hold": 12, "hang": true, "cuts_shots": true,
			"cancel": {"next": 10, "dash": 9}, "cancel_hit": {"next": 8, "air_down": 7, "dash": 6, "jump": 6}},
		{"name": "air_3", "clip": "sword_air_3", "startup": 6, "active": 4, "recovery": 13, "box": Rect2i(-28, -100, 128, 112), "weight": "heavy", "damage": 4, "knock": 0.3, "launch": 7.5, "stun": 30, "hold": 14, "hang": true, "cuts_shots": true,
			"cancel": {"dash": 15}, "cancel_hit": {"air_down": 9, "air_up": 9, "dash": 9, "jump": 9}},
		{"name": "drop", "clip": "sword_down", "startup": 8, "active": 60, "recovery": 12, "box": Rect2i(-32, -46, 76, 62), "weight": "finisher", "damage": 5, "knock": 1.0, "launch": -20.0, "slam": 20.0, "lunge": 9.0, "bounce": 9.0,
			"land_box": Rect2i(-84, -40, 168, 44), "shake": 0.1, "cancel_hit": {}},
		{"name": "final", "clip": "sword_final", "startup": 12, "active": 6, "recovery": 28, "box": Rect2i(-40, -120, 190, 156), "weight": "finisher", "damage": 20, "knock": 12.0, "launch": 11.0, "freeze": 12, "shake": 0.24, "still": true, "stage": Vector2(70, 36), "cuts_shots": true, "pierces_guard": true,
			"cancel_hit": {"dash": 24, "jump": 24}},
	])
	f.chain = ["cut_1", "cut_2", "cut_3"]
	f.air_chain = ["air_1", "air_2", "air_3"]
	f.specials = {"up": "lift", "crouch": "final", "air_down": "drop", "air_up": "final"}


## Always on the run, one honest jump, fire to eight sides.
static func _gunner(f: ActFeel) -> void:
	f.max_hp = 3
	f.run_speed = 1.75
	f.run_steps = 1
	f.stop_steps = 1
	f.air_steps = 1
	f.air_stop = 1
	f.jump_height = 52.0
	f.jump_cut = 1.0
	f.fall_max = 4.5
	f.dash = "none"
	f.air_dashes = 0
	f.wall_slide = 0.0
	f.eight_ways = true
	f.hurt_steps = 24
	f.safe_steps = 90
	f.gun = {"speed": 5.0, "every": 7, "max": 8, "damage": 1, "auto": true, "size": 4}
	f.add([{"name": "knife", "clip": "jab_r", "startup": 3, "active": 3, "recovery": 9, "box": Rect2i(2, -22, 18, 16), "weight": "mid", "damage": 3, "cancel": {"jump": 7, "shoot": 9}}])
	f.chain = ["knife"]
	f.air_chain = ["knife"]


## Heavier steps, a blade with reach, a quick step back; more is found on the way.
static func _hunter(f: ActFeel) -> void:
	f.max_hp = 40
	f.size = Vector2i(12, 28)
	f.run_speed = 1.5
	f.run_steps = 6
	f.stop_steps = 5
	f.air_steps = 9
	f.air_stop = 14
	f.jump_height = 46.0
	f.fall_ratio = 1.25
	f.jump_cut = 0.45
	f.dash = "backdash"
	f.dash_speed = 3.0
	f.dash_steps = 18
	f.dash_rest = 10
	f.dash_safe = Vector2i(0, 6)
	f.dash_jump = false
	f.air_dashes = 0
	f.wall_slide = 0.0
	f.air_jumps = 1
	f.off = ["air_jump"]
	f.hurt_knock = Vector2(2.2, 2.8)
	f.hurt_steps = 24
	f.regain_steps = 90
	f.add([
		{"name": "cut", "clip": "sword_1", "startup": 6, "active": 4, "recovery": 14, "box": Rect2i(4, -26, 38, 16), "weight": "heavy", "damage": 4, "knock": 1.8, "stun": 14, "cancel": {"dash": 15}, "cancel_hit": {"next": 13, "dash": 11}},
		{"name": "cut_back", "clip": "sword_2", "startup": 6, "active": 4, "recovery": 18, "box": Rect2i(2, -28, 40, 20), "weight": "heavy", "damage": 5, "knock": 2.6, "stun": 14, "lunge": 0.8, "cancel": {"dash": 18}, "cancel_hit": {"dash": 11}},
		{"name": "low_cut", "clip": "sweep", "startup": 5, "active": 4, "recovery": 12, "box": Rect2i(2, -12, 38, 10), "weight": "mid", "damage": 3, "cancel": {"dash": 14}},
		{"name": "air_cut", "clip": "sword_air", "startup": 4, "active": 6, "recovery": 10, "box": Rect2i(0, -28, 38, 26), "weight": "heavy", "damage": 4, "knock": 1.5, "stun": 14},
		{"name": "drop_kick", "clip": "flying_kick", "startup": 3, "active": 40, "recovery": 6, "box": Rect2i(-6, -8, 14, 12), "weight": "mid", "damage": 3, "slam": 4.5, "bounce": 4.4, "knock": 0.0},
	])
	f.chain = ["cut", "cut_back"]
	f.air_chain = ["air_cut"]
	f.specials = {"crouch": "low_cut", "air_down": "drop_kick"}


## Never stands still: roll through, pull up on ledges, come down hard.
static func _runner(f: ActFeel) -> void:
	f.max_hp = 30
	f.run_speed = 2.4
	f.run_steps = 5
	f.jump_height = 54.0
	f.rise_steps = 19
	f.fall_ratio = 1.15
	f.air_jumps = 1
	f.air_jump_height = 44.0
	f.dash = "roll"
	f.dash_speed = 3.4
	f.dash_steps = 22
	f.dash_rest = 6
	f.dash_safe = Vector2i(1, 17)
	f.dash_jump = false
	f.air_dashes = 0
	f.wall_slide = 1.6
	f.ledge = true
	f.parry = 9
	f.regain_steps = 60
	f.table["roll"] = ["jump"]
	f.add([
		{"name": "chop_1", "clip": "sword_1", "startup": 4, "active": 3, "recovery": 11, "box": Rect2i(0, -26, 30, 22), "weight": "mid", "damage": 3, "lunge": 0.8, "cancel": {"next": 9, "dash": 7, "jump": 9}},
		{"name": "chop_2", "clip": "sword_2", "startup": 4, "active": 3, "recovery": 11, "box": Rect2i(0, -26, 30, 22), "weight": "mid", "damage": 3, "lunge": 0.8, "cancel": {"next": 9, "dash": 7, "jump": 9}},
		{"name": "chop_3", "clip": "sword_3", "startup": 8, "active": 4, "recovery": 18, "box": Rect2i(-4, -36, 42, 38), "weight": "finisher", "damage": 8, "knock": 3.2, "launch": 3.0, "lunge": 1.0, "cancel": {"dash": 14}},
		{"name": "air_chop", "clip": "sword_air", "startup": 4, "active": 4, "recovery": 9, "box": Rect2i(-6, -30, 38, 34), "weight": "mid", "damage": 3, "launch": 2.6, "stun": 24, "hang": true, "cancel": {"next": 10, "jump": 8}},
		{"name": "slam", "clip": "axe_kick", "startup": 9, "active": 60, "recovery": 14, "box": Rect2i(-10, -18, 20, 22), "weight": "finisher", "damage": 6, "slam": 7.5, "launch": 3.0, "knock": 1.5, "land_box": Rect2i(-30, -14, 60, 16), "shake": 0.4, "cancel_hit": {}},
	])
	f.chain = ["chop_1", "chop_2", "chop_3"]
	f.air_chain = ["air_chop", "air_chop"]
	f.specials = {"air_down": "slam"}

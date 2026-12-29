class_name GameData
extends RefCounted
## Every number, colour, word and the room itself. Change it here, run `check`, play.
## Lengths in px of the picture, times in steps (60 a second), speeds in px a step. The hero is 72 px tall, a tile of the room 24.

## How much of the world one sees. The window (project.godot) is a whole multiple of it. ROOM must be at least as large.
const PICTURE: Vector2i = Vector2i(480, 270)        # after a change bake the place again: the first lines of place.gd

## Of the words and the goal. Those of the hero, the foe and the place stand in hero_body.gd, foe_body.gd and place.gd.
const COLOURS: Dictionary = {
	"light": Color("#ffe2a0"), "goal": Color("#ffd15c"), "line": Color("#10142a"), "ink": Color("#f4f0e0"), "soft": Color("#8fb4bc"), "health": Color("#ff6a4d"),
}

## The hero: all numbers of this preset (kit/action/act_feel.gd shows them), and here those that you want different. Every name of ActFeel may stand here.
## chain: X, X, X. air_chain: the same in the air. specials: "up" (up + X), "crouch" (down + X), "dash" (X in a dash), "air_up", "air_down".
const PRESET: String = "pixel480"
const HERO: Dictionary = {
	"max_hp": 12,
	"run_speed": 5.75, "run_steps": 5, "stop_steps": 4,
	"jump_height": 138.0, "rise_steps": 20, "fall_ratio": 1.5, "apex_part": 0.5, "jump_cut": 0.35,
	"dash_speed": 10.0, "dash_steps": 18, "air_dash_steps": 14, "dash_rest": 4, "dash_safe": Vector2i(0, 11),      # in these steps of a dash nothing hurts him
	"parry": 10, "parry_recovery": 9,              # so many steps after the tap on guard a blow is turned away, and so long he stands open if none came
	"chain": ["cut_1", "cut_2", "cut_3"], "air_chain": ["air_1", "air_2", "air_3"],
	"specials": {"up": "lift", "air_down": "drop", "crouch": "final", "air_up": "final"},
}

## Blows of your own, or one of the preset written anew. The preset has cut_1 cut_2 cut_3 lift air_1 air_2 air_3 drop final: copy a line of it.
## clip: its picture (kit/draw/drw_moves.gd, or own_moves in hero_body.gd). startup: winds up, active: hits, recovery: open. box: from the feet, facing right.
## weight: "light", "mid", "heavy" or "finisher": how long the world stops, shake, sparks and sound all follow from it. cancel: from which step on what may start.
const MOVES: Array[Dictionary] = [
	{"name": "cut_2", "clip": "sword_2", "startup": 3, "active": 4, "recovery": 13, "box": Rect2i(0, -62, 94, 52), "weight": "mid", "damage": 2, "knock": 4.4, "lunge": 5.7, "lunge_in": 3, "cuts_shots": true,
		"cancel": {"next": 9, "dash": 10, "jump": 10}, "cancel_hit": {"next": 8, "up": 6, "dash": 5, "jump": 6}},
	{"name": "cut_3", "clip": "sword_3", "startup": 7, "active": 5, "recovery": 17, "box": Rect2i(-14, -92, 118, 96), "weight": "heavy", "damage": 4, "knock": 6.0, "launch": 6.0, "stun": 44, "lunge": 9.0, "lunge_in": 3, "cuts_shots": true,
		"cancel": {"dash": 20}, "cancel_hit": {"up": 9, "crouch": 9, "dash": 9, "jump": 11}},
	{"name": "final", "clip": "sword_final", "startup": 12, "active": 6, "recovery": 28, "box": Rect2i(-40, -120, 180, 156), "weight": "finisher", "damage": 12, "knock": 9.0, "launch": 11.0,
		"freeze": 12, "shake": 0.24, "still": true, "cancel_hit": {"dash": 24, "jump": 24}},
]

## What he holds: a name in game/arms.json. How it fights: game/armory.gd.
static var WEAPON: String = "saber"
static var INK: Array = []                           # five colours, dark to light, for what is orange on it; none: as it is drawn

## What the last moment pays (hero.gd): for so many steps after a blow turned away or dashed through, his next blow does so many times the damage.
const EDGE: Dictionary = {"steps": 50, "damage": 2.0, "knock": 5.0, "launch": 7.0, "light": ["5a2a10", "c8761c", "ffc23c", "fff0b0", "ffffff"]}      # light: of the blade in that blow

## The light that a blade, a hit and a dash leave: FxStyle (kit/feel/fx_style.gd). Five colours each, dark to light. signature: the blow that gets everything.
const FEEL: Dictionary = {
	"blade": ["1d2a5e", "3f6fb8", "86c4ec", "dcf6ff", "ffffff"], "ghost": ["4f86b8", "3a5f8c", "2f4a72"], "signature": ["final", "sign"],
}

## The foe: any number of ActFoe.REST and KINDS (kit/action/act_foe.gd). material: what it sounds and breaks like. warn: steps between the sign and the blow.
const FOE: Dictionary = {
	"kind": "walker", "size": Vector2i(34, 72), "hp": 18, "damage": 2, "touch": false, "speed": 1.5, "sight": 104, "rest": 50, "juggle": 12, "bounce": 0.5, "material": "wood",
	"pattern": {"type": "strike", "warn": 28, "active": 6, "lunge": 4.0, "recover": 34, "box": Rect2i(0, -56, 72, 56)},
}

## One sign is one tile. # wall, - platform to jump through, ^ spikes, P hero, f foe, G goal, a..e, h places of HINTS, l lamp, w cloth, hanging from the wall above,
## o coin (game/coins.gd). 1 2 3 ...: the way the test bot walks (two tiles away from an edge it falls over). More signs: kit/action/act_map.gd.
## The pictures of the place, baked from place.gd.
const PLACE: String = "res://art/place"
const TILE: int = 24
const ROOM: Array[String] = [
	"############################################################",
	"#..........................................................#",
	"#..........................................................#",
	"#..........................................................#",
	"#..........................................................#",
	"#.....................................d....................#",
	"#..........................................................#",
	"#..........................................................#",
	"#..........................................................#",
	"#..............................7...........f.......6.......#",
	"#..............................########################....#",
	"#..............................########################....#",
	"#................................w...l.......w...l....#....#",
	"#............G........................................#....#",
	"#..........------.....................................#....#",
	"#...........l.........................................#....#",
	"#.....................................................#....#",
	"#.....a....................b..........c......h.......e...5.#",
	"#........................................................--#",
	"#..........................................................#",
	"#..............................###.........................#",
	"#...P........1.................###..2....f...3....f....4...#",
	"############################################################",
	"############################################################",
]
const WAY_NEEDS: Array[String] = ["dash", "wall", "attack"]      # what the way must ask for (states or blows of the hero); the bot test checks it

## Buttons shown as pictures over the hero's head while he is near that letter in ROOM. until: what he then does (a state, a clip or a blow of his), after which
## the picture is gone. wait: steps, so that whoever finds it himself never sees it.
const HINTS: Dictionary = {
	"a": {"press": ["act_right"], "until": "run", "wait": 60}, "b": {"press": ["act_jump"], "until": "jump", "wait": 20},
	"c": {"press": ["act_attack"], "until": "attack"}, "h": {"press": ["act_up", "act_attack"], "until": "lift", "wait": 90}, "d": {"press": ["act_dash"], "until": "dash"}, "e": {"press": ["act_jump"], "until": "wall"},
	"g": {"press": ["act_special"], "until": "parry", "when": "warn"},      # no place: shown while a foe near him winds up
}

## The words on the title and at the end. keys: which button does what, in small letters below the name; "" for none.
## _touch: the same for whoever plays with thumbs.
const WORDS: Dictionary = {
	"begin": "PRESS JUMP  (Z, SPACE OR A)", "keys": "X LIGHT    V HEAVY    F GUARD: TAP IN TIME    C DASH    DOWN + X HIS OWN BLOW    ESC PAUSE",
	"won": "THE LIGHT IS YOURS", "lost": "DOWN", "again": "JUMP: AGAIN",
	"begin_touch": "TAP TO PLAY", "keys_touch": "", "again_touch": "TAP: AGAIN",
}

## The buttons on a phone, each one of a controller with the word that stands on it (kit/touch/tch_layout.gd): the way to walk and pause come by themselves.
const THUMBS: Array[Array] = [["A", "JUMP"], ["X", "LIGHT"], ["Y", "HEAVY"], ["B", "DASH"], ["LB", "GUARD"]]

const THINGS: Array = []                             # drawings that stand in the room: game/thing.gd
const MUSIC: String = "res://game/tune.res"          # made from game/tune.txt, see there. "" for none


static func room() -> GameRoom:
	return GameRoom.new()


static func feel() -> ActFeel:
	var f := ActFeel.preset(PRESET)
	f.add(MOVES)
	for blow: ActAttack in f.attacks.values():             # out of every blow into guard or dash: soon after a hit, a little later after a miss
		var over := blow.startup + blow.active
		blow.cancel = {"parry": over + 2, "dash": over + 2}.merged(blow.cancel) if blow.slam <= 0.0 else blow.cancel
		blow.cancel_hit = blow.cancel_hit.merged({"parry": blow.startup + 2, "dash": blow.startup + 2}, false)
	for key: String in HERO:
		if not key in f:
			push_error("GameData.HERO: ActFeel knows no '%s'" % key)
		elif HERO[key] is Array:
			f.get(key).assign(HERO[key])
		else:
			f.set(key, HERO[key])
	return f

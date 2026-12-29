class_name GameArts
extends RefCounted
## Arts: what he can do beside cutting and kicking. All numbers in steps (60 a second) and px; the pictures are in moves.gd, the rules in hero.gd and foe.gd.
##   BALANCE     every foe has one. Blows cost it a little, a blow thrown back or slipped under costs it much. At nothing it stands open: X or V beside it is the end.
##   under, back guard held, and down or up: he goes under the blow, or leans back from it. Then the next blow is golden (EDGE in data.gd).
##   throw       guard held, and X beside a foe: over his hip, to the other side of him. V instead: a shove, far.
##   fist        V over a foe that lies there.
##   drawn cut   X held after a cut or from standing, then let go: the longer, the harder.
##   wheel       V in the air: a kick all round.

const BALANCE: Dictionary = {"full": 100, "hit": [0, 3, 5, 8, 10], "turned": 42, "slipped": 26, "shoved": 14, "calm": 80, "back": 1, "open": 130, "reach": 2.0}      # hit: by weight 1 to 4. calm: steps until it comes back, `back` in a step
const WEAVE: Dictionary = {"steps": 18, "safe": 14, "free": 9, "go": 1.3}      # safe: so long nothing hits him; free: from here on he may strike
const SHEATH: Dictionary = {"held": 20, "least": 8, "full": 34, "damage": 1.7}
const OVER: Vector2 = Vector2(6.5, -7.5)                                         # px in a step: how a throw sends it off, over him
const NEAR: float = 1.05                                                         # body heights: near enough for a hand on him

const BLOWS: Array[Dictionary] = [
	{"name": "run_through", "clip": "run_through", "startup": 8, "active": 4, "recovery": 28, "box": Rect2i(-20, -84, 150, 80), "weight": "finisher", "damage": 26, "knock": 3.0, "launch": 5.0, "stun": 60, "lunge": 12.0, "lunge_in": 6, "pierces_guard": true, "cancel": {}, "cancel_hit": {}},
	{"name": "hip_throw", "clip": "hip_throw", "startup": 6, "active": 4, "recovery": 18, "box": Rect2i(-6, -76, 84, 72), "weight": "heavy", "damage": 5, "knock": 2.0, "launch": 7.0, "stun": 40, "lunge": 5.0, "lunge_in": 4, "pierces_guard": true, "cancel": {}, "cancel_hit": {"jump": 20, "dash": 20}},
	{"name": "shove", "clip": "shove", "startup": 5, "active": 4, "recovery": 15, "box": Rect2i(0, -74, 86, 60), "weight": "mid", "damage": 1, "knock": 15.0, "stun": 46, "lunge": 6.0, "lunge_in": 3, "pierces_guard": true, "cancel": {}, "cancel_hit": {"next": 12, "dash": 9, "jump": 12}},
	{"name": "ground_fist", "clip": "ground_fist", "startup": 7, "active": 4, "recovery": 16, "box": Rect2i(-10, -40, 96, 44), "weight": "heavy", "damage": 6, "knock": 1.0, "launch": 5.0, "stun": 40, "lunge": 8.0, "lunge_in": 5, "cancel": {}, "cancel_hit": {"jump": 14, "dash": 13, "up": 13}},
	{"name": "draw_cut", "clip": "draw_cut", "startup": 3, "active": 7, "recovery": 24, "box": Rect2i(-70, -86, 200, 80), "weight": "heavy", "damage": 7, "knock": 5.0, "launch": 4.0, "stun": 46, "lunge": 15.0, "cuts_shots": true, "cancel": {}, "cancel_hit": {"jump": 16, "dash": 14}},
	{"name": "wheel_kick", "clip": "wheel_kick", "startup": 4, "active": 9, "recovery": 11, "box": Rect2i(-66, -96, 140, 78), "weight": "heavy", "damage": 5, "knock": 6.0, "launch": 4.0, "stun": 40, "cancel": {}, "cancel_hit": {"dash": 12, "jump": 12}},
]
## The part of him that strikes, as in combos.gd.
const LIMB: Dictionary = {"hip_throw": ["hand_l", "neck"], "shove": ["hand_l", "neck"], "ground_fist": ["hand_l", "neck"], "wheel_kick": ["foot_r", "hip"]}
## Which picture each art needs, and which blows belong to it. A game that has not all of them says so: const ARTS in data.gd, for example ["weave", "end"].
const ALL: Dictionary = {"weave": "duck_under", "hands": "hip_throw", "end": "run_through", "fist": "ground_fist", "draw": "draw_cut", "wheel": "wheel_kick"}
const OF: Dictionary = {"run_through": "end", "hip_throw": "hands", "shove": "hands", "ground_fist": "fist", "draw_cut": "draw", "wheel_kick": "wheel"}
const NAMES: Dictionary = {"run_through": "LAST WORD", "hip_throw": "OVER THE HILL", "shove": "MAKE ROOM", "ground_fist": "KNOCK KNOCK", "draw_cut": "FIRST LIGHT", "wheel_kick": "WEATHERCOCK"}


## Lays them into the numbers of a hero, after GameCombos.fit: whoever has the ten rows has all of these, anybody else those of GameData.ARTS.
static func fit(f: ActFeel) -> void:
	var asked: Array = (GameData as GDScript).get_script_constant_map().get("ARTS", ALL.keys() if f.has_meta("combos") else [])
	if f.has_meta("arts") or asked.is_empty():
		return
	f.set_meta("arts", asked)
	var blows: Array[Dictionary] = BLOWS.filter(func(b: Dictionary) -> bool: return OF[b.name] in asked)
	f.add(blows)
	for blow: Dictionary in blows:
		var a: ActAttack = f.attacks[blow.name]
		a.cancel = {"parry": a.startup + a.active + 3}.merged(a.cancel)
		a.cancel_hit = {"parry": a.startup + 3}.merged(a.cancel_hit)

class_name GameCombos
extends RefCounted
## Light and heavy. Light (X) cuts with what he holds, its row of armory.gd; heavy (V) strikes with hand and foot, and is the same whatever he holds.
## The order of the two decides what comes: ROWS says it, L light, H heavy. More than three L count as three. A row of your own: one line in ROWS, and its blow
## in BLOWS (words: MOVES in data.gd; pictures: moves.gd). Only on the ground; up, down and dash keep their own blows with light.

## What a row ends in, or goes on with. name: called out when the last blow of a whole row hits.
const ROWS: Dictionary = {
	"LLL": {"name": "THREE CUTS"},                                       # the row of the weapon itself
	"H": {"blow": "leg_sweep"},
	"HH": {"blow": "axe_kick", "name": "FALLING OAK"},
	"HHH": {"blow": "back_kick", "name": "MILL WHEEL"},
	"HL": {"blow": "lift", "name": "LIFTED LEAF"},
	"HLH": {"blow": "flying_kick", "name": "NORTH WIND"},
	"LH": {"blow": "elbow", "name": "SHUT GATE"},
	"LHL": {"blow": "low_ring", "name": "RING OF REEDS"},
	"LHH": {"blow": "palm", "name": "OPEN HAND"},
	"LLH": {"blow": "high_kick", "name": "HALF MOON"},
	"LLLH": {"blow": "rising_knee", "name": "STONE STAIR"},
}

const BLOWS: Array[Dictionary] = [
	{"name": "leg_sweep", "clip": "leg_sweep", "startup": 6, "active": 5, "recovery": 13, "box": Rect2i(-4, -30, 72, 30), "weight": "light", "damage": 2, "knock": 1.2, "stun": 34, "lunge": 4.0, "lunge_in": 3,
		"cancel": {"next": 14}, "cancel_hit": {"next": 9, "jump": 11}},
	{"name": "axe_kick", "clip": "axe_kick", "startup": 10, "active": 4, "recovery": 16, "box": Rect2i(0, -96, 78, 92), "weight": "mid", "damage": 3, "knock": 1.8, "stun": 38, "lunge": 5.0, "lunge_in": 4,
		"cancel": {"next": 18}, "cancel_hit": {"next": 14, "jump": 15}},
	{"name": "back_kick", "clip": "back_kick", "startup": 9, "active": 4, "recovery": 19, "box": Rect2i(8, -72, 96, 44), "weight": "heavy", "damage": 6, "knock": 11.0, "launch": 4.0, "stun": 44, "lunge": 8.0, "lunge_in": 4,
		"cancel": {}, "cancel_hit": {"jump": 16}},
	{"name": "flying_kick", "clip": "flying_kick", "startup": 8, "active": 7, "recovery": 17, "box": Rect2i(0, -132, 96, 104), "weight": "heavy", "damage": 6, "knock": 10.0, "launch": 4.0, "stun": 44, "lunge": 3.6,
		"cancel": {}, "cancel_hit": {"jump": 18}},
	{"name": "elbow", "clip": "elbow", "startup": 5, "active": 4, "recovery": 12, "box": Rect2i(0, -74, 62, 50), "weight": "mid", "damage": 3, "knock": 1.4, "stun": 40, "lunge": 7.0, "lunge_in": 3, "pierces_guard": true,
		"cancel": {"next": 12}, "cancel_hit": {"next": 8, "jump": 10}},
	{"name": "low_ring", "clip": "mow", "startup": 5, "active": 5, "recovery": 16, "box": Rect2i(-60, -50, 158, 50), "weight": "heavy", "damage": 4, "knock": 4.0, "launch": 7.0, "stun": 40, "lunge": 4.0, "lunge_in": 3, "cuts_shots": true,
		"cancel": {}, "cancel_hit": {"up": 9, "jump": 10}},
	{"name": "palm", "clip": "palm", "startup": 7, "active": 4, "recovery": 18, "box": Rect2i(4, -72, 84, 52), "weight": "heavy", "damage": 6, "knock": 13.0, "launch": 2.5, "stun": 48, "lunge": 9.0, "lunge_in": 3, "pierces_guard": true,
		"cancel": {}, "cancel_hit": {"jump": 16}},
	{"name": "high_kick", "clip": "high_kick", "startup": 7, "active": 4, "recovery": 15, "box": Rect2i(4, -104, 90, 84), "weight": "heavy", "damage": 5, "knock": 9.0, "launch": 6.0, "stun": 44, "lunge": 11.0, "lunge_in": 4,
		"cancel": {}, "cancel_hit": {"jump": 13}},
	{"name": "rising_knee", "clip": "rising_knee", "startup": 7, "active": 5, "recovery": 17, "box": Rect2i(-6, -124, 74, 110), "weight": "heavy", "damage": 5, "knock": 2.0, "launch": 10.0, "stun": 46, "lunge": 8.0,
		"cancel": {}, "cancel_hit": {"jump": 13, "dash": 12}},
]
## The part of him that strikes, so that the light goes with it and not with the blade: a name of look_points(), and the one it turns round.
const LIMB: Dictionary = {
	"leg_sweep": ["foot_r", "hip"], "axe_kick": ["foot_r", "hip"], "back_kick": ["foot_r", "hip"], "flying_kick": ["foot_r", "hip"], "high_kick": ["foot_r", "hip"], "rising_knee": ["foot_r", "hip"],
	"elbow": ["hand_l", "neck"], "palm": ["hand_l", "neck"],
}

## The guard. Held, it stops what comes from the front, but each blow it stops costs one of so many; at none it breaks and he stands open for a moment. It comes back.
## A tap in the last moment (HERO.parry steps in data.gd) costs nothing and throws the blow back. quick: who taps again within so many steps has only `late` of them.
const GUARD: Dictionary = {"holds": 3, "back": 70, "push": 5.0, "open": 34, "quick": 26, "late": 4}


## What comes after this row when that button is pressed: {} for nothing. Rows of light alone are the weapon's.
static func next(row: String, button: String) -> Dictionary:
	var key := row + button
	while key.begins_with("LLLL"):
		key = key.substr(1)
	return ({"row": key} as Dictionary).merged(ROWS[key]) if ROWS.has(key) else {}


## Lays the blows into the numbers of a hero. After GameArmory.fit: a kick is as fast with a hammer in the hand as with a dagger.
static func fit(f: ActFeel) -> void:
	if f.has_meta("combos") or f.specials.get("up", "") != "lift" or not f.specials.get("crouch", "") in ["final", "sign"]:      # only where he has all his blows
		return
	f.set_meta("combos", true)
	f.add(BLOWS)
	for blow: Dictionary in BLOWS:
		var a: ActAttack = f.attacks[blow.name]
		var over := a.startup + a.active
		a.cancel = {"parry": over + 2, "dash": over + 2}.merged(a.cancel)
		a.cancel_hit = a.cancel_hit.merged({"parry": a.startup + 2, "dash": a.startup + 2}, false)


## The ten, for whoever wants to show them: [name, "L H L"].
static func list() -> Array[Array]:
	var out: Array[Array] = []
	for row: String in ROWS:
		if ROWS[row].has("name"):
			out.append([ROWS[row].name, " ".join(row.split(""))])
	return out

class_name GameArmory
extends RefCounted
## How each weapon fights: its row of blows, its pace, how hard it hits and the light that it leaves. The pictures of the weapons: game/arms.json.
##   chain      X, X, X: names of BLOWS below or of the blows that everybody has (cut_1 cut_2 cut_3 lift drop final)
##   slow       times the steps of winding up and coming back; 1 is the sword
##   damage     times the damage; heavy: so many weights more (freeze, shake, sparks and sound follow from the weight)
##   light      of the blade, dark to light; none: as in GameData.FEEL
##   magic      "storm" or "star": light, lightning and shadow round him (magic.gd), X in a dash is a blow of its own, and down + V the greatest one
##   ground     a heavy head shakes the floor when it comes down: a ring of dust
## How far it reaches comes from its drawing.

const STYLES: Dictionary = {
	"saber": {},
	"pencil": {"chain": ["cut_1", "thrust", "cut_3"], "light": ["7a2f1c", "e06a2c", "ffb454", "ffe9a8", "ffffff"]},
	"great": {"chain": ["cut_1", "sweep", "cut_3"], "slow": 1.45, "damage": 1.9, "heavy": 1, "light": ["4a2c10", "a0622a", "e0a53c", "ffe9a8", "ffffff"], "ground": true},
	"twins": {"chain": ["flick_1", "flick_2", "thrust", "flick_1", "flick_2", "cut_3"], "slow": 0.8, "damage": 0.7, "light": ["123a3c", "1f8a68", "5fd890", "c8ffd0", "ffffff"]},
	"spear": {"chain": ["thrust", "sweep", "thrust_far"], "slow": 1.0, "damage": 1.1, "light": ["12324e", "2f7f9c", "7fdce0", "e0ffff", "ffffff"]},
	"hammer": {"chain": ["cut_2", "cut_3"], "slow": 1.7, "damage": 2.4, "heavy": 1, "light": ["2a2430", "5a5262", "9a90a0", "d8d0d4", "ffffff"], "ground": true},
	"storm": {"slow": 0.92, "damage": 1.0, "magic": "storm", "light": ["12306e", "2f86f0", "6cc8ff", "c4f2ff", "ffffff"]},
	"star": {"slow": 0.88, "damage": 0.95, "magic": "star", "light": ["241468", "6a56e4", "8cb8ff", "d4f8ff", "ffffff"]},
	"scythe": {"chain": ["sweep", "hook", "cut_3"], "slow": 1.2, "damage": 1.4, "light": ["2a1250", "6a34b0", "b478f0", "ecd0ff", "ffffff"]},
}

## Blows that only some weapons have. The words are those of MOVES in data.gd; the pictures lie in moves.gd.
const BLOWS: Array[Dictionary] = [
	{"name": "thrust", "clip": "stab", "startup": 4, "active": 4, "recovery": 11, "box": Rect2i(6, -62, 92, 34), "weight": "mid", "damage": 3, "knock": 3.4, "stun": 24, "lunge": 5.5, "lunge_in": 3, "cuts_shots": true,
		"cancel": {"next": 10, "dash": 10, "jump": 10}, "cancel_hit": {"next": 8, "up": 7, "dash": 6, "jump": 7}},
	{"name": "thrust_far", "clip": "stab_far", "startup": 9, "active": 6, "recovery": 18, "box": Rect2i(6, -60, 104, 36), "weight": "heavy", "damage": 5, "knock": 9.0, "launch": 3.6, "stun": 44, "lunge": 13.0, "lunge_in": 4, "cuts_shots": true,
		"cancel": {"dash": 24}, "cancel_hit": {"up": 12, "crouch": 12, "dash": 12, "jump": 13}},
	{"name": "flick_1", "clip": "flick_1", "startup": 2, "active": 3, "recovery": 8, "box": Rect2i(2, -78, 84, 62), "weight": "light", "damage": 2, "knock": 1.6, "stun": 20, "lunge": 3.6, "lunge_in": 2, "cuts_shots": true,
		"cancel": {"next": 6, "dash": 7, "jump": 7}, "cancel_hit": {"next": 5, "up": 5, "dash": 4, "jump": 5}},
	{"name": "flick_2", "clip": "flick_2", "startup": 2, "active": 3, "recovery": 8, "box": Rect2i(2, -78, 84, 66), "weight": "light", "damage": 2, "knock": 1.6, "stun": 20, "lunge": 3.6, "lunge_in": 2, "cuts_shots": true,
		"cancel": {"next": 6, "dash": 7, "jump": 7}, "cancel_hit": {"next": 5, "up": 5, "dash": 4, "jump": 5}},
	{"name": "sweep", "clip": "mow", "startup": 5, "active": 5, "recovery": 13, "box": Rect2i(-30, -50, 128, 50), "weight": "mid", "damage": 3, "knock": 3.0, "stun": 28, "lunge": 4.0, "lunge_in": 3, "cuts_shots": true,
		"cancel": {"next": 13, "dash": 12, "jump": 12}, "cancel_hit": {"next": 10, "up": 9, "dash": 8, "jump": 9}},
	{"name": "hook", "clip": "hook_in", "startup": 6, "active": 5, "recovery": 13, "box": Rect2i(10, -84, 100, 74), "weight": "mid", "damage": 3, "knock": 0.1, "stun": 34, "cuts_shots": true,
		"cancel": {"next": 14, "dash": 13, "jump": 13}, "cancel_hit": {"next": 11, "up": 10, "dash": 9, "jump": 10}},
]
## Only those with magic. rush: X in a dash; fury: down + V, once in REST steps. call: called out when it begins.
const REST: int = 420
const MAGIC: Array[Dictionary] = [
	{"name": "rush", "clip": "stab_far", "startup": 3, "active": 8, "recovery": 14, "box": Rect2i(-104, -66, 208, 52), "weight": "heavy", "damage": 4, "knock": 7.0, "launch": 3.4, "stun": 40, "lunge": 13.0, "cuts_shots": true,
		"cancel": {"dash": 20}, "cancel_hit": {"next": 11, "up": 10, "dash": 9, "jump": 10}},
	{"name": "fury", "clip": "mow", "startup": 9, "active": 40, "recovery": 22, "box": Rect2i(-84, -112, 172, 112), "weight": "finisher", "damage": 3, "hits": 8, "knock": 0.6, "launch": 0.0, "stun": 26, "lunge": 0.8, "cuts_shots": true,
		"freeze": 3, "shake": 0.2, "still": true, "cancel": {}, "cancel_hit": {"dash": 56, "jump": 56}},
]
const FURIES: Dictionary = {"storm": "EYE OF THE STORM", "star": "HUNDRED SHADOWS"}
const FURY: Array[String] = ["flick_1", "mow", "flick_2", "sword_up", "mow", "sword_1", "sword_2", "sword_final"]      # what one sees in it, one after the other

## The blow of his own: down + X, and out of the last cut of a row that hit. One for each weapon, with the name that is called out. blow: words as in MOVES;
## wave: what it sends off (game/wave.gd).
const SIGNS: Dictionary = {
	"saber": {"call": "MOON CUT", "blow": {"clip": "sword_3", "startup": 9, "active": 5, "recovery": 24, "box": Rect2i(-14, -92, 118, 96), "damage": 6, "knock": 6.0, "launch": 6.0, "stun": 40},
		"wave": {"look": "moon", "speed": 9.0, "steps": 34, "size": Vector2(40, 72), "damage": 5, "knock": 5.0, "launch": 4.0}},
	"pencil": {"call": "LONG LINE", "blow": {"clip": "stab_far", "startup": 9, "active": 6, "recovery": 24, "box": Rect2i(6, -60, 104, 36), "damage": 5, "knock": 7.0, "launch": 3.0, "stun": 40, "lunge": 8.0, "lunge_in": 4},
		"wave": {"look": "line", "speed": 13.0, "steps": 26, "size": Vector2(34, 56), "damage": 6, "knock": 6.0, "launch": 3.0}},
	"great": {"call": "BIG BELL", "blow": {"clip": "sword_final", "startup": 11, "active": 6, "recovery": 26, "box": Rect2i(-40, -120, 180, 156), "damage": 5, "knock": 8.0, "launch": 9.0},
		"wave": {"look": "ground", "speed": 6.5, "steps": 30, "size": Vector2(34, 54), "damage": 4, "knock": 5.0, "launch": 7.0, "both": true}},
	"twins": {"call": "LEAF DANCE", "blow": {"clip": "mow", "startup": 5, "active": 20, "recovery": 14, "box": Rect2i(-60, -80, 150, 80), "damage": 3, "hits": 5, "knock": 1.0, "stun": 24, "weight": "mid", "lunge": 4.5}},
	"spear": {"call": "COMET", "blow": {"clip": "stab_far", "startup": 10, "active": 12, "recovery": 24, "box": Rect2i(-10, -66, 120, 52), "damage": 4, "hits": 3, "knock": 5.0, "launch": 2.0, "stun": 36, "lunge": 14.0}},
	"storm": {"call": "THUNDER FAN", "blow": {"clip": "sword_2", "startup": 8, "active": 14, "recovery": 20, "box": Rect2i(-10, -112, 118, 110), "damage": 2, "hits": 5, "knock": 2.0, "stun": 30, "weight": "heavy", "freeze": 3}},
	"star": {"call": "STAR WAVE", "blow": {"clip": "stab", "startup": 9, "active": 5, "recovery": 24, "box": Rect2i(6, -72, 92, 48), "damage": 3, "knock": 5.0, "launch": 2.0, "stun": 36},
		"wave": {"look": "comet", "speed": 10.0, "steps": 36, "size": Vector2(70, 52), "from": 70.0, "damage": 6, "knock": 7.0, "launch": 4.0}},
	"hammer": {"call": "EARTHQUAKE", "blow": {"clip": "sword_final", "startup": 10, "active": 6, "recovery": 28, "box": Rect2i(-40, -120, 180, 156), "damage": 5, "knock": 8.0, "launch": 11.0},
		"wave": {"look": "ground", "speed": 8.5, "steps": 40, "size": Vector2(40, 70), "damage": 5, "knock": 6.0, "launch": 10.0, "both": true}},
	"scythe": {"call": "HARVEST", "blow": {"clip": "hook_in", "startup": 8, "active": 5, "recovery": 24, "box": Rect2i(10, -84, 100, 74), "damage": 4, "knock": 0.1, "stun": 34},
		"wave": {"look": "round", "speed": 9.0, "steps": 52, "size": Vector2(56, 60), "damage": 4, "knock": 4.0, "launch": 2.0}},
}

## What it sounds like: lines of SndLayers (kit/sound), only those that differ from the sword. All of it is made from numbers: kit/sound/snd_parts.gd.
const SOUNDS: Dictionary = {
	"saber": {},
	"pencil": {"swing_1": "air_1 | cloth", "swing_2": "air_2 x0.9 | scrape -8", "swing_3": "air_3 | scrape -5 x1.2", "swing_4": "air_4 | scrape -2", "hit_1": "crack_1 | body_1 | on_wood_1 +2", "hit_2": "crack_2 | body_2 | on_wood_1 +2 x0.9", "hit_3": "crack_3 | body_3 | on_wood_2 +2 | tail_3"},
	"great": {"swing_1": "air_3 x0.8 | edge -6 x0.6", "swing_2": "air_3 x0.75 | edge -4 x0.55", "swing_3": "air_4 x0.8 | edge -2 x0.5", "swing_4": "air_4 x0.65 | edge x0.45 | rush -4", "hit_3": "crack_3 | body_4 | on_metal_2 x0.55 | tail_4", "hit_4": "crack_4 | body_4 +2 | on_metal_2 +3 x0.45 | tail_4"},
	"twins": {"swing_1": "air_1 x1.35 | edge -5 x1.5", "swing_2": "air_1 x1.2 | edge -4 x1.4", "swing_3": "air_2 x1.2 | edge -2 x1.3", "hit_1": "crack_1 x1.25 | on_{material}_1 -2 x1.2", "hit_2": "crack_1 x1.1 | body_1 | on_{material}_1 x1.1"},
	"storm": {"swing_1": "air_1 x1.2 | on_magic_1 -10 x1.3", "swing_2": "air_2 x1.2 | on_magic_1 -8 x1.2", "swing_3": "air_3 x1.1 | on_magic_2 -7", "swing_4": "air_4 x0.95 | on_magic_2 -4 x0.9 | rush -5", "hit_2": "crack_2 x1.2 | on_magic_1 -3", "hit_3": "crack_3 | body_3 | on_magic_2 -2"},
	"star": {"swing_1": "air_1 x1.3 | edge -6 x1.3", "swing_2": "air_2 x1.25 | edge -5 x1.2 | on_magic_1 -13 x1.5", "swing_3": "air_3 x1.2 | on_magic_1 -8 x1.4", "swing_4": "air_4 x1.1 | on_magic_2 -5 x1.3", "hit_2": "crack_2 x1.25 | on_magic_1 -6 x1.4", "hit_3": "crack_3 x1.1 | body_2 | on_magic_2 -4 x1.3"},
	"spear": {"swing_1": "air_1 x1.1 | puff -4", "swing_2": "air_2 x1.15 | puff -2", "swing_3": "air_3 x1.1 | rush -6", "swing_4": "air_4 x1.2 | rush -3", "hit_2": "crack_2 x1.15 | body_1 | on_{material}_1", "hit_3": "crack_3 x1.1 | body_2 | on_{material}_2 | tail_2"},
	"hammer": {"swing_1": "air_3 x0.7", "swing_2": "air_3 x0.65 | cloth_big -4", "swing_3": "air_4 x0.65 | cloth_big -3", "swing_4": "air_4 x0.55 | rush -3", "hit_3": "thud_4 +2 | body_4 +2 | on_{material}_2 x0.7 | rubble -8", "hit_4": "thud_4 +4 | body_4 +3 | on_stone_2 x0.7 | rubble -3 | tail_4"},
	"scythe": {"swing_1": "air_2 x0.95 | edge -2 x0.8", "swing_2": "air_2 x0.85 | edge x0.75", "swing_3": "air_3 x0.8 | edge +1 x0.7", "swing_4": "air_4 x0.8 | edge +2 x0.65 | on_magic_1 -8", "hit_2": "crack_2 | body_2 -2 | on_magic_1 -5 x0.8", "hit_3": "crack_3 | body_3 | on_magic_2 -5 x0.75 | tail_3"},
}

const PULLS: float = 7.0               # px a step towards him: whoever the scythe hooks
const SWORD: float = 45.0              # px: the boxes of the preset are made for a blade of this length


## The lines of what he holds, laid into a style of SndLayers: a sound that somebody made himself ("own_...") stays.
static func voice(own: Dictionary) -> Dictionary:
	for event: String in ["swing_1", "swing_2", "swing_3", "swing_4", "hit_1", "hit_2", "hit_3", "hit_4"]:
		if str(own.get(event, "")).begins_with("own_"):
			continue
		own.erase(event)
		if SOUNDS[GameCast.weapon()].has(event):
			own[event] = SOUNDS[GameCast.weapon()][event]
	return own


static func style(weapon: String) -> Dictionary:
	return STYLES.get(weapon, {})


## Makes the numbers of the sword those of this weapon.
static func fit(f: ActFeel, weapon: String) -> void:
	if f.has_meta("weapon"):
		return
	f.set_meta("weapon", weapon)
	var s := style(weapon)
	f.add(BLOWS)
	if f.specials.get("crouch", "") == "final":                 # only where he has all his blows: a gunner and a runner keep theirs
		f.add([({"name": "sign", "weight": "finisher", "cuts_shots": true, "still": true, "shake": 0.2, "cancel_hit": {"dash": 24, "jump": 24}} as Dictionary).merged(SIGNS[weapon].blow, true)] as Array[Dictionary])
		f.specials = f.specials.merged({"crouch": "sign"}, true)
	if s.has("magic"):
		f.add(MAGIC)
		f.specials = f.specials.merged({"dash": "rush"}, true)
	for blow: Dictionary in BLOWS + (MAGIC if s.has("magic") else []) + ([{"name": "sign"}] if f.attacks.has("sign") else []):                 # into guard as out of every other blow
		var a: ActAttack = f.attacks[blow.name]
		a.cancel = a.cancel.merged({"parry": a.startup + a.active + 2}, false)
		a.cancel_hit = a.cancel_hit.merged({"parry": a.startup + 2}, false)
	var slow: float = s.get("slow", 1.0)
	var more: float = GameArm.book().arms.get(weapon, {}).get("reach", SWORD) - SWORD
	for id: String in f.attacks:
		var a: ActAttack = f.attacks[id]
		var was := a.startup
		a.startup = maxi(roundi(a.startup * slow), 2)
		a.recovery = maxi(roundi(a.recovery * lerpf(1.0, slow, 0.7)), 4)
		a.damage = maxi(roundi(a.damage * float(s.get("damage", 1.0))), 1)
		a.weight = clampi(a.felt() + int(s.get("heavy", 0)), 1, ActWeight.FINISHER) if s.has("heavy") else a.weight
		a.cancel = a.cancel.duplicate()                 # they may lie in a const
		a.cancel_hit = a.cancel_hit.duplicate()
		for table: Dictionary in [a.cancel, a.cancel_hit]:      # what may follow waits as long as the blow has grown
			for what: String in table:
				table[what] = maxi(int(table[what]) + a.startup - was, 1)
		if a.box.end.x > 0:
			a.box = Rect2i(a.box.position - Vector2i(0, roundi(maxf(more, 0.0) * 0.2)), a.box.size + Vector2i(roundi(more * 0.8), roundi(maxf(more, 0.0) * 0.2)))
	if s.has("chain") and f.chain == (["cut_1", "cut_2", "cut_3"] as Array[String]):
		f.chain.assign(s.chain)

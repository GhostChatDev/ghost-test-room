class_name ActWeight
extends RefCounted
## How heavy a blow is: "light", "mid", "heavy" or "finisher" (1..4). A move names it, and here stands all that follows from it.
## The damage only takes health: a blow of 2 and a blow of 200 of the same weight feel the same.
## THE FREEZE TABLE of the studio (chapters 04, 19 and 36 point here): short against crowds, or a fight of ten foes stands still;
## long in a duel, where one clean hit is the event. ActWeight.crowd = false for a game or a room of duels.

enum { LIGHT = 1, MID, HEAVY, FINISHER }

const NAMES: Array[String] = ["", "light", "mid", "heavy", "finisher"]
const CROWD: Array[int] = [0, 2, 4, 6, 8]          # steps everybody stops
const DUEL: Array[int] = [0, 8, 10, 12, 16]        # the same numbers as FightRules.pause_steps of kit/fight
const SHOT: Array[int] = [0, 0, 1, 3, 5]           # shots come by the dozen
const GUARDED: int = 3                             # steps at most when the blow is guarded
const PARRIED: int = 8
const SHAKE: Array[float] = [0.0, 0.28, 0.44, 0.60, 0.76]   # trauma for ActJuice
const KICK: Array[float] = [0.0, 1.4, 1.9, 2.6, 3.0]        # px the picture is pushed along the blow, at 180 lines
const KNOCK: Array[float] = [0.0, 1.0, 1.5, 2.6, 3.4]       # px a step away, when the move names none
const STUN: Array[int] = [0, 12, 14, 18, 22]                # steps helpless, when the move names none
const SOUND: Array[String] = ["", "hit_light", "hit_mid", "hit_heavy", "hit_heavy"]   # names of SndFx

static var crowd: bool = true


## 1..4 from a name or a number.
static func of(what: Variant) -> int:
	if what is String or what is StringName:
		var i := NAMES.find(String(what))
		if i > 0:
			return i
		push_error("ActWeight: there is no weight '%s', only light, mid, heavy, finisher" % what)
		return MID
	return clampi(int(what), LIGHT, FINISHER)


static func freeze(weight: int) -> int:
	return (CROWD if crowd else DUEL)[weight]


static func sound(weight: int) -> String:
	return SOUND[weight]

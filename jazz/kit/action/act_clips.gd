class_name ActClips
extends RefCounted
## The names of a hero's pictures (clips), and the ONE place that knows what is shown when a sheet has no picture of that name.
## Always these names: idle, start, run, turn, skid, jump, apex, fall, land, land_hard, dash, dash_end, hurt, ko, for each blow
## the clip its ActAttack names, and if the hero can do it: crouch, wall_slide, climb, roll, backdash, block_high.
## A hero asks his picture:  hero.wears(sheet)      (ActBody.wears; a skin that says something is asked by itself)
## What it lacks he leaves out, or its stand-in is shown, and state() names only what is there: so body, hand, blade and front arm of a
## picture can never come from two clips. A sheet of idle, run, jump and cut is enough to play.

## Short pictures on top of standing and running. They begin with the word of the same name of the signal moved and take nothing away:
## every button works in every step of them.  clip -> [phase, steps at rest, steps while the stick pushes on]; 0: gone at once.
const SHORT: Dictionary = {
	"start": ["active", 0, 6], "turn": ["active", 8, 8], "skid": ["active", 10, 0], "land_hard": ["recovery", 16, 6], "dash_end": ["recovery", 8, 5],
}
## Names that came later than the games on this kit: a skin that says nothing at all is never asked for them.
const LATER: Array[String] = ["start", "turn", "skid", "apex", "land_hard", "dash_end", "hurt"]
const HARD: int = 3                    # weight of a landing from which it is land_hard
const APEX: float = 0.22               # apex is shown while he is slower than this part of the speed of a jump
## clip -> the one that stands in for it.
const INSTEAD: Dictionary = {
	"start": "run", "turn": "run", "skid": "run", "dash_end": "run", "apex": "fall", "fall": "jump", "jump": "run", "run": "idle", "land_hard": "land", "land": "crouch", "crouch": "idle",
	"roll": "dash", "backdash": "dash", "dash": "run", "wall_slide": "fall", "climb": "jump", "block_high": "idle", "hurt": "hit_mid", "hit_mid": "idle", "ko": "hurt",
	"sword_air_2": "sword_air", "sword_air_3": "sword_air", "sword_down": "axe_kick", "axe_kick": "sword_air", "sword_final": "sword_3",
	"sword_3": "sword_1", "sword_2": "sword_1", "sword_up": "sword_1", "sword_air": "sword_1", "sword_1": "cut", "walk_f": "walk", "walk": "run",
}


## The clip itself if `has` (func(clip: String) -> bool) says yes, or the nearest one that is there; the same name when nothing is.
static func known(clip: String, has: Callable) -> String:
	var it := clip
	while not has.call(it):
		if not INSTEAD.has(it):
			return clip
		it = INSTEAD[it]
	return it


## Where in a short picture he is, 0 to 1, or -1 when it is over.
static func place(clip: String, step: int, pushes: bool) -> float:
	var all: Array = SHORT[clip]
	return -1.0 if step >= int(all[2 if pushes else 1]) else float(step) / (maxi(all[1], all[2]) - 1)

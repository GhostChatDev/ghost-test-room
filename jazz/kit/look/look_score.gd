class_name LookScore
extends RefCounted
## One number for how a hit feels, 0 to 100, from the numbers of a filmed blow, and the part that loses the most. Needs no screen.
##   LookScore.of(facts)         {"score", "weight", "kind", "parts": [{id, got, aim, points, of, says}], "weakest", "not_measured"}; {} without a hit
##   LookScore.forgiving(steps)  what the hands are forgiven, in ms: [{id, ms, aim, ok, says}]
## A part inside its aim has all its points; outside it loses them in step with how far off it is. 100 does not mean beautiful.

const POINTS: Dictionary = {"startup": 20, "recovery": 10, "freeze": 20, "held": 10, "shake": 15, "sparks": 10, "sound": 15}
const NAMES: Array[String] = ["", "light", "mid", "heavy", "finisher"]

# The aims, by weight (light, mid, heavy, finisher), and where each comes from. "Owner": the owner's rules for fighter-grade 2D, 28 December 2026.
const STARTUP: Array = [[3, 4], [4, 8], [9, 12], [12, 20]]         # steps. Owner: light 3-4, heavy 9-12, the finisher the longest; mid is ours, between
const RECOVERY: Array = [[5, 5], [8, 14], [16, 20], [20, 30]]      # steps. Owner: light 5, heavy 16-20; mid and finisher are ours
const CROWD: Array[int] = [3, 4, 6, 8]                              # steps the world stops. Owner: 3 light, 6 heavy, 8 finisher; mid as in 36 §3
const DUEL: Array[int] = [8, 10, 12, 16]                            # 36 §3
const HELD: int = 2                                                 # steps the pose of the hit stands. Owner: 2-4 steps without movement, then settle
const SHAKE: Array = [[0.7, 1.8], [1.2, 2.6], [1.8, 3.4], [2.0, 4.0]]   # px at 180 lines. 36 §3: light about 1, finisher 2 to 4, never more than 4
const SPARKS: Array = [[4, 8], [7, 12], [10, 16], [14, 32]]         # pieces. 04 §3 hit feedback: light 4-8, heavy 10-16, kill a big burst
const SOUNDS: Array[int] = [1, 1, 2, 2]                             # sounds that begin with the hit. 04 §3: heavy and kill are layered

# Forgiving controls, ms.
const FORGIVING: Dictionary = {
	"jump pressed too early": {"key": "buffer", "aim": [80, 150], "from": "04 §2, jump buffer"},
	"jump pressed too late": {"key": "coyote", "aim": [80, 150], "from": "04 §2, coyote time"},
	"attack pressed too early": {"key": "attack_buffer", "aim": [150, 400], "from": "04 §3, the next press counts within 0.25-0.4 s; the lower end is ours"},
	"parry window": {"key": "parry", "aim": [100, 200], "from": "ours; the heroes of 36 §1 have 150"},
}


static func of(facts: Dictionary) -> Dictionary:
	var blows: Array = facts.get("blows", [])
	var f: Dictionary = blows[0] if not blows.is_empty() else facts      # a chain is judged by its first blow
	var felt: Dictionary = facts.get("felt", {})
	var w := int(felt.get("weight", 0))
	if not f.get("contact", {}).get("hit", false) or w < 1 or w > 4:
		return {}
	var i := w - 1
	var crowd: bool = felt.get("crowd", true)
	var freeze: int = (CROWD if crowd else DUEL)[i]
	var parts: Array[Dictionary] = []
	var not_measured: Array[String] = []
	var got: Dictionary = {
		"startup": felt.get("startup", -1), "recovery": felt.get("recovery", -1), "freeze": f.get("steps_of", {}).get("frozen", 0), "held": f.contact.get("held_steps", 0),
		"shake": felt.get("shake", -1.0), "sparks": felt.get("sparks", -1), "sound": facts.get("sounds", {}).get("at_hit", -1)}
	var aims: Dictionary = {"startup": STARTUP[i], "recovery": RECOVERY[i], "freeze": [freeze, freeze], "held": [HELD, 99], "shake": SHAKE[i], "sparks": SPARKS[i], "sound": [SOUNDS[i], 99]}
	for id: String in POINTS:
		if got[id] < 0:
			not_measured.append(id)
			continue
		var aim: Array = aims[id]
		var off := maxf(aim[0] - got[id], got[id] - aim[1])
		var room := maxf(maxf(aim[1] - aim[0], aim[0] * 0.5), 1.0) if aim[1] < 99 else float(aim[0])
		var part := clampf(1.0 - off / room, 0.0, 1.0) if off > 0.001 else 1.0
		parts.append({"id": id, "got": got[id], "aim": aim, "points": roundi(POINTS[id] * part), "of": POINTS[id], "says": _says(id, got[id], aim)})
	var most := 0
	var have := 0
	var weakest := {}
	for p in parts:
		most += p.of
		have += p.points
		if p.points < p.of and (weakest.is_empty() or p.of - p.points > weakest.of - weakest.points):
			weakest = p
	if most == 0:
		return {}
	return {"score": roundi(100.0 * have / most), "weight": NAMES[w], "kind": "crowd" if crowd else "duel", "parts": parts,
		"weakest": weakest.get("says", ""), "not_measured": not_measured}


static func _says(id: String, got: float, aim: Array) -> String:
	var range_of := "%s or more" % _n(aim[0]) if aim[1] >= 99 else (_n(aim[0]) if aim[0] == aim[1] else "%s to %s" % [_n(aim[0]), _n(aim[1])])
	var what: Dictionary = {"startup": "steps before the hit", "recovery": "steps to come back", "freeze": "steps the world stops", "held": "steps the pose of the hit stands",
		"shake": "px of shake", "sparks": "sparks", "sound": "sounds with the hit"}
	return "%s: %s %s, aim %s" % [id, _n(got), what[id], range_of]


static func _n(v: float) -> String:
	return str(roundi(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


## `steps`: {"buffer": 5, "coyote": 6, "attack_buffer": 12, "parry": 10}, as ActFeel counts them (60 a second). What is not there is left out.
static func forgiving(steps: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in FORGIVING:
		var rule: Dictionary = FORGIVING[id]
		var n := int(steps.get(rule.key, 0))
		if n <= 0:
			continue
		var ms := roundi(n * 1000.0 / 60.0)
		var ok: bool = ms >= rule.aim[0] - 1 and ms <= rule.aim[1] + 1
		out.append({"id": id, "ms": ms, "aim": rule.aim, "ok": ok, "from": rule.from,
			"says": "%s: %d ms%s" % [id, ms, "" if ok else " (aim %d to %d)" % [rule.aim[0], rule.aim[1]]]})
	return out

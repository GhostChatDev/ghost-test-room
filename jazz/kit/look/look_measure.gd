class_name LookMeasure
extends RefCounted
## Turns the steps of a filmed move into numbers, and into complaints in plain words. Needs no screen.
##   LookMeasure.facts(shots, first, origin, zoom)      first = index of the first step of the move; before it lies the rest pose
## Lengths are world px, parts are 0..1. "Change" is how much of two outlines is not shared: 0 the same, 1 nothing in common.
## The limits are a first opinion, not a law: they say where to look.

const LIMITS: Dictionary = {
	"windup": 0.20,            # the wind-up must differ this much from the rest pose and from the strike
	"windup_steps": 0.3,       # ... in so many of the steps before the strike
	"early": 0.12,             # a picture nearer to the strike than this is the strike already
	"held": 3,                 # steps the pose of the contact stands
	"pictures": 0.45,          # different pictures for each step that is not frozen
	"torn": 0.04,              # gap to a loose piece, in body heights
	"smear_gap": 0.18,         # from the blade tip to the nearest bit of smear, in body heights
	"smear_way": 0.5,          # part of the smear that lies where the blade passed
	"smear_beside": 0.3,       # how far it reaches out of that way, in body heights
	"hidden": 0.35,            # of the hero, at the contact
	"blade": 0.6,              # of the blade, at the contact
	"slide": 0.10,             # of a standing foot, in body heights
	"loose": 0.5,              # part of the held steps in which something still moves
	"jump": 0.75,              # change between two neighbour steps, outside the strike
	"tip": 0.12,               # from the named tip to anything drawn, in body heights
	"kink": 15.0}              # degrees the blade turns back inside one swing
const SAME: float = 0.04               # less change than this is the same picture
const GRID: float = 64.0               # a body is measured this many squares high at most

var shots: Array[LookShot] = []
var first: int = 1
var origin: Vector2                    # px in the picture
var zoom: float = 1.0                  # px of the picture for a px of the world
var high: float = 0.0                  # of the body at rest, world px
var masks: Array[PackedByteArray] = []
var size: Vector2i                     # of the grid
var fine: float = 1.0                  # squares of the grid for a px of the picture
var strike: int = -1                   # first active step
var contact: int = -1
var hit: bool = false
var change: PackedFloat32Array = []
var unknown: Array[String] = []
var skipped: int = 0                   # steps of the move before this blow


static func facts(all: Array[LookShot], begin: int, at: Vector2, scale: float) -> Dictionary:
	return LookMeasure.new().read(all, begin, at, scale)


func read(all: Array[LookShot], begin: int, at: Vector2, scale: float) -> Dictionary:
	shots = all
	first = clampi(begin, 1, all.size() - 1)
	origin = at
	zoom = scale
	_prepare()
	var from := blows()
	if from.size() < 2:
		return LookFaults.sort(_all())
	var f := {}
	var each: Array[Dictionary] = []
	for k in from.size():
		var one := _part(from[k], from[k + 1] if k + 1 < from.size() else shots.size())
		each.append(one)
		if k == 0:
			f = one.duplicate(true)
			one.erase("faults")
			for fault: Dictionary in f.faults:
				fault.blow = 1
			continue
		for name: String in one.steps_of:
			f.steps_of[name] = f.steps_of.get(name, 0) + one.steps_of[name]
		for fault: Dictionary in one.faults:
			f.faults.append(fault.merged({"blow": k + 1}))
		one.erase("faults")
	f.all_steps = shots.size() - first
	f.blows = each                     # the numbers above are those of the first blow, steps and faults those of all
	return LookFaults.sort(f)


## Where each blow of a combo begins: a wind-up that comes after a strike.
func blows() -> Array[int]:
	var out: Array[int] = [first]
	var struck := false
	for i in range(first, shots.size()):
		if struck and shots[i].phase == "startup":
			out.append(i)
			struck = false
		struck = struck or shots[i].phase == "active"
	return out


func _part(from: int, to: int) -> Dictionary:
	var m := LookMeasure.new()
	m.shots = shots.slice(from - 1, to)
	m.origin = origin
	m.zoom = zoom
	m.high = high
	m.skipped = from - first
	m._prepare()
	return m._all()


## The number of a step as people read it: 1 is the first step of the move.
func n(i: int) -> int:
	return i - first + 1 + skipped


func _prepare() -> void:
	if high <= 0.0:
		high = maxf((origin.y - shots[first - 1].body.get_used_rect().position.y) / zoom, 1.0)
	fine = 1.0 / ceilf(high * zoom / GRID)
	size = Vector2i(Vector2(shots[0].body.get_size()) * fine)
	for s in shots:
		masks.append(mask_of(s.body, size))
	change.append(0.0)
	for i in range(1, shots.size()):
		change.append(apart(masks[i - 1], masks[i]))
		if strike < 0 and i >= first and shots[i].phase == "active":
			strike = i
	var own := strike >= 0 or shots.all(func(s: LookShot) -> bool: return s.phase == "")      # else somebody else struck him
	for i in range(first, shots.size() - 1):
		if own and contact < 0 and shots[i + 1].frozen and not shots[i].frozen:
			contact = i
			hit = true
	if contact < 0:
		contact = strike


## 1 where something is drawn.
static func mask_of(image: Image, to: Vector2i) -> PackedByteArray:
	var small := image
	if image.get_size() != to:
		small = image.duplicate()
		small.resize(to.x, to.y, Image.INTERPOLATE_BILINEAR)
	var d := small.get_data()
	var out := PackedByteArray()
	out.resize(d.size() / 4)
	for k in out.size():
		if d[k * 4 + 3] > 60:
			out[k] = 1
	return out


static func apart(a: PackedByteArray, b: PackedByteArray) -> float:
	if a == b:
		return 0.0
	var both := 0
	var any := 0
	for k in a.size():
		both += a[k] & b[k]
		any += a[k] | b[k]
	return 1.0 - float(both) / maxi(any, 1)


func _all() -> Dictionary:
	var f := {"height_px": snappedf(high, 0.1), "steps_of": {}, "all_steps": shots.size() - first}
	for i in range(first, shots.size()):
		var name := "frozen" if shots[i].frozen else shots[i].phase
		if name in ["startup", "active", "recovery", "stun", "frozen"]:
			f.steps_of[name] = f.steps_of.get(name, 0) + 1
	f.contact = _contact()
	f.windup = _windup()
	f.pictures = _pictures()
	f.torn = LookParts.torn(self)
	f.smear = LookParts.smear(self)
	f.hidden = LookParts.hidden(self)
	f.tip = LookPaths.tip(self)
	f.feet = LookFeet.of(self)
	f.loose = LookPaths.loose(self)
	f.sounds = _sounds()
	f.not_measured = unknown
	f.faults = LookFaults.of(f, self)
	return f


## The step that hits, and how long its pose stands.
func _contact() -> Dictionary:
	if contact < 0:
		return {"step": -1, "hit": false, "held_steps": 0, "held": false}
	var n := 1
	while contact + n < shots.size() and _same_pose(shots[contact], shots[contact + n], contact, contact + n):
		n += 1
	return {"step": n(contact), "hit": hit, "held_steps": n, "held": n >= int(LIMITS.held)}


## Hair and cloth may move on: the name of the picture counts, else the hand and the tip, else the outline.
func _same_pose(a: LookShot, b: LookShot, i: int, k: int) -> bool:
	if a.frame != "":
		return a.frame == b.frame
	if a.points.has("tip") and a.points.has("hand"):
		return ["tip", "hand"].all(func(id: String) -> bool: return (a.points[id] - a.root).distance_to(b.points[id] - b.root) <= high * 0.03)
	return apart(masks[i], masks[k]) <= SAME * 2.0


## How long is something seen before the strike that is neither the rest pose nor the strike? One in-between of a blend is no wind-up. The numbers
## are those of the best picture; if it is seen too shortly, those of a picture as it stands most of the time.
func _windup() -> Dictionary:
	if strike < 0:
		return {}
	var all: Array[Dictionary] = []
	var from := strike
	while from > first and (shots[from - 1].phase == "startup" or shots[from - 1].phase == ""):
		from -= 1
	for i in range(from, strike):
		all.append({"step": n(i), "from_rest": snappedf(apart(masks[from - 1], masks[i]), 0.01), "to_strike": snappedf(apart(masks[i], masks[strike]), 0.01)})
	if all.is_empty():
		return {"step": -1, "from_rest": 0.0, "to_strike": snappedf(apart(masks[from - 1], masks[strike]), 0.01), "seen_steps": 0, "steps": 0, "held": false}
	var worth := func(w: Dictionary) -> float: return minf(w.from_rest, w.to_strike)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return worth.call(a) > worth.call(b))
	var seen := all.filter(func(w: Dictionary) -> bool: return worth.call(w) >= float(LIMITS.windup)).size()
	var held := seen >= clampi(ceili(all.size() * float(LIMITS.windup_steps)), 1, 6)
	return all[0 if held else all.size() / 2].merged({"seen_steps": seen, "steps": all.size(), "held": held})


## Is step i the same drawing as the step before it?
func same_picture(i: int) -> bool:
	if shots[i].frame != "":
		return shots[i].frame == shots[i - 1].frame
	return change[i] <= SAME


func _pictures() -> Dictionary:
	var moving := 0
	var different := 0
	var run := 1
	var longest := 1
	var at := first
	var jump := 0.0
	var jump_at := -1
	for i in range(first, shots.size()):
		if shots[i].phase in ["loop", ""] and strike >= 0 and i > strike:      # back at rest
			if change[i] > jump:
				jump = change[i]
				jump_at = i
			break
		if shots[i].frozen:
			continue
		moving += 1
		if same_picture(i):
			run += 1
			if run > longest:
				longest = run
				at = i - run + 1
		else:
			different += 1
			run = 1
			if change[i] > jump and i != strike and i != contact:
				jump = change[i]
				jump_at = i
	var early := 0                         # steps in which the first picture of the strike already stood
	while strike - early > first and same_picture(strike - early):
		early += 1
	var near := 0                          # the same for a body drawn live, which is never quite the same: one step may be the last in-between
	while strike - near - 1 >= first and apart(masks[strike - near - 1], masks[strike]) <= float(LIMITS.early):
		near += 1
	early = maxi(early, near if near > 1 else 0)
	return {"different": different, "steps": moving, "part": snappedf(float(different) / maxi(moving, 1), 0.01), "longest": longest, "longest_from": n(at),
		"strike_early": early, "biggest_jump": snappedf(jump, 0.01), "jump_step": n(jump_at)}


func _sounds() -> Dictionary:
	if not shots[first].heard:
		unknown.append("sounds: this project has no SndBox that counts them; listen to clip.mp4")
		return {"all": null, "at_hit": null, "names": {}}
	var names := {}
	var all := 0
	var at_hit := 0
	for i in range(first, shots.size()):
		for id in shots[i].sounds:
			names[id] = names.get(id, 0) + 1
			all += 1
			at_hit += int(contact >= 0 and i >= contact and i <= contact + 2)
	return {"all": all, "at_hit": at_hit if hit else null, "names": names}

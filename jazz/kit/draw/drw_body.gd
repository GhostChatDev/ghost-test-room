class_name DrwBody
extends RefCounted
## A drawn body from data: which parts it has, on which bone, in which ramp; and how long its bones are.
##   var body := DrwBody.open("res://kit/draw/bodies/drw_winder.gd")        a script with const BODY; copy one to make your own
##   var ink := body.paint(body.stance({"lean": 20, "hand_n": [0.9, 0.0]}), Vector2i(176, 150), Vector2(80, 120))
## A pose is numbers that fit every body (see drw_moves.gd); stance() makes places in px of it for this body; paint() draws them.
##
## BODY: {"bones", "ramps", "order", "groups", "far", "cloth", "over", "moves", "poses", "own_moves", "own_poses"}
##   bones    lengths in px, see BONES. The far and the near arm and leg share them.
##   ramps    name -> 3 to 5 colours, dark to light
##   order    names of groups, back to front. A group "leg" is written once: "leg_f" is the far one (darker by `far`), "leg_n" the near one
##   groups   name -> {"on": bone, "parts": [...]}. Points are px on that bone, [x, y], as the body looks right with y down:
##            trunk (from the hip, leans), head (from the middle of the head), hand and foot (from wrist and ankle), weapon (x along it, from
##            the fist), thigh, shin, upper, lower (x along the bone; [part of its length, px more, y] for points near its end),
##            on the trunk [x, y, dx, dy] moves out in the wind (cape points); load (between the two hands, for what they carry together);
##            or a cloth of `cloth`: a chain of points that hangs on the body
##   a part   {"ramp": name, "round": px of its body, and one of
##            "shape": points | "shapes": [points, ... or {"circle": [x, y, radius, narrow]}] | "limb": [width, width, muscle] | "ribbon": [widths]
##            | "stamp": rows of letters with "at" and "colours" (hard pixels, for eyes)},
##            and more words of DrwInk.WORDS. "under": 1 lays a ribbon to the under side of the cloth (a lining); "end": on the last point of it
##            "block": [x, y] of the trunk: this part does not bend with it, its points are seen from there; "fly": [x, y, degrees] it moves away while
##            the body is "loose"; "only_loose": it is not there before that
##   stretchy arms may grow longer than their bones to hold a load with both hands: for blocks on a cord
##   apart    how much a loose body comes apart at its joints: 0.4 if left out, for foes made of blocks. 0 for people: they stay whole, only what has "fly" flies
##   head_still   {"at": 4, "till": 24, "step": 45, "px": [0.2, 0.5]}: the same face, px for px, in every picture. The head stands at `at` degrees until it is
##            tilted by more than `till`; then it turns in steps. px: where in its px the middle of the head lies. Small faces need it: tilted by some degrees they
##            change. "lies": [-48, 66]: a trunk that leans farther back or forward than this takes the head along, and the stamps on it turn by quarters
##   over     groups that lie before live cloth, such as the near arm and the weapon
##   own_moves, own_poses   moves and poses of this body alone, beside the library or in place of one of its names: a new blow gets its picture here.
##            moves, poses  another library: "moves": DrwFoeMoves.ALL, "poses": DrwFoeMoves.POSES. Left out: DrwMoves
## problems() names what is wrong in it, in plain words; kit/draw/tools/draw.gd says it before it paints.

const BONES: Dictionary = {
	"thigh": 18.0, "shin": 17.5, "ankle": 3.0,            # ankle: height above the sole
	"upper": 10.5, "lower": 10.5,
	"neck": [0.6, -17.0], "shoulder_n": [-1.5, -14.5], "shoulder_f": [2.5, -14.8], "hip_n": [-1.0, 0.0], "hip_f": [1.6, -0.4],      # on the trunk
	"head": 6.0,                                          # from the neck to the middle of the head
	"head_size": 1.0,                                     # of all that is drawn on it
	"grip": -5.0,                                         # of the far hand, along the weapon from the near one
	"heel": -3.4, "ball": 4.6, "toe": 8.4,                # where the sole rolls, and where it ends, from the ankle
	"reach": 40.0}                                        # of the weapon, from the fist to its tip

## The pose of a body of which nobody says anything: every word of a pose.
const REST: Dictionary = {
	"hip": Vector2(0, -0.97), "lean": 0.0, "curl": 0.0, "twist": 0.0, "stretch": 1.0, "neck": 0.0, "look": 0.0,
	"hand_n": Vector2(0.2, 0.9), "hand_f": Vector2(0.2, 0.9), "bend_n": 1.0, "bend_f": 1.0, "grip": 0.0, "blade": 60.0, "reach": 1.0, "loose": 0.0, "roll": 0.0, "spin": 0.0, "air": 0.0,
	"foot_n": Vector3(-0.2, 0, 0), "foot_f": Vector3(0.2, 0, 0), "wind": Vector2.ZERO}

const PLACES: Array[String] = ["trunk", "head", "weapon", "load", "hand", "foot", "thigh", "shin", "upper", "lower"]      # what "on" may name, beside a cloth
const LOOSE: float = 0.4           # how much longer the bones of a loose body are, for things; people say "apart": 0

var bones: Dictionary
var data: Dictionary
var ramps: Dictionary = {}


static func open(path: String) -> DrwBody:
	return make((load(path) as GDScript).get_script_constant_map().BODY)


static func make(from: Dictionary) -> DrwBody:
	var b := DrwBody.new()
	b.data = from
	b.bones = BONES.merged(from.get("bones", {}), true)
	for name: String in from.ramps:
		if from.ramps[name].all(func(c: Variant) -> bool: return c is String and Color.html_is_valid(c)):      # else problems() says so
			b.ramps[name] = DrwInk.ramp(from.ramps[name])
	return b


## Every move this body can do: the library, and its own.
func moves() -> Dictionary:
	return (data.get("moves", DrwMoves.ALL) as Dictionary).merged(data.get("own_moves", {}), true)


func poses() -> Dictionary:
	return (data.get("poses", DrwMoves.POSES) as Dictionary).merged(data.get("own_poses", {}), true)


func move(clip: String) -> DrwMove:
	return DrwMove.make(moves()[clip], poses(), moves())


## Changes with everything that is written in the body and its moves. A baked sheet keeps it ("body"): is it another one, bake again.
func mark() -> String:
	return JSON.stringify([data, moves(), poses()]).md5_text().left(12)


## What is wrong in the data, in plain words. Empty: it can be painted.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var cloth: Dictionary = data.get("cloth", {})
	for name: String in data.get("bones", {}):
		if not BONES.has(name):
			out.append("no bone '%s', only: %s" % [name, ", ".join(BONES.keys())])
	for name: String in data.ramps:
		var colours: Array = data.ramps[name]
		if colours.size() < 3 or colours.size() > 5:
			out.append("ramp '%s' has %d colours: 3 to 5, dark to light" % [name, colours.size()])
		for c: Variant in colours:
			if not (c is String and Color.html_is_valid(c)):
				out.append("ramp '%s': %s is no colour like \"#dc8327\"" % [name, c])
	for name: String in cloth:
		if name.right(2) in ["_n", "_f"] and not data.groups.values().any(func(g: Dictionary) -> bool: return g.on == name.left(-2)):
			out.append("cloth '%s': _n and _f mean the near and the far of two, write one group on '%s'" % [name, name.left(-2)])
	for name: String in data.order + data.get("over", []):
		if not data.groups.has(name) and not (name.right(2) in ["_n", "_f"] and data.groups.has(name.left(-2))):
			out.append("order: there is no group '%s'" % name)
	for name: String in data.groups:
		var group: Dictionary = data.groups[name]
		if not (name in data.order or name + "_n" in data.order or name + "_f" in data.order):
			out.append("group '%s' is not in order: nobody paints it" % name)
		if not (group.on in PLACES or group.on.trim_suffix("_n").trim_suffix("_f") in PLACES or cloth.has(group.on) or cloth.has(group.on + "_n") or cloth.has(group.on + "_f")):
			out.append("group '%s' is on '%s', which is no bone and no cloth" % [name, group.on])
		for part: Dictionary in group.parts:
			if not part.has("stamp") and not data.ramps.has(part.get("ramp", "")):
				out.append("group '%s': there is no ramp '%s'" % [name, part.get("ramp", "")])
	return out


# --- painting ---------------------------------------------------------------------------------------------------------------------

## Draws a stance (px from the feet, looking right). `which`: "all", "body" (without cloth) or "over" (only what lies before live cloth).
func paint(s: Dictionary, size: Vector2i, feet: Vector2, which: String = "all") -> DrwInk:
	var ink := DrwInk.new(size.x, size.y)
	ink.lamp = Vector3(data.lamp[0], data.lamp[1], data.lamp[2]).normalized() if data.has("lamp") else ink.lamp
	ink.line = Color(data.get("line", "#170b20")).to_abgr32()
	s = _still_head(s, feet)
	for name: String in data.order:
		var side := name.right(2) if name.right(2) in ["_n", "_f"] else ""
		var group: Dictionary = data.groups.get(name, data.groups.get(name.trim_suffix(side), {}))
		var on: String = group.on
		if which == "over" and not name in data.get("over", []) or which == "body" and data.get("cloth", {}).has(on + side):
			continue
		var dim: float = -float(data.get("far", 0.42)) if side == "_f" else 0.0
		for part: Dictionary in group.parts:
			_part(ink, part, on, side, dim, s, feet)
	if data.has("touch"):                   # white touches beside the line: "touch": "#fffaf0"
		ink.touch(data.touch)
	ink.outline()
	return ink


## See head_still. Only the picture: the stance, and what hangs on the head, stay as they are.
func _still_head(s: Dictionary, feet: Vector2) -> Dictionary:
	if not data.has("head_still"):
		return s
	var how: Dictionary = data.head_still
	var tilt := wrapf(s.head_deg, -180.0, 180.0)
	var lies: Array = how.get("lies", [-INF, INF])
	if s.lean < float(lies[0]) or s.lean > float(lies[1]):
		tilt = wrapf(s.lean, -180.0, 180.0)
	var in_px := Vector2(how.px[0], how.px[1]) if how.has("px") else Vector2(0.5, 0.5)
	var turn := 0.0 if absf(tilt) <= float(how.till) else snappedf(tilt, how.step)
	return s.merged({"head_deg": float(how.at) + turn, "head_quarters": int(turn / 90.0),
		"head": (s.head + feet - in_px).round() + in_px - feet}, true)


func _part(ink: DrwInk, part: Dictionary, on: String, side: String, dim: float, s: Dictionary, feet: Vector2) -> void:
	var cloth: bool = data.get("cloth", {}).has(on + side)
	var loose: float = s.get("loose", 0.0)
	if part.get("only_loose", false) and loose < 0.1:
		return
	var put := _onto(on + side, s, feet) if not cloth else Callable()
	if part.has("block"):
		var middle := on_trunk(s, _v(part.block)) + feet
		var turned: float = s.lean + s.curl * minf(float(part.block[1]) / float(bones.neck[1]), 1.0)
		put = func(p: Array) -> Vector2: return middle + Vector2(p[0], p[1]).rotated(deg_to_rad(turned))
	if part.has("fly") and loose > 0.0:
		var still := put
		var away := _v(part.fly) * loose
		var middle: Vector2 = still.call([0, 0])
		put = func(p: Array) -> Vector2: return middle + (still.call(p) - middle).rotated(deg_to_rad(part.fly[2] * loose)) + away
	if part.has("stamp"):
		var quarters: int = s.get("head_quarters", 0) if on == "head" else 0
		if quarters == 0:
			ink.stamp(part.stamp, put.call(part.at), part.colours)
			return
		for y in part.stamp.size():
			for x in (part.stamp[y] as String).length():
				if part.colours.has(part.stamp[y][x]):
					ink.dot((put.call(part.at) as Vector2).round() + Vector2(x, y).rotated(quarters * PI / 2.0).round(), part.colours[part.stamp[y][x]])
		return
	var outlines: Array[PackedVector2Array] = []
	var how := {"lift": float(part.get("lift", 0.0)) + dim * float(part.get("dim", 1.0))}
	for word: String in ["flat", "seam", "need", "steps"]:
		if part.has(word):
			how[word] = part[word]
	var folds := []
	if cloth:
		var line := PackedVector2Array()
		var under: Vector2 = s.under.get(on + side, Vector2.ZERO) * float(part.get("under", 0.0))
		var chain: PackedVector2Array = s.cloth[on + side]
		for i in chain.size():
			line.append(chain[i] + feet + under * i / (chain.size() - 1))
		if part.get("end", false):
			var way := line[-1] - line[-2]
			put = func(p: Array) -> Vector2: return line[-1] + Vector2(p[0], p[1]).rotated(way.angle())
		else:
			outlines.append(DrwInk.ribbon(line, part.ribbon))
			for f: Array in part.get("folds", []):         # along the middle of the cloth
				folds.append([line.slice(1, -1), f[0], f[1]])
	elif part.has("limb"):
		var ends: Array = s.lines[on + side]
		outlines.append(DrwInk.limb(ends[0] + feet, ends[1] + feet, part.limb[0], part.limb[1], part.limb[2] if part.limb.size() > 2 else 0.0))
	if outlines.is_empty():
		for shape: Variant in part.get("shapes", [part.get("shape", [])]):
			outlines.append(_outline(shape, put))
		for f: Array in part.get("folds", []):
			folds.append([_outline(f[0], put), f[1], f[2]])
	var holes := []
	for shape: Variant in part.get("holes", []):
		holes.append(_outline(shape, put))
	how.folds = folds
	how.holes = holes
	ink.part(outlines, ramps[part.ramp], part.get("round", 3.0), how)


func _outline(shape: Variant, put: Callable) -> PackedVector2Array:
	var points: Array = []
	if shape is Dictionary:
		var c: Array = shape.circle
		for p in DrwInk.circle(Vector2(c[0], c[1]), c[2], c[3] if c.size() > 3 else 1.0):
			points.append([p.x, p.y])
	else:
		points = shape
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(put.call(p))
	return out


## Named places of a stance, for effects and rules: px from the feet, looking right. The near hand holds the weapon and is the right one.
func points(s: Dictionary) -> Dictionary:
	var out := {"neck": s.neck, "hip": s.pelvis, "head": s.head, "hand": s.hand_n, "hand_l": s.hand_f, "base": on_bone("weapon", s, [4.0, 0.0]), "tip": s.tip}
	for side: String in ["_n", "_f"]:              # the place of the flat sole: it stands still while the foot rolls
		var deg: float = s["foot" + side + "_deg"]
		out["foot_r" if side == "_n" else "foot_l"] = s["foot" + side] - _ankle(Vector3.ZERO, deg, 1.0)
	for name: String in data.get("cloth", {}):     # where live cloth hangs
		out[name] = DrwCloth.root(self, data.cloth[name], s)
	return out


## The way from a point on a bone to its place in the picture.
func _onto(bone: String, s: Dictionary, feet: Vector2) -> Callable:
	match bone:
		"trunk":
			var flutter: float = s.get("flutter", 0.0)
			return func(p: Array) -> Vector2: return on_trunk(s, Vector2(p[0], p[1]) + (Vector2(p[2], p[3]) * flutter if p.size() > 2 else Vector2.ZERO)) + feet
		"weapon":
			var fist: Vector2 = s.hand_n + feet
			return func(p: Array) -> Vector2:
				var x: float = p[0] * s.reach if p[0] > 0 else float(p[0])
				# In a fast swing the tip hangs back: the blade lies along its arc.
				return fist + Vector2(x, p[1]).rotated(deg_to_rad(s.blade - s.get("bow", 0.0) * maxf(x, 0.0) / maxf(bones.reach, 1.0)))
		"head":
			return func(p: Array) -> Vector2: return s.head + feet + (Vector2(p[0], p[1]) * float(bones.head_size)).rotated(deg_to_rad(s.head_deg))
		"load":
			var between: Vector2 = (s.hand_n + s.hand_f) * 0.5 + feet
			return func(p: Array) -> Vector2: return between + Vector2(p[0], p[1]).rotated(deg_to_rad(s.blade + s.roll))
	if s.lines.has(bone):
		var ends: Array = s.lines[bone]
		var way: Vector2 = ends[1] - ends[0]
		return func(p: Array) -> Vector2:
			return ends[0] + feet + (Vector2(p[0], p[1]) if p.size() == 2 else Vector2(way.length() * p[0] + p[1], p[2])).rotated(way.angle())
	var at: Vector2 = s[bone] + feet                         # hand, foot
	return func(p: Array) -> Vector2: return at + Vector2(p[0], p[1]).rotated(deg_to_rad(s[bone + "_deg"]))


## The places in px of a pose, for this body: hips and feet by the length of its leg, hands by the length of its arm.
## A foot that stands is never moved: first its heel comes up, then the hips come down to it.
func stance(pose: Dictionary) -> Dictionary:
	var p := REST.merged(pose, true)
	var leg := leg_px()
	var arm: float = bones.upper + bones.lower
	var apart: float = 1.0 + float(data.get("apart", LOOSE)) * p.loose
	var reach: float = (bones.thigh + bones.shin) * apart - 0.4
	var s := {"pelvis": p.hip * leg, "lean": p.lean, "curl": p.curl, "twist": p.twist * -float(bones.neck[1]) * 0.12, "blade": p.blade, "reach": p.reach, "stretch": p.stretch * apart, "loose": p.loose, "roll": p.roll, "air": p.air > 0.5,
		"bend_n": p.bend_n, "bend_f": p.bend_f, "knee_n": -1.0, "knee_f": -1.0, "wind": p.wind, "flutter": 0.0}
	for turn in 2:
		for side: String in ["_n", "_f"]:
			var foot: Vector3 = p["foot" + side]
			var hip := on_trunk(s, _v(bones["hip" + side]))
			var deg := foot.z
			var ankle := _ankle(foot, deg, leg)
			while ankle.distance_to(hip) > reach and foot.y > -0.02 and deg >= 0.0 and deg < 64.0:
				deg += 2.0
				ankle = _ankle(foot, deg, leg)
			var over := ankle.distance_to(hip) - reach
			if over > 0.0:
				if foot.y > -0.02 and not s.air:
					s.pelvis += (ankle - hip).normalized() * over
				else:
					ankle += (hip - ankle).normalized() * over
			s["foot" + side] = ankle
			s["foot" + side + "_deg"] = deg
	s.neck = on_trunk(s, _v(bones.neck))
	var bow := deg_to_rad(16.0 + 0.8 * (p.lean + p.curl) + p.neck)
	s.head = s.neck + Vector2(sin(bow), -cos(bow)) * float(bones.head) * apart
	s.head_deg = p.look
	s.hand_n = _reach("_n", s, p.hand_n, arm)
	var free := _reach("_f", s, p.hand_f, arm)
	var held: Vector2 = s.hand_n + Vector2(float(bones.grip), 0).rotated(deg_to_rad(p.blade))
	s.hand_f = free.lerp(held, p.grip)
	if not data.get("stretchy", false):
		var from := on_trunk(s, _v(bones.shoulder_f) + Vector2(-s.twist, 0))
		s.hand_f = from + (s.hand_f - from).limit_length(arm * apart * 0.99)
	# A weapon that would go into the floor swings past the eye instead: it looks shorter.
	var deep: float = sin(deg_to_rad(p.blade)) * bones.reach * p.reach
	if p.spin != 0.0:
		_spin(s, p.spin)
	elif deep > 1.0 and not s.air and s.hand_n.y + deep > -1.0:
		s.reach = maxf(p.reach * (-1.0 - s.hand_n.y) / deep, 0.3)
	return joints(s)


## The whole figure turns over, round the middle of its trunk: for a somersault.
func _spin(s: Dictionary, degrees: float) -> void:
	var middle := on_trunk(s, _v(bones.neck) * 0.3)
	for place: String in ["pelvis", "head", "hand_n", "hand_f", "foot_n", "foot_f"]:
		s[place] = middle + (s[place] - middle).rotated(deg_to_rad(degrees))
	for angle: String in ["lean", "blade", "head_deg", "foot_n_deg", "foot_f_deg"]:
		s[angle] += degrees


## A point of a bone in a stance, px from the feet. The bones: see "on" at the top.
func on_bone(bone: String, s: Dictionary, p: Array) -> Vector2:
	return _onto(bone, s, Vector2.ZERO).call(p)


## About how tall it stands, px.
func tall() -> float:
	return leg_px() - float(bones.neck[1]) + float(bones.head) + 9.0 * float(bones.head_size)


## Hip to sole of a straight leg: the measure of hips and feet.
func leg_px() -> float:
	return bones.thigh + bones.shin + bones.ankle


## The ankle over a sole that rolls: over the ball when the heel is up (more than 0 degrees), over the heel when the toes are up.
## The toes are stiff: high on the ball it comes up on their tips, so that they do not go into the floor.
func _ankle(foot: Vector3, deg: float, leg: float) -> Vector2:
	var pivot := Vector2(bones.ball if deg > 0.0 else bones.heel, 0)
	var tips := maxf(bones.toe - bones.ball, 0.0) * sin(deg_to_rad(clampf(deg, 0.0, 90.0)))
	return Vector2(foot.x, foot.y) * leg + pivot + (Vector2(0, -bones.ankle) - pivot).rotated(deg_to_rad(deg)) - Vector2(0, tips)


func _reach(side: String, s: Dictionary, v: Vector2, arm: float) -> Vector2:
	return on_trunk(s, _v(bones["shoulder" + side]) + Vector2(s.twist if side == "_n" else -s.twist, 0)) + v.limit_length(0.985) * arm * (1.0 + float(data.get("apart", LOOSE)) * s.loose)


## All joints from the places a stance is made of (px from the feet): elbows and knees are found so that the bones keep their length.
func joints(p: Dictionary) -> Dictionary:
	var s := {"lean": 0.0, "curl": 0.0, "twist": 0.0, "blade": 0.0, "reach": 1.0, "head_deg": 0.0, "bend_n": 1.0, "bend_f": 1.0, "knee_n": -1.0, "knee_f": -1.0, "roll": 0.0, "air": false, "cloth": {}, "under": {}, "lines": {}}
	s.merge(p, true)
	s.neck = on_trunk(s, _v(bones.neck))
	var apart: float = 1.0 + float(data.get("apart", LOOSE)) * s.get("loose", 0.0)
	for side: String in ["_n", "_f"]:
		var shoulder := on_trunk(s, _v(bones["shoulder" + side]) + Vector2(s.twist if side == "_n" else -s.twist, 0))
		var hip := on_trunk(s, _v(bones["hip" + side]))
		var hand: Vector2 = s["hand" + side]
		var foot: Vector2 = s["foot" + side]
		var elbow := DrwInk.knee(shoulder, hand, bones.upper * apart, bones.lower * apart, s["bend" + side])
		var knee := DrwInk.knee(hip, foot, bones.thigh * apart, bones.shin * apart, s["knee" + side])
		s["hand" + side + "_deg"] = rad_to_deg((hand - elbow).angle())
		s.lines.merge({"upper" + side: [shoulder, elbow], "lower" + side: [elbow, hand], "thigh" + side: [hip, knee], "shin" + side: [knee, foot]}, true)
	s.tip = tip(s)
	return s


## The end of the weapon, or of what BODY calls so: "tip": [bone, x, y].
func tip(s: Dictionary) -> Vector2:
	var at: Array = data.get("tip", ["weapon", bones.reach, 0])
	return on_bone(at[0], s, [at[1], at[2]])


static func _v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


## A point of the upright trunk in this stance: it leans at the hip and curls more the higher it lies.
func on_trunk(s: Dictionary, p: Vector2) -> Vector2:
	var curl: float = s.get("curl", 0.0)
	p.y *= s.get("stretch", 1.0) if p.y < 0.0 else 1.0
	if curl == 0.0 or p.y >= 0.0:
		return s.pelvis + p.rotated(deg_to_rad(s.lean))
	var high: float = -float(bones.neck[1])
	var part := minf(-p.y / high, 1.0)
	# The spine is an arc: four short pieces, each turned a little more.
	var at := Vector2.ZERO
	for i in 4:
		at += Vector2(0, p.y / 4.0).rotated(deg_to_rad(s.lean + curl * part * (i + 0.5) / 4.0))
	return s.pelvis + at + Vector2(p.x, 0).rotated(deg_to_rad(s.lean + curl * part))

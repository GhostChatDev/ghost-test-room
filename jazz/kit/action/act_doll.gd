class_name ActDoll
extends RefCounted
## The placeholder person: a small figure of thick lines, posed from state(). Games put their own pictures in its place.
##   ActDoll.draw(self, hero.state(), hero.size, ActDoll.COLOURS)     feet at 0,0 of the canvas

const COLOURS: Dictionary = {"skin": Color("#f0c8a0"), "hair": Color("#3a2a4d"), "coat": Color("#3fa7a0"), "dark": Color("#24566b"), "leg": Color("#39405e"), "blade": Color("#e9f6ff"), "gun": Color("#c9cfda")}

const LONG: float = 0.75             # the blade, in parts of the height

## Degrees: 0 hangs down, 90 points ahead, 180 up. [lean, front arm, its elbow, back arm, its elbow, front leg, its knee, back leg, its knee, hips down in parts of the height]
const POSES: Dictionary = {
	"idle": [4, 18, 40, -20, 30, 10, -6, -12, -8, 0.0],
	"guard_idle": [10, 45, 60, 20, 70, 22, -16, -20, -16, 0.04],
	"crouch": [24, 40, 50, -10, 50, 80, -120, 20, -110, 0.0],
	"jump": [8, 120, 30, -50, 40, 60, -80, -10, -30, 0.0],
	"fall": [2, 140, 20, -120, 30, 30, -30, -25, -40, 0.0],
	"land": [26, 30, 30, -50, 30, 55, -90, 10, -80, 0.14],
	"wall_slide": [-8, 150, -20, 40, 20, 50, -100, 10, -40, 0.0],
	"dash": [48, 30, 20, -80, 10, 70, -60, -70, -10, 0.12],
	"backdash": [-22, 60, 40, 30, 60, 50, -20, -10, -40, 0.03],
	"block_high": [-4, 95, 70, 70, 80, 20, -14, -24, -10, 0.03],
	"hurt": [-30, 60, 20, 40, 30, 35, -10, -10, -30, 0.02],
	"stab": [22, 30, 14, 40, 20, 74, -104, 30, -96, 0.0],
	"start": [38, -60, 70, 70, 50, 62, -88, -38, -4, 0.08],
	"turn": [34, 70, 40, -60, 40, 40, -78, -52, -6, 0.12],
	"skid": [-20, 74, 20, -50, 60, 50, -4, 14, -66, 0.09],
	"apex": [6, 110, 40, -92, 40, 74, -104, 14, -84, 0.0],
	"land_hard": [50, 24, 14, -76, 20, 78, -118, 26, -112, 0.3],
	"dash_end": [14, 60, 40, -60, 40, 46, -16, -44, -28, 0.08],
	"aim_f": [2, 90, 0, 70, 30, 14, -8, -16, -8, 0.0],
	"wind": [-14, -120, -30, -40, 40, 26, -20, -26, -8, 0.03],
	"cut": [22, 80, 10, -50, 20, 44, -30, -40, -4, 0.07],
	"lift": [8, 96, 4, -44, 26, 30, -26, -34, -8, 0.02],
	"raise": [-6, 172, 0, -40, 30, 20, -20, -30, -10, 0.0],
	"low": [30, 50, 10, -60, 30, 80, -100, 10, -100, 0.0],
	"stomp": [6, 120, 30, -120, 30, 6, 0, 60, -110, 0.0],
}
## Short pictures: clip -> [where it goes on, part of its time it holds still first]. "run" goes on where a run begins.
const LEADS: Dictionary = {"start": ["run", 0.2], "turn": ["run", 0.4], "skid": ["idle", 0.5], "land_hard": ["idle", 0.35], "dash_end": ["idle", 0.2]}
## clip -> [pose of the wind-up, pose of the contact, angle of the blade in the wind-up, at the contact, at the end, pose of the end if it is another]; no angles: no blade.
## The contact is the first step of the active part. There the time stands still, so there the blade must be at the foe.
const MOVES: Dictionary = {
	"sword_1": ["wind", "cut", 200.0, 98.0, 40.0], "sword_2": ["cut", "cut", -30.0, 84.0, 150.0], "sword_3": ["raise", "cut", 230.0, 94.0, 35.0],
	"sword_up": ["low", "lift", -20.0, 104.0, 190.0, "raise"], "sword_air": ["raise", "cut", 220.0, 90.0, 20.0], "sweep": ["low", "low", -40.0, 82.0, 100.0],
	"sword_air_2": ["low", "lift", -30.0, 84.0, 170.0], "sword_air_3": ["raise", "cut", 260.0, 100.0, 5.0], "sword_down": ["raise", "stab", 14.0, 4.0, 0.0], "sword_final": ["raise", "cut", 290.0, 96.0, -20.0, "cut"],
	"axe_kick": ["raise", "stomp"], "flying_kick": ["jump", "stomp"], "jab_r": ["wind", "aim_f", 90.0, 90.0, 90.0],
}


static func draw(c: CanvasItem, s: Dictionary, size: Vector2i, colours: Dictionary) -> void:
	var clip: String = s.clip
	var t: float = s.t
	var f: float = s.facing
	var white: bool = s.get("flash", false)
	var h := float(size.y)
	if clip == "roll":
		return _ball(c, t, f, h, colours)
	var pose := _pose(s)
	var blade := _blade(s)
	if MOVES.has(clip):
		if s.phase == "active" and not is_nan(blade):
			_trail(c, h, f, lerpf(MOVES[clip][2], blade, t * 0.7), blade, colours.blade)     # the crescent lies behind the blade and closes up
	elif clip == "climb":
		var a := sin(t * TAU) * 30.0
		pose = [4, 150 + a, 10, 150 - a, 10, 50 + a, -80, 50 - a, -80, 0.0]
	elif clip == "crouch_aim":
		pose = POSES.crouch.duplicate()
	elif clip == "idle":
		pose = _mix(POSES.idle, POSES.guard_idle, 0.12 + 0.12 * sin(t * TAU))
	elif clip == "ko":
		c.draw_set_transform(Vector2(0, -2), -f * PI * 0.5 * minf(t * 2.0, 1.0))
	if s.get("shooting", false) or clip.begins_with("aim") or clip == "crouch_aim":
		var up: Vector2 = s.get("aim", Vector2(f, 0))
		pose = pose.duplicate()
		pose[1] = rad_to_deg(atan2(up.x * f, up.y))
		pose[2] = 0
	_figure(c, pose, h, f, colours, white, blade, s.get("shooting", false) or clip.contains("aim"))
	if s.get("charge", 0.0) > 0.3:
		var ring: float = 1.0 - fmod(t * 6.0, 1.0)
		c.draw_arc(Vector2(0, -h * 0.5), h * (0.3 + 0.4 * ring), 0, TAU, 16, Color("#8df0ff") if s.charge < 1.0 else Color("#fff27a"), 1.0)
	c.draw_set_transform(Vector2.ZERO)


## At t 0 the near foot comes down in front, at t 0.5 the far one: there the hero tells his steps (moved "step").
static func _run(t: float) -> Array:
	var a := cos(t * TAU)
	var b := sin(t * TAU)
	return [18, -50.0 * a, 60, 50.0 * a, 60, 46.0 * a, -14.0 - 62.0 * maxf(-b, 0.0), -46.0 * a, -14.0 - 62.0 * maxf(b, 0.0), 0.05 * absf(b)]


## The pose of a blow or of a picture that moves; everything else stands in POSES.
static func _pose(s: Dictionary) -> Array:
	var t: float = s.t
	if s.clip == "run":
		return _run(t)
	if s.clip == "apex":
		return _mix(POSES.jump, POSES.apex, t * 2.0) if t < 0.5 else _mix(POSES.apex, POSES.fall, t * 2.0 - 1.0)
	if LEADS.has(s.clip):
		var on: Array = LEADS[s.clip]
		return _mix(POSES[s.clip], _run(0.2) if on[0] == "run" else POSES[on[0]], smoothstep(on[1], 1.0, t))
	if not MOVES.has(s.clip):
		return POSES[ActClips.known(s.clip, func(c: String) -> bool: return POSES.has(c))] if ActClips.INSTEAD.has(s.clip) else POSES.get(s.clip, POSES.idle)
	var m: Array = MOVES[s.clip]
	var end: Array = POSES[m[5] if m.size() > 5 else m[1]]
	match s.phase:
		"startup": return _mix(POSES.idle, POSES[m[0]], 1.0 - (1.0 - t) * (1.0 - t))
		"active": return _mix(POSES[m[1]], end, 1.0 - (1.0 - t) * (1.0 - t))
		_: return _mix(end, POSES.idle, t * t)


## Degrees of the blade, or NAN without one.
static func _blade(s: Dictionary) -> float:
	var m: Array = MOVES.get(s.clip, [])
	if m.size() < 5:
		return NAN
	match s.phase:
		"startup": return m[2]
		"active": return lerpf(m[3], m[4], 1.0 - (1.0 - s.t) * (1.0 - s.t))
		_: return m[4]


## px from the feet to where the blow is: the tip of the blade, or the hand (the foot in a kick) without one.
static func tip(s: Dictionary, size: Vector2i) -> Vector2:
	var pose := _pose(s)
	var j := _joints(pose, float(size.y), s.facing)
	var blade := _blade(s)
	if not is_nan(blade):
		return j.hand + _way(blade, s.facing) * size.y * LONG
	return j.foot if s.clip in ["axe_kick", "flying_kick"] else j.hand


static func _mix(a: Array, b: Array, k: float) -> Array:
	var out := []
	for i in a.size():
		out.append(lerpf(a[i], b[i], k))
	return out


static func _way(degrees: float, f: float) -> Vector2:
	return Vector2(sin(deg_to_rad(degrees)) * f, cos(deg_to_rad(degrees)))


## Where hips, neck, the near hand and the near foot are, px from the feet.
static func _joints(p: Array, h: float, f: float) -> Dictionary:
	var leg := h * 0.23
	# The hips stand as high as the longer leg, so the feet are always on the ground.
	var down := maxf(_way(p[5], f).y * leg + _way(p[5] + p[6], f).y * leg, _way(p[7], f).y * leg + _way(p[7] + p[8], f).y * leg)
	var hip := Vector2(0, -down - 1.0)
	var up := _way(180.0 - p[0], f)
	var neck := hip + up * h * 0.32
	var hand := neck + up * -2.0 + (_way(p[1], f) + _way(p[1] + p[2], f)) * h * 0.17
	return {"hip": hip, "up": up, "neck": neck, "hand": hand, "foot": hip + (_way(p[5], f) + _way(p[5] + p[6], f)) * leg}


static func _figure(c: CanvasItem, p: Array, h: float, f: float, col: Dictionary, white: bool, blade: float, gun: bool) -> void:
	var paint := func(key: String) -> Color: return Color.WHITE if white else col[key]
	var leg := h * 0.23
	var k := thick(h)
	var j := _joints(p, h, f)
	var hip: Vector2 = j.hip
	var up: Vector2 = j.up
	var neck: Vector2 = j.neck
	var arm := h * 0.17
	for side in [1, 0]:           # far limbs first
		var i: int = side * 2
		var shade := 0.3 if side == 1 else 0.0
		var knee := hip + _way(p[5 + i], f) * leg
		var foot := knee + _way(p[5 + i] + p[6 + i], f) * leg
		var elbow := neck + up * -2.0 + _way(p[1 + i], f) * arm
		var hand := elbow + _way(p[1 + i] + p[2 + i], f) * arm
		if side == 1:
			_limb(c, neck + up * -2.0, elbow, hand, (paint.call("dark") as Color), 3.0 * k)
		_limb(c, hip, knee, foot, (paint.call("leg") as Color).darkened(shade), 4.0 * k)
		_block(c, foot, Vector2(-2.0 if f > 0 else -3.0, -1.0), Vector2(5, 2), paint.call("hair"), k)
		if side == 0:
			c.draw_line(hip, neck, paint.call("dark"), 8.0 * k)
			c.draw_line(hip + up, neck, paint.call("coat"), 6.0 * k)
			var head := neck + up * h * 0.1
			c.draw_circle(head.round() if k == 1.0 else head, h * 0.13, paint.call("hair"))
			_block(c, head, Vector2(0.0 if f > 0 else -3.0, -1.0), Vector2(3, 3), paint.call("skin"), k)
			_limb(c, neck + up * -2.0, elbow, hand, paint.call("coat"), 3.0 * k)
			_block(c, hand, -Vector2.ONE, Vector2(2, 2), paint.call("skin"), k)
			if not is_nan(blade):
				var way := _way(blade, f)
				c.draw_line(hand - way * 2.0, hand + way * h * LONG, paint.call("blade"), 2.0 * k)
			elif gun:
				var way := (hand - elbow).normalized()
				c.draw_line(hand - way * k, hand + way * 6.0 * k, paint.call("gun"), 3.0 * k)


## How much thicker the lines of a tall body are.
static func thick(h: float) -> float:
	return maxf(1.0, h / 34.0)


## Foot, face and hand. On a small body on whole pixels.
static func _block(c: CanvasItem, at: Vector2, off: Vector2, size: Vector2, colour: Color, k: float) -> void:
	c.draw_rect(Rect2((at + off).round() if k == 1.0 else at + off * k, size * k), colour)


static func _limb(c: CanvasItem, a: Vector2, b: Vector2, d: Vector2, colour: Color, width: float) -> void:
	c.draw_line(a, b, colour, width)
	c.draw_line(b, d, colour, width)
	c.draw_circle(b, width * 0.4, colour)


## The way of the blade as a bright crescent.
static func _trail(c: CanvasItem, h: float, f: float, from: float, to: float, colour: Color) -> void:
	var points: PackedVector2Array = []
	var at := Vector2(f * 3.0, -h * 0.55)
	for i in 9:
		points.append(at + _way(lerpf(from, to, i / 8.0), f) * h * 1.12)
	for i in 9:
		var k := 1.0 - i / 8.0
		points.append(at + _way(lerpf(from, to, k), f) * h * (1.08 - 0.45 * k))
	if absf(to - from) > 4.0:
		c.draw_polygon(points, [Color(colour, 0.75)])


static func _ball(c: CanvasItem, t: float, f: float, h: float, col: Dictionary) -> void:
	var r := h * 0.5
	c.draw_circle(Vector2(0, -r), r, col.dark)
	c.draw_circle(Vector2(0, -r), r - 2.0 * thick(h), col.coat)
	var way := Vector2.from_angle(t * TAU * 2.0 * f)
	c.draw_circle(Vector2(0, -r) + way * r * 0.5, r * 0.4, col.hair)
	c.draw_line(Vector2(0, -r), Vector2(0, -r) - way * (r - 1.0), col.leg, 3.0 * thick(h))

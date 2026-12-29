class_name DrwMove
extends RefCounted
## The in-between engine: a move is a few key poses with step numbers, this makes the pose of every step.
##   var move := DrwMove.make(DrwMoves.ALL.sword_1, DrwMoves.POSES)
##   move.pose(8.0) -> {"hip": ..., "lean": ..., "hand_n": ...}      8 = steps from the start of the move, may lie between two steps
## A move and the words of a pose: see the guide at the top of drw_moves.gd. What it does by itself, so that no key is needed for it:
## - Hands go round the shoulder and blades round the fist: arcs. Hips sink a little between two stands. Nothing goes in a straight line.
## - The hips lead, the head, the look and the free arm come later (LAG, in steps). At "contact" and at both ends all have arrived.
## - A hold drifts on by a few percent, or the body looks frozen. A standing foot stays exactly where it is; a foot that steps is lifted.
## - A foot on the ground goes back as fast as the floor, in a loop with "stride" and in a move with "way".

const LAG: Dictionary = {"hip": -0.8, "lean": -0.3, "curl": 0.5, "twist": 0.0, "hand_n": 0.0, "blade": 0.3, "hand_f": 1.3, "neck": 1.4, "look": 1.0, "grip": 0.0}
const DRIFT: float = 0.06          # of the last way, during a hold
const DIP: float = 0.10            # how far the hips sink, of the way they go
const LIFT: float = 0.12           # how high a stepping foot goes, of its way

var length: int = 1                # steps
var phases: Dictionary = {}        # phase -> steps, in order; "loop" goes round
var round_: bool = false
var stride: float = 0.0            # of a loop, in leg lengths
var way: Array = []                # of a move: leg lengths the body has gone at each step
var whole: bool = false            # its places go from exactly 0 to exactly 1
var blown: Vector2 = Vector2.ZERO  # the wind on hair and cloth before it begins
var pictures: Dictionary = {}      # phase -> how many, or in which steps of it; not named: as many as the movement needs
var contact: float = -1.0          # the step in which the blow counts
var _tracks: Dictionary = {}       # channel -> [[step, PackedFloat32Array, ease], ...]


## `moves`: the library, for keys like "run@0.18", the pose another move has there.
static func make(data: Dictionary, poses: Dictionary, moves: Dictionary = {}) -> DrwMove:
	var m := DrwMove.new()
	m.phases = data.phases
	m.length = 0
	for phase: String in m.phases:
		if phase == "active" and m.phases.has("startup"):
			m.contact = m.length
		m.length += int(m.phases[phase])
	m.round_ = m.phases.has("loop")
	m.stride = data.get("stride", 0.0)
	m.way = data.get("way", [])
	m.whole = data.get("whole", false)
	m.blown = Vector2(data.blown[0], data.blown[1]) if data.has("blown") else Vector2.ZERO
	var many: Variant = data.get("pictures", {})
	m.pictures = many if many is Dictionary else {m.phases.keys()[0]: many}
	m._read(data, poses, moves)
	return m


## The feet have gone so far over the floor at a step, in leg lengths.
func gone(step: float) -> float:
	if way.is_empty() or step <= -1.0:
		return 0.0
	var i := mini(floori(step), way.size() - 1)
	var a: float = way[i] if i >= 0 else 0.0
	return lerpf(a, way[mini(i + 1, way.size() - 1)], step - floorf(step)) if step < way.size() - 1 else float(way[-1])


## The pose of a name with all it is built "from". "run@0.18" is the pose of the move run at 0.18 of its way.
static func full(pose: Variant, poses: Dictionary, moves: Dictionary = {}) -> Dictionary:
	if pose is String and "@" in pose:
		var other := make(moves[pose.get_slice("@", 0)], poses, moves)
		var there := other.pose(float(pose.get_slice("@", 1)) * other.length)
		for channel: String in there:
			var v: Variant = there[channel]
			there[channel] = v if v is float else ([v.x, v.y] if v is Vector2 else [v.x, v.y, v.z])
		return there
	var p: Dictionary = poses[pose] if pose is String else pose
	if not p.has("from"):
		return p
	var out := full(p.from, poses, moves).merged(p, true)
	out.erase("from")
	return out


## Phase and the 0..1 in it that the rules give for a step (ActAttack.phase_at).
func place(step: int) -> Array:
	var left := step
	for phase: String in phases:
		var n: int = phases[phase]
		if left < n:
			if whole:
				return [phase, float(left) / maxi(n - 1, 1)]
			match phase:
				"loop": return [phase, float(left) / n]
				"startup": return [phase, (left + 0.5) / n]
				"active": return [phase, float(left) / maxi(n - 1, 1) if contact >= 0.0 else float(left + 1) / n]
			return [phase, float(left + 1) / n]
		left -= n
	return [phases.keys()[-1], 1.0]


func pose(step: float) -> Dictionary:
	var out := {}
	for channel: String in _tracks:
		var v := _at(channel, step - _late(channel, step))
		if channel in ["hand_n", "hand_f"]:
			out[channel] = Vector2.from_angle(v[0]) * v[1]
		else:
			out[channel] = v[0] if v.size() == 1 else (Vector2(v[0], v[1]) if v.size() == 2 else Vector3(v[0], v[1], v[2]))
			if channel.begins_with("foot"):
				out[channel].x -= gone(step)
	return out


# --- reading ----------------------------------------------------------------------------------------------------------------------

func _read(data: Dictionary, poses: Dictionary, moves: Dictionary) -> void:
	var keys: Array = []
	for k: Array in data.keys:
		var how: Dictionary = {"ease": k[2]} if k.size() > 2 and k[2] is String else (k[2] if k.size() > 2 else {})
		keys.append([float(k[0]) * (length if round_ else 1), full(k[1], poses, moves), how])
	for k: Array in keys:
		for channel: String in k[1]:
			_key(channel, k[0], k[1][channel], k[2])
			if k[2].has("hold"):
				_hold(channel, k[0] + float(k[2].hold), k[2].get("drift", DRIFT))
	# Channels of their own: "tracks": {"foot_n": [[when, value, ease], ...]}. "other_leg": the far one does the same half a loop later.
	for channel: String in data.get("tracks", {}):
		_tracks.erase(channel)
		for k: Array in data.tracks[channel]:
			_key(channel, k[0] * (length if round_ else 1), k[1], {"ease": k[2]} if k.size() > 2 else {})
	for channel: String in ["foot_n", "foot_f"]:
		if stride > 0.0:
			_floor(_tracks.get(channel, []))
		elif not way.is_empty():
			_ground(_tracks.get(channel, []))
	if data.get("other_leg", false):
		var by: String = "foot_n" if data.tracks.has("foot_n") else "foot_f"
		_tracks["foot_f" if by == "foot_n" else "foot_n"] = _shifted(_tracks[by], length * 0.5)
	# "twice": these channels are written for half a loop, for one step of the two, and repeat.
	for channel: String in data.get("twice", []):
		_tracks[channel] = _tracks[channel] + _tracks[channel].map(func(k: Array) -> Array: return [k[0] + length * 0.5, k[1], k[2]])
	for channel: String in _tracks:
		_smooth(channel)


func _key(channel: String, step: float, value: Variant, how: Dictionary) -> void:
	var v := PackedFloat32Array([value]) if value is float or value is int else PackedFloat32Array(value)
	var track: Array = _tracks.get_or_add(channel, [])
	if channel in ["hand_n", "hand_f"]:            # angle and length, the shorter way round from the key before
		v = PackedFloat32Array([atan2(v[1], v[0]), Vector2(v[0], v[1]).length()])
		if not track.is_empty():
			v[0] = track[-1][1][0] + wrapf(v[0] - track[-1][1][0], -PI, PI)
	track.append([step, v, how.get("ease", "flow" if round_ else "both")])


func _hold(channel: String, until: float, drift: float) -> void:
	var track: Array = _tracks[channel]
	var v: PackedFloat32Array = track[-1][1].duplicate()
	if track.size() > 1 and not channel.begins_with("foot") and not channel.begins_with("bend"):
		for i in v.size():
			v[i] += (v[i] - track[-2][1][i]) * drift
	track.append([until, v, "slow"])


## A foot on the floor goes with the floor: only the first x of a stand is the animator's.
func _floor(track: Array) -> void:
	for i in range(1, track.size()):
		if _stands(track[i - 1]) and _stands(track[i]):
			track[i][1][0] = track[i - 1][1][0] - stride * (track[i][0] - track[i - 1][0]) / length
			track[i][2] = "linear"


## The same for a move with "way": its feet are kept as places on the ground, and pose() takes away what the body has gone.
func _ground(track: Array) -> void:
	for i in track.size():
		track[i][1][0] = track[i - 1][1][0] if i > 0 and _stands(track[i - 1]) and _stands(track[i]) else track[i][1][0] + gone(track[i][0])


func _shifted(track: Array, by: float) -> Array:
	var out := track.map(func(k: Array) -> Array: return [fmod(k[0] + by, length), k[1].duplicate(), k[2]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## Slopes at the keys, so that the way through them is one curve that never swings over a key. A loop gets its ends from the other side.
func _smooth(channel: String) -> void:
	var track: Array = _tracks[channel]
	if round_:
		var first: Array = track[0]
		var last: Array = track[-1]
		var turn := 0.0
		if channel.begins_with("hand"):            # the angle may have gone round once
			turn = roundf((last[1][0] - first[1][0]) / TAU) * TAU
		var before: PackedFloat32Array = last[1].duplicate()
		var after: PackedFloat32Array = first[1].duplicate()
		before[0] -= turn
		after[0] += turn
		track.push_front([last[0] - length, before, last[2]])
		track.append([first[0] + length, after, first[2]])
	for i in track.size():
		var here: PackedFloat32Array = track[i][1]
		var slope := PackedFloat32Array()
		slope.resize(here.size())
		if i > 0 and i < track.size() - 1:
			for c in here.size():
				var a: float = here[c] - track[i - 1][1][c]
				var b: float = track[i + 1][1][c] - here[c]
				var ta: float = maxf(track[i][0] - track[i - 1][0], 0.001)
				var tb: float = maxf(track[i + 1][0] - track[i][0], 0.001)
				if a * b > 0.0:
					slope[c] = signf(a) * minf(absf(a / ta + b / tb) * 0.5, 3.0 * minf(absf(a / ta), absf(b / tb)))
		track[i].append(slope)


static func _stands(k: Array) -> bool:
	return absf(k[1][1]) < 0.001


# --- the pose of a step -----------------------------------------------------------------------------------------------------------

## How late a channel is here. Nothing is late at the contact, at the start and at the end.
func _late(channel: String, step: float) -> float:
	var lag: float = LAG.get(channel, 0.0)
	if lag == 0.0:
		return 0.0
	if round_:
		return lag * length / 24.0
	var near := minf(step + 1.0, length - step)
	if contact >= 0.0:
		near = minf(near, absf(step - contact))
	return lag * clampf(near / (2.0 * absf(lag)), 0.0, 1.0)


func _at(channel: String, step: float) -> PackedFloat32Array:
	var track: Array = _tracks[channel]
	if round_:
		step = fposmod(step, length)
	var i := 0
	while i < track.size() - 2 and step >= track[i + 1][0]:
		i += 1
	if track.size() == 1 or step <= track[i][0]:
		return track[i][1]
	var a: Array = track[i]
	var b: Array = track[i + 1]
	var span: float = maxf(b[0] - a[0], 0.001)
	var u := eased(b[2], clampf((step - a[0]) / span, 0.0, 1.0))
	var out := PackedFloat32Array()
	for c in a[1].size():
		var way: float = b[1][c] - a[1][c]
		var from: float = a[3][c] * span
		var to: float = b[3][c] * span
		if b[2] != "flow":                         # the ease says how fast, the curve only where
			from = way if from == 0.0 or b[2] == "linear" else from
			to = way if to == 0.0 or b[2] == "linear" else to
		out.append(_curve(a[1][c], b[1][c], from, to, u))
	var far := absf(b[1][0] - a[1][0])
	if stride == 0.0 and channel == "hip" and b[2] != "linear":
		out[1] += far * DIP * 4.0 * u * (1.0 - u)
	elif stride == 0.0 and channel.begins_with("foot") and _stands(a) and _stands(b) and far > 0.08:
		out[1] -= (far * LIFT + 0.03) * 4.0 * u * (1.0 - u)
		out[2] += 24.0 * sin(u * PI) * signf(b[1][0] - a[1][0])
	return out


static func _curve(a: float, b: float, slope_a: float, slope_b: float, u: float) -> float:
	var v := 1.0 - u
	return a * v * v * (1.0 + 2.0 * u) + slope_a * u * v * v + b * u * u * (3.0 - 2.0 * u) - slope_b * u * u * v


## How a key is reached: "both" slowly away and slowly there, "in" ever faster, "out" fast away and slowly there, "slow" the same but more so,
## "snap" nothing at first and then all at once, "over" a little too far and back, "linear"; "flow" goes on through the key without a stop.
static func eased(how: String, u: float) -> float:
	match how:
		"in": return u * u
		"out": return 1.0 - (1.0 - u) * (1.0 - u)
		"slow": return 1.0 - pow(1.0 - u, 4.0)
		"snap": return u * u * u * u
		"over": return 1.0 + 2.4 * pow(u - 1.0, 3.0) + 1.4 * pow(u - 1.0, 2.0)
		"both": return u * u * (3.0 - 2.0 * u)
	return u

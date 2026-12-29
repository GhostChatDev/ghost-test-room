class_name DrwCloth
extends RefCounted
## Hair, tails and coats of a drawn body: chains of points that hang on it and are pulled along, so nobody draws them. They trail, whip past
## after a blow and settle last. Baked into the pictures here; for cloth that lives in the game bake without it (DrwBake, "live").
##   DrwCloth.hang(body, stances, {"loop": true, "travel": 3.7})      gives every stance its "cloth" and "under". "blown": the wind before it begins
## In BODY.cloth: name -> {"on": "head" or "trunk", "at": point on it, "long": px, "pieces": 3 to 5,
##    "weight": of the last point (1; 3 = a brass weight), "out": [x, y] the way it leaves the body, "stiff": 0..1, "lining": px it shows below}
## A pose blows on it with "wind": [x, y] in px a step for a body of 72 px; [-6, -3] = backwards and up.

const GRAVITY: float = 0.34        # px for each step and step
const DRAG: float = 0.075          # how much the air takes it along
const KEEP: float = 0.965          # of its speed, each half step
const RIPPLE: float = 0.030        # waves in the wind
const TURNS: int = 5               # rounds of a loop before it is written down


static func hang(body: DrwBody, stances: Array[Dictionary], how: Dictionary = {}) -> void:
	var round_: bool = how.get("loop", false)
	var travel := Vector2(-float(how.get("travel", 0.0)), 0)
	var blown: Vector2 = how.get("blown", Vector2.ZERO)
	var size := body.tall() / 72.0
	for name: String in body.data.get("cloth", {}):
		var c: Dictionary = body.data.cloth[name]
		var n: int = c.pieces
		var piece: float = float(c.long) / n
		var light := PackedFloat32Array()              # how easily each point is moved
		for i in n + 1:
			light.append(0.0 if i == 0 else (1.0 / float(c.get("weight", 1.0)) if i == n else 1.0))
		var at := PackedVector2Array()
		for i in n + 1:
			at.append(root(body, c, stances[0]) + Vector2(-0.25, 1).normalized() * piece * i)
		var old := at.duplicate()
		var wave := TAU * maxi(roundi(stances.size() / 13.0), 1) / stances.size() if round_ else TAU / 13.0
		var before := root(body, c, stances[0])
		var last: Dictionary = stances[-1] if round_ else stances[0]
		var warm := stances.size() * (TURNS - 1) if round_ else 60
		for k in range(-warm, stances.size()):
			var s: Dictionary = stances[posmod(k, stances.size())] if round_ else stances[maxi(k, 0)]
			var wind: Vector2 = (blown if k < 0 and not round_ else (s.wind + last.wind) * 0.5) * size + travel
			var to := root(body, c, s)
			for half in 2:
				at[0] = before.lerp(to, 0.5 + 0.5 * half)
				old[0] = at[0]
				var force := wind.length()
				for i in range(1, n + 1):
					var speed := at[i] - old[i]
					var pull := (Vector2(0, GRAVITY * size) + (wind * 0.5 - speed) * DRAG * light[i] * 2.0) * 0.5
					pull += wind.orthogonal() * RIPPLE * sin(wave * (k + half * 0.5) - i * 1.5) * light[i] if force > 1.0 else Vector2.ZERO
					old[i] = at[i]
					at[i] += (speed * KEEP + pull * 0.5).limit_length(piece * 1.5)
				_hold(at, piece, light, _out(body, c, s), c.get("stiff", 0.12))
				for i in range(1, n + 1 if not s.air else 0):
					at[i].y = minf(at[i].y, -1.5)              # not into the floor
			before = to
			last = s
			if k >= 0:
				s.cloth[name] = _laid(at, piece, not s.air)
				s.under[name] = lining(at, old, c)


## Every piece keeps its length, and bends softly.
static func _hold(at: PackedVector2Array, piece: float, light: PackedFloat32Array, out: Vector2, stiff: float) -> void:
	at[1] = at[1].lerp(at[0] + out * piece, stiff)
	for i in range(2, at.size()):
		at[i] = at[i].lerp(at[i - 1] + (at[i - 1] - at[i - 2]).normalized() * piece, 0.05 * light[i])
	for turn in 6:
		for i in range(1, at.size()):
			var way := at[i] - at[i - 1]
			var wrong := way.normalized() * (way.length() - piece) / (light[i - 1] + light[i])
			at[i - 1] += wrong * light[i - 1]
			at[i] -= wrong * light[i]


## As it is drawn: in a very fast swing the pieces are a little too long, so each one is laid at the end of the one before; not into the floor.
static func _laid(at: PackedVector2Array, piece: float, floor_: bool) -> PackedVector2Array:
	var out := at.duplicate()
	for i in range(1, at.size()):
		var way := (at[i] - at[i - 1]).normalized() * piece
		if floor_ and out[i - 1].y + way.y > -1.5:
			way.y = -1.5 - out[i - 1].y
			way.x = signf(way.x) * sqrt(maxf(piece * piece - way.y * way.y, 0.0))
		out[i] = out[i - 1] + way
	return out


## Where it hangs, px from the feet.
static func root(body: DrwBody, c: Dictionary, s: Dictionary) -> Vector2:
	return body.on_bone(c.on, s, c.at)


static func _out(body: DrwBody, c: Dictionary, s: Dictionary) -> Vector2:
	var out: Array = c.get("out", [-0.4, 1.0])
	return Vector2(out[0], out[1]).normalized().rotated(deg_to_rad(s.head_deg if c.on == "head" else s.lean))


## How far the lining lies beside the cloth: behind it when it hangs, below it when it flies, more the faster it goes.
static func lining(at: PackedVector2Array, old: PackedVector2Array, c: Dictionary) -> Vector2:
	var way := (at[-1] - at[0]).normalized()
	var fast := minf((at[-1] - old[-1]).length() * 0.25, 1.0)
	return Vector2(-way.y, -way.x) * float(c.get("lining", 0.0)) * (0.75 + 0.45 * fast)

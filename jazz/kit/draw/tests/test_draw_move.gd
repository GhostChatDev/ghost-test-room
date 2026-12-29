extends TestKit
## The in-between engine and the library, on every body: arcs instead of lines, late heads, feet that stand, bones that keep their length.

const BODIES: Array[String] = ["drw_winder", "drw_smith", "drw_porter"]
const ALOFT: Array[String] = ["apex", "fall", "sword_air", "sword_air_2", "sword_air_3", "sword_down", "launched"]        # there is no floor where these are shown


func run() -> void:
	_words()
	_ways()
	for name in BODIES:
		var body := DrwBody.open("res://kit/draw/bodies/%s.gd" % name)
		var moves: Dictionary = body.data.get("moves", DrwMoves.ALL)
		for clip: String in moves:
			_body(name, body, clip, DrwTake.of(body, DrwMove.make(moves[clip], body.data.get("poses", DrwMoves.POSES), moves)))
	_cloth()


## Every word of every pose is known, so a slip of the pen is found here.
func _words() -> void:
	var known := DrwBody.REST.keys() + ["from"]
	var wrong: Array[String] = []
	for name in BODIES:
		var data := DrwBody.open("res://kit/draw/bodies/%s.gd" % name).data
		var poses: Dictionary = data.get("poses", DrwMoves.POSES)
		for pose: String in poses:
			for word: String in poses[pose]:
				if not word in known:
					wrong.append("%s %s: %s" % [name, pose, word])
		for clip: String in data.get("moves", DrwMoves.ALL):
			var move: Dictionary = data.get("moves", DrwMoves.ALL)[clip]
			for word: String in move.get("tracks", {}):
				if not word in known:
					wrong.append("%s %s: %s" % [name, clip, word])
			for k: Array in move.keys:
				var there: Dictionary = data.get("moves", DrwMoves.ALL) if k[1] is String and "@" in k[1] else poses        # "run@0.18": of another move
				if k[1] is String and not there.has(k[1].get_slice("@", 0)):
					wrong.append("%s %s: no pose %s" % [name, clip, k[1]])
				for word: String in k[1] if k[1] is Dictionary else {}:
					if not word in known or word == "from" and not poses.has(k[1].from):
						wrong.append("%s %s: %s" % [name, clip, word])
	check(wrong.is_empty(), "every word of every pose is known %s" % [wrong])


func _ways() -> void:
	var poses := {"a": {"hip": [0, -0.9], "hand_n": [-0.5, -0.7], "blade": -170, "neck": 0, "foot_n": [0.4, 0, 0], "foot_f": [-0.2, 0, 0]},
		"b": {"hip": [0.6, -0.9], "hand_n": [0.9, 0.1], "blade": 10, "neck": 30, "foot_n": [0.4, 0, 0], "foot_f": [0.5, 0, 0]}}
	var move := DrwMove.make({"phases": {"startup": 10, "active": 4, "recovery": 8}, "keys": [[-1, "a"], [3, "a"], [10, "b", {"ease": "both", "hold": 4}], [21, "a"]]}, poses)
	var middle := move.pose(6.5)
	check(middle.hand_n.length() > 0.8 and middle.hand_n.y < -0.6, "the hand goes round the shoulder, not straight through: %s" % middle.hand_n)
	check(middle.hip.y > -0.87 and is_equal_approx(move.pose(10).hip.y, -0.9), "the hips sink on the way and come up again: %.3f" % middle.hip.y)
	check(middle.neck < 13.0 and is_equal_approx(move.pose(10).neck, 30.0), "the head comes later, but at the contact it is there: %.1f" % middle.neck)
	check(move.pose(12).blade > 10.5 and move.pose(12).blade < 25.0, "a hold drifts on: %.1f" % move.pose(12).blade)
	check(range(3, 22).all(func(i: int) -> bool: return move.pose(i).foot_n == Vector3(0.4, 0, 0)), "a foot that stands is not moved")
	check(move.pose(6.5).foot_f.y < -0.05 and move.pose(12).foot_f == Vector3(0.5, 0, 0), "a foot that steps is lifted, and put down")
	check(move.place(0) == ["startup", 0.05] and move.place(10) == ["active", 0.0] and move.place(13) == ["active", 1.0] and move.place(21) == ["recovery", 1.0], "places as the rules count them")
	var round_ := DrwMove.make(DrwMoves.ALL.run, DrwMoves.POSES)
	for channel: String in ["hip", "hand_f", "foot_n", "blade"]:
		check(round_.pose(0.0)[channel].is_equal_approx(round_.pose(round_.length)[channel]) if not round_.pose(0.0)[channel] is float else is_equal_approx(round_.pose(0.0)[channel], round_.pose(round_.length)[channel]), "the run goes round: %s" % channel)
	for how: String in ["both", "in", "out", "slow", "snap", "over", "linear", "flow"]:
		if absf(DrwMove.eased(how, 0.0)) > 0.0001 or absf(DrwMove.eased(how, 1.0) - 1.0) > 0.0001:
			check(false, "ease %s begins at 0 and ends at 1" % how)


func _body(name: String, body: DrwBody, clip: String, take: DrwTake) -> void:
	var title := "%s %s" % [name, clip]
	var arm := 0.0
	var leg := 0.0
	var under := 0.0
	var slide := 0.0
	var deep := 0.0
	var finite := true
	var last := {}
	var travel := take.move.stride * body.leg_px() / take.move.length
	for i in take.stances.size():
		var s := take.stances[i]
		var pose := take.move.pose(i)
		var apart: float = 1.0 + DrwBody.LOOSE * s.loose
		for side: String in ["_n", "_f"]:
			var up: Array = s.lines["upper" + side]
			var thigh: Array = s.lines["thigh" + side]
			var shin: Array = s.lines["shin" + side]
			var low: Array = s.lines["lower" + side]
			# Shorter is right: an elbow that changes sides passes in front of the body.
			arm = maxf(arm, maxf(up[0].distance_to(up[1]) - body.bones.upper * apart, low[0].distance_to(low[1]) - body.bones.lower * apart))
			leg = maxf(leg, maxf(absf(thigh[0].distance_to(thigh[1]) - body.bones.thigh * apart), absf(shin[0].distance_to(shin[1]) - body.bones.shin * apart)))
		var points := body.points(s)
		finite = finite and points.values().all(func(p: Vector2) -> bool: return p.is_finite())
		for foot: String in ["foot_r", "foot_l"]:
			var stands: bool = absf(pose["foot_n" if foot == "foot_r" else "foot_f"].y) < 0.000001
			under = maxf(under, points[foot].y)
			if stands and last.get(foot, false):
				var from: Vector2 = last[foot + "_at"]
				if take.move.stride > 0.0:
					slide = maxf(slide, absf(points[foot].x + travel - from.x))
			last[foot] = stands
			last[foot + "_at"] = points[foot]
		deep = maxf(deep, s.tip.y if not (s.air and clip in ALOFT) else 0.0)
	check((arm < 0.1 or body.data.get("stretchy", false)) and leg < 0.35, "%s: no arm is longer than its bones, thigh and shin keep their length: %.2f and %.2f px" % [title, arm, leg])
	check(finite, "%s: every place is a place" % title)
	check(under < 0.6 and deep < 1.5, "%s: nothing goes into the floor: feet %.1f, weapon %.1f px" % [title, under, deep])
	if take.move.stride > 0.0:
		check(slide < 0.5, "%s: a standing foot goes with the floor: %.2f px off in a step" % [title, slide])
	if take.move.contact >= 0.0:
		var c := int(take.move.contact)
		check(c in take.shown and 0 in take.shown, "%s: the contact and the first step have pictures of their own" % title)
		var before := take.stances[c - 1]
		check(before.tip.distance_to(take.stances[c].tip) > body.tall() * 0.3, "%s: the picture before the contact does not show the blow yet: the tip is %.0f px away" % [title, before.tip.distance_to(take.stances[c].tip)])


## Cloth follows by itself: it trails in the run, whips past the head after the cut and hangs again at the end.
func _cloth() -> void:
	var body := DrwBody.open("res://kit/draw/bodies/drw_winder.gd")
	var end := func(s: Dictionary) -> Vector2: return s.cloth.tail[-1]
	var run_ := DrwTake.of(body, DrwMoves.move("run"))
	check(run_.stances.all(func(s: Dictionary) -> bool: return end.call(s).x < s.head.x - 25.0 and end.call(s).y < s.pelvis.y), "run: the tail streams behind her, above the hips")
	check(end.call(run_.stances[0]).distance_to(end.call(run_.stances[-1])) < 8.0, "run: the tail goes round with the loop")
	var cut := DrwTake.of(body, DrwMoves.move("sword_1"))
	var c := int(cut.move.contact)
	check(end.call(cut.stances[c]).x < cut.stances[c].head.x - 20.0, "cut: at the contact the tail is still far behind")
	check(range(c, cut.stances.size()).any(func(i: int) -> bool: return end.call(cut.stances[i]).y < cut.stances[i].head.y - 10.0), "cut: then it whips over the head")
	for s in cut.stances:
		var line: PackedVector2Array = s.cloth.tail
		for i in range(1, line.size()):
			if absf(line[i].distance_to(line[i - 1]) - 48.0 / 5.0) > 1.5:
				check(false, "the tail keeps its length")
				return
	check(true, "the tail keeps its length")

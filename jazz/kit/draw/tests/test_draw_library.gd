extends TestKit
## The library against the action kit: a picture of its own for every name a hero or a foe asks for, and each one does what its name says.
## All of it is measured on the stances, nothing is painted.

const HERO: Array[String] = ["idle", "run", "start", "turn", "skid", "jump", "apex", "fall", "land", "land_hard", "dash", "dash_end", "hurt", "ko", "crouch", "wall_slide",
	"sword_1", "sword_2", "sword_3", "sword_up", "sword_air", "sword_air_2", "sword_air_3", "sword_down", "sword_final"]
const FOE: Array[String] = ["idle", "walk_f", "hook", "hit_mid", "launched", "knockdown", "dizzy", "ko"]


func run() -> void:
	var porter := DrwBody.open("res://kit/draw/bodies/drw_porter.gd")
	check(DrwMoves.ALL.has_all(HERO), "the library has every clip an ActHero asks for")
	check(porter.data.moves.has_all(FOE), "the porter has every clip an ActFoe with a strike asks for")
	check(DrwMoves.ALL.keys()[0] == "idle" and porter.data.moves.keys()[0] == "idle", "idle comes first: it stands in for a clip that is missing")
	for name: String in ["drw_winder", "drw_smith"]:
		var body := DrwBody.open("res://kit/draw/bodies/%s.gd" % name)
		var takes := {}
		for clip in HERO:
			takes[clip] = DrwTake.of(body, DrwMoves.move(clip))
		_own(name, body, takes)
		_blows(name, body, takes)
		_run(name, body, takes)
		_ways(name, body, takes)
	_apart(porter)


## No two names show the same: in the picture that tells the most, every pair differs by far more than a breath.
func _own(name: String, body: DrwBody, takes: Dictionary) -> void:
	var alike: Array[String] = []
	var telling := func(clip: String) -> Dictionary:
		var take: DrwTake = takes[clip]
		return take.stances[int(take.move.contact) if take.move.contact >= 0.0 else take.stances.size() / (3 if clip != "ko" else 2)]
	for i in HERO.size():
		for k in i:
			var a: Dictionary = telling.call(HERO[i])
			var b: Dictionary = telling.call(HERO[k])
			var most := 0.0
			for id: String in ["pelvis", "head", "hand_n", "hand_f", "foot_n", "foot_f", "tip"]:
				most = maxf(most, a[id].distance_to(b[id]))
			if most < body.tall() * 0.12:
				alike.append("%s = %s: %.0f px" % [HERO[i], HERO[k], most])
	check(alike.is_empty(), "%s: every clip has a picture of its own %s" % [name, alike])


func _blows(name: String, body: DrwBody, takes: Dictionary) -> void:
	var tall := body.tall()
	for clip in HERO.filter(func(c: String) -> bool: return c.begins_with("sword")):
		var take: DrwTake = takes[clip]
		var c := int(take.move.contact)
		var tip: Vector2 = take.stances[c].tip
		if clip not in ["sword_up", "sword_down"]:
			check(tip.x > tall * 0.8 and tip.y > tall * -1.4 and tip.y < 1.0, "%s %s: the contact reaches far ahead: %s" % [name, clip, tip.round()])
		check(range(maxi(c - 6, 0), c).any(func(i: int) -> bool: return take.stances[i].tip.x < take.stances[i].hand_n.x - tall * 0.3) or clip == "sword_down", "%s %s: before it the blade is far behind" % [name, clip])
	var up: DrwTake = takes.sword_up
	var from := int(up.move.contact)
	var last: int = from + int(up.move.phases.active) - 1
	var rise: Array = range(from - 1, last + 1).map(func(i: int) -> float: return up.stances[i].tip.y)
	check(range(1, rise.size()).all(func(i: int) -> bool: return rise[i] < rise[i - 1] + 1.0) and rise[0] - rise[-1] > tall, "%s: the launcher goes up in every step, %.0f px in all" % [name, rise[0] - rise[-1]])
	check(up.stances[last].tip.y < up.stances[last].head.y - tall * 0.5 and absf(up.stances[last].tip.x) < tall * 0.45, "%s: and ends straight above her head: %s" % [name, up.stances[last].tip.round()])
	var down: DrwTake = takes.sword_down
	var falls: Array = range(int(down.move.contact), int(down.move.contact) + int(down.move.phases.active) - 2).map(func(i: int) -> Dictionary: return down.stances[i])
	check(falls.all(func(s: Dictionary) -> bool: return s.tip.y > s.hand_n.y + body.bones.reach * 0.9 and absf(s.tip.x - s.hand_n.x) < tall * 0.12 and s.tip.y > maxf(s.foot_n.y, s.foot_f.y) + tall * 0.3), "%s: the drop points straight down, far below the feet, for as long as the fall lasts" % name)
	var lands: Dictionary = down.stances[int(down.move.contact) + int(down.move.phases.active) - 1]
	check(lands.tip.y < 1.0 and lands.head.y > falls[-1].head.y + tall * 0.15, "%s: and in its last step she is on the ground, deep, the point at the floor" % name)


## Many pictures, a moment in the air, and no jump from one to the next; from standing to running in small steps.
func _run(name: String, body: DrwBody, takes: Dictionary) -> void:
	var take: DrwTake = takes.run
	check(take.shown.size() >= 14, "%s: the run has %d pictures" % [name, take.shown.size()])
	var flies := take.stances.filter(func(s: Dictionary) -> bool: return body.points(s).foot_l.y < -1.0 and body.points(s).foot_r.y < -1.0).size()
	check(flies >= 4 and flies <= 14, "%s: in %d of %d steps both feet are off the ground" % [name, flies, take.stances.size()])
	var foot := func(i: int, side: String) -> float: return body.points(take.stances[posmod(i, take.stances.size())])[side].y
	check(foot.call(0, "foot_l") > -0.5 and foot.call(-1, "foot_l") < -0.5 and foot.call(11, "foot_r") > -0.5 and foot.call(10, "foot_r") < -0.5, "%s: the far foot lands at 0, the near one at half: there the rules tell of a step" % name)
	var chain: Array = [takes.idle.stances[0]] + takes.start.stances + range(1, 6).map(func(i: int) -> Dictionary: return take.stances[int(0.182 * 22) + i])
	chain += [take.stances[0]] + takes.skid.stances + [takes.idle.stances[0]]
	var turned := 0.0
	var far := 0.0
	for i in range(1, chain.size()):
		if i == takes.start.stances.size() + 6:
			continue                                             # here the chain is cut
		turned = maxf(turned, absf(angle_difference((chain[i].tip - chain[i].hand_n).angle(), (chain[i - 1].tip - chain[i - 1].hand_n).angle())))
		far = maxf(far, chain[i].head.distance_to(chain[i - 1].head))
	check(rad_to_deg(turned) < 62.0 and far < body.tall() / 6.0, "%s: stand, start, run, skid, stand: the blade never turns more than %.0f degrees in a step, the head goes %.0f px at most" % [name, rad_to_deg(turned), far])


## Short moves that travel: what stands on the floor stays there, however fast she already is.
func _ways(name: String, body: DrwBody, takes: Dictionary) -> void:
	for clip: String in ["start", "turn"]:
		var take: DrwTake = takes[clip]
		var slid := 0.0
		var stood := 0
		for i in range(1, take.stances.size()):
			for side: String in ["foot_n", "foot_f"]:
				if take.move.pose(i)[side].y > -0.0001 and take.move.pose(i - 1)[side].y > -0.0001:
					stood += 1
					var went: float = (take.move.gone(i) - take.move.gone(i - 1)) * body.leg_px()
					var point := "foot_r" if side == "foot_n" else "foot_l"
					slid = maxf(slid, absf(body.points(take.stances[i])[point].x + went - body.points(take.stances[i - 1])[point].x))
		check(stood >= 3 and slid < 0.5, "%s %s: a foot stays where it stands: %.2f px in %d steps" % [name, clip, slid, stood])


## The porter comes apart when it is hit, and is whole again at the end.
func _apart(body: DrwBody) -> void:
	var loose := func(clip: String) -> Array: return DrwTake.of(body, DrwMoves.move(clip, body.data.moves, body.data.poses)).stances.map(func(s: Dictionary) -> float: return s.loose)
	var hit: Array = loose.call("hit_mid")
	check(hit.slice(0, 5).max() > 0.45 and hit[-1] < 0.05, "a hit opens its gaps, and they close: %.2f, %.2f" % [hit.max(), hit[-1]])
	check(loose.call("launched").min() > 0.4 and loose.call("ko").max() > 0.9 and loose.call("knockdown")[-1] < 0.1, "thrown it hangs apart, beaten it flies apart, after a fall it stands up whole")

extends TestKit
## What a new game asks of this kit: moves for any foe that strikes, a blow of its own with its own picture, faults of a body in plain words,
## and a sheet that knows which body it was baked from. Measured on stances, almost nothing is painted.

const FOE: Array[String] = ["idle", "walk_f", "hook", "hit_mid", "launched", "knockdown", "dizzy", "ko"]


func run() -> void:
	var smith := DrwBody.open("res://kit/draw/bodies/drw_smith.gd")
	var foe := DrwBody.make(smith.data.merged({"moves": DrwFoeMoves.ALL, "poses": DrwFoeMoves.POSES}, true))
	check(foe.moves().has_all(FOE) and foe.moves().keys()[0] == "idle", "the foe library has every clip an ActFoe with a strike asks for, idle first")
	var takes := {}
	for clip in FOE:
		takes[clip] = DrwTake.of(foe, foe.move(clip))
	_blow(foe, takes.hook)
	_falls(foe, takes)
	_walks(foe, takes.walk_f)
	_own(smith)
	_problems(smith)
	_marked(smith)


## The warning is seen from far: weapon behind the head and still. The contact is one long line forward, and then it stays down.
func _blow(foe: DrwBody, take: DrwTake) -> void:
	var tall := foe.tall()
	var c := int(take.move.contact)
	var hold := take.stances.slice(15, 24)
	check(hold.all(func(s: Dictionary) -> bool: return s.tip.x < s.head.x - tall * 0.4 and s.tip.distance_to(hold[0].tip) < tall * 0.12), "the warning stands behind its head for 9 steps, still")
	check(take.stances[c].tip.x > tall * 0.8 and take.stances[c].tip.x - take.stances[c - 3].tip.x > tall * 0.6, "the blow comes at once and reaches %.0f px far" % take.stances[c].tip.x)
	var slid := 0.0
	for i in range(c, c + 12):
		slid = maxf(slid, foe.points(take.stances[i]).foot_l.distance_to(foe.points(take.stances[i - 1 if i > c else c]).foot_l))
	check(slid < 0.5, "the foot it steps on stays there")


func _falls(foe: DrwBody, takes: Dictionary) -> void:
	var up: Dictionary = takes.idle.stances[0]
	var down: Array[Dictionary] = takes.knockdown.stances
	check(down[7].head.y > up.head.y * 0.5 and absf(rad_to_deg((down[7].neck - down[7].pelvis).angle_to(Vector2.UP))) > 60.0, "after a fall it lies on its back")
	check(down[-1].head.distance_to(up.head) < foe.tall() * 0.08, "and at the end it stands again")
	check(takes.launched.stances.all(func(s: Dictionary) -> bool: return s.air) and takes.hit_mid.stances[2].head.x < up.head.x - foe.tall() * 0.1, "thrown it has no floor, hit its head goes back")


func _walks(foe: DrwBody, take: DrwTake) -> void:
	var travel := take.move.stride * foe.leg_px() / take.move.length
	var slid := 0.0
	var stood := 0
	for i in range(1, take.stances.size()):
		for foot: String in ["foot_l", "foot_r"]:
			var a: Vector2 = foe.points(take.stances[i - 1])[foot]
			var b: Vector2 = foe.points(take.stances[i])[foot]
			if a.y > -0.05 and b.y > -0.05:
				stood += 1
				slid = maxf(slid, absf(b.x - a.x + travel))
	check(stood > 30 and slid < 0.6, "a foot that stands goes with the floor: %.2f px off at most, in %d steps" % [slid, stood])


## A blow of one's own beside the library, and one of the library done another way.
func _own(smith: DrwBody) -> void:
	var stab := {"phases": {"startup": 5, "active": 3, "recovery": 9}, "keys": [[-1, "ready"], [5, "low"], [16, "ready"]]}
	var body := DrwBody.make(smith.data.merged({"own_moves": {"stab": stab}, "own_poses": {"low": {"from": "ready", "hand_n": [0.98, 0.2], "blade": 0}}}))
	check(body.moves().size() == smith.moves().size() + 1 and body.move("stab").length == 17 and body.move("stab").contact == 5.0, "own_moves come beside the library, own_poses beside its poses")
	check(DrwTake.of(body, body.move("stab")).stances[5].tip.x > body.bones.reach and body.problems().is_empty(), "and play like those")
	var other := DrwBody.make(smith.data.merged({"own_moves": {"jump": stab}, "own_poses": {"low": {"from": "ready"}}}))
	check(other.moves().size() == smith.moves().size() and other.move("jump").length == 17, "one with the name of a library move takes its place")


## The mistakes one makes when changing a body: each is said with the word to look for, not with an error from the painter.
func _problems(smith: DrwBody) -> void:
	for name: String in ["drw_winder", "drw_smith", "drw_porter"]:
		check(DrwBody.open("res://kit/draw/bodies/%s.gd" % name).problems().is_empty(), "%s has none %s" % [name, DrwBody.open("res://kit/draw/bodies/%s.gd" % name).problems()])
	var said := func(change: Callable) -> String:
		var data: Dictionary = smith.data.duplicate(true)
		change.call(data)
		return " | ".join(DrwBody.make(data).problems())
	check("'mud'" in said.call(func(d: Dictionary) -> void: d.groups.head.parts[0].ramp = "mud"), "a ramp that is not there")
	check("3 to 5" in said.call(func(d: Dictionary) -> void: d.ramps[d.ramps.keys()[0]] = ["#000000"]), "a ramp of one colour")
	check("#12" in said.call(func(d: Dictionary) -> void: d.ramps[d.ramps.keys()[0]][1] = "#12"), "a colour that is none")
	check("'wings'" in said.call(func(d: Dictionary) -> void: d.order = d.order + ["wings"]), "a group in the order that is not written")
	check("order" in said.call(func(d: Dictionary) -> void: d.order = d.order.filter(func(n: String) -> bool: return n != "head")), "a group that is never painted")
	check("'tail'" in said.call(func(d: Dictionary) -> void: d.groups.head.on = "tail"), "a bone or cloth that is not there")
	check("'thigs'" in said.call(func(d: Dictionary) -> void: d.bones = {"thigs": 3.0}), "a bone written wrong")
	check("'flag_n'" in said.call(func(d: Dictionary) -> void: d.cloth = {"flag_n": {"on": "trunk", "at": [0, 0], "long": 9.0, "pieces": 3}}), "a cloth whose name ends like a side")


func _marked(smith: DrwBody) -> void:
	var made := DrwBake.bake(smith, {"clips": ["crouch"]})
	check(made.json.body == smith.mark() and smith.mark() == DrwBody.open("res://kit/draw/bodies/drw_smith.gd").mark(), "the sheet says which body it shows")
	var other: Dictionary = smith.data.duplicate(true)
	other.ramps[other.ramps.keys()[0]][0] = "#010203"
	check(DrwBody.make(other).mark() != smith.mark(), "and another colour is another body")
	SprBake.save(made, "user://draw_own")
	check(SprSheet.open("user://draw_own").made_from == smith.mark(), "SprSheet knows it too")

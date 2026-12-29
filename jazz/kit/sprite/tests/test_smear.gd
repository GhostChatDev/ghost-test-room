extends TestKit
## The streak of a blade: it follows the way that the sheet knows, ends beside the blade, and lives only from the contact on.


func run() -> void:
	# a blade of 30 px that goes from straight up over the contact straight ahead to straight down, round a hand at 5, -20
	var art := SprSheet.new()
	art.height_px = 40
	art.clips = {"cut": {"active": [[0, 0, 1, 1, 0, 0], [1, 0, 1, 1, 0, 0]], "startup": [[0, 0, 1, 1, 0, 0]]}, "turn": {"active": [[0, 0, 1, 1, 0, 0]]}, "stab": {"active": [[0, 0, 1, 1, 0, 0]]}}
	art.times = {"cut": {"active": [0.0, 0.5]}}
	art.ways = {"cut": [[-0.5, 5, -50, 5, -20], [0.0, 35, -20, 5, -20], [0.5, 5, 10, 5, -20]], "turn": range(11).map(func(i: int) -> Array: return [-0.5 + i * 0.05, 5 - 30 * cos(PI * i / 10.0), -20.0, 5.0, -20.0]), "stab": [[-0.5, 12, -20, 0, -20], [0.0, 40, -20, 28, -20]]}
	check(art.blade("cut", -0.25)[0].distance_to(Vector2(5, -20) + Vector2.from_angle(-PI / 4) * 30.0) < 0.1, "between two moments the blade turns round the hand: %s" % art.blade("cut", -0.25))
	check(art.blade("cut", -9.0)[0].distance_to(Vector2(5, -50)) < 0.1 and art.blade("cut", 9.0)[0].distance_to(Vector2(5, 10)) < 0.1 and art.blade("none", 0.0)[0] == Vector2.ZERO, "and stays at the ends of its way")
	check(art.place("cut", "active", 0.0) == 0.0 and art.place("cut", "active", 1.0) == 0.5, "the place of the picture that is shown")

	var first := SprSmear.shape(art, "cut", 0, 4)
	check(SprSmear.shape(art, "cut", -1, 4).is_empty() and SprSmear.shape(art, "cut", SprSmear.steps(4), 4).is_empty() and SprSmear.shape(art, "none", 0, 4).is_empty(), "nothing before the blow, nothing for ever, nothing without a way")
	check(first.size() == SprSmear.PARTS + 1, "it is there in the first step that hits")
	var end := Geometry2D.get_closest_point_to_segment(Vector2(35, -20), first[-1][0], first[-1][1]).distance_to(Vector2(35, -20))
	check(end > 1.0 and end < 4.0, "it ends %.1f px beside the blade of the contact: both are seen" % end)
	var hand := Vector2(5, -20)
	var out := true
	for i in first.size() - 1:
		out = out and absf(first[i][0].distance_to(hand) - 30.0 * SprSmear.STYLE.long) < 0.5 and first[i][1].distance_to(hand) < 30.1 and first[i][0].x < first[i + 1][0].x and first[i][0].y < first[i + 1][0].y
	check(out, "its edge is the way of the tip, forwards")
	check(first[0][0].distance_to(first[0][1]) < first[-1][0].distance_to(first[-1][1]) * 0.3, "it is narrow where it began")
	var later := SprSmear.shape(art, "cut", 3, 4)
	check(later[-1][0].y > 5.0 and later[0][0].y > first[0][0].y, "it follows the blade: %s" % later[-1])
	var wide: Array = range(9).map(func(i: int) -> float: var s := SprSmear.shape(art, "cut", i, 4); return s[-1][0].distance_to(s[-1][1]))
	check(range(8).all(func(i: int) -> bool: return wide[i + 1] < wide[i]), "and grows thinner until it is gone: %s" % [wide])

	# A turn of the blade that begins behind the body and one line seen from its edge: no field, but still something to see.
	for clip: String in ["turn", "stab"]:
		var lens := SprSmear.shape(art, clip, 0, 4, {"long": 1.0, "stab": clip == "stab"})
		var thick := 0.0
		for p in lens:
			thick = maxf(thick, p[0].distance_to(p[1]))
		check(lens.size() == SprSmear.PARTS + 1 and thick > 40 * SprSmear.STYLE.thin * 0.9 and thick < 40 * SprSmear.STYLE.thin * 1.1, "%s: a lens %.1f px thick" % [clip, thick])
		check(lens[-1][0].distance_to(art.blade(clip, 0.0)[0]) < 5.0 and lens.all(func(p: PackedVector2Array) -> bool: return p[0].y <= -20.0 and p[1].y <= -20.0), "%s: it ends at the tip and leaves the blade free: %s" % [clip, lens[-1]])
	_fast()
	_baked()


## A turn that happens between two moments of the way is as round as a slow one.
func _fast() -> void:
	var art := SprSheet.new()
	art.height_px = 40
	art.clips = {"cut": {"active": [[0, 0, 1, 1, 0, 0]]}}
	art.ways = {"cut": [[-0.5, -25, -20, 5, -20], [-0.05, -25, -21, 5, -20], [0.0, 35, -21, 5, -20]]}
	var band := SprSmear.shape(art, "cut", 0, 4, {"from": 0.0})
	var widest := 0.0
	for i in band.size() - 1:
		widest = maxf(widest, absf((band[i][0] - Vector2(5, -20)).angle_to(band[i + 1][0] - Vector2(5, -20))))
	check(widest < PI / SprSmear.PARTS * 1.3, "half a turn in a moment: no corner is sharper than %.0f degrees" % rad_to_deg(widest))


## SprBake.ways asks the body itself, without a screen.
func _baked() -> void:
	var body := Sworder.new()
	var job := {"height_px": 36, "body_m": 1.8, "clips": {"idle": {"loop": 1}, "slash": {"startup": [0.38, 0.8], "active": [0.0, 0.5]}, "wave": {"startup": 1, "active": 1}}, "views": {"": [0, 0], "back": [180, 0]}}
	var ways := SprBake.ways(body, body.snap, job)
	check(ways.keys() == ["slash", "slash_back"], "only blows with something in the hand have a way, in every view: %s" % [ways.keys()])
	var way: Array = ways.slash
	check(way[0][0] == -0.62 and way[-1][0] == 0.5 and way.any(func(w: Array) -> bool: return w[0] == 0.0), "from the first picture of the wind-up over the contact to the last that hits")
	var art := SprSheet.new()
	art.ways = ways
	check(art.blade("slash", 0.0)[0].distance_to(Vector2(20, -20)) < 0.3 and art.blade("slash", 0.0)[1].distance_to(Vector2(0, -20)) < 0.3, "in px from the feet: 1 m is 20 px, up is less: %s" % art.blade("slash", 0.0))
	check(art.blade("slash_back", 0.0)[0].x < -19.0, "seen from the other side it goes the other way")
	var puppet := SprPuppet.build(SprPuppet.ALL.runner)
	check(SprBake.ways(puppet, puppet.snap, {"height_px": 36, "body_m": 1.8, "clips": {"slash": {"startup": 1, "active": 1}}}).is_empty(), "a body that cannot tell where its tip is has none")
	puppet.free()
	body.free()


## A hand at 1 m with a staff of 1 m: over the head at the start, ahead at the contact.
class Sworder extends Node3D:
	var turn: float = 0.0
	var long: float = 1.0

	func snap(clip: String, phase: String, t: float) -> void:
		turn = (1.0 - t if phase == "startup" else -t) * PI * 0.5
		long = 0.0 if clip == "wave" else 1.0

	func joint(id: String) -> Vector3:
		return Vector3(0, 1, 0) + (Vector3(0, sin(turn), -cos(turn)) * long if id == "tip" else Vector3.ZERO)

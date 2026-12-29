extends TestKit
## Hair on one line: it stays on the neck and out of the ground, keeps its length, flies at the height of its root in the run, never folds into a
## lump, goes over to the other side in a turn, whips, and settles last, free of the body. The wind moves it.

const RUN: float = 3.7                 # px a step of a hero 60 px tall
const GROUND: float = 222.0

var root_: Vector2


func run() -> void:
	FxWind.still()
	for kind: String in FxRope.KINDS:
		for side: int in [1, -1]:
			_hangs(kind, side)
	_wind()
	await _worn()


func _hangs(kind: String, side: int) -> void:
	var word := "%s %s" % [kind, "right" if side == 1 else "left"]
	var r := FxRope.make({"kind": kind}, 1.0)
	root_ = Vector2(500, 150)
	r.step(root_, side, GROUND)
	var long := r.link() * int(r.data.links)
	var seen := {"off": 0.0, "deep": -INF, "longest": 0.0, "bend": 0.0, "least": INF, "jump": 0.0}
	var go := func(by: Vector2, looks: int) -> void:
		var end := r.p[-1] - root_
		root_ += by
		r.step(root_, looks, GROUND)
		_look(r, seen)
		seen.jump = maxf(seen.jump, end.distance_to(r.p[-1] - root_))
	var high := 0.0
	var back := INF
	for i in 60:                       # he runs
		go.call(Vector2(RUN * side, sin(i * 0.6)), side)
		if i >= 30:
			high = maxf(high, absf(r.p[-1].y - root_.y))
			back = minf(back, (root_.x - r.p[-1].x) * side)
	check(back > long * 0.75, "%s: at full run it flies %.0f px behind him" % [word, back])
	check(high < long * 0.4, "%s: ... at the height of its root, not down on the blade: %.0f of %.0f px" % [word, high, long])
	var goes := 0.0
	for i in 16:                       # he stands, for a moment
		var end := r.p[-1]
		go.call(Vector2.ZERO, side)
		goes += end.distance_to(r.p[-1])
	check(goes > long * 0.4, "%s: he stands, it still goes on for %.0f px" % [word, goes])
	seen.jump = 0.0
	for i in 40:                       # he turns and runs back
		go.call(Vector2(-RUN * side, 0), -side)
	check((r.p[-1].x - root_.x) * side > long * 0.75 and seen.jump < long * 0.5, "%s: in a turn it goes over to the other side, never at once (%.0f px a step)" % [word, seen.jump])
	for i in 30:                       # he falls, and lands at once
		go.call(Vector2(0, 6 if i < 7 else 0), -side)
	r.kick(Vector2(-12 * side, -30))
	for i in 240:
		go.call(Vector2.ZERO, -side)
	check(seen.off == 0.0 and seen.deep <= GROUND and seen.longest < 1.02, "%s: never off the neck, in the ground or longer (%.2f)" % [word, seen.longest])
	check(seen.bend < FxRope.BEND + 0.05 and seen.least > long * 0.4, "%s: never a lump: bent %.2f at most, never shorter than %.0f of %.0f px" % [word, seen.bend, seen.least, long])
	check(r.p[-1].distance_to(r._old[-1]) < 0.7 and r.p[-1].y > root_.y + long * 0.4 and (r.p[-1].x - root_.x) * side > long * 0.2, "%s: it comes to rest, hanging, free of his back: %s" % [word, r.p[-1] - root_])
	r.step(root_ + Vector2(900, 0), side, GROUND)
	check(r.p[-1].distance_to(root_ + Vector2(900, 0)) <= long + 1.0, "%s: after a door it hangs there at once" % word)
	r.free()


## Bend: radians between two links that are clear of the ground.
func _look(r: FxRope, seen: Dictionary) -> void:
	seen.off = maxf(seen.off, r.p[0].distance_to(root_))
	seen.least = minf(seen.least, r.p[-1].distance_to(root_))
	for k in range(1, r.p.size()):
		seen.deep = maxf(seen.deep, r.p[k].y)
		seen.longest = maxf(seen.longest, r.p[k].distance_to(r.p[k - 1]) / r.link())
		if k > 1 and r.p[k].y < GROUND - 8.0:
			seen.bend = maxf(seen.bend, absf((r.p[k] - r.p[k - 1]).angle_to(r.p[k - 1] - r.p[k - 2])))


func _wind() -> void:
	check(absf(FxWind.at(100.0)) <= FxWind.breath + 0.001, "without wind nearly nothing")
	var usual := _reach()
	FxWind.base = 2.5
	check(_reach() > usual + 6.0, "in the wind it hangs to the side: %.0f px instead of %.0f" % [_reach(), usual])
	FxWind.still()
	FxWind.blow(100.0, 3.0)
	check(FxWind.at(120.0) > 1.0 and FxWind.at(80.0) < -1.0 and absf(FxWind.at(400.0)) < 0.2, "a gust pushes to both sides, and only near by")
	for i in 40:
		FxWind.blow(0, 1)
	check(FxWind._blows.size() == FxWind.MOST, "and never piles up")
	FxWind.still()


func _reach() -> float:
	var r := FxRope.make({"kind": "scarf"})
	for i in 200:
		r.step(Vector2(100, 100), 1)
	var out := r.p[-1].x - 100.0
	r.free()
	return out


## On the hero: from the style alone, on the point his sheet names, moving in the freeze, gone when it is off.
func _worn() -> void:
	var stage := FxStage.new()
	stage.style = FxStyle.from({"loose": [{"kind": "tail"}, {"kind": "scarf", "place": "front"}, {"kind": "tail", "at": "head", "off": [-5, 1]}]})
	stage.look_for("great")
	stage.hero = FxDummy.make()
	stage.hero.more = {"tail": [-8, -52]}
	root.add_child(stage)
	await frames(20)
	var tail: FxRope = stage.feel.loose[0]
	var tall := stage.feel.tall
	check(tail.show_behind_parent and not stage.feel.loose[1].show_behind_parent, "one behind him, one before him")
	check(tail.p[0] == stage.feel.at.tail and tail.p[0] == stage.hero.position + Vector2(-8, -52), "a tail hangs where the sheet says")
	check(stage.feel.loose[1].p[0] == stage.feel.at.neck + Vector2(-2, 0) * tall, "a scarf on the neck, because this sheet says nothing of a scarf")
	check(stage.feel.loose[2].p[0].is_equal_approx(stage.feel.at.head + Vector2(-5, 1) * tall), "or where the style says")
	stage.hero.look_play("great")
	var in_freeze := 0
	var highest := INF
	var before := tail.p[-1]
	for i in 60:
		await physics_frame
		await process_frame
		if not ActStep.running() and tail.p[-1] != before:
			in_freeze += 1
		before = tail.p[-1]
		highest = minf(highest, tail.p[-1].y - stage.feel.at.tail.y)
	check(in_freeze in [1, 2, 3], "it moves a little while the time stands: %d steps" % in_freeze)
	check(highest < -12.0, "after the blow it whips up over the head: %.0f px" % -highest)
	check(tail.p[0] == stage.feel.at.tail, "it hangs on the tail point of this very step")
	FxFeel.off("cloth")
	await frames(2)
	check(not tail.visible, "not there when it is off")
	FxFeel.on("cloth")
	stage.free()

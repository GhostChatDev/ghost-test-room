extends TestKit
## Coat tails and a cape: a coat is two pointed tails with a lining at their under edge, the near one over the legs, the far one behind them. They
## hang behind him, fly in the run, never fold into a ball, and settle.

const RUN: float = 3.7
const GROUND: float = 185.0


func run() -> void:
	FxWind.still()
	var tails := FxCloth.parts({"kind": "coat", "lining": ["000000", "ff0000", "00ff00", "ffffff"]})
	check(tails.size() == 2 and tails[0].kind == "coat_n" and tails[1].kind == "coat_f" and tails[1].lining == tails[0].lining, "a coat is two tails, both in the colours of the style")
	for kind: String in FxCloth.KINDS:
		for side: int in [1, -1]:
			_hangs(kind, side)
	await _worn()
	await _between()


func _hangs(kind: String, side: int) -> void:
	var c := FxCloth.make({"kind": kind}, 1.0)
	var word := "%s %s" % [kind, "right" if side == 1 else "left"]
	var root_ := Vector2(500, 150)
	var r := c.ropes[0]
	var long: float = c.data.long
	check(r.half(1.0) <= 0.5 and r.half(0.5) >= 3.0, "%s: it tapers to a point" % word)
	var least := INF
	var deep := -INF
	var ahead := -INF                  # its front edge before the hip, clear of the kick
	for i in 260:
		if i < 40:
			root_.x += RUN * side
		elif i >= 60 and i < 66:
			root_.y += 6.0
		if i == 100:
			c.kick(Vector2(8 * side, -20))
		c.step(root_, side, GROUND + 30.0)
		for b in c.ropes:
			least = minf(least, b.p[-1].distance_to(b.p[0]) / (b.link() * int(b.data.links)))
			for k in b.p.size():
				deep = maxf(deep, b.p[k].y)
				if i > 200:
					ahead = maxf(ahead, (b.p[k].x - root_.x) * side + b.half(float(k) / (b.p.size() - 1)))
		if i == 39:
			var end := r.p[-1] - root_
			check(-end.x * side > long * 0.75 and absf(end.y) < long * 0.45, "%s: in the run it flies %.0f px behind him, %.0f lower" % [word, -end.x * side, end.y])
			check(c.under(r).y > 2.0, "%s: and the lining is seen below it" % word)
	check(deep < GROUND + 30.0, "%s: never in the ground" % word)
	check(least > 0.6, "%s: never a ball: %.2f of its length at least" % [word, least])
	check(ahead < 7.0, "%s: at rest it leaves the legs free: %.0f px before the hip" % [word, ahead])
	check((r.p[-1].x - root_.x) * side < -long * 0.2 and c.under(r).x * side < -1.5, "%s: it hangs to the back, the lining behind it" % word)
	var end := r.p[-1]
	for i in 30:
		c.step(root_, side, GROUND + 30.0)
	check(end.distance_to(r.p[-1]) < 3.0, "%s: and then it hangs still" % word)
	c.free()


func _worn() -> void:
	var stage := FxStage.new()
	stage.style = FxStyle.from({"loose": [{"kind": "coat", "lining": ["000000", "ff0000", "00ff00", "ffffff"]}, {"kind": "cape", "place": "front"}]})
	stage.hero = FxDummy.make()
	stage.hero.more = {"coat_n": [-3, -31]}
	root.add_child(stage)
	await frames(20)
	var near: FxCloth = stage.feel.loose[0]
	var far: FxCloth = stage.feel.loose[1]
	check(near.lining[1] == Color.RED and far.lining[1] == Color.BLACK, "a style names a coat like a tail, in its own colours; the far tail is darker")
	check(near.ropes[0].p[0] == stage.feel.at.coat_n, "the near tail hangs where the sheet says")
	check(far.ropes[0].p[0].distance_to(stage.feel.at.hip) < 6.0 * stage.feel.tall, "the far one on the hip, because the sheet does not say")
	check(near.show_behind_parent and far.show_behind_parent, "a hero without a picture of his front arm: both behind him, so that nothing covers hand and blade")
	check(stage.feel.loose[2].get_index() > stage.feel.trail.get_index() and not stage.feel.loose[2].show_behind_parent, "a cape in front is drawn after the body")
	stage.free()


func _between() -> void:
	var stage := FxStage.new()
	stage.style = FxStyle.from({"loose": [{"kind": "tail"}, {"kind": "coat"}]})
	stage.hero = FxDummy.make(Vector2.ZERO, FxSprites.new())
	root.add_child(stage)
	await frames(5)
	var hero: FxSprites = stage.hero
	var near: Node2D = stage.feel.loose[1]
	check(near.get_parent() == hero and near.get_index() == hero.pictures[1].get_index() - 1 and near.get_index() > hero.pictures[0].get_index() and not near.show_behind_parent, "the near tail lies over the legs and under the front arm, however late the hero makes his pictures")
	check(stage.feel.loose[2].show_behind_parent and stage.feel.loose[0].show_behind_parent, "the far tail and the hair lie behind him")
	stage.free()

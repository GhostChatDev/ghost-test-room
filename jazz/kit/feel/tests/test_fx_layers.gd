extends TestKit
## Every layer has a name and a switch: the same minute is played with everything on, then with one layer off at a time. What is off is gone, and
## nothing else goes with it. Then once more with less motion. And all of it together is quick.

const MOVES: Array[String] = ["great", "run", "dash", "jump"]
const MOST_MS: float = 1.5             # a step of the kit, for a hero and three foes in the worst moment
const ALONE: Array[String] = ["squash", "ghost", "camera", "light"]            # gone with less motion

var stage: FxStage
var wet: FxWet
var usual: Dictionary = {}


func run() -> void:
	usual = await _played()
	for layer in FxFeel.LAYERS:
		check(usual[layer] > 0.0, "%s is there: %.0f" % [layer, usual[layer]])
	for layer in FxFeel.LAYERS:
		FxFeel.off(layer)
		var now := await _played()
		FxFeel.on(layer)
		var lost: Array = FxFeel.LAYERS.filter(func(other: String) -> bool: return now[other] == 0.0)
		check(lost == [layer], "%s off: %s is gone, and nothing else" % [layer, ", ".join(lost)])
	ActJuice.calm = true
	var calm := await _played()
	ActJuice.calm = false
	for layer in FxFeel.LAYERS:
		check((calm[layer] == 0.0) == (layer in ALONE), "less motion: %s %s" % [layer, "is gone" if layer in ALONE else "stays"])
	check(calm.spark < usual.spark and calm.dust < usual.dust, "less motion: fewer sparks and less dust")
	await _plain()
	await _filmed()
	await _speed()


## The motion viewer asks an actor for the picture that it shall film: the stand-in of these tests gives one, or is one itself.
func _filmed() -> void:
	stage = FxStage.new()
	root.add_child(stage)
	await frames(3)
	var picture: Variant = stage.hero.call("look_body") if stage.hero.has_method("look_body") else stage.hero
	check(picture is CanvasItem and (picture as CanvasItem).is_visible_in_tree(), "the stage can be filmed, as its first lines say")
	stage.free()


## A hero as the action kit gives him, without look_points() and without a body of his own: guesses do, and what can not be known is not drawn.
func _plain() -> void:
	var map := ActMap.make(FxStage.room())
	root.add_child(map)
	var hero := ActHero.new()
	var foe := ActFoe.make("walker", {"hp": 20, "speed": 0.0, "material": "wood"})
	hero.control = func() -> int: return ActInput.ATTACK if hero.steps == 20 else (ActInput.RIGHT | ActInput.JUMP if hero.steps > 50 and hero.steps < 54 else 0)
	FxEvents.give(hero)
	var feel := FxFeel.wear(hero, FxStyle.from({"loose": [{"kind": "scarf"}, {"kind": "cape"}]}))
	for a: ActBody in [hero, foe]:
		root.add_child(a)
	hero.place(map.spawn("P"))
	foe.place(map.spawn("P") + Vector2(20, 0))
	var seen: Dictionary = {"star": 0, "dust": 0, "wood": 0, "trail": 0}
	for i in 100:
		await physics_frame
		seen.star += feel.contact.stars.size()
		seen.dust += feel.dust.balls.size()
		seen.trail += feel.trail.tips.size()
		seen.wood += feel.contact.pieces.filter(func(p: Dictionary) -> bool: return p.ramp == feel.style.debris.wood).size()
	check(seen.star > 0 and seen.dust > 0 and seen.wood > 0, "a plain hero: contact, dust, and a foe of wood breaks like wood: %s" % seen)
	check(seen.trail == 0 and FxFeel.of(hero) == feel, "no blade is known, so no light of a blade")
	for n: Node in [hero, foe, map]:
		n.free()


## How much of each layer there was in one round of the moves.
func _played() -> Dictionary:
	var out: Dictionary = {}
	for layer in FxFeel.LAYERS:
		out[layer] = 0.0
	stage = FxStage.new()
	stage.style = FxStyle.from({"loose": [{"kind": "tail"}, {"kind": "coat"}]})
	stage.look_for("great")
	stage.many = 2
	root.add_child(stage)
	wet = FxWet.make(Rect2(0, 224, 900, 16))
	stage.view.world.add_child(wet)
	await frames(5)
	FxCamera.rumbled = []
	for move in MOVES:
		stage.hero.look_play(move)
		for i in 50:
			await physics_frame
			await process_frame
			_count(out)
	for f in stage.foes:
		f.hp = 0
		f.emit_signal("moved", "die", {"at": f.middle(), "push": Vector2(1, -0.3)})
	for i in 30:
		await physics_frame
		out.slow += int(not ActStep.running())
	out.rumble = FxCamera.rumbled.size()
	stage.free()
	ActStep.reset()
	return out


func _count(out: Dictionary) -> void:
	var f := stage.feel
	out.trail += f.trail.hands.size()
	out.star += f.contact.stars.size()
	out.spark += f.contact.sparks.size()
	out.debris += f.contact.pieces.size()
	out.white += f.white.now.size()
	out.ghost += f.ghosts.list.size()
	out.cloth += int(f.loose[0].visible)
	out.dust += f.dust.balls.size()
	out.squash += absi(f.squash.rows)
	out.camera += int(f.camera._t >= 0)
	out.light += int(f.light.t < FxPulse.SEEN.size())
	out.wet += int(wet.visible)


## The worst moment: great blow into three foes, with tail and coat. Of every step of it the calmest of five rounds counts, told as if the machine
## had nothing else to do; then nine of ten steps must be quick.
func _speed() -> void:
	stage = FxStage.new()
	stage.style = FxStyle.from({"loose": [{"kind": "tail"}, {"kind": "coat"}]})
	stage.look_for("great")
	stage.many = 3
	root.add_child(stage)
	await frames(5)
	var each: Array[float] = []
	each.resize(50)
	each.fill(INF)
	for turn in 5:
		stage.hero.look_play("great")
		for i in each.size():
			await physics_frame
			var busy := slower()
			var t := Time.get_ticks_usec()
			stage.feel._physics_process(0.0)
			stage.feel.camera._physics_process(0.0)
			for n: Node2D in stage.feel.loose + [stage.feel.dust, stage.feel.trail, stage.feel.contact]:
				n._draw()              # what is left out here, after-images and light, is a handful of pictures; for the light see test_fx_moments
			each[i] = minf(each[i], (Time.get_ticks_usec() - t) / 1000.0 / busy)
	each.sort()
	var most := each[each.size() * 9 / 10]
	check(stage.foes.all(func(f: ActFoe) -> bool: return f.hp < 40), "all three foes were hit")
	check(most < MOST_MS, "nine of ten steps take less than %.2f ms (allowed %.1f)" % [most, MOST_MS])
	stage.free()

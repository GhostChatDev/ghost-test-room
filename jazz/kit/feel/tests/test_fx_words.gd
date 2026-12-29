extends TestKit
## One word for each ground and each material, the same for what is seen here and heard in the sound kit; and water flies as water.

const GROUNDS: Array[String] = ["stone", "wood", "metal", "wet", "earth", "grass", "sand", "snow", "water"]
const MATERIALS: Array[String] = ["stone", "wood", "metal", "cloth", "glass", "magic"]
const SOUND: String = "res://kit/sound/snd_layers.gd"

var stage: FxStage


class Made:
	extends ActFoe
	var material_name: String = ""


func run() -> void:
	FxWind.still()
	_lists()
	_same_as_sound()
	_clods()
	_drops()
	await _wet_feet()
	await _foes()
	FxWind.still()


func _lists() -> void:
	var s := FxStyle.new()
	check(Array(s.dust.keys()).all(func(k: String) -> bool: return k in GROUNDS) and s.dust.size() == GROUNDS.size(), "a colour for each ground and no other word: %s" % [s.dust.keys()])
	check(Array(s.debris.keys()).all(func(k: String) -> bool: return k in MATERIALS) and s.debris.size() == MATERIALS.size(), "and for each material: %s" % [s.debris.keys()])
	for table: Dictionary in [s.dust, s.debris]:
		var seen := {}
		for k: String in table:
			seen[str(table[k])] = k
			var ramp: PackedColorArray = table[k]
			for i in range(1, ramp.size()):
				check(ramp[i].get_luminance() > ramp[i - 1].get_luminance(), "%s: from dark to light" % k)
		check(seen.size() == table.size(), "each looks different")
	for k: String in FxStyle.SAME:
		check(s.dust.has(FxStyle.SAME[k]) or s.debris.has(FxStyle.SAME[k]), "'%s' means a word that is there: %s" % [k, FxStyle.SAME[k]])
	check(FxStyle.of(s.debris, "iron") == s.debris.metal and FxStyle.of(s.dust, "mud") == s.dust.earth, "iron is metal, mud is earth")
	var own := FxStyle.from({"debris": {"iron": ["000000", "111111", "222222", "333333"]}})
	check(FxStyle.of(own.debris, "iron")[3] == Color("333333"), "a style may give such a word colours of its own")


## Only where both kits are in the game.
func _same_as_sound() -> void:
	var there: Dictionary = (load(SOUND) as Script).get_script_constant_map() if ResourceLoader.exists(SOUND) else {}
	if not there.has("GROUNDS"):
		return
	check(there.GROUNDS == GROUNDS and there.MATERIALS == MATERIALS, "the sound kit has the same words")
	check(there.SAME == FxStyle.SAME, "and the same other words for them")


func _clods() -> void:
	var s := FxStyle.new()
	for g in GROUNDS:
		var c := s.clods(g)
		check(c.is_empty() if g == "water" else c.size() == 4, "%s breaks into %d colours" % [g, c.size()])
	check(s.clods("metal") == s.debris.metal and s.clods("wet") == s.debris.stone and s.clods("snow")[2] == s.dust.snow[1], "a floor of metal as metal, a wet one as stone, snow as snow")


## They fly up and fall back to the ground, never through it, and the ground answers.
func _drops() -> void:
	var ramp: PackedColorArray = FxStyle.new().dust.wet
	var high: Array = []
	for w in [1, 2, 3, 4]:
		var d := FxDust.new()
		d.splash = true
		d.land(Vector2(100, 100), w, ramp)
		check(d.balls.is_empty() and d.drops.size() >= 6 and not d.rings.is_empty(), "weight %d: %d drops and a ring, no dust" % [w, d.drops.size()])
		var top := 100.0
		var low := 0.0
		for i in 60:
			d.step()
			for p in d.drops:
				top = minf(top, p.at.y)
				low = maxf(low, p.at.y)
		high.append(100.0 - top)
		check(low <= 100.0 and d.drops.is_empty() and d.rings.is_empty(), "weight %d: back on the ground and gone" % w)
		for i in 200:
			d.start(Vector2.ZERO, 1, ramp)
		check(d.drops.size() <= FxDust.MOST and d.rings.size() <= 12, "never more than %d" % FxDust.MOST)
		d.free()
	check(high[0] < high[3] and high[3] > 5.0 and high[3] < 40.0, "the heavier, the higher: %s px" % [high])


func _open(move: String, ground: String) -> void:
	stage = FxStage.new()
	stage.look_for(move)
	root.add_child(stage)
	FxEvents.ground = ground
	if "stands_on" in stage.hero:          # the action kit tells it by itself
		stage.hero.set("stands_on", ground)
	await frames(10)


## With the buttons, on a wet floor: water at every happening of the feet, and never dust.
func _wet_feet() -> void:
	for move: String in ["run", "stop", "turn", "jump", "dash"]:
		await _open(move, "wet")
		stage.hero.look_play(move)
		var most := 0
		var dust := 0
		var late := 0
		for i in 56:
			await physics_frame
			most = maxi(most, stage.feel.dust.drops.size())
			late += int(i > 26 and not stage.feel.dust.drops.is_empty())
			dust += stage.feel.dust.balls.size()
		check(most >= 4 and dust == 0, "%s on wet ground: up to %d drops, %d balls of dust" % [move, most, dust])
		check(late > 0 or move == "dash", "%s: also at its end" % move)
		stage.free()
	await _open("jump", "water")
	stage.feel.heard("land", {"speed": 9.0, "weight": 4, "ground": "water"})
	check(stage.feel.contact.pieces.is_empty() and stage.feel.dust.drops.size() > 20, "a great landing in water: no stones, much water")
	stage.free()
	FxEvents.ground = "stone"


## What a foe is made of: its own word, or the one in its data, or that of the style; the pieces have its colours.
func _foes() -> void:
	await _open("slash_1", "stone")
	var f := stage.feel
	f.style.material = "wood"
	var foe := Made.new()
	for ask: Array in [["glass", {}, "glass"], ["steel", {}, "metal"]]:
		foe.material_name = ask[0]
		check(_colours(f, foe) == f.style.debris[ask[2]], "material_name %s: pieces of %s" % [ask[0], ask[2]])
	foe.free()
	var plain := stage.foes[0]
	check(_colours(f, plain) == f.style.debris.wood, "a foe without a word is what the style says")
	plain.data = plain.data.merged({"material": "cloth"})
	check(_colours(f, plain) == f.style.debris.cloth, "a word in its data counts")
	stage.free()


func _colours(f: FxFeel, foe: ActBody) -> PackedColorArray:
	f.contact.pieces = []
	f.heard("hit", {"weight": 3, "push": Vector2.RIGHT, "at": Vector2(300, 100), "other": foe, "result": "hit"})
	return f.contact.pieces[0].ramp if not f.contact.pieces.is_empty() else PackedColorArray()

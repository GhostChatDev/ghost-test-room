extends TestKit
## The sound of the feel: one line wires an actor, weights and materials differ, nothing sounds twice the same, the blade is heard
## two steps before it touches, and in a crowd of blows the strongest wins. Loudness and pitch are measured with SndEar.

const HERO: Array = [["step", {"foot": 0, "speed": 2.0}], ["start", {}], ["turn", {"speed": 2.0}], ["skid", {"speed": 2.0}], ["jump", {"kind": "ground"}], ["jump", {"kind": "wall"}],
	["jump", {"kind": "air"}], ["apex", {}], ["land", {"speed": 4.0, "weight": 1}], ["land", {"speed": 9.0, "weight": 4}], ["dash", {"kind": "dash"}], ["dash_end", {}],
	["wind", {"move": "a", "weight": 1}], ["swing", {"move": "a", "weight": 1}], ["hit", {"move": "a", "weight": 1, "at": Vector2(5, 5), "result": "hit", "combo": 1}],
	["hurt", {"damage": 2}], ["die", {}]]
const FOE: Array = [["warn", {"type": "slam"}], ["swing", {}], ["bounce", {"speed": 3.0}], ["land", {}], ["die", {"at": Vector2.ZERO}]]


class Doll extends Node2D:
	signal moved(what: String, how: Dictionary)
	var attack: Resource
	var data: Dictionary = {}                  # as ActFoe has it


class Carved extends Doll:
	var material_name: String = "wood"


class Plan extends Resource:
	var startup: int = 5


func run() -> void:
	SndLayers._get_me()._rng.seed = 20
	check(SndLayers.problems().is_empty(), "every line of the table can sound %s" % [SndLayers.problems()])
	check(SndLayers.problems({"land_4": "thud_4 | boing"}) == ["land_4: there is no part 'boing'"], "a wrong part is named: %s" % [SndLayers.problems({"land_4": "thud_4 | boing"})])
	_lines()
	await _words()
	await _wired()
	await _weights()
	await _never_twice()
	await _blade()
	await _crowd()
	await _side_by_side()
	await _really()


func _lines() -> void:
	check(SndLayers.line("hit", {"weight": 3, "material": "metal"}) == SndLayers.TABLE.hit_3.replace("{material}", "metal"), "the exact line wins, and its blank is filled in")
	check(SndLayers.line("wind", {"weight": 1}) == "cloth" and SndLayers.line("jump", {"kind": "ground", "ground": "wood"}).contains("foot_wood"), "else the general one, with the ground it is on")
	check(SndLayers.line("hit", {"weight": 3, "material": "cloth"}) == SndLayers.TABLE.hit_cloth_3 and SndLayers.line("hit", {"weight": 3, "result": "block"}) == SndLayers.TABLE.hit_block, "soft things and a raised guard have their own")
	check(SndLayers.line("jump", {"kind": "air"}, {"jump": "puff"}) == "puff", "a line of the style comes before the table")
	check(SndLayers.line("die", {}, {"as": "foe"}) != SndLayers.line("die", {}) and SndLayers.line("hurt", {"weight": 2}, {"as": "foe"}) == "", "a foe has its own lines")
	check(not SndLayers.line("swing", {"type": "fan"}, {"as": "foe"}).contains("air") and not SndLayers.line("die", {"material": "cloth"}, {"as": "foe"}).contains("rubble"), "a shot is no blade, and a foe of cloth does not fall to stones")
	check(SndLayers.layers("crack_2 -3 x0.9 @2 |  -4 | body_2") == [{"part": "crack_2", "db": -3.0, "pitch": 0.9, "late": 2.0}, {"part": "body_2", "db": 0.0, "pitch": 1.0, "late": 0.0}],
		"a line is read; a blank filled with nothing falls out")


## Grounds and materials: every word of the list has its own sound, others mean one of them, and nobody hears nothing.
func _words() -> void:
	var same: Array[String] = []
	for ground in SndLayers.GROUNDS:
		for event: String in SndLayers.FEET:
			for weight: int in [1, 2, 3, 4]:
				var words := SndLayers.line(event, {"weight": weight, "kind": "ground", "ground": ground})
				var stony := SndLayers.layers(words).any(func(l: Dictionary) -> bool: return SndParts.ALL[l.part].voices.any(func(v: Dictionary) -> bool: return v.get("modes") == SndParts.STONE))
				if words.contains("foot_") and not words.contains("foot_" + ground) or (ground in SndLayers.SOFT and stony):
					same.append("%s %d on %s: %s" % [event, weight, ground, words])
	check(same.is_empty(), "each ground is heard in every event of the feet, and nothing cracks like stone on a soft one %s" % [same])
	check(SndLayers.line("land", {"weight": 4, "ground": "wood"}).contains("on_wood_2") and SndLayers.line("land", {"weight": 4, "ground": "wet"}).contains("on_stone_2"), "a hard landing strikes the floor itself")
	check(SndLayers.line("step", {"ground": "dirt"}) == "foot_earth" and SndLayers.line("hit", {"weight": 1, "material": "iron"}).contains("on_metal_1"), "dirt is earth, iron is metal")
	check(SndLayers.line("step", {"ground": "clouds"}) == "foot_stone" and SndLayers.line("hit", {"weight": 1, "material": "jelly"}).contains("on_stone_1"), "a word nobody knows sounds like stone")
	check(SndLayers.problems({"ground": "clouds", "material": "iron"}) == ["ground: nobody knows 'clouds', it sounds like stone"], "and problems() names it: %s" % [SndLayers.problems({"ground": "clouds", "material": "iron"})])
	SndLayers.add("foot_clouds", AudioStreamWAV.new())
	check(SndLayers.line("step", {"ground": "clouds"}) == "foot_clouds" and SndLayers.problems({"ground": "clouds"}).is_empty(), "until the game adds its part")
	check(SndLayers.line("land", {"weight": 4, "ground": "grass"}, {"land_grass_4": "thud_2"}) == "thud_2", "a line for one ground in a style")
	check(not SndLayers.line("hit", {"weight": 3, "ground": "wood", "material": "cloth"}).contains("wood"), "a blow asks what it hits, not where one stands")
	var hero := await _doll({})
	var carved := Carved.new()
	for pair: Array in [[await _doll({"as": "foe"}), "stone"], [await _doll({"as": "foe"}, {"material": "wood"}), "wood"], [await _doll({"material": "iron"}, {"material": "wood"}), "metal"], [carved, "wood"]]:
		hero.moved.emit("hit", {"move": "a", "weight": 3, "at": Vector2.ZERO, "other": pair[0]})
		check(_last("hit").line.contains("on_%s_2" % pair[1]), "a foe with data %s and style %s sounds like %s" % [pair[0].data, pair[0].get_meta("snd_style", {}), pair[1]])
		pair[0].free()
	hero.free()
	var tone := {}
	for ground in SndLayers.GROUNDS:
		tone[ground] = await _tones("step", {"ground": ground}, 0.0)
	_all_apart(tone, "nine grounds, nine sounds")


func _wired() -> void:
	var hero := await _doll({})
	var foe := await _doll({"as": "foe", "material": "metal"})
	SndBox.forget_counts()
	var dumb: Array[String] = []
	for pair: Array in [[hero, HERO], [foe, FOE]]:
		for e: Array in pair[1]:
			await frames(30)
			SndLayers.history.clear()
			pair[0].moved.emit(e[0], e[1])
			if SndLayers.history.is_empty() or SndLayers.history[0].parts.is_empty() or not SndLayers.history[0].heard:
				dumb.append("%s %s" % e)
	check(dumb.is_empty(), "one line, and every event of a hero and a foe sounds %s" % [dumb])
	check(SndBox.count("step") == 1 and SndBox.count("jump") == 3 and SndBox.count("die") == 2, "and the box has counted them")
	hero.moved.emit("hit", {"move": "a", "weight": 3, "at": Vector2.ZERO, "result": "hit", "other": foe})
	check("on_metal_2" in SndLayers.history[-1].line, "a blow on somebody of metal rings like metal")
	SndLayers.history.clear()
	foe.moved.emit("hurt", {"weight": 3})
	check(SndLayers.history.is_empty(), "the foe itself adds nothing: the blow is heard already")
	hero.free()
	foe.free()


## Four of each kind, laid together and measured, the middle of them taken.
func _measured(event: String, how: Dictionary) -> Dictionary:
	var sum := {}
	for i in 4:
		await frames(100)
		SndLayers.play(event, how)
		var f := SndEar.facts(SndEar.mix(SndLayers.history[-1]))
		for key: String in f:
			sum[key] = sum.get(key, 0.0) + f[key] / 4.0
	return sum


func _weights() -> void:
	for event: String in ["hit", "land"]:
		var before := {}
		for w: int in [1, 2, 3, 4]:
			var f: Dictionary = await _measured(event, {"weight": w})
			print("%s %d: loud %.2f, share under 150 Hz %.2f, %4.0f ms, crest %.1f dB, attack %.1f ms, centre %.0f Hz" % [event, w, f.loud, f.low, f.length, f.crest, f.attack, f.centre])
			if not before.is_empty():
				check(linear_to_db(f.loud / before.loud) > 1.2, "%s %d is louder than %d by %.1f dB" % [event, w, w - 1, linear_to_db(f.loud / before.loud)])
				check(f.low * f.loud > before.low * before.loud * 1.3, "%s %d has more low end: share times loudness %.2f after %.2f" % [event, w, f.low * f.loud, before.low * before.loud])
				check(f.length > before.length * 1.25, "%s %d lasts longer: %.0f ms after %.0f" % [event, w, f.length, before.length])
			if event == "hit":
				check(f.crest > 7.0 and f.peak < 3.0, "hit %d has a point: its peak stands %.1f dB over it" % [w, f.crest])
			before = f
	var tone := {}
	for material in SndLayers.MATERIALS:
		tone[material] = await _tones("hit", {"weight": 2, "material": material})
	_all_apart(tone, "six materials, six sounds")


## The middle of four of them.
func _tones(event: String, how: Dictionary, from: float = 0.015) -> PackedFloat32Array:
	var sum: PackedFloat32Array = []
	sum.resize(24)
	for i in 4:
		SndLayers.play(event, how)
		var t := _tone(SndEar.mix(SndLayers.history[-1]), from)
		for b in 24:
			sum[b] += t[b] / 4.0
		await frames(100)
	return sum


func _all_apart(tone: Dictionary, what: String) -> void:
	var near_: Array[String] = []
	for a: String in tone:
		for b: String in tone:
			if a < b:
				print("%s and %s are %.1f dB apart" % [a, b, _apart(tone[a], tone[b])])
				if _apart(tone[a], tone[b]) < 3.0:
					near_.append("%s and %s: %.1f dB" % [a, b, _apart(tone[a], tone[b])])
	check(near_.is_empty(), "%s: more than 3 dB apart in every band and moment, on average %s" % [what, near_])


## Loudness in dB in 12 bands from 200 to 10,000 Hz, once right after the touch (of a blow behind the crack, that all have) and once a tenth of a second later: the ear knows
## a material by its pitches and by how long each of them rings. What is 45 dB under the loudest counts as silence.
func _tone(s: PackedFloat32Array, start: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	for late: float in [start, start + 0.105]:
		var from := int((SndEar.LEAD + late) * SndParts.RATE)
		var e := SndChip.spectrum(s.slice(from, from + 2560), 12)
		for b in 12:
			var sum := 0.0
			for i in range(int(200.0 * pow(50.0, b / 12.0) / SndParts.RATE * 4096), int(200.0 * pow(50.0, (b + 1) / 12.0) / SndParts.RATE * 4096)):
				sum += e[i]
			out.append(sqrt(sum))
	var top := Array(out).max() as float
	for i in 24:
		out[i] = maxf(linear_to_db(out[i] / top + 0.0001), -45.0)
	return out


func _apart(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var sum := 0.0
	for i in a.size():
		sum += absf(a[i] - b[i]) / a.size()
	return sum


func _never_twice() -> void:
	var same: Array[String] = []
	for event: String in ["hit", "step", "swing"]:
		var before := {}
		for i in 30:
			await frames(4)
			SndLayers.play(event, {"weight": 1, "foot": i % 2})
			for p: Dictionary in SndLayers.history[-1].parts:
				if SndParts.kin(p.part) > 1 and before.get(p.part, -1) == p.brother:
					same.append(p.part)
				before[p.part] = p.brother
	check(same.is_empty(), "30 blows, steps and swings in a row: no part comes twice in a row %s" % [same])


func _blade() -> void:
	var hero := await _doll({})
	hero.attack = Plan.new()
	for weight: int in [1, 2, 3, 4]:
		for startup: int in [4, 9, 16]:
			hero.attack.startup = startup
			var touch := 0
			var loudest := 0.0
			for i in 4:                       # air is noise: the middle of four blows
				touch = await _blow(hero, "m%d_%d" % [weight, startup], weight, startup)
				loudest += _loudest(SndEar.mix(_last("swing"))) * 15.0
			near(loudest, -2.0, 0.6, "weight %d, %d steps of wind-up: the blade is loudest so many steps from the touch" % [weight, startup])
			check(_last("swing").touch == touch, "it knew the step")
	hero.attack = null
	await _blow(hero, "new", 2, 10)
	check(_last("swing").step == _last("swing").touch, "a blow nobody announced: the first time only its end is heard")
	await _blow(hero, "new", 2, 10)
	check(_last("swing").touch - _last("swing").step == 10, "the second time it knows the way")
	for startup: int in [22, 34, 22]:           # two kinds of foe with one script and one type of blow, and the later phase of a boss
		hero.moved.emit("warn", {"type": "strike", "startup": startup})
		await frames(startup)
		hero.moved.emit("swing", {"type": "strike"})
		check(_last("swing").touch == Engine.get_physics_frames(), "a warning of %d steps: what is said counts more than what was seen" % startup)
		await frames(40)
	var high := _pitch(await _swing_after(hero, 4))
	var low := _pitch(await _swing_after(hero, 16))
	check(high > low * 1.08, "of two blades of one weight the quicker one sounds higher: %.2f and %.2f" % [high, low])
	SndLayers.history.clear()
	hero.moved.emit("wind", {"move": "new", "weight": 2, "startup": 10})
	hero.moved.emit("hurt", {"damage": 1})
	check(SndLayers._me._waiting.filter(func(w: Dictionary) -> bool: return w.part.begins_with("air")).is_empty(), "who is hit in the wind-up does not cut the air")
	hero.free()


## Middle of the loudest 50 ms, in s from the touch. A blade in the air has no single peak.
func _loudest(s: PackedFloat32Array) -> float:
	var n := SndParts.RATE / 20
	var sum := 0.0
	var best := 0.0
	var at := 0
	for i in range(n, s.size()):
		sum += s[i] * s[i] - s[i - n] * s[i - n]
		if sum > best:
			best = sum
			at = i
	return float(at - n / 2) / SndParts.RATE - SndEar.LEAD


func _blow(hero: Doll, move: String, weight: int, startup: int) -> int:
	hero.moved.emit("wind", {"move": move, "weight": weight})
	await frames(startup)
	hero.moved.emit("swing", {"move": move, "weight": weight})
	var touch := Engine.get_physics_frames()
	await frames(40)
	return touch


func _swing_after(hero: Doll, startup: int) -> Dictionary:
	await _blow(hero, "p%d" % startup, 2, startup)
	await _blow(hero, "p%d" % startup, 2, startup)
	return _last("swing")


func _pitch(note: Dictionary) -> float:
	return note.parts[0].pitch


func _last(event: String) -> Dictionary:
	for i in range(SndLayers.history.size() - 1, -1, -1):
		if SndLayers.history[i].event == event:
			return SndLayers.history[i]
	return {}


func _crowd() -> void:
	await frames(200)
	var hits: Array = SndLayers._get_me()._voices.get_or_add("hit", [])
	for i in 8:
		SndLayers.play("hit", {"weight": 2})
		check(hits.size() <= 3, "blow %d of a storm: %d at once" % [i + 1, hits.size()]) if i in [0, 3, 7] else null
		await frames(2)
	await frames(200)
	SndLayers.play("hit", {"weight": 4})
	var great: Dictionary = hits[0]
	for i in 4:
		await frames(2)
		SndLayers.play("hit", {"weight": 1})
	check(great in hits and SndLayers.history[-1].db == SndLayers.UNDER, "four light blows after the last one of a combo: it still sounds, they stay under it")
	await frames(200)
	for i in 3:
		SndLayers.play("hit", {"weight": 3})
		await frames(2)
	var heavy := hits.duplicate()
	SndLayers.play("hit", {"weight": 1})
	check(not SndLayers.history[-1].heard and SndLayers.history[-1].parts.is_empty() and hits == heavy, "three heavy blows fill the air: a light one is not heard and takes the place of none")
	await frames(SndLayers.STRONG)
	SndLayers.play("hit", {"weight": 1})
	check(SndLayers.history[-1].heard and hits.size() == 3, "a moment later it is")
	await frames(200)
	for w: int in [3, 1, 2, 4]:
		SndLayers.play("hit", {"weight": w})
		await frames(2)
	check(hits.map(func(v: Dictionary) -> int: return v.weight) == [3, 2, 4], "a new blow takes the place of the lightest, not of the oldest")
	SndLayers.play("land", {"weight": 4})
	SndLayers.play("land", {"weight": 2})
	check(not SndLayers.history[-1].heard and SndLayers._me._voices.land[0].weight == 4, "of two landings the heavy one stays")
	await frames(200)
	SndLayers.play("hit", {"weight": 3})
	SndLayers.play("hit", {"weight": 3})
	check(SndLayers.history[-1].db == SndLayers.UNDER and SndLayers.history[-2].db == 0.0, "two foes hit in one step are not twice as loud")
	await frames(300)
	check(hits.is_empty(), "and all of it ends")


## Foes that raise their arms and land do not take the air from the hero.
func _side_by_side() -> void:
	await frames(200)
	var hero := await _doll({})
	var foes: Array[Doll] = []
	for i in 4:
		foes.append(await _doll({"as": "foe"}))
	var touch := Engine.get_physics_frames() + 50
	for foe in foes:
		foe.moved.emit("warn", {"type": "slam", "startup": touch - Engine.get_physics_frames()})
		await frames(3)
	check(SndLayers._me._voices.foe_swing.size() == 2, "four foes strike in one step: %d of their blades are heard" % SndLayers._me._voices.foe_swing.size())
	for i in 2:
		hero.moved.emit("wind", {"move": "a", "weight": 1, "startup": 4})
		check(_last("swing").heard, "blow %d of the hero while they warn: her blade is heard" % (i + 1))
		await frames(4)
		hero.moved.emit("swing", {"move": "a", "weight": 1})
		await frames(4)
	foes[0].moved.emit("warn", {"type": "slam", "startup": 90})
	check(_last("swing").heard, "and a blade that comes much later has its own time")
	hero.moved.emit("land", {"weight": 2})
	foes[1].moved.emit("land", {})
	check(SndLayers._me._voices.land.size() == 1 and _last("land").heard, "a foe that lands does not cut off her landing")
	for d: Doll in foes + [hero]:
		d.free()
	SndBox.always = true
	await frames(100)
	check(SndLayers._me._waiting.is_empty() and SndLayers._me.get_child_count() == 0, "a foe that is gone does not strike any more")
	SndBox.always = false


## The players themselves.
func _really() -> void:
	SndBox.always = true
	SndLayers.play("hit", {"weight": 4}, Vector2(30, 40))
	SndLayers.play("step", {})
	var players := SndLayers._me.get_children()
	check(players.size() == 2 and players[0] is AudioStreamPlayer2D and players[0].position == Vector2(30, 40) and players[1] is AudioStreamPlayer, "each sound has a player, in its place")
	check(players.all(func(p: Node) -> bool: return p.playing and p.bus == "Sfx"), "that plays, on the bus of the effects")
	check(SndLayers.history[-2].parts.all(func(p: Dictionary) -> bool: return players[0].get_stream_playback().is_stream_playing(p.sound)), "with all its layers in it")
	await frames(4)
	SndLayers.play("swing", {"weight": 2}, Vector2.ZERO)
	SndLayers.play("hit", {"weight": 3}, Vector2.ZERO)
	check(SndLayers._me._voices.swing[0].player.volume_db < -5.0, "the blow has the air for itself: the blade grows quiet")
	check(AudioServer.get_bus_effect_count(0) == 1 and AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "and nothing can crackle")
	for i in 5:                    # a landing whose last layer is still to come gives way to the next one
		SndLayers.play("land", {"weight": 1}, null, {"land_1": "thud_2 | cloth @%d" % (4 + i)})
		await frames(2)
	await frames(1)
	check(SndLayers._me._waiting.size() == 1, "what a sound still had to say goes with it: %d layers wait" % SndLayers._me._waiting.size())
	await frames(300)
	check(not SndLayers._me.get_children().any(func(p: Node) -> bool: return p.playing), "a player rests when its sound is over")
	SndLayers._me.free()
	SndBox.always = false
	await frames(2)
	OS.delay_msec(200)


func _doll(style: Dictionary, data: Dictionary = {}) -> Doll:
	var d := Doll.new()
	d.data = data
	root.add_child(d)
	SndLayers.listen(d, style)
	await frames(2)
	return d

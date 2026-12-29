extends TestKit
## The hands that play every move of a hero by its name: each blow alone, the chains in their order, and the whole song on one foe.


func run() -> void:
	for preset: String in ["pixel480", "blade"]:
		var feel := ActFeel.preset(preset)
		await _alone(preset, feel)
		await _rows(preset, feel)


## A long floor, the hero, and if asked a foe of straw within reach.
func _stage(feel: ActFeel, straw: bool) -> Array:
	var world := Node2D.new()
	root.add_child(world)
	world.add_child(ActMap.make(range(40).map(func(_i: int) -> String: return ".".repeat(80)) + ["#".repeat(80)]))
	var hero := ActHero.new()
	hero.set_feel(feel)
	world.add_child(hero)
	hero.place(Vector2(400, 640))
	var hands := ActHands.new(hero)
	world.add_child(hands)
	if straw:
		var foe := ActFoe.make("walker", {"hp": 9999, "speed": 0.0, "touch": false, "rest": 99999, "bounce": 0.5}).scaled(feel.tall())
		world.add_child(foe)
		foe.place(Vector2(400 + feel.size.y * 0.95, 640))
	await frames(10)
	return [world, hero, hands]


## Plays a move to its end: the blows that began, and how high he was.
func _play(feel: ActFeel, move: String, straw: bool = false) -> Dictionary:
	var made: Array = await _stage(feel, straw)
	var hero: ActHero = made[1]
	var hands: ActHands = made[2]
	var began: Array[String] = []
	var high := 0.0
	hero.attacked.connect(func(id: String) -> void: began.append(id))
	hands.look_play(move)
	var clips := {}
	var steps := 0
	while steps < 20 or (hands.look_busy() and steps < 900):
		steps += 1
		await physics_frame
		high = maxf(high, 640.0 - hero.position.y)
		clips[hero.state().clip] = true
	made[0].free()
	return {"began": began, "high": high, "clips": clips, "over": steps < 900}


func _alone(preset: String, feel: ActFeel) -> void:
	var made := await _stage(feel, false)
	var names: Array[String] = made[2].look_moves()
	made[0].free()
	check(names.size() >= 14 and ["idle", "run", "turn", "jump", "dash", "combo", "air"].all(func(m: String) -> bool: return m in names), "%s: every move has a name: %s" % [preset, names])
	var wrong: Array[String] = []
	for move: String in feel.attacks:
		var seen := await _play(feel, move)
		if seen.began != ([move] as Array[String]) or not seen.over:
			wrong.append("%s: %s" % [move, seen.began])
	check(wrong.is_empty(), "%s: each of its %d blows plays alone, by its name %s" % [preset, feel.attacks.size(), wrong])
	for move: String in ["turn", "skid", "jump", "dash", "crouch"]:
		var seen := await _play(feel, move)
		check(seen.clips.has(move) and seen.began.is_empty(), "%s: %s shows itself: %s" % [preset, move, seen.clips.keys()])


func _rows(preset: String, feel: ActFeel) -> void:
	check((await _play(feel, "combo", true)).began == feel.chain, "%s: combo is the chain" % preset)
	var air := await _play(feel, "air", true)
	check(air.began == feel.air_chain and air.high > feel.jump_height * 0.4, "%s: air is the chain in the air" % preset)
	if preset == "blade":
		var made := await _stage(feel, false)
		check(not "song" in made[2].look_moves(), "blade: no song, its last cut does not go on upwards")
		made[0].free()
		return
	var song := await _play(feel, "song", true)
	var up: String = feel.specials.up
	var after: Array = song.began.slice(song.began.find(up) + 1)
	check(song.began.slice(0, feel.chain.size()) == feel.chain and up in song.began and after.slice(0, 2) == Array(feel.air_chain).slice(0, 2) and song.began[-1] == feel.specials.air_down and song.over, "%s: song is the whole row, up, on in the air and down: %s" % [preset, song.began])

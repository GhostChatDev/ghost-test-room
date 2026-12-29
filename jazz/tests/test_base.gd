extends TestKit
## What must stay true in every kind of game that is made from this one: the pictures are those of the bodies, the place is baked as it is written,
## every blow is felt and can be filmed, the menu holds the world and keeps its settings.

var game: GameMain
var room: GameRoom
var hero: GameHero
var held: int = 0


func run() -> void:
	GameMain.settings_file = "user://test_base.cfg"
	DirAccess.remove_absolute(GameMain.settings_file)
	game = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	await _again()
	_drawn()
	_place()
	await _answers()
	await _blows()
	await _look()
	await _pause()
	DirAccess.remove_absolute(GameMain.settings_file)


## A new room without foes near, the buttons in `held`.
func _again() -> void:
	held = 0
	game.start()
	room = game.room
	hero = room.hero
	hero.control = func() -> int: return held
	await frames(5)


## The bodies can be painted, the sheets are baked from them as they are now, and every picture the rules ask for is there.
func _drawn() -> void:
	for who: String in ["hero", "foe"]:
		var body := DrwBody.open("res://game/%s_body.gd" % who)
		var art := SprSheet.open("res://art/%s" % who)
		check(body.problems().is_empty() and art.problems.is_empty(), "%s_body.gd can be painted and art/%s opens %s %s" % [who, who, body.problems(), art.problems])
		check(art.made_from == body.mark(), "art/%s shows %s_body.gd as it is now (if not: bake it again, the first lines of that file say how)" % [who, who])
		check(art.missing.is_empty(), "%s: a picture for everything so far %s" % [who, art.missing])
		var high: int = hero.size.y if who == "hero" else int(GameData.FOE.size.y)
		check(absf(art.height_px - high) < high * 0.35, "%s: drawn about as tall (%d px) as its size in data.gd (%d)" % [who, art.height_px, high])
	var sheet := SprSheet.open("res://art/hero")
	var gone := hero.feel.attacks.values().filter(func(a: ActAttack) -> bool: return not sheet.has(a.clip, "active")).map(func(a: ActAttack) -> String: return a.clip)
	check(gone.is_empty(), "every blow has its picture %s (own_moves in hero_body.gd, or a clip that is there: %s)" % [gone, sheet.clips.keys()])


## The place is baked from place.gd and from ROOM as they are now, all of it opens, and what hangs in it hangs from something.
func _place() -> void:
	var made := StgBake.bake(load("res://game/place.gd").place())
	check(made.problems.is_empty() and room.place.problems.is_empty(), "place.gd can be painted and art/place opens %s %s" % [made.problems, room.place.problems])
	var other: Array[String] = []
	for file in StgBake.save(made, "user://test_place/place"):
		var baked := "res://art/" + file.get_file()
		if not FileAccess.file_exists(baked) or (FileAccess.get_file_as_string(baked).replace("\r\n", "\n") != FileAccess.get_file_as_string(file) if file.ends_with(".json")
				else Image.load_from_file(ProjectSettings.globalize_path(baked)).get_data() != Image.load_from_file(ProjectSettings.globalize_path(file)).get_data()):
			other.append(file.get_file())
	check(other.is_empty(), "art/place shows place.gd and ROOM as they are now %s (if not, bake it again: godot --headless -s kit/stage/tools/stage.gd -- place=res://game/place.gd out=res://art/place, then godot --headless --import)" % [other])
	var loose: Array = room.map.spawns.get("l", []) + room.map.spawns.get("w", [])
	loose = loose.map(func(at: Vector2) -> Vector2i: return Vector2i(at) / GameData.TILE - Vector2i(0, 1)).filter(func(c: Vector2i) -> bool: return room.map.kind(c.x, c.y - 1) == ActMap.AIR)
	check(loose.is_empty(), "every l and w of ROOM is right under a wall or a platform %s" % [loose])


## The room feels what happens in it: a hit moves what hangs near it, a great blow lights the stones, and one light falls on everybody.
func _answers() -> void:
	await _again()
	var things: Array = room.place.layers.filter(func(l: Dictionary) -> bool: return l.has("hang"))
	if not things.is_empty() and not things[0].node.things.is_empty():
		var thing: Dictionary = things[0].node.things[0]
		var speed: float = thing.speed[-1]
		hero.moved.emit("hit", {"at": things[0].node.world_of(thing) + Vector2(-20, 60), "weight": 2, "move": "", "result": "hit"})
		check(absf(thing.speed[-1] - speed) > 0.0005, "a hit near it makes the %s swing" % thing.kind)
	FxFeel.of(hero).lit.emit(hero.position, 1.0)
	check(room.place._pulse.w > 0.0, "the light of a great blow runs over the stones")
	check(room.foes.all(func(f: GameFoe) -> bool: return f.look_body().material is ShaderMaterial) and hero.look_body().material is ShaderMaterial, "hero and foes stand in the light of the place")
	await _again()


## What listens to the hero and shows light, sparks, dust and after-images.
func _feel() -> FxFeel:
	return hero.find_children("*", "FxFeel", false, false)[0]


## A new game on the stage of the films: a foe of straw stands in reach. Then that move plays by itself.
func _film(move: String) -> void:
	game.free()
	game = load("res://tools/look_stage.gd").new()
	game.look_for(move)
	root.add_child(game)
	room = game.room
	hero = room.hero
	await frames(20)
	SndBox.forget_counts()


## The whole chain, however long it is and whatever the blows are called.
func _blows() -> void:
	await _film("combo")
	var foe: GameFoe = game.straw
	var chain := hero.feel.chain
	var began: Array[String] = []
	var stops: Dictionary = {}            # blow -> steps the world stood still
	hero.attacked.connect(func(move: String) -> void: began.append(move))
	hero.connected_hit.connect(func(move: String, _r: String) -> void: stops[move] = stops.get(move, -1))
	var hands: ActHands = game.hands
	hands.look_play("combo")
	var swing: Dictionary = {}            # blow -> px the hand goes from the last picture before the contact to the contact
	var slide := 0.0                      # px that a foot which stands went between contact and end
	var hand: Vector2
	var foot := Vector2.INF
	var i := 0
	while i < 40 or (hands.look_busy() and i < 100 * chain.size()):
		i += 1
		await physics_frame
		var before := [hand, foot]
		hand = hero.look_points().hand - hero.position
		foot = hero.look_points().foot_l
		if hero.st == "attack" and hero.t == hero.attack.startup and not swing.has(hero.attack.name):
			swing[hero.attack.name] = hand.distance_to(before[0])
		elif hero.st == "attack" and hero.t > hero.attack.startup:
			slide += foot.distance_to(before[1]) if minf(foot.y, before[1].y) > hero.position.y - 0.5 else 0.0
		if stops.values().has(-1):
			stops[began[-1]] = ActStep.left()
			check(ActJuice.current.trauma > 0.0 and _feel().contact.sparks.size() > 3 and foe.state().flash, "%s: shake, sparks, a white foe in the same step" % began[-1])
	check(began == chain, "the chain comes in its order: %s" % [began])
	check(chain.all(func(move: String) -> bool: return move in stops), "every blow of the chain hits: %s (does one miss? More lunge for it, or less knock for the one before)" % [stops.keys()])
	check(stops.values().min() >= 1 and stops.get(chain[-1], 0) == stops.values().max(), "the world stops with every hit, longest with the last: %s (is the last not the heaviest? Then change the order of the chain, or the blow)" % [stops])
	check(swing.values().min() > hero.size.y * 0.4, "the hand waits and then goes far in one step: %s px (less feels soft: more way between wind-up and contact)" % [swing])
	check(slide < 1.0 * chain.size(), "a foot that stands stays there from the contact on: %.1f px in %d blows" % [slide, chain.size()])
	check(SndBox.count("swing") == chain.size() and SndBox.count("hit") >= chain.size(), "each blow has its swing and its hit")


## Every blow plays by its name, alone, to be filmed; the blade stays above the ground, and who is thrown up flies as high as the number says.
func _look() -> void:
	await _film("combo")
	check(game.hands.look_body() is CanvasItem and game.hands.look_moves().size() >= 8, "the hero can be filmed")
	check(["tip", "hand", "feet"].all(func(point: String) -> bool: return hero.look_points().has(point)), "its blade, hand and feet have places in the world")
	check(hero.look_smear() != null and hero.look_smear().is_inside_tree(), "the light of the blade is a picture of its own, not a part of the body")
	var feel := hero.feel
	for move: String in feel.chain + feel.air_chain + feel.specials.values():
		await _film(move)
		var hands: ActHands = game.hands
		var foe: GameFoe = game.straw
		var began: Array[String] = []
		var hits: Array[String] = []
		hero.attacked.connect(func(id: String) -> void: began.append(id))
		hero.connected_hit.connect(func(id: String, _r: String) -> void: hits.append(id))
		hands.look_play(move)
		var from := foe.position.y
		var highest := 0.0
		var deepest := -99.0
		var i := 0
		while i < 40 or (hands.look_busy() and i < 600):
			i += 1
			await physics_frame
			highest = maxf(highest, from - foe.position.y)
			if hero.on_floor:
				deepest = maxf(deepest, hero.look_points().tip.y - hero.position.y)
		check(move in hands.look_moves() and began == ([move] as Array[String]), "'%s' plays by its name: %s" % [move, began])
		check(deepest < 2.5, "'%s': the blade never goes into the ground: %.1f px" % [move, deepest])
		check(move in hits or move in feel.specials.values(), "'%s' hits the foe of the film (tools/look_stage.gd says where it stands)" % move)
		var up: float = feel.attacks[move].launch
		check(up <= 0.0 or not move in hits or highest > up * up / foe.data.pull * 0.25, "'%s' throws the foe up: launch %.1f, %.0f px" % [move, up, highest])
	game.free()
	game = load("res://game/main.tscn").instantiate()
	root.add_child(game)


func _pause() -> void:
	await _again()
	await tap("game_pause")
	var clock := room.clock
	await frames(20)
	check(game.mode == GameMain.Mode.PAUSE and room.clock == clock, "pause holds the world")
	for i in 2:
		await tap("act_down")
		await frames(2)
	var loud := SndBox.volume("Sfx")
	await tap("act_left")
	check(SndBox.volume("Sfx") < loud, "left makes the sounds quieter")
	await frames(2)
	for i in 2:
		await tap("act_down")
		await frames(2)
	await tap("act_right")
	check(ActJuice.calm, "less motion can be chosen")
	ActJuice.shake(1.0)
	await frames(2)
	check(ActJuice.current.offset == Vector2i.ZERO, "then nothing shakes")
	var file := ConfigFile.new()
	file.load(GameMain.settings_file)
	var kept: Dictionary = file.get_value("game", "settings", {})
	check(kept.get("LESS MOTION") == 1 and kept.get("SOUND") == 7, "both are kept for the next time")
	ActJuice.calm = false
	await tap("game_pause")
	await frames(5)
	check(game.mode == GameMain.Mode.PLAY and room.clock > clock, "pause again goes on")

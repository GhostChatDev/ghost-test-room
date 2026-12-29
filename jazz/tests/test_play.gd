extends TestKit
## The musician by the buttons: standing still wins nothing, mashing wins nothing, the test player with good hands wins, and every attack warns first.
## The tricks that ask for no timing are in test_cheats.gd.

var game: GameMain
var held: int = 0


func run() -> void:
	GameMain.settings_file = "user://test_play.cfg"
	game = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	await frames(10)

	var lost := await _fight(func() -> int: return held, 90)
	check(lost == GameMain.Mode.LOST or game.room.boss.hp == GameBoss.HP, "standing still wins nothing, and hurts it not at all")

	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var buttons := [ActInput.LEFT, ActInput.RIGHT, ActInput.RIGHT, ActInput.ATTACK, ActInput.JUMP, ActInput.SPECIAL, ActInput.DASH, ActInput.SHOOT]
	var won := 0
	for round in 3:
		won += int(await _fight(func() -> int:
			if Engine.get_physics_frames() % 6 == 0:
				held = buttons[dice.randi() % buttons.size()] | (buttons[dice.randi() % buttons.size()] if dice.randf() < 0.4 else 0)
			return held, 90) == GameMain.Mode.WON)
	check(won == 0, "mashing the buttons never beats it (%d of 3)" % won)

	var bot := [null]
	var warned := [true]
	var good := await _fight(func() -> int:
		if bot[0] == null:
			bot[0] = GameBot.new(game.room, 1)
			bot[0].late = 6
			bot[0].spread = 1
		var boss: GameBoss = game.room.boss
		if boss.st == "attack" and boss.clock == boss.now.at and boss.now.warn < 15:
			warned[0] = false
		return bot[0].think(), 180)
	check(good == GameMain.Mode.WON, "good hands beat it (its health at the end: %d, the hero's: %d)" % [game.room.boss.hp, game.room.hero.hp])
	check(warned[0], "every attack warns at least 15 steps before it lands")
	var chart: Dictionary = game.room.boss.chart
	check(chart.phases.size() == 3, "it has three parts")
	DirAccess.remove_absolute(GameMain.settings_file)


## A new fight with these hands, at most `seconds`; the mode it ended in.
func _fight(hands: Callable, seconds: int) -> GameMain.Mode:
	held = 0
	game.mode = GameMain.Mode.LOST
	game.start()
	game.room.hero.control = hands
	for i in seconds * 60:
		await physics_frame
		if game.mode != GameMain.Mode.PLAY:
			break
	return game.mode

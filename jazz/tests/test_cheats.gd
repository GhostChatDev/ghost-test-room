extends TestKit
## The tricks that ask for no timing: a guard only held, ducking, slipping behind its back. All of them hop the floor wave, and none gets through.

var game: GameMain
var held: int = 0


func run() -> void:
	GameMain.settings_file = "user://test_cheats.cfg"
	game = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	await frames(10)

	var cheats := {                        # none of these asks for any timing
		"guard only held": func(to: int) -> int: return ActInput.SPECIAL if Engine.get_physics_frames() % 40 < 36 else to,
		"ducking": func(to: int) -> int: return ActInput.DOWN,
		"changing sides": func(to: int) -> int:
			var boss: GameBoss = game.room.boss
			var far := boss.position.x - boss.facing * 110.0 - game.room.hero.position.x      # behind its back, after it has turned
			return (ActInput.RIGHT if far > 0.0 else ActInput.LEFT) if boss.st == "warn" and absf(far) > 10.0 else 0,
	}
	for cheat: String in cheats:
		var end := await _fight(func() -> int:
			var boss: GameBoss = game.room.boss
			var dx: float = boss.position.x - game.room.hero.position.x
			var to := ActInput.RIGHT if dx > 0.0 else ActInput.LEFT
			if boss.st == "sleep" or (absf(dx) > 150.0 and cheat != "changing sides"):
				return to
			if boss.open > 0:
				return ActInput.ATTACK if Engine.get_physics_frames() % 6 < 2 else to
			if not boss.now.is_empty() and boss.now.move == "stomp":      # the one thing they all do: hop the wave
				var until: float = boss.now.at - boss.clock + maxf((absf(dx) - 34.0) / GameBoss.MOVES.stomp.runs, 0.0)
				if until < 11.0 and until > -14.0:
					return ActInput.JUMP
			return cheats[cheat].call(to), 90)
		check(end != GameMain.Mode.WON and game.room.hero.hp < game.room.hero.feel.max_hp, "%s is no way through (hero %d, it %d)" % [cheat, game.room.hero.hp, game.room.boss.hp])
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

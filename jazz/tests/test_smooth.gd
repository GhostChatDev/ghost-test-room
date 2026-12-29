extends TestKit
## Nothing twitches: the bot plays the game, and in every step it is measured how far somebody leaps and how far his weapon turns. A picture of a move may stand
## anywhere; what one sees goes there step by step.

const LEAP: float = 12.0               # px in a step; the fastest dash goes 10
const STEPS: int = 1500


func run() -> void:
	GameMain.settings_file = "user://smooth.cfg"
	var game: GameMain = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	await frames(20)
	game.start()
	var room := game.room
	var bot: RefCounted = load("res://tests/bot.gd").new(room)
	room.hero.control = bot.think
	var all: Array = room.foes + [room.hero]
	var was := {}
	var leaps := PackedStringArray()
	var turns := PackedStringArray()
	var most := 0.0
	var n := 0
	while n < STEPS and game.mode == GameMain.Mode.PLAY:
		await physics_frame
		n += 1
		for i in all.size():
			if not is_instance_valid(all[i]):
				continue
			var who: Node2D = all[i]
			if was.has(i) and who.position.distance_to(was[i]) > LEAP + absf(who.position.y - (was[i] as Vector2).y):      # falling is no leap
				leaps.append("%d %s %s" % [n, who.st, who.position - was[i]])
			was[i] = who.position
		var arm := room.hero.arm
		var strikes: bool = room.hero.st == "attack" and room.hero.state().phase == "active"
		if was.has("turn") and not strikes and was.left == arm._left:
			var by := absf(wrapf(arm._turn - was.turn, -PI, PI))
			most = maxf(most, by)
			if by > arm.pace() + 0.001:
				turns.append("%d %s %.0f" % [n, room.hero.state().clip, rad_to_deg(by)])
		was.turn = arm._turn
		was.left = arm._left
	check(n > 300 and GameArm.book().arms.has(room.hero.arm.id), "the bot played %d steps, with a %s in his hand" % [n, room.hero.arm.id])
	check(leaps.is_empty(), "nobody leaps more than %d px in a step %s" % [LEAP, leaps.slice(0, 5)])
	check(turns.is_empty() and most > 0.2, "between two moves his weapon turns %.0f degrees in a step at most %s" % [rad_to_deg(room.hero.arm.pace()), turns.slice(0, 5)])
	room.hero.control = func() -> int: return 0
	game.queue_free()

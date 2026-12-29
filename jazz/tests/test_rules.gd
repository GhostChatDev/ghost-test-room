extends TestKit
## The musician keeps time: the beat list, the music and the chart agree, its blows land on a heard beat, also after a freeze, and the
## player can tap how late the sound is heard.

var game: GameMain


func run() -> void:
	GameMain.settings_file = "user://test_rules.cfg"
	DirAccess.remove_absolute(GameMain.settings_file + ".delay")
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/beats.json"))
	var chart: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameBoss.CHART))
	var tune: Dictionary = (load("res://game/tune.res") as SndBank).about
	check(int(list.bpm) == int(chart.bpm) and int(tune.beat) * int(chart.bpm) == 3600, "music, list and chart have one speed")
	check(int(tune.length) == int(list.bars) * int(list.beats_per_bar) * int(tune.beat), "the tune is as long as the list, so it loops on the beat")
	var free := true                       # each attack leaves room for the warning of the next, also from the last bar to the first
	for part: Dictionary in chart.phases:
		var per := int(chart.beats_per_bar)
		var all: Array = []
		for b in part.bars.size() * 2:
			for entry: Array in part.bars[b % part.bars.size()]:
				all.append([(b * per + float(entry[0]) - 1.0) * tune.beat, entry[1]])
		for i in range(1, all.size()):
			free = free and all[i][0] - all[i - 1][0] >= float(part.warn) * tune.beat + GameBoss.MOVES[all[i - 1][1]].steps
	check(free, "no attack of the chart is too close to the one before to be warned")
	check(list.beats.size() == int(list.bars) * int(list.beats_per_bar) and absf(list.beats[5].ms - 2500.0) < 1.0, "every beat has its time in ms")

	game = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	await frames(10)
	game.start()
	var room: GameRoom = game.room
	var held := [0]
	room.hero.control = func() -> int: return held[0]
	await frames(5)

	held[0] = ActInput.UP | ActInput.RIGHT      # walking, not asking
	await frames(3)
	held[0] = 0
	check(not room.delay.tapping, "up while walking starts nothing")
	await frames(30)
	var beat: int = room.boss.beat
	for true_lag: int in [18, 6]:               # the player taps this many steps after each click
		await frames(200)
		held[0] = ActInput.UP
		await frames(2)
		held[0] = 0
		check(room.delay.tapping, "up starts the tapping")
		for i in beat * 16:
			if not room.delay.tapping:
				break
			held[0] = ActInput.SPECIAL if room.delay._t > true_lag and (room.delay._t - true_lag) % beat < 2 else 0
			await physics_frame
		held[0] = 0
		check(not room.delay.tapping and absi(room.delay.lag - true_lag) <= 2, "it has learned a delay of %d steps: %d" % [true_lag, room.delay.lag])

	room.hero.god = true
	room.hero.position.x = room.boss.position.x - 200.0
	var worst := 0
	var landed := 0
	var last := -1
	var froze := false
	for i in 60 * 30:
		await physics_frame
		var boss: GameBoss = room.boss
		if landed >= 2 and not froze:      # a freeze of the game while the music goes on
			ActStep.freeze(17)
			froze = true
		if boss.st == "attack" and boss.now.at != last:
			last = boss.now.at
			landed += 1
			var from_beat := posmod(SndBand._me.at - boss.lag - (boss.clock - boss.now.at), beat)
			if landed > 4:                 # a bar is set on the music when it is written, two attacks before
				worst = maxi(worst, mini(from_beat % (beat / 2), beat / 2 - from_beat % (beat / 2)))
	check(landed > 6 and froze, "it attacked (%d times)" % landed)
	check(worst <= 2, "its blows land on the heard beat or half beat, at most %d steps off" % worst)
	DirAccess.remove_absolute(GameMain.settings_file + ".delay")
	DirAccess.remove_absolute(GameMain.settings_file)



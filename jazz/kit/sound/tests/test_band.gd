extends TestKit
## Music that reacts, step by step: layers come and go on the bar, the blows play the phrase in the running chord, a call falls on the
## beat, everything stops for the signature blow and comes back on a bar line. And the engine really plays bar 17 when it says so.

const There := preload("res://kit/sound/tests/snd_there.gd")

class Doll extends Node:
	signal moved(what: String, how: Dictionary)

var _b: SndBand


func run() -> void:
	if There.lacks("bands/held_moon.res"):
		check(SndSong.from_file(SndBank.BANDS + "held_moon.txt").problems.is_empty(), "the text that the band is made from can be read")
		return
	SndBand.follow = false                    # tests run faster than time
	SndBand.start("held_moon")
	_b = SndBand._me
	await frames(2)
	check(SndBand.on() and _b.tune.title == "The Held Moon", "one line starts the band")
	_b.set_physics_process(false)             # from here on the test counts the steps
	_layers()
	_phrase()
	_calls()
	_halt()
	await _listen()
	_clock()
	_heard()
	SndBand.stop(0.0)
	await frames(2)
	check(not SndBand.on() and not is_instance_valid(_b), "and one line ends it")
	SndBand.heat(1.0)
	SndBand.note(1)                           # without a band nothing happens, and nothing breaks
	SndBand.start("held_moon")
	SndBox.music("menu")
	check(not SndBand.on(), "another tune sends the band away")
	SndBox.stop_music(0.0)
	await _really()
	SndBand.follow = true


func _layers() -> void:
	_go_to(500)
	check(_on() == ["tick", "organ", "wire"], "calm: %s" % [_on()])
	SndBand.heat(1.0)
	_go_to(595)
	check(_on() == ["tick", "organ", "wire"], "in the middle of a bar nothing changes")
	_go_to(600)
	check(_on() == ["tick", "organ", "wire", "bass", "drums", "high"] and _b.gains.values().slice(0, 6).min() == 1.0, "on the bar line the whole fight is there: %s" % [_b.gains])
	SndBand.heat(0.375)
	_go_to(720)
	check(_b.gains.drums == 1.0, "what goes away still plays into the next bar line")
	check(SndBand.to_beat() == 0 and SndBand.to_beat(22) == 8, "it says when the next beat is: now, or 8 steps after a stone that falls 22 steps")
	_go_to(735)
	near(_b.gains.drums, 0.5, 0.05, "and is half gone 15 steps later")
	_go_to(760)
	check(_b.gains.drums == 0.0, "then it is silent")
	near(_b.gains.bass, 0.5, 0.01, "between two heats a layer is half as loud")
	SndBand.heat(0.0)
	_go_to(900)


func _phrase() -> void:
	var rough: Array[String] = []
	var flat := 0
	var strange := 0
	for bar in 32:
		for beat: int in [0, 2]:
			_b.at = bar * 120 + beat * 30
			SndBand.history.clear()
			for n in range(1, 13):
				SndBand.note(n)
			var tones: Array = _b.chord(_b.at).map(func(m: int) -> int: return m % 12)
			for i in 12:
				var m: int = SndBand.history[i].midi
				if i > 0 and m <= SndBand.history[i - 1].midi:
					flat += 1
				if not m % 12 in tones:
					strange += 1
					if (m + 11) % 12 in tones:
						rough.append("bar %d note %d" % [bar + 1, i + 1])
	check(flat == 0, "twelve blows always climb, whatever chord runs")
	check(rough.is_empty(), "none of the notes rubs half a note over the chord %s" % [rough])
	check(strange > 100 and strange < 500, "%d of 768 are passing notes of the key: a tune, not only a chord" % strange)
	_b.at = 0
	SndBand.history.clear()
	for n in range(1, 13):
		SndBand.note(n)
	check(SndBand.history.map(func(h: Dictionary) -> int: return h.midi) == [62, 64, 65, 67, 69, 72, 74, 76, 77, 79, 81, 86], "over D minor it is the phrase as written")
	_b.at = 12 * 120
	SndBand.history.clear()
	SndBand.note(2)
	check(SndBand.history[-1].midi % 12 in [3, 7, 10, 5], "over E flat major the E gives way: %d" % SndBand.history[-1].midi)
	SndBand.note(13)
	check(SndBand.history[-1].midi < 66, "the 13th blow begins again below")


func _calls() -> void:
	_b.at = 1000
	SndBand.history.clear()
	SndBand.sting("seen")
	check(SndBand.history.is_empty(), "a call waits for the beat")
	_steps(100)
	check(SndBand.history.map(func(h: Dictionary) -> int: return h.at) == [1020, 1035, 1050], "then its notes fall on it: %s" % [SndBand.history.map(func(h: Dictionary) -> int: return h.at)])
	check(SndBand.history.all(func(h: Dictionary) -> bool: return h.midi % 12 in _b.chord(h.at).map(func(m: int) -> int: return m % 12)), "all of them in the chord that runs")


func _halt() -> void:
	_go_to(2 * 120 + 70)
	SndBand.heat(0.0)
	SndBand.finale()                          # in step 310: 2 s later is 430, the next bar line 480
	check(SndBand.history[-1].voice == "finale", "the signature blow has its own sound at once")
	_steps(3)
	check(_b.level == 0.0, "3 steps later the music is silent")
	var quiet := 3
	while _b._silent >= 0 and quiet < 999:
		_steps(1)
		quiet += 1
	check(quiet == 170, "it comes back on the first bar line after 2 s: %d steps" % quiet)
	check(_b.at == 16 * 120 and _b.level == 1.0 and _on() == ["tick", "full", "bell"], "in the mood after, from bar 17: %s" % [_on()])
	SndBand.mood("")
	_go_to(17 * 120)
	check(_on() == ["tick", "organ", "wire"] or _b.gains.organ == 1.0, "and the usual mood comes back on a bar line too: %s" % [_on()])
	SndBand.duck(-6.0, 10)
	_steps(2)
	near(_b.level, db_to_linear(-6.0), 0.01, "ducked at once")
	_steps(8 + 13)
	near(_b.level, 1.0, 0.001, "and up again softly")


func _listen() -> void:
	var hero := Doll.new()
	root.add_child(hero)
	SndBand.listen(hero)
	_b.at = 5
	_steps(60)
	SndBand.history.clear()
	for n in range(1, 4):
		hero.moved.emit("hit", {"weight": n, "combo": n, "result": "hit"})
	hero.moved.emit("hit", {"weight": 1, "combo": 1, "result": "block"})
	check(SndBand.history.map(func(h: Dictionary) -> int: return h.midi) == [62, 64, 65], "three blows that land play three notes, a blocked one none")
	_steps(1)
	check(_b.level < 0.9, "the third blow, a heavy one, takes the music down")
	_go_to(120)
	check(_b.gains.bass == 1.0 and _b.gains.drums > 0.9, "and the fight wakes the drums by itself: %s" % [_b.gains])
	_steps(int(SndBand.COOL * 60.0) + 120)
	check(_b.gains.bass == 0.0, "left in peace it cools down")
	hero.queue_free()
	await frames(1)


## The loudspeaker leads, the steps follow it.
func _clock() -> void:
	_b.at = 100
	_b._off = 0.0
	check(range(60).all(func(_i: int) -> bool: return _b.catch_up(101.5) == 1), "a place half a step off changes nothing")
	_b._off = 0.0
	var made := 0
	for i in 100:
		var n := _b.catch_up(100.0 + i * 1.2 + 1.0)      # a slow machine: only 50 pictures a second
		made += n
		_b.at += n
	near(made, 119.0, 2.0, "at 50 pictures a second the steps keep up with the music")
	_b.at = 3830
	_b._off = 0.0
	check(_b.catch_up(40.0) == 50, "over the seam of the loop it finds the short way")


## The real mixer of the engine, without a loudspeaker: does the sound do what the numbers say?
func _heard() -> void:
	SndBand.heat(1.0)
	_b.gains = {}
	for l: Dictionary in _b.tune.layers:
		_b.gains[l.name] = 1.0 if l.name in ["tick", "wire"] else 0.0
	_b.level = 1.0
	_b._mix()
	var p := _b.stream.instantiate_playback()
	p.start(16 * 2.0)
	var got := p.mix_audio(1.0, 8192)
	var q: Array = []
	for id: String in ["tick", "wire"]:
		var one := (_b._bank.sounds[id][0] as AudioStreamWAV).instantiate_playback()
		one.start(0.0)
		one.mix_audio(1.0, 441000 * 3)
		one.mix_audio(1.0, 441000 / 5)
		q.append(one.mix_audio(1.0, 8192))
	var off := 0.0
	var loud := 0.0
	for i in range(64, 8192):
		var want: float = q[0][i].x * db_to_linear(_b.tune.layers[0].db) + q[1][i].x * db_to_linear(_b.tune.layers[2].db)
		off = maxf(off, absf(got[i].x - want))
		loud = maxf(loud, absf(want))
	check(loud > 0.1 and off < 0.02, "started in bar 17 the engine plays bar 17, all layers in step: %.3f off, %.2f loud" % [off, loud])


## With players, as in a game.
func _really() -> void:
	SndBox.always = true
	SndBand.start("held_moon")
	_b = SndBand._me
	await frames(8)
	check(_b._loops.playing and _b._loops.bus == "Music" and _b._loops.volume_db == SndBand.DB, "in a game the loops play on the bus Music")
	SndBand.note(1)
	SndBand.finale(0.5)
	await frames(5)
	check(_b._loops.volume_db < -50.0 and _b._notes.playing and _b._notes.volume_db == SndBand.DB, "the stop silences the loops, not the bell")
	await frames(130)
	check(_b._loops.playing and _b._loops.volume_db == SndBand.DB and _b._mood == "after", "and they come back")
	SndBand.stop(0.05)
	await frames(10)
	check(not is_instance_valid(_b), "and fade away")
	OS.delay_msec(150)                        # the thread of the sound lets go of them
	await frames(2)
	SndBox.always = false


func _on() -> Array:
	return _b.gains.keys().filter(func(id: String) -> bool: return _b.gains[id] > 0.0)


func _steps(n: int) -> void:
	for i in n:
		_b.tick()


func _go_to(step: int) -> void:
	for i in 4000:
		if _b.at == step:
			return
		_b.tick()

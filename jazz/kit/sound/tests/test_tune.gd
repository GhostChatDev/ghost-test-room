extends TestKit
## The Held Moon: the baked file is the text as it is now, its layers lie exactly on each other, the clock ticks on the beat, and the
## melody keeps the rules of the craft that can be counted. Whether it is beautiful is for ears.

const There := preload("res://kit/sound/tests/snd_there.gd")
const FILE: String = "held_moon"

var _song: SndSong
var _line: Array[Dictionary] = []        # the melody: {beat, long, midi}


func run() -> void:
	_song = SndSong.from_file(SndBank.BANDS + FILE + ".txt")
	check(_song.problems.is_empty(), "every bar is full %s" % [_song.problems])
	for n in _song.notes("p1"):
		_line.append({"beat": n.t * 2.0, "long": n.s * 2.0, "midi": n.midi})
	_melody()
	_harmony()
	if not There.lacks("bands/%s.res" % FILE):
		_bank()


func _melody() -> void:
	var tones: Array = _line.map(func(n: Dictionary) -> int: return n.midi)
	check(tones.max() - tones.min() <= 17 and tones.min() >= 57, "one voice can sing it: %d half notes from bottom to top" % (tones.max() - tones.min()))
	var top := _line.filter(func(n: Dictionary) -> bool: return n.midi == tones.max())
	check(top.size() == 1 and top[0].beat == 112.0, "the highest note comes once, in bar 29 of 32")
	var heads := [0, 2, 8, 10, 24].map(func(bar: int) -> Array: return _bar(bar).map(func(n: Dictionary) -> int: return n.midi))
	check(heads.all(func(h: Array) -> bool: return h.slice(0, 3) == [62, 65, 64]), "the motif D F E comes back in bars 1, 3, 9, 11 and 25")
	var tops := [0, 2, 4, 24, 25, 26, 27, 28].map(func(bar: int) -> int: return _bar(bar).map(func(n: Dictionary) -> int: return n.midi).max())
	check(tops == [72, 74, 76, 72, 74, 75, 76, 77], "each swing goes further than the last: %s" % [tops])
	var runs: Array = [[0, 1]]                         # [first bar, how often its shape comes in a row]
	for bar in range(1, 32):
		if _shape(bar) == _shape(bar - 1):
			runs[-1][1] += 1
		else:
			runs.append([bar, 1])
	check(runs.all(func(r: Array) -> bool: return r[1] <= 3 or r == [24, 4]), "no shape more than three times in a row, but where the clock is wound: %s" % [runs.filter(func(r: Array) -> bool: return r[1] > 1)])
	var leaps := 0
	var turned := 0
	for i in _line.size() - 2:
		var a: int = _line[i + 1].midi - _line[i].midi
		var b: int = _line[i + 2].midi - _line[i + 1].midi
		if absi(a) >= 7:
			leaps += 1
			turned += int(a * b <= 0)
	check(leaps >= 8 and turned >= leaps - 2, "%d wide leaps, after %d of them it turns back" % [leaps, turned])
	var steps := range(_line.size() - 1).filter(func(i: int) -> bool: return absi(_line[i + 1].midi - _line[i].midi) <= 2).size()
	check(steps > 0.45 * _line.size() and steps < 0.8 * _line.size(), "%d of %d moves are steps: neither a scale nor a ladder" % [steps, _line.size() - 1])


func _harmony() -> void:
	var chords := {}
	var lean := 0
	var rough: Array[String] = []
	for n in _line:
		var c := _chord(n.beat)
		chords[str(c)] = true
		if n.beat == floorf(n.beat) and int(n.beat) % 2 == 0 and not int(n.midi) % 12 in c:
			lean += 1
			if n.long > 1.5:
				rough.append("bar %d" % (n.beat / 4.0 + 1.0))
	check(rough.is_empty(), "no long note on a strong beat lies outside of its chord %s" % [rough])
	check(lean >= 5 and lean <= 20, "%d times a strong beat leans on a stranger and lets go: that is the pull" % lean)
	check(chords.size() >= 14, "%d different chords, not the same four round and round" % chords.size())
	check(_chord(48.0) == [3, 7, 10], "bar 13 is E flat major, that the key does not have")


func _bank() -> void:
	var start := Time.get_ticks_msec()
	var bank: SndBank = ResourceLoader.load(SndBank.BANDS + FILE + ".res", "", ResourceLoader.CACHE_MODE_IGNORE)
	var took := Time.get_ticks_msec() - start
	var size := FileAccess.get_file_as_bytes(SndBank.BANDS + FILE + ".res").size()
	check(took < 500 and size < 4000000, "the band loads in %d ms, %.1f MB" % [took, size / 1000000.0])
	check(bank.made_from == hash(FileAccess.get_file_as_string(SndBank.BANDS + FILE + ".txt")), "it was made from the text as it is now (else: make_sounds.gd -- held_moon)")
	check(bank.about.beat == 30 and bank.about.length == 32 * 4 * 30, "a beat is 30 steps, the loop 32 bars")
	var wrong: Array[String] = []
	for l: Dictionary in bank.about.layers:
		var w: AudioStreamWAV = bank.sounds[l.name][0]
		if w.loop_end - w.loop_begin != 64 * w.mix_rate or w.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			wrong.append(l.name)
	check(wrong.is_empty(), "all %d layers are loops of exactly 64 s %s" % [bank.about.layers.size(), wrong])
	for id: String in ["organ", "full"]:               # nothing else hides a click in these
		var loop := (bank.sounds[id][0] as AudioStreamWAV).instantiate_playback()
		loop.start(63.0)
		var m := loop.mix_audio(1.0, 88200)
		check(_edge(m, 43900, 44900) < 1.5 * _edge(m, 45000, 80000), "%s: no click at the seam, also not where the packed loop turns: %.4f, elsewhere %.4f" % [id, _edge(m, 43900, 44900), _edge(m, 45000, 80000)])
		loop.start(63.96)
		m = loop.mix_audio(1.0, 44100)
		check(_edge(m, 21000, 23000) < 1.5 * _edge(m, 100, 20000), "%s: and none a little later" % id)
	var p := (bank.sounds.tick[0] as AudioStreamWAV).instantiate_playback()
	p.start(0.0)
	var rate := AudioServer.get_mix_rate()
	var late: Array[float] = []
	var mixed := p.mix_audio(1.0, int(rate * 66.0))
	for beat in 131:                                   # over the seam too
		var from := int(rate * beat * 0.5)
		var i := maxi(from - 200, 0)
		while i < from + 2000 and absf(mixed[i].x) < 0.05:
			i += 1
		late.append((i - from) / rate * 1000.0)
	check(late.min() > -0.5 and late.max() < 1.5, "every tick is on its beat, also after the seam: %.2f to %.2f ms" % [late.min(), late.max()])
	check(bank.about.phrase.notes.size() == 12 and bank.about.phrase.notes[11][1] % 12 == 2, "the phrase of the blows has 12 notes and ends on D")
	for id: String in bank.sounds:
		for w: AudioStreamWAV in bank.sounds[id]:
			var q := w.instantiate_playback()
			q.start(0.0)
			var top := 0.0
			for v in q.mix_audio(1.0, int(minf(w.get_length(), 6.0) * rate)):
				top = maxf(top, absf(v.x))
			if top > 0.98 or top < 0.02:
				wrong.append("%s %.2f" % [id, top])
	check(wrong.is_empty(), "nothing is cut off at the top, nothing is empty %s" % [wrong])


## The roughest place between two samples: a click stands out.
func _edge(m: PackedVector2Array, from: int, to: int) -> float:
	var worst := 0.0
	for i in range(from, to):
		worst = maxf(worst, absf(m[i + 1].x - 3.0 * m[i].x + 3.0 * m[i - 1].x - m[i - 2].x))
	return worst


func _bar(bar: int) -> Array:
	return _line.filter(func(n: Dictionary) -> bool: return n.beat >= bar * 4 and n.beat < bar * 4 + 4)


## Rhythm of a bar and whether each note goes up or down.
func _shape(bar: int) -> Array:
	var notes := _bar(bar)
	return range(notes.size()).map(func(i: int) -> Array: return [notes[i].long, 0 if i == 0 else signi(notes[i].midi - notes[i - 1].midi)])


func _chord(beat: float) -> Array:
	for n in _song.notes("o2"):
		if n.t * 2.0 <= beat and (n.t + n.s) * 2.0 > beat:
			var c := {}
			for up: int in n.chord:
				c[(n.midi + up) % 12] = true
			var out := c.keys()
			out.sort()
			return out
	return []

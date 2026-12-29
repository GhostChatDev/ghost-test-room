extends TestKit
## A tune cut into its channels, for SndBand: the parts add up to the whole, organs sound whole chords, a clock ticks, one pattern
## can sound alone, and the words of the band are kept. The old tunes stay as they were: test_sound.gd reads and measures them.

const TUNE: String = "title Small\nbpm 120\necho 0.5 0.3\nvoice low pipes attack=0.02\nlayer organ o1 from=0.2\nchords o1\nphrase @wire o4 l4 d f a\n" \
	+ "A p1 @wire v15 o4 l4 | d f a >d< |\nA o1 @low v12 o3 l1 | {dfa} |\nA b @bell v12 o5 l1 | d |\nA w @bass v12 o2 l4 | d d d d |\nA n l4 | i u i u |\nA h l8 | [h]8 |\nF b @bell o4 l1 | d |\nplay A A\n"


func run() -> void:
	var song := SndSong.parse(TUNE)
	check(song.problems.is_empty(), "organ, bell, clock and hats are known %s" % [song.problems])
	check(song.band.map(func(w: PackedStringArray) -> String: return w[0]) == ["layer", "chords", "phrase"], "the words for the band are kept: %s" % [song.band])
	var whole := song.part(SndSong.CHANNELS.keys())
	var sum := SndChip.silence(song.seconds(), SndSong.RATE)
	for some: Array in [["p1"], ["o1", "w"], ["b"], ["n", "h"]]:
		var s := song.part(some)
		check(SndChip.peak(s) > 0.02, "%s sounds: peak %.2f" % [some, SndChip.peak(s)])
		for i in s.size():
			sum[i] += s[i]
	var off := 0.0
	for i in sum.size():
		off = maxf(off, absf(sum[i] - whole[i]))
	near(off, 0.0, 0.0001, "the parts of a tune add up to the whole, sample by sample")
	var organ := song.part(["o1"])
	for hz: float in [146.8, 174.6, 220.0]:
		check(SndChip.band_share(organ.slice(4000, 12192), SndSong.RATE, hz - 8.0, hz + 8.0) > 0.05, "%.0f Hz is in the chord all the time, not in turn" % hz)
	var clock := song.part(["n"])
	var tick := SndEar.facts(clock.slice(0, 5000), SndSong.RATE)
	var tock := SndEar.facts(clock.slice(11025, 16025), SndSong.RATE)
	check(tick.length < 90.0 and tick.centre > tock.centre * 1.1, "tick and tock: short, %.0f ms, and two pitches, %.0f and %.0f Hz" % [tick.length, tick.centre, tock.centre])
	var alone := song.part(["b", "p1"], SndSong.RATE, "F")
	near(alone.size() / float(SndSong.RATE), 2.0, 0.001, "a pattern that is not played can sound alone")
	check(absf(alone[0]) < 0.001 and SndChip.peak(alone.slice(-900)) > 0.001, "and what still rings at its end is cut off, not laid over its start: %.4f, end %.4f" % [alone[0], SndChip.peak(alone.slice(-900))])
	check("X q" in str(SndSong.parse(TUNE + "X q c4\n").problems), "a channel nobody knows is still named")

extends TestKit
## The ear for whoever cannot hear: known sounds give known numbers, and layers lie where their steps say.


func run() -> void:
	var s := SndChip.silence(1.0, SndParts.RATE)
	SndChip.voice(s, SndParts.RATE, {"wave": "sine", "f0": 100.0, "at": 0.2, "len": 0.5, "attack": 0.05, "decay": 10.0, "release": 0.1})
	var f := SndEar.facts(s)
	check(f.low > 0.95 and f.high < 0.01, "a tone of 100 Hz is all low: %.2f" % f.low)
	near(f.centre, 100.0, 8.0, "and its centre in Hz")
	near(f.length, 50.0 + 345.0, 20.0, "50 ms to its top and 345 ms until it is 30 dB down")
	s = SndChip.silence(1.0, SndParts.RATE)
	SndChip.voice(s, SndParts.RATE, {"wave": "noise", "f0": 30000.0, "at": 0.3, "len": 0.05, "attack": 0.0005, "decay": 80.0, "hp": 2000.0})
	f = SndEar.facts(s)
	check(f.high > 0.8 and f.attack < 3.0 and f.crest > 6.0, "a crack is high, quick and sharp: %s" % f)
	near(f.top, 0.3, 0.01, "and where it is loudest, in s")
	var part := {"part": "crack_1", "brother": 0, "db": 0.0, "pitch": 1.0, "start": 103.0}
	var one := SndEar.mix({"touch": 100, "parts": [part]})
	near(SndEar.facts(one).top, SndEar.LEAD + 3.0 / 60.0, 0.006, "a layer that starts 3 steps after the touch lies there")
	var two := SndEar.mix({"touch": 100, "parts": [part, part.merged({"start": 115.0, "db": -12.0}, true)]})
	near(linear_to_db(SndChip.peak(two.slice(int(0.62 * SndParts.RATE))) / SndChip.peak(two)), -12.0, 0.5, "a second one 12 dB softer")
	var low := SndEar.facts(SndEar.mix({"touch": 100, "parts": [part.merged({"part": "body_2", "pitch": 0.5}, true)]}))
	check(low.centre < 0.7 * SndEar.facts(SndEar.mix({"touch": 100, "parts": [part.merged({"part": "body_2"}, true)]})).centre, "half the pitch sounds lower")
	var im := SndEar.picture(one)
	check(im.get_size() == Vector2i(400, 180), "a picture, 5 ms a column")
	var bright := func(x: int) -> float: return range(70, 100).reduce(func(sum: float, y: int) -> float: return sum + im.get_pixel(x, y).r, 0.0)
	check(bright.call(91) > 3.0 and bright.call(60) < 0.5, "with the crack where it sounds and nothing before it")

extends TestKit
## Wire, bell, pipe and struck things: in tune, fading as told, and the old chip waves untouched.

const RATE: int = 22050


func run() -> void:
	for wave: String in ["wire", "bell", "pipe"]:
		for hz: float in [146.83, 440.0, 1174.66]:
			var s := _tone({"wave": wave, "f0": hz, "len": 0.8, "decay": 1.0})
			near(1200.0 * log(_pitch(s, hz) / hz) / log(2.0), 0.0, 8.0, "%s at %.0f Hz is in tune, in hundredths of a half note" % [wave, hz])
	var ring := _tone({"wave": "wire", "f0": 440.0, "len": 1.5, "decay": 4.0})
	near(linear_to_db(_rms(ring, 1.3) / _rms(ring, 0.6)), -4.0 * 0.7 * 8.686, 2.0, "a wire with decay 4 loses this many dB in 0.7 s, once the edge is gone")
	var soft := _tone({"wave": "wire", "f0": 220.0, "len": 0.3, "decay": 3.0, "bright": 0.15})
	var hard := _tone({"wave": "wire", "f0": 220.0, "len": 0.3, "decay": 3.0, "bright": 0.95})
	check(SndChip.band_share(hard, RATE, 1500.0, 9000.0) > 2.0 * SndChip.band_share(soft, RATE, 1500.0, 9000.0), "a bright pluck has more edge than a soft one")
	var bell := _tone({"wave": "bell", "f0": 587.0, "len": 2.0, "decay": 2.0})
	check(SndChip.band_share(bell, RATE, 670.0, 720.0) > 0.01, "a bell has the minor third over its note, that makes it a bell")
	var early := SndChip.band_share(bell.slice(0, 4000), RATE, 1500.0, 9000.0, 12)
	var late := SndChip.band_share(bell.slice(22050, 26050), RATE, 1500.0, 9000.0, 12)
	check(early > 3.0 * late, "and its high tones die first: %.3f, later %.3f" % [early, late])
	var struck := _tone({"wave": "modes", "f0": 800.0, "len": 0.3, "decay": 20.0, "modes": [[1.0, 1.0, 1.0], [2.76, 0.6, 2.0]]})
	check(SndChip.band_share(struck, RATE, 2100.0, 2320.0) > 0.05, "a struck thing rings where its modes say")
	check(_tone({"wave": "wire", "f0": 440.0, "seed": 7}) != _tone({"wave": "wire", "f0": 440.0, "seed": 8}), "another seed, another pluck")
	check(_tone({"wave": "wire", "f0": 440.0}) == _tone({"wave": "wire", "f0": 440.0}), "the same words, the same sound")
	var chip := SndChip.silence(0.2, RATE)
	SndChip.voice(chip, RATE, {"wave": "noise", "f0": 6000.0})
	check(_tone({"wave": "noise", "f0": 6000.0, "len": 0.2}, 0.2) == chip, "other waves go on to the chip")
	check(_tone({"wave": "noise", "f0": 6000.0, "len": 0.2, "seed": 99}, 0.2) != chip, "noise takes a seed too")
	var round_ := SndChip.silence(0.5, RATE)
	SndTone.voice(round_, RATE, {"wave": "bell", "f0": 500.0, "at": 0.4, "len": 0.3, "decay": 1.0}, true)
	check(_rms(round_, 0.05) > 0.05 and SndChip.peak(round_.slice(int(0.25 * RATE), int(0.39 * RATE))) == 0.0, "with wrap the ring goes on at the start of the loop")


func _tone(v: Dictionary, seconds: float = -1.0) -> PackedFloat32Array:
	var out := SndChip.silence(seconds if seconds > 0.0 else v.get("len", 0.2), RATE)
	SndTone.voice(out, RATE, v)
	return out


func _rms(s: PackedFloat32Array, at: float) -> float:
	var sum := 0.0
	var from := int(at * RATE)
	for i in range(from, mini(from + 1100, s.size())):
		sum += s[i] * s[i]
	return sqrt(sum / 1100.0)


## The strongest pitch near `about`: how well the sound fits a sine there, tried in small steps.
func _pitch(s: PackedFloat32Array, about: float) -> float:
	var best := 0.0
	var found := 0.0
	for c in range(-30, 31, 2):
		var w := TAU * about * pow(2.0, c / 1200.0) / RATE
		var x := 0.0
		var y := 0.0
		for i in range(1500, 13500):
			var e := 0.5 - 0.5 * cos(TAU * (i - 1500) / 12000.0)
			x += s[i] * cos(w * i) * e
			y += s[i] * sin(w * i) * e
		if x * x + y * y > best:
			best = x * x + y * y
			found = w * RATE / TAU
	return found

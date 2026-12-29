class_name SndFx
extends RefCounted
## Ready effects by name. Each is a few voices on top of each other: a blow is a low thump (weight), a crack
## (contact) and a tail of noise (room). Built into wav/ by tools/make_sounds.gd; games play them with SndBox.

const RATE: int = 44100
const FOLDER: String = "res://kit/sound/wav/"

## name -> length in s, loudness (0.05 soft step .. 0.38 final blow), squash (0 clean .. 3 crushed), voices.
const ALL: Dictionary = {
	"jump": {"len": 0.20, "loud": 0.15, "squash": 0.3, "voices": [
		{"wave": "pulse", "f0": 210.0, "f1": 720.0, "bend": 7.0, "duty": 0.5, "duty1": 0.2, "len": 0.17, "decay": 8.0, "vol": 0.7},
		{"wave": "noise", "f0": 9000.0, "f1": 3000.0, "len": 0.05, "decay": 60.0, "vol": 0.35, "hp": 900.0}]},
	"dash": {"len": 0.26, "loud": 0.17, "squash": 0.8, "voices": [
		{"wave": "noise", "f0": 16000.0, "f1": 4000.0, "bend": 9.0, "len": 0.25, "attack": 0.015, "decay": 13.0, "lp": 7000.0, "lp1": 900.0, "hp": 400.0},
		{"wave": "saw", "f0": 520.0, "f1": 90.0, "bend": 16.0, "len": 0.14, "decay": 18.0, "vol": 0.35, "lp": 1600.0}]},
	"shot": {"len": 0.19, "loud": 0.21, "squash": 1.4, "voices": [
		{"wave": "pulse", "f0": 1500.0, "f1": 140.0, "bend": 34.0, "duty": 0.25, "len": 0.13, "decay": 20.0, "vol": 0.8},
		{"wave": "noise", "f0": 14000.0, "f1": 2500.0, "bend": 25.0, "len": 0.17, "decay": 32.0, "vol": 0.9},
		{"wave": "sine", "f0": 230.0, "f1": 70.0, "bend": 30.0, "len": 0.1, "decay": 24.0, "vol": 0.8}]},
	"blast": {"len": 0.95, "loud": 0.35, "squash": 2.2, "voices": [
		{"wave": "sine", "f0": 150.0, "f1": 30.0, "bend": 9.0, "len": 0.75, "decay": 5.0, "vol": 1.5},
		{"wave": "noise", "f0": 12000.0, "f1": 700.0, "bend": 7.0, "len": 0.92, "decay": 4.6, "vol": 1.3, "lp": 6000.0, "lp1": 500.0},
		{"wave": "noise", "f0": 20000.0, "len": 0.05, "decay": 70.0, "vol": 1.2},
		{"wave": "noise", "f0": 1800.0, "f1": 500.0, "at": 0.11, "len": 0.5, "attack": 0.02, "decay": 8.0, "vol": 0.7}]},
	"hit_light": {"len": 0.15, "loud": 0.22, "squash": 1.0, "voices": [
		{"wave": "sine", "f0": 420.0, "f1": 190.0, "bend": 45.0, "len": 0.09, "decay": 34.0, "vol": 0.9},
		{"wave": "noise", "f0": 18000.0, "f1": 6000.0, "bend": 40.0, "len": 0.03, "attack": 0.0006, "decay": 95.0, "vol": 1.3, "hp": 1200.0},
		{"wave": "noise", "f0": 6500.0, "f1": 2500.0, "len": 0.14, "decay": 38.0, "vol": 0.4, "lp": 5000.0, "lp1": 1500.0, "hp": 350.0}]},
	"hit_mid": {"len": 0.27, "loud": 0.28, "squash": 1.8, "voices": [
		{"wave": "sine", "f0": 260.0, "f1": 82.0, "bend": 32.0, "len": 0.2, "decay": 16.0, "vol": 1.3},
		{"wave": "noise", "f0": 20000.0, "f1": 7000.0, "bend": 40.0, "len": 0.035, "attack": 0.0006, "decay": 80.0, "vol": 1.4, "hp": 700.0},
		{"wave": "pulse", "f0": 310.0, "f1": 95.0, "bend": 40.0, "duty": 0.3, "len": 0.08, "decay": 34.0, "vol": 0.5, "lp": 2600.0},
		{"wave": "noise", "f0": 5200.0, "f1": 1500.0, "at": 0.008, "len": 0.25, "decay": 20.0, "vol": 0.6, "lp": 4200.0, "lp1": 800.0}]},
	"hit_heavy": {"len": 0.56, "loud": 0.36, "squash": 2.0, "voices": [
		{"wave": "sine", "f0": 170.0, "f1": 44.0, "bend": 21.0, "len": 0.5, "decay": 7.0, "vol": 2.3},
		{"wave": "tri", "f0": 90.0, "f1": 48.0, "bend": 18.0, "len": 0.3, "decay": 11.0, "vol": 0.8},
		{"wave": "noise", "f0": 21000.0, "f1": 9000.0, "bend": 30.0, "len": 0.05, "attack": 0.0006, "decay": 60.0, "vol": 1.7, "hp": 500.0},
		{"wave": "noise", "f0": 7000.0, "f1": 1200.0, "at": 0.022, "len": 0.09, "attack": 0.001, "decay": 38.0, "vol": 0.9, "hp": 250.0},
		{"wave": "noise", "f0": 3600.0, "f1": 700.0, "bend": 8.0, "at": 0.03, "len": 0.5, "attack": 0.01, "decay": 9.0, "vol": 0.5, "lp": 2600.0, "lp1": 500.0}]},
	"block": {"len": 0.17, "loud": 0.17, "squash": 0.8, "voices": [
		{"wave": "pulse", "f0": 930.0, "f1": 860.0, "duty": 0.5, "len": 0.09, "decay": 42.0, "vol": 0.5, "hp": 500.0},
		{"wave": "pulse", "f0": 1387.0, "f1": 1290.0, "duty": 0.3, "len": 0.07, "decay": 52.0, "vol": 0.42, "hp": 500.0},
		{"wave": "noise", "f0": 5200.0, "f1": 3800.0, "len": 0.05, "decay": 70.0, "vol": 0.8, "hp": 800.0},
		{"wave": "tri", "f0": 420.0, "f1": 300.0, "len": 0.14, "decay": 26.0, "vol": 0.7, "hp": 200.0}]},
	"throw": {"len": 0.48, "loud": 0.24, "squash": 1.6, "voices": [
		{"wave": "noise", "f0": 5000.0, "f1": 14000.0, "bend": 8.0, "len": 0.22, "attack": 0.14, "decay": 2.0, "vol": 0.55, "lp": 900.0, "lp1": 5000.0, "hp": 300.0},
		{"wave": "sine", "f0": 150.0, "f1": 48.0, "bend": 24.0, "at": 0.21, "len": 0.26, "decay": 12.0, "vol": 1.8},
		{"wave": "noise", "f0": 16000.0, "f1": 1500.0, "bend": 22.0, "at": 0.21, "len": 0.24, "attack": 0.001, "decay": 19.0, "vol": 1.0, "lp": 5000.0, "lp1": 900.0}]},
	"coin": {"len": 0.42, "loud": 0.15, "voices": [
		{"wave": "pulse", "f0": 987.8, "duty": 0.5, "len": 0.075, "decay": 5.0, "sustain": 0.6, "vol": 0.6},
		{"wave": "pulse", "f0": 1480.0, "duty": 0.5, "at": 0.07, "len": 0.34, "decay": 9.0, "vol": 0.6},
		{"wave": "sine", "f0": 2960.0, "at": 0.07, "len": 0.3, "decay": 12.0, "vol": 0.25}]},
	"menu": {"len": 0.055, "loud": 0.10, "voices": [
		{"wave": "pulse", "f0": 880.0, "duty": 0.25, "len": 0.05, "decay": 45.0, "vol": 0.6}]},
	"select": {"len": 0.24, "loud": 0.14, "voices": [
		{"wave": "pulse", "f0": 659.3, "duty": 0.25, "len": 0.06, "decay": 8.0, "sustain": 0.5, "vol": 0.6},
		{"wave": "pulse", "f0": 880.0, "duty": 0.25, "at": 0.05, "len": 0.06, "decay": 8.0, "sustain": 0.5, "vol": 0.6},
		{"wave": "pulse", "f0": 1318.5, "duty": 0.25, "at": 0.10, "len": 0.13, "decay": 20.0, "vol": 0.6}]},
	"step": {"len": 0.08, "loud": 0.07, "voices": [
		{"wave": "noise", "f0": 3200.0, "f1": 1200.0, "bend": 40.0, "len": 0.06, "decay": 60.0, "lp": 2600.0, "vol": 1.0},
		{"wave": "sine", "f0": 170.0, "f1": 90.0, "bend": 50.0, "len": 0.07, "decay": 45.0, "vol": 0.7}]},
	"hurt": {"len": 0.34, "loud": 0.21, "squash": 1.0, "voices": [
		{"wave": "pulse", "f0": 640.0, "f1": 130.0, "bend": 9.0, "duty": 0.5, "duty1": 0.12, "len": 0.3, "decay": 7.0, "vol": 0.7, "arp": [0, -5], "arp_hz": 45.0},
		{"wave": "noise", "f0": 7000.0, "f1": 1500.0, "len": 0.16, "decay": 22.0, "vol": 0.7}]},
	"ko": {"len": 1.5, "loud": 0.38, "squash": 2.4, "voices": [
		{"wave": "sine", "f0": 190.0, "f1": 32.0, "bend": 7.0, "len": 1.3, "decay": 3.2, "vol": 2.0},
		{"wave": "noise", "f0": 21000.0, "f1": 4000.0, "bend": 12.0, "len": 0.09, "attack": 0.0006, "decay": 34.0, "vol": 1.8, "hp": 300.0},
		{"wave": "noise", "f0": 5000.0, "f1": 500.0, "bend": 3.5, "at": 0.03, "len": 1.4, "decay": 3.4, "vol": 0.9, "lp": 3800.0, "lp1": 350.0},
		{"wave": "pulse", "f0": 330.0, "f1": 41.0, "bend": 4.5, "duty": 0.5, "duty1": 0.1, "at": 0.06, "len": 1.1, "decay": 3.4, "vol": 0.55, "lp": 2200.0},
		{"wave": "noise", "f0": 9000.0, "f1": 900.0, "at": 0.2, "len": 0.3, "decay": 14.0, "vol": 0.5, "lp": 3000.0, "lp1": 500.0}]},
	"whoosh": {"len": 0.24, "loud": 0.12, "voices": [
		{"wave": "noise", "f0": 18000.0, "f1": 9000.0, "len": 0.23, "attack": 0.09, "decay": 9.0, "sustain": 0.0, "release": 0.09, "lp": 700.0, "lp1": 3800.0, "bend": 11.0, "hp": 350.0, "vol": 1.6}]},
	"slash": {"len": 0.27, "loud": 0.19, "squash": 0.6, "voices": [
		{"wave": "noise", "f0": 20000.0, "f1": 8000.0, "bend": 14.0, "len": 0.2, "attack": 0.02, "decay": 17.0, "vol": 1.0, "hp": 2200.0},
		{"wave": "saw", "f0": 2900.0, "f1": 700.0, "bend": 15.0, "len": 0.14, "attack": 0.012, "decay": 18.0, "vol": 0.3, "hp": 600.0},
		{"wave": "sine", "f0": 3350.0, "f1": 3250.0, "at": 0.03, "len": 0.23, "decay": 17.0, "vol": 0.22}]},
	"heal": {"len": 0.72, "loud": 0.14, "voices": [
		{"wave": "tri", "f0": 523.3, "len": 0.2, "decay": 7.0, "vol": 0.8},
		{"wave": "tri", "f0": 659.3, "at": 0.09, "len": 0.2, "decay": 7.0, "vol": 0.8},
		{"wave": "tri", "f0": 784.0, "at": 0.18, "len": 0.2, "decay": 7.0, "vol": 0.8},
		{"wave": "tri", "f0": 1046.5, "at": 0.27, "len": 0.44, "decay": 5.5, "vol": 0.9, "vib": 0.25, "vib_hz": 7.0},
		{"wave": "pulse", "f0": 2093.0, "duty": 0.12, "at": 0.27, "len": 0.44, "decay": 9.0, "vol": 0.2, "arp": [0, 4, 7], "arp_hz": 24.0}]},
	"level_up": {"len": 1.05, "loud": 0.17, "voices": [
		{"wave": "pulse", "f0": 392.0, "duty": 0.25, "len": 0.1, "decay": 3.0, "sustain": 0.5, "vol": 0.5},
		{"wave": "pulse", "f0": 523.3, "duty": 0.25, "at": 0.1, "len": 0.1, "decay": 3.0, "sustain": 0.5, "vol": 0.5},
		{"wave": "pulse", "f0": 659.3, "duty": 0.25, "at": 0.2, "len": 0.1, "decay": 3.0, "sustain": 0.5, "vol": 0.5},
		{"wave": "pulse", "f0": 784.0, "duty": 0.25, "at": 0.3, "len": 0.17, "decay": 3.0, "sustain": 0.5, "vol": 0.5},
		{"wave": "pulse", "f0": 698.5, "duty": 0.25, "at": 0.47, "len": 0.09, "decay": 3.0, "sustain": 0.5, "vol": 0.5},
		{"wave": "pulse", "f0": 1046.5, "duty": 0.25, "at": 0.56, "len": 0.48, "decay": 4.0, "vol": 0.55, "vib": 0.3, "vib_hz": 6.0, "vib_wait": 0.12},
		{"wave": "pulse", "f0": 523.3, "duty": 0.5, "at": 0.56, "len": 0.46, "decay": 4.5, "vol": 0.35, "arp": [0, 4, 7, 12], "arp_hz": 40.0},
		{"wave": "tri", "f0": 130.8, "at": 0.56, "len": 0.46, "decay": 4.0, "vol": 0.7}]},
	"catch": {"len": 0.86, "loud": 0.16, "voices": [
		{"wave": "noise", "f0": 9000.0, "f1": 3000.0, "len": 0.05, "decay": 50.0, "vol": 0.8},
		{"wave": "sine", "f0": 240.0, "f1": 90.0, "bend": 30.0, "len": 0.12, "decay": 18.0, "vol": 1.0},
		{"wave": "pulse", "f0": 587.3, "duty": 0.5, "at": 0.16, "len": 0.1, "decay": 5.0, "sustain": 0.4, "vol": 0.5},
		{"wave": "pulse", "f0": 587.3, "duty": 0.5, "at": 0.27, "len": 0.06, "decay": 5.0, "sustain": 0.4, "vol": 0.5},
		{"wave": "pulse", "f0": 880.0, "duty": 0.5, "at": 0.34, "len": 0.5, "decay": 5.0, "vol": 0.55, "vib": 0.3, "vib_hz": 6.5, "vib_wait": 0.1},
		{"wave": "pulse", "f0": 370.0, "duty": 0.25, "at": 0.34, "len": 0.48, "decay": 5.5, "vol": 0.35, "arp": [0, 3, 7], "arp_hz": 36.0}]},
	"warn": {"len": 0.46, "loud": 0.19, "squash": 0.4, "voices": [
		{"wave": "pulse", "f0": 932.3, "duty": 0.5, "len": 0.1, "decay": 1.0, "sustain": 0.8, "vol": 0.6, "release": 0.02},
		{"wave": "pulse", "f0": 1174.7, "duty": 0.5, "at": 0.11, "len": 0.1, "decay": 1.0, "sustain": 0.8, "vol": 0.6, "release": 0.02},
		{"wave": "pulse", "f0": 932.3, "duty": 0.5, "at": 0.22, "len": 0.1, "decay": 1.0, "sustain": 0.8, "vol": 0.5, "release": 0.02},
		{"wave": "pulse", "f0": 1174.7, "duty": 0.5, "at": 0.33, "len": 0.12, "decay": 6.0, "vol": 0.5, "release": 0.03}]},
	"door": {"len": 0.62, "loud": 0.15, "squash": 0.8, "voices": [
		{"wave": "noise", "f0": 1300.0, "f1": 2400.0, "bend": 4.0, "len": 0.42, "attack": 0.05, "decay": 1.5, "vol": 0.6, "lp": 1500.0},
		{"wave": "saw", "f0": 62.0, "f1": 88.0, "bend": 3.0, "len": 0.42, "attack": 0.05, "decay": 1.0, "vol": 0.5, "lp": 900.0},
		{"wave": "sine", "f0": 130.0, "f1": 58.0, "bend": 30.0, "at": 0.42, "len": 0.19, "decay": 17.0, "vol": 1.7},
		{"wave": "noise", "f0": 6000.0, "f1": 1200.0, "bend": 25.0, "at": 0.42, "len": 0.18, "attack": 0.001, "decay": 26.0, "vol": 1.0, "lp": 3500.0}]},
}


static func names() -> Array[String]:
	var out: Array[String] = []
	out.assign(ALL.keys())
	return out


## The finished samples of one effect, made from the table above. Always the same for the same name.
static func render(id: String) -> PackedFloat32Array:
	var fx: Dictionary = ALL[id]
	var out := SndChip.silence(fx.len, RATE)
	for v: Dictionary in fx.voices:
		SndChip.voice(out, RATE, v)
	return SndChip.finish(out, RATE, fx.loud, fx.get("squash", 0.0))


static func path(id: String) -> String:
	return FOLDER + id + ".wav"

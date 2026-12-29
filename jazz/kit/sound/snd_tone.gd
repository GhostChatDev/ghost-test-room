class_name SndTone
extends RefCounted
## Fuller tones beside the plain waves of SndChip, still by maths: a plucked wire, a bell, an organ pipe, and "modes", the ring of
## a struck thing (stone, metal, wood). A voice has the same fields as in SndChip and may also name these waves:
##   SndTone.voice(out, rate, {"wave": "wire", "f0": 440.0, "len": 1.2, "decay": 3.0, "bright": 0.6})
##   SndTone.voice(out, rate, {"wave": "modes", "f0": 800.0, "decay": 30.0, "modes": [[1.0, 1.0, 1.0], [2.76, 0.5, 1.6]]})
## Any other wave goes on to SndChip.voice, so everybody can call this one.

## A struck thing rings at several pitches at once: [times f0, loudness, times decay]. High ones die first, or it sounds like an organ.
const MODES: Dictionary = {
	"bell": [[0.5, 0.45, 0.55], [1.0, 1.0, 1.0], [1.002, 0.5, 1.0], [1.19, 0.55, 1.25], [1.5, 0.3, 1.5], [2.0, 0.85, 1.4], [2.52, 0.28, 2.6], [3.01, 0.3, 3.0], [4.1, 0.2, 4.6], [5.43, 0.12, 7.0]],
	"pipe": [[1.0, 1.0, 1.0], [1.003, 0.45, 1.0], [2.0, 0.62, 1.0], [2.995, 0.3, 1.0], [4.0, 0.34, 1.0], [6.0, 0.12, 1.0], [8.0, 0.1, 1.0]],
}
const LESS: Dictionary = {"wire": 1.0, "bell": 0.4, "pipe": 0.5, "modes": 0.6}     # many tones at once are louder than one wave
const PICK: float = 0.24         # where on the wire it is plucked, 0..0.5; nearer to the end is thinner


static func voice(out: PackedFloat32Array, rate: int, given: Dictionary, wrap: bool = false) -> void:
	var wave: String = given.get("wave", "pulse")
	if not LESS.has(wave):
		SndChip.voice(out, rate, given, wrap)
		return
	var v := SndChip.VOICE.merged(given, true)
	var first := int(v.at * rate)
	var count := int(v.len * rate)
	if not wrap:
		count = mini(count, out.size() - first)
	if count <= 0:
		return
	var part := _wire(v, rate, count) if wave == "wire" else _modes(v, rate, count, given.get("modes", MODES.get(wave, [])))
	var attack := maxi(int(v.attack * rate), 1)
	var release := maxi(int(v.release * rate), 1)
	var vol: float = v.vol * LESS[wave]
	var size := out.size()
	for i in count:
		var e := vol
		if i < attack:
			e *= float(i) / attack
		if count - i < release:
			e *= float(count - i) / release
		out[(first + i) % size if wrap else first + i] += part[i] * e


## Each mode is a pendulum of two numbers: no sine to work out, only two products a sample.
static func _modes(v: Dictionary, rate: int, count: int, modes: Array) -> PackedFloat32Array:
	var part: PackedFloat32Array = []
	part.resize(count)
	for m: Array in modes:
		var hz: float = v.f0 * m[0]
		if hz > rate * 0.45:
			continue
		var shrink := exp(-float(v.decay) * m[2] / rate)
		var turn := 2.0 * shrink * cos(TAU * hz / rate)
		var back := shrink * shrink
		var a := 0.0
		var b: float = -m[1] * sin(TAU * hz / rate) / shrink
		for i in count:
			var s := turn * a - back * b
			b = a
			a = s
			part[i] += s
	return part


## The bend of a plucked string, with a little noise of the finger, runs round and round a line as long as one turn of the wave and
## loses its edge on the way.
static func _wire(v: Dictionary, rate: int, count: int) -> PackedFloat32Array:
	var turn: float = rate / v.f0 - 0.5            # the softening costs half a sample
	var n := maxi(int(turn - 0.1), 2)
	var late := turn - n                          # the rest of the way, or high strings are out of tune
	var pass_ := (1.0 - late) / (1.0 + late)
	var line: PackedFloat32Array = []
	line.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = v.seed
	var soft := 0.0
	var bright: float = v.get("bright", 0.6)
	for turn_ in 2:                               # the second time round the start is as soft as the end
		for i in n:
			var pulled := 1.0 - PICK if i < n * PICK else -PICK
			soft += (pulled + rng.randf_range(-0.3, 0.3) * bright - soft) * bright
			line[i] = soft
	var keep := minf(exp(-float(v.decay) / v.f0) / cos(PI * v.f0 / rate), 0.9999)     # the softening takes from the note too; that is given back
	var part: PackedFloat32Array = []
	part.resize(count)
	var before := 0.0
	var x1 := 0.0
	var y1 := 0.0
	var p := 0
	for i in count:
		var s := line[p]
		part[i] = s
		var x := (s + before) * 0.5 * keep
		before = s
		var y := pass_ * x + x1 - pass_ * y1
		x1 = x
		y1 = y
		line[p] = y
		p = p + 1 if p + 1 < n else 0
	return part

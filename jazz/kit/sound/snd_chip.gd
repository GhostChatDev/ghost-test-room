class_name SndChip
extends RefCounted
## Old-console sound by maths: pulse, wave, noise and sine voices written into a list of samples, and the
## way from there to a sound Godot can play. Effects (SndFx) and tunes (SndSong) both use voice().
## Samples are floats, -1..1, one channel. Times in seconds, pitches in Hz.

enum { PULSE, TRIANGLE, SAW, SINE, NOISE, WAVE }

const WAVES: Dictionary = {"pulse": PULSE, "tri": TRIANGLE, "saw": SAW, "sine": SINE, "noise": NOISE, "wave": WAVE}
const CONTROL: int = 32          # samples between two updates of pitch (vibrato, slides, arpeggio)
const PEAK_LOW: float = 0.52     # a finished sound's loudest sample lies between these two
const PEAK_HIGH: float = 0.95

## One turn of the wave channel: 32 steps of 4 bits, a round bass with a bright edge.
const STEPS: Array[int] = [8, 10, 12, 13, 14, 15, 15, 15, 15, 14, 14, 13, 12, 12, 11, 11, 10, 9, 7, 5, 4, 3, 2, 1, 0, 0, 0, 1, 2, 3, 4, 6]

## All fields of a voice and what they are when left out.
const VOICE: Dictionary = {
	"wave": "pulse", "len": 0.2, "at": 0.0, "vol": 1.0,
	"f0": 440.0, "f1": 0.0, "bend": 12.0,          # pitch runs from f0 to f1 (0 = stays); a bigger bend is faster
	"duty": 0.5, "duty1": -1.0,                    # width of the pulse at the start and at the end (-1 = stays)
	"vib_hz": 0.0, "vib": 0.0, "vib_wait": 0.0,    # turns a second, half notes, seconds before it starts
	"arp": [], "arp_hz": 50.0,                     # half notes above the pitch, one after the other
	"attack": 0.002, "decay": 0.0, "sustain": 0.0, "release": 0.01,
	"lp": 0.0, "lp1": 0.0, "hp": 0.0,              # filters in Hz; lp runs to lp1 with the same bend
	"drive": 0.0,                                  # 0 = clean, 4 = very dirty
	"seed": 0x4a35,                                # where the noise starts; another number, another breath of the same noise
}


## Adds one voice to `out`. With wrap, what runs over the end goes on at the start (for loops).
static func voice(out: PackedFloat32Array, rate: int, given: Dictionary, wrap: bool = false) -> void:
	var v := VOICE.merged(given, true)
	var size := out.size()
	var first := int(v.at * rate)
	var count := int(v.len * rate)
	if not wrap:
		count = mini(count, size - first)
	var wave: int = WAVES[v.wave]
	var dt := 1.0 / rate
	var f0: float = v.f0
	var f1: float = v.f1 if v.f1 > 0.0 else f0
	var arp: Array = v.arp
	var duty: float = v.duty
	var attack := maxf(v.attack, dt)
	var release := maxf(v.release, dt)
	var sustain: float = v.sustain if v.decay > 0.0 else 1.0
	var fall := exp(-float(v.decay) * dt)
	var body := 1.0 - sustain
	var vol: float = v.vol
	var drive: float = v.drive
	var phase := 0.0
	var step := 0.0
	var low := 0.0
	var low2 := 0.0
	var lp := 1.0
	var filtered: bool = v.lp > 0.0
	var hp_mem := 0.0
	var hp := 1.0 - exp(-TAU * float(v.hp) * dt) if v.hp > 0.0 else 0.0
	var reg: int = v.seed     # the noise register, 15 bits, never 0; the same start, the same sound
	var held := 1.0
	for i in count:
		if i % CONTROL == 0:
			var t := i * dt
			var k := exp(-float(v.bend) * t)
			var f := f1 + (f0 - f1) * k
			if not arp.is_empty():
				f *= pow(2.0, float(arp[int(t * v.arp_hz) % arp.size()]) / 12.0)
			if v.vib > 0.0 and t > v.vib_wait:
				f *= pow(2.0, sin(TAU * v.vib_hz * (t - v.vib_wait)) * v.vib * minf(1.0, (t - v.vib_wait) * 6.0) / 12.0)
			step = minf(f * dt, 1.0 if wave == NOISE else 0.45)
			if v.duty1 >= 0.0:
				duty = lerpf(v.duty, v.duty1, float(i) / count)
			if filtered:
				var cut: float = v.lp1 + (v.lp - v.lp1) * k if v.lp1 > 0.0 else v.lp
				lp = 1.0 - exp(-TAU * cut * dt)
		var s := 0.0
		if wave == PULSE:
			s = 1.0 if phase < duty else -1.0
			# Rounds both edges a little (polyBLEP), so high notes do not whistle.
			if phase < step:
				var a := phase / step
				s += a + a - a * a - 1.0
			elif phase > 1.0 - step:
				var a := (phase - 1.0) / step
				s += a * a + a + a + 1.0
			var q := phase - duty if phase >= duty else phase - duty + 1.0
			if q < step:
				var a := q / step
				s -= a + a - a * a - 1.0
			elif q > 1.0 - step:
				var a := (q - 1.0) / step
				s -= a * a + a + a + 1.0
			s -= 2.0 * duty - 1.0     # no push to one side
		elif wave == TRIANGLE:
			s = 1.0 - 4.0 * absf(fposmod(phase + 0.25, 1.0) - 0.5)
		elif wave == SAW:
			s = 2.0 * phase - 1.0
		elif wave == SINE:
			s = sin(TAU * phase)
		elif wave == WAVE:
			s = STEPS[int(phase * 32.0) & 31] / 7.5 - 1.0
		else:
			s = held
		phase += step
		if phase >= 1.0:
			phase -= 1.0
			if wave == NOISE:
				var bit := (reg ^ (reg >> 1)) & 1
				reg = (reg >> 1) | (bit << 14)
				held = (reg & 255) / 127.5 - 1.0
		if filtered:
			low += (s - low) * lp
			low2 += (low - low2) * lp
			s = low2
		if hp > 0.0:
			hp_mem += (s - hp_mem) * hp
			s -= hp_mem
		if drive > 0.0:
			s = tanh(s * (1.0 + drive))
		var e := (sustain + body) * vol
		body *= fall
		var from_start := i * dt
		if from_start < attack:
			e *= from_start / attack
		var left := (count - i) * dt
		if left < release:
			e *= left / release
		var at := first + i
		out[at % size if wrap else at] += s * e


static func silence(seconds: float, rate: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	out.resize(int(seconds * rate))
	return out


static func peak(s: PackedFloat32Array) -> float:
	var top := 0.0
	for x in s:
		top = maxf(top, absf(x))
	return top


## How loud a person hears it, roughly: the strongest 50 ms, with the lows counted less, as the ear does.
static func loudness(s: PackedFloat32Array, rate: int) -> float:
	var window := maxi(1, int(rate * 0.05))
	var k := 1.0 - exp(-TAU * 180.0 / rate)
	var mem := 0.0
	var sum := 0.0
	var best := 0.0
	var squares: PackedFloat32Array = []
	squares.resize(s.size())
	for i in s.size():
		mem += (s[i] - mem) * k
		var x := s[i] - mem * 0.8
		squares[i] = x * x
		sum += squares[i]
		if i >= window:
			sum -= squares[i - window]
		best = maxf(best, sum)
	return sqrt(best / window)


## Brings a sound to the wanted loudness with its peak in the allowed range, and makes both ends silent.
static func finish(s: PackedFloat32Array, rate: int, loud: float, squash: float = 0.0) -> PackedFloat32Array:
	var out := s.duplicate()
	var mem := 0.0
	var k := 1.0 - exp(-TAU * 25.0 / rate)
	var top := maxf(peak(out), 0.0001)
	for i in out.size():
		mem += (out[i] - mem) * k      # takes away what only pushes the speaker
		out[i] = out[i] - mem
		if squash > 0.0:
			out[i] = tanh(out[i] / top * (1.0 + squash))
	var edge := int(rate * 0.0015)
	var tail := mini(int(rate * 0.012), out.size() / 2)
	for i in edge:
		out[i] *= float(i) / edge
	for i in tail:
		out[out.size() - 1 - i] *= float(i) / tail
	top = maxf(peak(out), 0.0001)
	var gain := clampf(loud / maxf(loudness(out, rate), 0.0001), PEAK_LOW / top, PEAK_HIGH / top)
	for i in out.size():
		out[i] *= gain
	return out


## Energy at each pitch, by a Fourier sum over the first 2^order samples: [i] belongs to i * rate / 2^order Hz.
static func spectrum(s: PackedFloat32Array, order: int = 13) -> PackedFloat32Array:
	var n := 1 << order
	var re: PackedFloat32Array = []
	var im: PackedFloat32Array = []
	re.resize(n)
	im.resize(n)
	var turned: PackedInt32Array = [0]        # 0, 1, 2 ... with their bits read backwards
	for b in order:
		for k in 1 << b:
			turned.append(turned[k] | 1 << (order - 1 - b))
	for i in mini(n, s.size()):
		re[turned[i]] = s[i]
	var half := 1
	while half < n:
		for m in half:
			var c := cos(PI * m / half)
			var d := -sin(PI * m / half)
			for i in range(m, n, half * 2):
				var j := i + half
				var x := re[j] * c - im[j] * d
				var y := re[j] * d + im[j] * c
				re[j] = re[i] - x
				im[j] = im[i] - y
				re[i] += x
				im[i] += y
		half *= 2
	var out: PackedFloat32Array = []
	out.resize(n / 2)
	for i in range(1, n / 2):
		out[i] = re[i] * re[i] + im[i] * im[i]
	return out


## Energy between two pitches as a share of everything, 0..1.
static func band_share(s: PackedFloat32Array, rate: int, from_hz: float, to_hz: float, order: int = 13) -> float:
	var all := 0.0
	var part := 0.0
	var energy := spectrum(s, order)
	for i in range(1, energy.size()):
		all += energy[i]
		var hz := float(i) * rate / (1 << order)
		if hz >= from_hz and hz < to_hz:
			part += energy[i]
	return part / maxf(all, 0.000001)


## Samples to a stream. 8 bits get a little fixed noise under the last step, so quiet ends hiss instead of crackling.
static func stream(s: PackedFloat32Array, rate: int, bits: int = 16, loop: bool = false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.mix_rate = rate
	w.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
	var data: PackedByteArray = []
	data.resize(s.size() * bits / 8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in s.size():
		var x := clampf(s[i], -1.0, 1.0)
		if bits == 16:
			data.encode_s16(i * 2, roundi(x * 32767.0))
		else:
			data.encode_s8(i, clampi(roundi(x * 126.0 + rng.randf() - 0.5), -127, 127))
	w.data = data
	if loop:
		loop_whole(w)
	return w


static func loop_whole(w: AudioStreamWAV) -> void:
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = roundi(w.get_length() * w.mix_rate)


## Samples of an uncompressed stream, for tests and tools.
static func samples(w: AudioStreamWAV) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	var data := w.data
	var wide := w.format == AudioStreamWAV.FORMAT_16_BITS
	out.resize(data.size() / 2 if wide else data.size())
	for i in out.size():
		out[i] = data.decode_s16(i * 2) / 32767.0 if wide else data.decode_s8(i) / 127.0
	return out


## Writes a WAV file. A loop is written into the file too, so Godot's import sees it by itself.
static func save(w: AudioStreamWAV, path: String) -> Error:
	var error := w.save_to_wav(path)
	if error != OK or w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		return error
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() % 2 == 1:
		bytes.append(0)
	var smpl: PackedInt32Array = [0x6c706d73, 60, 0, 0, 1000000000 / w.mix_rate, 60, 0, 0, 0, 1, 0, 0, 0, w.loop_begin, w.loop_end - 1, 0, 0]
	bytes.append_array(smpl.to_byte_array())
	bytes.encode_u32(4, bytes.size() - 8)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(bytes)
	return OK

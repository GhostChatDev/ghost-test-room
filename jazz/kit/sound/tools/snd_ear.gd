class_name SndEar
extends RefCounted
## An ear for somebody who cannot hear: lays a sound of SndLayers together as the engine will, measures it and draws it.
## tools/hear.gd is the command for it.

const LEAD: float = 0.4          # s shown before the touch
static var _made: Dictionary = {}


## One entry of SndLayers.history -> its samples (rate SndParts.RATE). The touch lies LEAD seconds after the start.
static func mix(note: Dictionary, seconds: float = 2.0) -> PackedFloat32Array:
	var out := SndChip.silence(seconds, SndParts.RATE)
	for p: Dictionary in note.parts:
		var id := "%s %d" % [p.part, p.brother]
		if not _made.has(id):
			_made[id] = SndParts.render(p.part, p.brother)
		var s: PackedFloat32Array = _made[id]
		var gain := db_to_linear(p.db)
		var from: float = (LEAD + (p.start - note.touch) / 60.0) * SndParts.RATE
		for i in range(maxi(ceili(from), 0), mini(int(from + (s.size() - 1) / p.pitch), out.size())):
			var x: float = (i - from) * p.pitch
			var k := int(x)
			out[i] += lerpf(s[k], s[mini(k + 1, s.size() - 1)], x - k) * gain
	return out


## loud: as SndChip.loudness. peak and crest (peak over the loudest 50 ms) in dB. attack: ms from a tenth to the top. length: ms until
## it is 30 dB under its top. top: s where it is loudest. low, middle, high: shares of energy under 150 Hz, to 1500 Hz, above. centre: Hz.
static func facts(s: PackedFloat32Array, rate: int = SndParts.RATE) -> Dictionary:
	var block := rate / 500
	var shape: PackedFloat32Array = []
	for i in range(0, s.size() - block, block):
		var sum := 0.0
		for j in block:
			sum += s[i + j] * s[i + j]
		shape.append(sqrt(sum / block))
	var top := 0.0
	for x in shape:
		top = maxf(top, x)
	var at := Array(shape).find(top)
	var on := 0
	while shape[on] < top * 0.1:
		on += 1
	var end := shape.size() - 1
	while shape[end] < top * 0.0316:
		end -= 1
	var fine := int(on * block)
	var peak := SndChip.peak(s)
	while fine < s.size() - 1 and absf(s[fine]) < peak * 0.1:
		fine += 1
	var peak_at := fine
	for i in range(fine, mini(fine + rate / 2, s.size())):
		if absf(s[i]) > absf(s[peak_at]) * 1.02:
			peak_at = i
	var energy := SndChip.spectrum(s.slice(on * block), 14)
	var share: Array[float] = [0.0, 0.0, 0.0]
	var centre := 0.0
	var all := 0.0001
	for i in energy.size():
		var hz := float(i) * rate / (1 << 14)
		share[0 if hz < 150.0 else 1 if hz < 1500.0 else 2] += energy[i]
		centre += energy[i] * hz
		all += energy[i]
	return {"loud": SndChip.loudness(s, rate), "peak": linear_to_db(peak), "crest": linear_to_db(peak / _strongest(s, rate)), "attack": 1000.0 * (peak_at - fine) / rate,
		"length": (end - on) * 2.0, "top": at / 500.0, "low": share[0] / all, "middle": share[1] / all, "high": share[2] / all, "centre": centre / all}


static func _strongest(s: PackedFloat32Array, rate: int) -> float:
	var n := rate / 20
	var sum := 0.0
	var best := 0.0
	for i in s.size():
		sum += s[i] * s[i] - (s[i - n] * s[i - n] if i >= n else 0.0)
		best = maxf(best, sum)
	return maxf(sqrt(best / n), 0.0001)


## Above the wave, below it the pitches from 40 to 14,000 Hz (low ones at the bottom), 5 ms a column. White line: the touch.
static func picture(s: PackedFloat32Array, rate: int = SndParts.RATE) -> Image:
	var columns := s.size() * 200 / rate
	var im := Image.create_empty(columns, 180, false, Image.FORMAT_RGB8)
	im.fill(Color("0c0a14"))
	for x in columns:
		var low := 0.0
		var high := 0.0
		for i in range(x * rate / 200, mini((x + 1) * rate / 200, s.size())):
			low = minf(low, s[i])
			high = maxf(high, s[i])
		for y in range(int(30 - high * 29), int(30 - low * 29) + 1):
			im.set_pixel(x, clampi(y, 0, 59), Color("78dcc8"))
		var piece: PackedFloat32Array = []
		for i in 1024:
			var j := x * rate / 200 + i - 512
			piece.append(s[j] * (0.5 - 0.5 * cos(TAU * i / 1024.0)) if j >= 0 and j < s.size() else 0.0)
		var energy := SndChip.spectrum(piece, 10)
		for y in 116:
			var hz := 40.0 * pow(350.0, y / 116.0)
			var k := hz * 1024.0 / rate
			var e := lerpf(energy[int(k)], energy[mini(int(k) + 1, 511)], k - int(k))
			var v := clampf((linear_to_db(sqrt(e) / 256.0 + 0.0000001) + 66.0) / 60.0, 0.0, 1.0)
			im.set_pixel(x, 179 - y, Color(v, v * v * 0.9, 0.08 + 0.4 * v * (1.0 - v)))
	var touch := int(LEAD * 200)
	for y in 180:
		if y % 4 == 0 and touch < columns:
			im.set_pixel(touch, y, Color.WHITE)
	return im

extends TestKit
## The baked parts of the layers: what the code says is what the file holds, clean, as loud as planned, and no two brothers alike.


func run() -> void:
	var start := Time.get_ticks_msec()
	var bank: SndBank = load(SndParts.FILE)
	print("the parts load in %d ms" % (Time.get_ticks_msec() - start))
	check(Time.get_ticks_msec() - start < 500 and FileAccess.get_file_as_bytes(SndParts.FILE).size() < 800000, "the parts are small and there at once")
	check(bank.made_from == hash(SndParts.ALL), "parts.res was made from the table as it is now (else: make_sounds.gd -- parts)")
	check(bank.sounds.keys() == SndParts.ALL.keys(), "every part is in it")
	var wrong: Array[String] = []
	var alike: Array[String] = []
	for id: String in SndParts.ALL:
		var one: Array[PackedFloat32Array] = []
		for i in SndParts.kin(id):
			var s := SndParts.render(id, i)
			one.append(s)
			var gain := db_to_linear(bank.levels[id][i])
			if absf(linear_to_db(SndChip.loudness(s, SndParts.RATE) * gain / SndParts.ALL[id].loud)) > 1.5:
				wrong.append("%s %d is %.1f dB off" % [id, i, linear_to_db(SndChip.loudness(s, SndParts.RATE) * gain / SndParts.ALL[id].loud)])
			if SndChip.peak(s) > 0.96 or absf(s[0]) > 0.01 or absf(s[-1]) > 0.01:
				wrong.append("%s %d: peak %.2f, ends %.3f %.3f" % [id, i, SndChip.peak(s), s[0], s[-1]])
			if bank.sounds[id].size() != SndParts.kin(id) or absf(bank.sounds[id][i].get_length() - SndParts.ALL[id].len) > 0.002:
				wrong.append("%s %d is not as long as told" % [id, i])
		for i in one.size() - 1:
			if _same(one[i], one[i + 1]) > 0.97:
				alike.append("%s %d and %d: %.3f" % [id, i, i + 1, _same(one[i], one[i + 1])])
	check(wrong.is_empty(), "loudness, ends and length of all of them %s" % [wrong])
	check(alike.is_empty(), "brothers of a part are not the same sound %s" % [alike])
	for id: String in ["crack_4", "body_3", "on_metal_2", "foot_wet"]:
		var like := _same(_unpacked(bank.sounds[id][1]), SndParts.render(id, 1))
		check(like > 0.97, "%s: packed and unpacked it is still the same sound: %.3f" % [id, like])


## 1 = the same shape, 0 = nothing in common.
func _same(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var x := 0.0
	var y := 0.0
	var z := 0.0
	for i in mini(a.size(), b.size()):
		x += a[i] * b[i]
		y += a[i] * a[i]
		z += b[i] * b[i]
	return x / sqrt(y * z)


## What the engine makes of a packed stream, at its own rate.
func _unpacked(w: AudioStreamWAV) -> PackedFloat32Array:
	var p := w.instantiate_playback()
	p.start(0.0)
	var out: PackedFloat32Array = []
	var ratio := w.mix_rate / AudioServer.get_mix_rate()
	var mixed := p.mix_audio(1.0, int(w.get_length() * AudioServer.get_mix_rate()) - 64)
	for i in int(mixed.size() * ratio) - 8:
		var x := (i + 2.0) / ratio                # the engine is 2 samples late
		out.append(lerpf(mixed[int(x)].x, mixed[mini(int(x) + 1, mixed.size() - 1)].x, x - int(x)))
	return out

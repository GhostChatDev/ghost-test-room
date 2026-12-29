extends SceneTree
## Writes down how a tune of SndBand sounds in a game, as WAV files. The engine itself mixes them, so they are what a player hears.
##   godot --headless --fixed-fps 60 -s kit/sound/tools/hear_band.gd -- held_moon out=/tmp/hear
## calm, fight, after: the whole loop with the heat at 0, at 1, and in the mood "after". scene: a fight of 54 s with a hero and a foe made of nothing but
## their events: walk, warning, combos, a wound, the twelve blows, the stop, the calm afterwards. Prints how far the blows stand over the music.

const RATE: int = 44100
const HITS: Dictionary = {0: [1, 1, 2], 1: [1, 2, 3], 2: [1, 1, 2, 2, 3], 3: [1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4]}


class Doll extends Node:
	signal moved(what: String, how: Dictionary)


var _out: String = OS.get_user_data_dir().path_join("hear")
var _music: PackedFloat32Array = []
var _sounds: PackedFloat32Array = []
var _hero := Doll.new()
var _foe := Doll.new()
var _plan: Dictionary = {}                 # step -> [[who, what, how], ...]


func _initialize() -> void:
	var id := "held_moon"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): _out = a.substr(4)
		else: id = a
	DirAccess.make_dir_recursive_absolute(_out)
	SndBand.follow = false
	SndBand.keep = 100000
	SndLayers.keep = 100000
	for kind: Array in [["calm", 0.0, ""], ["fight", 1.0, ""], ["after", 0.0, "after"]]:
		SndBand.start(id)
		SndBand.heat(kind[1])
		SndBand.mood(kind[2])
		SndBand._me._decide()
		SndBand._me.gains = SndBand._me._want.duplicate()
		await _play(SndBand._me.tune.length)
		_save(kind[0], _music)
	SndLayers._get_me()._rng.seed = 7
	root.add_child(_hero)
	root.add_child(_foe)
	SndLayers.listen(_hero, {"blade": "edge", "ground": "wet"})
	SndLayers.listen(_foe, {"as": "foe", "material": "stone", "size": 1.4})
	SndBand.start(id)
	SndBand.listen(_hero)
	_scene()
	await _play(54 * 60)
	_save("scene_music", _music)
	_save("scene_sounds", _sounds)
	_save("scene", _together())
	print("written to ", _out)
	quit()


func _on(step: int, who: Doll, what: String, how: Dictionary = {}) -> void:
	_plan.get_or_add(step, []).append([who, what, how])


## Walks in, meets the foe, three combos, is hurt once, then the twelve blows.
func _scene() -> void:
	for i in 20:
		_on(130 + i * 17, _hero, "step", {"foot": i % 2, "speed": 2.0})
	_on(480, _foe, "warn", {"type": "slam", "startup": 45})
	_on(500, _hero, "jump", {"kind": "ground"})
	_on(526, _foe, "swing", {"type": "slam"})
	_on(540, _hero, "land", {"speed": 6.0, "weight": 2})
	_combo(570, 0)
	_combo(780, 1)
	_on(900, _foe, "warn", {"type": "sweep", "startup": 30})
	_on(930, _foe, "swing", {"type": "sweep"})
	_on(932, _hero, "hurt", {"damage": 2})
	_on(990, _hero, "dash", {"kind": "dash"})
	_combo(1020, 2)
	_combo(1260, 1)
	_combo(1500, 2)
	_combo(1740, 3)
	for i in 24:
		_on(2300 + i * 19, _hero, "step", {"foot": i % 2, "speed": 2.0})


func _combo(from: int, which: int) -> void:
	var at := from
	for i: int in HITS[which].size():
		var w: int = HITS[which][i]
		_on(at, _hero, "wind", {"move": "blow %d" % i, "weight": w, "startup": 4 + w})
		_on(at + 4 + w, _hero, "swing", {"move": "blow %d" % i, "weight": w})
		_on(at + 5 + w, _hero, "hit", {"move": "blow %d" % i, "weight": w, "result": "hit", "other": _foe, "combo": i + 1})
		at += 15 + 3 * w + (6 if which == 3 and i > 7 else 0)


func _play(steps: int) -> void:
	SndLayers.history.clear()
	await physics_frame
	var band := SndBand._me
	band.set_physics_process(false)
	SndBand.history.clear()
	var loops := band.stream.instantiate_playback()
	loops.start(0.0)
	_music = SndChip.silence(steps / 60.0 + 3.0, RATE)
	_sounds = _music.duplicate()
	var begin := Engine.get_physics_frames()
	var before := 1.0
	for step in steps:
		var silent := band._silent
		for e: Array in _plan.get(step, []):
			e[0].moved.emit(e[1], e[2])
			if e[1] == "hit" and e[2].combo == 12:
				SndBand.finale()
		var mixed := loops.mix_audio(1.0, RATE / 60)
		for i in mixed.size():
			_music[step * RATE / 60 + i] = mixed[i].x * lerpf(before, band.level, float(i) / mixed.size())
		before = band.level
		band.tick()
		if silent >= 0 and band._silent < 0:
			loops.start(band.at / 60.0)
			before = 1.0
		await physics_frame
	for n in SndBand.history:
		_lay(_music, n.sound, n.clock / 60.0, n.db, n.pitch)
	for note in SndLayers.history:
		for p: Dictionary in note.parts:
			_lay(_sounds, p.stream, (p.start - begin) / 60.0, p.db, p.pitch)
	for i in _music.size():
		_music[i] *= db_to_linear(SndBand.DB)


func _lay(out: PackedFloat32Array, sound: AudioStreamWAV, at: float, db: float, pitch: float) -> void:
	var p := sound.instantiate_playback()
	p.start(0.0)
	var from := roundi(at * RATE)
	var mixed := p.mix_audio(pitch, mini(int(sound.get_length() / pitch * RATE), out.size() - from))
	var gain := db_to_linear(db)
	for i in range(maxi(-from, 0), mixed.size()):
		out[from + i] += mixed[i].x * gain


func _together() -> PackedFloat32Array:
	var out := _music.duplicate()
	for i in out.size():
		out[i] += _sounds[i]
	var block := RATE / 200
	var gains: PackedFloat32Array = [1.0]
	for from in range(0, out.size(), block):               # the limiter on the bus Master, that SndLayers puts there
		gains.append(minf(0.96 / maxf(SndChip.peak(out.slice(from, from + block)), 0.01), minf(gains[-1] + 0.05, 1.0)))
	gains.append(1.0)
	for i in out.size():
		var k := i / block
		out[i] *= minf(gains[k + 1], lerpf(gains[k + 1], gains[mini(k + 2, gains.size() - 1)], float(i % block) / block))
	return out


func _save(name_: String, s: PackedFloat32Array) -> void:
	print("%-14s %5.1f s  peak %5.1f dB  loudness %5.1f dB" % [name_, s.size() / float(RATE), linear_to_db(SndChip.peak(s)), linear_to_db(SndChip.loudness(s, RATE))])
	SndChip.stream(s, RATE).save_to_wav(_out.path_join(name_ + ".wav"))

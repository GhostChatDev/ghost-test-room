class_name SndBand
extends Node
## Music that reacts: one tune in layers that run in step, mixed by the game while it plays. The clock tells steps, 60 a second.
##   SndBand.start("held_moon")        a tune of SndBank.BANDS, or the path of your own ("res://game/my_tune.res"; make_sounds.gd makes it from text)
##   SndBand.heat(0.6)                 0 calm .. 1 the whole fight: layers come and go on the next bar
##   SndBand.listen(hero)              its blows play the phrase, note by note, and raise the heat by themselves; it cools down in COOL s
##   SndBand.note(7)                   the 7th note of the phrase, now, fitted to the chord that runs
##   SndBand.sting("seen")             a call, on the next beat, in the chord of that beat
##   SndBand.finale()                  the signature blow: everything stops, the shot "finale" sounds alone, and at least 2 s later the
##                                     music comes back on a bar line, in the mood "after"
##   SndBand.to_beat(22) == 0          what begins now and takes 22 steps ends on a beat: let stones fall, doors shut, lamps go on in time
##   SndBand.halt(1.5)   SndBand.mood("after")   SndBand.duck(-6.0, 20)   SndBand.stop(0.5)
## The band follows what is heard, so no rule of a game may ask it for anything (but see to_beat).

const DB: float = -5.0           # beside the effects, as SndBox.MUSIC_DB
const COME: int = 4              # steps a layer needs to come in; it begins so early that it is whole on the bar line
const GO: int = 30               # steps to go away, from the bar line on
const COOL: float = 14.0         # s until the heat of a blow is gone
const BLOW: Array[float] = [0.0, 0.10, 0.14, 0.20, 0.30]     # heat a blow of weight 1..4 brings

static var follow: bool = true   # keeps the clock at the place that is really heard; off for tests that run faster than time
static var history: Array[Dictionary] = []     # the last `keep` notes, for tests and tools: {clock, at, voice, midi, sound, db, pitch}
static var keep: int = 40
static var _me: SndBand

var tune: Dictionary = {}        # SndBank.about: beat, bar, length in steps, layers, chords, phrase
var clock: int = 0               # steps since the start
var at: int = 0                  # step in the tune
var gains: Dictionary = {}       # layer -> 0..1, what it has now
var level: float = 1.0           # of all layers: 0 in a halt, less when ducked
var stream: AudioStreamSynchronized
var _bank: SndBank
var _want: Dictionary = {}
var _heat: float = 0.0
var _glow: float = 0.0           # heat from blows
var _mood: String = ""
var _silent: int = -1            # clock before which nothing plays; -1 = it plays
var _duck: Array = [0.0, 0]      # dB, steps left
var _waiting: Array[Dictionary] = []           # notes of a call: {clock, voice, midi, vol}
var _top: Array[int] = [0, 0]    # which note of the phrase was the last, and its midi: the next one lies above it
var _off: float = 0.0            # steps the clock is behind what is heard
var _loops: AudioStreamPlayer
var _notes: AudioStreamPlayer


static func start(id: String) -> void:
	SndBox.stop_music(0.3)         # the band before too
	_me = SndBand.new()
	_me.name = "SndBand"
	_me._load(id if "/" in id else SndBank.BANDS + id + ".res")
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_me)


static func on() -> bool:
	return is_instance_valid(_me)


static func stop(fade: float = 0.5) -> void:
	if on():
		_me._leave(fade)
	_me = null


static func heat(value: float) -> void:
	if on():
		_me._heat = clampf(value, 0.0, 1.0)


static func mood(name_: String) -> void:
	if on():
		_me._mood = name_


static func note(n: int, weight: int = 2) -> void:
	if on() and not _me.tune.phrase.is_empty():
		_me._climb(n, weight)


static func sting(id: String) -> void:
	if on():
		_me._call(id)


static func duck(db: float = -6.0, steps: int = 20) -> void:
	if on():
		_me._duck = [db, steps]


## Steps from `ahead` steps from now to the next beat; 0: it is on one. Always 0 without music, so nobody waits for it. It goes with
## what is heard, so it is not for games that are played over the net or again from a record.
static func to_beat(ahead: int = 0) -> int:
	return posmod(-(_me.at + ahead), int(_me.tune.beat)) if on() and _me._silent < 0 else 0


## Silence now, for at least `seconds`; then the music comes back on the next bar line, in the mood `then` if it is named.
static func halt(seconds: float = 2.0, then: String = "") -> void:
	if on():
		_me._halt(seconds, then)


static func finale(seconds: float = 2.0, then: String = "after") -> void:
	if on():
		_me._halt(seconds, then)
		_me._glow = 0.0
		_me._play("finale", 0, _me._bank.sounds.finale[0], 0.0, 1.0)


static func listen(actor: Node) -> void:
	if not actor.has_signal("moved"):
		push_error("SndBand: %s has no signal moved(what, how)" % actor)
		return
	actor.connect("moved", func(what: String, how: Dictionary) -> void:
		if on():
			_me._hear(what, how))


func _hear(what: String, how: Dictionary) -> void:
	if what == "hit" and how.get("result", "hit") == "hit":
		var weight: int = clampi(how.get("weight", 2), 1, 4)
		_glow = minf(maxf(_glow, 0.35) + BLOW[weight], 1.0)
		_climb(maxi(how.get("combo", 1), 1), weight)
		if weight >= 3:
			_duck = [-4.0 if weight == 3 else -8.0, 10 * weight - 20]
	elif what == "hurt":
		_glow = maxf(_glow, 0.6)
		_duck = [-5.0, 14]


func _load(path: String) -> void:
	_bank = load(path)
	tune = _bank.about
	stream = AudioStreamSynchronized.new()
	stream.stream_count = tune.layers.size()
	for i: int in tune.layers.size():
		var id: String = tune.layers[i].name
		stream.set_sync_stream(i, _bank.sounds[id][0])
		gains[id] = 0.0
	_decide()
	gains = _want.duplicate()
	_mix()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if SndBox.silent():
		return
	SndBox._make_buses()
	_loops = AudioStreamPlayer.new()
	_loops.stream = stream
	_notes = AudioStreamPlayer.new()
	_notes.stream = AudioStreamPolyphonic.new()
	_notes.stream.polyphony = 12
	for p: AudioStreamPlayer in [_loops, _notes]:
		p.bus = "Music"
		p.volume_db = DB
		add_child(p)
		p.play()


func _physics_process(_delta: float) -> void:
	for i in _due():
		tick()


## 1 step a step, but 0 or 2 when the clock has lost the music: the loudspeaker does not wait for a slow picture.
func _due() -> int:
	if not follow or _loops == null or not _loops.playing or _silent >= 0:
		return 1
	var heard := (_loops.get_playback_position() + AudioServer.get_time_since_last_mix()) * 60.0
	return catch_up(heard)


func catch_up(heard: float) -> int:
	var away := wrapf(heard - at - 1.0, -tune.length / 2.0, tune.length / 2.0)
	_off = away if absf(away) > 30.0 else lerpf(_off, away, 0.1)      # one late picture is no reason
	if absf(_off) < 1.0:
		return 1
	var more := clampi(roundi(_off), -1, tune.bar)
	_off -= more
	return 1 + more


## One step of the band. Everything that happens on a beat or a bar line is decided here.
func tick() -> void:
	clock += 1
	at = (at + 1) % int(tune.length)
	_glow = maxf(_glow - 1.0 / (COOL * 60.0), 0.0)
	var in_bar: int = at % int(tune.bar)
	if in_bar == int(tune.bar) - COME:
		_decide()
	if in_bar == 0 and _silent >= 0 and clock >= _silent:
		_come_back()
	for id: String in gains:
		if _want[id] > gains[id]:
			gains[id] = move_toward(gains[id], _want[id], 1.0 / COME)
		elif in_bar > 0 and in_bar <= GO + 1:                     # what goes away dies in the first beat of the new bar
			gains[id] = move_toward(gains[id], _want[id], 1.0 / GO)
	for n in _waiting.filter(func(w: Dictionary) -> bool: return w.clock <= clock):
		_waiting.erase(n)
		_sound(n.voice, fit(n.midi, 0, true), n.vol)
	_duck[1] = maxi(_duck[1] - 1, 0)
	var goal := 0.0 if _silent >= 0 else db_to_linear(_duck[0]) if _duck[1] > 0 else 1.0
	level = move_toward(level, goal, 0.34 if goal < level else 0.04)       # down in 3 steps, up in half a second
	_mix()


## Which layers the coming bar has.
func _decide() -> void:
	var h := maxf(_heat, _glow)
	for l: Dictionary in tune.layers:
		_want[l.name] = 0.0 if not l["in"] in [_mood, "all"] else 1.0 if l.full <= 0.0 else clampf((h - l.from) / maxf(l.full - l.from, 0.01), 0.0, 1.0)


func _mix() -> void:
	for i: int in tune.layers.size():
		stream.set_sync_stream_volume(i, maxf(linear_to_db(gains[tune.layers[i].name]), -60.0) + tune.layers[i].db)
	if _loops != null:
		_loops.volume_db = DB + maxf(linear_to_db(level), -60.0)          # the engine glides from one volume of a player to the next


func _halt(seconds: float, then: String) -> void:
	_silent = clock + int(seconds * 60.0)
	_waiting.clear()
	if then != "":
		_mood = then


func _come_back() -> void:
	_silent = -1
	level = 1.0
	at = (int(tune.moods.get(_mood, 0)) - 1) * int(tune.bar) if tune.moods.has(_mood) else at
	_decide()
	gains = _want.duplicate()
	if _loops != null:
		_loops.play(at / 60.0)


func _leave(fade: float) -> void:
	set_physics_process(false)
	history.clear()
	if not is_inside_tree() or _loops == null:
		queue_free()
		return
	var t := create_tween()
	t.tween_property(_loops, "volume_db", -60.0, maxf(fade, 0.01))
	t.tween_callback(queue_free)


## The midi numbers of the chord that runs at a step of the tune.
func chord(step: int) -> Array:
	var found: Array = []
	for c: Array in tune.chords:
		if c[0] <= step:
			found = c[1]
	return found


## The nearest note above `over` that fits the running chord: one of the chord, or (not `strict`) one of the phrase that does not rub
## against it: half a note over a tone of the chord, or beside one that the key does not have.
func fit(midi: int, over: int = 0, strict: bool = false) -> int:
	var tones := chord(at).map(func(m: int) -> int: return m % 12)
	var key: Array = tune.phrase.notes.map(func(n: Array) -> int: return n[1] % 12)
	for by in [0, 1, -1, 2, -2, 3, -3, 4, 5, 6, 7, 8, 9, 10, 11, 12]:
		var m: int = midi + by
		var own := m % 12
		var above := (own + 1) % 12
		if m > over and (own in tones or (not strict and own in key and not (own + 11) % 12 in tones and not (above in tones and not above in key))):
			return m
	return midi


func _climb(n: int, weight: int) -> void:
	var notes: Array = tune.phrase.notes
	var i := (n - 1) % notes.size()
	_top = [i, fit(notes[i][1], _top[1] if i == _top[0] + 1 else 0)]
	_sound(tune.phrase.voice, _top[1], 0.7 + 0.1 * weight)


func _call(id: String) -> void:
	var beat: int = tune.beat
	var from := clock + beat - at % beat
	for n: Array in tune.stings[id].notes:
		_waiting.append({"clock": from + n[0], "voice": tune.stings[id].voice, "midi": n[1], "vol": n[2]})


func _sound(voice: String, midi: int, vol: float) -> void:
	var made: Array = _bank.sounds["note " + voice]
	var i := clampi(roundi((midi - tune.notes[voice]) / 3.0), 0, made.size() - 1)
	_play(voice, midi, made[i], linear_to_db(vol) + _bank.levels["note " + voice][i], pow(2.0, (midi - tune.notes[voice] - i * 3) / 12.0))


func _play(voice: String, midi: int, sound: AudioStream, db: float, pitch: float) -> void:
	history.append({"clock": clock, "at": at, "voice": voice, "midi": midi, "sound": sound, "db": db, "pitch": pitch})
	if history.size() > keep:
		history.pop_front()
	if _notes != null:
		_notes.get_stream_playback().play_stream(sound, 0.0, db, pitch)

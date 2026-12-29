class_name GameDelay
extends Node
## How late this device's sound is heard: before the fight, press UP and tap guard on each of CLICKS clicks. The middle of the taps is
## kept for the next time; without them the engine's own figure counts (on the web it often says 0, so tap).

const CLICKS: int = 8
const MOST: int = 23                   # steps: the longest delay it can learn
const EARLY: int = 6                   # steps before a click that a tap still belongs to it

var room: GameRoom
var lag: int = 0                       # steps
var tapping: bool = false
var _t: int = 0
var _off: Array[int] = []
var _held: bool = true
var _done: int = 0                     # steps the result still shows


func _ready() -> void:
	lag = clampi(roundi(AudioServer.get_output_latency() * 60.0), 0, MOST)
	var file := ConfigFile.new()
	if file.load(_file()) == OK:
		lag = file.get_value("sound", "lag", lag)


func _file() -> String:
	return GameMain.settings_file + ".delay"


func says() -> String:
	if tapping:
		return "TAP GUARD ON EACH CLICK %d/%d" % [_off.size(), CLICKS]
	return "SOUND DELAY %d MS" % roundi(lag * 1000.0 / 60.0) if _done > 0 else "UP: TAP THE BEAT"


func _physics_process(_delta: float) -> void:
	var hero := room.hero
	_done = maxi(_done - 1, 0)
	var guard := hero.held & ActInput.SPECIAL != 0
	var tapped := guard and not _held
	_held = guard
	if not tapping:
		var still := hero.held & (ActInput.LEFT | ActInput.RIGHT) == 0 and absf(hero.vel.x) < 0.5
		if room.teaches and room.boss.st == "sleep" and hero.on_floor and still and hero.held & ActInput.UP != 0 and _done == 0:
			tapping = true
			_t = 0
			_off.clear()
			SndBand.stop(0.2)
		return
	_t += 1
	if hero.held & (ActInput.LEFT | ActInput.RIGHT) != 0:      # walking on: not wanted now
		tapping = false
		SndBand.start("res://game/tune.res")
		return
	var beat: int = room.boss.beat
	if _t % beat == 0:
		SndBox.play("step", null, 0.0)
	if tapped and _t > beat / 2:
		_off.append(posmod(_t + EARLY, beat) - EARLY)
	if _off.size() >= CLICKS or _t > beat * (CLICKS + 6):
		tapping = false
		_done = 180
		if _off.size() >= CLICKS / 2:
			_off.sort()
			lag = clampi(_off[_off.size() / 2], 0, MOST)
			var file := ConfigFile.new()
			file.set_value("sound", "lag", lag)
			file.save(_file())

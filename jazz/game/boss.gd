class_name GameBoss
extends ActFoe
## The jazz musician, still as gray boxes. It plays by game/chart.json: every attack lands on its beat, after a warning of its own shape.
##   blow    lifts the horn high, then a blast at the height of his chest: guard in the last moment
##   stomp   squats wide, then a wave runs along the floor: jump it
##   sweep   leans far back, then cuts close before it: guard, or be out of reach
## A blow turned away with a tap in the last moment throws it off the beat (a guard only held just blocks): for OPEN beats it stands open and every hit counts. Otherwise hits hardly hurt it.

signal turned

const CHART: String = "res://game/chart.json"
const OPEN: float = 3.0                # beats it stands open after a blow turned away
const GUARDED: float = 0.1             # part of a hit that gets through while it is not open
const HP: int = 240
const NEAR: float = 190.0              # px: farther than this it walks after the hero, so that its warnings are seen
const SEEN: float = 250.0              # px: it begins no attack from farther off than this
const WALK: float = 1.8                # px a step
const TURNS: int = 5                   # steps before it lands until which it still turns after the hero
const HEAT: Array[float] = [0.2, 0.55, 1.0]      # the three strengths of the music, one for each part
const MOVES: Dictionary = {
	"blow": {"box": Rect2i(-44, -96, 294, 72), "damage": 3, "steps": 6, "guard": true},
	"stomp": {"box": Rect2i(0, -26, 34, 26), "damage": 3, "steps": 26, "guard": false, "runs": 13.0},
	"sweep": {"box": Rect2i(-44, -84, 174, 70), "damage": 4, "steps": 8, "guard": true},
}

var chart: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CHART))
var beat: int = 30                     # steps
var clock: int = 0                     # steps since it woke
var lag: int = 0                       # steps by which the sound is heard late (delay.gd): it lands that much later, with what is heard
var part_at: int = 0                   # which part of the chart
var coming: Array[Dictionary] = []     # {at: step it lands, move, warn: steps}
var now: Dictionary = {}               # the attack that runs: an entry of coming
var open: int = 0                      # steps it still stands open
var _done: Dictionary = {}
var _rest: float = 0.0
var _next_bar: int = 0
var _bar_start: int = 0
var _in_time: bool = false              # this step a blow of it was turned away by a tap, not by a held guard


func _init() -> void:
	super()
	setup("boss", REST.merged({"size": Vector2i(56, 132), "hp": HP, "weight": 0.0, "poise": 100000, "touch": false, "sight": 100000, "dead_steps": 100, "material": "iron"}, true))
	beat = roundi(3600.0 / chart.bpm)
	painter = _boxes


## The sound of its warnings, swings and hurts.
func tell_heard() -> void:
	SndLayers.listen(self, {"as": "foe"})


## It sleeps until the hero has come near.
func wake() -> void:
	if st == "sleep":
		go("move")
		clock = 0
		_bar_start = int(chart.beats_per_bar) * beat
		_fill()
		if target() != null and not target().parried.is_connected(_on_parried):
			target().parried.connect(_on_parried)


func _on_parried(attacker: Node) -> void:
	if attacker == self:
		_in_time = true


## The next bar of attacks. It listens to the music first: after a freeze or a pause its bar is set on the beat that is heard.
func _fill() -> void:
	if SndBand.on():
		var off := posmod(clock + SndBand.to_beat(0) + lag - _bar_start, beat)
		_bar_start += off if off <= beat / 2 else off - beat
		SndBand.heat(HEAT[part_at])
	var bars: Array = chart.phases[part_at].bars
	for entry: Array in bars[_next_bar % bars.size()]:
		coming.append({"at": _bar_start + roundi((float(entry[0]) - 1.0) * beat), "move": entry[1], "warn": roundi(float(chart.phases[part_at].warn) * beat)})
	_next_bar += 1
	_bar_start += int(chart.beats_per_bar) * beat


## Its count goes on while a hit freezes the game, as the music does.
func _physics_process(delta: float) -> void:
	if st != "sleep" and st != "dead":
		clock += 1
	super(delta)


func _think() -> void:
	if st == "sleep":
		return
	if st == "dead":
		super()
		return
	if target() != null and open == 0 and now.is_empty():
		face_target()
	if open > 0:
		open -= 1
		return
	if coming.size() < 2:
		_fill()
	if now.is_empty():
		while coming.size() > 0 and coming[0].at - clock < mini(int(coming[0].warn), beat):      # too late for a fair warning
			coming.pop_front()
		var away: float = target_feet().x - position.x
		vel.x = signf(away) * WALK if absf(away) > NEAR else 0.0
		fall_and_move()
		if coming.size() > 0 and clock >= coming[0].at - coming[0].warn and absf(away) <= SEEN:
			now = coming.pop_front()
			_done = {}
			pattern = {"type": "strike", "warn": now.at - clock}      # the kit draws its mark over the head by this
			go("warn")
			tell("warn", {"type": now.move, "startup": now.at - clock})
		return
	var since: int = clock - int(now.at)
	if since < 0:
		if -since > TURNS:
			face_target()
		return
	var move: Dictionary = MOVES[now.move]
	if st == "warn":
		st = "attack"
		tell("swing", {"type": now.move})
	var answers := ActBox.strike(ActBox.FOE, box_now(), {"name": now.move, "damage": move.damage, "dir": facing, "from": self, "weight": ActWeight.HEAVY, "pierces_guard": not move.guard, "kind": "blow"}, _done)
	var thrown := _in_time
	_in_time = false
	if thrown and not answers.is_empty():
		_thrown_off()
	elif since >= int(move.steps):
		now = {}
		st = "move"


## Where the attack is in this step.
func box_now() -> Rect2i:
	if now.is_empty() or clock < now.at:
		return Rect2i()
	var move: Dictionary = MOVES[now.move]
	var r: Rect2i = ActAttack.turned(move.box, position, facing)
	r.position.x += roundi(facing * float(move.get("runs", 0.0)) * (clock - int(now.at)))
	return r


func _thrown_off() -> void:
	now = {}
	coming.clear()
	open = roundi(OPEN * beat)
	st = "dizzy"
	_bar_start = clock + open + beat      # it finds the beat again (_fill)
	turned.emit()
	ActStep.freeze(8)
	ActJuice.shake(0.4)


func take(hit: Dictionary) -> String:
	if st == "sleep" or st == "dead" or _rest > 0.0:
		return "miss"
	var damage := float(hit.get("damage", 1)) * (1.0 if open > 0 else GUARDED)
	hp = maxi(hp - maxi(roundi(damage), 1 if open > 0 else 0), 0)
	_flash = 4
	if open > 0 or now.is_empty() or now.at - clock > 12:      # a freeze just before would carry its blow off the beat
		ActStep.freeze(maxi(ActWeight.freeze(ActWeight.of(hit.get("weight", 1))), 3))
	if hp <= 0:
		now = {}
		coming.clear()
		open = 0
		hurt.on = false
		go("dead")
		died.emit(self)
	elif part_at + 1 < chart.phases.size() and hp <= float(chart.phases[part_at + 1].from) * HP:
		part_at += 1
		_next_bar = 0
		now = {}
		coming.clear()
		open = 0
		st = "move"
		_bar_start = clock + int(chart.beats_per_bar) * beat
		SndBand.heat(HEAT[part_at])
		ActStep.freeze(20)
		ActJuice.shake(0.6)
	was_hit.emit(int(damage), "hit" if open > 0 else "block")
	return "hit" if open > 0 else "block"


## What it does, for the sound and the eye: it has no patterns of kit action, only its chart.
func state() -> Dictionary:
	return {"clip": "idle", "phase": {"warn": "startup", "attack": "active"}.get(st, "loop"), "t": 0.0, "attack": now.get("move", "")}


## Gray boxes: each warning has a shape of its own, the box of the attack is shown while it can hurt.
func _boxes(_body: ActBody, _state: Dictionary) -> void:
	var gray := Color("#9aa0ac") if open == 0 else Color("#e8d46a")
	if _flash > 0:
		gray = Color.WHITE
	var f := float(facing)
	var w: String = now.get("move", "") if st == "warn" else ""
	var near := clampf(1.0 - float(now.get("at", 0) - clock) / maxf(now.get("warn", 1), 1.0), 0.0, 1.0) if w != "" else 0.0
	match w:
		"blow":                                   # tall and thin, the horn straight up
			draw_rect(Rect2(-18, -132, 36, 132), gray)
			draw_rect(Rect2(f * 6 - 5, -132 - 56 * near - 4, 10, 56 * near + 4), gray.darkened(0.3))
		"stomp":                                  # low and wide, one foot up
			draw_rect(Rect2(-48, -80, 96, 80), gray)
			draw_rect(Rect2(f * 34 - 16, -10 - 34 * near, 32, 14), gray.darkened(0.3))
		"sweep":                                  # leant far back, the horn behind
			draw_colored_polygon([Vector2(-24, 0), Vector2(24, 0), Vector2(24 - f * 56 * near, -122), Vector2(-24 - f * 56 * near, -122)], gray)
			draw_rect(Rect2(-f * (30 + 80 * near) - 8 * f, -96, 56, 12) if f > 0 else Rect2(30 + 80 * near - 48, -96, 56, 12), gray.darkened(0.3))
		_:
			draw_rect(Rect2(-28, -132 + (40 if open > 0 else 0), 56, 132 - (40 if open > 0 else 0)), gray)
	if w != "":                                   # it fills from below until the beat
		draw_rect(Rect2(-30, -4, 60 * near, 4), Color("#ff6a4d"))
	draw_rect(Rect2(-3 + f * 14, -118 + (40 if open > 0 else 0), 6, 6), Color("#1c0e24"))
	if st != "sleep" and st != "dead":             # what is left of it
		draw_rect(Rect2(-40, -200, 80, 6), Color("#1c0e24"))
		draw_rect(Rect2(-39, -199, 78.0 * hp / HP, 4), Color("#ff6a4d"))
	var box_ := box_now()
	if box_.has_area():
		draw_rect(Rect2(Vector2(box_.position) - position, box_.size), Color(1.0, 0.9, 0.6, 0.75))

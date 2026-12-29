class_name ActStep
extends RefCounted
## The shared clock of the action kit. A hard hit stops everyone for a few steps; nobody owns the stop.
## Every actor starts its _physics_process with:  if not ActStep.running(): return
## A freeze asked for in step F stops steps F+1 .. F+n, so the order of the nodes never matters.

const FREEZE_MAX: int = 30     # steps; one hit can never stop the game for longer

static var _from: int = -1     # physics step in which the freeze was asked for
static var _until: int = -1    # last frozen physics step
static var _slow_from: int = -1
static var _slow: PackedByteArray = []   # for each step of the slow motion: 1 it runs, 0 it waits


## Stops every actor for `steps` steps, from the next step on. Two hits in one step do not add up: the longer one counts.
static func freeze(steps: int) -> void:
	var now := Engine.get_physics_frames()
	if steps <= 0:
		return
	if now > _until:
		_from = now
	_until = maxi(_until, now + mini(steps, FREEZE_MAX))


## Slow motion for `steps` steps, for the last hit on a boss. `speed` 0..1: at 0.35 a good third of the steps run, evenly.
## It comes in within 3 steps and lets go over 12, so the game does not jump back to full speed. Steps stay whole: nothing in the rules changes.
## Old calls named every n-th step: slow(50, 3). They run as they did, without the ease.
static func slow(steps: int, speed: float = 0.33) -> void:
	_slow_from = Engine.get_physics_frames()
	_slow = []
	if speed == 1.0:
		return
	var ease_ := speed < 1.0
	var low := maxf(speed, 0.05) if ease_ else 1.0 / speed
	var into := mini(steps / 8, 3) if ease_ else 0
	var out := mini(steps / 4, 12) if ease_ else 0
	var way := 0.0
	for i in steps:
		var k := 1.0
		if i < into:
			k = smoothstep(0.0, 1.0, (i + 0.5) / into)
		elif i >= steps - out:
			k = smoothstep(0.0, 1.0, (steps - i - 0.5) / out)
		var before := int(way + 0.001)
		way += lerpf(1.0, low, k)
		_slow.append(int(int(way + 0.001) > before))


static func running() -> bool:
	var now := Engine.get_physics_frames()
	if now > _from and now <= _until:
		return false
	var i := now - _slow_from - 1
	return i < 0 or i >= _slow.size() or _slow[i] == 1


## Frozen steps still to come.
static func left() -> int:
	return maxi(_until - Engine.get_physics_frames(), 0)


static func reset() -> void:
	_from = -1
	_until = -1
	_slow = []

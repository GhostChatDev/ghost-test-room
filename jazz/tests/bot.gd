class_name GameBot
extends RefCounted
## Fights the musician with the buttons of a player: walks up to it, guards just before a blow lands, jumps the wave, and strikes while it stands open.
## `late`: steps of the warning until it understands which attack comes; `spread`: by how many steps its tap comes too early or too late
## (`test playtest` sets both, for a new, a usual and a good player).

const LEAD: int = 4                    # steps before the blow lands at which the guard is tapped

var room: GameRoom
var late: int = 14
var spread: int = 4
var seen: Dictionary = {}
var steps: int = 0
var marks: Array[Vector2] = []
var at: int = 0
var _dice := RandomNumberGenerator.new()
var _off: int = 0                      # this attack: how far its tap is off
var _attack: int = -1                  # which attack that was chosen for


func _init(of: GameRoom, number: int = 1) -> void:
	room = of
	_dice.seed = number
	marks = [room.goal]


func think() -> int:
	var hero := room.hero
	var boss: GameBoss = room.boss
	steps += 1
	seen[hero.st] = steps
	var dx: float = boss.position.x - hero.position.x
	var to := ActInput.RIGHT if dx > 0.0 else ActInput.LEFT
	if boss.st == "sleep" or boss.st == "dead":
		return to
	if boss.open > 0:
		if absf(dx) > 90.0 and hero.st != "attack":
			return to
		if hero.facing * dx < 0.0 and hero.st == "stand":
			return to
		return ActInput.ATTACK if steps % 6 < 2 else 0
	if not boss.now.is_empty():
		var left: int = boss.now.at - boss.clock
		if boss.now.warn - left < late:
			return 0                      # not yet understood
		if _attack != boss.now.at:
			_attack = boss.now.at
			_off = _dice.randi_range(-spread, spread)
		if boss.now.move == "stomp":
			var travel := (absf(dx) - 34.0) / float(GameBoss.MOVES.stomp.runs)
			var until := left + maxf(travel, 0.0) + _off
			return ActInput.JUMP if until < 11 and until > -14 else 0
		if left + _off <= LEAD and left + _off > LEAD - 3:
			return ActInput.SPECIAL
		return to if hero.facing * dx < 0.0 else 0
	if absf(dx) > 200.0:
		return to
	if absf(dx) < 110.0:
		return ActInput.LEFT + ActInput.RIGHT - to
	return to if hero.facing * dx < 0.0 else 0

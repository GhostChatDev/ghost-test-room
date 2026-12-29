extends SceneTree
## Plays many rounds of a game without a screen and writes down what happened, one line of JSON for each:   ROUND {"who": "usual", "seed": 12, "end": "lost", ...}
## The game's own test player (tests/bot.gd) looks and thinks; HANDS decides how well its hands follow. lib/playtest.mjs starts this and makes a report of it.
##   godot --headless --fixed-fps 60 --path <game> -s playtest.gd -- '{"who": ["usual"], "from": 1, "times": 5, "limit": 180}'
## It needs what every 2D start has: game/main.tscn with `mode`, `start()` and `room.hero.control`, and tests/bot.gd with `think()`.

## late: steps until he understands that somebody lifts an arm; till then the hands go on with what they did. spread: steps by which a tap that has to be timed
## comes too early or too late (only a test player that times one, like the duel's). lapse: seconds between two moments in which he
## does not look, dozes: how many steps such a moment lasts. wrong: so many presses out of 100 are the wrong button.
const HANDS: Dictionary = {
	"new": {"late": 26, "spread": 9, "lapse": 2.5, "dozes": 22, "wrong": 10},
	"usual": {"late": 14, "spread": 4, "lapse": 6.0, "dozes": 14, "wrong": 4},
	"good": {"late": 6, "spread": 1, "lapse": 15.0, "dozes": 8, "wrong": 1},
	"still": {},                       # does nothing at all
	"masher": {},                      # runs on and presses whatever is there, without looking
}
const STUCK: float = 8.0               # seconds within three heights of himself, and nobody to fight: here he does not get on

var _want: Dictionary
var _game: Node
var _room: Object
var _hero: Object
var _bot: Object
var _who: String
var _dice := RandomNumberGenerator.new()
var _key: Dictionary                   # name of a button -> its bit
var _held: int = 0
var _blind: int = 0
var _next_lapse: int = 0
var _slip: int = 0
var _slips_to: int = 0
var _warning: Dictionary = {}          # foes that lift an arm just now
var _pressed: Dictionary = {}
var _hurt: Array = []
var _hp: float = 0.0


func _initialize() -> void:
	_want = JSON.parse_string(OS.get_cmdline_user_args()[0])
	_go.call_deferred()


func _go() -> void:
	var main: GDScript = load("res://game/main.gd")
	main.set("settings_file", "user://playtest_%d.cfg" % OS.get_process_id())
	var names: Dictionary = (load("res://kit/action/act_input.gd") as GDScript).get_script_constant_map()
	for n: String in ["LEFT", "RIGHT", "UP", "DOWN", "JUMP", "ATTACK", "SHOOT", "DASH", "SPECIAL", "AIM"]:
		if names.get(n) is int:
			_key[n.to_lower()] = names[n]
	for who: String in _want.who:
		for i in int(_want.times):
			print("ROUND ", JSON.stringify(await _round(main, who, int(_want.from) + i)))
	DirAccess.remove_absolute(main.get("settings_file"))
	quit()


func _round(main: GDScript, who: String, number: int) -> Dictionary:
	_who = who
	_dice.seed = hash([who, number])
	seed(number)
	for path: String in ["res://game/castle.gd", "res://game/ring.gd"]:      # what outlives a round
		if ResourceLoader.exists(path):
			load(path).set("again" if "castle" in path else "number", {} if "castle" in path else number)
	_game = load("res://game/main.tscn").instantiate()
	root.add_child(_game)
	for i in 10:
		await physics_frame
	_game.start()
	_room = _game.room
	_hero = _room.hero
	_bot = _new_bot(number)
	if _bot != null and HANDS[who].has("late") and _bot.get("late") != null:      # it has eyes of its own that can be better or worse
		_bot.set("late", HANDS[who].late)
		_bot.set("spread", HANDS[who].spread)
	_held = 0
	_blind = 0
	_slip = 0
	_next_lapse = _soon()
	_warning = {}
	_pressed = {}
	_hurt = []
	_hp = _health()
	_hero.control = _hands
	var play: int = main.get_script_constant_map().Mode.PLAY
	var stuck: Array = []
	var at: Vector2 = _hero.position
	var since := 0
	var foes := _foe_health()
	var quiet := 0                      # steps since somebody was hit or he went on
	var dull := 0
	var dull_at: Array = []
	var n := 0
	while n < int(float(_want.limit) * 60.0) and _game.mode == play:
		await physics_frame
		n += 1
		var hp := _health()
		if hp < _hp:
			_hurt.append({"by": _by(), "at": _sign(), "n": snappedf(_hp - hp, 0.1), "s": snappedf(n / 60.0, 0.1)})
		var left := _foe_health()
		var struck := left < foes                  # he hits somebody, also from far off: he is not stuck
		if hp < _hp or left < foes or _hero.position.distance_to(at) > _hero.size.y * 3.0:
			quiet = n
		elif n - quiet > dull:
			dull = n - quiet
			dull_at = _sign()
		foes = left
		_hp = hp
		if _hero.position.distance_to(at) > _hero.size.y * 3.0 or _near() or struck:
			at = _hero.position
			since = n
		elif n - since == int(STUCK * 60.0):
			stuck.append(_sign())
	var modes: Dictionary = main.get_script_constant_map().Mode
	var out := {"who": who, "seed": number, "end": "won" if _game.mode == modes.WON else "lost" if _game.mode == modes.LOST else "time", "s": snappedf(n / 60.0, 0.1), "hp": _health(), "at": _sign(), "hurt": _hurt, "stuck": stuck, "pressed": _pressed, "full": _full(), "duel": _room.get("sim") != null, "dull": snappedf(dull / 60.0, 0.1), "dull_at": dull_at}
	if _room.get("far") is int:                                             # a run without end: how far says how well
		out["far"] = _room.far
	_game.queue_free()
	_game = null
	_bot = null
	await process_frame
	await process_frame
	return out


func _new_bot(number: int) -> Object:
	if _who in ["still", "masher"]:
		return null
	var bot: GDScript = load("res://tests/bot.gd")
	var args: Array = bot.get_script_method_list().filter(func(m: Dictionary) -> bool: return m.name == "_init")[0].args
	return bot.new(_room, number) if args.size() > 1 and args[1].type == TYPE_INT else bot.new(_room)     # a number for its dice, if it takes one


func _soon() -> int:
	return int(_dice.randf_range(0.4, 1.6) * float(HANDS[_who].get("lapse", 1.0)) * 60.0)


## What the hands really do. The head goes on thinking meanwhile, so it knows how long it has waited.
func _hands() -> int:
	var bits := 0
	if _who == "masher":
		bits = _mash()
	elif _who != "still":
		var how: Dictionary = HANDS[_who]
		var meant: int = _bot.think()
		_look(how)
		_next_lapse -= 1
		if _next_lapse <= 0:
			_blind = maxi(_blind, int(how.dozes))
			_next_lapse = _soon()
		if _blind > 0:
			_blind -= 1
			bits = _held
		else:
			bits = meant
			var fresh := meant & ~_held & ~(int(_key.left) | int(_key.right) | int(_key.up) | int(_key.down))
			if fresh != 0 and _dice.randi_range(1, 100) <= int(how.wrong):
				_slip = 8
				_slips_to = [_key.jump, _key.attack, _key.dash, _key.special][_dice.randi() % 4]
			if _slip > 0:
				_slip -= 1
				bits = (meant & (int(_key.left) | int(_key.right))) | _slips_to
	for name: String in _key:
		if bits & int(_key[name]) and not _held & int(_key[name]):
			_pressed[name] = int(_pressed.get(name, 0)) + 1
	_held = bits
	return bits


## Somebody near lifts an arm: seen at once, understood `late` steps later. (In a duel the test player of the game does this with his own eyes.)
func _look(how: Dictionary) -> void:
	for f: Variant in _foes():
		if is_instance_valid(f):
			var lifts: bool = f.get("st") == "warn"
			if lifts and not _warning.get(f.get_instance_id(), false) and f.position.distance_to(_hero.position) < _hero.size.y * 5.0:
				_blind = maxi(_blind, int(how.late))
			_warning[f.get_instance_id()] = lifts


func _mash() -> int:
	if _slip <= 0:
		_slip = _dice.randi_range(3, 9)
		_slips_to = [_key.attack, _key.attack, _key.attack, _key.jump, _key.shoot, _key.dash, 0][_dice.randi() % 7] | (int(_key.right) if _dice.randf() < 0.8 else int(_key.left))
	_slip -= 1
	return _slips_to & ~(int(_key.attack) if _slip % 4 < 2 else 0)


func _foes() -> Array:
	var all: Array = _room.foes if _room.get("foes") is Array else []
	var boss: Variant = _room.get("boss")                                   # the big one stands apart
	return all + [boss] if is_instance_valid(boss) else all


func _health() -> float:
	var sim: Variant = _room.get("sim")
	return float(sim.fighters[0].hp) if sim != null else float(_hero.hp)


func _full() -> float:
	var sim: Variant = _room.get("sim")
	return float(sim.fighters[0].data.hp) if sim != null else float(_hero.feel.max_hp)


## All that the others have left: when it falls, something happens.
func _foe_health() -> float:
	var sim: Variant = _room.get("sim")
	if sim != null:
		return float(sim.fighters[1].hp)
	return _foes().reduce(func(sum: float, f: Variant) -> float: return sum + (float(f.hp) if is_instance_valid(f) else 0.0), 0.0)


## Is there somebody to fight?
func _near() -> bool:
	return _room.get("sim") != null or _foes().any(func(f: Variant) -> bool: return is_instance_valid(f) and f.get("st") != "dead" and f.position.distance_to(_hero.position) < _hero.size.y * 4.0)


## Column and row of the sign in GameData.ROOM where he stands.
func _sign() -> Array:
	var tile: float = (load("res://game/data.gd") as GDScript).get_script_constant_map().get("TILE", 24)
	return [int(_hero.position.x / tile), int((_hero.position.y - 1.0) / tile)]


func _by() -> String:
	var sim: Variant = _room.get("sim")
	if sim != null:
		var move: Variant = sim.fighters[1].move()
		return str(move.name) if move != null else "a throw"
	var map: Variant = _room.get("map")
	if map != null and map.has_method("spikes") and map.spikes(Rect2i(_hero.box()).grow(4)):
		return "spikes"
	var best: Variant = null
	for f: Variant in _foes():
		if is_instance_valid(f) and (best == null or f.position.distance_to(_hero.position) < best.position.distance_to(_hero.position)):
			best = f
	return str(best.data.get("kind", best.data.get("name", "a foe"))) if best != null and best.position.distance_to(_hero.position) < _hero.size.y * 6.0 else "something"

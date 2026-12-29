class_name ActHands
extends Node
## A pair of hands that plays every move of an ActHero by its name, with the buttons of a player: for the motion viewer (kit/look) and for tests.
##   var hands := ActHands.new(hero); world.add_child(hands)          on the stage of the films: tools/look_stage.gd of a game
##   hands.look_play("combo")                                         from now on it presses the buttons; look_busy() until the move is over
## Names (look_moves): those of MOVES, every blow of his ActFeel, "combo" the whole chain, "air" the whole chain in the air, and "song" all of
## it on one foe: the chain, up, behind it, the chain in the air, down on it (if the last blow of the chain has "up" in its cancel_hit).
## A move of your own: hands.moves.slide = [[steps, buttons], ...].

const J: int = ActInput.JUMP
const A: int = ActInput.ATTACK
const R: int = ActInput.RIGHT
const MOVES: Dictionary = {
	"idle": [[60, 0]], "start": [[14, R]], "run": [[60, R]], "turn": [[24, R], [20, ActInput.LEFT]], "skid": [[20, R], [16, 0]], "jump": [[2, 0], [40, J]], "hop": [[2, 0], [3, J]],
	"run_jump": [[16, R], [44, R | J]], "dash": [[2, 0], [30, ActInput.DASH]], "crouch": [[24, ActInput.DOWN]]}
## The buttons of ActFeel.specials.
const SPECIAL: Dictionary = {
	"up": [[2, 0], [3, ActInput.UP | A]], "crouch": [[2, 0], [3, ActInput.DOWN | A]], "dash": [[2, 0], [6, ActInput.DASH], [3, A]],
	"air_up": [[2, 0], [14, J], [3, J | ActInput.UP | A]], "air_down": [[2, 0], [16, J], [3, J | ActInput.DOWN | A]]}

var hero: ActHero
var moves: Dictionary = MOVES.duplicate(true)
var playing: String = ""
var _left: Array = []                  # [[steps, buttons], ...] still to come
var _last: int = -1                    # it cuts until this blow of the chain has begun
var _up: bool = false                  # in the air
var _song: int = 0                     # steps of the song so far
var _way: int = 0                      # where the next blow of it goes: up or down


func _init(who: ActHero) -> void:
	hero = who
	hero.control = bits
	add_to_group("look")


func look_moves() -> Array[String]:
	var out: Array[String] = []
	var f := hero.feel
	var rows := (["combo"] if not f.chain.is_empty() else []) + (["air"] if not f.air_chain.is_empty() else []) + (["song"] if _sings() else [])
	for move: String in moves.keys() + rows + f.chain + f.air_chain + f.specials.values():
		if not move in out:
			out.append(move)
	return out


func _sings() -> bool:
	var f := hero.feel
	return f.specials.has("up") and not f.air_chain.is_empty() and not f.chain.is_empty() and f.attacks[f.chain[-1]].cancel_hit.has("up")


func look_play(move: String) -> void:
	var f := hero.feel
	playing = move
	_up = move == "air" or (move in f.air_chain and not move in f.chain)
	_last = -1
	var chain := f.air_chain if _up else f.chain
	var special: Variant = null if move in chain else f.specials.find_key(move)
	_left = (SPECIAL[special] if special != null else moves.get(move, [[2, 0], [16, J]] if _up else [[2, 0]])).duplicate(true)
	if special == null and not moves.has(move):
		hero.chain_i = maxi(chain.find(move), 0)
		hero.chain_left = 60
		_last = hero.chain_i if move in chain else chain.size() - 1
	_song = 0
	_way = 0


## The film goes on: buttons are still to come, or the hero is not back on his feet.
func look_busy() -> bool:
	return not _left.is_empty() or _last >= 0 or hero.st != "stand" or hero.state().phase != "loop"


func bits() -> int:
	while not _left.is_empty():
		_left[0][0] -= 1
		if _left[0][0] >= 0:
			return _left[0][1]
		_left.pop_front()
	if playing == "song" and _last >= 0:
		return _sing()
	if hero.chain_i > _last or _up == hero.on_floor:
		_last = -1
		return 0
	return A if hero.steps % 6 < 2 else 0


## A hand that hammers and looks at what hits: from the last cut up, after it, and from the last one in the air down again.
func _sing() -> int:
	var f := hero.feel
	var now: String = hero.attack.name if hero.attack != null else ""
	var hit := hero.attack != null and hero.connected
	_song += 1
	if (now != "" and now == f.specials.get("air_down", "")) or _song > 600:         # the last word is spoken, or it hits nobody
		_last = -1
		return 0
	if now != "" and now == f.specials.get("up", ""):
		_way = 0
		return J if hit else 0
	if hit and now in [f.chain[-1], f.air_chain[-1]]:
		_way = ActInput.UP if hero.on_floor else ActInput.DOWN
		_last = 0 if hero.on_floor or f.specials.has("air_down") else -1
	return (A if hero.steps % 4 < 2 and (hero.t > 8 or hero.st != "air") else 0) | _way | (0 if hero.on_floor else J)


# What the motion viewer asks, the hero answers.

func state() -> Dictionary:
	return hero.state()


## What draws the thing in his hand beside his body: a hero with a weapon of its own node says it with look_held().
func look_held() -> Array:
	return hero.call("look_held") if hero.has_method("look_held") else []

func look_points() -> Dictionary:
	return hero.look_points()


func look_body() -> CanvasItem:
	return hero.look_body()


func look_over() -> CanvasItem:
	return hero.look_over()


func look_smear() -> CanvasItem:
	return hero.look_smear()

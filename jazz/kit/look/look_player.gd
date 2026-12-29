class_name LookPlayer
extends Node2D
## A pair of hands for a stage of the motion viewer: presses buttons (as bits) by a list and is the actor in group "look".
## A game's stage makes a class of it that says what the hero looks like:
##   extends LookPlayer       moves = {"slash": [[ActInput.ATTACK, 0, 3]], "run": [[ActInput.RIGHT, 0, 40]]}      bits, from step, for steps
##   hero.control = hands.bits

var moves: Dictionary = {}
var step: int = -1                     # of the move; -1 = nothing is played
var playing: String = ""


func _init() -> void:
	add_to_group("look")
	process_physics_priority = -100    # before the hero reads his buttons


func _physics_process(_delta: float) -> void:
	if playing != "":
		step += 1


func bits() -> int:
	var out := 0
	for press: Array in moves.get(playing, []):
		if step >= int(press[1]) and step < int(press[1]) + int(press[2]):
			out |= int(press[0])
	return out


## A button is still down or still to come.
func look_busy() -> bool:
	return playing != "" and moves[playing].any(func(press: Array) -> bool: return step < int(press[1]) + int(press[2]))


func look_moves() -> Array[String]:
	var out: Array[String] = []
	out.assign(moves.keys())
	return out


func look_play(move: String) -> void:
	playing = move
	step = -1

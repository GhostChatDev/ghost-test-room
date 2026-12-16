# feel/jump_feel.gd: the vertical feel of a 2D platformer: coyote time, jump buffer, variable jump height, apex hang and
# heavier falling. Call step() once per _physics_process with the fixed delta; use the vy it returns (Godot: down is +).
#   var jump := preload("res://feel/jump_feel.gd").new()
#   velocity.y = jump.step(delta, is_on_floor(), Input.is_action_just_pressed("jump"), Input.is_action_pressed("jump"))
extends RefCounted

const N := preload("res://feel/feel_numbers.gd")

var gravity := 2.0 * N.JUMP_HEIGHT_TILES * N.TILE_PX / (N.JUMP_APEX_SEC * N.JUMP_APEX_SEC)
var jump_speed := 2.0 * N.JUMP_HEIGHT_TILES * N.TILE_PX / N.JUMP_APEX_SEC
var vy := 0.0
var jumped := false # true on the step a jump starts (play the stretch and the sound then)
var _coyote := 0.0
var _buffer := 0.0
var _cut := false


func step(delta: float, on_floor: bool, jump_pressed: bool, jump_held: bool) -> float:
	jumped = false
	_coyote = N.COYOTE_SEC if on_floor else maxf(_coyote - delta, 0.0)
	_buffer = N.JUMP_BUFFER_SEC if jump_pressed else maxf(_buffer - delta, 0.0)
	if on_floor and vy > 0.0:
		vy = 0.0
	if _buffer > 0.0 and _coyote > 0.0:
		vy = -jump_speed
		jumped = true
		_buffer = 0.0
		_coyote = 0.0
		_cut = false
	elif vy < 0.0 and not jump_held and not _cut:
		vy *= N.JUMP_CUT
		_cut = true
	if on_floor and not jumped:
		return vy
	var g := gravity
	if vy > 0.0:
		g *= N.FALL_GRAVITY_MULT
	elif absf(vy) < N.APEX_HANG_SPEED:
		g *= N.APEX_HANG_GRAVITY
	vy = minf(vy + g * delta, N.MAX_FALL_SPEED)
	return vy

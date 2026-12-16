# feel/hit_feel.gd: what a hit feels like: hit stop, screen shake that decays (one trauma value, never random jitter),
# knockback, invincibility with a blink, a white flash, and squash and stretch. Call tick() every _process with the REAL
# delta; while frozen() is true, skip the game's physics step (that is the hit stop).
#   var feel := preload("res://feel/hit_feel.gd").new()
#   velocity = feel.hit(enemy.global_position.x, global_position.x)   # Vector2.ZERO while invincible: no hit
#   camera.offset = feel.shake_offset(t); sprite.scale = feel.squash; sprite.visible = feel.visible_now(t)
#   sprite.modulate = Color.WHITE.lerp(Color(4, 4, 4), feel.flash_amount())
extends RefCounted

const N := preload("res://feel/feel_numbers.gd")

var trauma := 0.0
var invincible_left := 0.0
var flash_left := 0.0
var stop_left := 0.0
var squash := Vector2.ONE


func hit(from_x: float, my_x: float) -> Vector2:
	if invincible_left > 0.0:
		return Vector2.ZERO
	invincible_left = N.IFRAMES_SEC
	flash_left = N.FLASH_SEC
	stop_left = N.HIT_STOP_SEC
	add_trauma(N.HIT_TRAUMA)
	var dir := 1.0 if my_x >= from_x else -1.0
	return Vector2(dir * N.KNOCKBACK_SPEED, -N.KNOCKBACK_UP)


func add_trauma(amount: float) -> void:
	trauma = minf(trauma + amount, 1.0)


func landed() -> void:
	squash = N.SQUASH


func jumped() -> void:
	squash = N.STRETCH


func tick(real_delta: float) -> void:
	trauma = maxf(trauma - N.SHAKE_DECAY_PER_SEC * real_delta, 0.0)
	invincible_left = maxf(invincible_left - real_delta, 0.0)
	flash_left = maxf(flash_left - real_delta, 0.0)
	stop_left = maxf(stop_left - real_delta, 0.0)
	squash = squash.lerp(Vector2.ONE, clampf(real_delta * 3.0 / N.SQUASH_RETURN_SEC, 0.0, 1.0))


func frozen() -> bool:
	return stop_left > 0.0


func shake_offset(t: float) -> Vector2:
	var a := trauma * trauma * N.SHAKE_MAX_PX
	return Vector2(sin(t * 41.0), cos(t * 37.0)) * a


func visible_now(t: float) -> bool:
	return invincible_left <= 0.0 or fmod(t * N.BLINK_HZ, 1.0) < 0.5


func flash_amount() -> float:
	return flash_left / N.FLASH_SEC

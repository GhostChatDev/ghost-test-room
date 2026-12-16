# feel/feel_numbers.gd: every game-feel number, one named constant each. FEEL.json lists the same numbers with their
# units; tests/feel_test.gd checks the two agree and that each number does its job. Change a number here AND in FEEL.json.
extends RefCounted

const TILE_PX := 16.0 # px: one tile, in pixels
const COYOTE_SEC := 0.1 # s: jump still works this long after walking off a ledge
const JUMP_BUFFER_SEC := 0.1 # s: a jump pressed this long before landing still jumps
const JUMP_HEIGHT_TILES := 3.0 # tiles: height of a full (held) jump, before the apex hang
const JUMP_APEX_SEC := 0.38 # s: time to the top of a full jump, before the apex hang
const JUMP_CUT := 0.5 # x: letting go of jump while rising keeps this share of the rise speed (a tap jumps lower)
const APEX_HANG_SPEED := 40.0 # px/s: near the top (vertical speed under this) gravity is lighter
const APEX_HANG_GRAVITY := 0.5 # x: gravity near the top, as a share of normal gravity
const FALL_GRAVITY_MULT := 1.8 # x: gravity while falling, as a multiple of rising gravity
const MAX_FALL_SPEED := 600.0 # px/s: the fastest fall
const HIT_STOP_SEC := 0.08 # s: the freeze on a hit (40 to 120 ms)
const SHAKE_MAX_PX := 8.0 # px: screen shake at full trauma
const SHAKE_DECAY_PER_SEC := 3.0 # trauma/s: how fast the shake fades (1.0 trauma is gone in 1/3 s)
const HIT_TRAUMA := 0.6 # trauma: shake added by one hit (0 to 1)
const KNOCKBACK_SPEED := 220.0 # px/s: sideways push away from what hit the player
const KNOCKBACK_UP := 140.0 # px/s: upward push on a hit
const IFRAMES_SEC := 0.75 # s: invincible after a hit, shown as a blink
const BLINK_HZ := 12.0 # Hz: how fast the invincible player blinks
const FLASH_SEC := 0.1 # s: the white flash on a hit
const SQUASH := Vector2(1.25, 0.8) # scale: the squash on landing
const STRETCH := Vector2(0.8, 1.25) # scale: the stretch on a jump
const SQUASH_RETURN_SEC := 0.12 # s: back to normal shape in about this long

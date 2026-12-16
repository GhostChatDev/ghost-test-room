# tests/feel_test.gd: plays the feel pieces at a fixed 60 steps a second and checks every number is wired. Prints one line
# per check, then FEEL: PASS (n checks) or FEEL: FAIL (n of m failed); exit code 0 or 1. No window, no scene, no input.
# Run: godot --headless --path . -s res://tests/feel_test.gd
extends SceneTree

const N := preload("res://feel/feel_numbers.gd")
const Jump := preload("res://feel/jump_feel.gd")
const Hit := preload("res://feel/hit_feel.gd")
const DT := 1.0 / 60.0

var _failed := 0
var _count := 0


func _check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print("%s %s" % ["PASS" if ok else "FAIL", what])


# Stand on the floor, walk off at t = 0, press jump after `late` seconds. Did it jump?
func _late_jump(late: float) -> bool:
	var j = Jump.new()
	for i in 10:
		j.step(DT, true, false, false)
	var t := 0.0
	for i in 60:
		t += DT
		j.step(DT, false, t >= late and t - DT < late, true)
		if j.jumped:
			return true
	return false


# Fall, press jump `early` seconds before landing. Did it jump on landing?
func _early_jump(early: float) -> bool:
	var j = Jump.new()
	var land := 30
	for i in land + 2:
		var t := (land - i) * DT
		var press := t <= early and t + DT > early
		j.step(DT, i >= land, press, press)
		if i >= land and j.jumped:
			return true
	return false


# A jump held for `hold` steps: [height in px, seconds to the top].
func _jump(hold: int) -> Array:
	var j = Jump.new()
	j.step(DT, true, true, true)
	var y := 0.0
	var top := 0.0
	var at := 0.0
	for i in range(1, 200):
		y += j.step(DT, false, false, i < hold) * DT
		if -y > top:
			top = -y
			at = i * DT
	return [top, at]


func _initialize() -> void:
	var numbers: GDScript = load("res://feel/feel_numbers.gd")
	var c: Dictionary = numbers.get_script_constant_map()
	var text := FileAccess.get_file_as_string("res://FEEL.json")
	var feel = JSON.parse_string(text) if text != "" else null
	_check(feel is Dictionary and feel.get("numbers") is Dictionary, "FEEL.json is there and has numbers")
	if feel is Dictionary and feel.get("numbers") is Dictionary:
		for name in feel["numbers"]:
			var want = feel["numbers"][name].get("value")
			var have = c.get(name)
			var same := false
			if have is Vector2 and want is Array and want.size() == 2:
				same = is_equal_approx(have.x, want[0]) and is_equal_approx(have.y, want[1])
			elif (have is float or have is int) and (want is float or want is int):
				same = is_equal_approx(float(have), float(want))
			_check(same, "%s in FEEL.json (%s) is the constant in feel_numbers.gd (%s)" % [name, str(want), str(have)])
	_check(_late_jump(0.08), "a jump pressed 0.08 s after leaving a ledge still jumps (coyote %.2f s)" % N.COYOTE_SEC)
	_check(not _late_jump(N.COYOTE_SEC + 0.05), "a jump pressed %.2f s after leaving a ledge does not" % (N.COYOTE_SEC + 0.05))
	_check(_early_jump(0.08), "a jump pressed 0.08 s before landing jumps on landing (buffer %.2f s)" % N.JUMP_BUFFER_SEC)
	_check(not _early_jump(N.JUMP_BUFFER_SEC + 0.05), "a jump pressed %.2f s before landing does not" % (N.JUMP_BUFFER_SEC + 0.05))
	var full: Array = _jump(1000)
	var tap: Array = _jump(2)
	var tiles: float = full[0] / N.TILE_PX
	_check(tiles >= 2.5 and tiles <= 4.0, "a held jump is %.2f tiles high (2.5 to 4)" % tiles)
	_check(full[1] >= 0.30 and full[1] <= 0.45, "a held jump reaches the top in %.2f s (0.30 to 0.45)" % full[1])
	_check(tap[0] < full[0] * 0.75, "a tap jumps lower (%.0f px) than a hold (%.0f px)" % [tap[0], full[0]])
	_check(N.FALL_GRAVITY_MULT >= 1.5 and N.FALL_GRAVITY_MULT <= 2.0, "falling is %.1fx heavier than rising (1.5 to 2)" % N.FALL_GRAVITY_MULT)
	var h = Hit.new()
	var push: Vector2 = h.hit(100.0, 120.0)
	_check(push.x > 0.0 and push.y < 0.0, "a hit pushes the player away from what hit it, and up")
	_check(h.hit(100.0, 120.0) == Vector2.ZERO, "a second hit while invincible does nothing")
	var frozen := 0
	var steps := 0
	while h.frozen() and steps < 100:
		h.tick(DT)
		frozen += 1
		steps += 1
	var stop := frozen * DT
	_check(stop >= 0.04 - DT and stop <= 0.12 + DT, "the hit stop lasts %.0f ms (40 to 120)" % (stop * 1000.0))
	h = Hit.new()
	h.add_trauma(1.0)
	var t := 0.0
	while h.trauma > 0.0 and t < 2.0:
		h.tick(DT)
		t += DT
	_check(t >= 0.2 - DT and t <= 0.4 + DT, "a full screen shake fades out in %.2f s (0.2 to 0.4)" % t)
	h = Hit.new()
	h.hit(0.0, 1.0)
	t = 0.0
	while h.hit(0.0, 1.0) == Vector2.ZERO and t < 3.0:
		h.tick(DT)
		t += DT
	_check(t >= 0.5 and t <= 1.0 + DT, "invincible for %.2f s after a hit (0.5 to 1.0)" % t)
	h = Hit.new()
	h.landed()
	for i in roundi(N.SQUASH_RETURN_SEC * 2.0 / DT):
		h.tick(DT)
	_check(h.squash.distance_to(Vector2.ONE) < 0.02, "the squash is back to normal within %.2f s" % (N.SQUASH_RETURN_SEC * 2.0))
	print("FEEL: %s" % ("PASS (%d checks)" % _count if _failed == 0 else "FAIL (%d of %d failed)" % [_failed, _count]))
	quit(0 if _failed == 0 else 1)

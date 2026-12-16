extends SceneTree

const DT := 1.0 / 60.0
var failures := 0
var checks := 0
var room: Node
var tune: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("%s %s" % ["PASS" if ok else "FAIL", label])

func step() -> void:
	await physics_frame
	room._physics_process(DT)

func run() -> void:
	tune = root.get_node("Tune")
	room = load("res://main.tscn").instantiate()
	root.add_child(room)
	room.set_physics_process(false)
	# Emulate both actions produced by the shared physical A button.
	for menu_mode in ["start", "pause"]:
		room.mode = menu_mode
		room.hero.buffer = 0
		room.hero.velocity = Vector2.ZERO
		Input.action_press("start")
		Input.action_press("jump")
		await step()
		check(room.mode == "play", menu_mode + " confirms into play")
		check(room.hero.buffer == 0 and room.hero.velocity.y == 0, menu_mode + " confirmation cannot jump or buffer")
		await step()
		check(room.hero.buffer == 0 and room.hero.velocity.y == 0, "holding confirmation remains consumed")
		Input.action_release("start")
		Input.action_release("jump")
		await step()
		await step()
		await step()
		Input.action_press("jump")
		await step()
		check(room.hero.velocity.y < 0, "fresh jump after menu release works")
		Input.action_release("jump")
		room.hero.position = Vector2(100, 498)
		room.hero.velocity = Vector2.ZERO
	var saved: Dictionary = tune.data.duplicate(true)
	var candidate: Dictionary = saved.duplicate(true)
	for key in ["hit_freeze_frames", "knockback_lift_px_per_s", "dash_cooldown_s", "jump_buffer_s", "combo_buffer_frames", "grace_s"]:
		candidate[key] = 0
	check(tune.validate(candidate).is_empty(), "zero optional effects and buffers are accepted")
	for key in ["physics_hz", "accel_s", "brake_s", "jump_apex_s", "body_width_px", "body_height_px"]:
		var invalid: Dictionary = saved.duplicate(true)
		invalid[key] = 0
		check(not tune.validate(invalid).is_empty(), "zero rejected for " + key)
	candidate["hit_freeze_frames"] = -1
	check(not tune.validate(candidate).is_empty(), "negative freeze is rejected")
	candidate["hit_freeze_frames"] = 0
	tune.data = candidate
	room.hero.immune = 0
	room.hero.receive_hit(1, 1)
	check(is_zero_approx(room.hero.velocity.y), "zero knockback lift gives no upward velocity")
	room.impact()
	check(room.freeze == 0, "zero hit freeze does not freeze simulation")
	room.hero.hurt_left = 0
	room.hero.change("idle")
	room.hero.velocity = Vector2.ZERO
	await step()
	await step()
	Input.action_press("jump")
	await step()
	check(room.hero.velocity.y < 0, "zero buffer and grace still allow a direct grounded jump")
	Input.action_release("jump")
	# A larger body must change both physical collision and sword overlap.
	tune.data = saved.duplicate(true)
	tune.data["body_width_px"] = 60.0
	tune.data["body_height_px"] = 80.0
	var target = load("res://scripts/fighter.gd").new()
	target.enemy = true
	root.add_child(target)
	var shape: RectangleShape2D = target.get_child(0).shape
	check(shape.size == Vector2(60, 80), "collision size comes from FEEL")
	room.hero.position = Vector2(100, 300)
	target.position = Vector2(190, 300)
	room.hero.target = target
	room.hero.facing = 1
	room.hero.struck = false
	var before: int = target.hp
	room.hero.try_hit(tune.n("sword_reach_px"), tune.n("sword_height_px"))
	check(target.hp == before - 1, "sword overlap uses tuned body size, not old 28px box")
	tune.data = saved
	target.queue_free()
	room.queue_free()
	await process_frame
	print("REVIEW: %s (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

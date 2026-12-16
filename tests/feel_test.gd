extends SceneTree

const DT := 1.0 / 60.0
var room: Node
var hero: CharacterBody2D
var foe: CharacterBody2D
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("%s %s" % ["PASS" if ok else "FAIL", label])

func steps(count: int) -> void:
	for i in count:
		await physics_frame
		room._physics_process(DT)

func reset_pair() -> void:
	for action in ["left", "right", "jump", "dash", "attack"]:
		Input.action_release(action)
	hero.position = Vector2(100, 498)
	foe.position = Vector2(790, 498)
	for fighter in [hero, foe]:
		fighter.velocity = Vector2.ZERO
		fighter.change("idle")
		fighter.hurt_left = 0
		fighter.immune = 0
		fighter.dash_left = 0
		fighter.cooldown = 0
		fighter.grace = 0
		fighter.buffer = 0
		fighter.hp = 50
	room.mode = "play"
	room.freeze = 0

func _run() -> void:
	room = load("res://main.tscn").instantiate()
	root.add_child(room)
	room.set_physics_process(false)
	hero = room.hero
	foe = room.enemy
	reset_pair()
	await steps(2)
	check(room.solids.size() == 5, "floor, two walls, two platforms")
	Input.action_press("right")
	await steps(6)
	Input.action_release("right")
	check(is_equal_approx(hero.velocity.x, hero.run_speed()), "run reaches configured speed in six steps")
	await steps(6)
	check(is_zero_approx(hero.velocity.x), "braking stops in six steps")
	reset_pair()
	await steps(2)
	var floor_y := hero.position.y
	Input.action_press("jump")
	await steps(1)
	var top := hero.position.y
	var apex_frame := 1
	for frame in range(2, 45):
		await steps(1)
		if hero.position.y < top:
			top = hero.position.y
			apex_frame = frame
	Input.action_release("jump")
	var height := floor_y - top
	print("MEASURE: jump=%.3f px apex=%.3f s" % [height, apex_frame * DT])
	check(absf(height - 96.0) < 4.8, "actual hero jump within 5% of 96 px")
	check(absf(apex_frame * DT - 0.35) < 0.018, "actual hero apex within 5% of 0.35 s")
	reset_pair()
	await steps(2)
	hero.position = Vector2(440, 300)
	# Use real floor contact first, then leave the ledge by repositioning.
	await steps(1)
	await steps(4)
	Input.action_press("jump")
	await steps(1)
	Input.action_release("jump")
	check(hero.velocity.y < 0, "jump accepted about 0.09 s after leaving floor")
	reset_pair()
	await steps(2)
	hero.position = Vector2(440, 300)
	await steps(9)
	Input.action_press("jump")
	await steps(1)
	Input.action_release("jump")
	check(hero.velocity.y > 0, "jump refused after grace expires")
	reset_pair()
	await steps(2)
	Input.action_press("dash")
	await steps(1)
	Input.action_release("dash")
	check(is_equal_approx(hero.velocity.x, 576.0), "dash uses configured 576 px/s")
	await steps(10)
	check(hero.dash_left <= 0 and hero.cooldown > 0, "dash ends and cooldown remains")
	reset_pair()
	await steps(2)
	foe.position = hero.position + Vector2(45, 0)
	foe.enemy = false
	# Drive each real sword state; keep the target in range to isolate hit rules.
	for strike_index in 3:
		hero.strike = strike_index
		hero.change("sword")
		hero.queued = false
		foe.immune = 0
		var before: int = foe.hp
		var startup: int = root.get_node("Tune").frames("combo_startup_frames", strike_index)
		for i in startup:
			hero.hero_step(DT)
		check(foe.hp == before, "strike %d startup cannot hit" % (strike_index + 1))
		hero.hero_step(DT)
		check(foe.hp == before - 1 and foe.velocity.x > 0 and room.freeze == 3, "strike %d hits, knocks back, freezes three frames" % (strike_index + 1))
		for i in 4:
			hero.hero_step(DT)
		check(foe.hp == before - 1, "strike %d hits once only" % (strike_index + 1))
	foe.enemy = true
	await _combat_checks()
	print("FEEL: %s (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	room.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)

func _combat_checks() -> void:
	reset_pair()
	await steps(2)
	foe.position = Vector2(700, 498)
	foe.enemy_step(DT)
	check(foe.state == "patrol", "distant enemy patrols")
	foe.position = hero.position + Vector2(160, 0)
	foe.enemy_step(DT)
	check(foe.state == "chase", "enemy notices and chases")
	foe.position = hero.position + Vector2(45, 0)
	foe.enemy_step(DT)
	check(foe.state == "warning", "enemy telegraphs before attack")
	var hp_before: int = hero.hp
	for i in 23:
		foe.enemy_step(DT)
	check(foe.state == "warning" and hero.hp == hp_before, "warning lasts 24 frames without damage")
	foe.enemy_step(DT)
	check(foe.state == "attack", "warning enters attack")
	foe.enemy_step(DT)
	check(hero.hp == hp_before - 1, "enemy active frame damages hero")
	check(not hero.receive_hit(-1, 1), "hero invulnerability rejects another hit")
	for i in 4:
		foe.enemy_step(DT)
	check(foe.state == "recover", "enemy finishes active window")
	for i in 30:
		foe.enemy_step(DT)
	check(foe.state == "patrol", "enemy recovers")
	foe.hp = 1
	check(foe.receive_hit(1, 1) and foe.state == "dead", "enemy can die")
	check(not foe.receive_hit(1, 1), "dead enemy cannot take another hit")
	await steps(4)
	check(room.mode == "clear", "enemy death clears room after hit freeze")
	reset_pair()
	hero.hp = 1
	hero.receive_hit(-1, 1)
	room._physics_process(DT)
	check(room.mode == "defeat", "hero death ends room")
	reset_pair()
	room.toggle_pause()
	var old_position: Vector2 = hero.position
	Input.action_press("right")
	await steps(4)
	Input.action_release("right")
	check(room.mode == "pause" and hero.position == old_position, "pause stops simulation")
	room.activate()
	check(room.mode == "play", "resume returns to play")
	# Test real combo advancement and reset without a target in range.
	hero.strike = 0
	hero.change("sword")
	for strike_index in 3:
		hero.queued = true
		var duration: int = hero.total_frames()
		for i in duration:
			hero.hero_step(DT)
		check(hero.strike == mini(strike_index + 1, 2), "combo advances through strike %d" % (strike_index + 1))
	check(hero.state == "idle", "combo ends after third strike")
	reset_pair()
	await steps(2)
	hero.position.y -= 12
	hero.velocity.y = 150
	await steps(1)
	Input.action_press("jump")
	await steps(1)
	Input.action_release("jump")
	await steps(4)
	check(hero.velocity.y < 0, "jump buffered before landing fires on contact")
	for action in ["left", "right", "jump", "dash", "attack", "start", "pause"]:
		var has_key := false
		var has_pad := false
		for event in InputMap.action_get_events(action):
			has_key = has_key or event is InputEventKey
			has_pad = has_pad or event is InputEventJoypadButton
		check(has_key and has_pad, action + " has keyboard and controller bindings")

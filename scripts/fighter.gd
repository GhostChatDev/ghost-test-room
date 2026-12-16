extends CharacterBody2D

signal landed_hit
signal changed_state(value: String)
var enemy := false
var target: CharacterBody2D
var hp: int
var facing := 1.0
var state := "idle"
var age := 0
var strike := 0
var queued := false
var struck := false
var grace := 0.0
var buffer := 0.0
var dash_left := 0.0
var cooldown := 0.0
var hurt_left := 0.0
var immune := 0.0
var origin_x := 0.0

func _ready() -> void:
	hp = int(Tune.n("enemy_hp" if enemy else "hero_hp"))
	origin_x = position.x
	collision_layer = 4 if enemy else 2
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = body_size()
	shape.shape = box
	add_child(shape)

func change(next: String) -> void:
	state = next
	age = 0
	struck = false
	changed_state.emit(state)

func tick(dt: float) -> void:
	immune = maxf(0, immune - dt)
	cooldown = maxf(0, cooldown - dt)
	hurt_left = maxf(0, hurt_left - dt)
	if state == "dead":
		return
	if hurt_left > 0:
		velocity.y += Tune.gravity() * dt
		move_and_slide()
		queue_redraw()
		return
	if state == "hurt":
		change("patrol" if enemy else "idle")
	if enemy:
		enemy_step(dt)
	else:
		hero_step(dt)
	move_and_slide()
	queue_redraw()

func hero_step(dt: float) -> void:
	var direction := Input.get_axis("left", "right")
	buffer = Tune.n("jump_buffer_s") if Input.is_action_just_pressed("jump") else maxf(0, buffer - dt)
	grace = Tune.n("grace_s") if is_on_floor() else maxf(0, grace - dt)
	if Input.is_action_just_pressed("attack"):
		if state != "sword" and dash_left <= 0:
			strike = 0
			queued = false
			change("sword")
		elif state == "sword" and total_frames() - age <= Tune.n("combo_buffer_frames"):
			queued = true
	if state == "sword":
		velocity.x = move_toward(velocity.x, 0, run_speed() / Tune.n("brake_s") * dt)
		var start := Tune.frames("combo_startup_frames", strike)
		var active := Tune.frames("combo_active_frames", strike)
		if age >= start and age < start + active:
			try_hit(Tune.n("sword_reach_px"), Tune.n("sword_height_px"))
		age += 1
		if age >= total_frames():
			if queued and strike < 2:
				strike += 1
				queued = false
				change("sword")
			else:
				change("idle")
	else:
		if direction != 0:
			facing = signf(direction)
		if Input.is_action_just_pressed("dash") and cooldown <= 0 and dash_left <= 0:
			dash_left = Tune.n("dash_duration_s")
			cooldown = Tune.n("dash_cooldown_s")
		if dash_left > 0:
			dash_left = maxf(0, dash_left - dt)
			velocity = Vector2(facing * Tune.n("dash_tiles_per_s") * Tune.n("tile_px"), 0)
			return
		var ramp := Tune.n("accel_s") if direction != 0 else Tune.n("brake_s")
		velocity.x = move_toward(velocity.x, direction * run_speed(), run_speed() / ramp * dt)
		if (buffer > 0 or Input.is_action_just_pressed("jump")) and (grace > 0 or is_on_floor()):
			velocity.y = -Tune.jump_speed() - Tune.gravity() * dt / 2.0
			grace = 0
			buffer = 0
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= Tune.n("jump_cut_multiplier")
	velocity.y += Tune.gravity() * (Tune.n("fall_multiplier") if velocity.y >= 0 else 1.0) * dt

func enemy_step(dt: float) -> void:
	var gap: Vector2 = target.position - position
	match state:
		"idle", "patrol", "chase":
			change("chase" if absf(gap.x) < Tune.n("enemy_notice_px") else "patrol")
			if state == "chase":
				facing = signf(gap.x) if gap.x != 0 else facing
				velocity.x = facing * Tune.n("enemy_chase_px_per_s")
				if absf(gap.x) <= Tune.n("enemy_attack_distance_px") and absf(gap.y) < Tune.n("enemy_attack_height_px"):
					change("warning")
					velocity.x = 0
			else:
				if absf(position.x - origin_x) > Tune.n("enemy_patrol_half_width_px") or is_on_wall():
					facing = -facing
				velocity.x = facing * Tune.n("enemy_patrol_px_per_s")
		"warning":
			age += 1
			if age >= int(Tune.n("enemy_warning_frames")):
				change("attack")
		"attack":
			try_hit(Tune.n("enemy_reach_px"), Tune.n("enemy_attack_height_px"))
			age += 1
			if age >= int(Tune.n("enemy_active_frames")):
				change("recover")
		"recover":
			age += 1
			if age >= int(Tune.n("enemy_recovery_frames")):
				change("patrol")
	velocity.y += Tune.gravity() * dt

func run_speed() -> float:
	return Tune.n("run_tiles_per_s") * Tune.n("tile_px")

func total_frames() -> int:
	return Tune.frames("combo_startup_frames", strike) + Tune.frames("combo_active_frames", strike) + Tune.frames("combo_recovery_frames", strike)

func body_size() -> Vector2:
	return Vector2(Tune.n("body_width_px"), Tune.n("body_height_px"))

func hit_rect(reach: float, height: float) -> Rect2:
	return Rect2(Vector2(0 if facing > 0 else -reach, -height / 2), Vector2(reach, height))

func try_hit(reach: float, height: float) -> void:
	if struck or target == null or target.state == "dead":
		return
	var blade := hit_rect(reach, height)
	blade.position += position
	var size: Vector2 = target.body_size()
	if blade.intersects(Rect2(target.position - size / 2.0, size)):
		struck = true
		if target.receive_hit(facing, int(Tune.n("enemy_damage" if enemy else "hero_damage"))):
			landed_hit.emit()

func receive_hit(direction: float, damage: int) -> bool:
	if immune > 0 or state == "dead":
		return false
	hp = maxi(0, hp - damage)
	velocity = Vector2(direction * Tune.n("knockback_px_per_s"), -Tune.n("knockback_lift_px_per_s"))
	hurt_left = Tune.n("hurt_s")
	immune = 0.0 if enemy else Tune.n("hero_invulnerable_s")
	dash_left = 0
	queued = false
	change("dead" if hp == 0 else "hurt")
	queue_redraw()
	return true

func _draw() -> void:
	var color := Color("f4bd67") if enemy else Color("75e1dc")
	if state == "dead":
		draw_rect(Rect2(-20, 15, 40, 7), color.darkened(0.5))
		return
	if immune > 0 and Engine.get_physics_frames() % 6 < 3:
		color = Color.WHITE
	if enemy:
		draw_colored_polygon(PackedVector2Array([Vector2(0, -24), Vector2(17, 0), Vector2(12, 22), Vector2(-12, 22), Vector2(-17, 0)]), color)
	else:
		draw_rect(Rect2(-body_size() / 2.0, body_size()), color)
	draw_rect(Rect2(facing * 7 - 3, -13, 6, 6), Color("152337"))
	if state == "warning":
		draw_line(Vector2(-18, -36), Vector2(18, -36), color, 4)
		draw_line(Vector2(0, -48), Vector2(0, -40), color, 4)
	if state == "attack":
		draw_rect(hit_rect(Tune.n("enemy_reach_px"), Tune.n("enemy_attack_height_px")), Color(1, 0.5, 0.3, 0.6))
	if state == "sword":
		var active := age > Tune.frames("combo_startup_frames", strike) and age <= Tune.frames("combo_startup_frames", strike) + Tune.frames("combo_active_frames", strike)
		draw_rect(hit_rect(Tune.n("sword_reach_px"), Tune.n("sword_height_px")), Color(0.8, 1, 1, 0.7 if active else 0.12), active, -1.0 if active else 2.0)

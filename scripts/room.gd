extends Node2D

const Fighter = preload("res://scripts/fighter.gd")
var hero: CharacterBody2D
var enemy: CharacterBody2D
var mode := "start"
var freeze := 0
var hud: Label
var menu: Button
var clock := 0
var consume_menu_input := false
var solids: Array[Rect2] = [Rect2(0, 520, 960, 32), Rect2(0, 72, 24, 448), Rect2(936, 72, 24, 448), Rect2(220, 432, 180, 18), Rect2(510, 344, 180, 18)]

func _ready() -> void:
	for rect: Rect2 in solids:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		body.position = rect.get_center()
		body.add_child(shape)
		add_child(body)
	hero = Fighter.new()
	enemy = Fighter.new()
	enemy.enemy = true
	hero.position = Vector2(100, 498)
	enemy.position = Vector2(790, 498)
	add_child(hero)
	add_child(enemy)
	hero.target = enemy
	enemy.target = hero
	hero.landed_hit.connect(impact)
	enemy.landed_hit.connect(impact)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(32, 12)
	hud.add_theme_font_size_override("font_size", 18)
	layer.add_child(hud)
	menu = Button.new()
	menu.position = Vector2(355, 160)
	menu.size = Vector2(250, 58)
	menu.text = "Start room · Enter / A"
	menu.pressed.connect(activate)
	layer.add_child(menu)
	var pause := Button.new()
	pause.text = "Pause"
	pause.position = Vector2(830, 12)
	pause.size = Vector2(100, 48)
	pause.pressed.connect(toggle_pause)
	layer.add_child(pause)
	var help := Label.new()
	help.text = "A/D / arrows: run    Space: jump    Shift: dash    J: sword\nPad: stick / d-pad · A jump · B dash · X sword · Menu pause"
	help.position = Vector2(32, 76)
	layer.add_child(help)
	var labels := ["Left", "Right", "Jump", "Dash", "Sword"]
	var actions := ["left", "right", "jump", "dash", "attack"]
	for i: int in range(actions.size()):
		var touch := TouchScreenButton.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(88, 72)
		touch.shape = shape
		touch.position = Vector2(65 + i * 100 if i < 2 else 665 + (i - 2) * 104, 592)
		touch.action = actions[i]
		layer.add_child(touch)
		var label := Label.new()
		label.text = labels[i]
		label.position = touch.position - Vector2(30, 12)
		layer.add_child(label)
	queue_redraw()

func activate() -> void:
	if mode == "clear" or mode == "defeat":
		get_tree().reload_current_scene()
		return
	mode = "play"
	consume_menu_input = true
	menu.hide()
	print("ROOM: play")

func toggle_pause() -> void:
	if mode == "play":
		mode = "pause"
		menu.text = "Resume · Enter / A"
		menu.show()
	elif mode == "pause":
		activate()

func impact() -> void:
	freeze = int(Tune.n("hit_freeze_frames"))
	print("HIT: combo=%d hero_hp=%d enemy_hp=%d freeze=%d" % [hero.strike + 1, hero.hp, enemy.hp, freeze])

func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("pause"):
		toggle_pause()
	if Input.is_action_just_pressed("start") and mode != "play":
		activate()
	hud.text = "SPARRING ROOM   ·   Hero %d/%d   Enemy %d/%d\n%s   ·   Combo %d   ·   Enemy: %s" % [hero.hp, Tune.n("hero_hp"), enemy.hp, Tune.n("enemy_hp"), mode.to_upper(), hero.strike + 1, enemy.state]
	if mode != "play":
		return
	# Wait for release: a menu confirmation must never become a gameplay tap.
	if consume_menu_input:
		if not Input.is_action_pressed("start") and not Input.is_action_pressed("jump") and not Input.is_action_pressed("pause"):
			consume_menu_input = false
		return
	if freeze > 0:
		freeze -= 1
		# Preserve attack/jump taps made during the tiny world freeze.
		if Input.is_action_just_pressed("attack") and hero.state == "sword":
			hero.queued = true
		if Input.is_action_just_pressed("jump"):
			hero.buffer = Tune.n("jump_buffer_s")
		return
	hero.tick(dt)
	if freeze == 0:
		enemy.tick(dt)
	if hero.hp <= 0 or enemy.hp <= 0:
		mode = "defeat" if hero.hp <= 0 else "clear"
		menu.text = ("Defeated" if hero.hp <= 0 else "Room clear") + " · Retry"
		menu.show()
	clock += 1
	if clock % int(Tune.n("physics_hz")) == 0:
		print("ROOM: hero=%s velocity=%s enemy=%s state=%s" % [hero.position, hero.velocity, enemy.position, enemy.state])

func _draw() -> void:
	for rect: Rect2 in solids:
		draw_rect(rect, Color("33475b"))
		draw_line(rect.position, rect.position + Vector2(rect.size.x, 0), Color("8192a3"), 2)
	for i: int in range(5):
		draw_rect(Rect2(21 + i * 100 if i < 2 else 621 + (i - 2) * 104, 556, 88, 72), Color("33475b"), false, 2)

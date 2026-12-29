class_name GameMain
extends Node
## Title, play, pause, end. build() makes the room and everyone in it new, under view.world.

enum Mode { TITLE, PLAY, PAUSE, WON, LOST }

const TAP_WAIT: int = 30                 # steps after the end in which a tap is still one of the fight

static var settings_file: String = "user://settings.cfg"      # a test uses its own

var mode: Mode = Mode.TITLE
var view := ActPixelView.new(GameData.PICTURE)
var hud := GameHud.new()
var room: GameRoom
var clock: int = 0                   # steps of this run
var combo: int = 0
var combo_left: int = 0
var menu: Array[String] = ["GO ON", "START AGAIN", "SOUND", "MUSIC", "LESS MOTION"]
var menu_at: int = 0
var settings: Dictionary = {"SOUND": 8, "MUSIC": 6, "LESS MOTION": 0}      # volumes 0..10
var _rested: int = 0                  # steps since the last change of mode


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ActInput.setup()
	if not InputMap.has_action("game_pause"):
		var key := InputEventKey.new()
		key.physical_keycode = KEY_ESCAPE
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_START
		button.device = -1
		InputMap.add_action("game_pause")
		InputMap.action_add_event("game_pause", key)
		InputMap.action_add_event("game_pause", button)
	var file := ConfigFile.new()
	file.load(settings_file)
	if OS.has_feature("pc"):             # a phone fills its screen anyway, and a page is left like any page
		menu.append_array(["FULL SCREEN", "QUIT"] as Array[String])
		settings["FULL SCREEN"] = 0
	settings.merge(file.get_value("game", "settings", {}), true)
	_apply()
	view.fills = true                    # sharp pixels that fill every window; false: only whole multiples, with a black frame
	add_child(view)
	view.world.process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.game = self
	view.hud.add_child(hud)
	if not OS.has_feature("web") or JavaScriptBridge.get_interface("window").RemiPage == null:      # the page of Remi Studio has its own buttons for thumbs
		TchPad.begin({"play": {"move": "cross", "buttons": GameData.THUMBS}, "menu": {"move": "cross", "buttons": [["A", "OK"]]}})
		TchPad.use("off")
	build()
	if GameData.MUSIC != "":
		SndBand.start(GameData.MUSIC)


func _exit_tree() -> void:
	get_tree().paused = false
	TchPad.finish()


## A phone: whoever leaves the game finds it waiting in its menu, and Back does what it does everywhere.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile")):
		if mode == Mode.PLAY:
			_hold()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		match mode:
			Mode.PLAY: _hold()
			Mode.PAUSE: _go_on()
			_: get_tree().quit()


## A finger anywhere on the title and at the end is enough.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and TchPad.on() and (mode == Mode.TITLE or (mode in [Mode.WON, Mode.LOST] and _rested > TAP_WAIT)):
		start()


func build() -> void:
	if room != null:
		room.free()
	room = _room()
	view.world.add_child(room)
	room.hero.control = func() -> int: return 0        # waits on the title
	room.hero.connected_hit.connect(func(move: String, result: String) -> void:
		if result == "hit":
			combo = combo + 1 if combo_left > 0 else 1
			combo_left = 60
			if move in GameData.FEEL.signature:
				SndBand.finale(1.2, ""))                 # the music stops for it and comes back on the bar
	room.hero.died.connect(func() -> void: _end(Mode.LOST, "ko"))


## Another kind of game may bring a room of its own: game/arena.gd (starters/jazz).
func _room() -> GameRoom:
	return load("res://game/arena.gd").new() if ResourceLoader.exists("res://game/arena.gd") else GameData.room()


func start() -> void:
	if mode != Mode.TITLE:
		build()
	clock = 0
	combo_left = 0
	SndBox.play("select")
	_go_on()


func _go_on() -> void:
	mode = Mode.PLAY
	_rested = 0
	TchPad.use("play")
	get_tree().paused = false
	room.hero.control = ActInput.read
	room.teaches = true
	room.hero.set("_before", 0x3ff)                    # the button that closed the menu is no jump


func _hold() -> void:
	mode = Mode.PAUSE
	menu_at = 0
	TchPad.use("menu")
	get_tree().paused = true


func _end(how: Mode, sound: String) -> void:
	mode = how
	_rested = 0
	TchPad.use("off")
	room.hero.there = how == Mode.WON
	SndBox.play(sound)
	room.hero.control = func() -> int: return 0
	room.teaches = false


func _physics_process(_delta: float) -> void:
	clock += int(mode != Mode.PAUSE and mode != Mode.WON)
	combo_left = maxi(combo_left - int(ActStep.running()), 0)
	_rested += 1
	ActHint.pad = ActHint.pad or TchPad.on()           # the hints show the round buttons that lie under the thumbs
	var jump := Input.is_action_just_pressed("act_jump")
	var pause := Input.is_action_just_pressed("game_pause")
	match mode:
		Mode.PLAY:
			if room.reached():
				ActJuice.burst(room.goal - Vector2(0, 36), 14, GameData.COLOURS.goal)      # the great one comes when his blade is up (room.gd)
				_end(Mode.WON, "level_up")
				SndBand.sting("won")
			elif pause:
				_hold()
		Mode.PAUSE when pause: _go_on()
		Mode.PAUSE: _menu(jump)
		_ when jump: start()
		Mode.TITLE: _choose()
	hud.queue_redraw()


## Who plays, if heroes were added (game/cast.gd): up and down on the title.
func _choose() -> void:
	var by := int(Input.is_action_just_pressed("act_down")) - int(Input.is_action_just_pressed("act_up"))
	if by != 0 and not GameCast.of("heroes").is_empty():
		GameCast.turn(by)
		SndBox.play("menu")
		build()


func _menu(chosen: bool) -> void:
	var down := int(Input.is_action_just_pressed("act_down")) - int(Input.is_action_just_pressed("act_up"))
	var side := int(Input.is_action_just_pressed("act_right")) - int(Input.is_action_just_pressed("act_left"))
	if down == 0 and side == 0 and not chosen:
		return
	SndBox.play("menu")
	menu_at = posmod(menu_at + down, menu.size())
	match menu[menu_at]:
		"GO ON" when chosen: _go_on()
		"START AGAIN" when chosen: start()
		"LESS MOTION", "FULL SCREEN" when chosen or side != 0: settings[menu[menu_at]] = 1 - int(settings[menu[menu_at]])
		"QUIT" when chosen: get_tree().quit()
		"SOUND", "MUSIC": settings[menu[menu_at]] = clampi(settings[menu[menu_at]] + side, 0, 10)
	_apply()
	var file := ConfigFile.new()
	file.set_value("game", "settings", settings)
	file.save(settings_file)


func _apply() -> void:
	SndBox.set_volume("Sfx", settings.SOUND / 10.0)
	SndBox.set_volume("Music", settings.MUSIC / 10.0)
	ActJuice.calm = settings["LESS MOTION"] == 1
	if "FULL SCREEN" in menu and (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != (settings["FULL SCREEN"] == 1):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings["FULL SCREEN"] == 1 else DisplayServer.WINDOW_MODE_WINDOWED)


func menu_word(i: int) -> String:
	match menu[i]:
		"SOUND", "MUSIC": return "%s %d" % [menu[i], settings[menu[i]]]
		"LESS MOTION", "FULL SCREEN": return "%s: %s" % [menu[i], ["OFF", "ON"][int(settings[menu[i]])]]
	return menu[i]


## A word of GameData.WORDS; for thumbs the one that names no key.
func word(name_: String) -> String:
	return GameData.WORDS.get(name_ + "_touch", GameData.WORDS[name_]) if TchPad.on() else GameData.WORDS[name_]

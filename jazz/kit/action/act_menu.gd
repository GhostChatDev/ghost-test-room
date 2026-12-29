class_name ActMenu
extends Node2D
## Pause and settings of a game, and any other short list of words: keyboard, controller and thumbs, sound volumes, less motion, remembered.
##   var menu := ActMenu.new(); menu.file = "user://my_game.cfg"; view.hud.add_child(menu)
##   menu.chosen.connect(func(word: String) -> void: ...)        START AGAIN, LEAVE and whatever you add to menu.pause_words
##   menu.may_pause = false                                      in a scene that nobody shall stop
##   menu.ask(["ONCE MORE", "LEAVE"], 200)                       a list of its own at the y of 200, the game goes on behind it
## Escape or Start opens and closes it. SOUND, MUSIC and LESS MOTION work by themselves (the buses Sfx and Music, ActJuice.calm).
## Letters of your own: menu.write = func(on: CanvasItem, at: Vector2, text: String, colour: Color) -> void, `at` is the middle of the upper edge.

signal chosen(word: String)
signal opened(is_open: bool)           # for other buttons on a touch screen: TchPad.use("menu" if is_open else "play")

const ACTION: String = "act_pause"
const BUSES: Dictionary = {"SOUND": "Sfx", "MUSIC": "Music"}
const GO_ON: String = "GO ON"
const CALM: String = "LESS MOTION"

var pause_words: Array[String] = [GO_ON, "START AGAIN", "SOUND", "MUSIC", CALM, "LEAVE"]
var file: String = ""                  # "" remembers nothing
var may_pause: bool = true
var words: Array[String] = []          # what is asked now; empty: closed
var at: int = 0
var settings: Dictionary = {"SOUND": 8, "MUSIC": 7, CALM: 0}       # volumes 0 to 10
var ink := Color("#d3e3b2")
var hot := Color("#ffb35e")
var paper := Color(0.04, 0.03, 0.09, 0.86)
var line: int = 14                     # px from word to word
var write: Callable = func(on: CanvasItem, where: Vector2, text: String, colour: Color) -> void: ActText.write(on, where, text, colour, true)
var _top: int = -1                     # y of a list of its own, -1: the pause in the middle


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 100
	if InputMap.has_action(ACTION):
		return
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_START
	button.device = -1
	InputMap.add_action(ACTION)
	InputMap.action_add_event(ACTION, key)
	InputMap.action_add_event(ACTION, button)


func _ready() -> void:
	ActInput.setup()
	var cfg := ConfigFile.new()
	if file != "" and cfg.load(file) == OK:
		settings.merge(cfg.get_value("game", "settings", {}), true)
	_apply()


func _exit_tree() -> void:
	get_tree().paused = false


func ask(list: Array[String], y: int) -> void:
	words = list
	_top = y
	at = 0
	opened.emit(true)


func close() -> void:
	words = []
	get_tree().paused = false
	opened.emit(false)


func is_pause() -> bool:
	return not words.is_empty() and _top < 0


func _physics_process(_delta: float) -> void:
	queue_redraw()
	if Input.is_action_just_pressed(ACTION):
		if is_pause():
			close()
		elif may_pause and words.is_empty():
			words = pause_words
			_top = -1
			at = 0
			get_tree().paused = true
			opened.emit(true)
	elif not words.is_empty():
		_steer(int(Input.is_action_just_pressed("act_down")) - int(Input.is_action_just_pressed("act_up")), int(Input.is_action_just_pressed("act_right")) - int(Input.is_action_just_pressed("act_left")),
				Input.is_action_just_pressed("act_jump") or Input.is_action_just_pressed("act_attack") or Input.is_action_just_pressed("ui_accept"))


func _steer(down: int, side: int, yes: bool) -> void:
	at = posmod(at + down, words.size())
	var word := words[at]
	if BUSES.has(word) and side != 0:
		settings[word] = clampi(settings[word] + side, 0, 10)
	elif word == CALM and (side != 0 or yes):
		settings[CALM] = 1 - int(settings[CALM])
	elif yes and not BUSES.has(word):
		close()
		if word != GO_ON:
			chosen.emit(word)
		return
	else:
		return
	_apply()
	if file != "":
		var cfg := ConfigFile.new()
		cfg.set_value("game", "settings", settings)
		cfg.save(file)


func _apply() -> void:
	ActJuice.calm = int(settings[CALM]) == 1
	for word: String in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[word])
		if bus < 0:
			bus = AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(bus, BUSES[word])
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(pow(settings[word] / 10.0, 2.0), 0.0001)))
		AudioServer.set_bus_mute(bus, settings[word] <= 0)


## What stands there for a word: with its bar or its switch.
func label(word: String) -> String:
	if BUSES.has(word):
		return "%s  %s%s" % [word, "=".repeat(settings[word]), "-".repeat(10 - int(settings[word]))]
	return "%s  %s" % [word, "ON" if int(settings[CALM]) == 1 else "OFF"] if word == CALM else word


func _draw() -> void:
	if words.is_empty():
		return
	var picture := get_viewport_rect().size
	var top := _top if _top >= 0 else roundi((picture.y - words.size() * line) * 0.5)
	if _top < 0:
		draw_rect(Rect2(Vector2.ZERO, picture), Color(paper, 0.45))
		draw_rect(Rect2(picture.x * 0.5 - 84, top - 14, 168, words.size() * line + 22), paper)
	for i in words.size():
		write.call(self, Vector2(roundi(picture.x * 0.5), top + i * line), label(words[i]) if i != at else "- %s -" % label(words[i]), hot if i == at else ink)

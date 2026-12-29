extends TestKit
## The game on a phone: thumbs begin it, walk, jump, cut, pause and go on; Back and leaving the app do what they do on a phone.

const SCREENS: Array[Vector2i] = [Vector2i(780, 360), Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(390, 844)]      # sideways, a monitor, a tablet, upright

var game: GameMain
var pad: TchPad


func run() -> void:
	GameMain.settings_file = "user://test_thumbs.cfg"
	DirAccess.remove_absolute(GameMain.settings_file)
	check(TchLayout.problems({"buttons": GameData.THUMBS}).is_empty(), "the buttons in GameData.THUMBS can be laid out %s" % [TchLayout.problems({"buttons": GameData.THUMBS})])
	TchPad.fingers = true
	game = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	pad = TchPad._one
	await frames(5)
	check(pad.spots.buttons.is_empty() and not "PRESS" in game.word("begin"), "the title shows no buttons and says that one taps: %s" % game.word("begin"))
	for size in SCREENS:
		await _on(size)
	root.size = SCREENS[0]
	await frames(3)
	var hero := game.room.hero
	var from := hero.position.x
	_touch(0, pad.spots.pad.at + Vector2(pad.spots.pad.r * 0.7, 0), true)
	await frames(30)
	check(hero.position.x > from + hero.size.x, "the thumb on the left sends him to the right")
	_touch(0, Vector2.ZERO, false)
	await frames(10)
	var ground := hero.position.y
	var highest := 0.0
	await _tap(_at("A"))
	for i in 30:
		await physics_frame
		highest = maxf(highest, ground - hero.position.y)
	check(highest > hero.size.y * 0.3, "A jumps: %.0f px" % highest)
	await frames(30)
	var blows: Array[String] = []
	hero.attacked.connect(func(move: String) -> void: blows.append(move))
	await _tap(_at("X"))
	await frames(10)
	check(not blows.is_empty(), "X cuts: %s" % [blows])
	await _tap(_at("START"))
	check(game.mode == GameMain.Mode.PAUSE, "the two lines pause")
	_touch(1, pad.spots.pad.at + Vector2(0, pad.spots.pad.r * 0.7), true)
	await frames(3)
	_touch(1, Vector2.ZERO, false)
	await frames(6)
	check(game.menu_at == 1, "the thumb on the left goes down in the menu")
	_touch(1, pad.spots.pad.at - Vector2(0, pad.spots.pad.r * 0.7), true)
	await frames(3)
	_touch(1, Vector2.ZERO, false)
	await frames(6)
	await _tap(_at("A"))
	check(game.mode == GameMain.Mode.PLAY, "OK goes on")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.mode == GameMain.Mode.PAUSE and paused, "Back holds the game")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.mode == GameMain.Mode.PLAY and not paused, "Back once more goes on")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(game.mode == GameMain.Mode.PAUSE, "whoever leaves the app finds the game waiting")
	game._go_on()
	game._end(GameMain.Mode.LOST, "ko")
	await _tap(root.get_visible_rect().size * 0.5)
	check(game.mode == GameMain.Mode.LOST, "a tap that belonged to the fight begins nothing")
	await frames(GameMain.TAP_WAIT)
	await _tap(root.get_visible_rect().size * 0.5)
	check(game.mode == GameMain.Mode.PLAY, "a later one begins again")
	check(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Back does not throw anybody out of the game")
	game.queue_free()
	await frames(3)
	check(not is_instance_valid(pad), "the buttons go with the game")
	TchPad.fingers = false
	DirAccess.remove_absolute(GameMain.settings_file)


## On this screen a tap begins, and every button lies inside it and beside the others.
func _on(size: Vector2i) -> void:
	root.size = size
	game._end(GameMain.Mode.WON, "select")
	await frames(GameMain.TAP_WAIT + 2)
	await _tap(root.get_visible_rect().size * 0.5)
	check(game.mode == GameMain.Mode.PLAY, "%s: a tap in the middle begins" % size)
	var all: Array = pad.spots.buttons + [pad.spots.pad]
	var screen := root.get_visible_rect()
	var out := all.filter(func(b: Dictionary) -> bool: return not screen.encloses(Rect2(b.at - Vector2.ONE * b.r, Vector2.ONE * b.r * 2.0)))
	var over := all.filter(func(b: Dictionary) -> bool: return all.any(func(c: Dictionary) -> bool: return c != b and b.at.distance_to(c.at) < b.r + c.r))
	check(all.size() == GameData.THUMBS.size() + 2 and out.is_empty() and over.is_empty(), "%s: all buttons lie on the screen, none over another" % size)


func _at(which: String) -> Vector2:
	return pad.spots.buttons.filter(func(b: Dictionary) -> bool: return b.name == which)[0].at


func _touch(finger: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = root.get_final_transform() * at
	e.pressed = down
	Input.parse_input_event(e)


func _tap(at: Vector2) -> void:
	_touch(5, at, true)
	await frames(2)
	_touch(5, at, false)
	await frames(6)

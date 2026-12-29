extends TestKit
## Pause and settings (ActMenu), and the pictures of buttons (ActHint).

const FILE: String = "user://test_act_menu.cfg"

var got: Array[String] = []
var open: Array[bool] = []


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	await _pause()
	await _list()
	await _hints()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


func _make() -> ActMenu:
	var m := ActMenu.new()
	m.file = FILE
	m.chosen.connect(func(w: String) -> void: got.append(w))
	m.opened.connect(func(o: bool) -> void: open.append(o))
	root.add_child(m)
	return m


func _press(action: String) -> void:
	await tap(action)
	await frames(2)


func _pause() -> void:
	var m := _make()
	await _press("act_down")
	check(m.words.is_empty() and not paused, "closed: the buttons are the game's")
	await _press("act_pause")
	check(m.is_pause() and paused and open == [true], "pause: everything stands")
	await _press("act_down")
	await _press("act_down")
	check(m.words[m.at] == "SOUND", "down twice: the sound")
	for i in 3:
		await _press("act_left")
	var bus := AudioServer.get_bus_index("Sfx")
	check(m.settings.SOUND == 5 and absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.25)) < 0.1, "left three times: quieter, and it is heard at once")
	await _press("act_jump")
	check(m.is_pause() and got.is_empty(), "yes on a volume does nothing")
	await _press("act_down")
	await _press("act_down")
	await _press("act_jump")
	check(ActJuice.calm and "ON" in m.label("LESS MOTION"), "less motion is on")
	await _press("act_pause")
	check(not paused and m.words.is_empty() and open == [true, false], "pause again: it goes on")
	m.free()
	ActJuice.calm = false
	m = _make()
	check(m.settings.SOUND == 5 and ActJuice.calm, "the next time all is as it was left")
	m.may_pause = false
	await _press("act_pause")
	check(not paused, "in a scene nobody can stop it")
	m.may_pause = true
	await _press("act_pause")
	await _press("act_up")
	await _press("act_jump")
	check(got == ["LEAVE"] and not paused, "up from the first is the last: %s" % [got])
	m.free()
	ActJuice.calm = false


func _list() -> void:
	got.clear()
	var m := _make()
	ActJuice.calm = false
	m.ask(["ONCE MORE", "PRACTICE"], 200)
	await frames(3)
	check(not paused and not m.is_pause(), "a list of its own: the game goes on behind it")
	await _press("act_down")
	await _press("act_attack")
	check(got == ["PRACTICE"] and m.words.is_empty(), "the blade says yes too")
	m.free()


func _hints() -> void:
	ActInput.setup()
	var who := ActBody.new()
	root.add_child(who)
	who.place(Vector2(100, 100))
	var state := {"done": false}
	var h := ActHint.over(who, ["act_up", "act_attack"], func() -> bool: return state.done, 10)
	await frames(8)
	check(not h.visible, "who does it at once never sees it")
	await frames(6)
	check(h.visible and h.position.y < 100 - who.size.y, "who waits sees it over the head")
	var stick := InputEventJoypadButton.new()
	stick.button_index = JOY_BUTTON_X
	stick.pressed = true
	Input.parse_input_event(stick)
	await frames(2)
	check(ActHint.pad, "a controller was touched: its buttons are shown")
	state.done = true
	await frames(2)
	check(not is_instance_valid(h), "done: gone")
	ActHint.pad = false
	who.free()

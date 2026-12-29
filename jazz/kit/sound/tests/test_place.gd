extends TestKit
## A sound is heard where its actor is seen: the picture of a game often has a camera of its own (a SubViewport), and the ear stands
## in the middle of the window. Recorded from the bus, because only that shows what comes out. And the very first sound is not lost.

class Doll extends Node2D:
	signal moved(what: String, how: Dictionary)


var ear := AudioEffectCapture.new()
var view: SubViewport
var cam: Camera2D
var hero: Doll


func run() -> void:
	SndBox.always = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED      # the same window in every project
	root.size = Vector2i(1280, 720)
	SndBox._make_buses()
	ear.buffer_length = 2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), ear, 0)
	var beep := SndChip.silence(0.2, 32000)
	SndTone.voice(beep, 32000, {"wave": "tri", "f0": 440.0, "len": 0.2, "vol": 0.5})
	SndLayers.add("beep", SndChip.stream(beep, 32000))
	SndBox.add("beep", SndChip.stream(beep, 32000))
	_room()
	await _first()
	await _far()
	await _asked()
	_window()
	SndLayers._me.free()
	SndBox._box.free()
	SndBox.always = false
	await frames(2)
	OS.delay_msec(200)


## The picture of a game as ActPixelView makes it: 480 x 270 with its own camera, inside the window.
func _room() -> void:
	view = SubViewport.new()
	view.size = Vector2i(480, 270)
	view.add_to_group(SndBox.PICTURE)
	cam = Camera2D.new()
	view.add_child(cam)
	hero = Doll.new()
	view.add_child(hero)
	root.add_child(view)


func _first() -> void:
	check(SndLayers._me == null, "nothing has sounded yet")
	SndLayers.listen(hero, {"hit": "beep", "land": "beep"})
	hero.position = Vector2(700, 400)
	cam.position = hero.position
	cam.force_update_scroll()
	SndLayers._me._rng.seed = 7
	hero.moved.emit("land", {"weight": 2})
	check(SndLayers.history[-1].heard, "a hero who lands in the step he is made")
	var first := await _recorded()
	SndLayers._me._rng.seed = 7
	hero.moved.emit("land", {"weight": 2})
	var second := await _recorded()
	near(linear_to_db(first.length() / second.length()), 0.0, 1.0, "the very first sound of a game is as loud as the next: %.3f and %.3f" % [first.length(), second.length()])
	check(second.length() > 0.02, "and both are there")


func _far() -> void:
	var loud: Array[Vector2] = []
	for x: float in [240.0, 1200.0, 2400.0, 9000.0]:
		hero.position = Vector2(x, 400)
		cam.position = hero.position
		cam.force_update_scroll()
		SndLayers._me._rng.seed = 7
		hero.moved.emit("hit", {"weight": 3})
		loud.append(await _recorded())
	print("a blow at 240, 1200, 2400, 9000 px, left and right: ", loud)
	check(loud.all(func(v: Vector2) -> bool: return absf(linear_to_db(v.length() / loud[0].length())) < 0.5), "however far she runs, she is as loud: %s" % [loud])
	check(loud.all(func(v: Vector2) -> bool: return absf(linear_to_db(v.x / v.y)) < 0.5), "and in the middle, where she is seen")
	SndLayers._me._rng.seed = 7
	SndLayers.play("hit", {"weight": 3}, null, {"hit": "beep"})
	var flat := await _recorded()
	near(linear_to_db(loud[0].length() / flat.length()), 0.0, 0.5, "in the middle of the picture it is as loud as it was measured, without a place")
	hero.moved.emit("hit", {"weight": 3, "at": hero.position + Vector2(220, 0)})
	var right := await _recorded()
	check(right.y > right.x * 1.2 and right.length() > loud[0].length() * 0.4 and right.length() < loud[0].length() * 0.8, "at the right edge she is heard at the right, a little softer: %s" % right)


## SndBox is told a place only, so it asks the picture of the game; a node knows its own.
func _asked() -> void:
	hero.position = cam.position
	SndBox.play("beep", hero.position, 0.0)
	var middle := await _recorded()
	SndBox.play("beep", hero, 0.0)
	var node := await _recorded()
	SndBox.play("beep", null, 0.0)
	var flat := await _recorded()
	check(middle.length() > 0.02 and absf(linear_to_db(middle.x / middle.y)) < 0.5, "SndBox hears the middle of the picture in the middle: %s" % middle)
	near(node.length(), middle.length(), 0.004, "a node instead of a place is the same")
	check(flat.length() > 0.02, "and without a place it is everywhere")


## Without a picture of its own the window has the camera, and the engine does it. In a wide window a sound carries as far on the picture.
func _window() -> void:
	view.remove_from_group(SndBox.PICTURE)
	check(SndBox.heard_at(Vector2(900, 20)) == Vector2(900, 20) and SndBox.heard_at(Vector3.ONE) == Vector3.ONE and SndBox.heard_at(null) == null, "a place in the window stays as it is")
	near((SndBox.heard_at(hero) as Vector2).x, root.get_visible_rect().size.x / 2.0, 0.6, "a node in a picture nobody named is placed too")
	var p: AudioStreamPlayer2D = SndBox.make_player("2d")
	root.size = Vector2i(3840, 2160)
	SndBox.put(p, Vector2(0, 0))
	check(root.get_visible_rect().size.x == 3840.0 and p.max_distance > 3840.0, "in a window of 3840 the edge of the picture is not silent: %.0f" % p.max_distance)
	p.free()
	view.free()


## Loudness left and right of the next 0.3 s, at the pace of a real game: the engine moves a sound once a step.
func _recorded() -> Vector2:
	ear.clear_buffer()
	var all := AudioServer.get_mix_rate() * 0.3
	for i in 200:                      # on a busy machine the engine mixes late: it is over when so much has been mixed, not when the time is up
		await frames(1)
		OS.delay_msec(15)
		if i >= 19 and ear.get_frames_available() >= all:
			break
	var got := ear.get_buffer(ear.get_frames_available())
	var sum := Vector2.ZERO
	for s in got:
		sum += s * s
	await frames(20)
	return Vector2(sqrt(sum.x), sqrt(sum.y)) / sqrt(AudioServer.get_mix_rate() * 0.2)

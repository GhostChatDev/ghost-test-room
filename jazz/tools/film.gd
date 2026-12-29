extends SceneTree
## The bot plays the room and is filmed: one picture you can look at, shots/play.png, a frame every 45 steps. A single move: kit/look/film.gd.
##   godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s tools/film.gd        (on Linux without a screen: xvfb-run -a in front)

const ACROSS: int = 4
const EVERY: int = 45


func _initialize() -> void:
	_film.call_deferred()


func _film() -> void:
	var game: Node = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.start()
	var bot: RefCounted = load("res://tests/bot.gd").new(game.room)
	game.room.hero.control = bot.think
	var shots: Array[Image] = []
	for step in EVERY * 60:
		await physics_frame
		await RenderingServer.frame_post_draw
		if step % EVERY == 0 or game.mode != 1:
			shots.append(game.view.small.get_texture().get_image())
		if game.mode != 1:
			break
	var size := shots[0].get_size() + Vector2i(2, 2)
	var sheet := Image.create_empty(ACROSS * size.x, ceili(shots.size() / float(ACROSS)) * size.y, false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % ACROSS, i / ACROSS) * size)
	sheet.save_png("res://shots/play.png")
	print("shots/play.png: %d pictures" % shots.size())
	game.free()
	root.get_node("SndBox").free()                     # or Godot complains about sounds that still play
	await process_frame
	OS.delay_msec(200)
	quit()

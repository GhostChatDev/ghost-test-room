extends SceneTree
## Plays a whole game with its bot and keeps what is seen: single steps as pictures, a strip of many, or a movie with sound for people.
## Use play.sh; without a shell:  godot --rendering-driver opengl3 --fixed-fps 60 -s res://kit/look/play.gd -- bot=<script> at=600,620
##   scene=<path>    the game (left out: the main scene)          bot=<script>   with  static func play(game: Node, kind: String) -> void
##   kind=good       which player                                 steps=3600     the film is that long; or until the game says look_over() -> bool
##   at=600,620      these steps as pictures, exact px of a picture in the group game_picture, else of the window
##   from=600 to=700 every=5   a strip of them, `across=5` side by side      out=<folder>   where to (look_film/play)
## A bot that wants steps of its own game: `when=<word>`, then all numbers count from the step in which game.look_mark() -> String is that word.

var o: Dictionary = {}
var game: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var out := ProjectSettings.globalize_path(o.get("out", "res://look_film/play"))
	DirAccess.make_dir_recursive_absolute(out)
	var band := "res://kit/sound/snd_band.gd"
	if ResourceLoader.exists(band):              # a movie is not made in real time, so the music goes by steps
		load(band).set("follow", false)
	game = (load(o.get("scene", ProjectSettings.get_setting("application/run/main_scene"))) as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	if o.has("bot"):
		load(o.bot).call("play", game, o.get("kind", "good"))
	_paints(false)
	while o.has("when") and (game.call("look_mark") as String) != o.when:
		await physics_frame
	var wanted: Array[int] = []
	for s in (o.get("at", "") as String).split(",", false):
		wanted.append(s.to_int())
	var strip: Array[int] = []
	for i in range(o.get("from", "0").to_int(), o.get("to", "-1").to_int() + 1, maxi(o.get("every", "4").to_int(), 1)):
		strip.append(i)
	var steps: int = o.get("steps", str((wanted + strip + [0]).max() + 1)).to_int()
	var cells: Array[Image] = []
	for i in steps:
		_paints(range(i, i + 4).any(func(k: int) -> bool: return k in wanted or k in strip))
		await physics_frame
		await process_frame
		if i in wanted or i in strip:
			await RenderingServer.frame_post_draw
			var img := _picture()
			if i in strip:
				cells.append(img)
			if i in wanted:
				img.save_png(out.path_join("%s%04d.png" % [o.get("when", ""), i]))
		if game.has_method("look_over") and game.call("look_over"):
			break
	if not cells.is_empty():
		_lay(cells, o.get("across", "5").to_int()).save_png(out.path_join("strip.png"))
	print("LOOK: %s, %d pictures" % [out, wanted.size() + int(not cells.is_empty())])
	quit()


## Steps that nobody will see need no picture: many times faster. A movie needs them all.
func _paints(yes: bool) -> void:
	RenderingServer.render_loop_enabled = yes or Engine.get_write_movie_path() != ""


func _picture() -> Image:
	var small := get_first_node_in_group("game_picture") as Viewport
	var img := (small if small != null else root as Viewport).get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


static func _lay(cells: Array[Image], across: int) -> Image:
	var s := cells[0].get_size() + Vector2i(4, 4)
	var all := Image.create_empty(s.x * mini(across, cells.size()), s.y * ceili(float(cells.size()) / across), false, Image.FORMAT_RGB8)
	for i in cells.size():
		all.blit_rect(cells[i], Rect2i(Vector2i.ZERO, cells[i].get_size()), Vector2i(i % across, i / across) * s)
	return all

extends TestKit
## Films a small game (look_dummy_game.gd) that its bot plays: pictures of the wanted steps, a strip, and a clip with sound that ends with the game.

const GAME: String = "res://kit/look/tests/look_dummy_game.gd"


func run() -> void:
	if OS.execute("sh", ["-c", "command -v xvfb-run"]) != 0:
		print("NOT CHECKED: no xvfb-run here, so nothing was filmed")
		check(OS.get_environment("GITHUB_ACTIONS") == "" or OS.get_name() == "macOS", "the build machine must have xvfb-run, or nobody checks the films")
		return
	var out := ProjectSettings.globalize_path("user://look_play_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(out)
	var scene := FileAccess.open(out + "/game.tscn", FileAccess.WRITE)
	scene.store_string("[gd_scene load_steps=2 format=3]\n[ext_resource type=\"Script\" path=\"%s\" id=\"1\"]\n[node name=\"Game\" type=\"Node2D\"]\nscript = ExtResource(\"1\")\n" % GAME)
	scene.close()
	var words := ["scene=%s/game.tscn" % out, "bot=" + GAME, "out=" + out, "size=400x200"]
	var told := _play(words + ["when=far", "at=0,10", "from=0", "to=20", "every=5", "across=3"])
	check(told[0] == 0 and "SCRIPT ERROR" not in told[1], "it films: %s" % told[1])
	var a := _block(out + "/far0000.png")
	var b := _block(out + "/far0010.png")
	check(a >= 156 and a <= 172, "`when` waits for the word of the game: the block is at %d" % a)
	check(b - a == 40, "ten steps later it is 40 px farther: %d" % (b - a))
	var strip := Image.load_from_file(out + "/strip.png")
	check(strip != null and strip.get_size() == Vector2i(404 * 3, 204 * 2), "five steps, three side by side")
	if OS.execute("sh", ["-c", "command -v ffmpeg ffprobe"]) == 0:
		told = _play(words + ["steps=600", "movie=%s/clip.mp4" % out])
		var seen: Array = []
		OS.execute("ffprobe", ["-v", "error", "-show_entries", "stream=codec_type,duration", "-of", "csv=p=0", out + "/clip.mp4"], seen)
		check("video" in seen[0] and "audio" in seen[0], "a clip with picture and sound: %s" % told[1])
		var long := float(seen[0].get_slice("video,", 1))
		check(long > 1.2 and long < 2.5, "it ends when the game says so: %.1f s" % long)
	else:
		print("NOT CHECKED: no ffmpeg here, so no clip was made")
	OS.execute("rm", ["-rf", out])


func _play(words: Array) -> Array:
	var said: Array = []
	var code := OS.execute("bash", [ProjectSettings.globalize_path("res://kit/look/play.sh")] + words, said, true)
	return [code, said[0]]


## x of the first orange point, -1: none.
func _block(file: String) -> int:
	var i := Image.load_from_file(file) if FileAccess.file_exists(file) else null
	if i != null:
		for x in i.get_width():
			if i.get_pixel(x, 90).r > 0.8:
				return x
	return -1

extends TestKit
## Films a drawn swordsman (look_dummy.gd) in a second program that draws (needs xvfb-run): the sound blow must get no complaint,
## each planted fault its own one and no other. Then the command itself: a clip with sound, and what it says without ffmpeg.

const STAGE: String = "stage=kit/look/tests/look_dummy.gd"
const WANTED: Dictionary = {"clean": [], "torn": ["torn"], "smear": ["smear_off"], "hidden": ["hidden"], "no_windup": ["no_windup"], "slide": ["feet_slide"], "button": [],
	"inside": [], "inside_off": ["smear_off"], "early": ["strike_early", "no_windup"], "painted": [], "sheathed": [], "named": ["smear_off"]}

var out: String = ""


func run() -> void:
	var found: Array = []
	if OS.execute("sh", ["-c", "command -v xvfb-run"], found) != 0:
		print("NOT CHECKED: no xvfb-run here, so nothing was filmed")
		check(OS.get_environment("GITHUB_ACTIONS") == "", "the build machine must have xvfb-run, or nobody checks the films")
		return
	out = ProjectSettings.globalize_path("user://look_test_%d" % OS.get_process_id())
	OS.set_environment("SKIP_IMPORT", "1")
	_faults()
	_command()
	OS.execute("rm", ["-rf", out])


func _film(words: Array) -> Array:
	var said: Array = []
	var code := OS.execute("bash", [ProjectSettings.globalize_path("res://kit/look/film.sh")] + words + ["out=" + out], said, true)
	return [code, said[0]]


func _facts(name: String) -> Dictionary:
	var f: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s/facts.json" % [out, name]))
	return f if f is Dictionary else {}


func _faults() -> void:
	var told := _film(WANTED.keys() + [STAGE, "press=ui_accept:3-2", "movie=0"])
	check(told[0] == 0, "all moves are filmed")
	for move: String in WANTED:
		var f := _facts("look_dummy_" + move)
		check(not f.is_empty(), "%s: there are facts" % move)
		if f.is_empty():
			print(told[1])
			continue
		var ids: Array = (f.faults + f.hints).map(func(x: Dictionary) -> String: return x.id)
		check(ids == WANTED[move], "%s: complaints %s, wanted %s" % [move, ids, WANTED[move]])
	var clean := _facts("look_dummy_clean")
	check(clean.steps_of == {"startup": 8.0, "active": 4.0, "recovery": 14.0, "frozen": 5.0}, "the steps of each phase are counted: %s" % clean.steps_of)
	check(clean.contact.step == 11.0 and clean.contact.held_steps == 6.0, "the hit is seen in step 11 and stands 6 steps: %s" % clean.contact)
	if LookEye.kit_class("SndBox") != null:
		check(clean.sounds.at_hit == 2.0, "two sounds at the hit: %s" % clean.sounds)
	else:                                      # the viewer needs only the kit test
		check(clean.sounds.at_hit == null and clean.not_measured.any(func(u: String) -> bool: return u.begins_with("sounds")), "without a sound kit nothing is claimed about sounds, and it says so")
	check(_facts("look_dummy_button").steps_of == clean.steps_of, "a move started with a pressed button is the same blow")
	near(_facts("look_dummy_smear").smear.beside_px, 20.0, 4.0, "how far the smear floats beside the blade, px")
	near(_facts("look_dummy_slide").feet.slide_px, 27.0, 2.0, "how far the feet slide, px")
	check(_facts("look_dummy_torn").torn[0].gap_px > 5.0, "how far the blade is torn off: %s px" % _facts("look_dummy_torn").torn[0].gap_px)
	check(_facts("look_dummy_hidden").hidden.by_effects > 0.6, "how much the light hides: %s" % _facts("look_dummy_hidden").hidden.by_effects)
	var inside := _facts("look_dummy_inside")      # the smear hangs on the hero and nobody names it
	check(inside.smear.steps >= 3.0 and "nothing at rest" in inside.smear.by, "what hangs on the body and draws nothing at rest is taken for the smear, and that is said: %s" % inside.smear)
	near(_facts("look_dummy_inside_off").smear.beside_px, 20.0, 4.0, "how far it floats beside the blade, px")
	var drawn := _facts("look_dummy_sheathed")
	check(drawn.smear.steps == 0.0 and drawn.windup.from_rest > 0.4 and drawn.hidden.blade != null, "a blade that is hidden at rest is a part of the body, no smear: %s" % drawn.windup)
	check(_facts("look_dummy_named").smear.by == "look_smear()", "a smear that hangs on the body can be named")
	check(_facts("look_dummy_painted").smear.steps == 0.0 and _facts("look_dummy_painted").not_measured.any(func(u: String) -> bool: return "look_smear" in u), "a smear the body draws itself can't be told from the body, and that is said")
	for file: String in ["film.png", "shape.png", "path.png"]:
		var i := Image.load_from_file("%s/look_dummy_clean/%s" % [out, file])
		check(i != null and i.get_width() > 600 and _colours(i) > 8, "%s is a picture with something in it" % file)
	told = _film(["pair", "look_dummy_clean", "look_dummy_smear"])
	check(told[0] == 0 and FileAccess.file_exists(out + "/look_dummy_clean/pair.png"), "two films are laid one above the other")
	check("none -> smear_off" in told[1], "... and it says what became better or worse")


func _colours(i: Image) -> int:
	var seen := {}
	for y in range(0, i.get_height(), 5):
		for x in range(0, i.get_width(), 5):
			seen[i.get_pixel(x, y)] = true
	return seen.size()


func _command() -> void:
	var told := _film(["nothing_like_this", STAGE])
	check(told[0] != 0 and "clean torn smear" in told[1], "an unknown move is refused, and the known ones are named")
	OS.execute("rm", ["-rf", out + "/look_dummy_clean", out + "/look_dummy_torn"])
	told = _film(["clean", "nothing_like_this", "torn", STAGE, "movie=0"])
	check(not _facts("look_dummy_clean").is_empty() and not _facts("look_dummy_torn").is_empty(), "one wrong name in a list stops none of the others")
	check(told[0] != 0 and "nothing_like_this" in told[1], "... and it is told, and the command is red")
	OS.set_environment("FFMPEG", "no_such_program")
	told = _film(["clean", STAGE])
	check(told[0] == 0 and FileAccess.file_exists(out + "/movie.avi") and "no ffmpeg here" in told[1], "without ffmpeg the movie stays, and it says so")
	check("look_dummy_clean (before) above" in told[1], "the second film of a move is laid below the first one")
	OS.unset_environment("FFMPEG")
	if OS.execute("sh", ["-c", "command -v ffmpeg ffprobe"]) != 0:
		print("NOT CHECKED: no ffmpeg here, so no clip.mp4 was made")
		return
	told = _film(["clean", STAGE])
	var streams: Array = []
	OS.execute("ffprobe", ["-v", "error", "-show_entries", "stream=codec_type,duration", "-of", "csv=p=0", out + "/look_dummy_clean/clip.mp4"], streams)
	check("video" in streams[0] and "audio" in streams[0], "clip.mp4 has a picture and a sound track: %s" % streams[0].strip_edges().replace("\n", " "))
	check(float(streams[0].get_slice("video,", 1)) > 4.0, "it is shown in real time and slowly")
	check(not FileAccess.file_exists(out + "/movie.avi"), "the big movie is thrown away")

extends RefCounted
## A copy of the studio as one file (Download ZIP) leaves out the tunes that a command makes anew from the text beside them. Their tests then say which
## command that is and go on with what is there. A file that is missing and not in this list is red as ever.
## The list is that of .gitattributes in the studio: design/source/archive.test.js compares the two.

const LEFT_OUT: Array[String] = ["bands/held_moon.res", "songs/menu.wav", "songs/fight_1.wav", "songs/fight_2.wav", "songs/run_gun.wav", "songs/blade.wav",
	"songs/castle.wav", "songs/boss.wav"]


## True: the file is not in this copy, and that is on purpose. Says it once.
static func lacks(file: String) -> bool:
	var path := "res://kit/sound/" + file
	if FileAccess.file_exists(path) or not file in LEFT_OUT:
		return false
	print("NOT CHECKED: kit/sound/%s is not in a copy of the studio. Make it: godot --headless -s kit/sound/tools/make_sounds.gd -- %s, then --import" % [file, file.get_file().get_basename()])
	return true

extends SceneTree
## The one command of the studio. It needs only Godot, so the same line works on Windows, macOS and Linux:
##   godot --headless -s tools/studio.gd -- list                                    the kinds of game it can start
##   godot --headless -s tools/studio.gd -- new side-action ../my-game "My Game"    makes a small whole game, ready to be played.
##                                                                                  The folder is new, or a repository with only README, licence and .gitignore
##   godot --headless -s tools/studio.gd -- new side-action ../my-game "My Game" kits=pic,rig      the same with more kits
##   ... new side-action ../my-game "My Game" from=remi.json                        the same with all that was chosen in Remi Studio (web/remi): hero,
##                                                                                  colours, room, feel and sound, painted anew: about a minute
##   godot --headless -s tools/studio.gd -- check [folder] [words]                  imports, reads all code, runs all tests, compares the kits.
##                                                                                  About a minute, on a busy machine more than two
##   godot --headless -s tools/studio.gd -- shelf [words]                           free models, moves, shaders, pictures and add-ons; add <item> [folder] puts one into a game
##   godot --headless -s tools/studio.gd -- web [small|full]                        in a game: which template its page is made with. small: ours,
##                                                                                  which lies in the game; full: the official one
##   godot --headless -s tools/studio.gd -- level start foe gap up wide goal         in a side-action game: a new room from words (tools/level.gd),
##                                                                                  its place baked, and the test player sent through it
## `check` also works inside a game: every game gets its own copy of this file. With words only the tests with one of them in their path run.
## Tests that take a minute (kit.json or starter.json, "slow") run only when a word names them. Those of many seconds ("long") begin first.
## Code of others in addons/ is imported, but not read or tested here: it is not ours to judge.
## Exit code: 0 all good, 1 something is red or refused, 2 the command was not understood.

const KITS: String = "proof/arcade/kit"
const TEXT: Array[String] = ["gd", "md", "json", "txt", "cfg", "godot", "gdshader", "tscn"]     # their line ends may differ
const OTHERS: String = "addons/"
const APPS: Array[String] = [".mcp.json", ".cursor/mcp.json", ".vscode/mcp.json", ".codex/config.toml", ".gemini/settings.json", "opencode.json"]     # switch the Godot tools on
const OWN: Array[String] = ["README", "README.md", "LICENSE", "LICENSE.md", "LICENSE.txt", ".gitignore"]     # what a new repository of a person may hold already
const BESIDE: Array[String] = ["import", "uid"]          # Godot writes them again when it likes
const WEB: String = "tools/web/web.gd"
static var LIMIT: int = 1000 * (int(OS.get_environment("STUDIO_LIMIT")) if int(OS.get_environment("STUDIO_LIMIT")) > 0 else 120)     # ms one program may run; STUDIO_LIMIT is in seconds
const LONG: String = "about a minute, on a busy machine more than two: give it five, it ends with a line CHECK"
const RED: String = "(?m)^.*(SCRIPT ERROR|Parse Error|^ERROR|^FAIL:).*(\\n +at: .*)?"

var home: String = ProjectSettings.globalize_path((get_script() as Script).resource_path).get_base_dir().get_base_dir()
var logs: DirAccess = _temp()                            # what the programs say that it runs. Gone when the command ends
var red: int = 0
var judged: int = 0                                      # programs that ran and were read: as many as were asked for, or it is red
var blind: int = 0                                       # tests that could not check all they want, for want of a screen for example: no fault, but it is told


func _initialize() -> void:
	if logs == null:                                     # without their words nothing would ever be red
		return quit(_no("I can make no folder in %s. Is it full, or may I not write there?" % OS.get_temp_dir()))
	var words := OS.get_cmdline_user_args()
	var code := 2
	match words[0] if not words.is_empty() else "":
		"list" when words.size() == 1: code = _list()
		"new" when words.size() in [3, 4, 5, 6]: code = _begin(Array(words))
		"check": code = _check(words.slice(1))
		"shelf", "add": code = _shelf(words)
		"web": code = _web(_full("."), words)
		"foe", "hero" when words.size() in [2, 3]: code = _cast(words)
		"level" when words.size() > 1: code = _level(words.slice(1))
		"read": code = _read()
	if code == 2:
		print("list | new <kind> <empty folder> \"Game name\" [kits=a,b] [from=remi.json] | check [folder] [words] | shelf [words] | add <item> [folder] | web [small|full] | foe <name> [kind] | hero <name> [weapon] | level <pieces...> (in a game)\nfor example:  godot --headless -s tools/studio.gd -- new side-action ../my-game \"My Game\"")
	quit(code)


## With the number of this program in its name: two that start in the same moment would want the same one.
static func _temp() -> DirAccess:
	return DirAccess.create_temp("studio-%d" % OS.get_process_id())


func _list() -> int:
	for kind in _kinds():
		print("%-14s %s" % [kind, _json(home.path_join("starters/%s/starter.json" % kind)).get("says", "")])
	return 0


func _kinds() -> Array:
	return Array(DirAccess.get_directories_at(home.path_join("starters"))) if DirAccess.dir_exists_absolute(home.path_join("starters")) else []


## new <kind> <folder> ["name"] [kits=a,b] [from=remi.json]
func _begin(words: Array) -> int:
	var from := words.filter(func(w: String) -> bool: return w.begins_with("from="))
	var more := words.filter(func(w: String) -> bool: return w.begins_with("kits="))
	var plain := words.filter(func(w: String) -> bool: return not w in from and not w in more)
	if from.size() > 1 or more.size() > 1 or not plain.size() in [3, 4]:
		return 2
	var title: String = plain[3] if plain.size() == 4 else ""
	var kits := Array("".join(more).trim_prefix("kits=").split(",", false)).map(func(kit: String) -> String: return kit.strip_edges())
	if from.is_empty():
		return _new(plain[1], _full(plain[2]), title, kits)
	if not "side-action" in [plain[1], _json(home.path_join("starters").path_join(plain[1]).path_join("starter.json")).get("from")] or not FileAccess.file_exists(home.path_join("tools/remi.gd")):
		return _no("from= works for side-action and what is made from it, in the studio")
	var remi: RefCounted = load(home.path_join("tools/remi.gd")).new()
	var choices: Dictionary = remi.read(home, _full((from[0] as String).trim_prefix("from=")))
	if choices.is_empty():
		return _no("%s is no text of Remi Studio. There, `Keep` saves one" % from[0])
	return _new(plain[1], _full(plain[2]), title if title.strip_edges() != "" else choices.name, kits, remi)


func _new(kind: String, folder: String, title: String, wanted: Array = [], remi: RefCounted = null) -> int:
	var began := Time.get_ticks_msec()
	if not kind in _kinds():
		return _no("there is no kind '%s'. There is: %s" % [kind, ", ".join(_kinds())] if not _kinds().is_empty() else "`new` works only in the studio, not in a game")
	var there := DirAccess.open(folder)
	if there != null:
		there.include_hidden = true
		var full := Array(there.get_directories()).filter(func(f: String) -> bool: return f != ".git") + Array(there.get_files()).filter(func(f: String) -> bool: return not f in OWN and f != ".git")
		if not full.is_empty():
			return _no("%s is not empty, it has %s. Name a new folder" % [folder, ", ".join(full.slice(0, 3))])
	var from := home.path_join("starters").path_join(kind)
	var starter := _json(from.path_join("starter.json"))
	var kits := _with_needs(starter.get("kits", []) + wanted)
	for kit in kits:
		if not DirAccess.dir_exists_absolute(home.path_join(KITS).path_join(kit)):
			return _no("there is no kit '%s'. There is: %s" % [kit, ", ".join(DirAccess.get_directories_at(home.path_join(KITS)))])
	title = title.strip_edges().replace("\n", " ") if title.strip_edges() != "" else folder.get_file().capitalize()
	var id := RegEx.create_from_string("[^a-z0-9]").sub(title.to_lower(), "", true)
	var blanks := {"{{title}}": title, "{{name}}": title.c_escape(), "{{id}}": id if id != "" else "game", "{{studio}}": _way(folder, home)}
	var layers := {}                                             # file -> the starter it comes from: what a kind has itself wins over what it is made from
	for root: String in [starter.get("from", ""), kind]:
		for file in _files(home.path_join("starters").path_join(root)) if root != "" else []:
			if root == kind or not starter.get("without", []).any(func(w: String) -> bool: return file.begins_with(w)):
				layers[file] = home.path_join("starters").path_join(root)
	for file: String in layers:
		if file == ".gitignore" and FileAccess.file_exists(folder.path_join(file)):
			_join(folder.path_join(file), layers[file].path_join(file))
		elif file != "starter.json" and not (file in OWN and FileAccess.file_exists(folder.path_join(file))):
			_copy(layers[file].path_join(file), folder.path_join(file), blanks)
	_copy(home.path_join("tools/studio.gd"), folder.path_join("tools/studio.gd"))
	_copy(home.path_join("tools/cast.gd"), folder.path_join("tools/cast.gd"))
	_copy(home.path_join("tools/level.gd"), folder.path_join("tools/level.gd"))
	for tool: String in ["tools/godot", "tools/pictures"]:      # the Godot tools for any AI app and those that make a hero of a drawing; their own tests stay here
		for file in _files(home.path_join(tool)):
			if not file.begins_with("tests/") and not "__pycache__/" in file:
				_copy(home.path_join(tool).path_join(file), folder.path_join(tool).path_join(file))
	for file in _files(home.path_join("tools/apps")):          # makes apps of the game: games.mjs and what it needs. The app of Remi Studio itself stays here
		if file.begins_with("games") or file == ".gdignore":
			_copy(home.path_join("tools/apps").path_join(file), folder.path_join("tools/apps").path_join(file))
	for file in APPS:
		if FileAccess.file_exists(home.path_join(file)) and not FileAccess.file_exists(folder.path_join(file)):
			_copy(home.path_join(file), folder.path_join(file))
	var facts := {"kind": kind, "godot": "%d.%d" % [Engine.get_version_info().major, Engine.get_version_info().minor], "kits": {}, "slow": starter.get("slow", []), "long": starter.get("long", [])}
	for kit in kits:
		for file in _files(home.path_join(KITS).path_join(kit)):
			_copy(home.path_join(KITS).path_join(kit).path_join(file), folder.path_join("kit").path_join(kit).path_join(file))
		var about := _json(home.path_join(KITS).path_join(kit).path_join("kit.json"))
		facts.kits[kit] = {"version": about.get("version", "0"), "sha256": _hash(folder.path_join("kit").path_join(kit))}
		facts.slow += about.get("slow", [])
		facts.long += about.get("long", [])
	_store(folder.path_join("studio.json"), JSON.stringify(facts, "\t") + "\n")
	print("made  %s: %s with the kits %s" % [folder, kind, ", ".join(kits)])
	if remi != null:
		remi.dress(folder)
		for problem: String in remi.problems:
			_say(false, problem)
	if red > 0 or not _readable(folder) or (remi != null and not _baked(folder, remi)):
		print("NEW: FAIL. The game is made, but it can not be read")
		return 1
	_tune(folder)
	_web(folder, ["web", "small"])
	if red == 0:                                             # that only wrote settings, which are not imported: the first check need not do it again
		_store(folder.path_join(".godot/studio_import.txt"), _imports(folder))
	print("\nNEW: \"%s\" can be played, after %.0f s. Next:\n  cd \"%s\"\n  godot                                              plays it\n  godot --headless -s tools/studio.gd -- check       all its tests, %s\n  read AGENTS.md there: it says what to change where" % [title, (Time.get_ticks_msec() - began) / 1000.0, folder, LONG])
	return 0


## A starter may carry only the text of its tune: the sound is made from it here (kit/sound/tools/make_sounds.gd).
func _tune(folder: String) -> void:
	if not FileAccess.file_exists(folder.path_join("game/tune.txt")) or FileAccess.file_exists(folder.path_join("game/tune.res")):
		return
	var make := _job(folder, "tune", ["-s", "kit/sound/tools/make_sounds.gd", "--", "res://game/tune.txt"])
	make["tool"] = true                                      # a tool, no test: it says no RESULT line
	_run([make])
	_run([_job(folder, "import", ["--import"])])


## A new room from words: tools/level.gd draws it, here the place behind it is baked and the test player is sent through.
func _level(words: PackedStringArray) -> int:
	var folder := _full(".")
	var level: Script = load(home.path_join("tools/level.gd"))
	var made: Dictionary = level.plan(words)
	if made.has("error"):
		return _no(made.error)
	var wrong: String = level.put(folder, made)
	if wrong != "":
		return _no(wrong)
	var bake := _job(folder, "bake the place", ["-s", "kit/stage/tools/stage.gd", "--", "place=res://game/place.gd", "out=res://art/place"])
	bake["tool"] = true
	_run([_job(folder, "import", ["--import"])])
	_run([bake])
	if red > 0:
		return 1
	var code := _check(PackedStringArray(["test_play", "test_rules"]))
	if code != 0:
		print("LEVEL: the room is in game/data.gd, but the test player does not get through it as it is (above: where it stood). Fewer or other pieces, or move ROOM by hand")
	else:
		print("LEVEL: the test player gets through. Look at it: godot")
	return code


## Adds a foe or a hero to the game in this folder: tools/cast.gd says what, here it is painted and written down.
func _cast(words: PackedStringArray) -> int:
	var folder := _full(".")
	var cast: Script = load(home.path_join("tools/cast.gd"))
	var name := words[1]
	var made: Dictionary = cast.plan(folder, words[0], name, words[2] if words.size() == 3 else "")
	if made.has("error"):
		return _no(made.error)
	var colours: Array[String] = cast.paint(folder, words[0], name)
	if colours.is_empty():
		return _no("art/%s.png can not be painted anew" % words[0])
	made.entry.palette = colours
	var list: Dictionary = made.cast.get(made.list, {})
	list[name] = made.entry
	made.cast[made.list] = list
	_store(folder.path_join("game/cast.json"), JSON.stringify(made.cast, "\t") + "\n")
	_run([_job(folder, "import", ["--import"])])
	if red > 0:
		return 1
	print("ADDED %s \"%s\" (%s): its pictures in art/%s.png, its numbers and colours in game/cast.json. Next: godot --headless -s tools/studio.gd -- check cast, then look at it and make it yours" % [words[0], name, made.entry.get("kind", made.entry.get("weapon")), name])
	return 0


## Paints what Remi Studio changed, and takes the new pictures in.
func _baked(folder: String, remi: RefCounted) -> bool:
	var before := red
	var jobs: Array[Dictionary] = []
	for bake: Dictionary in remi.bakes():
		jobs.append(_job(folder, bake.name, bake.args).merged({"tool": true}))
	_run(jobs)
	for note: String in remi.notes:
		print("NOTE  " + note)
	return red == before and _readable(folder)


## The kits asked for and all that they need themselves (kit.json, "needs").
func _with_needs(wanted: Array) -> Array[String]:
	var out: Array[String] = []
	var open := wanted.duplicate()
	while not open.is_empty():
		var kit: String = open.pop_front()
		if not kit in out:
			out.append(kit)
			open.append_array(_json(home.path_join(KITS).path_join(kit).path_join("kit.json")).get("needs", []))
	return out


func _check(words: Array) -> int:
	var began := Time.get_ticks_msec()
	var folder := home
	if not words.is_empty() and FileAccess.file_exists(_full(words[0]).path_join("project.godot")):
		folder = _full(words.pop_front())
	if not FileAccess.file_exists(folder.path_join("project.godot")):
		return _no("%s is no Godot project. Say which: check ../my-game" % folder)
	var imported := FileAccess.file_exists(folder.path_join(".godot/global_script_class_cache.cfg"))
	if folder == home and not imported:
		print("NOTE  this game was never imported here. Errors above this line are only that and don't count")
	var kits: Dictionary = _json(folder.path_join("studio.json")).get("kits", {})
	var changed := kits.keys().filter(func(kit: String) -> bool: return _hash(folder.path_join("kit").path_join(kit)) != kits[kit].sha256)
	for kit: String in changed:
		_say(false, "kit/%s was changed. Take that back (git diff kit/%s) and write your own rule in game/ instead" % [kit, kit])
	if changed.is_empty():
		_say(true, "kits unchanged: %s" % ", ".join(kits.keys().map(func(kit: String) -> String: return "%s %s" % [kit, kits[kit].version])))
	if not _readable(folder):
		print("CHECK: FAIL. The game can not be read, so no test ran")
		return 1
	if FileAccess.file_exists(folder.path_join(WEB)):
		var lacks: Array[String] = load(home.path_join(WEB)).new().faults(folder)
		_say(lacks.is_empty(), "web template: " + ("it has everything this game names" if lacks.is_empty() else "it lacks this. `web full` takes the official one, which has all"))
		for line in lacks.slice(0, 12):
			print("       " + line)
	var tests: Array[Dictionary] = []
	var facts := _json(folder.path_join("studio.json"))
	var slow: Array = facts.get("slow", [])
	for file: String in long_first(_files(folder, "", true), facts.get("long", [])):
		if file.begins_with(OTHERS) or not file.get_file().match("test_*.gd") or file.get_file() == "test_kit.gd" or not (words.is_empty() or words.any(func(w: String) -> bool: return w in file)):
			continue
		if words.is_empty() and file.get_file().get_basename() in slow:
			print("      not run, it is slow: %s (check %s)" % [file, file.get_file().get_basename()])
		else:
			tests.append(_job(folder, file, ["--fixed-fps", "60", "-s", file]))
	if tests.is_empty():
		_say(false, "no test matches %s" % " ".join(words))
	elif tests.size() > 20:
		print("      %d tests now, %s" % [tests.size(), LONG])
	var had := judged
	_run(tests)
	if judged - had < tests.size() and red == 0:
		_say(false, "only %d of %d tests ran" % [judged - had, tests.size()])
	print("CHECK: %s (%d tests, %s%.0f s)" % ["PASS" if red == 0 else "FAIL, %d red" % red, tests.size(), "%d of them could not check all, " % blind if blind > 0 else "", (Time.get_ticks_msec() - began) / 1000.0])
	return mini(red, 1)


## Imports what is new and loads every script and scene once.
func _readable(folder: String) -> bool:
	var before := red
	var seen := folder.path_join(".godot/studio_import.txt")
	var there := _imports(folder)
	var known := FileAccess.file_exists(folder.path_join(".godot/global_script_class_cache.cfg"))      # without it no class of ours has a name
	if known and FileAccess.file_exists(seen) and FileAccess.get_file_as_string(seen) == there:
		_say(true, "import: nothing new")
	else:
		_run([_job(folder, "import", ["--import"])])
		if red == before:
			_store(seen, there)
	_run([_job(folder, "read all code", ["-s", home.path_join("tools/studio.gd"), "--", "read"])])
	return red == before


static func long_first(files: Array, long: Array) -> Array:
	var first := files.filter(func(file: String) -> bool: return file.get_file().get_basename() in long)
	return first + files.filter(func(file: String) -> bool: return not file in first)


## All that Godot's import looks at: which files there are, what is in them, and of a script only the class it is. As long as this stays the same
## the import, which starts the whole editor for some seconds, has nothing to do.
func _imports(folder: String) -> String:
	var out := PackedStringArray([Engine.get_version_info().string])
	var names := RegEx.create_from_string("(?m)^(@\\w+.*|class_name .*|extends .*)$")
	for file in _files(folder, "", true):
		if file.get_extension() == "gd":
			var text := FileAccess.get_file_as_string(folder.path_join(file)).replace("\r\n", "\n")
			out.append(file + " " + " ".join(names.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())))
		elif not file.get_extension() in BESIDE:
			out.append(file + " " + FileAccess.get_md5(folder.path_join(file)))
	return "\n".join(out)


## Inside a game: loads every script and scene once, so that one nobody uses can not be broken in silence.
func _read() -> int:
	for file in _files(_full("."), "", true):
		if not file.begins_with(OTHERS) and file.get_extension() in ["gd", "tscn"]:
			if load("res://" + file) == null:
				print("ERROR: %s can not be read" % file)
	print("RESULT: PASS")
	return 0


## tools/shelf.gd lies only in the studio. A game finds it by the word STUDIO of the system or by the way in its AGENTS.md.
func _shelf(words: Array) -> int:
	var studio := _studio_with("tools/shelf.gd")
	if studio != "":
		return load(studio.path_join("tools/shelf.gd")).new().run(studio, words, _full("."))
	return _no("the shelf lies in the studio, which I can't find from here. Say where it is: STUDIO=/path/to/studio godot --headless -s tools/studio.gd -- %s" % " ".join(words))


## The folder with this file: here, or in the studio. A game finds that by the word STUDIO of the system or by the way in its AGENTS.md.
func _studio_with(file: String) -> String:
	var way := RegEx.create_from_string("(?i)in the studio, `([^`]+)`").search(FileAccess.get_file_as_string(home.path_join("AGENTS.md")))
	for studio: String in [home, OS.get_environment("STUDIO"), _full(way.get_string(1)) if way != null else ""]:
		if FileAccess.file_exists(studio.path_join(file)):
			return studio
	return ""


## tools/web/web.gd: which web template a game takes, and whether that one has all the game names.
func _web(folder: String, words: Array) -> int:
	if not FileAccess.file_exists(home.path_join(WEB)):
		return _no("tools/web is not here. It lies in the studio")
	return load(home.path_join(WEB)).new().run(_studio_with("tools/shelf.gd"), folder, words)


func _job(folder: String, name: String, args: Array) -> Dictionary:
	var log := logs.get_current_dir().path_join(name.validate_filename() + ".log")
	return {"name": name, "log": log, "args": ["--headless", "--path", folder, "--log-file", log] + args}


## Runs Godot once for each job, a few at the same time, and says ok or RED for each.
func _run(jobs: Array[Dictionary]) -> void:
	var busy: Array[Dictionary] = []
	var next := 0
	while next < jobs.size() or not busy.is_empty():
		while next < jobs.size() and busy.size() < clampi(OS.get_processor_count(), 1, 8):
			var started := OS.execute_with_pipe(OS.get_executable_path(), jobs[next].args, false)
			if started.is_empty() and not busy.is_empty():
				break                                # the system gives no more just now (a Mac has 256 open files for one program): when one has ended
			if started.is_empty():
				_say(false, "%s could not be started" % jobs[next].name)
			else:
				jobs[next].merge(started.merged({"from": Time.get_ticks_msec()}))
				busy.append(jobs[next])
			next += 1
		for job in busy.duplicate():
			for pipe: FileAccess in [job.stdio, job.stderr]:
				pipe.get_buffer(65536)               # its words are in the log; a full pipe would stop it
			if OS.is_process_running(job.pid):
				if Time.get_ticks_msec() - job.from < LIMIT:
					continue
				OS.kill(job.pid)
				job["late"] = true
			busy.erase(job)
			for pipe: String in ["stdio", "stderr"]:     # two open files each: whoever keeps them can start no more after a while
				(job[pipe] as FileAccess).close()
				job.erase(pipe)
			_judge(job)
			judged += 1
		OS.delay_msec(20)


## The exit code alone proves nothing: Godot leaves with 0 after a script error.
func _judge(job: Dictionary) -> void:
	var log := FileAccess.get_file_as_string(job.log)
	var bad := RegEx.create_from_string(RED).search_all(log).map(func(m: RegExMatch) -> String: return "       " + m.get_string().strip_edges())
	if OS.get_environment("GHOST_BOX") == "1":           # a locked box on a Mac, where Godot may not ask the system for its certificates: this one line is no fault of the game
		bad = bad.filter(func(l: String) -> bool: return not "get_system_ca_certificates" in l)
	if job.name == "import":                             # the editor also complains about panels of its own: a fault of the game names a file of the game
		for line: String in bad.filter(func(l: String) -> bool: return not ("res://" in l or "SCRIPT ERROR" in l or "Parse Error" in l)):
			bad.erase(line)
			print("      not counted, no file of the game: " + line.strip_edges().get_slice("\n", 0))
	if job.has("late"):
		bad.append("       stopped after %d s" % (LIMIT / 1000))
	elif OS.get_process_exit_code(job.pid) != 0 and bad.is_empty():
		bad.append("       ended with exit code %d" % OS.get_process_exit_code(job.pid))
	if "-s" in job.args and not job.has("tool") and not "\nRESULT: PASS" in log and bad.is_empty():
		bad.append("       never said RESULT: PASS")
	var checks := RegEx.create_from_string("(?m)^PASS:").search_all(log).size()
	var dies := _died(log)
	_say(bad.is_empty() and dies.is_empty(), job.name + (" (%d checks)" % checks if checks > 0 else ""))
	for line: String in dies + bad.slice(0, 12):
		print(line)
	var open := RegEx.create_from_string("(?m)^NOT CHECKED.*").search_all(log)
	for line in open:
		print("      " + line.get_string().strip_edges())
	blind += int(not open.is_empty())


## The engine itself died (the handler of the system writes where): that and the lines of the game it was in, which no other message tells.
func _died(log: String) -> Array:
	var at := log.find("handle_crash:")
	if at < 0:
		return []
	var all := Array(log.substr(at).split("\n", false))
	var out := ["       " + str(all[0])]
	var script := all.find_custom(func(l: String) -> bool: return l.begins_with("GDScript backtrace"))
	var engine := all.filter(func(l: String) -> bool: return l.begins_with("["))
	for line: String in (all.slice(script, script + 8) if script >= 0 else []) + engine.slice(0, 8):
		out.append("       " + line.strip_edges())
	return out


func _say(ok: bool, what: String) -> void:
	print(("ok    " if ok else "RED   ") + what)
	red += int(not ok)


func _no(why: String) -> int:
	print("REFUSED: " + why)
	return 1


## One number for a whole folder: names and contents, without what Godot writes itself.
func _hash(folder: String) -> String:
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_SHA256)
	for file in _files(folder):
		if file.get_extension() in BESIDE:
			continue
		var bytes := FileAccess.get_file_as_bytes(folder.path_join(file))
		if file.get_extension() in TEXT:
			bytes = bytes.get_string_from_utf8().replace("\r\n", "\n").to_utf8_buffer()
		sum.update((file + "\n%d\n" % bytes.size()).to_utf8_buffer() + bytes)
	return sum.finish().hex_encode()


## Every file below a folder, sorted, as paths from there; not what Godot and git keep for themselves.
## `as_godot`: also without the folders with a .gdignore, for the game never loads what is in there (tools/godot).
func _files(folder: String, below: String = "", as_godot: bool = false) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(folder.path_join(below))
	if dir == null:
		return out
	dir.include_hidden = true
	if as_godot and dir.file_exists(".gdignore"):
		return out
	for file in dir.get_files():
		if file != ".DS_Store":
			out.append(below.path_join(file))
	for sub in dir.get_directories():
		if not sub in [".godot", ".git"]:
			out.append_array(_files(folder, below.path_join(sub), as_godot))
	out.sort()
	return out


func _copy(from: String, to: String, blanks: Dictionary = {}) -> void:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	if blanks.is_empty() or not (from.get_extension() in TEXT):
		DirAccess.copy_absolute(from, to)
		return
	var text := FileAccess.get_file_as_string(from)
	for blank: String in blanks:
		text = text.replace(blank, blanks[blank])
	_store(to, text)


## Adds the lines of the second file that the first lacks, so a person's own .gitignore stays.
func _join(path: String, other: String) -> void:
	var lines := FileAccess.get_file_as_string(path).replace("\r\n", "\n").strip_edges(false).split("\n")
	for line in FileAccess.get_file_as_string(other).strip_edges(false).split("\n"):
		if not line in lines:
			lines.append(line)
	_store(path, "\n".join(lines) + "\n")


func _store(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("can not write " + path)
	else:
		file.store_string(text)


func _json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}


## A path as typed, seen from where the command runs.
func _full(path: String) -> String:
	return (path if path.is_absolute_path() else DirAccess.open(".").get_current_dir().path_join(path)).simplify_path()


## The way from one folder to another, "../studio". Between two disks there is none: the whole path.
func _way(from: String, to: String) -> String:
	var a := from.split("/", false)
	var b := to.split("/", false)
	var same := 0
	while same < mini(a.size(), b.size()) and a[same] == b[same]:
		same += 1
	return to if same == 0 and ":" in b[0] else "../".repeat(a.size() - same) + "/".join(Array(b).slice(same))

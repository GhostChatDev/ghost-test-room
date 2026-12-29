extends SceneTree
## Shows how something sounds to somebody who cannot hear it: numbers, a WAV and a picture (wave above, pitches below). From the project folder:
##   godot --headless -s kit/sound/tools/hear.gd -- hit weight=3 material=metal out=/tmp/hear        one sound
##   godot --headless -s kit/sound/tools/hear.gd -- hit swing land dash weight=1,2,3,4            all of them, a table
## Words: events of SndLayers.TABLE. Options: what goes into `how` (weight, material, ground, kind, type), as=foe, out=<folder>.
## loud: 0.05 a soft step .. 0.40 the last blow. attack and length in ms, low middle high: shares of energy (under 150 Hz, to 1500, above).


func _initialize() -> void:
	var events: Array[String] = []
	var how := {}
	var out := OS.get_user_data_dir().path_join("hear")
	var weights: Array = [0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("weight="): weights = Array(a.substr(7).split(",")).map(func(w: String) -> int: return int(w))
		elif "=" in a: how[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else: events.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	print("%-16s  loud  peak crest attack length    low middle high centre  layers" % "")
	for event in events:
		for w: int in weights:
			if w > 0:
				how.weight = w
			var before := SndLayers.history.size()
			SndLayers._get_me()._voices.clear()          # each one alone
			SndLayers._get_me()._lay(event, how, null, Engine.get_physics_frames(), null, how)
			if SndLayers.history.size() == before or SndLayers.history[-1].parts.is_empty():
				print("%s: nothing sounds here" % event)
				continue
			var s := SndEar.mix(SndLayers.history[-1])
			var f := SndEar.facts(s)
			var name_ := event + ("_%d" % w if w > 0 else "")
			print("%-16s %5.2f %5.1f %5.1f %6.1f %6.0f  %5.2f %5.2f %5.2f %6.0f  %s" % [name_, f.loud, f.peak, f.crest, f.attack, f.length, f.low, f.middle, f.high, f.centre, SndLayers.history[-1].line])
			SndChip.stream(s, SndParts.RATE).save_to_wav(out.path_join(name_ + ".wav"))
			SndEar.picture(s).save_png(out.path_join(name_ + ".png"))
	print("written to ", out)
	quit()

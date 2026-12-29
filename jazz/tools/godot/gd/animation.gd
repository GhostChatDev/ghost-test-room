extends "inside.gd"
## Animations made and changed, for tools/animation.mjs. It gives back the text of the file and writes nothing.
##   {do: "make", root, path, player, scene, name, length, loop, tracks}      {do: "set", ..., to}      {do: "remove", ..., track}
## Nodes are said from the scene, as everywhere; the file gets the way from the root of the player. A value gets the type of its property.

const GtDoc := preload("doc.gd")
const GtNodes := preload("nodes.gd")
const GtPlace := preload("place.gd")
const GtPlayers := preload("players.gd")
const GtTargets := preload("targets.gd")
const GtThings := preload("things.gd")
const GtTracks := preload("tracks.gd")
const GtTres := preload("tres.gd")
const LOOPS: Dictionary[String, int] = {"no": Animation.LOOP_NONE, "yes": Animation.LOOP_LINEAR, "pingpong": Animation.LOOP_PINGPONG}

var doc: GtDoc
var things: GtThings
var players: GtPlayers
var targets: GtTargets
var spot: GtNodes.GtSpot = null                     # the player; null for a .tres
var notes: PackedStringArray = []


func work(data: Dictionary) -> Variant:
	var scene: bool = data.path.ends_with(".tscn")
	var file: String = data.root.path_join(data.path.trim_prefix("res://"))
	var old := FileAccess.file_exists(file)
	doc = GtDoc.of(FileAccess.get_file_as_string(file) if old else "[gd_resource type=\"AnimationLibrary\" format=3 uid=\"%s\"]\n\n[resource]\n_data = {}\n" % ResourceUID.id_to_text(ResourceUID.create_id()))
	doc.path = data.path
	if doc.wrong != "":
		return no("%s can not be read: %s" % [data.path, doc.wrong])
	var ending: String = data.path.get_extension()
	var before := Array(trial(doc.text(), ending)) if old else []
	var used := doc.used()
	var ids := doc.sections.map(func(s: GtDoc.GtSection) -> String: return s.word("id"))
	var why := _open(data, scene)
	if why == "":
		why = {"make": _make, "set": _set_move, "remove": _remove}[data.do].call(data)
	things.free_all()
	if why != "":
		return no("%s\nNothing was saved." % why)
	doc.sweep(used, ids)
	doc.tidy()
	var text := GtTres.whole(doc)
	var new := Array(trial(text, ending)).filter(func(e: String) -> bool: return not e in before)
	return no("The file would not load any more, so nothing was saved:\n%s" % "\n".join(new.slice(0, 5))) if new else {"text": text, "notes": notes, "player": spot.path if spot else ""}


## The scene, the player in it, and from where its tracks are seen.
func _open(data: Dictionary, scene: bool) -> String:
	var tree: GtNodes = GtNodes.new(data.root, true)
	things = GtThings.new(doc, ears)
	players = GtPlayers.new(doc, tree)
	if scene:
		tree.read(doc)
		if data.do == "make" and data.player == "" and players.ours().is_empty():
			var place := GtPlace.new(doc, tree, things)
			spot = tree.find(place._plant({}, "AnimationPlayer", {"type": "\"AnimationPlayer\""}))
			notes.append("the scene had no AnimationPlayer of its own, so it got one: %s" % spot.path)
		else:
			spot = players.pick(data.player)
		targets = GtTargets.new(tree, things, players.base(spot) if spot else ".")
		return players.wrong if spot == null else ""
	if data.scene != "":
		var from: String = "res://" + data.scene.trim_prefix("res://")
		var other: GtDoc = GtDoc.of(FileAccess.get_file_as_string(from))
		if other.wrong != "":
			return "%s can not be read: %s" % [from, other.wrong]
		tree.read(other)
		var its := GtPlayers.new(other, tree)
		var one := its.pick(data.player) if data.player != "" or its.all().size() == 1 else null
		targets = GtTargets.new(tree, things, its.base(one) if one else ".")
		return its.wrong if data.player != "" and one == null else ""
	targets = GtTargets.new(null, things, ".")
	notes.append("with scene= the nodes, properties and types are checked too")
	return ""


## -- which one ------------------------------------------------------------------------------------------------------------------------

func _find(name: String) -> GtPlayers.GtMove:
	for one in players.moves(spot):
		if one.name == name:
			return one
	return null


## Our own words for "that lies elsewhere"; "" when it can be changed here.
func _elsewhere(one: GtPlayers.GtMove) -> String:
	if one.object:
		return "%s lies in %s, and that is no text; make a new one here under another name" % [one.name, one.file]
	if one.section == null or one.doc != doc:
		return "%s lies in %s, change it there: path=%s%s" % [one.name, one.file, one.file.trim_prefix("res://"), " scene=" + doc.path.trim_prefix("res://") if one.file.ends_with(".tres") and spot else ""]
	return ""


func _names() -> String:
	var names := players.moves(spot).map(func(m: GtPlayers.GtMove) -> String: return m.name)
	return "; there is: " + ", ".join(names) if names else "; there is none yet"


## The library where a new one goes. The one without a name is made when the player has none.
func _library(name: String) -> GtDoc.GtSection:
	players.moves(spot)
	if players.libraries.has(name):
		return players.libraries[name][1] if players.libraries[name][0] == doc else null
	if spot == null:
		return null
	var id := doc.new_id("AnimationLibrary")
	var out := doc.fresh("sub_resource", {"type": "\"AnimationLibrary\"", "id": JSON.stringify(id)})
	var place := GtPlace.new(doc, targets.tree, things)
	place._place(spot).put("libraries/" + name, "SubResource(\"%s\")" % id, things.make("AnimationPlayer").order())
	return out


static func _wanted(name: String) -> String:
	return "a name of an animation has no / : , [ and is not empty" if name.strip_edges() == "" or name.get_slice("/", name.get_slice_count("/") - 1).contains(":") or "," in name or "[" in name else ""


## Puts "walk" into the list of a library, or takes it out when raw is "". Godot keeps the list by name.
func _enter(library: GtDoc.GtSection, name: String, raw: String) -> void:
	var all := GtPlayers.entries(library.value("_data")).filter(func(e: Array) -> bool: return e[0] != name)
	if raw != "":
		all.append([name, raw])
		all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	library.put("_data", "{\n%s\n}" % ",\n".join(all.map(func(e: Array) -> String: return "&%s: %s" % [JSON.stringify(e[0]), e[1]])) if all else "{}")


## -- what is done ---------------------------------------------------------------------------------------------------------------------

func _make(data: Dictionary) -> String:
	var there := _find(data.name)
	if there and not data.over:
		return "there is an animation \"%s\" already; change it with op=set, or say over=true" % data.name
	if there and _elsewhere(there) != "":
		return _elsewhere(there)
	var short: String = data.name.get_slice("/", data.name.get_slice_count("/") - 1)
	if _wanted(short) != "":
		return _wanted(short)
	var thing := things.make("Animation")
	var why := _fill(thing.object, data, 0.0)
	if why != "":
		return why
	if there:
		_rewrite(there.section, thing)
		return ""
	if spot == null and doc.sections[0].word("type") != "AnimationLibrary":
		return "%s is a %s, no AnimationLibrary" % [data.path, doc.sections[0].word("type")]
	var library := _library(data.name.get_base_dir())
	if library == null:
		var other: String = players.libraries.get(data.name.get_base_dir(), ["", "", "none"])[2]
		return "the animations of %s lie in %s" % [spot.path if spot else data.path, "another file, make it there: " + other if other.get_extension() in ["tscn", "tres", "none"] else "%s, which is no text; add an AnimationPlayer of your own (scene op=edit) and say it as player" % other]
	_enter(library, short, things.text(thing.object, {}, library))
	return ""


func _set_move(data: Dictionary) -> String:
	var one := _find(data.name)
	if one == null or _elsewhere(one) != "":
		return "there is no animation \"%s\"%s" % [data.name, _names()] if one == null else _elsewhere(one)
	for ref: Array in one.section.lines.map(func(l: GtDoc.GtLine) -> Array: return GtDoc.refs(l.raw)).reduce(func(a: Array, b: Array) -> Array: return a + b, []):
		if ref[0] == "Ext" and not ResourceLoader.exists(GtThings.path_in(doc, "ExtResource(\"%s\")" % ref[1])):
			return "%s plays %s, and that is gone; put it back, or remove that track first" % [data.name, GtThings.path_in(doc, "ExtResource(\"%s\")" % ref[1])]
	var thing := things.make("Animation")
	things.fill(thing, doc, one.section)
	var why := _fill(thing.object, data, (thing.object as Animation).length)
	if why != "":
		return why
	_rewrite(one.section, thing)
	if data.to != "":
		if _wanted(data.to) != "" or "/" in data.to or one.library == null or _find((data.name.get_base_dir() + "/" if "/" in data.name else "") + data.to):
			return "\"%s\" can not be its new name%s" % [data.to, _names()]
		var old: String = data.name.get_file()
		var raw := ""
		for hit: Array in GtPlayers.entries(one.library.value("_data")):
			raw = hit[1] if hit[0] == old else raw
		_enter(one.library, old, "")
		_enter(one.library, data.to, raw)
		if spot and spot.own and str(str_to_var(spot.own.value("autoplay"))) == data.name:
			spot.own.put("autoplay", "&" + JSON.stringify(data.to))
		_spoken(data.name)
	return ""


func _remove(data: Dictionary) -> String:
	var one := _find(data.name)
	if one == null or _elsewhere(one) != "" or one.library == null:
		return "there is no animation \"%s\"%s" % [data.name, _names()] if one == null else _elsewhere(one) if _elsewhere(one) != "" else "the file is this animation; delete the file"
	if data.track == "":
		_enter(one.library, data.name.get_file(), "")
		_spoken(data.name)
		return ""
	var tracks := GtTracks.read(doc, one.section)
	var goals := tracks.map(func(t: Dictionary) -> String: return GtPlayers.seen(targets.tree, targets.base, t.path))
	var at := goals.find(data.track)
	if at < 0:
		return "%s has no track \"%s\"; it has: %s" % [data.name, data.track, ", ".join(goals)]
	var thing := things.make("Animation")
	things.fill(thing, doc, one.section)
	(thing.object as Animation).remove_track(at)
	_rewrite(one.section, thing)
	return ""


## Length, loop and tracks. A track takes the place of the one for the same thing; without a length the last key ends it.
func _fill(to: Animation, data: Dictionary, was: float) -> String:
	var last := 0.0
	for track: Variant in data.tracks:
		if not track is Dictionary or not track.get("node") is String:
			return "a track is like {\"node\": \"Hero/Body\", \"prop\": \"position\", \"keys\": [[0, [0, 0]], [0.2, [0, -4]]]}"
		var keys: Variant = track.get(GtTracks.kind_of(track))
		for key: Variant in keys if keys is Array else []:
			last = maxf(last, float(key[0]) if key is Array and key and (key[0] is float or key[0] is int) else 0.0)
	to.length = data.length if data.length > 0 else was if was > 0 else maxf(last, 0.001)
	if data.loop != "":
		to.loop_mode = LOOPS[data.loop] as Animation.LoopMode
	for i in to.get_track_count():
		if to.track_get_key_count(i) and to.track_get_key_time(i, to.track_get_key_count(i) - 1) > to.length + 0.0001:
			return "%s has a key at %s, after the end %s" % [to.track_get_path(i), to.track_get_key_time(i, to.track_get_key_count(i) - 1), to.length]
	var old := to.get_track_count()
	for i: int in data.tracks.size():
		var track: Dictionary = data.tracks[i]
		var goal := targets.find(track)
		if targets.wrong != "":
			return "track %d (%s): %s" % [i + 1, track.node, targets.wrong]
		for k in range(old - 1, -1, -1):
			if to.track_get_path(k) == goal.path and to.track_get_type(k) == goal.type:
				to.remove_track(k)
				old -= 1
		var why := GtTracks.put(to, goal.path, track, goal.value)
		if why != "":
			return "track %d (%s): %s" % [i + 1, str(goal.path), why]
	return ""


## Only the lines that say something else are written.
func _rewrite(section: GtDoc.GtSection, thing: GtThings.GtThing) -> void:
	var fresh := GtDoc.GtSection.new()
	doc.sections.insert(doc.sections.find(section), fresh)
	things.pour(null, thing.object as Resource, fresh)
	doc.sections.erase(fresh)
	var old := section.lines.duplicate()
	section.lines.clear()
	for line in fresh.lines:
		for one: GtDoc.GtLine in old:
			if one.name == line.name:
				one.raw = line.raw if one.raw != line.raw else one.raw
				line = one
		section.lines.append(line)
	for one: GtDoc.GtLine in old:
		if not fresh.has(one.name) and not one.name.begins_with("tracks/") and not one.name in ["length", "loop_mode", "step"]:
			section.lines.append(one)


## Scripts that still say the old name.
func _spoken(name: String) -> void:
	for path in targets.scripts():
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			if "\"%s\"" % name in lines[i]:
				notes.append("%s:%d still says \"%s\": %s" % [path, i + 1, name, lines[i].strip_edges().left(100)])

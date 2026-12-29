extends "inside.gd"
## Animations that do not fit any more:  {root, paths} -> [{path, bad, notes, many}]
## Tracks whose node, property or method is gone, keys of another type or after the end, sounds and libraries that are gone, an autoplay
## that nobody has; and names that a script plays although no animation is called so.

const GtDoc := preload("doc.gd")
const GtNodes := preload("nodes.gd")
const GtPlayers := preload("players.gd")
const GtTargets := preload("targets.gd")
const GtThings := preload("things.gd")
const GtTracks := preload("tracks.gd")
const NODE: String = "(?:\\$\"?([\\w/%]+)\"?|(%\\w+)|get_node\\(\\s*\"([^\"]+)\"\\s*\\))"

var bad: Array[String] = []
var notes: Array[String] = []
var many: int = 0
var tree: GtNodes
var things: GtThings
var players: GtPlayers


func work(data: Dictionary) -> Variant:
	var out := []
	for path: String in data.paths:
		bad = []
		notes = []
		many = 0
		var doc: GtDoc = GtDoc.of(FileAccess.get_file_as_string(path))
		doc.path = path
		if doc.wrong != "":
			bad.append(doc.wrong)
		else:
			_check(data.root, doc)
		out.append({"path": path, "bad": bad, "notes": notes, "many": many})
	return out


func _check(folder: String, doc: GtDoc) -> void:
	tree = GtNodes.new(folder, true)
	tree.read(doc)
	things = GtThings.new(doc, ears)
	players = GtPlayers.new(doc, tree)
	for spot: GtNodes.GtSpot in tree.spots.values():
		if spot.type == "AnimationPlayer" and not spot.foreign:
			_player(spot)
	for spot: GtNodes.GtSpot in tree.spots.values():
		if spot.code != "" and not spot.foreign:
			_script(spot)
	things.free_all()


func _player(spot: GtNodes.GtSpot) -> void:
	var base := players.base(spot)
	var moves := players.moves(spot)
	for name in players.libraries:
		if players.libraries[name][1] == null and not ResourceLoader.exists(players.libraries[name][2]):
			bad.append("%s: its library %s is gone" % [spot.path, players.libraries[name][2]])
	var auto := players.value(spot, "autoplay")
	if auto and str(str_to_var(auto[1])) != "" and not moves.any(func(m: GtPlayers.GtMove) -> bool: return m.name == str(str_to_var(auto[1]))):
		bad.append("%s: autoplay is \"%s\", and there is no such animation" % [spot.path, str(str_to_var(auto[1]))])
	if base == "":
		bad.append("%s: its root_node points to nothing" % spot.path)
		return
	var targets := GtTargets.new(tree, things, base)
	for move in moves:
		many += 1
		if move.section:
			var length := float(str_to_var(move.section.value("length"))) if move.section.has("length") else 1.0
			for track in GtTracks.read(move.doc, move.section):
				var why := _track(targets, track, length)
				if why != "":
					bad.append("%s, %s, track %s: %s" % [spot.path, move.name, track.path, why])


func _track(targets: GtTargets, track: Dictionary, length: float) -> String:
	var kind := GtTracks.kind_of(track)
	var goal := tree.follow(targets.base, track.path)
	if goal == "":
		return "" if tree.lost(targets.base, track.path) else "there is no such node"        # the scene op=check says which scene is gone
	if tree.spots[goal].type == "":
		return ""
	if tree.spots[goal].code != "" and things.script_at(tree.spots[goal].code) == null:
		return ""                                   # scene op=check says that the script is broken
	var keys: Array = track[kind]
	if keys.is_empty():
		return "it has no keys"
	var said := {"node": goal, kind: keys}
	if track.has("prop"):
		said.prop = track.prop
	var found := targets.find(said)
	if targets.wrong != "":
		return targets.wrong
	for key: Array in keys:
		if key[0] > length + 0.001:
			return "its key at %s comes after the end, %s" % [key[0], snappedf(length, 0.001)]
		if kind == "keys" and key[1] != null and not (key[1] is String and "(" in key[1]) or kind == "sound":
			var value: Variant = found.value.call(key[1])
			if value is Dictionary and value.has("wrong"):
				return "at %s: %s" % [key[0], value.wrong]
	return ""


## $Moves.play("walk"), or moves.play("walk") when the script says  var moves = $Moves.
func _script(spot: GtNodes.GtSpot) -> void:
	var lines := FileAccess.get_file_as_string(spot.code).split("\n")
	var known: Dictionary[String, String] = {}
	var asks := RegEx.create_from_string("^\\s*(?:@onready\\s+)?var\\s+(\\w+)[^=\\n]*=\\s*%s\\s*(?:as \\w+)?\\s*(?:#.*)?$" % NODE)
	var plays := RegEx.create_from_string("(?:%s|\\b(\\w+))\\.play(?:_backwards)?\\(\\s*&?\"([^\"]+)\"" % NODE)
	for i in lines.size():
		var hit := asks.search(lines[i])
		if hit:
			known[hit.get_string(1)] = hit.get_string(2) + hit.get_string(3) + hit.get_string(4)
	for i in lines.size():
		for hit in plays.search_all(lines[i]):
			var way: String = known.get(hit.get_string(4), "") if hit.get_string(4) != "" else hit.get_string(1) + hit.get_string(2) + hit.get_string(3)
			var goal := tree.follow(spot.path, way) if way != "" else ""
			var names := _names(tree.spots[goal]) if goal != "" else []
			if names and not hit.get_string(5) in names:
				notes.append("%s:%d plays \"%s\" on %s, which has only: %s" % [spot.code, i + 1, hit.get_string(5), goal, ", ".join(names)])


func _names(spot: GtNodes.GtSpot) -> Array:
	if spot.type == "AnimationPlayer":
		return players.moves(spot).map(func(m: GtPlayers.GtMove) -> String: return m.name)
	if spot.type.begins_with("AnimatedSprite"):
		var frames: SpriteFrames = GtTargets.new(tree, things, ".").thing(spot).object.sprite_frames
		return Array(frames.get_animation_names()).map(str) if frames else []
	return []

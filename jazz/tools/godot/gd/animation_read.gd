extends "inside.gd"
## Animations of a scene or of a .tres, for tools/animation.mjs. It reads text only, so no code of the game runs; see look() in
## lib/scenes.mjs for what is no text.
##   {do: "list", root, path, player}           {do: "get", root, path, player, name}       in the same words that op make takes

const GtDoc := preload("doc.gd")
const GtLike := preload("like.gd")
const GtNodes := preload("nodes.gd")
const GtPlayers := preload("players.gd")
const GtTracks := preload("tracks.gd")

var tree: GtNodes
var players: GtPlayers


func work(data: Dictionary) -> Variant:
	var out: Variant = _look(data)
	return {"unread": true} if GtNodes.unread else out


func _look(data: Dictionary) -> Variant:
	GtDoc.know(data.get("uids", {}))
	var doc: GtDoc = GtDoc.of(FileAccess.get_file_as_string(data.root.path_join(data.path.trim_prefix("res://"))))
	doc.path = data.path
	if doc.wrong != "":
		return no("%s can not be read: %s" % [data.path, doc.wrong])
	tree = GtNodes.new(data.root, data.get("loads", false))
	tree.read(doc)
	players = GtPlayers.new(doc, tree)
	var scene: bool = data.path.ends_with(".tscn")
	if data.do == "list":
		var spots: Array = [players.pick(data.player)] if data.player != "" else players.all() if scene else [null]
		if null in spots and scene:
			return no(players.wrong)
		return spots.map(_list)
	var spot := players.pick(data.player) if scene else null
	if spot == null and scene:
		return no(players.wrong)
	var moves := players.moves(spot)
	for one in moves:
		if one.name == data.name:
			return _get_move(one, players.base(spot) if spot else "")
	var names := moves.map(func(m: GtPlayers.GtMove) -> String: return m.name)
	var others := players.all().filter(func(s: GtNodes.GtSpot) -> bool: return s != spot).map(func(s: GtNodes.GtSpot) -> String: return s.path)
	return no("%s has no animation \"%s\"%s%s" % [spot.path if spot else data.path, data.name, "; it has: " + ", ".join(names) if names else "", "; other players: " + ", ".join(others) if others else ""])


func _head(one: GtPlayers.GtMove) -> Dictionary:
	if one.object:
		var many := one.object.get_track_count()
		return {
			"name": one.name, "file": one.file, "length": snappedf(one.object.length, 0.0001), "loop": ["no", "yes", "pingpong"][one.object.loop_mode],
			"tracks": ["%d track%s of the model" % [many, "" if many == 1 else "s"]],
		}
	if one.section == null:
		return {"name": one.name, "file": one.file}
	return {
		"name": one.name, "file": one.file, "length": snappedf(float(str_to_var(one.section.value("length"))), 0.0001) if one.section.has("length") else 1.0,
		"loop": ["no", "yes", "pingpong"][int(one.section.value("loop_mode"))] if one.section.has("loop_mode") else "no",
	}


func _list(spot: GtNodes.GtSpot) -> Dictionary:
	var out := []
	var base := players.base(spot) if spot else ""
	for one in players.moves(spot):
		var head := _head(one)
		if one.section:
			head.tracks = GtTracks.read(one.doc, one.section).map(func(t: Dictionary) -> String: return GtPlayers.seen(tree, base, t.path) + ({"keys": "", "bezier": ""}.get(GtTracks.kind_of(t), " (%s)" % GtTracks.kind_of(t))))
		out.append(head)
	var auto := players.value(spot, "autoplay") if spot else []
	return {
		"player": spot.path if spot else "", "moves": out, "autoplay": str(str_to_var(auto[1])) if auto else "",
		"lost": players.libraries.keys().filter(func(n: String) -> bool: return players.libraries[n][1] == null and not ResourceLoader.exists(players.libraries[n][2])).map(func(n: String) -> String: return players.libraries[n][2]),
	}


func _get_move(one: GtPlayers.GtMove, base: String) -> Variant:
	if one.section == null:
		return no("%s lies in %s, and that is %s" % [one.name, one.file, "no text; op=list says its length" if one.object else "gone or no text"])
	var out := _head(one)
	out.tracks = GtTracks.read(one.doc, one.section)
	for track: Dictionary in out.tracks:
		track.node = GtPlayers.seen(tree, base, track.node)
		track.erase("path")
	return out

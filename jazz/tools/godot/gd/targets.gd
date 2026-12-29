extends RefCounted
## What a track of an animation moves: the way to it as the file wants it, and values of the right type for it.
##   var targets := GtTargets.new(tree, things, base)      base: the node from which the player sees; tree null: nothing can be checked
##   targets.find({"node": "Hero/Body", "prop": "position"})      {path, type, value}: value.call([0, 1]) gives a Vector2, or {"wrong": why}

const GtFit := preload("fit.gd")
const GtLike := preload("like.gd")
const GtNodes := preload("nodes.gd")
const GtPlace := preload("place.gd")
const GtThings := preload("things.gd")
const GtTracks := preload("tracks.gd")
const GtWires := preload("wires.gd")
const SOUNDS: Array[String] = ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]

var tree: GtNodes
var things: GtThings
var base: String
var wrong: String = ""
var _known: Dictionary[String, GtThings.GtThing] = {}


func _init(a: GtNodes, b: GtThings, from: String) -> void:
	tree = a
	things = b
	base = from


func _no(why: String) -> Dictionary:
	if wrong == "":
		wrong = why
	return {}


func scripts() -> PackedStringArray:
	var out: PackedStringArray = []
	for spot: GtNodes.GtSpot in tree.spots.values() if tree else []:
		if spot.code != "" and not spot.code in out:
			out.append(spot.code)
	return out


func thing(spot: GtNodes.GtSpot) -> GtThings.GtThing:
	if not _known.has(spot.path):
		var place := GtPlace.new(things.doc, tree, things)
		_known[spot.path] = place.thing(spot)
		if place.wrong != "":
			_no(place.wrong)
	return _known[spot.path]


func find(track: Dictionary) -> Dictionary:
	wrong = ""
	var kind := GtTracks.kind_of(track)
	var type: int = {"call": Animation.TYPE_METHOD, "sound": Animation.TYPE_AUDIO, "play": Animation.TYPE_ANIMATION, "bezier": Animation.TYPE_BEZIER, "place": Animation.TYPE_POSITION_3D, "turn": Animation.TYPE_ROTATION_3D, "scale": Animation.TYPE_SCALE_3D, "blend": Animation.TYPE_BLEND_SHAPE}.get(kind, Animation.TYPE_VALUE)
	var node: String = track.node.get_slice(":", 0)
	var end := str(track.get("prop", track.node.substr(node.length() + 1)))
	if kind in ["keys", "bezier"] and end == "":
		return _no("which prop?")
	var spot := tree.find(node) if tree else null
	if tree and spot == null:
		return _no(tree.wrong)
	var way := GtNodes.way(base, spot.path) if spot else node
	var info := {"type": TYPE_NIL}
	match kind:
		"keys", "bezier": info = property(spot, end) if spot else info
		"sound":
			info = {"type": TYPE_OBJECT, "hint_string": "AudioStream"}
			if spot and not spot.type in SOUNDS:
				return _no("%s is a %s; a sound needs an AudioStreamPlayer" % [spot.path, spot.type])
		"play":
			if spot and spot.type != "AnimationPlayer":
				return _no("%s is a %s; play needs another AnimationPlayer" % [spot.path, spot.type])
		"call":
			for key: Variant in track.call if spot and track.call is Array else []:
				var why := calls(spot, key)
				if why != "":
					return _no(why)
		"place", "scale": info = {"type": TYPE_VECTOR3}
		"turn": info = {"type": TYPE_QUATERNION}
		"blend": info = {"type": TYPE_FLOAT}
	if wrong != "":
		return {}
	var value := func(one: Variant) -> Variant:
		var out: Variant = things.fit.value(one, info)
		return out if things.fit.wrong == "" else {"wrong": things.fit.wrong}
	return {"path": NodePath(way + (":" + end if end != "" else "")), "type": type, "value": value}


## The info of "position", "position:x", "material:shader_parameter/much". What can only be known in the running game is any type.
func property(spot: GtNodes.GtSpot, name: String) -> Dictionary:
	var it := thing(spot)
	if it == null:
		return {}
	var parts := name.split(":")
	var info := it.info(parts[0])
	if info.is_empty() and it.object.get(parts[0]) == null:
		return _no("%s has no \"%s\"%s" % [spot.path if spot.path != "." else tree.title(), parts[0], GtLike.of(parts[0], it.settable())])
	var held: Variant = it.object.get(parts[0]) if not it.ours(parts[0]) else null
	for i in range(1, parts.size()):
		if info.get("type", TYPE_NIL) == TYPE_OBJECT:
			if held == null:
				return {"type": TYPE_NIL}
			var part := parts[i]
			var found: Array = held.get_property_list().filter(func(p: Dictionary) -> bool: return p.name == part)
			if found.is_empty():
				return _no("%s of %s has no \"%s\"" % [parts[i - 1], spot.path, part])
			info = found[0]
			held = held.get(part)
		else:
			return {"type": TYPE_NIL} if info.get("type", TYPE_NIL) == TYPE_NIL else {"type": TYPE_INT if info.type in [TYPE_VECTOR2I, TYPE_VECTOR3I] else TYPE_FLOAT}
	return info


## [time, "hit", [1]]: is there such a method, and does it take so many values?
func calls(spot: GtNodes.GtSpot, key: Variant) -> String:
	if not key is Array or key.size() < 2:
		return ""
	var script := things.script_at(spot.code) if spot.code != "" else null
	if spot.code != "" and script == null:
		return ""                                   # the broken script is the fault, and that is said elsewhere
	var method := GtWires.method_of(spot.type, script, str(key[1]))
	if method.is_empty():
		var names := GtWires.names(spot.type, script)
		return "%s has no method \"%s\"%s" % [spot.path if spot.path != "." else tree.title(), key[1], GtLike.of(str(key[1]), names)]
	return GtWires.fits({"args": [], "name": "the key at %s" % GtFit.shown(key[0])}, method, key[2].size() if key.size() > 2 and key[2] is Array else 0, 0)

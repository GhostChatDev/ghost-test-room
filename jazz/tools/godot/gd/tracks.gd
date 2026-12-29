extends RefCounted
## The tracks of an animation as JSON, and back. A node is said by its path; who calls says from where.
##   {"node": "Body", "prop": "position", "keys": [[0, [0, -8]], [0.2, [0, -9], "out"]]}      "step": true jumps, "smooth": true rounds
##   {"node": ".", "call": [[0.1, "hit", [1]]]}      {"node": "Step", "sound": [[0.1, "res://step.wav"]]}      {"node": "Door", "play": [[0, "open"]]}
##   {"node": "Body", "prop": "position:x", "bezier": [[0, 5, [0, 0], [0.1, 0]]]}             {"node": "Rig:Hip", "turn": [[0, [0, 0, 0, 1]]]}
##   GtTracks.read(doc, section)         all tracks of an [Animation] in a file, in this form; "path" is what stands there
##   GtTracks.put(animation, path, track, value)      one more track; value.call(said) gives a value of the right type. "" or what is wrong

const GtDoc := preload("doc.gd")
const GtFit := preload("fit.gd")
const KINDS: Dictionary[String, String] = {"keys": "value", "call": "method", "sound": "audio", "play": "animation", "bezier": "bezier", "place": "position_3d", "turn": "rotation_3d", "scale": "scale_3d", "blend": "blend_shape"}
const EASE: Dictionary[String, float] = {"linear": 1.0, "in": 2.0, "out": 0.5, "in_out": -2.0, "out_in": -0.5}
const NEXT: Dictionary[String, String] = {"keys": "[time, value] or [time, value, \"in\" | \"out\" | \"in_out\"]", "call": "[time, \"method\", [values]]", "sound": "[time, \"res://step.wav\"]", "play": "[time, \"name of an animation\"]"}


static func kind_of(track: Dictionary) -> String:
	for kind in KINDS:
		if track.has(kind):
			return kind
	return ""


## Numbers, texts and colours glide by themselves or jump from key to key.
static func jumps(value: Variant) -> bool:
	return not typeof(value) in [TYPE_FLOAT, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4, TYPE_COLOR, TYPE_RECT2, TYPE_QUATERNION, TYPE_BASIS, TYPE_TRANSFORM2D, TYPE_TRANSFORM3D]


## A value as short JSON.
static func plain(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT: return snappedf(value, 0.0001)
		TYPE_VECTOR2, TYPE_VECTOR2I: return [plain(value.x), plain(value.y)]
		TYPE_VECTOR3, TYPE_VECTOR3I: return [plain(value.x), plain(value.y), plain(value.z)]
		TYPE_QUATERNION, TYPE_VECTOR4: return [plain(value.x), plain(value.y), plain(value.z), plain(value.w)]
		TYPE_COLOR: return "#" + value.to_html(value.a < 1)
		TYPE_NODE_PATH, TYPE_STRING_NAME: return str(value)
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING: return value
		TYPE_ARRAY: return value.map(plain)
	return var_to_str(value)


## -- from the file --------------------------------------------------------------------------------------------------------------------

static func count(section: GtDoc.GtSection) -> int:
	return section.lines.filter(func(l: GtDoc.GtLine) -> bool: return l.name.begins_with("tracks/") and l.name.ends_with("/type")).size()


static func read(doc: GtDoc, section: GtDoc.GtSection) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in count(section):
		var at := "tracks/%d/" % i
		var raw := section.value(at + "keys")
		for ref: Array in GtDoc.refs(raw):
			var from: GtDoc.GtSection = doc.by_id("ext_resource" if ref[0] == "Ext" else "sub_resource", ref[1])
			raw = raw.replace("%sResource(\"%s\")" % ref, JSON.stringify("" if from == null else GtDoc.goal(from) if ref[0] == "Ext" else from.word("type") + " in this file"))
		out.append(_track(str(str_to_var(section.value(at + "type"))), str_to_var(section.value(at + "path")), str_to_var(raw), section, at))
	return out


static func _track(type: String, path: NodePath, keys: Variant, section: GtDoc.GtSection, at: String) -> Dictionary:
	var kind := str(KINDS.find_key(type))
	var out := {"path": str(path), "node": str(path).get_slice(":", 0)}
	if kind in ["keys", "bezier"]:
		out.prop = str(path.get_concatenated_subnames())
	elif path.get_subname_count():
		out.node = str(path)
	var list := []
	if keys is PackedFloat32Array:                   # time, ease, and the numbers of one value
		var wide: int = {"place": 5, "turn": 6, "scale": 5, "blend": 3}.get(kind, 5)
		for i in keys.size() / wide:
			var numbers := Array(keys.slice(i * wide + 2, i * wide + wide)).map(plain)
			list.append([plain(keys[i * wide]), numbers[0] if wide == 3 else numbers])
	elif keys is Dictionary:
		for i in keys.times.size():
			var one := [plain(keys.times[i])]
			match kind:
				"keys": one.append(plain(keys.values[i]))
				"call": one.append_array([str(keys.values[i].method)] + ([plain(keys.values[i].args)] if keys.values[i].args else []))
				"sound": one.append(keys.clips[i].stream)
				"play": one.append(str(keys.clips[i]))
				"bezier": one.append_array([plain(keys.points[i * 5]), [plain(keys.points[i * 5 + 1]), plain(keys.points[i * 5 + 2])], [plain(keys.points[i * 5 + 3]), plain(keys.points[i * 5 + 4])]])
			if kind == "keys" and not is_equal_approx(keys.transitions[i], 1.0):
				var name: Variant = EASE.find_key(snappedf(keys.transitions[i], 0.001))
				one.append(name if name != null else plain(keys.transitions[i]))
			list.append(one)
		if kind == "keys" and keys.values:
			var update := int(keys.get("update", 0))
			if (update == 1) != jumps(keys.values[0]):
				out.step = update == 1
			if section.value(at + "interp") == "2":
				out.smooth = true
	out[kind if kind != "<null>" else "keys"] = list
	if section.value(at + "enabled") == "false":
		out.off = true
	return out


## -- into an animation ----------------------------------------------------------------------------------------------------------------

static func put(to: Animation, path: NodePath, track: Dictionary, value: Callable) -> String:
	var kind := kind_of(track)
	if kind == "":
		return "a track has one of: %s" % ", ".join(KINDS.keys())
	for key: String in track:
		if not key in [kind, "node", "prop", "step", "smooth", "off", "path"]:
			return "there is no \"%s\" in a track" % key
	if not track[kind] is Array or track[kind].is_empty() or not track[kind].all(func(k: Variant) -> bool: return k is Array and k.size() >= 2 and (k[0] is float or k[0] is int)):
		return "%s is a list of keys, each %s" % [kind, NEXT.get(kind, "[time, value]")]
	var i := to.add_track({"keys": Animation.TYPE_VALUE, "call": Animation.TYPE_METHOD, "sound": Animation.TYPE_AUDIO, "play": Animation.TYPE_ANIMATION, "bezier": Animation.TYPE_BEZIER, "place": Animation.TYPE_POSITION_3D, "turn": Animation.TYPE_ROTATION_3D, "scale": Animation.TYPE_SCALE_3D, "blend": Animation.TYPE_BLEND_SHAPE}[kind])
	to.track_set_path(i, path)
	to.track_set_enabled(i, not track.get("off", false))
	for key: Array in track[kind]:
		var time := float(key[0])
		if time < 0 or time > to.length + 0.0001:
			return "a key at %s lies outside of the length %s" % [GtFit.shown(key[0]), to.length]
		var got: Variant = null if kind in ["call", "play"] else value.call(key[1])
		if got is Dictionary and got.has("wrong"):
			return "at %s: %s" % [GtFit.shown(key[0]), got.wrong]
		match kind:
			"call": to.track_insert_key(i, time, {"method": StringName(str(key[1])), "args": value.call(key[2]) if key.size() > 2 else []})
			"play": to.animation_track_insert_key(i, time, str(key[1]))
			"sound": to.audio_track_insert_key(i, time, got)
			"bezier": to.bezier_track_insert_key(i, time, got, _pair(key, 2), _pair(key, 3))
			"keys": to.track_insert_key(i, time, got, _ease(key[2]) if key.size() > 2 else 1.0)
			_: to.track_insert_key(i, time, got)
		if kind == "keys" and key.size() > 2 and _ease(key[2]) == 0:
			return "at %s: there is no ease %s; one of: %s, or a number" % [GtFit.shown(key[0]), GtFit.shown(key[2]), ", ".join(EASE.keys())]
	if kind == "keys":
		var step: bool = track.get("step", jumps(to.track_get_key_value(i, 0)))
		to.value_track_set_update_mode(i, Animation.UPDATE_DISCRETE if step else Animation.UPDATE_CONTINUOUS)
		to.track_set_interpolation_type(i, Animation.INTERPOLATION_CUBIC if track.get("smooth", false) else Animation.INTERPOLATION_LINEAR)
	return ""


static func _ease(said: Variant) -> float:
	return EASE.get(said, 0.0) if said is String else float(said)


static func _pair(key: Array, at: int) -> Vector2:
	return Vector2(key[at][0], key[at][1]) if key.size() > at and key[at] is Array and key[at].size() == 2 else Vector2.ZERO

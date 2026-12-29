extends RefCounted
## `studio.gd -- foe <name> [kind]` and `-- hero <name> [weapon]`, in a game made from side-action: the pictures of the first foe or hero in colours of its own
## (the same pixels, so the same size, poses and feet), art/<name>.png and .json, and a line in game/cast.json with the list of its colours.

const KINDS: Array[String] = ["walker", "shooter", "flyer", "charger", "shield", "jumper"]
const HEALTH: Dictionary = {"walker": 18, "shooter": 10, "flyer": 8, "charger": 24, "shield": 22, "jumper": 12}
## Which colours of the sheet get a hue of their own: bands of the colour circle. Skin, gold, steel and the dark line stay.
const DYED: Dictionary = {"foe": [[0.03, 0.11]], "hero": [[0.5, 0.8], [0.93, 1.0], [0.0, 0.03]]}


## The line for game/cast.json, or an error: {"error": "..."} / {"list", "entry", "body"}.
static func plan(folder: String, what: String, name: String, choice: String) -> Dictionary:
	if not FileAccess.file_exists(folder.path_join("game/cast.gd")):
		return {"error": "this game has no game/cast.gd. `foe` and `hero` work in a new game of side-action"}
	if what == "foe" and FileAccess.file_exists(folder.path_join("game/arena.gd")):
		return {"error": "this game is a boss fight: nobody else is in its room"}
	var uses := "game/room.gd" if what == "foe" else "game/main.gd"      # another kind of game has its own, without the list
	if not "GameCast." in FileAccess.get_file_as_string(folder.path_join(uses)):
		return {"error": "%s of this kind of game does not read game/cast.json yet. `%s` works in side-action" % [uses, what]}
	if RegEx.create_from_string("^[a-z][a-z0-9_]{1,15}$").search(name) == null or name in ["hero", "foe", "place"]:
		return {"error": "a name is 2 to 16 small letters, digits or _, and not hero, foe or place: '%s'" % name}
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("game/cast.json"))) if FileAccess.file_exists(folder.path_join("game/cast.json")) else {}
	if not cast is Dictionary:
		return {"error": "game/cast.json can not be read"}
	if cast.get("foes", {}).has(name) or cast.get("heroes", {}).has(name) or FileAccess.file_exists(folder.path_join("art/%s.png" % name)):
		return {"error": "there is a '%s' already" % name}
	var entry: Dictionary
	if what == "foe":
		var kind := choice if choice != "" else "walker"
		if not kind in KINDS:
			return {"error": "there is no kind '%s'. There is: %s" % [kind, ", ".join(KINDS)]}
		var tile := _place(FileAccess.get_file_as_string(folder.path_join("game/data.gd")), cast.get("foes", {}).values(), kind == "flyer")
		if tile == Vector2i.ZERO:
			return {"error": "there is no free floor in ROOM for another foe"}
		entry = {"kind": kind, "at": [tile.x, tile.y], "data": {"hp": HEALTH[kind]}}
	else:
		var weapons: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("game/arms.json"))).arms
		var weapon := choice if choice != "" else "saber"
		if not weapons.has(weapon):
			return {"error": "there is no weapon '%s'. There is: %s" % [weapon, ", ".join(weapons.keys())]}
		entry = {"weapon": weapon, "data": {}}
	return {"list": "foes" if what == "foe" else "heroes", "entry": entry, "cast": cast}


## A tile to stand on (for a flyer: above one), in free air, away from where the hero begins and from those already added.
static func _place(data: String, others: Array, high: bool) -> Vector2i:
	var block := data.get_slice("const ROOM: Array[String] = [", 1).get_slice("\n]", 0)
	var rows: Array[String] = []
	for found in RegEx.create_from_string("\"([^\"]*)\"").search_all(block):
		rows.append(found.get_string(1))
	var start := Vector2i(-99, -99)
	var taken: Array[Vector2i] = []
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "P":
				start = Vector2i(x, y)
			elif rows[y][x] in "fG":
				taken.append(Vector2i(x, y))
	for foe: Dictionary in others:
		taken.append(Vector2i(int(foe.at[0]), int(foe.at[1])))
	for y in range(rows.size() - 2, 3, -1):                       # the lowest floor first: where the hero walks
		for x in range(start.x + 10, rows[y].length() - 3):
			var free := range(x - 1, x + 2).all(func(i: int) -> bool:
				return rows[y + 1][i] == "#" and range(0, 4).all(func(up: int) -> bool: return rows[y - up][i] in ".12345678"))
			if free and taken.all(func(t: Vector2i) -> bool: return absi(t.x - x) > 4 or absi(t.y - y) > 3):
				return Vector2i(x, y - 4 if high else y)
	return Vector2i.ZERO


## Where on the colour circle this name stands, the same every time; never close to where it was.
static func _hue(name: String) -> float:
	return 0.18 + 0.64 * (absi(name.hash()) % 1000) / 1000.0


## art/<what> in other colours as art/<name>. Returns its colours as hex, dark to light: the palette of this character; empty when it can't be written.
static func paint(folder: String, what: String, name: String) -> Array[String]:
	var picture := Image.load_from_file(folder.path_join("art/%s.png" % what))
	if picture == null:
		return []
	picture.convert(Image.FORMAT_RGBA8)
	var pixels := picture.get_data().to_int32_array()
	var turn := _hue(name)
	var known := {}                                       # pixel -> pixel
	var palette := {}                                     # hex -> light
	for i in pixels.size():
		var was := pixels[i]
		var now: Variant = known.get(was)
		if now == null:
			var c := Color.from_rgba8(was & 0xff, (was >> 8) & 0xff, (was >> 16) & 0xff, (was >> 24) & 0xff)
			if c.s > 0.2 and c.v > 0.12 and DYED[what].any(func(band: Array) -> bool: return c.h >= band[0] and c.h <= band[1]):
				c = Color.from_hsv(fposmod(c.h + turn, 1.0), c.s, c.v, c.a)
			now = c.r8 | c.g8 << 8 | c.b8 << 16 | (c.a8 << 24)
			now = (now + 0x80000000) % 0x100000000 - 0x80000000         # as a signed number, as the array gives it
			known[was] = now
			if c.a > 0.0:
				palette["#" + c.to_html(false)] = c.get_luminance()
		pixels[i] = now
	var out := Image.create_from_data(picture.get_width(), picture.get_height(), false, Image.FORMAT_RGBA8, pixels.to_byte_array())
	if out.save_png(folder.path_join("art/%s.png" % name)) != OK or DirAccess.copy_absolute(folder.path_join("art/%s.json" % what), folder.path_join("art/%s.json" % name)) != OK:
		return []
	var colours: Array[String] = []
	colours.assign(palette.keys())
	colours.sort_custom(func(a: String, b: String) -> bool: return palette[a] < palette[b])
	return colours

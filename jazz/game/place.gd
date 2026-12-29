extends RefCounted
## THE PLACE behind the walls: a yard with a long arcade, in the first light. Made to be changed: colours, light, what stands and what hangs there.
## See it moving (a screen; on Linux without one: xvfb-run -a in front). x and y: the corner of the picture in the room, 306 is the ground floor:
##   godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s kit/stage/tools/film.gd -- place=res://game/place.gd out=shots/place x=0:900 y=306 steps=90 every=30
## Bake it for the game, a second, then import. Again after a change here, of PICTURE or of ROOM in data.gd:
##   godot --headless -s kit/stage/tools/stage.gd -- place=res://game/place.gd out=res://art/place
##   godot --headless --import
## Strokes are px as seen from the ground floor at its left end: x to the right, y 0 is the ground, what stands on it has a y below 0. A tone is a step of a
## ramp, 0 is the darkest. All words: kit/stage/stg_bake.gd, stg_strokes.gd, stg_hang.gd, stg_light.gd. Another place, a wood: kit/stage/places/wood.gd.

const RAMPS: Dictionary = {
	"air": ["#0b1020", "#141c34", "#1d2f4b", "#294661", "#3a6077", "#558089", "#7ba39a", "#a9c4a6", "#d9dfb6", "#fbf3cf"],      # nearly everything, the walls of the room too: change this first
	"sun": ["#7a2f3c", "#c4543f", "#f08c48", "#ffc566", "#ffe9a6", "#fffbe6"],                                                    # the light itself
	"cloth": ["#241634", "#45264c", "#6e3c5e", "#9c5c6c", "#c98a80"]}                                                             # what hangs: far from the colours of hero and foe
const TILE: int = GameData.TILE
const GROUND: int = 2 * TILE                 # so much of the picture lies under the feet

static var room := Vector2i(GameData.ROOM[0].length(), GameData.ROOM.size()) * TILE
static var floor_y: int = room.y - GameData.PICTURE.y          # y of the corner of the picture when the camera stands lowest


static func place() -> Dictionary:
	return {
		"size": [room.x, room.y], "picture": [GameData.PICTURE.x, GameData.PICTURE.y], "ramps": RAMPS,
		# Where the sun stands (pivot x; pivot y + long), how far its light goes, its shafts: [degrees from straight down, half width].
		"light": {"pivot": [380, floor_y * 0.12 + GameData.PICTURE.y - 1750], "long": 1600.0, "turn": 4.0, "depth": 0.12, "rings": [50, 104, 190, 330], "cell": [8, 4],
			"rays": [[-62, 5], [-38, 6], [-10, 4], [22, 6], [50, 5]], "ray": [60, 380]},
		# From far to near. depth: 0 stands still, 1 goes with the hero.
		"layers": [
			_layer("sky", 0.08, _sky(), {"low": -1}),
			{"name": "sun", "depth": 0.12, "light": [-26, -26, 52, 52], "strokes": [{"ball": [0, 0, 22], "tone": "sun 3"}, {"ball": [0, 0, 20], "tone": "sun 4"}, {"ball": [-1, -1, 16], "tone": "sun 5"}]},
			_layer("hills", 0.2, _hills()),
			_layer("arcade", 0.5, _arcade()),
			{"name": "things", "depth": 1.0, "top": 6, "hang": _things()},
			{"name": "motes", "dust": 90, "to": room.y - GROUND},
			{"name": "heroes", "actors": true},
			{"name": "wet", "water": [room.y - GROUND, 12], "squeeze": 3.0},
			_layer("grass", 1.3, [{"do": [{"grass": [0, 70, 56], "n": 60, "tall": [8, 26], "tones": [0, 1], "seed": 7}, {"grass": [230, 268, 56], "n": 30, "tall": [6, 18], "tones": [0, 1], "seed": 8}], "at": [250, 0], "times": room.x / 400 + 1, "by": [520, 0]}], {"takes": []})]}


## Puts strokes where they are seen from the ground floor, however deep the layer lies.
static func _layer(name: String, depth: float, strokes: Array, more: Dictionary = {}) -> Dictionary:
	return {"name": name, "depth": depth, "strokes": [{"do": strokes, "at": [0, roundi(floor_y * depth) + GameData.PICTURE.y - GROUND]}]}.merged(more)


static func _sky() -> Array:
	var clouds: Array = [[70, -164, 70, 5], [250, -196, 100, 4], [330, -134, 90, 5], [470, -162, 80, 5], [150, -104, 60, 3]].map(func(c: Array) -> Dictionary:      # x, y, half as wide, half as high
		return {"shape": [[c[0] - c[2], c[1]], [c[0] - c[2] * 0.3, c[1] - c[3]], [c[0] + c[2] * 0.4, c[1] - c[3] * 0.6], [c[0] + c[2], c[1]], [c[0] + c[2] * 0.2, c[1] + c[3] * 0.5]], "soft": true, "tone": 6})
	return [
		{"rect": [0, -1200, room.x, 1400], "tone": 3}, {"rect": [0, -188, room.x, 300], "tone": 4}, {"rect": [0, -122, room.x, 200], "tone": 5}, {"rect": [0, -72, room.x, 200], "tone": 6},
		{"do": clouds, "at": [0, 0], "times": room.x / 500 + 1, "by": [500, 0]}]


static func _hills() -> Array:
	return [{"do": [
		{"shape": [[-10, 178], [-10, -50], [70, -72], [150, -58], [240, -76], [330, -54], [430, -70], [510, -50], [510, 178]], "soft": true, "tone": 5},
		{"rect": [274, -113, 18, 80], "tone": [4, 5]}, {"rect": [271, -117, 24, 5], "tone": 5},                  # a tower
		{"shape": [[-10, 178], [-10, -36], [100, -46], [220, -34], [360, -48], [510, -36], [510, 178]], "soft": true, "tone": 4}],
		"at": [0, 0], "times": room.x / 500 + 1, "by": [500, 0]}]


## A long wall; one looks through its arches. A tone of two numbers: lit from the left, lit from the right.
static func _arcade() -> Array:
	return [
		{"rect": [0, -130, room.x, 300], "tone": 3},
		{"joints": [0, -122, room.x, 100], "brick": [22, 11], "on": [3], "tone": 2, "seed": 3},
		{"mould": [room.x / 2, -136, room.x / 2], "rows": [[2, 0, 6], [4, 0, 4], [2, 0, 2]]},
		{"do": [{"arch": [48, 31, -84, -10], "ribs": [[0, 2, [2, 5]], [2, 7, 4], [7, 8, 2]], "sharp": 1.0, "hole": true}], "at": [0, 0], "times": room.x / 96 + 1, "by": [96, 0]},
		{"rect": [0, -16, room.x, 200], "tone": 2}, {"rect": [0, -16, room.x, 1], "tone": 4},
		{"grass": [0, room.x, -15], "n": room.x / 6, "tall": [2, 7], "tones": [2, 3, 4], "seed": 4}]


## Under every l of ROOM a lamp, under every w a cloth. They swing when somebody lands or strikes near them.
static func _things() -> Array:
	var out: Array = []
	var map := ActMap.make(GameData.ROOM, TILE)
	for letter: String in ["l", "w"]:
		for at: Vector2 in map.spawns.get(letter, []):
			var plank := map.kind(int(at.x) / TILE, int(at.y) / TILE - 2) == ActMap.ONE_WAY
			out.append({"at": [at.x, at.y - TILE * (2 if plank else 1) + (4 if plank else 0)]}.merged({"kind": "lamp", "long": 62} if letter == "l"
				else {"kind": "cloth", "long": 84, "tones": ["cloth 2", "cloth 1", "cloth 3", "cloth 2", "cloth 1", "cloth 3", "cloth 2"]}))
	map.free()
	return out

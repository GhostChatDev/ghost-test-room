extends TestKit
## A room that is higher than its picture: the camera goes up and down in it, layers go by their depth there too, and the glow stays round the light.

const PLACE: Dictionary = {
	"size": [400, 240], "picture": [200, 120], "ramps": {"grey": ["#000000", "#222222", "#444444", "#666666", "#888888", "#aaaaaa", "#cccccc", "#eeeeee"]},
	"light": {"pivot": [150, -276], "long": 340.0, "turn": 5.0, "depth": 0.2, "rings": [10, 20, 9999, 9999]},
	"layers": [
		{"name": "far", "depth": 0.5, "takes": [], "strokes": [{"rect": [0, 0, 300, 180], "tone": 3}, {"rect": [0, 110, 300, 10], "tone": 5}]},
		{"name": "wall", "depth": 1.0, "takes": [], "strokes": [{"rect": [0, 200, 400, 40], "tone": 6}]}]}


func run() -> void:
	var room := StgRoom.make(PLACE)
	check(room.problems.is_empty(), "it is painted %s" % [room.problems])
	check(room.layers[0].texture.get_size() == Vector2(300, 180) and room.layers[1].texture.get_size() == Vector2(400, 240), "a layer is as much higher than the picture as its depth asks for")
	var at := func(y: int, camera: int) -> Color:
		room.at_camera(Rect2(0, camera, 200, 120))
		return StgView.picture(room, Rect2i(20, y, 1, 1)).get_pixel(0, 0)
	check(at.call(79, 120) == room.colour(3) and at.call(80, 120) == room.colour(6), "from below: the wall begins where it stands in the world")
	check(at.call(55, 120) == room.colour(5) and at.call(115, 0) == room.colour(5), "from above: what is half as deep has gone down half as far")
	check(at.call(119, 0) == room.colour(5) and at.call(100, 0) == room.colour(3), "and the wall is out of the picture")
	for camera: int in [120, 0]:
		room.at_camera(Rect2(0, camera, 200, 120))
		var seen := room.layers.map(func(l: Dictionary) -> float: return room.light.at(l).y - l.shift.y)
		check(seen[0] == seen[1] and seen[0] == 64.0 - camera * 0.2, "camera at %d: the light is seen at one height for all layers: %s" % [camera, seen])
	room.free()

extends TestKit
## BODY.head_still: the same face, pixel for pixel, however the body leans and whatever part of a pixel the head stands at; only a real fall turns it.

const PAPER: Vector2i = Vector2i(200, 200)
const FEET: Vector2 = Vector2(100, 150)


func run() -> void:
	var winder: Dictionary = (load("res://kit/draw/bodies/drw_winder.gd") as GDScript).get_script_constant_map().BODY
	var still := DrwBody.make(winder.merged({"head_still": {"at": 4, "till": 24, "step": 45, "px": [0.2, 0.6]}, "order": ["head"]}, true))
	var loose := DrwBody.make(winder.merged({"order": ["head"]}, true))
	var tilts: Array[float] = [-24.0, -9.0, 0.0, 3.3, 24.0]
	check(_faces(still, tilts).size() == 1, "tilted by %s degrees: one face" % [tilts])
	check(_faces(loose, tilts).size() > 1, "without the word it changes with every tilt, as before: %d faces" % _faces(loose, tilts).size())
	check(_faces(still, [0.0, 60.0, 200.0]).size() == 3, "a fall and a somersault turn it")
	check(_faces(still, [364.0, 4.0]).size() == 1, "once round is not turned at all")
	var lying := DrwBody.make(still.data.merged({"head_still": {"at": 4, "till": 24, "step": 45, "lies": [-48, 66]}}, true))
	var flat := lying.paint(lying.stance({"lean": -86}), PAPER, FEET).image().get_used_rect().size
	var up := lying.paint(lying.stance({"lean": -20}), PAPER, FEET).image().get_used_rect().size
	check(absi(flat.x - up.y) <= 2 and absi(flat.y - up.x) <= 2 and flat != up, "who lies on his back has a lying head: %s, upright %s" % [flat, up])
	var whole := DrwBody.make(winder.merged({"apart": 0}, true))
	var calm := {"lean": -70, "hand_n": Vector2(0.4, 0.8), "air": 1}
	var beaten := calm.merged({"loose": 2.0})
	var gap := func(b: DrwBody, pose: Dictionary) -> float: return b.stance(pose).neck.distance_to(b.stance(pose).head)
	check(is_equal_approx(gap.call(whole, beaten), gap.call(whole, calm)) and gap.call(loose, beaten) > gap.call(loose, calm) * 1.5, "a person keeps the head on when beaten, a foe made of blocks comes apart")
	var s := _stance(still, 10.0)
	var before := s.duplicate(true)
	still.paint(s, PAPER, FEET)
	check(s == before, "the stance itself stays as it was: hands, points and cloth do not notice")


func _stance(body: DrwBody, tilt: float) -> Dictionary:
	return body.stance({"look": tilt, "hip": Vector2(0.013 * tilt, -0.9 - 0.0031 * tilt)})


## The different pictures of the head for these tilts, cut out round its middle.
func _faces(body: DrwBody, tilts: Array) -> Dictionary:
	var out := {}
	for tilt: float in tilts:
		var image := body.paint(_stance(body, tilt), PAPER, FEET).image()
		var used := image.get_used_rect()
		out[image.get_region(used).get_data().hex_encode().md5_text() if used.has_area() else ""] = true
	return out

extends TestKit
## What the light does, without a screen: it goes where it is told, stays in its bounds, brightens near it, sweeps, and never leaves the ramps.

const PLACE: GDScript = preload("stg_place.gd")

var room: StgRoom


func run() -> void:
	room = StgRoom.make(PLACE.place())
	check(room.problems.is_empty(), "the place has no faults %s" % [room.problems])
	_bounds()
	_place()
	_picture()
	_own_swing()
	room.free()


func _bounds() -> void:
	var l := room.light
	l.swing = 7.0
	check(l.swing == 1.0, "swing 7 is held at 1")
	l.swing = -INF
	check(l.swing == 0.0, "a swing that is no number is rest")
	l.swing = -3.0
	check(l.swing == -1.0, "swing -3 is held at -1")
	l.power = 9.0
	check(l.power == 2.0, "power 9 is held at 2")
	l.power = -1.0
	check(l.power == 0.0, "power -1 is held at 0")
	l.power = NAN
	check(l.power == 1.0, "a power that is no number is the usual one")
	l.swing = 0.0


func _place() -> void:
	var l := room.light
	check(l.place.is_equal_approx(Vector2(100, 30)), "at rest it hangs straight below its pivot")
	l.swing = 1.0
	check(l.place.x > 170.0 and l.place.y < 30.0, "swung to the right it is there, and higher: %s" % l.place)
	l.swing = 0.0
	var p := l.place + Vector2.DOWN.rotated(deg_to_rad(40)) * 60.0
	check(l.in_ray(p), "in a shaft, 40 degrees to the left of straight down")
	check(not l.in_ray(l.place + Vector2.DOWN * 60.0), "between two shafts it is not")
	l.swing = 0.5
	check(not l.in_ray(p) and l.in_ray(l.place + Vector2.DOWN.rotated(deg_to_rad(40) - l.angle) * 60.0), "the shaft has gone along with the light")
	l.swing = 0.0
	check(l.on_layer(0.5).x == 100.0 and room.light.data.home == 0, "seen from home it is in one place for all layers")
	check(l.steps_at(l.place + Vector2(0, 10)) > l.steps_at(Vector2(560, 60)), "near it things are brighter than far away")


func _picture() -> void:
	var l := room.light
	l.swing = 0.0
	var rest := _shot()
	_in_ramps(rest, "at rest")
	check(rest.get_pixel(100, 30) == Color("#ffd080"), "the light itself is in the picture")
	check(rest.get_pixel(100, 60).v > rest.get_pixel(196, 100).v, "the wall is brighter near it than far from it")
	check(rest.get_pixel(155, 60).v < rest.get_pixel(150, 60).v, "a pillar on its right shines on its left edge")
	l.swing = 1.0
	var right := _shot()
	_in_ramps(right, "swung to the right")
	check(right.get_pixel(155, 60).v > right.get_pixel(150, 60).v, "and when the light has gone over it, on its right one")
	check(_other(rest, right) > 1500, "a swing changes the picture: %d px" % _other(rest, right))
	l.swing = 0.0
	check(_other(rest, _shot()) == 0, "back at rest it is the same picture again")
	var sums: Array[float] = []
	for p: float in [0.0, 0.3, 0.6, 1.0, 2.0]:
		l.power = p
		var shot := _shot()
		_in_ramps(shot, "power %.1f" % p)
		sums.append(_sum(shot))
		if p == 0.6:
			check(shot.get_pixel(100, 30).v > 1.5 * shot.get_pixel(100, 60).v, "with little power the light itself is seen, and all else is much darker")
	check(sums[0] == 0.0, "power 0 is black")
	check(sums[0] < sums[1] and sums[1] < sums[2] and sums[2] < sums[3] and sums[3] < sums[4], "more power, more light: %s" % [sums.map(func(s: float) -> int: return int(s))])
	l.power = 1.0


func _own_swing() -> void:
	var l := room.light
	l.swing = 0.0
	l.step()
	check(l.swing == 0.0, "it hangs still until it is pushed")
	l.push(0.6)
	var most := 0.0
	var least := 0.0
	for i in 400:
		l.step()
		most = maxf(most, l.swing)
		least = minf(least, l.swing)
	near(most, 0.6, 0.12, "push(0.6) carries it that far")
	check(least < -0.2 and least > -most, "it swings back over the middle, less far: %.2f" % least)
	for i in 4000:
		l.step()
	check(l.swing == 0.0, "and comes to rest")
	l.push(50.0)
	for i in 200:
		l.step()
		if absf(l.swing) > 1.0:
			check(false, "it left its bounds")
			return


func _shot() -> Image:
	return StgView.picture(room)


func _in_ramps(im: Image, when: String) -> void:
	var known := {}
	for r in room.ramps:
		for c in r:
			known[c.to_rgba32()] = true
	var strangers := 0
	for y in im.get_height():
		for x in im.get_width():
			strangers += 0 if known.has(im.get_pixel(x, y).to_rgba32()) else 1
	check(strangers == 0, "%s: no colour outside of the ramps" % when)


func _other(a: Image, b: Image) -> int:
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			n += 1 if a.get_pixel(x, y) != b.get_pixel(x, y) else 0
	return n


func _sum(a: Image) -> float:
	var n := 0.0
	for y in a.get_height():
		for x in a.get_width():
			n += a.get_pixel(x, y).v
	return n

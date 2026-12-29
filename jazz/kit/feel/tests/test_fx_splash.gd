extends TestKit
## Stone falls into water: it goes up and comes down again, the rings run out, all of it waits while a hit holds the time, and it is gone by itself.


func run() -> void:
	await frames(2)
	var s := FxSplash.at(root, Vector2(100.4, 200.0), {"wide": 48, "high": 80, "reach": 100})
	var heights: Array[float] = []
	var rings: Array[float] = []
	for i in 40:
		await frames(1)
		heights.append(s.height())
		rings.append(s.out())
	var top: float = heights.max()
	check(top > 70.0 and heights.find(top) < 14 and heights[-1] < 1.0, "the water goes up %d px in %d steps and is down again" % [top, heights.find(top)])
	check(rings[0] < 40.0 and rings[-1] > 90.0 and range(1, rings.size()).all(func(i: int) -> bool: return rings[i] >= rings[i - 1]), "the ring runs out from %d to %d px" % [rings[0], rings[-1]])
	check(s.position == Vector2(100, 200), "on whole pixels")
	ActStep.freeze(8)
	await frames(2)
	var was := s.t
	await frames(5)
	check(s.t == was, "it waits while the time stands still")
	await frames(40)
	check(not is_instance_valid(s), "and is gone by itself")
	ActJuice.calm = true
	var quiet := FxSplash.at(root, Vector2.ZERO, {"high": 80})
	await frames(10)
	check(quiet.height() < 45.0, "with less motion half as high: %d px" % quiet.height())
	ActJuice.calm = false
	quiet.free()

extends TestKit
## The great round of a signature blow: it stands while the hit holds the time, goes out from its tail, and is gone by itself.


func run() -> void:
	await frames(2)
	ActStep.freeze(10)
	var c := FxCrescent.hang(root, Vector2(100, 90), {"reach": 70, "dir": -1, "notches": 12, "lasts": 12})
	await frames(2)
	var at_hit := c.gone
	await frames(6)
	check(at_hit < 0.1 and c.gone == at_hit, "while the hit holds the time all of it stands: %.2f gone" % c.gone)
	check(c.position == Vector2(100, 90) and c.scale.x == -1.0 and c.z_index < 0, "round its middle, the other way round for a blow to the left, behind all actors")
	await frames(10)
	check(c.gone > 0.2 and c.gone < 1.0, "then it goes out from its tail: %.2f" % c.gone)
	await frames(12)
	check(not is_instance_valid(c), "and is gone")

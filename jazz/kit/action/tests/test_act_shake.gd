extends TestKit
## The picture is pushed along the blow and trembles smoothly: to be seen at the lightest weight, bounded at the heaviest.

const HITS: int = 300
const STEPS: int = 40

var juice: ActJuice


func run() -> void:
	juice = ActJuice.new()
	root.add_child(juice)
	juice.set_physics_process(false)
	_test_weights()
	_test_tremble()
	_test_calm()
	juice.free()
	_test_tall()


## The offsets of one hit, step by step.
func _shake(weight: int, dir: Vector2) -> Array[Vector2]:
	juice.trauma = 0.0
	juice.kick = Vector2.ZERO
	juice._physics_process(0.0)
	juice.sparks.clear()
	ActJuice.hit(Vector2.ZERO, weight, dir)
	var out: Array[Vector2] = []
	for i in STEPS:
		juice._physics_process(0.0)
		out.append(Vector2(juice.offset))
	return out


func _test_weights() -> void:
	var means: Array[float] = []
	for weight in range(1, 5):
		var least := 99.0
		var most := 0.0
		var way := 0
		var last := 0
		var turns := 0
		var jump := 0.0
		var sum := 0.0
		for i in HITS:
			var dir := Vector2(1 if i % 2 == 0 else -1, -0.4)
			juice._clock = i                      # every place of the wave once, the same in every run
			var all := _shake(weight, dir)
			var peak: float = all.map(func(o: Vector2) -> float: return o.length()).max()
			least = minf(least, peak)
			most = maxf(most, peak)
			way += int(signf(all[0].x) == signf(dir.x))
			for k in STEPS:
				sum += all[k].length()
				if all[k] != Vector2.ZERO:
					last = maxi(last, k + 1)
				if k > 0:
					jump = maxf(jump, all[k].distance_to(all[k - 1]))
				if k > 1:
					turns += int((all[k].x - all[k - 1].x) * (all[k - 1].x - all[k - 2].x) < 0.0)
		means.append(sum / HITS)
		print("weight %d: peak %.1f to %.1f px, %.1f px in sum, over after %d steps, largest step %.1f px, %.1f turns a hit" % [weight, least, most, sum / HITS, last, jump, float(turns) / HITS])
		check(least >= 1.0, "weight %d: every one of %d hits moves the picture by a pixel or more (least %.1f)" % [weight, HITS, least])
		check(most <= 4.5 and (weight < 3 or least >= 2.0), "weight %d: from %.1f to %.1f px, heavy blows 2 to 4" % [weight, least, most])
		check(way == HITS, "weight %d: first it goes the way of the blow (%d of %d)" % [weight, way, HITS])
		check(last >= 3 and last <= 36, "weight %d: over after %d steps" % [weight, last])
		check(jump <= 3.2 and float(turns) / HITS < 4.0, "weight %d: it swings, it does not rattle: %.1f px at most from step to step, %.1f turns" % [weight, jump, float(turns) / HITS])
	check(means[0] < means[1] and means[1] < means[2] and means[2] < means[3], "heavier blows shake more: %s" % [means])


## The slow waves alone, without the push: light blows and small blasts have them too, and nobody sees half a pixel.
func _test_tremble() -> void:
	for weight in range(1, 5):
		var seen := 0
		for i in HITS:
			juice._clock = i
			juice.kick = Vector2.ZERO
			juice.trauma = ActWeight.SHAKE[weight]
			juice._physics_process(0.0)
			seen += int(juice.offset != Vector2i.ZERO)
		var part := float(seen) / HITS
		check(part > [0.0, 0.2, 0.6, 0.75, 0.8][weight], "weight %d: the tremble alone moves the picture by a pixel in %d %% of the hits" % [weight, part * 100])


func _test_calm() -> void:
	ActJuice.calm = true
	var still := true
	for weight in range(1, 5):
		still = still and _shake(weight, Vector2.RIGHT).all(func(o: Vector2) -> bool: return o == Vector2.ZERO)
	ActJuice.calm = false
	check(still, "with less motion nothing moves at any weight")
	juice.kick = Vector2(3, 0)
	juice._physics_process(0.0)
	ActJuice.calm = true
	juice._physics_process(0.0)
	ActJuice.calm = false
	juice._physics_process(0.0)
	check(juice.offset == Vector2i.ZERO and juice.kick == Vector2.ZERO, "and nothing of it is left when motion is allowed again")


## A picture of more lines shakes by the same part of its height.
func _test_tall() -> void:
	var peaks: Array[float] = []
	for size: Vector2i in [Vector2i(320, 180), Vector2i(1920, 1080)]:
		juice = ActJuice.new()
		root.add_child(juice)
		juice.set_physics_process(false)
		var cam := ActCamera.new()
		root.add_child(cam)
		cam.size = size
		juice._clock = 0                      # the same wave for both
		peaks.append(_shake(3, Vector2.RIGHT).map(func(o: Vector2) -> float: return o.length()).max() / size.y)
		cam.free()
		juice.free()
	near(peaks[1] / peaks[0], 1.0, 0.25, "1080 lines shake by the same part of the picture as 180")

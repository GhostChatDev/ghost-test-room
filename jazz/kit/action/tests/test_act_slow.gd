extends TestKit
## Slow motion by speed: 0.35 is a third of the speed, in whole steps, eased in and out. Old calls (every n-th step) stay right.


func run() -> void:
	await frames(2)
	await _test_share()
	await _test_ease()
	await _test_old()
	await _test_edges()


## Which of the next n steps run: 1 or 0 for each.
func _watch_steps(n: int) -> Array[int]:
	var out: Array[int] = []
	for i in n:
		await physics_frame
		out.append(int(ActStep.running()))
	return out


func _ran(list: Array[int]) -> int:
	return list.reduce(func(a: int, b: int) -> int: return a + b, 0)


func _test_share() -> void:
	for want: Array in [[50, 0.35], [60, 0.5], [80, 0.2], [60, 0.8], [90, 0.1]]:
		ActStep.reset()
		ActStep.slow(want[0], want[1])
		var ran := await _watch_steps(want[0])
		var middle := ran.slice(5, int(want[0]) - 12)
		near(_ran(middle), middle.size() * float(want[1]), 1.0, "%d steps at speed %.2f: so many of the middle ones run" % want)
		check(_ran(ran) < int(want[0]) * (float(want[1]) + 0.18), "the ease costs little: %d of %d" % [_ran(ran), want[0]])
		check(_ran(await _watch_steps(10)) == 10, "and then all of them again")


## Close together at both ends, far apart and even in the middle; and never all at once back to full speed.
func _test_ease() -> void:
	ActStep.reset()
	ActStep.slow(60, 0.25)
	var ran := await _watch_steps(60)
	var gaps: Array[int] = []
	var last := -1
	for i in 60:
		if ran[i] == 1:
			gaps.append(i - last)
			last = i
	check(gaps[0] <= 2 and gaps.max() == 4 and gaps[-1] == 1 and gaps[gaps.rfind(4) + 1] in [2, 3], "steps from one that runs to the next: %s" % [gaps])
	var middle := gaps.slice(3, -6)
	check(middle.size() > 5 and middle.min() == 4, "even in the middle: %s" % [middle])


func _test_old() -> void:
	for rate: int in [2, 3, 4]:
		ActStep.reset()
		ActStep.slow(60, rate)
		near(_ran(await _watch_steps(60)), 60.0 / rate, 0.0, "old call: every step number %d of 60 runs" % rate)
	ActStep.reset()
	ActStep.slow(60)
	near(_ran(await _watch_steps(60)), 24, 2.0, "without a speed: a third of it, and the ease")


func _test_edges() -> void:
	ActStep.reset()
	ActStep.slow(30, 1.0)
	check(_ran(await _watch_steps(30)) == 30, "speed 1 is no slow motion")
	ActStep.slow(40, 0.3)
	ActStep.freeze(5)
	var ran := await _watch_steps(40)
	check(_ran(ran.slice(0, 5)) == 0 and _ran(ran) > 4, "a freeze inside it still stops everyone: %d of 40 run" % _ran(ran))
	ActStep.slow(200, 0.1)
	ActStep.reset()
	check(_ran(await _watch_steps(5)) == 5, "reset() ends it")
	ActStep.slow(20, 0.0)
	check(_ran(await _watch_steps(20)) >= 1, "it never stands still for good: that is a freeze")

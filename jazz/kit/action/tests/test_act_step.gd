extends TestKit
## The shared clock stops everyone for the same steps; the picture grows by whole numbers.


func run() -> void:
	await frames(2)
	await _test_freeze()
	_test_scale()


class Walker extends Node:
	var steps := 0
	func _physics_process(_d: float) -> void:
		if ActStep.running():
			steps += 1


## The freeze is asked for by the one in the middle; the first and the last lose the same steps.
func _test_freeze() -> void:
	ActStep.reset()
	var all: Array[Walker] = []
	for i in 3:
		all.append(Walker.new())
		root.add_child(all[i])
	var asker := Node.new()
	var script := GDScript.new()
	script.source_code = "extends Node\nvar at := 5\nfunc _physics_process(_d: float) -> void:\n\tat -= 1\n\tif at == 0:\n\t\tActStep.freeze(6)\n\t\tActStep.freeze(3)\n"
	script.reload()
	asker.set_script(script)
	root.add_child(asker)
	root.move_child(asker, all[1].get_index())
	await frames(1)
	var before := all.map(func(w: Walker) -> int: return w.steps)
	await frames(20)
	var lost := []
	for i in 3:
		lost.append(20 - (all[i].steps - before[i]))
	check(lost == [6, 6, 6], "a freeze of 6 (and of 3 in the same step) costs everyone 6 steps: %s" % [lost])
	ActStep.slow(30, 3)
	var from := all[0].steps
	await frames(31)
	near(all[0].steps - from, 11, 1, "slow motion lets every third of 30 steps run")
	asker.free()
	for w in all:
		w.free()


func _test_scale() -> void:
	check(ActPixelView.scale_for(Vector2i(1280, 720)) == 4 and ActPixelView.scale_for(Vector2i(1366, 768)) == 4 and ActPixelView.scale_for(Vector2i(1920, 1080)) == 6 and ActPixelView.scale_for(Vector2i(200, 100)) == 1, "the picture grows by whole numbers only")

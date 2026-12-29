extends TestKit
## Attacks and presets as data: steps, cancel tables and what problems() finds.


func run() -> void:
	_test_data()


func _test_data() -> void:
	for name_ in ActFeel.names():
		var f := ActFeel.preset(name_)
		check(f.problems().is_empty() and f.attacks.size() > 0, "%s: %d attacks without a problem %s" % [name_, f.attacks.size(), f.problems()])
	var a := ActAttack.from({"name": "x", "startup": 3, "active": 2, "recovery": 5, "weight": "mid", "box": Rect2i(4, -20, 30, 10), "cancel": {"jump": 6}, "cancel_hit": {"dash": 4}})
	check(not a.is_active(2) and a.is_active(3) and a.is_active(4) and not a.is_active(5), "3 startup, 2 active: steps 3 and 4 hit")
	check(a.box_at(3, Vector2(100, 50), 1) == Rect2i(104, 30, 30, 10) and a.box_at(3, Vector2(100, 50), -1) == Rect2i(66, 30, 30, 10), "the hit box turns around with the hero")
	check(not a.allows("jump", 5, true) and a.allows("jump", 6, false), "cancel into a jump opens at step 6")
	check(not a.allows("dash", 9, false) and not a.allows("dash", 3, true) and a.allows("dash", 4, true), "cancel into a dash opens only after a hit")
	a.cancel["roll"] = 40
	check(a.problems().size() == 1, "problems() finds a cancel after the end: %s" % [a.problems()])

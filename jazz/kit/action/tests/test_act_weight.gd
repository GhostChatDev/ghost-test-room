extends TestKit
## How heavy a blow is stands in the move by name. The damage only takes health.


func run() -> void:
	_test_names()
	_test_table()
	await _test_felt()
	_test_shots()
	_test_presets()


func _blow(data: Dictionary) -> Dictionary:
	return ActAttack.from({"name": "x"}.merged(data)).hit(null, 1)


func _test_names() -> void:
	var named := ["light", "mid", "heavy", "finisher"].map(func(w: String) -> int: return ActAttack.from({"name": "x", "weight": w}).weight)
	check(named == [1, 2, 3, 4], "a move says its weight by name: %s" % [named])
	check(ActAttack.from({"name": "x", "weight": 3}).weight == 3 and ActAttack.from({"name": "x", "strength": 4}).weight == 4, "or by number, and the old word \"strength\" still means it")
	var silent := ActAttack.from({"name": "x", "startup": 3, "box": Rect2i(0, 0, 9, 9)})
	check(silent.problems().size() == 1 and "weight" in silent.problems()[0], "a move that names no weight is told so: %s" % [silent.problems()])


## The same weight feels the same whatever it costs, and two weights never feel the same.
func _test_table() -> void:
	var small := _blow({"weight": "heavy", "damage": 1})
	var big := _blow({"weight": "heavy", "damage": 18})
	check(big.damage == 18 and small.damage == 1, "the damage takes the health")
	for key: String in ["weight", "freeze", "knock", "stun", "shake"]:
		check(small[key] == big[key], "%s of a heavy blow is the same for damage 1 and 18: %s" % [key, big[key]])
	var last := {}
	for w: String in ["light", "mid", "heavy", "finisher"]:
		var hit := _blow({"weight": w, "damage": 8})
		if not last.is_empty():
			for key: String in ["freeze", "knock", "stun"]:
				check(float(hit[key]) > float(last[key]), "%s: more %s than the one before (%s after %s)" % [w, key, hit[key], last[key]])
		last = hit
	check(_blow({"weight": "light", "knock": 0.0, "freeze": 5, "stun": 30}).values().slice(2, 6) == [0.0, 0.0, 30, 5], "a move may still name its own numbers")
	ActWeight.crowd = false
	var duel := _blow({"weight": "heavy"})
	ActWeight.crowd = true
	check(duel.freeze > _blow({"weight": "finisher"}).freeze, "in a duel the world stops longer: %d steps for a heavy blow" % duel.freeze)
	check(ActWeight.sound(1) != ActWeight.sound(2) and ActWeight.sound(2) != ActWeight.sound(3), "each weight has its sound: %s, %s, %s" % [ActWeight.sound(1), ActWeight.sound(2), ActWeight.sound(3)])


## Through the real way of a hit: the clock and the sparks go by the weight.
func _test_felt() -> void:
	var foe := ActBody.new()
	root.add_child(foe)
	foe.place(Vector2(50, 50))
	foe.add_child(ActBox.make(foe, ActBox.FOE, func(_hit: Dictionary) -> String: return "hit"))
	var juice := ActJuice.new()
	root.add_child(juice)
	juice.numbers = false
	var felt := {}
	for data: Dictionary in [{"weight": "light", "damage": 18}, {"weight": "mid", "damage": 8}, {"weight": "mid", "damage": 18}, {"weight": "finisher", "damage": 1}]:
		await frames(12)
		ActStep.reset()
		juice.sparks.clear()
		ActBox.strike(ActBox.HERO, Rect2i(40, 30, 20, 20), _blow(data), {})
		felt[data] = [ActStep.left(), juice.sparks.size()]
	var all := felt.values()
	check(all[1] == all[2], "damage 8 and 18 of one weight: the same stop and sparks %s" % [all[1]])
	check(all[0][0] < all[1][0] and all[1][0] < all[3][0] and all[0][1] < all[1][1] and all[1][1] < all[3][1], "light, mid and finisher: [steps, sparks] %s" % [[all[0], all[1], all[3]]])
	ActStep.reset()
	ActBox.strike(ActBox.HERO, Rect2i(40, 30, 20, 20), {"weight": "heavy", "dir": 1}, {})
	check(ActStep.left() == ActWeight.freeze(3), "a hit that names only its weight stops the world by the table: %d" % ActStep.left())
	var said := []
	for w: String in ["light", "mid", "heavy", "finisher"]:
		ActStep.reset()
		(foe.get_child(-1) as ActBox).taker = func(_hit: Dictionary) -> String: return "block"
		ActBox.strike(ActBox.HERO, Rect2i(40, 30, 20, 20), _blow({"weight": w}), {})
		said.append(ActStep.left())
	check(said == [2, 3, 3, 3], "a guarded blow stops the world for 3 steps at most: %s" % [said])
	ActStep.reset()
	foe.free()
	juice.free()


func _test_shots() -> void:
	var got: Array[Dictionary] = []
	var foe := ActBody.new()
	root.add_child(foe)
	foe.place(Vector2(50, 50))
	foe.add_child(ActBox.make(foe, ActBox.FOE, func(hit: Dictionary) -> String:
		got.append(hit)
		return "hit"))
	var shots := ActShots.new()
	root.add_child(shots)
	for data: Dictionary in [{"damage": 1}, {"damage": 9}, {"damage": 1, "weight": "heavy"}]:
		shots.fire(ActBox.HERO, Vector2(50, 40), Vector2(1, 0), data)
		shots._step(shots.list.back(), ActWorld.view())
	check(got.size() == 3 and got[0].weight == got[1].weight and got[0].freeze == 0 and got[1].freeze == 0, "a plain shot is light, whatever it costs")
	check(got[2].freeze == ActWeight.SHOT[3] and got[2].weight == 3, "a heavy one stops the world for %d steps" % got[2].freeze)
	ActStep.reset()
	foe.free()
	shots.free()


## Chains grow: the last blow of each hero of the kit is the heaviest.
func _test_presets() -> void:
	for name_ in ActFeel.names():
		var f := ActFeel.preset(name_)
		var weights := f.chain.map(func(a: String) -> int: return (f.attacks[a] as ActAttack).weight)
		check(weights.max() == weights.back() and weights.min() > 0, "%s: the chain ends with its heaviest blow %s" % [name_, weights])

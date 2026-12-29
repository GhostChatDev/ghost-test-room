extends TestKit
## Hurt boxes and the pool of shots.


func _block(at: Vector2, team: int, answer: String, got: Array) -> ActBody:
	var b := ActBody.new()
	root.add_child(b)
	b.place(at)
	var hurt := ActBox.make(b, team, func(hit: Dictionary) -> String:
		got.append(hit)
		return answer)
	hurt.name = "Hurt"
	b.add_child(hurt)
	return b


func run() -> void:
	await frames(2)
	await _test_strike()
	_test_gone()
	await _test_pool()
	await _test_patterns()
	await _test_thin()


func _test_strike() -> void:
	var got: Array = []
	var foe := _block(Vector2(50, 50), ActBox.FOE, "hit", got)
	var friend := _block(Vector2(50, 50), ActBox.HERO, "hit", got)
	var a := ActAttack.from({"name": "x", "damage": 3})
	var done := {}
	for i in 5:
		ActBox.strike(ActBox.HERO, Rect2i(40, 30, 20, 20), a.hit(null, 1), done)
	check(got.size() == 1, "one attack hits one target once in five steps, and never its own side (%d)" % got.size())
	ActBox.strike(ActBox.HERO, Rect2i(40, 30, 20, 20), a.hit(null, 1), {})
	check(got.size() == 2, "the next attack hits again")
	(foe.get_node("Hurt") as ActBox).safe = 10
	ActStep.reset()
	ActBox.strike(ActBox.HERO, Rect2i(40, 30, 20, 20), a.hit(null, 1), {})
	await frames(11)
	ActBox.strike(ActBox.HERO, Rect2i(40, 30, 20, 20), a.hit(null, 1), {})
	check(got.size() == 3, "a safe target is not hit for 10 steps, then again")
	check(ActStep.left() == a.hit(null, 1).freeze and ActStep.left() == 4, "a hit of 3 stops the time for %d steps" % ActStep.left())
	ActStep.reset()
	ActBox.strike(ActBox.HERO, Rect2i(40, 30, 20, 20), a.hit(null, 1).merged({"quiet": true}), {})
	check(got.size() == 4 and ActStep.left() == 0, "a quiet hit counts, but does not stop the time")
	foe.free()
	friend.free()
	await frames(6)


## A shot outlives the one who fired it.
func _test_gone() -> void:
	var foe := Node2D.new()
	var hit := {"damage": 1, "from": foe}
	foe.free()
	var hero := ActHero.new()
	root.add_child(hero)
	check(hero.take(hit) == "hit" and hero.hp == hero.feel.max_hp - 1, "a hit from somebody who is gone still hurts the hero")
	hero.feel.parry = 8
	hero.go("parry")
	check(hero.take(hit) == "parry", "and can be turned away")
	hero.free()


func _test_pool() -> void:
	ActStep.reset()
	var shots := ActShots.new()
	root.add_child(shots)
	shots.cap = 20
	var made := shots.ring(ActBox.FOE, Vector2.ZERO, {"count": 50, "speed": 0.1})
	check(made == 20 and shots.list.size() == 20 and shots.refused == 30, "the pool holds 20 of 50 shots and says no to 30")
	shots.clear()
	check(shots.fire(ActBox.FOE, Vector2.ZERO, Vector2.RIGHT), "after clear() there is place again")
	var cam := ActCamera.new()
	root.add_child(cam)
	check(not shots.fire(ActBox.FOE, Vector2(400, 50), Vector2.LEFT) and shots.fire(ActBox.HERO, Vector2(400, 50), Vector2.LEFT), "no shot of a foe starts outside of the picture")
	shots.clear()
	shots.fire(ActBox.FOE, Vector2(310, 50), Vector2(3, 0))
	await frames(12)
	check(shots.list.is_empty(), "a shot that left the picture is gone")
	shots.fire(ActBox.FOE, Vector2(100, 50), Vector2.ZERO)
	check(shots.cut(ActBox.HERO, Rect2i(90, 40, 20, 20)) == 1 and shots.list.is_empty(), "a blade can cut a shot")
	cam.free()
	shots.free()


func _test_patterns() -> void:
	var shots := ActShots.new()
	root.add_child(shots)
	shots.fan(ActBox.FOE, Vector2.ZERO, Vector2(100, 0), {"count": 5, "spread": 60.0, "speed": 2.0})
	var angles := shots.list.map(func(s: Dictionary) -> int: return roundi(rad_to_deg(s.v.angle())))
	check(angles == [-30, -15, 0, 15, 30], "a fan of 5 over 60 degrees: %s" % [angles])
	shots.clear()
	shots.arc(ActBox.FOE, Vector2(0, 0), Vector2(90, 40), {"steps": 45})
	await frames(46)
	near(shots.list[0].at.distance_to(Vector2(90, 40)) if not shots.list.is_empty() else 999.0, 0.0, 6.0, "an arc comes down on its target after 45 steps")
	shots.clear()
	var got: Array = []
	var foe := _block(Vector2(0, 100), ActBox.FOE, "hit", got)
	shots.fire(ActBox.HERO, Vector2(0, 0), Vector2(2, 0), {"turn": 6.0})
	await frames(120)
	check(got.size() == 1, "a shot that bends finds its target")
	foe.free()
	var hero := _block(Vector2(60, 12), ActBox.HERO, "parry", got)
	shots.fire(ActBox.FOE, Vector2(0, 0), Vector2(2, 0))
	await frames(50)
	check(shots.list.size() == 1 and shots.list[0].team == ActBox.HERO and shots.list[0].v.x < 0.0, "a parried shot flies back as mine")
	hero.free()
	shots.clear()
	got.clear()
	var archer := _block(Vector2(-200, 12), ActBox.FOE, "hit", [])
	hero = _block(Vector2(60, 12), ActBox.HERO, "hit", got)
	shots.fire(ActBox.FOE, Vector2(0, 0), Vector2(2, 0), {"owner": archer})
	archer.free()
	await frames(40)
	check(got.size() == 1 and typeof(got[0].from) == TYPE_NIL, "the shot of someone who is gone still hits, and comes from nobody")
	hero.free()
	shots.free()


func _test_thin() -> void:
	var shots := ActShots.new()
	root.add_child(shots)
	var wall := ActSolid.make(Rect2i(100, -50, 8, 100))
	root.add_child(wall)
	shots.fire(ActBox.HERO, Vector2(0, 0), Vector2(31, 0))
	await frames(5)
	check(shots.list.is_empty(), "a shot of 31 px a step does not pass a wall of 8 px")
	wall.free()
	var got: Array = []
	var foe := _block(Vector2(103, 12), ActBox.FOE, "hit", got)
	shots.fire(ActBox.HERO, Vector2(0, 0), Vector2(41, 0))
	await frames(5)
	check(got.size() == 1, "and it does not jump over a slim target")
	foe.free()
	shots.free()

extends TestKit
## While a hit stops the time, everyone looks at one picture for up to 16 steps. It must be the contact: the blade at the
## foe, the foe already hit. Not a blade overhead, and not the stance of the step before.


func run() -> void:
	_test_phases()
	await frames(2)
	await _test_held()
	await _test_solid()
	await _test_foe()
	_test_foe_blow()


## The first active step is the contact, t 0. No step before it shows it.
func _test_phases() -> void:
	var bad: Array[String] = []
	for startup in range(1, 13):
		for active in range(1, 9):
			var a := ActAttack.from({"name": "x", "startup": startup, "active": active, "recovery": 9})
			var last := -1.0
			for step in a.length():
				var p := a.phase_at(step)
				var u: float = {"startup": 0.0, "active": 1.0, "recovery": 2.0}[p.phase] + p.t
				if u <= last or p.t < 0.0 or p.t > 1.0 or (p.phase == "startup" and p.t > 0.96) or (step == startup and (p.phase != "active" or p.t != 0.0)):
					bad.append("%d / %d step %d: %s %.2f" % [startup, active, step, p.phase, p.t])
				last = u
	check(bad.is_empty(), "the active part starts at t 0 with the contact, every step a little later: %d wrong %s" % [bad.size(), bad.slice(0, 4)])


## Each blow of the presets, thrown at a block: where the placeholder's blade is while the time stands still.
func _test_held() -> void:
	for preset in ActFeel.names():
		var feel := ActFeel.preset(preset)
		for name: String in feel.attacks:
			var a: ActAttack = feel.attacks[name]
			if not ActDoll.MOVES.has(a.clip) or a.slam > 0.0 or a.box.size == Vector2i.ZERO:
				continue
			ActStep.reset()
			var hero := ActHero.new()
			root.add_child(hero)
			hero.set_feel(feel)
			hero.control = func() -> int: return 0
			hero.place(Vector2(100, 100))
			var place := ActAttack.turned(a.box, Vector2(100, 100), 1)
			var foe := ActBody.new()
			root.add_child(foe)
			foe.place(Vector2(place.end.x + 200, 100))
			var got: Array[Dictionary] = []
			var hurt := ActBox.make(foe, ActBox.FOE, func(_hit: Dictionary) -> String:
				got.append(hero.state())
				return "hit")
			foe.add_child(hurt)
			hero.start_attack(name)
			foe.position = Vector2(clampi(place.end.x - 4, 110, 126), hero.position.y)
			var seen: Array[Dictionary] = []
			for i in 40:
				await physics_frame
				if ActStep.left() > 0 and hero.attack != null:
					seen.append(hero.state())
			var ok := seen.size() >= 1 and seen.all(func(s: Dictionary) -> bool: return s.phase == "active" and s.t == 0.0)
			check(ok, "%s %s: %d steps held at the contact %s" % [preset, name, seen.size(), "" if ok or seen.is_empty() else str([seen[0].phase, seen[0].t])])
			if ok and a.clip != "jab_r":
				var tip: Vector2 = ActDoll.tip(seen[0], hero.size)
				check(tip.x > hero.size.x * 0.5 + 8.0 and tip.y < -4.0 and tip.y > -hero.size.y * 1.1, "%s %s: and the blade is at the foe in front of him: %s" % [preset, name, tip.round()])
			hero.free()
			foe.free()
			await frames(1)
	ActStep.reset()


## Right after being hurt a hero blinks. Hitting back is the best moment of the fight: he and his blade must be there in full,
## from the first step of the blow to the last, and in every step in which the time stands still.
func _test_solid() -> void:
	ActStep.reset()
	var hero := ActHero.new()
	root.add_child(hero)
	hero.set_feel(ActFeel.preset("blade"))
	hero.control = func() -> int: return 0
	hero.place(Vector2(100, 100))
	hero.on_floor = true
	hero.hurt.safe = 200
	var ghost := 0
	for i in 30:
		await physics_frame
		ghost += int(hero.modulate.a < 1.0)
	check(ghost >= 10 and ghost <= 20, "who can not be hurt blinks while he stands: faint in %d of 30 steps" % ghost)
	var faint: Array[String] = []
	var blows := 0
	for k in 6:                                       # a blow may begin in any step of the blink
		hero.start_attack("slash_1")
		while hero.attack != null:
			if hero.t == hero.attack.startup and ActStep.left() == 0:
				ActStep.freeze(6)
			await physics_frame
			if hero.attack != null:
				blows += 1
				if hero.modulate.a < 1.0:
					faint.append("%s step %d" % [hero.attack.name, hero.t])
		await frames(k + 1)
	check(blows > 60 and faint.is_empty(), "but in none of %d steps of his blows is he a ghost: %d %s" % [blows, faint.size(), faint.slice(0, 3)])
	faint.clear()
	for k in 6:                                       # hit by a shot of his while he only stands there
		await frames(k + 1)
		ActStep.freeze(5)
		await frames(1)
		for i in 5:
			await physics_frame
			if hero.modulate.a < 1.0:
				faint.append(hero.st)
	check(faint.is_empty(), "nor while the time stands still: %d %s" % [faint.size(), faint.slice(0, 3)])
	hero.free()
	ActStep.reset()


## A foe that is hit after it has moved in this step shows it now, not when the time goes on.
func _test_foe() -> void:
	var foe := ActFoe.new()
	root.add_child(foe)
	foe.place(Vector2(50, 100))
	await frames(5)
	var drawn := [""]
	foe.draw.connect(func() -> void: drawn[0] = foe.st)
	ActStep.freeze(12)
	await frames(3)
	foe.take({"damage": 1, "dir": 1, "stun": 14, "weight": "mid"})
	for i in 6:
		await process_frame
	check(foe.st == "stun" and foe.t == 0 and drawn[0] == "stun", "a foe is drawn as hit while the time stands still ('%s')" % drawn[0])
	foe.free()
	ActStep.reset()


## Its blow runs over its own steps, whatever the pattern says: t 0 is the contact, t 1 the last of them.
func _test_foe_blow() -> void:
	for active: int in [2, 6, 21]:
		var foe := ActFoe.make("walker", {"pattern": {"type": "strike", "active": active}})
		foe.pattern = foe.data.pattern
		foe.st = "attack"
		var seen: Array[float] = []
		for i in active:
			foe.t = i
			seen.append(foe.state().t)
		check(seen[0] == 0.0 and seen[-1] == 1.0, "a blow of %d steps shows its whole picture: t %.2f to %.2f" % [active, seen[0], seen[-1]])
		foe.free()

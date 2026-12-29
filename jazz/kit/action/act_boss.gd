class_name ActBoss
extends ActFoe
## A boss from data: phases by health, each with its own list of patterns; it always warns, and a new phase clears the air first.
##   ActBoss.from({"hp": 120, "size": Vector2i(36, 44), "patterns": {"dash": {"type": "charge", "warn": 30}, "rings": {"type": "ring", "warn": 34}},
##       "phases": [{"from": 1.0, "order": ["dash", "rings"], "rest": 40}, {"from": 0.5, "pick": ["dash", "rings"], "rest": 24, "speed": 1.2}]})
## `order` goes round in its order; `pick` chooses with the boss's own seed, never the same twice in a row.
## It sleeps until start(). Its other numbers are those of ActFoe.REST; `stay` px is how far from the hero it likes to stand.

signal started
signal phase_changed(index: int)

const CHANGE_STEPS: int = 70       # nothing hurts and nothing attacks while it changes
const REST_BOSS: Dictionary = {"size": Vector2i(34, 42), "hp": 100, "damage": 4, "speed": 0.8, "weight": 0.0, "poise": 100000, "sight": 100000, "sight_y": 100000, "rest": 40, "dead_steps": 110, "brain": "stalk", "stay": 70, "dizzy": 90, "colour": Color("#7a3b8f"), "phases": [], "patterns": {}}

var phase: int = 0
var dice := RandomNumberGenerator.new()
var _next: int = 0
var _last: String = ""


static func from(with: Dictionary) -> ActBoss:
	var b := ActBoss.new()
	b.setup("boss", REST_BOSS.merged(with, true))
	b.dice.seed = with.get("seed", 1)
	return b


static func problems(with: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var patterns: Dictionary = with.get("patterns", {})
	for key: String in patterns:
		for p in ActPattern.problems(patterns[key]):
			out.append("%s: %s" % [key, p])
	var phases: Array = with.get("phases", [])
	if phases.is_empty():
		out.append("a boss needs at least one phase")
	var last := 1.01
	for i in phases.size():
		var part: Dictionary = phases[i]
		if float(part.get("from", 1.0)) >= last:
			out.append("phase %d starts at %.2f of the health, that is not below the one before" % [i + 1, part.get("from", 1.0)])
		last = part.get("from", 1.0)
		var names: Array = part.get("order", part.get("pick", []))
		if names.is_empty():
			out.append("phase %d has no patterns" % (i + 1))
		for n: String in names:
			if not patterns.has(n):
				out.append("phase %d wants the pattern '%s', nobody made it" % [i + 1, n])
	return out


func start() -> void:
	if st == "sleep":
		go("move")
		rest_left = 45
		started.emit()


func part() -> Dictionary:
	return data.phases[phase] if phase < data.phases.size() else {}


func _think() -> void:
	match st:
		"sleep":
			fall_and_move()
		"change":
			vel.x = 0.0
			fall_and_move()
			if t % 9 == 0:
				ActJuice.burst(middle(), 4, data.colour)
			if t >= CHANGE_STEPS:
				rest_left = 20
				go("move")
		"dead":
			if t % 8 == 0:
				ActJuice.burst(middle() + Vector2(dice.randf_range(-0.5, 0.5) * size.x, dice.randf_range(-0.5, 0.5) * size.y), 8, data.colour if t % 16 == 0 else Color.WHITE)
				ActJuice.shake(0.35)
			if t >= data.dead_steps:
				queue_free()
		_:
			super()


func _choose() -> Dictionary:
	var now := part()
	var names: Array = now.get("order", now.get("pick", []))
	if names.is_empty():
		return {"type": "strike", "warn": 30}
	var name_: String
	if now.has("order"):
		name_ = names[_next % names.size()]
		_next += 1
	else:
		var free := names.filter(func(n: String) -> bool: return n != _last or names.size() == 1)
		name_ = free[dice.randi_range(0, free.size() - 1)]
	_last = name_
	return data.patterns[name_]


## Walks (or floats) to its distance, always facing the hero.
func _brain() -> void:
	if data.brain != "stalk":
		super()
		return
	var way := target_feet() - position
	if absf(way.x) > 4.0 * tall:
		_turn_to(signi(roundi(signf(way.x))))
	var off := absf(way.x) - float(data.stay)
	var speed: float = part().get("speed", data.speed)
	vel.x = signf(way.x) * signf(off) * speed if absf(off) > 6.0 * tall else 0.0
	if flies():
		vel.y = clampf((home.y + sin(steps / 25.0) * 6.0 * tall - position.y) * 0.08, -1.5 * tall, 1.5 * tall)
		move(vel)
	else:
		fall_and_move()


func go(to: String) -> void:
	if to == "move" and st == "recover":
		rest_left = part().get("rest", data.rest)
	super(to)


func take(hit: Dictionary) -> String:
	if st in ["sleep", "change"]:
		return "miss"
	var result := super(hit)
	if hp > 0 and result == "hit":
		var into := phase
		while into + 1 < data.phases.size() and hp <= float(data.phases[into + 1].get("from", 0.0)) * int(data.hp):
			into += 1
		if into != phase:
			phase = into
			_next = 0
			_clear_shots()
			visible = true
			hurt.on = true
			hurt.safe = CHANGE_STEPS
			go("change")
			ActJuice.flash(0.4)
			phase_changed.emit(phase)
	return result


func _die(dir: int) -> void:
	super(dir)
	vel = Vector2.ZERO
	_clear_shots()
	ActStep.slow(60, 0.33)
	ActJuice.flash(0.6)


func _clear_shots() -> void:
	if ActShots.current != null:
		ActShots.current.clear(hurt.team)


func state() -> Dictionary:
	var s := super()
	if st == "change":
		s.merge({"clip": "super_pose", "phase": "active", "t": float(t) / CHANGE_STEPS}, true)
	s["phase_index"] = phase
	return s


func draw_shape() -> void:
	var s := state()
	var w := float(size.x)
	var h := float(size.y)
	var d := float(facing)
	var body: Color = data.colour
	if s.flash or (st == "change" and t / 4 % 2 == 0):
		body = Color.WHITE
	elif st == "warn" and t / 3 % 2 == 0:
		body = body.lightened(0.4)
	if st == "dead" and t / 3 % 2 == 0:
		return
	var dark := body.darkened(0.5)
	var bob := sin(steps * 0.08) * 1.5
	var low: float = h * (0.16 * s.t if st == "warn" else 0.0)
	draw_colored_polygon([Vector2(-w * 0.55, 0), Vector2(-w * 0.4, -h * 0.62 + low), Vector2(w * 0.4, -h * 0.62 + low), Vector2(w * 0.55, 0)], dark)
	draw_colored_polygon([Vector2(-w * 0.42, -h * 0.3), Vector2(-w * 0.5, -h * 0.72 + low + bob), Vector2(0, -h * 0.84 + low + bob), Vector2(w * 0.5, -h * 0.72 + low + bob), Vector2(w * 0.42, -h * 0.3)], body)
	var head := Vector2(d * 3.0, -h * 0.84 + low + bob)
	draw_circle(head, h * 0.15, dark)
	draw_rect(Rect2((head + Vector2(d * 2.0 - 3.0, -2)).round(), Vector2(6, 3)), Color("#ffe27a") if phase == 0 else ActPattern.RED)
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon([head + Vector2(side * h * 0.08, -h * 0.1), head + Vector2(side * h * 0.2, -h * 0.28), head + Vector2(side * h * 0.15, -h * 0.02)], Color("#efe6cf"))
		var reach := Vector2(d * w * 0.35, -h * 0.1) if st == "attack" else (Vector2(-d * w * 0.1, -h * 0.35 * s.t) if st == "warn" else Vector2.ZERO)
		var hand := Vector2(side * w * 0.55, -h * 0.35 + low - bob) + reach
		draw_line(Vector2(side * w * 0.45, -h * 0.65 + low + bob), hand, dark, 5.0)
		draw_circle(hand, 5.0, body)
	if st == "dizzy":
		for i in 4:
			var a := steps * 0.1 + TAU * i / 4.0
			draw_rect(Rect2(Vector2(cos(a) * w * 0.5, -h - 8 + sin(a) * 3.0).round(), Vector2(3, 3)), Color("#ffe27a"))

extends TestKit
## The score of a hit: a blow inside every aim has 100, each planted weakness costs points and is named, a miss has no score.


func run() -> void:
	var good := _facts()
	var s := LookScore.of(good)
	check(s.score == 100 and s.weakest == "" and s.kind == "crowd" and s.weight == "heavy", "a heavy blow inside every aim has 100: %s" % [s])
	var f := _facts()
	f.steps_of.frozen = 1
	s = LookScore.of(f)
	check(s.score < 100 and s.weakest.begins_with("freeze: 1 "), "a world that hardly stops costs points and is named: %s" % [s])
	f = _facts()
	f.sounds = {"at_hit": 0}
	f.felt.shake = 2.5
	s = LookScore.of(f)
	check(s.score == 85 and s.weakest.begins_with("sound: 0 "), "a silent hit loses all the points of sound: %s" % [s])
	f = _facts()
	f.felt.startup = 3
	check(LookScore.of(f).weakest.begins_with("startup: 3 "), "a heavy blow without wind-up is named")
	f = _facts()
	f.felt.recovery = 30
	check(LookScore.of(f).weakest == "recovery: 30 steps to come back, aim 16 to 20", "a heavy blow that hangs is named")
	f = _facts()
	f.felt.crowd = false
	check(LookScore.of(f).weakest == "freeze: 6 steps the world stops, aim 12", "a duel stops longer")
	f = _facts()
	f.felt.sparks = -1
	s = LookScore.of(f)
	check(s.score == 100 and s.not_measured == ["sparks"], "what nobody can measure costs nothing and is said: %s" % [s])
	f = _facts()
	f.blows = [f.duplicate(true), {"contact": {"hit": false}, "steps_of": {"frozen": 0}}]
	f.steps_of = {"frozen": 40}
	check(LookScore.of(f).score == 100, "a chain is judged by its first blow")
	f = _facts()
	f.contact.hit = false
	check(LookScore.of(f).is_empty() and LookScore.of({}).is_empty(), "a miss has no score")
	var c := LookScore.forgiving({"buffer": 5, "coyote": 2, "attack_buffer": 12, "parry": 0})
	check(c.map(func(r: Dictionary) -> String: return r.says) == ["jump pressed too early: 83 ms", "jump pressed too late: 33 ms (aim 80 to 150)", "attack pressed too early: 200 ms"],
		"the hands are forgiven in ms, and a short window is named: %s" % [c])


static func _facts() -> Dictionary:
	return {"contact": {"hit": true, "held_steps": 6}, "steps_of": {"frozen": 6}, "sounds": {"at_hit": 2},
		"felt": {"weight": 3, "startup": 9, "recovery": 18, "shake": 2.5, "sparks": 13, "crowd": true}}

extends TestKit
## The pictures of a hero: start, turn, skid, apex, land_hard and dash_end come and go in time, take nothing away from the hands,
## and a sheet that lacks them shows what stood there before.

const FLAT: Array = [
	"..............................", "..............................", "..............................", "..............................", "..............................", "..............................", "..............................",
	"..............................", "..............................", "..............................", "..............................", "...P..........................", "##############################"]
const R: int = ActInput.RIGHT
const L: int = ActInput.LEFT
const J: int = ActInput.JUMP
const OLD: Array[String] = ["idle", "run", "jump", "fall", "land", "dash", "hit_mid", "ko"]

var hero: ActHero
var map: ActMap
var script_: Array = []              # [[steps, buttons], ...]


func run() -> void:
	await frames(2)
	_names()
	await _come_and_go()
	await _old_sheet()
	await _take_nothing()
	await _skin()
	await _as_drawn()
	await _stands_in()
	_clean()


func _clean() -> void:
	for n: Node in [hero, map]:
		if is_instance_valid(n):
			n.free()


func _setup(which: String = "blade") -> void:
	_clean()
	ActStep.reset()
	map = ActMap.make(FLAT)
	root.add_child(map)
	hero = ActHero.new()
	hero.set_feel(ActFeel.preset(which))
	root.add_child(hero)
	hero.place(map.spawn("P"))
	hero.control = _pressed
	script_ = []
	await frames(3)


func _pressed() -> int:
	while not script_.is_empty():
		script_[0][0] -= 1
		if script_[0][0] >= 0:
			return script_[0][1]
		script_.pop_front()
	return 0


## The clips one after the other: [clip, steps, first t, last t, phase].
func film(what: Array, for_steps: int) -> Array:
	script_ = what.duplicate(true)
	var out: Array = []
	for i in for_steps:
		await process_frame              # the step is done
		var s := hero.state()
		if out.is_empty() or out[-1][0] != s.clip:
			out.append([s.clip, 0, s.t, s.t, s.phase])
		out[-1][1] += 1
		out[-1][3] = s.t
		await physics_frame
	return out


func clips(f: Array) -> Array:
	return f.map(func(e: Array) -> String: return e[0])


func _names() -> void:
	var has := func(c: String) -> bool: return c in ["idle", "run", "jump"]
	var got := ["start", "turn", "skid", "dash_end", "apex", "fall", "land_hard", "dash", "roll", "idle", "slash_9"].map(func(c: String) -> String: return ActClips.known(c, has))
	check(got == ["run", "run", "run", "run", "jump", "jump", "idle", "run", "run", "idle", "slash_9"], "with idle, run and jump alone every name has its picture: %s" % [got])
	for clip: String in ActClips.INSTEAD:
		ActClips.known(clip, func(_c: String) -> bool: return false)     # a ring would never come back
	check(true, "no name leads back to itself")


func _come_and_go() -> void:
	await _setup()
	var f: Array = await film([[30, R], [20, L], [30, 0]], 80)
	check(clips(f) == ["start", "run", "turn", "run", "skid", "idle"], "run, turn, let go: %s" % [clips(f)])
	check(f[0][1] == 6 and f[2][1] == 8 and f[4][1] == 10, "for 6, 8 and 10 steps: %s" % [f.map(func(e: Array) -> int: return e[1])])
	check([0, 2, 4].all(func(i: int) -> bool: return f[i][2] == 0.0 and f[i][3] == 1.0 and f[i][4] == "active"), "each from t 0 to 1")
	near(f[1][2], 0.2, 0.08, "the run goes on where a run begins")
	near(f[3][2], 0.2, 0.08, "after a turn too")
	await _setup()
	f = await film([[2, R], [30, 0]], 30)
	check(not "skid" in clips(f), "a tap is no skid: %s" % [clips(f)])
	f = await film([[24, J], [40, 0]], 64)
	check(clips(f) == ["jump", "apex", "fall", "land", "idle"], "a jump: %s" % [clips(f)])
	var top: Array = f.filter(func(e: Array) -> bool: return e[0] == "apex")[0]
	check(top[1] >= 6 and top[1] <= 12 and top[2] < 0.15 and top[3] > 0.85, "its top lasts %d steps, t %.2f to %.2f" % [top[1], top[2], top[3]])
	hero.place(hero.position - Vector2(0, 20))
	hero.go("air")
	f = await film([], 30)
	check(not "apex" in clips(f), "who only steps off an edge has no top: %s" % [clips(f)])
	f = await film([[2, ActInput.DASH], [60, 0]], 50)
	check(clips(f) == ["dash", "dash_end", "idle"], "a dash: %s" % [clips(f)])
	for spec: Array in [[1.5, "land"], [3.0, "land_hard"]]:
		await _setup()
		hero.place(hero.position - Vector2(0, spec[0] * 26))
		hero.go("air")
		f = await film([], 70)
		check(clips(f) == ["fall", spec[1], "idle"], "down from %.1f body heights: %s" % [spec[0], clips(f)])
	await _setup()
	hero.take({"damage": 1})
	check(hero.state().clip == "hurt" and hero.state().phase == "stun", "hurt")


## The pictures of the games that exist stay as they are.
func _old_sheet() -> void:
	await _setup()
	hero.has_clip = func(c: String) -> bool: return c in OLD
	var f: Array = await film([[30, R], [20, L], [16, 0], [30, J], [30, 0], [3, ActInput.DASH], [40, 0]], 170)
	check(clips(f).all(func(c: String) -> bool: return c in OLD), "an old sheet is never asked for a new picture: %s" % [clips(f)])
	for which: String in ["blade", "pixel480"]:
		await _setup(which)
		hero.has_clip = func(c: String) -> bool: return c in OLD
		f = await film([[30, R], [20, L], [20, R], [2, 0]], 72)
		check(clips(f) == ["run"], "%s: without a picture for the turn he runs on through it, no step of standing in between: %s" % [which, f.map(func(e: Array) -> String: return "%s %d" % [e[0], e[1]])])
	hero.take({"damage": 1})
	check(hero.state().clip == "hit_mid", "and shows its old one when he is hurt")


## Every button works in every step of the new pictures.
func _take_nothing() -> void:
	var late: Array[String] = []
	for spec: Array in [["start", [[20, R]], 0], ["turn", [[20, R], [30, L]], 20], ["skid", [[20, R], [20, 0]], 20], ["land_hard", [], 0]]:
		for wait: int in [1, 3, 5]:
			for b: Array in [[J, "air"], [ActInput.DASH, "dash"], [ActInput.ATTACK, "attack"]]:
				await _setup()
				if spec[0] == "land_hard":
					hero.place(hero.position - Vector2(0, 100))
					hero.go("air")
				script_ = spec[1].duplicate(true)
				for i in 200:
					await physics_frame
					await process_frame
					if hero.state().clip == spec[0]:
						break
				await frames(wait - 1)
				await process_frame
				script_ = [[2, b[0]]]
				await frames(1)
				await process_frame
				if hero.st != b[1]:
					late.append("%s step %d: %s, not %s" % [spec[0], wait, hero.st, b[1]])
	check(late.is_empty(), "jump, dash and blow leave start, turn, skid and land_hard in the step of the press: %s" % [late])
	await _setup()
	hero.place(hero.position - Vector2(0, 100))
	hero.go("air")
	script_ = [[80, R]]
	while not hero.on_floor:
		await frames(1)
	var x := hero.position.x
	await frames(10)
	near(hero.position.x - x, 20.0, 1.0, "nor does a deep fall cost a px of the run")


## A skin that knows its clips is asked by itself.
func _skin() -> void:
	await _setup()
	var made := GDScript.new()
	made.source_code = "extends Node2D\nfunc has_clip(clip: String) -> bool:\n\treturn clip == \"skid\"\n"
	made.reload()
	hero.set_skin(made.new())
	check(hero.shows("skid") and not hero.shows("turn"), "a skin with has_clip() says itself what it has")


## A picture that says how far its run goes in one round and how long it breathes.
class Drawn extends RefCounted:
	var strides: Dictionary = {"run": 30.0}
	var steps: Dictionary = {"idle": {"loop": 96}, "run": {"loop": 20}, "fall": {"loop": 12}}
	var clips: Array[String] = ["idle", "run", "fall", "cut"]

	func has(clip: String) -> bool:
		return clip in clips


## px the feet go for one round of the clip shown, from where t jumps back to 0 to where it does so again; -1: it never did.
func _round(who: ActBody, clip: String, for_steps: int) -> float:
	var from := NAN
	var last := 0.0
	for i in for_steps:
		await frames(1)
		await process_frame
		var s := who.state()
		if s.clip != clip:
			return -1.0
		if s.t < last - 0.5:
			if not is_nan(from):
				return absf(who.position.x - from)
			from = who.position.x
		last = s.t
	return -1.0


## The feet stand still on the ground only if the legs turn as fast as the ground goes by; sounds and dust hang on the same feet.
func _as_drawn() -> void:
	await _setup()
	script_ = [[200, R]]
	await frames(12)
	near(await _round(hero, "run", 60), hero.feel.run_speed * 22.0, 2.0, "without a word from the picture one round of the run is 22 steps long")
	await _setup()
	hero.wears(Drawn.new())
	var at: Array = []
	hero.moved.connect(func(what: String, how: Dictionary) -> void:
		if what == "step":
			at.append([hero.position.x, how.foot, hero.state().t]))
	script_ = [[200, R]]
	await frames(12)
	near(await _round(hero, "run", 60), 30.0, 2.0, "drawn for 30 px he runs 30 px in one round")
	await frames(40)
	var far := range(3, at.size()).map(func(i: int) -> float: return at[i][0] - at[i - 1][0])
	check(at.size() > 4 and far.all(func(d: float) -> bool: return absf(d - 15.0) <= 2.0), "a foot comes down every 15 px: %s" % [far])
	check(at.all(func(e: Array) -> bool: return absf(e[2] - 0.5 * e[1]) < 0.1), "foot 0 at t 0, foot 1 at t 0.5: %s" % [at.map(func(e: Array) -> String: return "%d %.2f" % [e[1], e[2]])])
	script_ = []
	await frames(20)
	await process_frame
	var t: float = hero.state().t
	await frames(24)
	await process_frame
	near(fposmod(hero.state().t - t, 1.0), 0.25, 0.001, "24 steps are a quarter of a breath of 96")


## The rules name only what the picture has, so whoever reads clip and t (body, hand, front arm, blade) gets one and the same.
func _stands_in() -> void:
	await _setup()
	var art := Drawn.new()
	hero.wears(art)
	var seen := {}
	script_ = [[20, R], [20, L], [12, 0], [24, J], [40, 0], [3, ActInput.DASH], [40, 0], [3, ActInput.ATTACK], [40, 0]]
	for i in 230:
		await frames(1)
		await process_frame
		seen[[hero.st, hero.state().clip]] = true
		if i == 210:
			hero.take({"damage": 1})
	var names := seen.keys().map(func(k: Array) -> String: return "%s: %s" % k)
	check(seen.keys().all(func(k: Array) -> bool: return art.has(k[1])), "he asks for no clip that is not there: %s" % [names])
	check(["air: run", "air: fall", "dash: run", "attack: cut", "hurt: idle", "stand: run", "stand: idle"].all(func(k: String) -> bool: return k in names), "and has one for all he does")
	await _setup()
	hero.set_skin(Node2D.new())
	check(not hero.shows("turn") and not hero.shows("hurt") and hero.shows("run"), "a skin that says nothing is asked for no clip of the new ones")

extends Node2D
## Any hero of numbers (ActFeel) as the placeholder doll in a plain room, for the motion viewer (kit look), before there is a picture of your own:
##   kit/look/film.sh turn stage=kit/action feel=blade          more moves: kit/look/film.sh moves stage=kit/action feel=pixel480
## Every move is played with the buttons.

const J := ActInput.JUMP
const A := ActInput.ATTACK
const R := ActInput.RIGHT
const AWAY: Array[String] = ["idle", "start", "run", "turn", "skid", "jump", "hop", "dash", "deep"]     # moves with the foe out of the way
const WAY: Dictionary = {"up": ActInput.UP | A, "crouch": ActInput.DOWN | A, "air_up": ActInput.UP | A, "air_down": ActInput.DOWN | A}

var hands := Hands.new()
var feel: ActFeel = ActFeel.preset("blade")
var asked: String = ""


class Hands extends Node2D:
	var hero: ActHero
	var moves: Dictionary = {}           # move -> [[buttons, from step, for steps], ...]
	var step: int = -1
	var playing: String = ""

	func _init() -> void:
		add_to_group("look")
		process_physics_priority = -100

	func _physics_process(_delta: float) -> void:
		step += int(playing != "" and ActStep.running())

	func bits() -> int:
		var out := 0
		if playing == "song":
			return _sing() if look_busy() else 0
		for press: Array in moves.get(playing, []):
			out |= int(press[0]) if step >= int(press[1]) and step < int(press[1]) + int(press[2]) else 0
		return out

	## The whole row: the chain, up, behind it, the chain in the air, down. A hand that hammers and looks at what hits.
	func _sing() -> int:
		var last: String = hero.attack.name if hero.attack != null else ""
		var hit := hero.attack != null and hero.connected
		var f := hero.feel
		if last == f.specials.get("up", "") or last == f.specials.get("air_down", ""):
			return J if last == f.specials.get("up", "") and hit else 0
		var way := ActInput.UP if hit and last == f.chain[-1] else ActInput.DOWN if hit and last == f.air_chain[-1] else 0
		return (A if step % 4 < 2 and (hero.t > 8 or hero.st != "air") else 0) | way | (0 if hero.on_floor else J)

	func look_moves() -> Array[String]:
		return Array(moves.keys(), TYPE_STRING, "", null)

	func look_play(move: String) -> void:
		playing = move
		step = -1
		if move == "deep":                 # down from high up
			hero.place(hero.position - Vector2(0, roundi(hero.height() * 4.6)))
			hero.go("air")

	func look_busy() -> bool:
		return moves.get(playing, []).any(func(press: Array) -> bool: return step < int(press[1]) + int(press[2])) or hero.st != "stand" or hero.state().clip in ["land", "land_hard", "skid", "turn"]

	func look_body() -> CanvasItem:
		return hero

	func look_phase() -> String:
		return hero.state().phase if hero.st == "attack" else "loop"

	func look_points() -> Dictionary:
		var s := hero.state()
		var j := ActDoll._joints(ActDoll._pose(s), hero.size.y, hero.facing)
		return {"tip": hero.position + ActDoll.tip(s, hero.size), "hand": hero.position + j.hand, "feet": hero.position}


func look_for(move: String) -> void:
	asked = move


func _init() -> void:
	for word in OS.get_cmdline_user_args():
		if word.begins_with("feel="):
			feel = ActFeel.preset(word.trim_prefix("feel="))
	var far := feel.rise_steps                # steps to the top of a jump
	var m := {"idle": [[0, 0, 60]], "start": [[R, 0, 14]], "run": [[R, 0, 44]], "turn": [[R, 0, 24], [ActInput.LEFT, 24, 20]], "skid": [[R, 0, 20], [0, 20, 16]], "hop": [[J, 0, 3]], "jump": [[J, 0, far]], "deep": [[0, 0, 4]],
		"dash": [[ActInput.DASH | R, 0, 3]], "combo": []}
	for i in feel.chain.size():
		m[feel.chain[i]] = [[A, 0, 3]]
		m.combo.append([A, 13 * i, 3])
	for i in feel.air_chain.size():
		m[feel.air_chain[i]] = [[J, 0, 12], [A, 12, 3]]
	for way: String in feel.specials:
		m[feel.specials[way] + ("_air" if m.has(feel.specials[way]) else "")] = [[ActInput.DASH | R, 0, 6], [A, 6, 3]] if way == "dash" else [[J, 0, far], [WAY[way], far, 3]] if way.begins_with("air") else [[WAY[way], 0, 3]]
	if feel.specials.has("up") and not feel.air_chain.is_empty():
		m["song"] = [[0, 0, 100]]
	hands.moves = m


func _ready() -> void:
	var picture := Vector2i(480, 270) if feel.size.y > 40 else Vector2i(320, 180)
	var view := ActPixelView.new(picture)
	add_child(view)
	add_child(hands)
	var tile := 16
	var lines: Array = ["#".repeat(60)]
	for i in 30:
		lines.append("#" + ".".repeat(58) + "#")
	var map := ActMap.make(lines + ["#".repeat(60), "#".repeat(60)], tile)
	var hero := ActHero.new()
	var camera := ActCamera.new()
	hands.hero = hero
	hero.set_feel(feel)
	hero.control = hands.bits
	for n: Node in [map, hero, ActJuice.new(), camera]:
		view.world.add_child(n)
	hero.place(Vector2(400, 31 * tile))
	var ahead := 260 if asked in AWAY else roundi(feel.size.y * 0.95)
	var foe := ActFoe.make("walker", {"hp": 9999, "speed": 0.0, "touch": false, "rest": 99999, "sight": 0, "bounce": 0.5}).scaled(feel.grown)
	view.world.add_child(foe)
	foe.place(Vector2(400 + ahead, 31 * tile))
	camera.follow(hero)

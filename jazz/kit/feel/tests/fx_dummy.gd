class_name FxDummy
extends ActHero
## Stand-in for tests: a hero of 57 px whose points are baked, one set for every picture of a small sheet, as a real sheet has them:
## clip -> phase -> [{name: [x, y]}, ...], px from the feet, facing right. The picture is the placeholder doll in those poses.
## For the motion viewer:  kit/look/film.sh slash_1 run stage=res://kit/feel/tests/fx_stage.gd

const PICTURES: Dictionary = {"loop": 8, "startup": 3, "active": 3, "recovery": 4, "stun": 2}

const A := ActInput.ATTACK
const R := ActInput.RIGHT
## Moves that it plays by itself: [[steps, buttons], ...]
const MOVES: Dictionary = {
	"idle": [[60, 0]], "run": [[50, R]], "turn": [[24, R], [24, ActInput.LEFT]], "stop": [[24, R], [30, 0]], "jump": [[24, ActInput.JUMP], [30, 0]], "dash": [[26, ActInput.DASH | R], [10, 0]],
	"slash_1": [[3, A]], "combo": [[3, A], [9, 0], [3, A], [9, 0], [3, A]], "rise": [[3, A | ActInput.UP]], "great": [[3, A | ActInput.DOWN]], "air_slash": [[8, ActInput.JUMP], [3, ActInput.JUMP | A]]}

static var _baked: Dictionary = {}
var more: Dictionary = {}              # points that only some sheets name, such as "tail": px from the feet, facing right
var less: Array[String] = []           # points that this sheet does not name
var _to_press: Array = []


static func make(feet: Vector2 = Vector2.ZERO, d: FxDummy = null) -> FxDummy:
	d = d if d != null else FxDummy.new()
	var f := ActFeel.preset("blade")
	f.add([{"name": "great", "clip": "sword_3", "startup": 10, "active": 4, "recovery": 24, "box": Rect2i(-6, -34, 44, 36), "weight": "finisher", "damage": 8, "launch": 3.0, "lunge": 1.4}])
	f.specials["crouch"] = "great"
	d.feel = f.scaled(2.4)
	d.control = d._hands
	d.position = feet
	return d


func look_moves() -> Array[String]:
	var out: Array[String] = []
	out.assign(MOVES.keys())
	return out


func look_play(move: String) -> void:
	_to_press = MOVES[move].duplicate(true)


func look_busy() -> bool:
	return not _to_press.is_empty() or st != "stand" or land_t > 0


func _hands() -> int:
	while not _to_press.is_empty():
		_to_press[0][0] -= 1
		if _to_press[0][0] >= 0:
			return _to_press[0][1]
		_to_press.pop_front()
	return 0


## Clip, phase and place in it, as the picture that is shown has them: a few pictures for each phase.
func shown() -> Dictionary:
	var s := super.state()
	var n: int = PICTURES.get(s.phase, 4)
	s.t = clampi(int(s.t * n + 0.0001), 0, n - 1) / float(maxi(n - 1, 1)) if s.phase == "active" else (clampi(int(s.t * n), 0, n - 1) + 0.5) / n
	return s


func look_points() -> Dictionary:
	var s := shown()
	var key := "%s %s %.3f" % [s.clip, s.phase, s.t]
	if not _baked.has(key):
		_baked[key] = _bake(s.merged({"facing": 1}, true))
	var out := {"feet": position}
	for id: String in _baked[key].merged(more):
		var p: Array = _baked[key].get(id, more.get(id))
		if not id in less:
			out[id] = position + Vector2(p[0] * facing, p[1])
	return out


func _bake(s: Dictionary) -> Dictionary:
	var pose := ActDoll._pose(s)
	var j := ActDoll._joints(pose, feel.size.y, 1.0)
	var out := {"neck": j.neck, "hip": j.hip, "head": j.neck + j.up * feel.size.y * 0.1, "base": j.hand, "hand": j.hand, "tip": ActDoll.tip(s, feel.size), "foot_r": j.foot, "foot_l": Vector2(-j.foot.x, j.foot.y)}
	for id: String in out:
		out[id] = [roundi(out[id].x), roundi(out[id].y)]
	return out


func look_smear() -> CanvasItem:
	var f := FxFeel.of(self)
	return f.trail if f != null else null


## For after-images: the same shape in one colour.
func look_ghost(on: CanvasItem, colour: Color) -> void:
	var s := shown()
	ActDoll._figure(on, ActDoll._pose(s), size.y, facing, {"skin": colour, "hair": colour, "coat": colour, "dark": colour, "leg": colour, "blade": colour, "gun": colour}, false, ActDoll._blade(s), false)


func draw_shape() -> void:
	var s := shown()
	ActDoll._figure(self, ActDoll._pose(s), size.y, facing, colours, false, ActDoll._blade(s), false)

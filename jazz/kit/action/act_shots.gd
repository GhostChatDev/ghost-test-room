class_name ActShots
extends Node2D
## All bullets of the world in one node, never more than `cap` at once. Put one into the world.
##   ActShots.current.fire(ActBox.FOE, from, Vector2(2, 0), {"damage": 2})
##   ActShots.current.fan(ActBox.FOE, from, to, {"speed": 1.6, "count": 5, "spread": 60.0})
## Data of a shot (all optional): speed px a step, damage, weight (ActWeight: "light", "mid", "heavy", "finisher"), size px, life steps, pull px per step² down, turn (degrees a step it bends to its target),
## pierce, through (flies through walls), colour, clip, knock, launch, stun, freeze, owner, count, spread degrees, steps (flight time of an arc).

const STRIDE: float = 4.0         # px; a fast shot moves in pieces of this length, so it can not jump over a thin wall or a slim target
const LIFE: int = 240             # steps
const COLOURS: Array[Color] = [Color("#ffe27a"), Color("#ff6b7d"), Color("#c8b8ff")]

static var current: ActShots = null

var cap: int = 96
var list: Array[Dictionary] = []
var refused: int = 0              # shots that found no place
var painter: Callable = Callable()   # func(canvas: ActShots, shot: Dictionary) -> void


func _init() -> void:
	z_index = 20
	process_physics_priority = 20


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


## One shot. False when the pool is full, or when a foe fires from outside the picture.
func fire(team: int, from: Vector2, v: Vector2, data: Dictionary = {}) -> bool:
	if list.size() >= cap or (team == ActBox.FOE and not ActWorld.view().has_point(Vector2i(from))):
		refused += 1
		return false
	var s := {"team": team, "at": from, "v": v, "damage": 1, "weight": ActWeight.MID if team == ActBox.FOE else ActWeight.LIGHT, "size": 5, "life": LIFE, "age": 0, "pull": 0.0, "turn": 0.0, "pierce": false,
		"through": false, "colour": COLOURS[team], "clip": "", "owner": null, "done": {}}
	s.merge(data, true)
	s.done = {}
	list.append(s)
	return true


func aimed(team: int, from: Vector2, to: Vector2, data: Dictionary = {}) -> int:
	return int(fire(team, from, from.direction_to(to) * float(data.get("speed", 2.0)), data))


## `count` shots spread evenly over `spread` degrees around the way to `to`.
func fan(team: int, from: Vector2, to: Vector2, data: Dictionary = {}) -> int:
	var n: int = data.get("count", 3)
	var wide := deg_to_rad(data.get("spread", 40.0))
	var made := 0
	for i in n:
		var angle := from.direction_to(to).angle() + (0.0 if n < 2 else wide * (float(i) / (n - 1) - 0.5))
		made += int(fire(team, from, Vector2.from_angle(angle) * float(data.get("speed", 2.0)), data))
	return made


## `count` shots to all sides, the first one at `start` degrees.
func ring(team: int, from: Vector2, data: Dictionary = {}, start: float = 0.0) -> int:
	var n: int = data.get("count", 8)
	var made := 0
	for i in n:
		made += int(fire(team, from, Vector2.from_angle(deg_to_rad(start) + TAU * i / n) * float(data.get("speed", 2.0)), data))
	return made


## A throw that comes down on `to` after data.steps steps (50 when not given).
func arc(team: int, from: Vector2, to: Vector2, data: Dictionary = {}) -> bool:
	var n: int = data.get("steps", 50)
	var pull: float = data.get("pull", 0.15)
	return fire(team, from, Vector2((to.x - from.x) / n, (to.y - from.y) / n - pull * (n + 1) / 2.0), data.merged({"pull": pull}, true))


func count_of(shooter: Node) -> int:
	return list.reduce(func(n: int, s: Dictionary) -> int: return n + int(is_same(s.owner, shooter)), 0)


## Takes the shots of other teams inside r away. Returns how many.
func cut(team: int, r: Rect2i) -> int:
	var before := list.size()
	for s in list:
		if s.team != team and _rect(s).intersects(r):
			ActJuice.burst(s.at, 3, s.colour)
			s.life = 0
	list = list.filter(func(s: Dictionary) -> bool: return s.life > 0)
	return before - list.size()


func clear(team: int = -1) -> void:
	list = list.filter(func(s: Dictionary) -> bool: return team >= 0 and s.team != team)


func _rect(s: Dictionary) -> Rect2i:
	var n: int = s.size
	return Rect2i(int(roundf(s.at.x)) - n / 2, int(roundf(s.at.y)) - n / 2, n, n)


func _physics_process(_delta: float) -> void:
	if ActStep.running():
		var view := ActWorld.view().grow(roundi(8 * ActJuice.unit()))
		for s in list.duplicate():
			_step(s, view)
		list = list.filter(func(s: Dictionary) -> bool: return s.life > 0)
	queue_redraw()


func _step(s: Dictionary, view: Rect2i) -> void:
	s.age += 1
	s.life -= 1
	s.v.y += s.pull
	if s.turn > 0.0:
		var goal := _goal(s)
		if goal != Vector2.INF:
			var bend := deg_to_rad(s.turn)
			s.v = s.v.rotated(clampf(s.v.angle_to(goal - s.at), -bend, bend))
	var parts := maxi(ceili(s.v.length() / STRIDE), 1)
	for i in parts:
		s.at += s.v / parts
		var r := _rect(s)
		_hit(s, r)
		if s.life <= 0:
			return
		if not s.through and ActWorld.solid(r):
			if s.team == ActBox.HERO:
				ActWorld.strike_walls(r, s.damage)
			ActJuice.burst(s.at, 2, s.colour)
			s.life = 0
			return
	if not view.has_point(Vector2i(s.at)) and not (s.pull > 0.0 and s.at.y < view.position.y and s.at.x > view.position.x and s.at.x < view.end.x):
		s.life = 0


func _hit(s: Dictionary, r: Rect2i) -> void:
	var dir := 1 if s.v.x >= 0.0 else -1
	var weight := ActWeight.of(s.weight)
	var hit := {"name": s.clip, "damage": s.damage, "knock": s.get("knock", 1.0) * dir, "launch": s.get("launch", 0.0), "stun": s.get("stun", 8), "freeze": s.get("freeze", ActWeight.SHOT[weight]),
		"weight": weight, "from": s.owner if is_instance_valid(s.owner) else null, "dir": dir, "kind": "shot", "shake": 0.0}
	var answers := ActBox.strike(s.team, r, hit, s.done)
	if not answers.is_empty() and hit.from is ActHero:
		(hit.from as ActHero).tell_hits(s.clip if s.clip != "" else "shot", weight, answers)
	for answer in answers:
		if answer.result == "parry":          # it flies back to where it came from
			s.team = (answer.box as ActBox).team
			s.v = -s.v
			s.pull = 0.0
			s.life = LIFE
			s.done = {}
			s.colour = COLOURS[s.team]
			return
		if answer.result == "block" or not s.pierce:
			s.life = 0
			return


func _goal(s: Dictionary) -> Vector2:
	var best := Vector2.INF
	for b in ActBox.all:
		if b.team != s.team and b.on and b.team != ActBox.NEUTRAL:
			var at := Vector2(b.rect().get_center())
			if best == Vector2.INF or at.distance_squared_to(s.at) < best.distance_squared_to(s.at):
				best = at
	return best


func _draw() -> void:
	for s in list:
		if painter.is_valid():
			painter.call(self, s)
			continue
		var at: Vector2 = s.at.round()
		var r: float = s.size * 0.5
		var dark: Color = s.colour.darkened(0.45)
		if s.team == ActBox.HERO:            # long and flat: mine; round with a dark edge: dangerous
			var back: Vector2 = s.v.normalized() * (s.size + 2)
			draw_line(at - back, at, dark, maxf(s.size - 1, 2))
			draw_line(at - back * 0.5, at, s.colour, maxf(s.size - 2, 1))
			draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color.WHITE)
		else:
			draw_circle(at, r + 1.5, Color("#2a0f1c"))
			draw_circle(at, r + 0.5, s.colour)
			draw_circle(at, maxf(r - 1.0, 1.0), Color.WHITE if s.age / 4 % 2 == 0 else s.colour.lightened(0.5))

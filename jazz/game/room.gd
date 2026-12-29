class_name GameRoom
extends Node2D
## The room from GameData.ROOM: walls, foes, the light at the goal, and the buttons that are shown to whoever needs them. Behind it stands the place
## (place.gd, baked into art/place): one light that also falls on hero, foes and walls, and lamps, cloth, dust and water that answer every blow.

var place := StgRoom.open(GameData.PLACE)
var map: ActMap
var hero: GameHero
var camera: ActCamera
var foes: Array[GameFoe] = []
var coins: GameCoins
var goal: Vector2
var front := Node2D.new()              # before the walls
var clock: int = 0
var things: Array[GameThing] = []
var blaze: float = 0.0                 # 1: the flame leaps up, he has come
var teaches: bool = false             # shows the buttons of HINTS: while somebody plays
var _learned: Dictionary = {}          # letters of HINTS that he has done
var _shown: String = ""                # the one over his head


func _init() -> void:
	map = ActMap.make(GameData.ROOM, GameData.TILE)
	map.colours.merge({"wood": place.colour(8), "spike": place.colour(7)}, true)
	map.painter = _tile
	goal = map.spawn("G")
	hero = _who()
	camera = ActCamera.new()
	front.draw.connect(_draw_front.bind(front))
	add_child(place)
	add_child(map)
	add_child(front)
	for thing: Dictionary in GameData.THINGS:
		things.append(GameThing.at(thing, GameData.TILE))
		add_child(things[-1])
	for at: Vector2 in map.spawns.get("f", []):
		foes.append(GameFoe.make_at(at))
	for who: String in GameCast.of("foes"):                  # those who were added: game/cast.gd
		var tile: Array = GameCast.of("foes")[who].at
		foes.append(GameFoe.make_at(Vector2(float(tile[0]) + 0.5, float(tile[1]) + 1.0) * GameData.TILE, who))
	coins = GameCoins.new(map.spawns.get("o", []), hero)
	add_child(coins)
	var juice := ActJuice.new()
	juice.numbers = false              # the counter in the corner says enough
	for n: Node in foes + [hero, ActShots.new(), juice, camera]:
		add_child(n)


func _ready() -> void:
	ActStep.reset()
	for f in foes:
		f.place(f.position)
	hero.place(map.spawn("P"))
	camera.follow(hero)
	for who: Node2D in foes + [hero] + things + map.get_children().filter(func(n: Node) -> bool: return not n is StaticBody2D):      # of the map what is seen
		place.light_on(who)
	FxFeel.of(hero).lit.connect(place.answer)              # a great blow: light runs over the stones
	hero.moved.connect(_felt)


## Another kind of game may bring a hero with rules of his own.
func _who() -> GameHero:
	return GameHero.new()


## Whoever touches the flame is there, also in the middle of a jump.
func reached() -> bool:
	return hero.st != "dead" and Rect2i(hero.box()).intersects(Rect2i(Vector2i(goal) - Vector2i(14, 52), Vector2i(28, 52)))


## What a kind of game counts beside coins and foes, for the corner of the picture and for the end. "" for nothing.
func tells() -> String:
	return ""


## A kind of game with a picture of health of its own draws it here and answers true: then the usual one stays away.
func shows_health(_hud: GameHud) -> bool:
	return false


## The great word at the end.
func says_end(won: bool) -> String:
	return GameData.WORDS.won if won else GameData.WORDS.lost


func foes_left() -> int:
	return foes.filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.st != "dead").size()


func _physics_process(_delta: float) -> void:
	clock += 1
	if hero.there and hero._there_for == 27:               # his blade is up: all light at once
		blaze = 1.0
		ActJuice.burst(goal - Vector2(0, 40), 70, GameData.COLOURS.goal)
		ActJuice.shake(0.2)
		place.answer(goal, 1.0)
	if hero.there and hero._there_for in [38, 50, 62]:       # and it runs on along the wall
		for side: float in [-1.0, 1.0]:
			place.answer(goal + Vector2(side * (hero._there_for - 26) * 9.0, 0.0), 0.8)
	blaze = maxf(blaze - 0.004, 0.8 if blaze > 0.0 else 0.0)
	front.queue_redraw()
	_teach()


## Every other blow and every landing: lamps and cloth swing, dust flies, a ring on the wet ground.
func _felt(what: String, how: Dictionary) -> void:
	if what == "hit" or (what == "land" and how.weight >= 2):
		place.answer(how.get("at", hero.position), 0.45 if what == "hit" else 0.3)


## The buttons of GameData.HINTS over his head, those of the nearest letter that he has not done yet.
func _teach() -> void:
	var now := [hero.st, hero.state().clip, hero.attack.name if hero.attack != null else ""]
	var nearest := GameData.TILE * 7.0
	var next := ""
	for letter: String in GameData.HINTS:
		_learned[letter] = _learned.get(letter, false) or GameData.HINTS[letter].until in now
		var far := hero.position.distance_to(map.spawn(letter)) if not GameData.HINTS[letter].has("when") else 0.0 if _warned() else INF
		if teaches and not _learned[letter] and far < nearest:
			nearest = far
			next = letter
	if next != _shown:
		_shown = next
		if next != "":
			ActHint.over(hero, GameData.HINTS[next].press, func() -> bool: return _shown != next, GameData.HINTS[next].get("wait", 0))


## A foe beside him winds up: the moment for guard.
func _warned() -> bool:
	return foes.any(func(f: Variant) -> bool: return is_instance_valid(f) and f.st == "warn" and f.position.distance_to(hero.position) < hero.size.y * 2.0)


## A wall is one dark shape with a light edge where one can stand; ActMap draws all other signs itself.
func _tile(canvas: Node2D, m: ActMap, cell: Vector2i, kind: int, at: Vector2) -> bool:
	if kind != ActMap.SOLID:
		return false
	var t := float(m.tile)
	var free := func(dx: int, dy: int) -> bool: return cell.y + dy in range(m.rows) and cell.x + dx in range(m.cols) and m.kind(cell.x + dx, cell.y + dy) != ActMap.SOLID
	canvas.draw_rect(Rect2(at, Vector2(t, t)), place.colour(1).lerp(place.colour(2), 0.0 if (cell.x / 2 + cell.y) % 2 == 0 else 0.35))
	for side: int in [-1, 1]:
		if free.call(side, 0):
			canvas.draw_rect(Rect2(at + Vector2(0.0 if side < 0 else t - 3.0, 0), Vector2(3, t)), place.colour(3))
	if free.call(0, 1):
		canvas.draw_rect(Rect2(at + Vector2(0, t - 3), Vector2(t, 3)), place.colour(0))
	if free.call(0, -1):
		canvas.draw_rect(Rect2(at, Vector2(t, 9)), place.colour(2))
		canvas.draw_rect(Rect2(at, Vector2(t, 3)), place.colour(5))
		canvas.draw_rect(Rect2(at, Vector2(t, 1)), place.colour(7))
	return true


## A round light of whole px, flat, without a soft edge.
func _disc(c: CanvasItem, middle: Vector2, r: float, colour: Color) -> void:
	for y in range(-int(r), int(r), 4):
		var half := floorf(sqrt(maxf(r * r - (y + 2.0) * (y + 2.0), 0.0)) / 4.0) * 4.0
		c.draw_rect(Rect2((middle + Vector2(-half, y)).round(), Vector2(half * 2.0, 4)), colour)


## The flame of the goal in its bowl, slow sparks in its light.
func _draw_front(c: Node2D) -> void:
	var col := GameData.COLOURS
	if blaze > 0.81:                                       # a wave of warm light runs out over everything
		var far := (1.0 - blaze) * 1800.0 + 20.0
		for part: Array in [[1.0, 0.07], [0.86, 0.07], [0.7, 0.06]]:                 # three hard steps, no soft edge
			_disc(c, goal - Vector2(0, 40), far * part[0], Color(col.goal, part[1] * smoothstep(0.8, 0.92, blaze)))
	for r: float in [60.0 * (1.0 + blaze), 32.0 * (1.0 + blaze)]:
		_disc(c, goal - Vector2(0, 26), r + sin(clock * 0.05) * 3.0, Color(col.light, 0.10))
	c.draw_rect(Rect2(goal + Vector2(-14, -8), Vector2(28, 8)), place.colour(2))
	c.draw_rect(Rect2(goal + Vector2(-14, -8), Vector2(28, 2)), place.colour(6))
	var high := roundf(sin(clock * 0.06) * 3.0)
	for part: Array in [[13.0, Color(col.goal, 0.35)], [9.0, col.goal], [4.0, Color.WHITE]]:
		var r: float = part[0] * (1.0 + blaze * 0.5)
		for y in range(-int(r * 2.0), int(r), 2):                # a drop: narrow at the top, and it flickers
			var half := roundf(r * sqrt(maxf(1.0 - pow(y / r, 2.0), 0.0)) if y > 0 else r * (1.0 + y / (r * 2.0)))
			c.draw_rect(Rect2(roundf(goal.x + sin(clock * 0.25 + y * 0.3) * (-y / 14.0 if y < 0 else 0.0)) - half, roundf(goal.y - 26.0 - blaze * 7.0 + high + y * (1.0 + (blaze * 0.7 if y < 0 else 0.0))), half * 2.0, 2 + ceilf(blaze * 1.4)), part[1])
	for i in 12:
		var life := fmod(clock * 0.004 + i * 0.37, 1.0)
		c.draw_rect(Rect2((goal + Vector2(sin(i * 5.1 + life * 3.0) * 48.0, -10.0 - life * 130.0)).round(), Vector2(2, 2)), Color(col.goal, 1.0 - life))

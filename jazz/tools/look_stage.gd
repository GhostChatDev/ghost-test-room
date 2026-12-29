extends GameMain
## The stage of the motion viewer (kit/look/film.gd) and of the tests of the blows: the real game, a pair of hands that plays every move by its name,
## and in front of the hero a foe who only stands there. So a film shows the contact too: the world that stops, sparks, shake and the white foe.
## For a blow in the air the foe hangs there until it is hit. No foe for moves without a blow (AWAY).

const AWAY: Array[String] = ["idle", "start", "run", "turn", "skid", "jump", "hop", "run_jump", "dash", "crouch"]

var straw: GameFoe
var hands: ActHands
var _move: String = ""


## The film tools say what they will film, before the stage is shown.
func look_for(move: String) -> void:
	_move = move


func _ready() -> void:
	super()
	start()
	room.teaches = false                              # no buttons over his head
	ActJuice.calm = false
	var hero := room.hero
	hands = ActHands.new(hero)
	room.add_child(hands)
	hero.place(hero.position + Vector2(GameData.TILE * 3, 0))      # room behind him for the wind-up
	if _move in AWAY:
		return
	var up: bool = _move == "air" or (_move in hero.feel.air_chain and not _move in hero.feel.chain)
	straw = GameFoe.make_at(hero.position)
	room.add_child(straw)
	room.move_child(straw, hero.get_index())           # behind the hero, as in the game
	room.place.light_on(straw)
	var high := minf(hero.size.y * 2.1, hero.feel.jump_height * 1.1)      # as high as a foe flies whom a lift has thrown, but never out of reach of his jump
	straw.place(hero.position + Vector2(roundi(hero.size.y * 0.95), -roundi(high) if up else 0))
	straw.data.merge({"speed": 0.0, "poise": 0, "guard": false, "touch": false, "sight": 0}, true)
	straw.hp = 9999
	straw.rest_left = 9999
	if up:
		var pull: float = straw.data.pull
		straw.data.pull = 0.0
		straw.was_hit.connect(func(_damage: int, _result: String) -> void: straw.data.pull = pull)

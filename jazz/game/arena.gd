extends GameRoom
## The room of the boss: nobody else is in it, the musician waits at BOSS, and whoever beats it has won.

const BOSS: int = 24                   # the tile of ROOM where it stands, on the lowest floor
const WAKES: float = 210.0             # px from it at which it begins to play
const TUNE: String = "res://game/tune.res"

var boss := GameBoss.new()
var delay := GameDelay.new()


func _init() -> void:
	super()
	for f in foes:
		f.free()
	foes.clear()
	boss.position = Vector2(BOSS + 0.5, GameData.ROOM.size() - 2) * GameData.TILE
	add_child(boss)
	delay.room = self
	add_child(delay)


func _ready() -> void:
	super()
	boss.place(boss.position)
	boss.turned.connect(func() -> void:
		ActJuice.burst(boss.position + Vector2(boss.facing * 40, -90), 20, GameData.COLOURS.goal)
		place.answer(boss.position, 1.0))
	boss.tell_heard()


func _physics_process(delta: float) -> void:
	super(delta)
	if teaches and not delay.tapping and boss.st == "sleep" and hero.st != "dead" and absf(hero.position.x - boss.position.x) < WAKES:
		SndBand.start(TUNE)              # from its first beat: the musician counts with it
		boss.lag = delay.lag
		boss.wake()


## Down, and a moment to see it fall.
func reached() -> bool:
	return hero.st != "dead" and boss.st == "dead" and boss.t > 60


func foes_left() -> int:
	return 0 if boss.st == "dead" else 1


func tells() -> String:
	return delay.says() if boss.st == "sleep" else "THE MUSICIAN %d" % ceili(boss.hp * 100.0 / GameBoss.HP)


func says_end(won: bool) -> String:
	return "THE LAST NOTE" if won else "OFF THE BEAT"

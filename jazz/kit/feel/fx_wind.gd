class_name FxWind
extends RefCounted
## The air of the room as one number: how many px a step it moves, to the right plus. Hair, cloth and dust of this kit follow it; let grass,
## banners, rain and flames of the room ask for the same number, and the whole picture breathes together.
##   FxWind.base = 0.6                          a breeze to the right, for a room
##   var push := FxWind.at(global_position.x)   for whoever wants to follow; every place has its own moment, so it runs through the room as a wave
##   FxWind.blow(x, 3.0)                        a gust from one place: a landing, a heavy blow, a door
## Nothing has to be called every step: it reads the clock of the engine.

const WAVE: float = 90.0               # px a gust reaches to each side
const FADE: float = 26.0               # steps until it is over
const MOST: int = 8

static var base: float = 0.0           # px a step
static var restless: float = 0.45      # how much the breeze comes and goes, in parts of itself
static var breath: float = 0.10        # px a step of movement that is always there, also without wind
static var _blows: Array[Vector3] = [] # x, speed, the step it began


static func at(x: float) -> float:
	var t := Engine.get_physics_frames()
	var wave := 0.6 * sin(t * 0.023 - x * 0.012) + 0.4 * sin(t * 0.061 - x * 0.021)
	var out := base * (1.0 + restless * wave) + breath * sin(t * 0.05 - x * 0.03)
	for b in _blows:
		var age := t - b.z
		if age < FADE and absf(x - b.x) < WAVE:
			out += b.y * (1.0 - age / FADE) * (1.0 - absf(x - b.x) / WAVE) * (signf(x - b.x) if b.y > 0.0 and absf(x - b.x) > 1.0 else 1.0)
	return out


## Air pushed away to both sides of a place; `speed` px a step in its middle. Below 0: it is drawn in.
static func blow(x: float, speed: float) -> void:
	if _blows.size() >= MOST:
		_blows.pop_front()
	_blows.append(Vector3(x, speed, Engine.get_physics_frames()))


static func still() -> void:
	base = 0.0
	_blows = []

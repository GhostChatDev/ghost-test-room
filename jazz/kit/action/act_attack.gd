class_name ActAttack
extends Resource
## One attack as data. Steps: startup (nothing hits yet), active (the box hits), recovery (open to an answer).
##   ActAttack.from({"name": "slash_1", "clip": "sword_1", "startup": 3, "active": 4, "recovery": 9, "box": Rect2i(4, -24, 28, 20), "weight": "mid", "damage": 2,
##       "cancel": {"next": 8}, "cancel_hit": {"dash": 5, "jump": 5}})
## Weight: "light", "mid", "heavy", "finisher". It decides how long the world stops, shake, knock, spark and sound (ActWeight). Damage only takes health.
## Cancel table: action -> step of this attack from which that action may break in. `cancel_hit` counts only after a hit.
## Actions: "next" (the next one of the chain), "up", "jump", "dash" (also roll and back dash), "shoot", "parry", or the name of an attack.

@export var name: String = ""
@export var clip: String = "sword_1"
@export var startup: int = 4
@export var active: int = 3
@export var recovery: int = 10
@export var box: Rect2i = Rect2i(4, -24, 24, 20)   # seen from the feet, facing right
@export var boxes: Array = []                      # Rect2i for a swing in parts: spread over the active steps
@export var weight: int = 0                        # 1 light, 2 mid, 3 heavy, 4 finisher; 0: nobody said it, felt as mid and told by problems()
@export var damage: int = 1
@export var hits: int = 1                          # how often it hits the same target while active
@export var knock: float = -1.0                    # px per step away, -1: by the weight
@export var launch: float = 0.0                    # px per step up; above 0 lifts the target off its feet, below 0 throws down whom it meets in the air
@export var follow: float = 0.0                    # px he goes up behind whom he launched while jump is held (from cancel_hit "jump" on); 0: a jump as always
@export var stun: int = -1                         # steps the target is helpless, -1: by the weight
@export var freeze: int = -1                       # steps everyone stops, -1: by the weight
@export var shake: float = 0.0                     # more shake than the weight gives, 0..1
@export var lunge: float = 0.0                     # px per step forward until the active steps end; for a slam: over the foe before him while he winds up
@export var lunge_in: int = 0                      # all of the lunge lies in the last so many steps before the contact: the foot comes down with the blow, then he stands
@export var hop: float = 0.0                       # px per step up at the first active step, in the air
@export var hang: bool = false                     # falls slowly during it, in the air
@export var hold: int = 0                          # blows of an air chain: after so many steps both are side by side again, at the height of the higher one (and as near as ActFeel.apart says)
@export var still: bool = false                    # stands still in the air until the active steps end: for a blow that everybody waits for
@export var stage: Vector2 = Vector2.ZERO          # px (far, up): while he winds up, he and the foe before him come to stand so far from each other, level, and at least so high over the floor
@export var bounce: float = 0.0                    # px per step up after a hit from above
@export var slam: float = 0.0                      # px per step straight down until the floor
@export var land_box: Rect2i = Rect2i()            # hits when a slam lands
@export var breaks: bool = true                    # breaks weak walls
@export var cuts_shots: bool = false               # wipes out shots it touches
@export var pierces_guard: bool = false
@export var cancel: Dictionary = {}
@export var cancel_hit: Dictionary = {}


static func from(data: Dictionary) -> ActAttack:
	var a := ActAttack.new()
	for key: String in data:
		if key == "weight" or key == "strength":       # the old word
			a.weight = ActWeight.of(data[key])
		elif key in a:
			a.set(key, data[key])
		else:
			push_error("ActAttack %s: nobody knows '%s'" % [data.get("name", "?"), key])
	return a


## A copy for a body k times as tall: every px of it grows, every step stays.
func scaled(k: float) -> ActAttack:
	var a := duplicate(true) as ActAttack
	a.box = grown(box, k)
	a.boxes = boxes.map(func(b: Rect2i) -> Rect2i: return grown(b, k))
	a.land_box = grown(land_box, k)
	a.knock = (knock if knock >= 0.0 else ActWeight.KNOCK[weight if weight > 0 else ActWeight.MID]) * k
	for px: String in ["launch", "follow", "lunge", "hop", "bounce", "slam"]:
		a.set(px, float(get(px)) * k)
	a.stage = stage * k
	return a


static func grown(b: Rect2i, k: float) -> Rect2i:
	var from := Vector2i((Vector2(b.position) * k).round())
	return Rect2i(from, Vector2i((Vector2(b.end) * k).round()) - from)


## Makes the named numbers of some data k times as big: whole ones stay whole.
static func grow(data: Dictionary, keys: Array, k: float) -> void:
	for key: String in keys:
		if data.has(key):
			var v: Variant = data[key]
			data[key] = grown(v, k) if v is Rect2i else (Vector2i((Vector2(v) * k).round()) if v is Vector2i else (roundi(v * k) if v is int else v * k))


func length() -> int:
	return startup + active + recovery


## Step counts from 0.
func is_active(step: int) -> bool:
	return step >= startup and step < startup + active


func allows(action: String, step: int, connected: bool) -> bool:
	if step >= length():
		return true
	return (cancel.has(action) and step >= int(cancel[action])) or (connected and cancel_hit.has(action) and step >= int(cancel_hit[action]))


## May anything at all break in at this step?
func opens(step: int, connected: bool) -> bool:
	return (cancel.keys() + cancel_hit.keys() + ["next"]).any(func(action: String) -> bool: return allows(action, step, connected))


## The hit box in the world at this step; no size while nothing hits.
func box_at(step: int, feet: Vector2, facing: int) -> Rect2i:
	if not is_active(step):
		return Rect2i()
	return turned(boxes[(step - startup) * boxes.size() / active] if not boxes.is_empty() else box, feet, facing)


static func turned(b: Rect2i, feet: Vector2, facing: int) -> Rect2i:
	return Rect2i(int(feet.x) + (b.position.x if facing > 0 else -b.end.x), int(feet.y) + b.position.y, b.size.x, b.size.y)


## Startup, active or recovery with t 0..1 in it, for the picture. The first active step has t 0: that is the contact, the pose
## everyone sees while the hit stops the time. The startup never reaches 1, or the blow is seen before it lands.
func phase_at(step: int) -> Dictionary:
	if step < startup:
		return {"phase": "startup", "t": (step + 0.5) / startup}
	if step < startup + active:
		return {"phase": "active", "t": float(step - startup) / maxi(active - 1, 1)}
	return {"phase": "recovery", "t": clampf(float(step - startup - active + 1) / maxi(recovery, 1), 0.0, 1.0)}


## Its weight as it is felt, 1 to 4: mid when nobody said it.
func felt() -> int:
	return weight if weight > 0 else ActWeight.MID


## What the target gets. `from` is the attacker.
func hit(attacker: Node, facing: int) -> Dictionary:
	var w := felt()
	return {"name": name, "damage": damage, "knock": (knock if knock >= 0.0 else ActWeight.KNOCK[w]) * facing, "launch": launch, "stun": stun if stun >= 0 else ActWeight.STUN[w],
		"freeze": freeze if freeze >= 0 else ActWeight.freeze(w), "shake": shake, "weight": w, "from": attacker, "dir": facing, "kind": "blow", "hold": hold, "pierces_guard": pierces_guard}


func problems() -> Array[String]:
	var out: Array[String] = []
	if startup < 1 or active < 1 or recovery < 0:
		out.append("%s: needs at least 1 step of startup and of active" % name)
	if not box.has_area() and boxes.is_empty() and not land_box.has_area():
		out.append("%s: has no hit box" % name)
	if follow > 0.0 and not cancel_hit.has("jump"):
		out.append("%s: follow needs a step in cancel_hit \"jump\"" % name)
	if weight == 0:
		out.append("%s: names no weight (light, mid, heavy, finisher)" % name)
	for table: Dictionary in [cancel, cancel_hit]:
		for action: String in table:
			if int(table[action]) < 0 or int(table[action]) > length():
				out.append("%s: cancel into %s at step %s is outside of its %d steps" % [name, action, table[action], length()])
	return out

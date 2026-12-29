class_name FxTrail
extends Node2D
## The light that a blade leaves: it lies where the blade really went, ends at the blade that is shown, is thin and open at its tail and goes out
## from there in steps. While a hit holds the time it grows thinner, so that the foe is seen; when the blow is over it goes on with the blade as
## long as that swings through, and only its thin outer line dies out where it was. Weight decides how thick it is and how long it stays.
##   trail.begin(weight)      in the first step that hits; then in every step:  trail.step(base, tip, still_hitting), or, frozen, trail.wait()
## FxFeel does that for a hero; call it yourself for the blade of a boss or for a claw.

const WIDE: Array[float] = [0.0, 0.34, 0.5, 0.68, 0.85]      # of the blade, by weight
const LIFE: Array[int] = [0, 4, 5, 6, 8]                     # steps until it is gone, after the blow
const HOLDS: Array[float] = [1.0, 1.0, 1.0, 1.0, 0.8, 0.62, 0.48]      # of its width, by step of a freeze
const LINE: float = 3.0                # px of what is left when the blow is over; then thinner
const LESS: float = 0.35               # of its width, while it goes on with the blade after the blow
const FOLLOWS: int = 4                 # steps after a blow in which it still goes with the blade
const SWINGS: float = 0.2              # of a turn, if the blade swings on this far in a step, the same way round
const FRESH: Array[int] = [0, 2, 2, 3, 4]                    # steps before its tail begins to go, while the blade goes on
const MOST: float = 3.6                # of a turn, 206 degrees: more would be a ring around the hero
const FLAT: float = 0.5                # a blow that turned less than this and goes where the blade points is a stab: a lens on its line
const FAR: float = 2.3                 # of a turn from one picture to the next: either way round is possible
const NEXT: float = 3.0                # px between two places of the way
## Each layer: its colour in the ramp, how far it reaches in, where it begins between tail (0) and blade (1).
const SKINS: Array[Vector3] = [Vector3(1, 1.0, 0.0), Vector3(2, 0.70, 0.07), Vector3(3, 0.42, 0.16), Vector3(4, 0.20, 0.30)]

var colours: PackedColorArray = FxStyle.ramp(["0f3a52", "23808a", "6fd3be", "c8fbe2", "ffffff"])
var over: String = ""                  # "over" or "under": which way round if two pictures lie so far apart that nobody can know it; "": the shorter way
var hands: PackedVector2Array = []     # the way so far, from the oldest place to the blade
var tips: PackedVector2Array = []
var ground: float = INF                # the light does not go through the floor
var lit: bool = false
var gone: int = 0                      # steps since the blow is over
var weight: int = 1
var _held: int = 0                     # steps of the freeze
var _round: float = 0.0                # the last turn of the blade
var _on: bool = false                  # the blow is over, but the blade swings on, and the light with it
var _hand: Vector2                     # of the last step
var _tip: Vector2
var _known: bool = false
var _new: PackedInt32Array = []        # how many places each step has brought, the last ones
var _ink := FxInk.new()


func begin(how_heavy: int) -> void:
	weight = clampi(how_heavy, 1, 4)
	hands = [_hand] if _known else []
	tips = [_tip] if _known else []
	_new = []
	gone = 0
	_held = 0
	lit = true


func step(hand: Vector2, tip: Vector2, live: bool) -> void:
	if lit and live and not tips.is_empty():
		_go_on(hand, tip)
	elif not tips.is_empty():
		lit = false
		gone += 1
		var turn := (_tip - _hand).angle_to(tip - hand)
		_on = _known and gone <= FOLLOWS and absf(turn) > SWINGS and absf(turn) < FAR and signf(turn) == signf(_round)
		if _on:
			_go_on(hand, tip)
		if gone > LIFE[weight]:
			clear()
	_hand = hand
	_tip = tip
	_known = true
	queue_redraw()


## In a step in which a hit holds the time.
func wait() -> void:
	_held += 1
	queue_redraw()


func clear() -> void:
	hands = []
	tips = []
	lit = false
	queue_redraw()


## So many places on the way of the tip, from the oldest to the blade.
func places(many: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in many if not tips.is_empty() else 0:
		out.append(tips[(tips.size() - 1) * i / (many - 1)])
	return out


## Where the hand was in the last step.
func hand_was() -> Vector2:
	return _hand


## No blade in this step: what comes next is not a way from here.
func forget() -> void:
	_known = false


## From the last place to this one around the hand, in short pieces.
func _go_on(hand: Vector2, tip: Vector2) -> void:
	var a := _tip - _hand
	var b := tip - hand
	var turn := a.angle_to(b)
	if over != "" and absf(turn) > FAR:
		var high := (a.rotated(turn * 0.5)).y < 0.0
		if high != (over == "over"):
			turn -= signf(turn) * TAU
	_round = turn
	if _new.size() >= (FRESH[weight] if lit else 1):       # its tail goes, half of the oldest step at a time
		var go := ceili(_new[0] * 0.5) if _new[0] > 5 else _new[0]
		hands = hands.slice(go)
		tips = tips.slice(go)
		_new[0] -= go
		if _new[0] == 0:
			_new.remove_at(0)
	var n := maxi(ceili(maxf(absf(turn) * b.length(), _tip.distance_to(tip)) / NEXT), 1)
	_new.append(n)
	for i in range(1, n + 1):
		var k := float(i) / n
		var at := _hand.lerp(hand, k)
		hands.append(at)
		var end := at + a.rotated(turn * k).normalized() * lerpf(a.length(), b.length(), k)
		tips.append(Vector2(end.x, minf(end.y, ground)))
	var all := 0.0
	for i in range(tips.size() - 1, 0, -1):
		all += absf((tips[i] - hands[i]).angle_to(tips[i - 1] - hands[i - 1]))
		if all > MOST:
			hands = hands.slice(i)
			tips = tips.slice(i)
			_new[0] = maxi(_new[0] - i, 0)
			break


## The part that is still seen, 1 all of it. It goes out in four pictures.
func left() -> float:
	return 1.0 if lit or tips.is_empty() else 1.0 - ceilf(4.0 * gone / (LIFE[weight] + 1)) * 0.2


## The two edges of the light: [outer, inner], from tail to blade. For the picture, and for tests.
func shape(reach: float = 1.0, begins: float = 0.0) -> Array[PackedVector2Array]:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	if tips.size() < 3:
		return [outer, inner]
	var turned := 0.0
	var way := PackedFloat32Array([0.0])
	for i in range(1, tips.size()):
		turned += absf((tips[i] - hands[i]).angle_to(tips[i - 1] - hands[i - 1]))
		way.append(way[-1] + tips[i].distance_to(tips[i - 1]))
	var part := left()
	var chord := (tips[-1] - tips[0]).normalized()
	var stab := turned < FLAT and absf(chord.cross((tips[-1] - hands[-1]).normalized())) < 0.5
	var held := HOLDS[mini(_held, HOLDS.size() - 1)]
	var line := maxf(LINE + 0.5 * weight - gone, 1.0)
	var from := lerpf(begins, 1.0, 1.0 - part * part)
	for i in tips.size():
		var k := (way[i] / maxf(way[-1], 0.01) - from) / (1.0 - from) if from < 1.0 else 0.0
		if k < 0.0:
			continue
		var steel := tips[i] - hands[i]
		var wide := (WIDE[weight] * steel.length() * (held if lit else LESS) if lit or _on else line) * reach
		if stab:
			var across := chord.orthogonal() * wide * (0.22 if lit else 0.5) * sin(PI * pow(k, 1.6))
			outer.append(tips[i] + across)
			inner.append(tips[i] - across)
		else:
			outer.append(tips[i])
			inner.append(tips[i] - steel.normalized() * maxf(wide * _swell(k, 0.45 if lit else 1.0), 1.0 if reach == 1.0 else 0.0))     # no hole in its thin tail
	return [outer, inner]


## Thin where it began, widest shortly before the blade; `closed` 1: when the blade has gone on, it is pointed at that end too.
static func _swell(k: float, closed: float) -> float:
	return pow(k / 0.78, 1.5) if k < 0.78 else 1.0 - pow((k - 0.78) / 0.22, 2.0) * closed


func _draw() -> void:
	if tips.size() < 3:
		return
	for i in ceili(left() * SKINS.size()):               # the brightest goes first
		var edges := shape(SKINS[i].y, SKINS[i].z)
		_ink.band(edges[0], edges[1], colours[int(SKINS[i].x)])
	_ink.flush(self)

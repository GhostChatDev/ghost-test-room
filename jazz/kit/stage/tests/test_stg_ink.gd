extends TestKit
## The painter: hard pixels, tones by the side of the light, holes, groups that are moved and mirrored, and plain words when a place is written wrongly.

const RAMPS: Dictionary = {"night": ["#000000", "#222222", "#444444", "#888888"], "moon": ["#ff0000", "#ffff00"]}


func run() -> void:
	var ink := StgInk.new(40, 30)
	var b := StgStrokes.new(ink, RAMPS.keys())
	b.paint([{"rect": [0, 0, 40, 30], "tone": 1}, {"shape": [[10, 5], [20, 5], [20, 15], [10, 15]], "tone": 2}])
	check(_count(ink, 2) == 100 and _at(ink, 10, 5) == 2 and _at(ink, 20, 5) == 1, "a shape of 10 x 10 px is 100 whole pixels, in its place")
	b.paint([{"shape": [[30.4, 20], [33.6, 20], [33.6, 21], [30.4, 21]], "tone": 3}])
	check(_count(ink, 3) == 4, "a pixel that is covered by half or more is set, whole: %d of 4" % _count(ink, 3))
	b.paint([{"rect": [0, 0, 4, 4], "tone": ["moon 1", 2], "away": 3}])
	check(ink.left[0] == 17 and ink.right[0] == 2 and ink.away[0] == 3, "a tone has a side for each place of the light, one far from it, and may name a ramp")
	b.paint([{"cut": [0, 0, 2, 2]}])
	check(_at(ink, 1, 1) == StgInk.EMPTY and _at(ink, 2, 2) == 17, "a cut makes a hole")
	b.paint([{"rect": [0, 0, 40, 30], "tone": 0, "on": [1]}])
	check(_count(ink, 1) == 0 and _at(ink, 15, 10) == 2 and _at(ink, 0, 0) == StgInk.EMPTY, "'on' paints only where such a tone is")
	_arch()
	_groups()
	_seeds()
	_wrong()


func _arch() -> void:
	var ink := StgInk.new(100, 100)
	StgStrokes.new(ink, ["night"]).paint([{"rect": [0, 0, 100, 100], "tone": 1}, {"arch": [50, 20, 50, 90], "ribs": [[0, 2, 3, 2]], "hole": true}])
	check(_at(ink, 50, 60) == StgInk.EMPTY and _at(ink, 50, 95) == 1 and _at(ink, 50, 10) == 1, "an arch is open inside, and wall is over it and under it")
	check(ink.right[70 * 100 + 29] == 3 and ink.left[70 * 100 + 29] == 2 and ink.right[70 * 100 + 70] == 2 and ink.left[70 * 100 + 70] == 3, "the edge that looks at the light is the bright one, on both sides")
	var even := true
	for y in 100:
		for x in 50:
			even = even and (ink.left[y * 100 + x] == ink.right[y * 100 + 99 - x])
	check(even, "it is the same on both sides, to the pixel")


func _groups() -> void:
	var one := StgInk.new(60, 20)
	StgStrokes.new(one, ["night"]).paint([{"do": [{"pillar": [2, 0, 20], "tones": [1, 2, 3]}, {"rect": [6, 2, 3, 3], "tone": 2}], "at": [0, 0], "times": 3, "by": [20, 0], "skip": [1]}])
	check(_at(one, 2, 5) == 1 and _at(one, 22, 5) == StgInk.EMPTY and _at(one, 42, 5) == 1 and _at(one, 47, 3) == 2, "a group is repeated, and leaves out what it is told to")
	check(one.right[5 * 60 + 2] == 3, "a pillar is bright on the side of the light")
	var two := StgInk.new(60, 20)
	StgStrokes.new(two, ["night"]).paint([{"do": [{"pillar": [2, 0, 20], "tones": [1, 2, 3]}, {"shape": [[6, 2], [9, 2], [9, 5], [6, 5]], "tone": 2}, {"rect": [12, 1, 4, 2], "tone": [1, 3]}], "at": [30, 0], "flip": true}])
	check(_at(two, 27, 5) == 1 and _at(two, 25, 5) == 3 and _at(two, 21, 3) == 2 and _at(two, 14, 1) == 3, "a mirrored group is mirrored in place and in light")


func _seeds() -> void:
	var made: Array[PackedByteArray] = []
	for seed_: int in [1, 1, 2]:
		var ink := StgInk.new(60, 60)
		StgStrokes.new(ink, ["night"]).paint([{"leaves": [30, 30, 20, 14], "n": 40, "size": [3, 6], "tones": [1, 2, 3], "seed": seed_}, {"grass": [0, 60, 60], "n": 20, "tall": [4, 9], "tones": [1, 2], "seed": seed_}])
		made.append(ink.image().get_data())
	check(made[0] == made[1] and made[0] != made[2], "leaves and grass fall the same way for the same seed, and otherwise for another")


func _wrong() -> void:
	var b := StgStrokes.new(StgInk.new(8, 8), RAMPS.keys())
	b.paint([{"circle": [1, 1, 2], "tone": 1}, {"rect": [0, 0, 1, 1], "tone": "sun 2"}, {"rect": [0, 0, 1, 1], "tone": 77}, {"rect": [0, 0, 1, 1], "colour": 1, "tone": 1}, {}])
	for said: String in ["not with 'circle'", "no ramp 'sun'", "'77' is no tone", "no word 'colour'"]:
		check(b.problems.any(func(p: String) -> bool: return said in p), "told in plain words: %s" % said)


func _at(ink: StgInk, x: int, y: int) -> int:
	return ink.left[y * ink.w + x]


func _count(ink: StgInk, tone: int) -> int:
	return Array(ink.left).count(tone)

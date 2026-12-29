extends RefCounted
## A second place, as an example that is as different as can be: a wood in autumn with a low sun, 900 px of it. Only data, the same kit.
## Value steps make the depth: sky 5, brighter round the sun; far crowns and trunks 4; the middle ones 3 and 2; the near ones 2 and 1. Only the sun is warm, and what has fallen.
## Things that grow are made of three words: "line" with tones across it is a trunk or a branch, "leaves" is a clump, "grass" is grass.
##   see it:  godot --headless -s kit/stage/tools/stage.gd -- place=res://kit/stage/places/wood.gd look=wood.png x=200 big=3

const GROUND: int = 232                # feet stand here


static func place() -> Dictionary:
	return {
		"size": [900, 270], "picture": [480, 270],
		"ramps": {
			"wood": ["#0e0b1c", "#181a30", "#1d303e", "#295047", "#43704b", "#6f9450", "#a9b65a", "#dcd077", "#f7e9a8", "#fffbe2"],
			"fire": ["#3a1226", "#7a2230", "#c0432e", "#ef7d36", "#ffc463", "#fff1ba"]},
		# A sun: a pendulum with a very long rope, so it goes along the sky; its shafts come down between the crowns.
		"light": {"pivot": [440, -1512], "long": 1600.0, "turn": 5.0, "depth": 0.3, "home": 200, "rings": [30, 92, 210, 380],
			"rays": [[-66, 4], [-46, 5], [-12, 3.5], [14, 5], [38, 3], [60, 5]], "ray": [30, 330]},
		"layers": [
			{"name": "sky", "depth": 0.1, "low": 0, "top": 7, "strokes": [{"rect": [0, 0, 660, 270], "tone": 5}]},
			{"name": "sun", "depth": 0.3, "light": [-30, -30, 60, 60], "strokes": [{"ball": [0, 0, 27], "tone": "fire 4"}, {"ball": [0, 0, 22], "tone": "fire 5"}]},
			{"name": "far", "depth": 0.35, "takes": ["ray"], "strokes": _crowns() + _trunks(9, 80, 5, [4, 4, 5], [4, 5], 5, 211)},
			{"name": "mist", "depth": 0.45, "takes": ["ray"], "drift": 0.1, "wide": 720, "strokes": _mist()},
			{"name": "middle", "depth": 0.6, "takes": ["ray"], "strokes": _trunks(6, 140, 11, [4, 3, 3, 2, 3], [3, 3, 4], 9, 216)},
			{"name": "brook", "water": [214, 14], "glitter": "fire", "squeeze": 3.4},
			{"name": "vines", "depth": 1.0, "top": 6, "hang": [{"kind": "vine", "at": [118, 20], "long": 90}, {"kind": "vine", "at": [176, 10], "long": 62}, {"kind": "vine", "at": [470, 14], "long": 104}, {"kind": "lamp", "at": [545, 30], "long": 66}, {"kind": "vine", "at": [610, 10], "long": 70}, {"kind": "vine", "at": [806, 16], "long": 96}]},
			{"name": "near", "depth": 1.0, "takes": ["glow"], "top": 5, "low": 0, "strokes": _near()},
			{"name": "motes", "dust": 160, "to": 226},
			{"name": "heroes", "actors": true},
			{"name": "leaves", "depth": 1.4, "takes": [], "strokes": _front()}]}


## Far crowns, one behind the other: the glow of the sun ends behind them and not in the open sky.
static func _crowns() -> Array:
	var out: Array = []
	for i in 22:
		var x := i * 30 + i * i * 7 % 13
		var y := 146 + i * 5 % 4 * 5
		out.append({"ball": [x, y + 16, 22 + i * 3 % 4 * 3, 20], "tone": 4})
	out.append({"rect": [0, 160, 700, 60], "tone": 4})
	return out


static func _mist() -> Array:
	var out: Array = []
	for i in 5:
		out.append({"shape": [[i * 144 - 20, 222], [i * 144, 208 + i % 2 * 3], [i * 144 + 50, 200 + i % 3 * 3], [i * 144 + 100, 205], [i * 144 + 160, 212], [i * 144 + 170, 222]], "soft": true, "tone": 6})
		out.append({"rect": [i * 144 + 20, 210, 70, 1], "tone": 7})
	return out


## A row of trunks with crowns; `tones` from the left, crowns in `leaves`.
static func _trunks(n: int, by: int, wide: float, tones: Array, leaves: Array, seed_: int, ground: int) -> Array:
	var out: Array = []
	var crown: Array = [leaves[0], leaves[0]] if leaves.size() == 2 else leaves
	for i in n:
		var x: float = i * by + (i * 37 + seed_ * 11) % (by / 2)
		var w := wide * (0.7 + 0.2 * ((i * 5 + seed_) % 4))
		var lean := float((i * 7 + seed_) % 5 - 2) * wide * 0.5
		out.append({"line": [[x + lean * 0.5, 76], [x + w * 3.0, 44], [x + w * 6.0, 26]], "wide": [w * 0.4, w * 0.25, 0.6], "tones": [tones[0], tones[1]]})
		out.append({"line": [[x + lean, -10], [x + lean * 0.4, 90], [x, ground - 14], [x - w * 0.4, ground + 4]], "wide": [w * 0.55, w * 0.7, w, w * 1.7], "tones": tones})
	for i in n:
		var x: float = i * by + (i * 37 + seed_ * 11) % (by / 2)
		out.append({"leaves": [x + wide * 2.0, 6, by * 0.62, 26 + wide], "n": 60, "size": [wide * 0.7 + 2, wide + 5], "thin": 0.5, "tones": crown, "seed": seed_ + i})
	out.append({"shape": [[-10, ground + 30], [-10, ground], [by * n * 0.3, ground - 5], [by * n * 0.6, ground + 1], [by * n, ground - 4], [by * n + 40, ground + 30]], "soft": true, "tone": tones[0]})
	out.append({"grass": [0, by * n, ground + 1], "n": by * n / 5, "tall": [3, 5 + wide], "tones": [tones[0], tones[1]], "seed": seed_})
	return out


## Two old trunks with bark and roots, the bank to walk on, red leaves.
static func _near() -> Array:
	var out: Array = []
	var bark := [2, 1, 2, 3, 2, 1, 2, 4, 3, 5]
	for t: Array in [[60, 26, -8], [540, 30, 14], [868, 24, 6]]:
		var x: float = t[0]
		var w: float = t[1]
		out.append_array([
			{"line": [[x + w * 0.5, 190], [x + w * 1.4, GROUND - 6], [x + w * 2.4, GROUND + 6]], "wide": [w * 0.3, w * 0.2, 1.0], "tones": [3, 2, 1]}, {"line": [[x - w * 0.5, 190], [x - w * 1.3, GROUND - 4], [x - w * 2.2, GROUND + 6]], "wide": [w * 0.3, w * 0.2, 1.0], "tones": [1, 2, 3]},
			{"line": [[x + t[2] * 0.6, 84], [x + w * 1.8, 40], [x + w * 4.0, 16]], "wide": [w * 0.34, w * 0.22, 2.0], "tones": [3, 2, 1]}, {"line": [[x + t[2] * 0.6, 60], [x - w * 1.8, 26], [x - w * 3.4, 12]], "wide": [w * 0.3, w * 0.2, 2.0], "tones": [1, 2, 3]},
			{"line": [[x + t[2], -10], [x + t[2] * 0.6, 70], [x, 170], [x - 4, GROUND + 6]], "wide": [w * 0.62, w * 0.58, w * 0.72, w * 1.35], "tones": bark},
			{"ball": [x + 2, 128, 5, 8], "tone": 1}, {"ball": [x + 3, 129, 3, 6], "tone": 0}])
	for i in 12:
		out.append({"leaves": [i * 80 + 10, -2 + i % 3 * 3, 58, 20 + i * 5 % 13], "n": 70, "size": [5, 9], "thin": 0.5, "tones": [1, 1, 2, 3, "fire 1"] if i % 4 == 1 else [1, 1, 2, 3], "seed": 40 + i})
	out.append_array([
		{"shape": [[-10, 280], [-10, GROUND - 3], [120, GROUND - 5], [260, GROUND - 3], [420, GROUND - 5], [640, GROUND - 3], [800, GROUND - 5], [910, GROUND - 3], [910, 280]], "soft": true, "tone": 2},
		{"grass": [0, 900, GROUND - 1], "n": 260, "tall": [2, 9], "tones": [2, 2, 3, 4], "seed": 5},
		{"shape": [[-10, 280], [-10, GROUND + 6], [90, GROUND + 9], [200, GROUND + 5], [330, GROUND + 10], [480, GROUND + 6], [620, GROUND + 10], [760, GROUND + 6], [910, GROUND + 9], [910, 280]], "soft": true, "tone": 1},
		{"leaves": [450, GROUND + 4, 450, 4], "n": 130, "size": [1.4, 2.6], "thin": 0.6, "lean": 85, "tones": ["fire 1", "fire 2", "fire 2", "fire 3"], "seed": 8},
		{"leaves": [450, GROUND + 22, 450, 14], "n": 60, "size": [1.4, 2.4], "thin": 0.6, "lean": 85, "tones": ["fire 0", "fire 1"], "seed": 9}])
	return out


static func _front() -> Array:
	return [
		{"leaves": [60, 270, 120, 12], "n": 60, "size": [7, 13], "tones": [0, 0, 0, 1], "seed": 21, "lean": 30}, {"leaves": [620, 274, 150, 12], "n": 70, "size": [7, 13], "tones": [0, 0, 0, 1], "seed": 22, "lean": 30},
		{"leaves": [1010, 270, 110, 12], "n": 60, "size": [7, 13], "tones": [0, 0, 0, 1], "seed": 23, "lean": 30}, {"leaves": [330, -6, 130, 14], "n": 60, "size": [7, 13], "tones": [0, 0, 1], "seed": 24}, {"leaves": [820, -6, 160, 14], "n": 70, "size": [7, 13], "tones": [0, 0, 1], "seed": 25}]

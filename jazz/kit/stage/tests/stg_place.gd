extends RefCounted
## A small place for the tests: a far wall, a near wall with a hole, the light, and the places for heroes, water, dust and a lamp.


static func place() -> Dictionary:
	return {
		"size": [600, 120], "picture": [200, 120],
		"ramps": {"cold": ["#000000", "#101030", "#202050", "#303070", "#505090", "#7070b0", "#9090d0", "#b0b0f0", "#e0e0ff"], "warm": ["#401010", "#a05010", "#ffd080"]},
		"light": {"pivot": [100, -200], "long": 230.0, "turn": 20.0, "depth": 1.0, "home": 0, "rings": [30, 50, 80, 200], "cell": [4, 4], "rays": [[-40, 8], [30, 6]], "ray": [20, 160]},
		"layers": [
			{"name": "far", "depth": 0.5, "strokes": [{"rect": [0, 0, 400, 120], "tone": 4}, {"rect": [0, 0, 400, 120], "tone": 5, "on": [3]}]},
			{"name": "wall", "depth": 1.0, "takes": ["glow"], "strokes": [{"rect": [0, 0, 600, 30], "tone": 2}, {"pillar": [150, 0, 120], "tones": [6, 5, 4, 3, 2, 1]}]},
			{"name": "sun", "depth": 1.0, "light": [-12, -12, 24, 24], "strokes": [{"ball": [0, 0, 10], "tone": "warm 2"}]},
			{"name": "lamps", "depth": 1.0, "hang": [{"kind": "lamp", "at": [60, 0], "long": 40}, {"kind": "cloth", "at": [120, 0], "long": 30}]},
			{"name": "dust", "dust": 60},
			{"name": "lake", "water": [100, 10]},
			{"name": "heroes", "actors": true},
			{"name": "near", "depth": 1.5, "takes": [], "strokes": [{"rect": [0, 116, 800, 4], "tone": 0}]}]}

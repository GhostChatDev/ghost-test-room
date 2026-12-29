extends RefCounted
## Terce, the winder: slim, red hood with a long tail that ends in a brass weight, coat tails with a red lining, pale legs. Her sword is the
## minute hand of a great clock, its grip ends in a winding key. About 72 px high. To make a hero of your own copy this file into your game,
## give it other parts, and look at it: godot --headless -s kit/draw/tools/draw.gd -- body=<file> look=sheet.png

const BODY: Dictionary = {
	"bones": {"head_size": 0.9, "reach": 52.0},
	"ramps": {
		"red": ["#3a0d2c", "#86182f", "#cc3329", "#f4662f", "#ffb35e"],
		"coat": ["#120e28", "#211e47", "#333a70", "#4d6c99", "#9ed2c6"],
		"ivory": ["#4b3560", "#8d7196", "#cdb5a9", "#f6e4c0", "#fffbe6"],
		"brass": ["#3a1a2a", "#7e4526", "#c07f2c", "#f2c04f", "#fff3b0"],
		"skin": ["#2b1024", "#5b2830", "#96503a", "#cd8350", "#f4bd80"],
		"boot": ["#160a20", "#301932", "#573142", "#8c5648", "#cf9560"],
		"steel": ["#0c2f48", "#1d7080", "#5cc4b4", "#baf5da", "#ffffff"]},
	"order": ["tail", "weight", "upper_f", "lower_f", "hand_f", "coat_f", "thigh_f", "foot_f", "shin_f", "thigh_n", "foot_n", "shin_n",
		"trunk", "coat_n", "belt", "upper_n", "cape", "head", "weapon", "lower_n", "hand_n"],
	"over": ["upper_n", "cape", "head", "weapon", "lower_n", "hand_n"],
	# Hangs on: a bone and a point of it, how long, in how many pieces; see DrwCloth.
	"cloth": {
		"tail": {"on": "head", "at": [-6.5, -5.0], "long": 48.0, "pieces": 5, "weight": 1.7, "out": [-1.0, 0.45], "stiff": 0.08},
		"coat_n": {"on": "trunk", "at": [-2.6, -2.0], "long": 32.0, "pieces": 3, "lining": 5.0},
		"coat_f": {"on": "trunk", "at": [2.0, -2.0], "long": 28.0, "pieces": 3, "lining": 4.0}},
	"groups": {
		"tail": {"on": "tail", "parts": [{"ramp": "red", "ribbon": [2.8, 2.5, 1.9, 1.5, 1.2], "round": 2.2, "lift": 0.05}]},
		"weight": {"on": "tail", "parts": [{"end": true, "ramp": "brass", "round": 2.4, "shape": [[-1.5, -1.4], [1, -2.6], [4, -2.3], [6.6, 0], [4, 2.3], [1, 2.6], [-1.5, 1.4]]}]},
		"coat": {"on": "coat", "parts": [
			{"ramp": "red", "ribbon": [3.4, 4.8, 4.6, 0.4], "round": 3.0, "lift": -0.05, "under": 1.0},
			{"ramp": "coat", "ribbon": [3.06, 4.32, 4.14, 0.36], "round": 3.2, "lift": 0.02, "folds": [[0.7, -0.35]]}]},
		"coat_f": {"on": "coat", "parts": [
			{"ramp": "red", "ribbon": [3.0, 4.2, 4.0, 0.4], "round": 3.0, "lift": -0.05, "dim": 0.81, "under": 1.0},
			{"ramp": "coat", "ribbon": [2.7, 3.78, 3.6, 0.36], "round": 3.2, "lift": 0.02, "dim": 0.81, "folds": [[0.7, -0.35]]}]},
		"upper": {"on": "upper", "parts": [{"ramp": "coat", "limb": [3.0, 2.4, 0.3], "round": 2.6}]},
		"lower": {"on": "lower", "parts": [{"ramp": "coat", "limb": [2.6, 2.0, 0.3], "round": 2.4}]},
		"hand": {"on": "hand", "parts": [
			{"ramp": "ivory", "shape": [[-5, -3.2], [-2, -2.56], [-2, 2.56], [-5, 3.2]], "round": 2.6, "dim": 0.8},
			{"ramp": "skin", "shape": [[-2.2, -2.1], [2.4, -1.68], [2.4, 1.68], [-2.2, 2.1]], "round": 2.0, "dim": 0.8, "lift": 0.1}]},
		"thigh": {"on": "thigh", "parts": [{"ramp": "ivory", "limb": [4.6, 3.0, 0.7], "round": 3.6}]},
		"foot": {"on": "foot", "parts": [{"ramp": "boot", "round": 2.4, "lift": 0.05,
			"shape": [[-3.4, -2.6], [1.5, -2.8], [4.6, -0.4], [8.2, 1.0], [8.6, 2.8], [-3.0, 2.8], [-3.8, 0.4]]}]},
		"shin": {"on": "shin", "parts": [
			{"ramp": "boot", "round": 2.8, "shape": [[1.5, -3.2], [7, -4.0], [1, 1, -2.4], [1, 1, 2.4], [7, 3.1], [2.5, 3.4]]},
			{"ramp": "brass", "round": 2.6, "lift": -0.1, "shape": [[-0.6, -3.7], [2.6, -4.0], [3.0, 4.0], [-0.2, 3.7]]}]},
		"trunk": {"on": "trunk", "parts": [{"ramp": "coat", "round": 4.6, "folds": [[[[2.6, -15], [3.0, -7], [3.4, 4]], 0.55, -0.6]],
			"shape": [[-5.4, -15.5], [-1, -18], [4.4, -16], [6.2, -11.5], [4.6, -6], [5.2, -1], [6.4, 4.5], [1.5, 5.5], [-4.6, 3.4], [-4.4, -3], [-3.9, -7]]}]},
		"belt": {"on": "trunk", "parts": [{"ramp": "brass", "round": 3.0, "lift": -0.05, "shape": [[-4.8, -5.2], [5.1, -5.4], [5.2, -2.6], [-4.8, -2.2]]}]},
		"cape": {"on": "trunk", "parts": [{"ramp": "red", "round": 3.6, "folds": [[[[-2, -18], [-3.4, -12]], 0.5, -0.4], [[[3.2, -18], [4.0, -12.5]], 0.5, -0.35]],
			"shape": [[-2.5, -20.5], [3.0, -20.5], [7.2, -16.0], [8.4, -11.0], [5.6, -12.6], [4.2, -9.0], [1.6, -12.0], [-1.2, -8.6], [-3.2, -11.8],
				[-6.8, -9.2, -1.0, -0.5], [-6.6, -13.0, -0.4, -0.4], [-9.4, -12.6, -1.5, -1.0], [-6.2, -17.6]]}]},
		"head": {"on": "head", "parts": [
			{"ramp": "skin", "round": 3.2, "lift": 0.06, "steps": [-0.3, 0.05, 0.5, 0.95],
				"shape": [[-2, -6], [4.6, -6], [5.8, -2.4], [6.0, -0.4], [8.2, 2.2], [6.2, 3.0], [6.6, 4.6], [5.4, 7.2], [1.4, 7.6], [-2, 4]]},
			{"ramp": "ivory", "round": 1.8, "lift": 0.1, "shape": [[-0.6, -5], [5.4, -6.2], [8.2, -4.0], [5.6, -3.0], [2.6, -2.4], [1.2, 0.6], [1.4, 4.6], [-0.4, 7.6], [-1.6, 2]]},
			{"ramp": "red", "round": 4.8, "lift": 0.02, "folds": [[[[-7.8, -8.4], [-4.2, -3], [-3.2, 3]], 0.5, -0.45]],
				"shape": [[6.6, -5.6], [3.4, -9.4], [-2.6, -11.2], [-11.0, -12.0], [-8.6, -6.0], [-7.4, 0], [-6.0, 5.0], [-2.0, 8.8], [1.8, 8.6], [0.2, 5.0], [-0.8, 0.6], [0.6, -3.4], [4.6, -5.0]]},
			{"stamp": ["de"], "at": [4.6, 0.2], "colours": {"d": "#2b1024", "e": "#f4fff0"}}]},
		"weapon": {"on": "weapon", "parts": [
			{"ramp": "boot", "round": 1.6, "shape": [[-7, -1.2], [3, -1.2], [3, 1.2], [-7, 1.2]]},
			{"ramp": "brass", "round": 2.0, "shapes": [{"circle": [-9, -3.0, 2.9, 0.85]}, {"circle": [-9, 3.0, 2.9, 0.85]}], "holes": [{"circle": [-9, -3.0, 1.0]}, {"circle": [-9, 3.0, 1.0]}]},
			{"ramp": "steel", "round": 2.4, "lift": 0.25, "holes": [{"circle": [32, 0, 3.0]}],
				"shapes": [[[3, -2.0], [14, -2.6], [28, -1.6], [28, 1.6], [14, 2.6], [3, 2.0]], {"circle": [32, 0, 5.4]}, [[36, -1.8], [40, -3.0], [52, 0], [40, 3.0], [36, 1.8]]]},
			{"ramp": "steel", "round": 2.4, "seam": false, "flat": 0.0, "shape": [[3, 0.7], [28, 0.5], [28, 1.7], [14, 2.7], [3, 2.1]]},
			{"ramp": "brass", "round": 1.8, "shape": [[1.4, -4.6], [3.4, -3.4], [3.4, 3.4], [1.4, 4.6]]}]}}}

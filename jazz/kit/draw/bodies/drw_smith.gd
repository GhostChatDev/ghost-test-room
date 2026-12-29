extends RefCounted
## Oda, the anchor smith: short and broad, arms like barrels, a leather apron that flaps, a thick white braid. Her hammer is a ship's anchor on
## a pole. About 56 px high: as unlike the winder as can be, and yet she plays the same moves.

const BODY: Dictionary = {
	"bones": {"thigh": 13.0, "shin": 12.0, "ankle": 3.5, "upper": 10.0, "lower": 10.5, "neck": [2.0, -19.0], "shoulder_n": [-3.5, -16.0], "shoulder_f": [5.5, -16.0],
		"hip_n": [-3.5, 0.0], "hip_f": [3.5, -0.4], "head": 4.6, "head_size": 1.0, "grip": -9.0, "heel": -4.6, "ball": 5.4, "reach": 37.0},
	"ramps": {
		"shirt": ["#0d2230", "#17414c", "#2a6a66", "#5a9a7c", "#b8d49a"],
		"leather": ["#241018", "#46202a", "#6e3634", "#a0603f", "#d6a262"],
		"skin": ["#34122a", "#6b2b38", "#a9553f", "#dd8c58", "#fbcf90"],
		"white": ["#3e3a62", "#7f84a4", "#bcc3c8", "#eeeedd", "#ffffff"],
		"iron": ["#12122a", "#2b3150", "#525f7e", "#8fa3b0", "#e2f1e6"],
		"wood": ["#2a1424", "#553028", "#8d5a35", "#c69050", "#edc98a"],
		"boot": ["#160a20", "#2c1a34", "#4b3044", "#7a5350", "#b98a66"]},
	"far": 0.4,
	"order": ["braid", "tuft", "upper_f", "lower_f", "hand_f", "thigh_f", "foot_f", "shin_f", "thigh_n", "foot_n", "shin_n", "trunk", "apron", "strap", "head", "weapon", "upper_n", "lower_n", "hand_n"],
	"over": ["head", "weapon", "upper_n", "lower_n", "hand_n"],
	"cloth": {
		"braid": {"on": "head", "at": [-6.0, 0.0], "long": 25.0, "pieces": 4, "weight": 1.5, "out": [-1.0, 0.7], "stiff": 0.1},
		"apron": {"on": "trunk", "at": [6.5, -5.0], "long": 14.0, "pieces": 3, "weight": 1.4, "out": [0.3, 1.0], "stiff": 0.25, "lining": 2.0}},
	"groups": {
		"braid": {"on": "braid", "parts": [{"ramp": "white", "ribbon": [3.4, 3.8, 3.4, 3.4, 2.4], "round": 2.8}]},
		"tuft": {"on": "braid", "parts": [
			{"end": true, "ramp": "leather", "round": 2.0, "shape": [[-1.5, -2.6], [1.2, -2.6], [1.2, 2.6], [-1.5, 2.6]]},
			{"end": true, "ramp": "white", "round": 2.4, "shape": [[1.0, -1.8], [4.0, -3.4], [7.5, -0.5], [4.5, 3.2], [1.0, 1.8]]}]},
		"upper": {"on": "upper", "parts": [{"ramp": "shirt", "limb": [5.6, 4.6, 0.6], "round": 4.2}]},
		"lower": {"on": "lower", "parts": [
			{"ramp": "skin", "limb": [4.4, 3.4, 1.0], "round": 3.6},
			{"ramp": "shirt", "round": 3.0, "shape": [[-2.5, -5.0], [1.5, -5.4], [1.8, 5.4], [-2.5, 5.0]]}]},
		"hand": {"on": "hand", "parts": [
			{"ramp": "leather", "round": 2.8, "shape": [[-6.0, -4.0], [-2.5, -3.7], [-2.5, 3.7], [-6.0, 4.0]]},
			{"ramp": "skin", "round": 3.0, "lift": 0.1, "shape": [[-2.8, -3.2], [2.2, -3.6], [3.8, -1.0], [3.6, 2.2], [1.2, 3.4], [-2.8, 3.0]]}]},
		"thigh": {"on": "thigh", "parts": [{"ramp": "iron", "limb": [6.4, 5.0, 0.6], "round": 4.6, "lift": -0.1}]},
		"foot": {"on": "foot", "parts": [{"ramp": "boot", "round": 3.0, "lift": 0.05,
			"shape": [[-4.8, -3.4], [2.0, -3.6], [6.0, -2.0], [9.0, 0.4], [9.4, 3.4], [-4.6, 3.4], [-5.4, 0.4]]}]},
		"shin": {"on": "shin", "parts": [
			{"ramp": "boot", "round": 3.6, "shape": [[1.0, -4.6], [6, -5.2], [1, 1, -4.0], [1, 1, 4.0], [6, 4.6], [1.6, 4.6]]},
			{"ramp": "leather", "round": 2.6, "shape": [[-0.8, -5.0], [2.6, -5.2], [2.8, 5.0], [-0.6, 4.8]]}]},
		"trunk": {"on": "trunk", "parts": [{"ramp": "shirt", "round": 7.0, "folds": [[[[-6, -14], [-7, -8], [-5, -2]], 0.6, -0.4]],
			"shape": [[-7.5, -18.5], [-1, -21], [7.0, -19.5], [11.5, -14], [12.6, -7], [11.0, 0], [8.5, 4.5], [-6.0, 4.5], [-9.0, -1], [-10.4, -8], [-10.0, -14]]}]},
		"apron": {"on": "apron", "parts": [
			{"ramp": "leather", "ribbon": [6.6, 7.4, 7.2, 5.6], "round": 4.0, "lift": -0.35, "under": 1.0},
			{"ramp": "leather", "ribbon": [6.4, 7.0, 6.8, 5.0], "round": 4.6, "folds": [[0.6, -0.3]]}]},
		"strap": {"on": "trunk", "parts": [
			{"ramp": "leather", "round": 4.4, "shape": [[1.2, -15.5], [9.6, -15.0], [12.8, -7], [11.6, -1.0], [-0.4, -1.0], [-0.6, -8]]},
			{"ramp": "iron", "round": 2.4, "lift": 0.1, "shape": [[-9.4, -3.6], [12.2, -3.8], [11.6, -0.6], [-9.2, -0.4]]},
			{"ramp": "wood", "round": 2.4, "lift": 0.2, "shape": [[4.4, -4.6], [9.2, -4.6], [9.2, 0.4], [4.4, 0.4]]}]},
		"head": {"on": "head", "parts": [
			{"ramp": "skin", "round": 4.6, "lift": 0.05, "steps": [-0.3, 0.05, 0.5, 0.95],
				"shape": [[-5, -5], [0, -8.4], [5.0, -7.2], [6.8, -3.0], [7.2, -0.6], [9.6, 2.0], [7.6, 3.2], [8.0, 6.0], [5.4, 8.8], [-1.0, 8.8], [-5.6, 4]]},
			{"ramp": "white", "round": 3.4, "folds": [[[[-5, -6], [0, -7.4], [4.6, -7]], 0.5, -0.35]],
				"shape": [[6.8, -5.2], [4.6, -8.6], [-1.0, -10.0], [-6.6, -7.8], [-9.0, -2.6], [-7.6, 3.4], [-3.6, 5.0], [-2.2, 0.4], [-0.8, -3.6], [3.0, -5.6]]},
			{"ramp": "skin", "round": 2.0, "shapes": [{"circle": [-1.6, 1.2, 1.9]}]},
			{"ramp": "white", "round": 1.2, "flat": 0.3, "seam": false, "shape": [[4.6, -2.8], [8.0, -2.8], [8.0, -1.7], [4.6, -1.5]]},
			{"stamp": ["de"], "at": [5.0, 0.2], "colours": {"d": "#34122a", "e": "#f4fff0"}}]},
		"weapon": {"on": "weapon", "parts": [
			{"ramp": "wood", "round": 2.0, "shape": [[-13, -1.7], [24, -1.7], [24, 1.7], [-13, 1.7]]},
			{"ramp": "iron", "round": 1.8, "shapes": [{"circle": [-16.0, 0, 3.8]}], "holes": [{"circle": [-16.0, 0, 1.8]}]},
			{"ramp": "iron", "round": 3.2, "lift": 0.1, "shape": [[18, -2.8], [31, -3.0], [31, 3.0], [18, 2.8]]},
			{"ramp": "iron", "round": 3.4, "lift": 0.12, "shape": [[37, 0], [34.5, -6.5], [29.0, -12.0], [21.5, -15.0], [19.0, -18.5], [15.0, -11.0], [20.5, -10.0], [22.5, -11.2], [27.5, -7.6], [29.5, -3.0],
				[29.5, 3.0], [27.5, 7.6], [22.5, 11.2], [20.5, 10.0], [15.0, 11.0], [19.0, 18.5], [21.5, 15.0], [29.0, 12.0], [34.5, 6.5]]},
			{"ramp": "leather", "round": 1.8, "shape": [[16.5, -2.6], [19, -2.6], [19, 2.6], [16.5, 2.6]]}]}}}

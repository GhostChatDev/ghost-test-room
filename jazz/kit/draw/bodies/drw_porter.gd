extends RefCounted
## The bearer, a foe: a stone porter that has let go of its arch. Loose blocks on a cord of light, a capital on its hands. About 90 px high with it.
## Its moves are its own, under the names ActFoe asks for: idle, walk_f, hook (its "strike"; the startup is the warning), hit_mid, launched,
## knockdown, dizzy, ko. "loose" opens the gaps between the blocks.
## A foe with another pattern needs the clip that ActPattern.CLIPS names for it: "shoulder" for a charge, "overhead" for a wave.

const BODY: Dictionary = {
	"bones": {"thigh": 15.0, "shin": 15.0, "ankle": 4.0, "upper": 17.0, "lower": 17.0, "neck": [1.0, -27.0], "shoulder_n": [-17.0, -24.0], "shoulder_f": [17.0, -24.0],
		"hip_n": [-4.0, 0.0], "hip_f": [4.0, 0.0], "head": 7.5, "grip": 36.0, "heel": -8.0, "ball": 7.0, "toe": 11.0, "reach": 0.0},
	"stretchy": true,
	"tip": ["load", 0, -11.5],
	"lamp": [0.5, -0.66, 0.46], "line": "#150a1e", "far": 0.41,
	"ramps": {
		"stone": ["#1d1330", "#43365a", "#786a86", "#b7a7a6", "#f2e3c6"],
		"ember": ["#8a2b2c", "#e06a2e", "#ffb94a", "#fff1a6", "#ffffff"],
		"moss": ["#12233a", "#1e4a55", "#3a7a72", "#6fae8c", "#c4dfa6"]},
	"order": ["upper_f", "lower_f", "hand_f", "thigh_f", "shin_f", "foot_f", "thigh_n", "shin_n", "foot_n", "cord", "drums", "cornice", "head", "load", "chips", "upper_n", "lower_n", "hand_n"],
	"over": ["upper_n", "lower_n", "hand_n"],
	"groups": {
		"upper": {"on": "upper", "parts": [{"ramp": "ember", "limb": [1.4, 1.4], "flat": 0.6, "dim": 0.0},
			{"ramp": "stone", "round": 3.6, "shape": [[0.5, -6.5, -5.8], [0.5, 3.9, -4.8], [0.5, 6.5, -3.4], [0.5, 6.5, 3.4], [0.5, 3.9, 4.8], [0.5, -6.5, 5.8]]}]},
		"lower": {"on": "lower", "parts": [{"ramp": "ember", "limb": [1.4, 1.4], "flat": 0.6, "dim": 0.0},
			{"ramp": "stone", "round": 3.6, "shape": [[0.5, -6.0, -5.0], [0.5, 3.6, -7.0], [0.5, 6.0, -4.9], [0.5, 6.0, 4.9], [0.5, 3.6, 7.0], [0.5, -6.0, 5.0]]}]},
		"hand": {"on": "hand", "parts": [{"ramp": "stone", "round": 3.4, "shape": [[-4, -4.6], [1, -6.0], [6, -5], [8.0, -0.5], [6.4, 4.6], [0, 5.6], [-4, 4.4]],
			"folds": [[[[3, -1.6], [8, -1.2]], 0.5, -0.6], [[[3, 1.6], [8, 1.8]], 0.5, -0.6]]}]},
		"thigh": {"on": "thigh", "parts": [{"ramp": "ember", "limb": [1.6, 1.6], "flat": 0.6, "dim": 0.0},
			{"ramp": "stone", "round": 5.0, "shape": [[0.5, -5.3, -7.6], [0.5, -6.7, -3.8], [0.5, -6.7, 3.8], [0.5, -5.3, 7.6], [0.5, 5.3, 6.2], [0.5, 6.9, 3.1], [0.5, 6.9, -3.1], [0.5, 5.3, -6.2]],
				"folds": [[[[0.5, -3.8, -4.6], [0.5, 4.8, -3.7]], 0.5, -0.55], [[[0.5, -3.8, -1.5], [0.5, 4.8, -1.2]], 0.5, -0.55], [[[0.5, -3.8, 1.5], [0.5, 4.8, 1.2]], 0.5, -0.55], [[[0.5, -3.8, 4.6], [0.5, 4.8, 3.7]], 0.5, -0.55]]}]},
		"shin": {"on": "shin", "parts": [{"ramp": "ember", "limb": [1.6, 1.6], "flat": 0.6, "dim": 0.0},
			{"ramp": "stone", "round": 5.1, "shape": [[0.5, -5.3, -6.4], [0.5, -6.7, -3.2], [0.5, -6.7, 3.2], [0.5, -5.3, 6.4], [0.5, 5.3, 7.6], [0.5, 6.9, 3.8], [0.5, 6.9, -3.8], [0.5, 5.3, -7.6]],
				"folds": [[[[0.5, -3.8, -3.8], [0.5, 4.8, -4.6]], 0.5, -0.55], [[[0.5, -3.8, -1.3], [0.5, 4.8, -1.5]], 0.5, -0.55], [[[0.5, -3.8, 1.3], [0.5, 4.8, 1.5]], 0.5, -0.55], [[[0.5, -3.8, 3.8], [0.5, 4.8, 4.6]], 0.5, -0.55]]}]},
		"foot": {"on": "foot", "parts": [{"ramp": "stone", "round": 2.2, "shape": [[10, -1.1], [-6, -1.1], [-7.4, 1.7], [-7.4, 4.1], [11.6, 4.1], [11.6, 1.7]]}]},
		"cord": {"on": "trunk", "parts": [
			{"ramp": "ember", "flat": 0.0, "shape": [[-2.2, 1], [-2.6, -14], [-1.8, -30], [1.8, -30], [2.6, -14], [2.2, 1]]},
			{"ramp": "ember", "flat": 0.7, "seam": false, "shape": [[-1.1, 1], [-1.4, -14], [-0.9, -30], [0.9, -30], [1.4, -14], [1.1, 1]]}]},
		"drums": {"on": "trunk", "parts": [
			{"block": [0, -3], "ramp": "stone", "round": 10.0, "shape": [[-14, -4.0], [-7.0, -5.4], [7.0, -5.4], [14, -4.0], [12.6, 4.0], [6.3, 5.6], [-6.3, 5.6], [-12.6, 4.0]],
				"folds": [[[[-8.4, -2.5], [-7.6, 3.5]], 0.5, -0.55], [[[-2.8, -2.5], [-2.5, 3.5]], 0.5, -0.55], [[[2.8, -2.5], [2.5, 3.5]], 0.5, -0.55], [[[8.4, -2.5], [7.6, 3.5]], 0.5, -0.55]]},
			{"block": [0, -13], "ramp": "stone", "round": 9.1, "shape": [[-11.4, -3.8], [-5.7, -5.2], [5.7, -5.2], [11.4, -3.8], [13.6, 3.8], [6.8, 5.4], [-6.8, 5.4], [-13.6, 3.8]],
				"folds": [[[[-6.8, -2.3], [-8.2, 3.3]], 0.5, -0.55], [[[-2.3, -2.3], [-2.7, 3.3]], 0.5, -0.55], [[[2.3, -2.3], [2.7, 3.3]], 0.5, -0.55], [[[6.8, -2.3], [8.2, 3.3]], 0.5, -0.55]]}]},
		"cornice": {"on": "trunk", "parts": [
			{"block": [0, -23], "ramp": "stone", "round": 5.0, "folds": [[[[18, 0], [0, 0.8], [-18, 0]], 0.55, -0.6]],
				"shape": [[20.0, -5], [7.0, -7.4], [-9.0, -7.4], [-20.0, -4.6], [-22.0, -0.5], [-16.5, 2.4], [-13.6, 7], [13.6, 7], [16.5, 2.6], [22.0, 0]]},
			{"block": [0, -23], "ramp": "moss", "round": 2.4, "shape": [[1.0, -7.8], [-9.0, -8.0], [-20.0, -5.4], [-19.4, -2], [-16.6, -3.4], [-15.0, 2.4], [-12.0, -2.4], [-8.0, 4], [-6.0, -1.2], [-3.0, -4.2]]}]},
		"head": {"on": "head", "parts": [
			{"ramp": "stone", "round": 5.0, "shape": [[5.6, 1.5], [6.4, -2], [4.6, -6.4], [0.0, -8.6], [-5.0, -7], [-7.0, -2], [-6.6, 4], [-8.0, 8], [1.0, 8], [3.2, 6.4], [5.0, 5.4]],
				"folds": [[[[1.6, -7], [-0.6, 0], [-0.2, 7]], 0.5, -0.6], [[[-3.4, -6.4], [-4.0, 1], [-4.4, 7]], 0.5, -0.45]]},
			{"ramp": "ember", "flat": 0.7, "need": 0.36, "shape": [[6.4, -1.5], [3.4, -1.3], [0.6, -2.1], [0.6, -1.1], [3.4, 0.5], [6.4, -0.5]]}]},
		"load": {"on": "load", "parts": [
			{"fly": [-20, -10, -50], "ramp": "stone", "round": 5.0, "shape": [[-9, -5], [9, -5], [7, 4], [-7, 4]], "folds": [[[[-3, -4], [-2.4, 4]], 0.5, -0.5], [[[3, -4], [2.4, 4]], 0.5, -0.5]]},
			{"fly": [-20, -10, -50], "ramp": "stone", "round": 2.4, "shape": [[-9.6, -1.8], [-10.2, 0.4], [-11.8, 2.0], [-14.0, 2.6], [-16.1, 2.0], [-17.8, 0.5], [-18.4, -1.7], [-17.9, -3.9], [-16.3, -5.5], [-14.1, -6.2], [-11.9, -5.7], [-10.3, -4.1]]},
			{"fly": [-20, -10, -50], "ramp": "stone", "round": 2.4, "shape": [[18.4, -1.8], [17.8, 0.4], [16.2, 2.0], [14.0, 2.6], [11.9, 2.0], [10.2, 0.5], [9.6, -1.7], [10.1, -3.9], [11.7, -5.5], [13.9, -6.2], [16.1, -5.7], [17.7, -4.1]]},
			{"fly": [-20, -10, -50], "ramp": "stone", "round": 2.2, "shape": [[-22, -11.5], [22, -11.5], [22, -6.6], [18, -4.6], [-18, -4.6], [-22, -6.6]], "folds": [[[[-21, -6.8], [21, -6.8]], 0.5, -0.5]]}]},
		"chips": {"on": "trunk", "parts": [
			{"only_loose": true, "block": [6, -20], "fly": [16, 4, 200], "ramp": "stone", "round": 1.6, "shape": [[-3, -1.8], [1.2, -3], [3, 0.6], [0, 2.7]]},
			{"only_loose": true, "block": [4, -28], "fly": [22, -16, 300], "ramp": "stone", "round": 1.6, "shape": [[-2.2, -1.4], [0.9, -2.2], [2.2, 0.5], [0, 2]]},
			{"only_loose": true, "block": [8, -10], "fly": [24, 8, -200], "ramp": "stone", "round": 1.6, "shape": [[-2.6, -1.6], [1, -2.6], [2.6, 0.5], [0, 2.3]]},
			{"only_loose": true, "block": [-10, -14], "fly": [-20, 10, 120], "ramp": "stone", "round": 1.6, "shape": [[-2.2, -1.4], [0.9, -2.2], [2.2, 0.5], [0, 2]]}]}},
	"poses": {
		"stand": {"hip": [0, -0.97], "lean": 0, "curl": 0, "stretch": 1.0, "neck": 0, "look": 10, "hand_n": [-0.03, -0.74], "bend_n": 1, "bend_f": -1, "grip": 1, "blade": 0, "roll": 0, "loose": 0,
			"foot_n": [-0.26, 0, 0], "foot_f": [0.26, 0, 0]},
		"raise": {"hip": [-0.16, -0.93], "lean": -8, "curl": -14, "stretch": 1.10, "neck": -6, "look": -12, "hand_n": [-0.42, -0.78], "bend_f": -1, "blade": -32, "roll": 0, "loose": 0.04,
			"foot_n": [-0.50, 0, 0], "foot_f": [0.26, 0, 0]},
		"over": {"hip": [0.02, -0.90], "lean": 14, "curl": 10, "stretch": 1.12, "look": 18, "hand_n": [0.55, -0.72], "bend_n": 1, "blade": 6, "roll": 62, "loose": 0.10, "foot_n": [-0.50, 0, 10], "foot_f": [0.50, 0, 0]},
		"slam": {"hip": [-0.04, -0.57], "lean": 52, "curl": 34, "stretch": 1.04, "neck": -30, "look": 40, "hand_n": [0.52, 0.85], "bend_n": -1, "bend_f": 1, "blade": 9, "roll": 172, "loose": 0,
			"foot_n": [-0.56, 0, 20], "foot_f": [0.50, 0, 0]},
		"burst": {"hip": [-0.30, -1.16], "lean": -14, "curl": -36, "neck": -10, "look": -46, "hand_n": [-0.86, -0.1], "hand_f": [0.5, -0.7], "bend_n": -1, "bend_f": 1, "grip": 0, "blade": -20, "roll": 0, "loose": 1.0,
			"foot_n": [-0.72, -0.26, 24], "foot_f": [0.26, -0.18, 30], "air": 1},
		"jolt": {"from": "stand", "hip": [-0.20, -0.90], "lean": -16, "curl": -20, "stretch": 1.04, "neck": -18, "look": -30, "hand_n": [-0.40, -0.70], "blade": -26, "loose": 0.55, "foot_n": [-0.40, 0, 0], "foot_f": [0.22, 0, -14]},
		"heap": {"from": "stand", "hip": [-0.34, -0.40], "lean": 14, "curl": 30, "stretch": 0.80, "neck": 20, "look": 44, "hand_n": [0.42, 0.72], "bend_n": -1, "bend_f": 1, "blade": 14, "loose": 0.10, "foot_n": [0.06, 0, 0], "foot_f": [0.56, 0, 0]}},
	"moves": {
		# It breathes with its gaps; the load answers late.
		"idle": {"phases": {"loop": 120}, "pictures": 12, "keys": [[0.0, "stand"]], "tracks": {
			"hip": [[0.0, [0.02, -0.955]], [0.35, [-0.02, -0.98]], [0.75, [0.03, -0.95]]],
			"curl": [[0.0, 5.0], [0.40, -3.0], [0.85, 6.0]],
			"stretch": [[0.0, 0.97], [0.36, 1.10], [0.80, 0.96]],
			"look": [[0.0, 14.0], [0.45, 4.0], [0.85, 16.0]],
			"hand_n": [[0.0, [-0.03, -0.74]], [0.42, [-0.06, -0.80]], [0.85, [0.0, -0.71]]],
			"blade": [[0.05, 2.0], [0.5, -3.0], [0.9, 3.0]]}},
		"walk_f": {"phases": {"loop": 48}, "pictures": 12, "stride": 1.35, "other_leg": true, "twice": ["hip", "stretch", "curl"], "keys": [[0.0, {"bend_n": 1, "bend_f": -1, "grip": 1, "roll": 0, "loose": 0}]], "tracks": {
			"foot_n": [[0.0, [0.42, 0, -12]], [0.08, [0.3, 0, 0]], [0.50, [0, 0, 6]], [0.60, [0, 0, 26]], [0.74, [-0.22, -0.17, 24]], [0.90, [0.36, -0.14, -6]]],
			"hip": [[0.0, [0.02, -0.92]], [0.12, [0.03, -0.885]], [0.34, [0.0, -0.97]]],
			"stretch": [[0.0, 1.0], [0.14, 0.95], [0.38, 1.08]],
			"curl": [[0.0, 6.0], [0.16, 10.0], [0.38, 3.0]],
			"lean": [[0.0, 3.0], [0.5, 8.0]],
			"look": [[0.1, 12.0], [0.6, 6.0]],
			"hand_n": [[0.05, [0.02, -0.72]], [0.55, [-0.10, -0.76]]],
			"blade": [[0.12, 6.0], [0.62, -5.0]]}},
		"hook": {"phases": {"startup": 28, "active": 6, "recovery": 34}, "keys": [
			[-1, "stand"], [13, "raise", {"ease": "both", "hold": 10}], [26, "over", "in"], [28, "slam", {"ease": "linear", "hold": 14}], [58, {"from": "stand", "hip": [-0.1, -0.88], "stretch": 1.08, "blade": -8, "foot_n": [-0.50, 0, 0]}, "both"], [67, "stand", "over"]]},
		# Hit: a jolt opens the gaps, and it pulls itself together.
		"hit_mid": {"phases": {"stun": 16}, "whole": true, "keys": [
			[-1, "stand"], [0, {"from": "jolt", "loose": 0.35, "lean": -8}], [2, "jolt", {"ease": "out", "hold": 3}], [11, {"from": "stand", "hip": [0.03, -0.90], "lean": 6, "curl": 8, "stretch": 0.95, "blade": 7}, "both"], [15, "stand", "out"]]},
		# Thrown: the rules ask by its speed, 0 is up, 0.5 the top, 1 down. It hangs apart at the top, and closes as it comes down on its back.
		"launched": {"phases": {"stun": 17}, "whole": true, "keys": [
			[-1, {"from": "burst", "loose": 0.5}], [0, {"from": "burst", "hip": [-0.10, -1.10], "lean": -26, "loose": 0.55, "foot_n": [-0.10, -0.06, 40], "foot_f": [0.34, -0.10, 44]}],
			[8, {"from": "burst", "hip": [-0.10, -1.04], "lean": -58, "curl": -30, "loose": 0.85, "hand_n": [-0.80, -0.4], "foot_n": [0.36, -0.50, -20], "foot_f": [0.80, -0.70, -30]}, "both"],
			[16, {"from": "burst", "hip": [-0.06, -0.86], "lean": -78, "curl": -10, "loose": 0.45, "hand_n": [-0.5, -0.8], "hand_f": [-0.2, -0.9], "foot_n": [0.60, -0.90, -60], "foot_f": [0.90, -1.0, -60]}, "both"]]},
		# A heap of stones, and the light draws it up again, stone by stone.
		"knockdown": {"phases": {"stun": 27}, "whole": true, "keys": [
			[-1, {"from": "heap", "hip": [-0.34, -0.66], "loose": 0.5}], [0, {"from": "heap", "loose": 0.40}], [3, "heap", {"ease": "out", "hold": 6}], [12, {"from": "heap", "hip": [-0.24, -0.52], "loose": 0.45, "look": 0, "stretch": 1.0}, "both"],
			[20, {"from": "raise", "hip": [-0.06, -0.82], "lean": 4, "curl": 4, "blade": -10, "loose": 0.20, "foot_n": [-0.30, 0, 0], "foot_f": [0.30, 0, 0]}, "both"], [26, "stand", "over"]]},
		# The light flickers: it sways in a ring, head down, and hardly holds the load.
		"dizzy": {"phases": {"loop": 60}, "pictures": 12, "keys": [[0.0, {"from": "stand", "loose": 0.22, "look": 40, "neck": 14}]], "tracks": {
			"hip": [[0.0, [-0.12, -0.92]], [0.25, [0.0, -0.88]], [0.5, [0.12, -0.93]], [0.75, [0.0, -0.96]]],
			"lean": [[0.0, -12.0], [0.5, 12.0]], "curl": [[0.1, -8.0], [0.6, 14.0]], "neck": [[0.2, -14.0], [0.7, 26.0]],
			"hand_n": [[0.0, [-0.16, -0.70]], [0.5, [0.14, -0.66]]], "blade": [[0.1, -18.0], [0.6, 18.0]], "loose": [[0.0, 0.12], [0.5, 0.30]]}},
		# The last blow: it flies apart, hangs, and falls to pieces. The rules throw it; this is only the shape.
		"ko": {"phases": {"stun": 34}, "keys": [[-1, "stand"], [4, "burst", {"ease": "out", "hold": 14, "drift": 0.16}], [33, {"from": "burst", "loose": 1.5, "lean": -30, "hip": [-0.3, -1.0]}, "in"]]}}}

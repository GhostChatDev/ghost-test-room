class_name DrwFoeMoves
extends RefCounted
## The move library for foes: all that an ActFoe who strikes asks for, for any body
## on two legs with something heavy in its near hand.
##   "moves": DrwFoeMoves.ALL, "poses": DrwFoeMoves.POSES,         in the BODY of your foe
##   "own_moves": {"hook": {...}}                                  and one move your own way
## idle, walk_f, hook (its blow: the startup is the warning, 28 steps), hit_mid, launched, knockdown, dizzy, ko.
## A foe with another pattern needs the clip that ActPattern.CLIPS names for it. How to write a move: the guide at the top of drw_moves.gd.
## "loose" shakes a body of parts: what has the word "fly" comes off it (see DrwBody). A body without such parts only gets longer in its joints for a moment.

const POSES: Dictionary = {
	# Heavy, knees soft, the club upright before it: a black shape nobody takes for the hero, and the warning is another one.
	"stand": {"hip": [-0.02, -0.94], "lean": 5, "curl": 4, "twist": 0, "stretch": 1.0, "neck": 0, "look": 4, "hand_n": [0.86, 0.06], "bend_n": 1, "hand_f": [0.10, 0.90], "bend_f": 1, "grip": 0,
		"blade": -74, "reach": 1.0, "roll": 0, "loose": 0, "spin": 0, "air": 0, "foot_n": [-0.42, 0, 0], "foot_f": [0.40, 0, 0], "wind": [0, 0]},
	# The warning: everything behind it, on the back foot, high and still.
	"raised": {"from": "stand", "hip": [-0.30, -0.86], "lean": -20, "curl": -16, "twist": -0.8, "stretch": 1.08, "neck": 10, "look": 10, "hand_n": [-0.46, -0.84], "hand_f": [-0.2, -0.8], "bend_f": -1, "grip": 1,
		"blade": -172, "foot_n": [-0.66, 0, 0], "foot_f": [0.46, -0.05, -24]},
	"coming": {"from": "raised", "hip": [0.08, -0.90], "lean": 14, "curl": 8, "twist": 0.2, "neck": -6, "hand_n": [0.36, -0.90], "blade": -118, "foot_n": [-0.66, 0, 20], "foot_f": [0.74, -0.12, -10]},
	"slammed": {"from": "raised", "hip": [0.18, -0.62], "lean": 42, "curl": 24, "twist": 0.9, "stretch": 1.04, "neck": -22, "look": 8, "hand_n": [0.93, 0.30], "hand_f": [0.8, 0.3], "bend_f": 1, "blade": 20,
		"foot_n": [-0.66, 0, 34], "foot_f": [0.82, 0, 0]},
	"jolted": {"from": "stand", "hip": [-0.16, -0.90], "lean": -22, "curl": -18, "neck": -24, "look": -26, "hand_n": [0.70, -0.44], "hand_f": [0.80, -0.30], "bend_f": -1, "blade": -92, "loose": 0.5, "foot_n": [-0.50, 0, 0], "foot_f": [0.44, -0.08, -20]},
	"on_back": {"from": "stand", "hip": [-0.50, -0.34], "lean": -78, "curl": -8, "neck": 16, "look": -50, "hand_n": [-0.30, -0.80], "hand_f": [0.30, -0.90], "bend_f": -1, "blade": -170, "foot_n": [0.50, 0, -40], "foot_f": [0.90, -0.16, -60]},
	"thrown": {"from": "stand", "hip": [-0.10, -1.10], "lean": -40, "curl": -24, "neck": -22, "look": -40, "hand_n": [0.60, -0.70], "hand_f": [0.70, -0.60], "bend_f": -1, "blade": -80, "loose": 0.4, "foot_n": [0.36, -0.20, -20], "foot_f": [0.80, -0.50, -40], "air": 1},
}

const ALL: Dictionary = {
	"idle": {"phases": {"loop": 100}, "pictures": 12, "keys": [[0.0, "stand"]], "tracks": {
		"hip": [[0.0, [0.0, -0.92]], [0.35, [-0.04, -0.965]], [0.75, [0.02, -0.92]]],
		"curl": [[0.0, 7.0], [0.40, -2.0], [0.85, 8.0]],
		"stretch": [[0.0, 0.97], [0.36, 1.05], [0.80, 0.96]],
		"look": [[0.0, 8.0], [0.45, 0.0], [0.85, 10.0]],
		"hand_n": [[0.05, [0.86, 0.12]], [0.45, [0.86, -0.02]], [0.88, [0.86, 0.14]]],
		"hand_f": [[0.0, [0.06, 0.92]], [0.45, [0.16, 0.86]]],
		"blade": [[0.1, -72.0], [0.55, -79.0]]}},
	# From leg to leg like a cupboard that is carried: the weight goes over the foot that stands.
	"walk_f": {"phases": {"loop": 44}, "pictures": 14, "stride": 2.1, "other_leg": true, "twice": ["hip", "stretch"], "keys": [[0.0, {"from": "stand"}]], "tracks": {
		"foot_n": [[0.0, [0.56, 0, -20]], [0.08, [0.3, 0, 0]], [0.46, [0, 0, 10]], [0.55, [0, 0, 40]], [0.68, [-0.36, -0.34, 44]], [0.86, [0.52, -0.30, -10]]],
		"hip": [[0.0, [0.04, -0.90]], [0.12, [0.06, -0.84]], [0.32, [0.02, -0.965]]],
		"stretch": [[0.0, 1.0], [0.14, 0.94], [0.36, 1.06]],
		"lean": [[0.05, 14.0], [0.55, 4.0]],
		"curl": [[0.1, 8.0], [0.6, 2.0]],
		"twist": [[0.0, -0.7], [0.5, 0.7]],
		"look": [[0.1, 10.0], [0.6, -2.0]],
		"hand_f": [[0.0, [0.60, 0.64]], [0.5, [-0.46, 0.84]]],
		"hand_n": [[0.05, [0.82, 0.20]], [0.55, [0.88, -0.04]]],
		"blade": [[0.12, -66.0], [0.62, -82.0]]}},
	# Down with the knees first, then up behind, and there it waits: long enough to see it, short enough to be afraid. 26 to 28: too late to run.
	"hook": {"phases": {"startup": 28, "active": 6, "recovery": 34}, "keys": [
		[-1, "stand"], [4, {"from": "stand", "hip": [0.06, -0.78], "lean": 20, "curl": 14, "hand_n": [0.74, 0.40], "hand_f": [0.6, 0.5], "blade": -60, "stretch": 0.94}, "out"],
		[13, "raised", {"ease": "both", "hold": 11, "drift": 0.12}], [26, "coming", "in"], [28, "slammed", {"ease": "linear", "hold": 3}],
		[34, {"from": "slammed", "hip": [0.20, -0.56], "lean": 50, "hand_n": [0.80, 0.56], "blade": 14}, {"ease": "out", "hold": 12}],
		[56, {"from": "stand", "hip": [0.0, -0.80], "lean": 22, "curl": 14, "hand_n": [0.70, 0.60], "hand_f": [0.2, 0.9], "blade": -30, "foot_n": [-0.42, 0, 10], "foot_f": [0.60, 0, 0]}, "both"], [67, "stand", "over"]]},
	"hit_mid": {"phases": {"stun": 16}, "whole": true, "keys": [
		[-1, "stand"], [0, {"from": "jolted", "lean": -14, "loose": 0.3}], [2, "jolted", {"ease": "out", "hold": 3}], [11, {"from": "stand", "hip": [0.03, -0.86], "lean": 14, "curl": 10, "stretch": 0.95, "blade": -58}, "both"], [15, "stand", "out"]]},
	# The rules ask by its speed: 0 is up, 0.5 the top, 1 down on its back.
	"launched": {"phases": {"stun": 17}, "whole": true, "keys": [
		[-1, "thrown"], [0, "thrown"], [8, {"from": "thrown", "hip": [-0.10, -1.16], "lean": -70, "curl": -16, "loose": 0.7, "hand_n": [-0.10, -0.96], "hand_f": [0.70, -0.70], "blade": -120, "foot_n": [0.60, -0.70, -30], "foot_f": [0.90, -1.10, -50]}, "both"],
		[16, {"from": "thrown", "hip": [-0.06, -1.06], "lean": -92, "curl": 4, "loose": 0.4, "hand_n": [-0.50, -0.80], "hand_f": [-0.10, -0.96], "blade": -168, "foot_n": [0.70, -1.10, -70], "foot_f": [0.96, -1.50, -80]}, "both"]]},
	# On its back, legs up; a swing with both legs, and it stands.
	"knockdown": {"phases": {"stun": 27}, "whole": true, "keys": [
		[-1, {"from": "on_back", "hip": [-0.50, -0.70], "loose": 0.5}], [0, {"from": "on_back", "loose": 0.5}], [2, {"from": "on_back", "hip": [-0.50, -0.42], "foot_n": [0.44, -0.24, -50], "foot_f": [0.76, -0.60, -70], "loose": 0.2}, "out"], [5, "on_back", {"ease": "in", "hold": 5}],
		[13, {"from": "on_back", "hip": [-0.46, -0.40], "lean": -56, "curl": 20, "look": 0, "foot_n": [0.20, 0, 0], "foot_f": [0.60, 0, 0], "hand_f": [-0.5, 0.8], "bend_f": 1}, "both"],
		[19, {"from": "stand", "hip": [-0.02, -0.62], "lean": 26, "curl": 20, "hand_n": [0.70, 0.50], "blade": -84}, "both"], [26, "stand", "over"]]},
	"dizzy": {"phases": {"loop": 60}, "pictures": 12, "keys": [[0.0, {"from": "stand", "look": 30, "loose": 0.12, "hand_n": [0.4, 0.86], "blade": 40}]], "tracks": {
		"hip": [[0.0, [-0.14, -0.90]], [0.25, [0.0, -0.84]], [0.5, [0.14, -0.90]], [0.75, [0.0, -0.95]]],
		"lean": [[0.0, -14.0], [0.5, 16.0]], "curl": [[0.1, -8.0], [0.6, 14.0]], "neck": [[0.2, -20.0], [0.7, 24.0]],
		"hand_f": [[0.0, [0.30, 0.80]], [0.5, [-0.30, 0.86]]], "blade": [[0.1, 30.0], [0.6, 58.0]]}},
	# The last blow: over backwards, and what is loose flies away. The rules throw it; this is only the shape.
	"ko": {"phases": {"stun": 34}, "keys": [[-1, "jolted"], [1, {"from": "thrown", "loose": 0.5}], [5, {"from": "thrown", "lean": -56, "loose": 1.1}, {"ease": "out", "hold": 6, "drift": 0.2}],
		[33, {"from": "thrown", "hip": [-0.20, -0.90], "lean": -120, "curl": -10, "loose": 2.2, "hand_n": [-0.60, -0.70], "hand_f": [0.2, -0.96], "blade": -200, "foot_n": [0.90, -1.20, -80], "foot_f": [1.10, -1.60, -90]}, "in"]]},
}

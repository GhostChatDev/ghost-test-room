class_name DrwMoves
extends RefCounted
## The move library of the drawn bodies: a few key poses with step numbers; DrwMove makes everything between them. One move serves every body.
## The names are the clip names of the action kit, the step numbers those of ActFeel "pixel480": a new blow of an ActHero gets its picture here,
## under the clip its ActAttack names, with the same startup, active and recovery.
## See a move:  kit/draw/tools/see.sh sword_1            film.png, path.png and the faults of the motion viewer, in look_film/drw_winder_sword_1
##              kit/draw/tools/see.sh sword_1 drw_smith  the same move on another body
##
## A POSE. All lengths in the measure of the body, so it fits a tall and a short one. x forward, y DOWN as in Godot, feet at 0, 0.
##   hip      [x, y] in leg lengths. y -0.97 stands, -0.75 is a deep stance, -0.5 a knee on the floor; above -1 only in the air
##   lean     degrees the trunk leans forward; curl: more of it at the chest than at the hip (a stoop, or a bow bent back)
##   twist    -1..1, the near shoulder forward; stretch: 0.9 pressed together, 1.1 drawn long
##   neck     degrees more than the trunk gives; look: turns the face, + looks down
##   hand_n   [x, y] in arm lengths from its own shoulder: [0.9, 0] straight forward, [0, 1] hangs, [-0.4, -0.7] behind the head. n = near, holds
##            the weapon; hand_f = the far one. grip 1: the far hand holds the weapon too. bend_n, bend_f: 1 or -1, to which side the elbow goes
##   blade    degrees of the weapon: 0 forward, 90 down, -90 up. Never jumps: 170 and -190 are the same place, the number says which way it goes round
##   reach    below 1: the weapon points to the eye and looks shorter. By itself it does so before it would cut into the floor
##   foot_n, foot_f   [x, y, degrees] of the sole: y 0 stands, degrees + heel up, - toes up. A standing foot keeps its number, then it stays put
##   air      1: no floor. Without it the blade is kept above the ground and the hip within reach of the feet. Draw a jump round hip y -1.2:
##            the box of the rules ends at 0, 0 and the feet are pulled up out of it
##   spin     degrees the whole figure turns round its middle, for a somersault: 0 to 360
##   loose    0..1, for bodies of blocks: they come apart; roll: degrees a load between both hands turns over
##   wind     [x, y] blows on hair and cloth: [-6, -3] back and up
##   from     name of a pose this one changes a little
## Left out of a key = goes on to the next key that names it. "run@0.18" instead of a pose = as the move "run" stands at that place of its round:
## so a start ends exactly in the run.
##
## A MOVE. "phases": {phase: steps}, 60 steps a second, in the order they are played. The first step of "active" is the CONTACT: the picture that
## stands in the freeze, so make it the widest and clearest pose of all. "keys": [step, pose, how]; -1 = where he comes from, one step before.
##   how      how he gets THERE: "both" "in" "out" "slow" "snap" "over" "linear" (DrwMove.eased), or {"ease": "out", "hold": 3}: stands 3 steps
##   blown    [x, y] the wind before the first step: a move that begins at full speed begins with the cloth streaming
##   pictures how many, evenly; {"active": [0, 1, 2, 4]}: these steps of a phase; left out: a new one wherever the body moved 2 px
##   whole    true: the rules play it from 0 to exactly 1 (start, turn, land ...), not blow by blow
##   way      [leg lengths gone at each step] of a short move that travels: standing feet then stay on their place of the floor
## A loop: "phases": {"loop": steps}, keys at 0..1 of the round. "stride": leg lengths it travels in a round: standing feet then go with the floor,
##   only the first x of a stand counts. "tracks" are channels with keys of their own, "other_leg": the other foot does the same half a round
##   later, "twice": these channels are written for half a round. The hero of the action kit wants the FAR foot down at 0 of "run".
##
## A GOOD BLOW: 1 wind-up against the way of the blow, body and all, reached early and held (60 % of the startup). 2 one key in the middle of the
## swing with the hips already there and the blade far behind. 3 the contact: long line from the back foot to the tip. 4 hold it 2 or 3 steps.
## 5 through, lower and further than you think. 6 hold that too, then home slowly. Look at film.png as black shapes: can you tell 1, 3 and 5 apart?

const POSES: Dictionary = {
	# The stand: weight on the back foot, point of the blade low in front, free hand at the belt. Hood, tail, coat and blade lie apart.
	"ready": {"hip": [-0.05, -0.93], "lean": 5, "curl": 3, "twist": 0.3, "stretch": 1.0, "neck": -4, "look": 0, "hand_n": [0.42, 0.70], "bend_n": 1, "hand_f": [-0.30, 0.74], "bend_f": 1, "grip": 0,
		"blade": 30, "reach": 1.0, "foot_n": [-0.27, 0, 0], "foot_f": [0.24, 0, 0], "wind": [-1, 0], "spin": 0, "air": 0},

	# In the air. Up: she pushes off, long from the toes to the free hand; then one knee leads. The box of the rules ends at 0, 0: draw round -1.2.
	"push_off": {"from": "ready", "hip": [0.04, -1.13], "lean": 14, "curl": -8, "stretch": 1.09, "neck": -10, "look": -12, "hand_n": [-0.62, 0.66], "hand_f": [0.55, -0.76], "bend_f": -1,
		"blade": 142, "foot_n": [-0.26, -0.08, 66], "foot_f": [0.20, -0.42, 24], "wind": [-4, 8], "air": 1},
	"rising": {"from": "push_off", "hip": [0, -1.25], "lean": 11, "curl": 4, "stretch": 1.0, "neck": -4, "look": -8, "hand_n": [-0.76, 0.42], "hand_f": [0.80, -0.42], "blade": 140, "foot_n": [-0.42, -0.36, 74], "foot_f": [0.34, -0.72, 10]},
	"floating": {"from": "rising", "hip": [0, -1.29], "lean": 5, "curl": 8, "look": 4, "hand_n": [-0.92, 0.0], "hand_f": [0.88, -0.12], "blade": 172, "foot_n": [-0.32, -0.60, 70], "foot_f": [0.26, -0.78, 24], "wind": [-4, 0]},
	"falling": {"from": "floating", "hip": [0, -1.20], "lean": -5, "curl": -6, "neck": 12, "look": 12, "hand_n": [-0.92, -0.12], "hand_f": [0.70, -0.64], "blade": 190, "foot_n": [-0.44, -0.46, 60], "foot_f": [0.34, -0.36, -8], "wind": [1, -21]},

	# Down on the ground: deep and soon up again, or on one knee and staying there.
	"crouched": {"from": "ready", "hip": [-0.05, -0.62], "lean": 30, "curl": 8, "neck": -8, "look": -4, "hand_n": [-0.55, 0.62], "hand_f": [0.72, 0.42], "blade": 150, "foot_n": [-0.32, 0, 12], "foot_f": [0.32, 0, 0], "wind": [0, 0]},
	"kneeling": {"from": "crouched", "hip": [-0.10, -0.50], "lean": 38, "curl": 6, "neck": -22, "look": -10, "hand_n": [-0.85, 0.05], "hand_f": [0.42, 0.89], "blade": 200, "foot_n": [-0.36, 0, 10], "foot_f": [0.40, 0, 0]},

	# Hit from the front: chest thrown back, arms and legs left behind.
	"struck": {"from": "ready", "hip": [0.06, -0.98], "lean": -30, "curl": -24, "twist": -0.6, "neck": -22, "look": -26, "hand_n": [0.66, -0.36], "bend_n": -1, "hand_f": [0.86, -0.44], "bend_f": -1, "blade": -30,
		"foot_n": [0.20, -0.10, -22], "foot_f": [0.62, -0.32, -30], "wind": [13, 2], "air": 1},

	# 1, a cut from above: near foot stays, far foot steps in.
	"cut_wind": {"hip": [-0.24, -0.84], "lean": -14, "curl": -14, "twist": -0.8, "neck": 26, "look": 6, "hand_n": [-0.36, -0.74], "hand_f": [-0.1, -0.7], "bend_f": -1, "grip": 1,
		"blade": -168, "reach": 1.0, "wind": [-1, 0], "foot_n": [-0.52, 0, 0], "foot_f": [0.20, 0, -10]},
	"cut_hit": {"hip": [0.17, -0.74], "lean": 28, "curl": 9, "twist": 1, "neck": 2, "look": 4, "hand_n": [0.97, 0.16], "hand_f": [0.74, 0.15], "bend_f": 1, "grip": 1,
		"blade": 3, "reach": 1.0, "wind": [-9, -9], "foot_n": [-0.52, 0, 30], "foot_f": [0.72, 0, 0]},
	"cut_pass": {"hip": [0.21, -0.71], "lean": 36, "curl": 12, "twist": 0.6, "hand_n": [0.62, 0.62], "grip": 1, "blade": 84},
	"cut_home": {"hip": [0.02, -0.84], "lean": 16, "curl": 8, "twist": -0.2, "hand_n": [-0.05, 0.62], "blade": 112, "wind": [-9, 1]},
	"cut_end": {"hip": [0.22, -0.69], "lean": 38, "curl": 14, "twist": -0.8, "neck": -6, "look": -4, "hand_n": [-0.48, 0.78], "hand_f": [0.05, 0.72], "grip": 0.0,
		"blade": 172, "reach": 1.0, "wind": [3, -9], "foot_n": [-0.52, 0, 30], "foot_f": [0.72, 0, 0]},
}

const ALL: Dictionary = {
	# Breath and weight: in, over to the front foot, out, back. The blade answers last.
	"idle": {"phases": {"loop": 96}, "pictures": 12, "keys": [[0.0, "ready"]], "tracks": {
		"hip": [[0.0, [-0.08, -0.915]], [0.30, [-0.06, -0.955]], [0.55, [0.01, -0.94]], [0.80, [-0.02, -0.905]]],
		"lean": [[0.0, 6.0], [0.32, 3.0], [0.75, 7.0]],
		"curl": [[0.0, 5.0], [0.34, -2.0], [0.80, 6.0]],
		"stretch": [[0.0, 0.98], [0.32, 1.05], [0.78, 0.98]],
		"look": [[0.0, 2.0], [0.40, -3.0], [0.85, 3.0]],
		"hand_n": [[0.0, [0.42, 0.72]], [0.36, [0.45, 0.64]], [0.82, [0.40, 0.75]]],
		"hand_f": [[0.0, [-0.30, 0.76]], [0.40, [-0.36, 0.70]], [0.86, [-0.28, 0.78]]],
		"blade": [[0.0, 31.0], [0.42, 26.0], [0.90, 34.0]],
		"wind": [[0.0, [-0.8, 0]], [0.45, [-2.6, -0.4]], [0.80, [-0.6, 0]]]}},

	# Contact, down, passing, push, and a moment with both feet in the air; twice. The far foot lands at 0, the near one at 0.5. The blade trails.
	"run": {"phases": {"loop": 22}, "pictures": 22, "stride": 3.286, "other_leg": true, "twice": ["hip", "lean", "stretch", "look"],
		"keys": [[0.0, {"bend_n": 1, "bend_f": 1, "grip": 0, "reach": 1.0, "wind": [-7, -5], "neck": -6, "curl": 8, "spin": 0, "air": 0}]], "tracks": {
		"foot_f": [[0.0, [0.46, 0, -16]], [0.05, [0.3, 0, 0]], [0.21, [0, 0, 8]], [0.335, [0, 0, 60]], [0.42, [-0.82, -0.26, 86]], [0.54, [-0.58, -0.52, 100]], [0.69, [0.06, -0.46, 52]], [0.82, [0.56, -0.34, 8]], [0.92, [0.70, -0.13, -14]]],
		"hip": [[0.0, [0.03, -0.91]], [0.07, [0.05, -0.855]], [0.20, [0.05, -0.92]], [0.335, [0.04, -1.0]], [0.42, [0.03, -1.03]]],
		"lean": [[0.0, 27.0], [0.09, 32.0], [0.36, 24.0]],
		"stretch": [[0.0, 1.0], [0.08, 0.95], [0.36, 1.05]],
		"look": [[0.0, -6.0], [0.12, -2.0], [0.40, -10.0]],
		"twist": [[0.0, 0.9], [0.5, -1.0]],
		"hand_n": [[0.0, [-0.56, 0.74]], [0.5, [-0.90, 0.36]]],
		"blade": [[0.06, 178.0], [0.56, 166.0]],
		"hand_f": [[0.0, [-0.62, 0.46]], [0.25, [0.22, 0.62]], [0.5, [0.74, -0.06]], [0.75, [0.30, 0.62]]]}},

	# Three pictures on top of standing and running: 6, 8 and 10 steps. Speed and way are those of ActFeel "pixel480".
	"start": {"phases": {"active": 6}, "whole": true, "way": [0.03, 0.09, 0.18, 0.30, 0.45, 0.60], "keys": [
		[-1, "ready"], [1.4, {"hip": [0.05, -0.86], "lean": 22, "curl": 6, "twist": -0.4, "neck": -14, "look": -6, "hand_n": [0.30, 0.90], "hand_f": [0.62, 0.36], "blade": 66,
			"foot_n": [0, 0, 24], "foot_f": [0.46, -0.05, -8], "wind": [-8, -2]}, "out"],
		[3, {"hip": [0.16, -0.88], "lean": 36, "curl": 4, "twist": -0.2, "neck": -22, "look": -10, "hand_n": [-0.34, 0.86], "hand_f": [0.52, 0.52], "blade": 134, "foot_n": [0, 0, 62], "foot_f": [0.30, 0, 0], "wind": [-9, -5]}, "both"], [5, "run@0.182", "linear"]]},
	"turn": {"phases": {"active": 8}, "whole": true, "way": [0, 0, 0, 0, 0.03, 0.09, 0.18, 0.30], "blown": [17, -7], "keys": [
		[-1, {"from": "ready", "hip": [0.10, -0.88], "lean": -10, "twist": 0.8, "hand_n": [0.90, 0.20], "hand_f": [-0.40, 0.5], "blade": -6, "foot_n": [-0.50, 0, -10], "foot_f": [0.24, -0.20, 20]}],
		[1.2, {"from": "ready", "hip": [0.04, -0.80], "lean": 26, "curl": 14, "twist": 0.6, "neck": -8, "look": -4, "hand_n": [0.80, 0.52], "hand_f": [-0.72, 0.36], "blade": 24, "foot_n": [-0.74, 0, -6], "foot_f": [0.30, -0.14, -4], "wind": [13, -8]}, {"ease": "out", "hold": 1.4}],
		[4.4, {"hip": [0.10, -0.84], "lean": 36, "curl": 8, "twist": 0.0, "neck": -18, "look": -8, "hand_n": [-0.06, 0.96], "hand_f": [-0.10, 0.70], "blade": 116, "foot_n": [-0.80, -0.10, 60], "foot_f": [0.26, 0, 0], "wind": [-6, -4]}, "both"],
		[7, "run@0.159", "linear"]]},
	"skid": {"phases": {"active": 10}, "whole": true, "blown": [-9, -3], "keys": [
		[-1, "run@0.4"],
		[2.3, {"from": "ready", "hip": [-0.14, -0.76], "lean": -12, "curl": 10, "twist": -0.5, "neck": 14, "look": 4, "hand_n": [-0.60, 0.66], "hand_f": [0.80, 0.10], "blade": 158, "foot_n": [-0.20, 0, 18], "foot_f": [0.64, 0, -24], "wind": [46, -14]}, {"ease": "both", "hold": 0.9}],
		[6, {"from": "ready", "hip": [0.04, -0.80], "lean": 15, "curl": 10, "twist": 0.5, "neck": -4, "look": 2, "hand_n": [0.36, 0.86], "hand_f": [-0.10, 0.70], "blade": 80, "foot_n": [-0.24, 0, 14], "foot_f": [0.50, 0, 0], "wind": [6, 0]}, "both"],
		[9, "idle@0", "both"]]},

	# Up, over the top, down.
	"jump": {"phases": {"active": 21}, "whole": true, "blown": [-3, 0], "keys": [[-1, "ready"], [0, "push_off"], [2, {"from": "push_off", "stretch": 1.12}], [9, "rising", "both"], [20, "floating", "both"]]},
	"apex": {"phases": {"active": 10}, "whole": true, "blown": [-4, 3], "keys": [[-1, {"from": "floating", "hand_n": [-0.84, 0.22], "blade": 158, "look": -2}], [4, "floating", "both"], [9, "fall@0", "both"]]},
	"fall": {"phases": {"loop": 16}, "pictures": 8, "keys": [[0.0, "falling"]], "tracks": {
		"hip": [[0.0, [0, -1.20]], [0.5, [0.01, -1.18]]],
		"hand_n": [[0.0, [-0.92, -0.12]], [0.5, [-0.90, -0.24]]], "hand_f": [[0.2, [0.70, -0.64]], [0.7, [0.76, -0.54]]],
		"foot_n": [[0.0, [-0.44, -0.46, 60]], [0.5, [-0.48, -0.42, 66]]], "foot_f": [[0.3, [0.34, -0.36, -8]], [0.8, [0.36, -0.32, -4]]], "blade": [[0.1, 190.0], [0.6, 196.0]]}},
	"land": {"phases": {"recovery": 6}, "whole": true, "blown": [1, -20], "keys": [[-1, "falling"], [0, "crouched"], [1.5, {"from": "crouched", "hip": [-0.05, -0.58], "lean": 34, "blade": 128}, "out"], [5, {"from": "ready", "hip": [-0.05, -0.88], "lean": 9, "blade": 40}, "both"]]},
	"land_hard": {"phases": {"recovery": 16}, "whole": true, "blown": [1, -22], "keys": [
		[-1, "falling"], [0, {"from": "kneeling", "hip": [-0.10, -0.46], "lean": 46, "stretch": 0.94}], [2, "kneeling", {"ease": "out", "hold": 5}],
		[11, {"from": "crouched", "hip": [0.0, -0.72], "lean": 26, "hand_n": [0.10, 0.92], "hand_f": [0.2, 0.7], "blade": 92}, "both"], [15, "idle@0", "both"]]},

	# Holding down: small, the blade ready along the ground. At a wall (14 px before her): hand and foot brake, all that is loose streams up.
	"crouch": {"phases": {"loop": 96}, "pictures": 6, "keys": [[0.0, {"from": "crouched", "hip": [-0.06, -0.54], "lean": 24, "curl": 12, "neck": -10, "look": -2, "hand_n": [0.30, 0.74], "hand_f": [-0.20, 0.72], "blade": 8, "foot_n": [-0.34, 0, 14], "foot_f": [0.34, 0, 0]}]], "tracks": {
		"hip": [[0.0, [-0.06, -0.53]], [0.4, [-0.05, -0.56]]], "lean": [[0.05, 26.0], [0.45, 22.0]], "stretch": [[0.0, 0.98], [0.4, 1.03]], "blade": [[0.1, 10.0], [0.6, 5.0]], "wind": [[0.0, [-0.5, 0]], [0.5, [-2.0, 0]]]}},
	"wall_slide": {"phases": {"loop": 16}, "pictures": 8, "keys": [[0.0, {"from": "floating", "hip": [-0.12, -1.10], "lean": -10, "curl": -6, "twist": -0.5, "neck": 8, "look": 14, "hand_n": [-0.72, 0.50], "hand_f": [0.62, -0.66], "bend_f": 1, "blade": 152,
		"foot_n": [0.02, -0.34, -34], "foot_f": [0.10, -0.76, -62], "wind": [-3, -13]}]], "tracks": {"hip": [[0.0, [-0.12, -1.10]], [0.5, [-0.11, -1.07]]], "blade": [[0.1, 152.0], [0.6, 156.0]]}},

	# Low and long; the free hand cuts the air. Held for as long as the rules say.
	"dash": {"phases": {"active": 18}, "blown": [-12, -6], "keys": [
		[-1, {"from": "ready", "hip": [0.02, -0.80], "lean": 30, "blade": 100, "hand_n": [0.0, 0.9]}],
		[1, {"hip": [0.02, -0.70], "lean": 62, "curl": -14, "twist": -0.8, "stretch": 1.12, "neck": -44, "look": -18, "hand_n": [-0.90, 0.24], "hand_f": [0.90, 0.20], "bend_f": 1, "blade": 174,
			"foot_n": [-1.24, -0.26, 84], "foot_f": [0.60, -0.14, 4], "wind": [-18, -10], "air": 1}, {"ease": "out"}],
		[4, {"hip": [0.02, -0.64], "lean": 60, "curl": -10, "twist": -0.8, "stretch": 1.04, "neck": -40, "look": -16, "hand_n": [-0.90, 0.20], "hand_f": [0.74, 0.44], "blade": 176,
			"foot_n": [-1.20, -0.28, 88], "foot_f": [0.68, -0.08, -4], "wind": [-18, -10], "air": 1}, {"ease": "both", "hold": 10, "drift": 0.3}],
		[17, {"hip": [0.04, -0.76], "lean": 44, "curl": 2, "neck": -24, "stretch": 1.0, "hand_n": [-0.86, 0.3], "hand_f": [0.6, 0.5], "blade": 174, "foot_n": [-0.94, -0.20, 74], "foot_f": [0.60, -0.06, -12], "wind": [-12, -5], "air": 1}, "both"]]},
	"dash_end": {"phases": {"recovery": 8}, "whole": true, "blown": [-15, -2], "keys": [
		[-1, {"from": "ready", "hip": [0.02, -0.74], "lean": 40, "neck": -20, "hand_n": [-0.86, 0.3], "hand_f": [0.6, 0.5], "blade": 174, "foot_n": [-0.80, -0.06, 60], "foot_f": [0.60, 0, -14]}],
		[1.5, {"from": "ready", "hip": [0.10, -0.68], "lean": 16, "curl": 18, "neck": 4, "hand_n": [-0.42, 0.82], "hand_f": [0.84, 0.16], "blade": 134, "foot_n": [-0.50, 0, 40], "foot_f": [0.60, 0, 0], "wind": [46, -16]}, "out"],
		[7, "idle@0", "both"]]},

	"hurt": {"phases": {"stun": 18}, "blown": [2, 0], "keys": [[-1, {"from": "ready", "lean": -14}], [0, "struck"], [2, {"from": "struck", "lean": -38, "neck": -30}, {"ease": "out", "hold": 5}],
		[17, {"from": "falling", "lean": 6, "blade": -164, "hand_n": [-0.70, -0.40], "hand_f": [0.80, -0.30]}, "both"]]},
	# The end: thrown back, down on both knees, and the head follows last.
	"ko": {"phases": {"stun": 31}, "whole": true, "blown": [3, 0], "keys": [[-1, {"from": "ready", "lean": -14}], [0, "struck"], [3, {"from": "struck", "lean": -42, "neck": -34, "hip": [-0.02, -1.02]}, {"ease": "out", "hold": 5}],
		[14, {"from": "ready", "hip": [0.02, -0.60], "lean": 4, "curl": 4, "neck": -6, "look": -8, "hand_n": [0.80, 0.0], "hand_f": [0.60, 0.10], "grip": 1, "blade": 84, "foot_n": [-0.46, 0, 78], "foot_f": [-0.30, 0, 78], "wind": [0, -12]}, "in"],
		[16, {"from": "ready", "hip": [0.02, -0.49], "lean": 14, "curl": 12, "neck": -4, "look": 2, "hand_n": [0.84, 0.20], "grip": 1, "blade": 90, "foot_n": [-0.46, 0, 78], "foot_f": [-0.30, 0, 78], "wind": [0, 0]}, "out"],
		[27, {"from": "ready", "hip": [-0.06, -0.47], "lean": 30, "curl": 24, "neck": 40, "look": 46, "hand_n": [0.86, 0.10], "grip": 1, "blade": 92, "foot_n": [-0.46, 0, 78], "foot_f": [-0.30, 0, 78], "wind": [0, 0]}, {"ease": "both", "hold": 3}]]},

	# --- blows: startup, active and recovery are those of ActFeel "pixel480". Three on the ground: down, up again, and a leap with both hands ---
	"sword_1": {"phases": {"startup": 3, "active": 4, "recovery": 12}, "keys": [
		[-1, "ready"], [1, "cut_wind", {"ease": "out", "hold": 0.4}], [2.2, {"from": "cut_wind", "hip": [-0.04, -0.80], "blade": -150, "foot_f": [0.44, -0.08, -14]}, "in"], [3, "cut_hit", {"ease": "linear", "hold": 2.4}],
		[6.6, "cut_pass", "in"], [8.4, "cut_end", {"ease": "out", "hold": 3.6}], [14.5, "cut_home", "in"], [18, "ready", "out"]]},
	"sword_2": {"phases": {"startup": 3, "active": 4, "recovery": 13}, "blown": [-4, -8], "keys": [
		[-1, "cut_pass"], [1, {"hip": [0.06, -0.72], "lean": 40, "curl": 10, "twist": -1, "neck": -16, "look": -10, "hand_n": [-0.74, 0.62], "hand_f": [0.62, 0.34], "bend_f": 1, "grip": 0, "blade": 170, "reach": 1.0,
			"foot_n": [-0.10, -0.12, 30], "foot_f": [0.24, -0.07, 14], "wind": [-4, -4]}, {"ease": "out", "hold": 1}],
		[3, {"hip": [0.16, -0.84], "lean": 6, "curl": -10, "twist": 1, "neck": 4, "look": -4, "hand_n": [0.95, -0.20], "hand_f": [-0.82, 0.16], "bend_f": 1, "grip": 0, "blade": -16, "reach": 1.0,
			"foot_n": [0.68, 0, 0], "foot_f": [-0.50, 0, 40], "wind": [-12, -2]}, {"ease": "linear", "hold": 2.4}],
		[6.6, {"hip": [0.18, -0.90], "lean": -4, "curl": -12, "hand_n": [0.50, -0.86], "blade": -84}, "in"],
		[8.4, {"hip": [0.14, -0.90], "lean": -10, "curl": -12, "twist": 0.4, "neck": 14, "look": 2, "hand_n": [-0.24, -0.92], "hand_f": [-0.60, 0.60], "blade": -152, "foot_n": [0.68, 0, 0], "foot_f": [-0.50, 0, 34], "wind": [4, 8]}, {"ease": "out", "hold": 3.4}],
		[13.5, {"foot_n": [0.36, -0.10, 0]}], [15, {"hip": [-0.02, -0.88], "lean": 8, "hand_n": [0.62, -0.10], "blade": -34, "foot_n": [-0.24, 0, 0], "foot_f": [-0.50, 0, 24]}, "both"], [16.6, {"foot_f": [-0.1, -0.10, 6]}],
		[19, "ready", "out"]]},
	"sword_3": {"phases": {"startup": 6, "active": 5, "recovery": 17}, "blown": [2, 4], "keys": [
		[-1, {"from": "ready", "hand_n": [-0.24, -0.92], "blade": -150}], [0.6, {"hip": [-0.06, -0.74], "lean": 14, "curl": 8, "neck": -6, "hand_n": [-0.30, -0.80], "blade": -172, "foot_n": [-0.34, 0, 0], "foot_f": [0.30, 0, 0]}, "out"],
		[3.2, {"hip": [-0.10, -1.12], "lean": -18, "curl": -26, "twist": -0.6, "stretch": 1.08, "neck": 26, "look": 10, "hand_n": [-0.30, -0.94], "hand_f": [-0.2, -0.9], "bend_f": -1, "grip": 1, "blade": -208,
			"foot_n": [-0.44, -0.20, 60], "foot_f": [0.30, -0.46, 0], "wind": [-2, 8], "air": 1}, {"ease": "out", "hold": 1.4}],
		[6, {"hip": [0.24, -0.68], "lean": 44, "curl": 14, "twist": 1, "stretch": 1.04, "neck": -10, "look": 2, "hand_n": [0.92, 0.34], "hand_f": [0.8, 0.4], "bend_f": 1, "grip": 1, "blade": 20,
			"foot_n": [-0.64, 0, 44], "foot_f": [0.84, 0, 0], "wind": [-8, -14], "air": 0}, {"ease": "linear", "hold": 2.6}],
		[10.4, {"hip": [0.24, -0.56], "lean": 56, "curl": 16, "neck": -22, "hand_n": [0.80, 0.60], "blade": 36, "foot_n": [-0.64, 0, 50], "wind": [-4, -12]}, {"ease": "out", "hold": 6.6, "drift": 0.12}],
		[22, {"from": "crouched", "hip": [0.04, -0.80], "lean": 26, "hand_n": [0.46, 0.82], "hand_f": [0.0, 0.8], "blade": 52, "foot_n": [-0.40, 0, 16], "foot_f": [0.50, 0, 0]}, "both"], [27, "ready", "out"]]},
	# The launcher: from the ground straight up on her toes, blade and all.
	"sword_up": {"phases": {"startup": 4, "active": 7, "recovery": 14}, "keys": [
		[-1, "ready"], [1.6, {"hip": [-0.06, -0.62], "lean": 44, "curl": 10, "twist": -1, "neck": -24, "look": -22, "hand_n": [-0.70, 0.66], "hand_f": [0.50, 0.56], "grip": 0, "blade": 164, "foot_n": [-0.42, 0, 10], "foot_f": [0.36, 0, 0], "wind": [-2, -2]}, {"ease": "out", "hold": 1}],
		[4, {"hip": [0.10, -0.96], "lean": 0, "curl": -10, "twist": 1, "stretch": 1.06, "neck": 0, "look": -20, "hand_n": [0.82, -0.52], "hand_f": [-0.60, 0.62], "bend_f": 1, "blade": -44, "foot_n": [-0.42, 0, 40], "foot_f": [0.36, 0, 0], "wind": [-6, 16]}, {"ease": "linear", "hold": 0.8}],
		[7, {"hip": [0.12, -1.10], "lean": -8, "curl": -14, "stretch": 1.14, "neck": 2, "look": -32, "hand_n": [0.16, -0.985], "hand_f": [-0.50, 0.80], "blade": -94, "foot_n": [-0.36, -0.02, 66], "foot_f": [0.32, 0, 52], "wind": [-2, 14]}, {"ease": "out", "hold": 5}],
		[17, {"hip": [0.02, -0.90], "lean": 2, "curl": 0, "stretch": 1.0, "neck": 0, "look": -6, "hand_n": [0.72, -0.40], "hand_f": [-0.40, 0.70], "blade": -40, "foot_n": [-0.30, 0, 14], "foot_f": [0.28, 0, 0], "wind": [0, 0]}, "both"], [24, "ready", "out"]]},
	# In the air: across, up again, and a somersault with the blade.
	"sword_air": {"phases": {"startup": 3, "active": 4, "recovery": 9}, "blown": [-3, 0], "keys": [
		[-1, "floating"], [1, {"from": "floating", "hip": [-0.04, -1.24], "lean": -14, "curl": -14, "twist": -1, "neck": 20, "hand_n": [-0.62, -0.60], "hand_f": [0.72, -0.10], "blade": 204, "foot_n": [-0.24, -0.62, 76], "foot_f": [0.36, -0.86, 6]}, {"ease": "out", "hold": 1}],
		[3, {"from": "floating", "hip": [0.08, -1.20], "lean": 26, "curl": 10, "twist": 1, "neck": -4, "look": 4, "hand_n": [0.98, 0.10], "hand_f": [-0.76, -0.30], "bend_f": 1, "blade": 364, "foot_n": [-0.74, -0.52, 84], "foot_f": [0.42, -0.60, 16], "wind": [-12, -6]}, {"ease": "linear", "hold": 2.4}],
		[7, {"from": "floating", "hip": [0.08, -1.18], "lean": 34, "curl": 10, "twist": 0.6, "neck": -8, "look": 6, "hand_n": [0.36, 0.86], "hand_f": [-0.50, 0.10], "bend_f": 1, "blade": 470, "foot_n": [-0.70, -0.46, 80], "foot_f": [0.38, -0.54, 14], "wind": [-4, -10]}, "in"],
		[9.4, {"from": "floating", "hip": [0.04, -1.18], "lean": 30, "curl": 8, "twist": -0.4, "hand_n": [-0.56, 0.68], "hand_f": [0.20, 0.50], "bend_f": 1, "blade": 526, "foot_n": [-0.60, -0.44, 76], "foot_f": [0.32, -0.50, 10], "wind": [2, -14]}, {"ease": "out", "hold": 2}],
		[15, {"from": "falling", "blade": 548}, "both"]]},
	"sword_air_2": {"phases": {"startup": 3, "active": 4, "recovery": 9}, "blown": [0, -8], "keys": [
		[-1, {"from": "floating", "lean": 30, "hand_n": [-0.40, 0.76], "blade": 160}], [1, {"from": "floating", "hip": [-0.02, -1.20], "lean": 40, "curl": 14, "twist": -1, "neck": -22, "look": -10, "hand_n": [-0.76, 0.56], "hand_f": [0.66, 0.36], "bend_f": 1, "blade": 176, "foot_n": [-0.24, -0.72, 70], "foot_f": [0.16, -0.76, 34]}, {"ease": "out", "hold": 1}],
		[3, {"from": "floating", "hip": [0.06, -1.24], "lean": -2, "curl": -12, "twist": 1, "neck": 0, "look": -10, "hand_n": [0.92, -0.32], "hand_f": [-0.84, 0.24], "bend_f": 1, "blade": -26, "foot_n": [0.56, -0.58, -6], "foot_f": [-0.62, -0.40, 80], "wind": [-8, 8]}, {"ease": "linear", "hold": 2.4}],
		[7, {"from": "floating", "hip": [0.04, -1.26], "lean": -12, "curl": -14, "twist": 0.8, "look": -14, "hand_n": [0.28, -0.96], "hand_f": [-0.76, 0.44], "bend_f": 1, "blade": -96, "foot_n": [0.50, -0.56, 0], "foot_f": [-0.60, -0.42, 80], "wind": [2, 10]}, "in"],
		[9.4, {"from": "floating", "hip": [0.0, -1.26], "lean": -14, "curl": -12, "twist": 0.2, "look": -6, "hand_n": [-0.40, -0.88], "hand_f": [-0.30, 0.70], "bend_f": 1, "blade": -152, "foot_n": [0.30, -0.56, 20], "foot_f": [-0.46, -0.46, 70], "wind": [2, 4]}, {"ease": "out", "hold": 2}],
		[15, {"from": "falling", "blade": -166}, "both"]]},
	"sword_air_3": {"phases": {"startup": 6, "active": 4, "recovery": 13}, "blown": [0, 6], "keys": [
		[-1, {"from": "floating", "lean": -12, "hand_n": [-0.30, -0.92], "blade": -152}],
		[1, {"from": "floating", "hip": [0, -1.24], "lean": 24, "curl": 30, "neck": 14, "look": 10, "hand_n": [-0.20, -0.90], "hand_f": [-0.1, -0.9], "bend_f": -1, "grip": 1, "blade": -150, "foot_n": [-0.10, -0.80, 60], "foot_f": [0.10, -0.86, 40], "spin": 30}, "in"],
		[4.4, {"from": "floating", "hip": [0, -1.24], "lean": 40, "curl": 34, "neck": 16, "look": 10, "hand_n": [-0.10, -0.96], "hand_f": [0, -0.9], "bend_f": -1, "grip": 1, "blade": -132, "foot_n": [-0.04, -0.84, 60], "foot_f": [0.14, -0.88, 40], "spin": 270}, "linear"],
		[6, {"from": "floating", "hip": [0.06, -1.18], "lean": 40, "curl": 12, "twist": 1, "neck": -8, "look": 4, "hand_n": [0.90, 0.38], "hand_f": [0.8, 0.4], "bend_f": 1, "grip": 1, "blade": 24, "foot_n": [-0.86, -0.50, 84], "foot_f": [0.34, -0.66, 30], "spin": 360, "wind": [-8, -12]}, {"ease": "linear", "hold": 2.4}],
		[10, {"from": "floating", "hip": [0.04, -1.14], "lean": 54, "curl": 14, "twist": 0.6, "neck": -22, "look": 4, "hand_n": [0.46, 0.86], "hand_f": [0.4, 0.8], "bend_f": 1, "grip": 1, "blade": 98, "foot_n": [-0.80, -0.62, 84], "foot_f": [0.26, -0.62, 34], "spin": 360, "wind": [-2, -14]}, {"ease": "out", "hold": 4}],
		[22, {"from": "falling", "blade": 190, "spin": 360}, "both"]]},
	# The drop: up with both hands, hang, and down on the point. The rules jump to the last active step when the floor is there: the blade stands in it.
	"sword_down": {"phases": {"startup": 8, "active": 60, "recovery": 12}, "pictures": {"active": [0, 1, 2, 3, 4, 6, 8, 10, 13, 16, 20, 25, 31, 38, 46, 59]}, "blown": [-3, 2], "keys": [
		[-1, {"from": "floating", "blade": -188}], [3.5, {"from": "floating", "hip": [-0.04, -1.32], "lean": -14, "curl": -20, "stretch": 1.08, "neck": 14, "look": 14, "hand_n": [-0.10, -0.985], "hand_f": [0, -0.9], "bend_f": -1, "grip": 1, "blade": -116, "foot_n": [-0.36, -0.60, 84], "foot_f": [0.12, -0.78, 56], "wind": [0, 6]}, {"ease": "out", "hold": 3}],
		[8, {"from": "floating", "hip": [-0.10, -1.26], "lean": 20, "curl": 18, "neck": 4, "look": 34, "hand_n": [0.44, 0.88], "hand_f": [0.3, 0.7], "bend_f": 1, "grip": 1, "blade": 88, "foot_n": [-0.62, -0.82, 100], "foot_f": [-0.36, -0.84, 92], "wind": [0, -26]}, "linear"],
		[14, {"hip": [-0.12, -1.24], "curl": 22, "foot_n": [-0.66, -0.88, 104], "foot_f": [-0.40, -0.90, 96]}, "out"], [66, {"hip": [-0.12, -1.24], "blade": 88, "foot_n": [-0.66, -0.88, 104], "foot_f": [-0.40, -0.90, 96], "wind": [0, -26], "air": 1}],
		[67, {"from": "crouched", "hip": [-0.06, -0.50], "lean": 36, "curl": 14, "neck": -2, "look": 16, "hand_n": [0.80, 0.42], "hand_f": [0.6, 0.4], "grip": 1, "blade": 86, "foot_n": [-0.50, 0, 26], "foot_f": [0.24, 0, 0], "wind": [0, 0]}, {"ease": "linear", "hold": 5}],
		[75, {"from": "crouched", "hip": [-0.02, -0.76], "lean": 20, "hand_n": [0.70, 0.20], "hand_f": [-0.10, 0.8], "blade": 62, "foot_n": [-0.40, 0, 14], "foot_f": [0.24, 0, 0]}, "both"], [79, "ready", "out"]]},
	# The last blow: coiled low, off the ground, and everything into one line from the back foot to the tip. It stands still there for 12 steps.
	"sword_final": {"phases": {"startup": 12, "active": 6, "recovery": 28}, "keys": [
		[-1, "ready"], [3.6, {"hip": [-0.16, -0.60], "lean": 34, "curl": 18, "twist": -1, "stretch": 0.95, "neck": -14, "look": -16, "hand_n": [-0.80, 0.36], "hand_f": [-0.4, 0.5], "bend_f": 1, "grip": 1, "blade": -186, "foot_n": [-0.56, 0, 6], "foot_f": [0.34, 0, 0], "wind": [-1, 0]}, {"ease": "out", "hold": 4.4, "drift": 0.10}],
		[10.4, {"hip": [-0.12, -1.28], "lean": -10, "curl": -26, "twist": -0.8, "stretch": 1.10, "neck": 20, "look": 6, "hand_n": [-0.42, -0.86], "hand_f": [-0.3, -0.8], "bend_f": -1, "grip": 1, "blade": -156, "foot_n": [-0.70, -0.34, 72], "foot_f": [0.36, -0.74, 14], "wind": [-2, 14], "air": 1}, "both"],
		[12, {"hip": [0.10, -1.17], "lean": 38, "curl": 8, "twist": 1, "stretch": 1.06, "neck": -4, "look": 2, "hand_n": [0.94, 0.32], "hand_f": [0.8, 0.3], "bend_f": 1, "grip": 1, "blade": 13, "foot_n": [-1.06, -0.56, 62], "foot_f": [0.20, -0.44, 40], "wind": [-14, -12], "air": 1}, {"ease": "linear", "hold": 5}], [17.6, {"air": 0}],
		[20, {"hip": [0.20, -0.80], "lean": 48, "curl": 14, "twist": 0.6, "neck": -14, "hand_n": [0.44, 0.88], "grip": 0.4, "blade": 96, "foot_n": [-0.74, -0.10, 50], "foot_f": [0.70, 0, 0], "wind": [2, -14]}, "in"],
		[22.4, {"hip": [0.22, -0.62], "lean": 46, "curl": 12, "twist": -0.8, "stretch": 1.0, "neck": -22, "look": -10, "hand_n": [-0.70, 0.62], "hand_f": [0.66, 0.70], "grip": 0, "blade": 178, "foot_n": [-0.66, 0, 40], "foot_f": [0.70, 0, 0], "wind": [4, -10]}, {"ease": "out", "hold": 10, "drift": 0.10}],
		[39, {"from": "crouched", "hip": [0.06, -0.82], "lean": 20, "hand_n": [0.10, 0.92], "hand_f": [-0.1, 0.76], "blade": 86, "foot_n": [-0.40, 0, 14], "foot_f": [0.50, 0, 0]}, "both"], [45, "ready", "out"]]},
}


static func move(name: String, all: Dictionary = ALL, poses: Dictionary = POSES) -> DrwMove:
	return DrwMove.make(all[name], poses, all)

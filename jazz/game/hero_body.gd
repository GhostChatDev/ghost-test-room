extends RefCounted
## THE LOOK OF THE HERO: the wanderer, wild blue hair, a long open coat and a white scarf. Made to be changed: colours, proportions, parts.
## See it at once, no screen needed (each step three times as big, below it the black shape):
##   godot --headless -s kit/draw/tools/draw.gd -- body=res://game/hero_body.gd look=shots/look.png clips=idle,run,sword_1
## Bake it for the game, about a minute, then import:
##   godot --headless -s kit/draw/tools/draw.gd -- body=res://game/hero_body.gd out=res://art/hero
##   godot --headless --import
## Points are px on their bone, [x, y], the body looks right, y goes down. All words: kit/draw/drw_body.gd. All moves: kit/draw/drw_moves.gd.

const BODY: Dictionary = {
	"own_moves": GameMoves.ALL, "own_poses": GameMoves.POSES,      # guard, and how he stands in the light at the end: moves.gd
	"line": "#24102c",                  # round everything: dark, but never black
	"touch": "#fffaf0",                 # a few white touches beside that line, where the light falls
	"head_still": {"at": 4, "till": 30, "step": 45, "px": [0.16, 0.97], "lies": [-48, 66]},      # the same face in every picture, px for px; only a real fall turns the head
	"bones": {
		"thigh": 19.0, "shin": 18.5,       # longer legs: bigger steps, a slimmer hero. Every move fits by itself
		"upper": 10.5, "lower": 10.5,      # the two parts of an arm
		"neck": [0.4, -16.5], "shoulder_n": [-1.8, -13.6], "shoulder_f": [2.8, -13.8],      # how long the trunk is (the second number of neck), and how broad
		"head": 9.2, "head_size": 1.1,        # 1.3 is a child or a toy, 0.9 a tall grown-up
		"reach": 45.0},                    # of the blade, from the fist: give the boxes in game/data.gd the same
	# Five colours each, dark to light: line, shadow, body, light, edge. Shadows go towards blue or violet, never only darker.
	"ramps": {
		"coat": ["#4a1230", "#9a2c34", "#dd6428", "#f99b38", "#ffd987"],       # the coat: the colour one remembers from afar
		"sash": ["#4a4674", "#8d8fb8", "#c9cfe2", "#f4f1ea", "#ffffff"],       # scarf and collar: much lighter or darker than the coat
		"hair": ["#15112f", "#28265c", "#3f4f9e", "#6388d0", "#c4ecfa"],       # hair
		"skin": ["#b4685c", "#dc9678", "#f6c2a0", "#ffdfc2", "#fff0e0"],       # face and hands; its darkest tone is soft, or the cheek looks cut
		"legs": ["#17122c", "#28264a", "#3e4068", "#5e6690", "#94a2c0"],       # trousers, and the shirt under the coat
		"boot": ["#24101e", "#4c2230", "#7c3c38", "#ac6444", "#dca06c"],       # boots, cuffs, grip of the blade
		"gold": ["#7a3a1c", "#c07a2c", "#f0b848", "#ffe28a", "#fff6cc"],       # buckle and hilt
		"steel": ["#1d2a5e", "#3f6fb8", "#86c4ec", "#dcf6ff", "#ffffff"]},       # the blade; the colours of its light: FEEL in game/data.gd
	"order": ["sash_end", "sash", "under", "hair_b", "upper_f", "lower_f", "hand_f", "thigh_f", "foot_f", "shin_f", "trunk",      # back to front
		"thigh_n", "foot_n", "shin_n", "tails", "coat", "collar", "head", "eyes", "weapon", "upper_n", "lower_n", "hand_n"],
	# What flies behind by itself: where it hangs, how long, in how many pieces.
	"cloth": {
		"sash": {"on": "trunk", "at": [-3.4, -15.2], "long": 28.0, "pieces": 4, "weight": 1.2, "out": [-1.0, 0.35], "stiff": 0.08},
		"sash_end": {"on": "trunk", "at": [-2.8, -15.8], "long": 19.0, "pieces": 3, "weight": 1.0, "out": [-1.0, 0.0], "stiff": 0.1},
		"tails": {"on": "trunk", "at": [-3.0, -1.6], "long": 28.0, "pieces": 2, "weight": 8.0, "out": [0.4, 1.0], "stiff": 0.5},
		"under": {"on": "trunk", "at": [1.8, -1.0], "long": 25.0, "pieces": 2, "weight": 8.0, "out": [0.8, 1.0], "stiff": 0.5}},
	"groups": {
		# the scarf
		"sash": {"on": "sash", "parts": [{"ramp": "sash", "ribbon": [1.8, 2.4, 2.8, 2.8, 1.4], "round": 2.4, "lift": 0.04, "folds": [[0.6, -0.3]]}]},
		"sash_end": {"on": "sash_end", "parts": [{"ramp": "sash", "ribbon": [1.6, 2.0, 2.2, 1.2], "round": 2.2, "lift": -0.35}]},
		# the skirt of the coat, or the cape
		"tails": {"on": "tails", "parts": [{"ramp": "coat", "ribbon": [3.2, 5.4, 6.8], "round": 5.0, "folds": [[0.3, -0.45], [-0.45, -0.3]]}]},
		# the far side of the coat
		"under": {"on": "under", "parts": [{"ramp": "coat", "ribbon": [2.8, 4.4, 5.2], "round": 4.4, "folds": [[0.3, -0.3]], "lift": -0.42}]},
		"upper": {"on": "upper", "parts": [{"ramp": "coat", "limb": [3.1, 2.7, 0.3], "round": 2.6}]},
		"lower": {"on": "lower", "parts": [
			{"ramp": "coat", "limb": [2.7, 3.5, 0.0], "round": 2.6},
			{"ramp": "boot", "round": 1.8, "shape": [[7.2, -3.6], [9.6, -3.5], [9.6, 3.5], [7.2, 3.6]], "lift": 0.12}]},
		"hand": {"on": "hand", "parts": [{"ramp": "skin", "round": 2.0, "shape": [[-2.2, -1.8], [2.0, -1.8], [2.6, -0.4], [2.2, 1.4], [-2.0, 1.8]], "lift": 0.25}]},
		"thigh": {"on": "thigh", "parts": [{"ramp": "legs", "limb": [3.9, 3.1, 0.5], "round": 3.2}]},
		"foot": {"on": "foot", "parts": [{"ramp": "boot", "round": 2.6, "shape": [[-3.2, -3.0], [1.6, -3.2], [4.6, -1.4], [7.4, 0.0], [8.0, 2.9], [-3.0, 2.9], [-3.6, 0.4]], "lift": 0.08}]},
		"shin": {"on": "shin", "parts": [
			{"ramp": "legs", "round": 2.8, "shape": [[-2.0, -3.0], [3.0, -3.4], [9.0, -2.9], [9.0, 2.4], [2.6, 2.9], [-2.0, 3.0]]},
			{"ramp": "boot", "round": 2.6, "shape": [[7.4, -3.1], [1, 1, -2.6], [1, 1, 2.6], [7.4, 2.8]]},
			{"ramp": "boot", "round": 1.8, "shape": [[6.0, -4.0], [8.8, -4.1], [8.8, 3.8], [6.0, 3.7]], "lift": 0.22}]},
		"trunk": {"on": "trunk", "parts": [
			{"ramp": "skin", "round": 2.4, "shape": [[-2.0, -22.5], [3.6, -22.5], [3.8, -14], [-2.0, -14]], "lift": -0.12},
			{"ramp": "legs", "round": 4.4, "shape": [[-3.6, -15.0], [3.4, -15.4], [5.0, -11.0], [3.6, -5.4], [4.4, 0], [4.6, 3.4], [0.6, 4.2], [-3.8, 3.0], [-3.4, -5]], "lift": -0.1},
			{"ramp": "gold", "round": 1.4, "shape": [[-3.6, -4.2], [4.0, -4.6], [4.4, -2.4], [-3.6, -2.0]]}]},
		# open in front: one part behind, one narrow part before
		"coat": {"on": "trunk", "parts": [
			{"ramp": "coat", "round": 4.6, "shape": [[-4.8, -14.2], [-1.0, -16.2], [1.8, -15.6], [2.4, -10.6], [0.6, -5.4], [1.6, 1.4], [-1.2, 2.6], [-5.4, 1.6], [-3.8, -5.4], [-5.0, -9.6]], "folds": [[[[-1.0, -11], [-1.8, -3]], 0.6, -0.4]]},
			{"ramp": "coat", "round": 2.0, "shape": [[4.0, -15.0], [5.9, -12.2], [4.8, -5.4], [6.2, 1.6], [4.4, 1.8], [3.2, -5.2], [4.2, -10.6]], "lift": 0.15}]},
		"collar": {"on": "trunk", "parts": [{"ramp": "sash", "round": 2.8, "shape": [[-5.0, -18.0], [-2.4, -19.2], [1.0, -17.4], [4.8, -18.4], [6.2, -16.0], [4.6, -13.4], [0.6, -12.4], [-4.0, -13.2], [-5.8, -15.4]], "lift": 0.06, "folds": [[[[-3.8, -15.8], [1.0, -14.4], [5.2, -15.6]], 0.5, -0.4]]}]},
		# hair behind the head
		"hair_b": {"on": "head", "parts": [{"ramp": "hair", "round": 3.4, "shape": [[2, -9], [-6, -9.6], [-9.4, -5], [-12.6, 0.6], [-9.2, 0.6], [-11.6, 5.0], [-7.6, 4.4], [-8.0, 8.6], [-4.6, 6.6], [-1.4, 7.4], [1, 3]], "lift": -0.34}]},
		# face, ear, then the hair strand by strand: each a part of its own, so that a dark line lies between them
		"head": {"on": "head", "parts": [
			{"ramp": "skin", "round": 3.0, "shape": [[-4.6, -4.4], [7.4, -4.6], [8.0, 0.4], [7.9, 3.4], [7.0, 5.6], [5.4, 6.9], [2.0, 7.0], [-0.6, 6.2], [-3.0, 4.4], [-4.4, 2.0]], "lift": 0.5, "folds": [[[[-2, -2.0], [7.6, -2.2]], 0.9, -0.34]]},
			{"ramp": "skin", "round": 1.6, "shape": [[-4.4, 0.0], [-2.2, -0.4], [-1.9, 2.4], [-3.4, 3.4], [-4.6, 2.0]], "lift": 0.1},
			{"ramp": "hair", "round": 3.0, "shape": [[-1.8, -9.8], [-8.4, -8.6], [-13.0, -7.4], [-10.0, -5.2], [-13.4, -1.6], [-9.6, -1.8], [-10.4, 2.6], [-6.8, 0.6], [-4.6, -3]]},
			{"ramp": "hair", "round": 2.2, "shape": [[-3.6, -6.0], [-6.2, -1.0], [-6.0, 3.2], [-4.4, 7.6], [-2.8, 3.6], [-2.2, 0.0], [-1.0, -5.0]], "lift": 0.02},
			{"ramp": "hair", "round": 2.4, "shape": [[5.0, -9.6], [8.8, -7.4], [10.4, -3.0], [9.2, 1.6], [7.8, -0.6], [7.0, -2.6], [4.6, -5.2]], "lift": 0.1},
			{"ramp": "hair", "round": 2.6, "shape": [[2.0, -10.6], [6.8, -8.2], [7.6, -3.6], [6.2, -0.4], [5.0, -3.0], [3.8, -0.8], [2.2, -3.4], [0.6, -8.0]], "lift": 0.1},
			{"ramp": "hair", "round": 3.6, "shape": [[4.6, -10.4], [6.6, -13.2], [1.6, -12.0], [-0.4, -15.2], [-2.4, -12.0], [-7.2, -13.4], [-6.2, -10.0], [-6.6, -6.0], [-3.6, -3.0], [-2.4, 0.8], [-0.6, -3.2], [1.0, 0.0], [2.4, -4.2], [4.2, -7.0]], "lift": 0.04},
			{"ramp": "hair", "flat": 0.95, "seam": false, "need": 0.4, "shape": [[-6.4, -7.4], [-3.8, -8.6], [-0.6, -8.0], [2.6, -8.4], [4.6, -7.2], [2.6, -7.0], [-0.4, -6.4], [-3.6, -7.2]]}]},
		# painted over the hair, or the fringe swallows them. Letters are single px: L lash, w white, D I i the eye from dark to light, h its spark, n nose, m mouth, b blush
		"eyes": {"on": "head", "parts": [
			{"stamp": ["LLLL", ".wDD", ".wIh", ".iiI"], "at": [-0.6, 0.0], "colours": {"L": "#1c1028", "w": "#ffffff", "D": "#12345e", "I": "#2878c8", "i": "#5cd0f4", "h": "#ffffff"}},
			{"stamp": ["LLL", "wD.", "wI.", ".i."], "at": [4.9, 0.0], "colours": {"L": "#1c1028", "w": "#ffffff", "D": "#12345e", "I": "#2878c8", "i": "#5cd0f4", "h": "#ffffff"}},
			{"stamp": ["n"], "at": [4.4, 4.0], "colours": {"n": "#e0906e"}},
			{"stamp": ["mm"], "at": [3.2, 5.9], "colours": {"m": "#a8453f"}}]},
		"weapon": {"on": "weapon", "parts": []}}}      # his hands are empty: game/arm.gd lays the weapon into them

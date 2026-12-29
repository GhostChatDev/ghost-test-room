extends RefCounted
## THE LOOK OF THE FOE: a brawler who wears a barrel as armour, a bucket for a hat, and a mallet. Made to be changed, like hero_body.gd (its top says how
## to see and to bake; here body=res://game/foe_body.gd out=res://art/foe). Moves: the foe library, kit/draw/drw_foe_moves.gd.

const BODY: Dictionary = {
	"moves": DrwFoeMoves.ALL, "poses": DrwFoeMoves.POSES,
	"own_moves": GameMoves.FOE, "own_poses": GameMoves.FOE_POSES,      # how it takes a blow: moves.gd
	"line": "#1c0e24",                  # round everything: dark, but never black
	"touch": "#fffaf0",                 # a few white touches beside that line, where the light falls
	"head_still": {"at": 4, "till": 30, "step": 45, "px": [0.16, 0.97], "lies": [-48, 66]},      # the same face in every picture, px for px; only a real fall turns the head
	"bones": {
		"thigh": 13.0, "shin": 12.5,       # longer legs: bigger steps, a slimmer hero. Every move fits by itself
		"upper": 11.5, "lower": 11.5,      # the two parts of an arm
		"neck": [0.8, -20.0], "shoulder_n": [-5.0, -16.4], "shoulder_f": [7.0, -16.4],      # how long the trunk is (the second number of neck), and how broad
		"head": 9.0, "head_size": 1.08,        # 1.3 is a child or a toy, 0.9 a tall grown-up
		"hip_n": [-3.0, 0.0], "hip_f": [3.4, -0.4], "grip": 8.0,      # hips, soles, the far fist on the weapon
		"reach": 36.0},                    # of the blade, from the fist: give the boxes in game/data.gd the same
	# Five colours each, dark to light: line, shadow, body, light, edge. Shadows go towards blue or violet, never only darker.
	"ramps": {
		"coat": ["#3a1430", "#6e2440", "#a83c44", "#dc6c50", "#ffb484"],       # sleeves and dress
		"trim": ["#14142a", "#2c3450", "#4e627c", "#8aa6b2", "#e0f2ea"],       # cuffs
		"sash": ["#4a0c30", "#9a1c3c", "#e0383c", "#ff7a56", "#ffc09a"],       # scarf
		"hair": ["#22101c", "#4c1c28", "#843430", "#c05c3c", "#f4a468"],       # hair
		"skin": ["#a45a4c", "#cc8464", "#eeb088", "#ffd2a6", "#ffe8cc"],       # face and hands; its darkest tone is soft, or the cheek looks cut
		"shirt": ["#14142a", "#2c3450", "#4e627c", "#8aa6b2", "#e0f2ea"],       # what is pale: apron, cap, cuffs
		"legs": ["#1c1834", "#38345c", "#5c5a80", "#9090ac", "#ccccd8"],       # trousers or stockings
		"boot": ["#2a1230", "#5a2a44", "#93504e", "#c98a66", "#f0cfa0"],       # boots, cuffs, grip of the blade
		"gold": ["#7a3a1c", "#c07a2c", "#f0b848", "#ffe28a", "#fff6cc"],       # buckle
		"wood": ["#2a1230", "#5a2a44", "#93504e", "#c98a66", "#f0cfa0"],       # barrel and mallet
		"iron": ["#10142e", "#2c3a5c", "#53708a", "#8fb4b8", "#e0f4e4"],       # iron: bucket, hoops, handle, pipes
		"paint": ["#4a0c30", "#9a1c3c", "#e0383c", "#ff7a56", "#ffc09a"],       # the ring on the barrel
		"sack": ["#231a3a", "#4a3a5e", "#7f6a80", "#b8a49c", "#e6d8bc"]},       # straps, handle of the mallet
	"order": ["hair_b", "upper_f", "lower_f", "hand_f", "thigh_f", "foot_f", "shin_f", "thigh_n", "foot_n", "shin_n", "trunk",      # back to front
		"barrel", "hoops", "ring", "straps", "collar", "head", "eyes", "helm", "weapon", "upper_n", "lower_n", "hand_n"],
	"apart": 0,      # beaten, a person stays whole; only the hat flies
	"groups": {
		"upper": {"on": "upper", "parts": [
			{"ramp": "skin", "limb": [4.0, 3.6, 0.8], "round": 3.2},
			{"ramp": "coat", "round": 2.8, "shape": [[-3.4, -4.2], [3.2, -4.4], [4.6, 0], [3.2, 4.4], [-3.4, 4.2]]}]},
		"lower": {"on": "lower", "parts": [
			{"ramp": "skin", "limb": [3.4, 3.4, 0.6], "round": 3.0},
			{"ramp": "iron", "round": 2.4, "shape": [[4.6, -4.0], [10.6, -3.9], [10.6, 3.9], [4.6, 4.0]]}]},
		"hand": {"on": "hand", "parts": [{"ramp": "skin", "round": 2.0, "shape": [[-2.2, -1.8], [2.0, -1.8], [2.6, -0.4], [2.2, 1.4], [-2.0, 1.8]], "lift": 0.25}]},
		"thigh": {"on": "thigh", "parts": [{"ramp": "legs", "limb": [4.875, 3.1, 0.5], "round": 3.2}]},
		"foot": {"on": "foot", "parts": [{"ramp": "boot", "round": 2.6, "shape": [[-3.2, -3.0], [1.6, -3.2], [4.6, -1.4], [7.4, 0.0], [8.0, 2.9], [-3.0, 2.9], [-3.6, 0.4]], "lift": 0.08}]},
		"shin": {"on": "shin", "parts": [
			{"ramp": "legs", "round": 2.8, "shape": [[-2.0, -3.0], [3.0, -3.4], [9.0, -2.9], [9.0, 2.4], [2.6, 2.9], [-2.0, 3.0]]},
			{"ramp": "boot", "round": 2.6, "shape": [[7.4, -3.1], [1, 1, -2.6], [1, 1, 2.6], [7.4, 2.8]]},
			{"ramp": "trim", "round": 1.8, "shape": [[6.0, -4.0], [8.8, -4.1], [8.8, 3.8], [6.0, 3.7]], "lift": 0.1}]},
		"trunk": {"on": "trunk", "parts": [
			{"ramp": "skin", "round": 2.4, "shape": [[-2.0, -22.5], [3.6, -22.5], [3.8, -14], [-2.0, -14]], "lift": -0.12},
			{"ramp": "shirt", "round": 4.4, "shape": [[-3.6, -15.0], [3.4, -15.4], [5.0, -11.0], [3.6, -5.4], [4.4, 0], [4.6, 3.4], [0.6, 4.2], [-3.8, 3.0], [-3.4, -5]]},
			{"ramp": "gold", "round": 1.4, "shape": [[-3.6, -4.2], [4.0, -4.6], [4.4, -2.4], [-3.6, -2.0]]}]},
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
			{"stamp": ["LL..", ".LLL", ".wDD", ".wIh", ".iiI"], "at": [-0.6, -1.0], "colours": {"L": "#1c1028", "w": "#ffffff", "D": "#6a2c08", "I": "#e08a1c", "i": "#ffd84c", "h": "#ffffff"}},
			{"stamp": [".LL", "LL.", "wD.", "wI.", ".i."], "at": [4.9, -1.0], "colours": {"L": "#1c1028", "w": "#ffffff", "D": "#6a2c08", "I": "#e08a1c", "i": "#ffd84c", "h": "#ffffff"}},
			{"stamp": ["n"], "at": [4.4, 4.0], "colours": {"n": "#e0906e"}},
			{"stamp": ["mm"], "at": [3.2, 5.9], "colours": {"m": "#a8453f"}}]},
		# give the box of its blow in the data the same reach
		"weapon": {"on": "weapon", "parts": [
			{"ramp": "sack", "round": 2.0, "shape": [[-10, -1.8], [26, -1.8], [26, 1.8], [-10, 1.8]]},
			{"folds": [[[[24, -4], [36, -4]], 0.5, -0.45], [[[24, 3], [36, 3]], 0.5, -0.45]], "ramp": "wood", "round": 6.0, "shape": [[23, -9.6], [36, -9.6], [37.6, 0], [36, 9.6], [23, 9.6], [21.6, 0]]},
			{"ramp": "iron", "round": 3.0, "shape": [[23.4, -10.0], [26.4, -10.0], [26.4, 10.0], [23.4, 10.0]]},
			{"ramp": "iron", "round": 3.0, "shape": [[33.0, -10.0], [36.0, -10.0], [36.0, 10.0], [33.0, 10.0]]}]},
		# armour: an old barrel with straps
		"barrel": {"on": "trunk", "parts": [{"folds": [[[[-5.7, -19.6], [-8.2, -8.1], [-6.2, 4.2]], 0.5, -0.45], [[[-0.4, -21.0], [-0.7, -8.1], [-0.4, 4.9]], 0.5, -0.45], [[[5.3, -20.3], [7.5, -8.1], [5.3, 4.6]], 0.5, -0.45]], "ramp": "wood", "round": 9.9, "shape": [[-8.6, -20.3], [0.4, -21.8], [9.7, -20.3], [13.2, -13.8], [14.2, -7.4], [12.7, -0.2], [9.1, 5.6], [0.4, 6.5], [-8.3, 5.6], [-11.6, -0.2], [-12.7, -7.4], [-11.7, -13.8]]}]},
		"hoops": {"on": "trunk", "parts": [
			{"ramp": "iron", "round": 6.3, "shape": [[-10.8, -17.2], [0.4, -18.6], [11.9, -17.2], [12.9, -14.6], [0.4, -16.0], [-11.7, -14.6]]},
			{"ramp": "iron", "round": 6.3, "shape": [[-11.7, -0.4], [0.4, 1.0], [13.0, -0.4], [11.6, 2.3], [0.4, 3.7], [-10.3, 2.3]]}]},
		"ring": {"on": "trunk", "parts": [
			{"holes": [{"circle": [4.5, -6.2, 3.7, 0.86]}], "ramp": "paint", "round": 3.6, "seam": false, "shapes": [{"circle": [4.5, -6.2, 6.2, 0.86]}]},
			{"ramp": "paint", "round": 1.8, "seam": false, "shapes": [{"circle": [4.5, -6.2, 1.8, 0.86]}]}]},
		"straps": {"on": "trunk", "parts": [
			{"ramp": "sack", "round": 1.6, "shape": [[-6.6, -21.0], [-3.4, -21.6], [-4.4, -13.0], [-7.8, -13.0]]},
			{"ramp": "sack", "round": 1.6, "shape": [[6.4, -21.4], [9.0, -20.6], [10.0, -13.0], [7.0, -13.0]]}]},
		# what sits on the head and flies off when it is hit: "fly"
		"helm": {"on": "head", "parts": [
			{"ramp": "iron", "round": 5.0, "shape": [[-9.4, -5.0], [-7.2, -14.6], [6.6, -14.8], [9.6, -5.8]], "fly": [-14, -20, -160], "folds": [[[[-2.6, -14], [-3.6, -5]], 0.5, -0.4]]},
			{"ramp": "iron", "round": 1.8, "shape": [[-11.6, -6.0], [-0.6, -3.8], [11.4, -6.8], [12.0, -4.2], [0, -1.2], [-12.0, -3.2]], "fly": [-14, -20, -160], "lift": 0.12}]}}}

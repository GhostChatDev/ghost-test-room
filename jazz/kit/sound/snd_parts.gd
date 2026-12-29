class_name SndParts
extends RefCounted
## The building stones of the feel: short single layers (a crack, a thump, a ring of stone, a rush of air) that SndLayers puts on
## top of each other. Nobody plays them alone. They are baked into parts.res by tools/make_sounds.gd, because a game must not wait.
##   SndParts.render("body_3", 1) -> samples of the second brother of that part
## A part: len in s, loud (as SndChip.loudness measures it), squash 0..3, kin = how many brothers it has, voices as in SndTone.
## "grains" in a voice strews it: that many small copies from `at` to `to`, fewer and softer towards the end; f0 up to `high`.
## Brothers differ in noise, pitch, fading and place of the grains, never in length or loudness.

const RATE: int = 32000          # what the 16 bit consoles played their samples at
const FILE: String = "res://kit/sound/parts.res"

const STONE: Array = [[1.0, 1.0, 1.0], [1.58, 0.8, 1.2], [2.24, 0.6, 1.3], [3.1, 0.4, 1.6], [4.3, 0.25, 2.0]]
const METAL: Array = [[1.0, 1.0, 1.0], [1.007, 0.6, 1.0], [1.53, 0.3, 1.1], [2.76, 0.7, 1.5], [2.78, 0.35, 1.6], [5.4, 0.4, 2.6]]
const GLASS: Array = [[1.0, 1.0, 1.0], [1.004, 0.5, 1.0], [2.32, 0.7, 1.3], [2.33, 0.3, 1.4], [4.25, 0.35, 1.9]]      # the partials of a wine glass
const WOOD: Array = [[1.0, 1.0, 1.0], [2.57, 0.85, 1.3], [4.2, 0.5, 1.7]]

const ALL: Dictionary = {
	# --- a blow: the crack of the touch, the thump of its weight, and the room that answers. 1 light .. 4 finisher
	"crack_1": {"len": 0.035, "loud": 0.09, "squash": 0.6, "kin": 3, "voices": [
		{"wave": "noise", "f0": 24000.0, "len": 0.034, "attack": 0.0004, "decay": 150.0, "hp": 2600.0},
		{"wave": "sine", "f0": 1900.0, "f1": 620.0, "bend": 220.0, "len": 0.014, "attack": 0.0004, "decay": 160.0, "vol": 0.9}]},
	"crack_2": {"len": 0.05, "loud": 0.115, "squash": 1.0, "kin": 3, "voices": [
		{"wave": "noise", "f0": 22000.0, "len": 0.048, "attack": 0.0004, "decay": 100.0, "hp": 1500.0},
		{"wave": "tri", "f0": 1300.0, "f1": 330.0, "bend": 170.0, "len": 0.024, "attack": 0.0004, "decay": 110.0, "vol": 1.1}]},
	"crack_3": {"len": 0.075, "loud": 0.15, "squash": 1.6, "kin": 3, "voices": [
		{"wave": "noise", "f0": 21000.0, "len": 0.06, "attack": 0.0004, "decay": 74.0, "hp": 900.0},
		{"wave": "noise", "f0": 12000.0, "at": 0.013, "len": 0.06, "attack": 0.0006, "decay": 70.0, "vol": 0.7, "hp": 600.0},
		{"wave": "pulse", "f0": 900.0, "f1": 170.0, "bend": 120.0, "duty": 0.3, "len": 0.035, "attack": 0.0004, "decay": 80.0, "vol": 0.8}]},
	"crack_4": {"len": 0.11, "loud": 0.18, "squash": 2.2, "kin": 3, "voices": [
		{"wave": "noise", "f0": 21000.0, "len": 0.08, "attack": 0.0004, "decay": 52.0, "hp": 600.0},
		{"wave": "noise", "f0": 13000.0, "at": 0.012, "len": 0.07, "attack": 0.0006, "decay": 56.0, "vol": 0.8, "hp": 450.0},
		{"wave": "noise", "f0": 8000.0, "at": 0.029, "len": 0.08, "attack": 0.0006, "decay": 48.0, "vol": 0.7, "hp": 300.0},
		{"wave": "pulse", "f0": 760.0, "f1": 110.0, "bend": 90.0, "duty": 0.3, "len": 0.05, "attack": 0.0004, "decay": 52.0, "vol": 0.9}]},
	"body_1": {"len": 0.1, "loud": 0.11, "squash": 0.6, "kin": 2, "voices": [
		{"wave": "sine", "f0": 520.0, "f1": 210.0, "bend": 60.0, "at": 0.002, "len": 0.095, "attack": 0.002, "decay": 38.0, "release": 0.03}]},
	"body_2": {"len": 0.21, "loud": 0.15, "squash": 1.0, "kin": 2, "voices": [
		{"wave": "sine", "f0": 330.0, "f1": 104.0, "bend": 42.0, "at": 0.003, "len": 0.2, "attack": 0.002, "decay": 19.0, "release": 0.07},
		{"wave": "tri", "f0": 660.0, "f1": 200.0, "bend": 46.0, "at": 0.003, "len": 0.07, "attack": 0.002, "decay": 40.0, "vol": 0.4}]},
	"body_3": {"len": 0.38, "loud": 0.22, "squash": 1.4, "kin": 2, "voices": [
		{"wave": "sine", "f0": 250.0, "f1": 68.0, "bend": 30.0, "at": 0.004, "len": 0.37, "attack": 0.002, "decay": 11.0, "release": 0.16, "drive": 0.8},
		{"wave": "tri", "f0": 420.0, "f1": 130.0, "bend": 36.0, "at": 0.004, "len": 0.14, "attack": 0.002, "decay": 24.0, "vol": 0.5, "release": 0.04},
		{"wave": "noise", "f0": 5000.0, "at": 0.004, "len": 0.25, "attack": 0.002, "decay": 17.0, "vol": 1.1, "lp": 1100.0, "lp1": 260.0, "release": 0.08}]},
	"body_4": {"len": 0.7, "loud": 0.25, "squash": 1.8, "kin": 2, "voices": [
		{"wave": "sine", "f0": 240.0, "f1": 49.0, "bend": 20.0, "at": 0.005, "len": 0.69, "attack": 0.002, "decay": 6.5, "release": 0.3, "vol": 1.25, "drive": 1.0},
		{"wave": "tri", "f0": 380.0, "f1": 98.0, "bend": 28.0, "at": 0.005, "len": 0.28, "attack": 0.002, "decay": 13.0, "vol": 0.6, "release": 0.08},
		{"wave": "noise", "f0": 4000.0, "at": 0.005, "len": 0.5, "attack": 0.002, "decay": 10.0, "vol": 1.1, "lp": 900.0, "lp1": 170.0, "release": 0.2}]},
	"tail_1": {"len": 0.12, "loud": 0.035, "kin": 2, "voices": [
		{"wave": "noise", "f0": 9000.0, "len": 0.12, "attack": 0.006, "decay": 32.0, "lp": 2600.0, "lp1": 900.0, "hp": 300.0}]},
	"tail_2": {"len": 0.28, "loud": 0.05, "kin": 2, "voices": [
		{"wave": "noise", "f0": 8000.0, "len": 0.28, "attack": 0.008, "decay": 15.0, "lp": 2400.0, "lp1": 600.0, "hp": 200.0}]},
	"tail_3": {"len": 0.62, "loud": 0.075, "kin": 2, "voices": [
		{"wave": "noise", "f0": 7000.0, "len": 0.62, "attack": 0.012, "decay": 7.5, "lp": 2100.0, "lp1": 350.0, "bend": 6.0, "hp": 120.0},
		{"wave": "noise", "f0": 9000.0, "at": 0.115, "len": 0.2, "attack": 0.002, "decay": 24.0, "vol": 0.8, "lp": 1800.0, "hp": 300.0}]},
	"tail_4": {"len": 1.3, "loud": 0.105, "kin": 2, "voices": [
		{"wave": "noise", "f0": 6000.0, "len": 1.3, "attack": 0.02, "decay": 3.6, "lp": 1900.0, "lp1": 220.0, "bend": 4.0, "hp": 70.0},
		{"wave": "noise", "f0": 9000.0, "at": 0.115, "len": 0.25, "attack": 0.002, "decay": 20.0, "vol": 0.9, "lp": 1900.0, "hp": 250.0},
		{"wave": "noise", "f0": 7000.0, "at": 0.23, "len": 0.25, "attack": 0.004, "decay": 17.0, "vol": 0.5, "lp": 1200.0, "hp": 200.0}]},

	# --- what was hit; _1 for blows of weight 1 and 2, _2 for 3 and 4
	"on_stone_1": {"len": 0.15, "loud": 0.125, "squash": 0.6, "kin": 4, "voices": [
		{"wave": "modes", "modes": STONE, "f0": 1320.0, "at": 0.0015, "len": 0.11, "attack": 0.0005, "decay": 62.0},
		{"wave": "noise", "f0": 14000.0, "at": 0.0015, "len": 0.07, "attack": 0.0005, "decay": 60.0, "vol": 0.7, "lp": 7500.0, "hp": 1100.0},
		{"wave": "modes", "modes": STONE, "f0": 1700.0, "high": 3400.0, "grains": 4, "at": 0.03, "to": 0.13, "len": 0.02, "attack": 0.0005, "decay": 240.0, "vol": 0.45}]},
	"on_stone_2": {"len": 0.42, "loud": 0.145, "squash": 0.8, "kin": 4, "voices": [
		{"wave": "modes", "modes": STONE, "f0": 640.0, "at": 0.0015, "len": 0.16, "attack": 0.0005, "decay": 42.0},
		{"wave": "noise", "f0": 9000.0, "at": 0.0015, "len": 0.18, "attack": 0.0005, "decay": 30.0, "vol": 0.8, "lp": 5200.0, "lp1": 1700.0, "hp": 500.0},
		{"wave": "modes", "modes": STONE, "f0": 900.0, "high": 2900.0, "grains": 12, "at": 0.035, "to": 0.4, "len": 0.03, "attack": 0.0005, "decay": 160.0, "vol": 0.5}]},
	"on_metal_1": {"len": 0.42, "loud": 0.12, "squash": 0.3, "kin": 4, "voices": [
		{"wave": "modes", "modes": METAL, "f0": 1480.0, "at": 0.0015, "len": 0.41, "attack": 0.0005, "decay": 10.0, "release": 0.05},
		{"wave": "noise", "f0": 26000.0, "len": 0.02, "attack": 0.0004, "decay": 190.0, "vol": 0.7, "hp": 3500.0}]},
	"on_metal_2": {"len": 0.8, "loud": 0.14, "squash": 0.6, "kin": 4, "voices": [
		{"wave": "modes", "modes": METAL, "f0": 690.0, "len": 0.8, "attack": 0.0005, "decay": 6.5, "release": 0.1},
		{"wave": "modes", "modes": METAL, "f0": 1130.0, "at": 0.004, "len": 0.5, "attack": 0.0005, "decay": 11.0, "vol": 0.45, "release": 0.1},
		{"wave": "noise", "f0": 24000.0, "len": 0.035, "attack": 0.0004, "decay": 110.0, "vol": 0.8, "hp": 2200.0}]},
	"on_wood_1": {"len": 0.19, "loud": 0.145, "squash": 0.4, "kin": 4, "voices": [
		{"wave": "modes", "modes": WOOD, "f0": 640.0, "at": 0.0015, "len": 0.18, "attack": 0.0006, "decay": 24.0, "release": 0.04},
		{"wave": "noise", "f0": 9000.0, "len": 0.03, "attack": 0.0005, "decay": 120.0, "vol": 0.6, "lp": 3500.0, "hp": 500.0}]},
	"on_wood_2": {"len": 0.34, "loud": 0.16, "squash": 0.8, "kin": 4, "voices": [
		{"wave": "modes", "modes": WOOD, "f0": 330.0, "at": 0.0015, "len": 0.3, "attack": 0.0006, "decay": 19.0},
		{"wave": "noise", "f0": 12000.0, "len": 0.05, "attack": 0.0005, "decay": 75.0, "vol": 0.7, "lp": 4500.0, "hp": 700.0},
		{"wave": "modes", "modes": WOOD, "f0": 800.0, "high": 2100.0, "grains": 7, "at": 0.02, "to": 0.26, "len": 0.03, "attack": 0.0005, "decay": 150.0, "vol": 0.4}]},
	"on_cloth_1": {"len": 0.16, "loud": 0.12, "squash": 0.6, "kin": 4, "voices": [
		{"wave": "noise", "f0": 7000.0, "at": 0.0015, "len": 0.15, "attack": 0.005, "decay": 24.0, "lp": 850.0, "lp1": 330.0, "hp": 150.0},
		{"wave": "sine", "f0": 260.0, "f1": 130.0, "bend": 40.0, "at": 0.0015, "len": 0.1, "attack": 0.002, "decay": 32.0, "vol": 0.8}]},
	"on_cloth_2": {"len": 0.3, "loud": 0.15, "squash": 0.8, "kin": 4, "voices": [
		{"wave": "noise", "f0": 6000.0, "at": 0.0015, "len": 0.28, "attack": 0.004, "decay": 15.0, "lp": 900.0, "lp1": 300.0, "hp": 120.0},
		{"wave": "noise", "f0": 12000.0, "at": 0.05, "len": 0.12, "attack": 0.03, "decay": 26.0, "vol": 0.2, "lp": 3000.0, "hp": 700.0}]},
	"on_glass_1": {"len": 0.4, "loud": 0.115, "squash": 0.2, "kin": 4, "voices": [
		{"wave": "modes", "modes": GLASS, "f0": 2050.0, "at": 0.0015, "len": 0.36, "attack": 0.0005, "decay": 15.0, "release": 0.05},
		{"wave": "noise", "f0": 28000.0, "len": 0.018, "attack": 0.0004, "decay": 210.0, "vol": 0.6, "hp": 5000.0},
		{"wave": "modes", "modes": GLASS, "f0": 3100.0, "high": 5600.0, "grains": 4, "at": 0.04, "to": 0.3, "len": 0.07, "attack": 0.0005, "decay": 60.0, "vol": 0.3}]},
	"on_glass_2": {"len": 0.9, "loud": 0.14, "squash": 0.6, "kin": 4, "voices": [
		{"wave": "noise", "f0": 26000.0, "len": 0.13, "attack": 0.0005, "decay": 36.0, "vol": 0.9, "hp": 2400.0},
		{"wave": "modes", "modes": GLASS, "f0": 1180.0, "at": 0.0015, "len": 0.4, "attack": 0.0005, "decay": 14.0, "vol": 0.8, "release": 0.05},
		{"wave": "modes", "modes": GLASS, "f0": 2300.0, "high": 6000.0, "grains": 20, "at": 0.02, "to": 0.82, "len": 0.08, "attack": 0.0005, "decay": 55.0, "vol": 0.45}]},
	"on_magic_1": {"len": 0.36, "loud": 0.115, "kin": 4, "voices": [
		{"wave": "bell", "f0": 1174.7, "len": 0.35, "attack": 0.001, "decay": 12.0, "release": 0.05},
		{"wave": "sine", "f0": 1400.0, "f1": 3500.0, "bend": 18.0, "len": 0.2, "attack": 0.002, "decay": 16.0, "vol": 0.35},
		{"wave": "pulse", "f0": 2349.3, "duty": 0.12, "at": 0.03, "len": 0.25, "decay": 15.0, "vol": 0.12, "arp": [0, 7, 12], "arp_hz": 48.0}]},
	"on_magic_2": {"len": 0.85, "loud": 0.13, "squash": 0.3, "kin": 4, "voices": [
		{"wave": "bell", "f0": 587.3, "len": 0.85, "attack": 0.001, "decay": 5.5, "release": 0.1},
		{"wave": "saw", "f0": 2600.0, "f1": 293.7, "bend": 14.0, "len": 0.4, "attack": 0.002, "decay": 11.0, "vol": 0.25, "lp": 5000.0, "lp1": 900.0},
		{"wave": "pulse", "f0": 1174.7, "duty": 0.12, "at": 0.05, "len": 0.7, "decay": 6.0, "vol": 0.14, "arp": [0, 7, 12, 19], "arp_hz": 40.0}]},

	# --- the blade in the air. "peak" is where it passes: SndLayers lays that 2 steps before the touch
	"air_1": {"len": 0.13, "peak": 0.05, "loud": 0.05, "kin": 3, "voices": [
		{"wave": "noise", "f0": 25000.0, "len": 0.054, "attack": 0.05, "release": 0.012, "lp": 1500.0, "lp1": 11000.0, "bend": 32.0, "hp": 1300.0},
		{"wave": "noise", "f0": 25000.0, "at": 0.046, "len": 0.083, "attack": 0.008, "decay": 18.8, "release": 0.048, "lp": 12650.0, "lp1": 2200.0, "bend": 40.0, "hp": 780.0}]},
	"air_2": {"len": 0.18, "peak": 0.075, "loud": 0.07, "kin": 3, "voices": [
		{"wave": "noise", "f0": 25000.0, "len": 0.079, "attack": 0.075, "release": 0.012, "lp": 1000.0, "lp1": 8500.0, "bend": 21.3, "hp": 750.0},
		{"wave": "noise", "f0": 25000.0, "at": 0.071, "len": 0.108, "attack": 0.008, "decay": 14.3, "release": 0.063, "lp": 9775.0, "lp1": 1500.0, "bend": 30.5, "hp": 450.0}]},
	"air_3": {"len": 0.27, "peak": 0.12, "loud": 0.095, "squash": 0.3, "kin": 3, "voices": [
		{"wave": "noise", "f0": 25000.0, "len": 0.124, "attack": 0.12, "release": 0.012, "lp": 600.0, "lp1": 6000.0, "bend": 13.3, "hp": 380.0},
		{"wave": "noise", "f0": 25000.0, "at": 0.116, "len": 0.153, "attack": 0.008, "decay": 10.0, "release": 0.090, "lp": 6900.0, "lp1": 900.0, "bend": 21.3, "hp": 228.0},
		{"wave": "saw", "f0": 85.0, "f1": 230.0, "bend": 9.0, "len": 0.26, "attack": 0.12, "release": 0.13, "vol": 0.22, "lp": 700.0}]},
	"air_4": {"len": 0.42, "peak": 0.2, "loud": 0.12, "squash": 0.6, "kin": 3, "voices": [
		{"wave": "noise", "f0": 25000.0, "len": 0.204, "attack": 0.2, "release": 0.012, "lp": 380.0, "lp1": 4200.0, "bend": 8.0, "hp": 190.0},
		{"wave": "noise", "f0": 25000.0, "at": 0.196, "len": 0.223, "attack": 0.008, "decay": 6.8, "release": 0.132, "lp": 4830.0, "lp1": 500.0, "bend": 14.5, "hp": 114.0},
		{"wave": "saw", "f0": 55.0, "f1": 190.0, "bend": 5.5, "len": 0.41, "attack": 0.2, "release": 0.2, "vol": 0.35, "lp": 600.0}]},
	"edge": {"len": 0.18, "peak": 0.02, "loud": 0.022, "kin": 3, "voices": [
		{"wave": "modes", "modes": METAL, "f0": 2350.0, "len": 0.18, "attack": 0.02, "decay": 26.0, "release": 0.08}]},
	# --- feet and body
	"foot_stone": {"len": 0.1, "loud": 0.05, "kin": 4, "voices": [
		{"wave": "modes", "modes": STONE, "f0": 1150.0, "len": 0.03, "attack": 0.0008, "decay": 170.0},
		{"wave": "sine", "f0": 190.0, "f1": 95.0, "bend": 50.0, "len": 0.05, "decay": 55.0, "vol": 0.5},
		{"wave": "noise", "f0": 9000.0, "at": 0.034, "len": 0.055, "attack": 0.004, "decay": 70.0, "vol": 0.45, "lp": 3800.0, "hp": 600.0}]},
	"foot_wet": {"len": 0.17, "loud": 0.05, "kin": 4, "voices": [
		{"wave": "modes", "modes": STONE, "f0": 1050.0, "len": 0.03, "attack": 0.0008, "decay": 170.0},
		{"wave": "sine", "f0": 180.0, "f1": 90.0, "bend": 50.0, "len": 0.05, "decay": 55.0, "vol": 0.45},
		{"wave": "noise", "f0": 24000.0, "at": 0.008, "len": 0.12, "attack": 0.006, "decay": 38.0, "vol": 0.4, "hp": 2600.0},
		{"wave": "sine", "f0": 700.0, "high": 1500.0, "grains": 3, "at": 0.035, "to": 0.14, "len": 0.026, "attack": 0.002, "decay": 80.0, "vol": 0.3, "rise": 1.7}]},
	"foot_wood": {"len": 0.12, "loud": 0.055, "kin": 4, "voices": [
		{"wave": "modes", "modes": WOOD, "f0": 235.0, "len": 0.1, "attack": 0.001, "decay": 48.0},
		{"wave": "noise", "f0": 6000.0, "at": 0.036, "len": 0.05, "attack": 0.003, "decay": 80.0, "vol": 0.6, "lp": 2600.0, "hp": 400.0}]},
	"foot_metal": {"len": 0.22, "loud": 0.05, "kin": 4, "voices": [
		{"wave": "modes", "modes": METAL, "f0": 820.0, "len": 0.2, "attack": 0.0008, "decay": 26.0},
		{"wave": "sine", "f0": 210.0, "f1": 110.0, "bend": 50.0, "len": 0.05, "decay": 50.0, "vol": 0.9}]},
	"foot_earth": {"len": 0.16, "loud": 0.045, "kin": 4, "voices": [            # dull, and a few crumbs
		{"wave": "noise", "f0": 5500.0, "grains": 5, "at": 0.03, "to": 0.15, "len": 0.03, "attack": 0.003, "decay": 80.0, "vol": 0.5, "lp": 900.0, "hp": 200.0},
		{"wave": "sine", "f0": 140.0, "f1": 70.0, "bend": 45.0, "len": 0.07, "attack": 0.002, "decay": 42.0},
		{"wave": "noise", "f0": 7000.0, "len": 0.1, "attack": 0.004, "decay": 45.0, "vol": 0.7, "lp": 1500.0, "hp": 200.0}]},
	"foot_grass": {"len": 0.16, "loud": 0.042, "kin": 4, "voices": [            # blades brush past, and only then the soft earth
		{"wave": "noise", "f0": 26000.0, "high": 30000.0, "grains": 5, "at": 0.0, "to": 0.11, "len": 0.045, "attack": 0.009, "decay": 48.0, "lp": 8500.0, "hp": 2600.0},
		{"wave": "sine", "f0": 125.0, "f1": 72.0, "bend": 45.0, "at": 0.006, "len": 0.06, "attack": 0.004, "decay": 45.0, "vol": 0.26}]},
	"foot_sand": {"len": 0.17, "loud": 0.042, "kin": 4, "voices": [             # pressed, then it runs
		{"wave": "noise", "f0": 15000.0, "len": 0.07, "attack": 0.007, "decay": 40.0, "lp": 3200.0, "lp1": 1600.0, "hp": 700.0},
		{"wave": "noise", "f0": 12000.0, "at": 0.05, "len": 0.115, "attack": 0.03, "decay": 26.0, "vol": 0.55, "lp": 2600.0, "hp": 900.0},
		{"wave": "sine", "f0": 115.0, "f1": 66.0, "bend": 45.0, "len": 0.06, "attack": 0.003, "decay": 45.0, "vol": 0.42}]},
	"foot_snow": {"len": 0.2, "loud": 0.045, "kin": 4, "voices": [              # many small cracks, low and close together: it creaks
		{"wave": "modes", "modes": [[1.0, 1.0, 1.0], [1.7, 0.6, 1.2]], "f0": 480.0, "high": 1150.0, "grains": 22, "at": 0.0, "to": 0.17, "len": 0.012, "attack": 0.0008, "decay": 260.0},
		{"wave": "noise", "f0": 6000.0, "len": 0.19, "attack": 0.02, "decay": 15.0, "vol": 0.45, "lp": 1500.0, "hp": 350.0}]},
	"foot_water": {"len": 0.32, "loud": 0.055, "kin": 4, "voices": [            # a slap, spray, and bubbles that rise
		{"wave": "noise", "f0": 14000.0, "len": 0.06, "attack": 0.002, "decay": 60.0, "lp": 2400.0, "hp": 250.0},
		{"wave": "noise", "f0": 24000.0, "at": 0.012, "len": 0.24, "attack": 0.02, "decay": 17.0, "vol": 0.4, "lp": 7500.0, "hp": 1800.0},
		{"wave": "sine", "f0": 380.0, "high": 900.0, "grains": 6, "at": 0.03, "to": 0.29, "len": 0.04, "attack": 0.003, "decay": 45.0, "vol": 0.55, "rise": 1.8}]},
	"scuff": {"len": 0.13, "loud": 0.05, "kin": 4, "voices": [
		{"wave": "noise", "f0": 11000.0, "len": 0.13, "attack": 0.012, "decay": 24.0, "lp": 4200.0, "lp1": 1500.0, "hp": 600.0}]},
	"scrape": {"len": 0.34, "loud": 0.07, "kin": 3, "voices": [
		{"wave": "noise", "f0": 5200.0, "f1": 2600.0, "bend": 5.0, "len": 0.34, "attack": 0.015, "decay": 7.0, "release": 0.12, "lp": 3800.0, "lp1": 1300.0, "hp": 450.0},
		{"wave": "modes", "modes": STONE, "f0": 700.0, "high": 1700.0, "grains": 9, "at": 0.01, "to": 0.3, "len": 0.025, "attack": 0.001, "decay": 190.0, "vol": 0.35}]},
	"push": {"len": 0.15, "loud": 0.075, "kin": 3, "voices": [
		{"wave": "tri", "f0": 170.0, "f1": 560.0, "bend": 11.0, "len": 0.14, "attack": 0.004, "decay": 17.0},
		{"wave": "pulse", "f0": 340.0, "f1": 1120.0, "bend": 11.0, "duty": 0.5, "duty1": 0.2, "len": 0.12, "attack": 0.004, "decay": 22.0, "vol": 0.16, "lp": 3200.0}]},
	"puff": {"len": 0.22, "loud": 0.085, "kin": 3, "voices": [
		{"wave": "noise", "f0": 16000.0, "len": 0.2, "attack": 0.02, "decay": 16.0, "lp": 900.0, "lp1": 4800.0, "bend": 14.0, "hp": 300.0},
		{"wave": "tri", "f0": 440.0, "f1": 880.0, "bend": 16.0, "len": 0.2, "attack": 0.006, "decay": 14.0, "vol": 0.6}]},
	"thud_1": {"len": 0.1, "loud": 0.06, "kin": 3, "voices": [
		{"wave": "sine", "f0": 170.0, "f1": 90.0, "bend": 45.0, "len": 0.09, "attack": 0.0015, "decay": 36.0},
		{"wave": "noise", "f0": 6000.0, "len": 0.06, "attack": 0.002, "decay": 60.0, "vol": 0.4, "lp": 1800.0}]},
	"thud_2": {"len": 0.18, "loud": 0.10, "squash": 0.4, "kin": 3, "voices": [
		{"wave": "sine", "f0": 160.0, "f1": 70.0, "bend": 36.0, "len": 0.17, "attack": 0.0015, "decay": 21.0, "release": 0.06},
		{"wave": "noise", "f0": 6000.0, "len": 0.1, "attack": 0.002, "decay": 38.0, "vol": 0.6, "lp": 1700.0, "lp1": 600.0}]},
	"thud_3": {"len": 0.42, "loud": 0.16, "squash": 1.0, "kin": 3, "voices": [
		{"wave": "sine", "f0": 150.0, "f1": 52.0, "bend": 27.0, "len": 0.41, "attack": 0.0015, "decay": 9.0, "release": 0.2, "vol": 1.2, "drive": 0.6},
		{"wave": "noise", "f0": 6000.0, "len": 0.32, "attack": 0.002, "decay": 14.0, "vol": 1.3, "lp": 1800.0, "lp1": 380.0, "release": 0.1},
		{"wave": "modes", "modes": STONE, "f0": 800.0, "high": 2000.0, "grains": 6, "at": 0.04, "to": 0.38, "len": 0.025, "attack": 0.001, "decay": 200.0, "vol": 0.3}]},
	"thud_4": {"len": 0.7, "loud": 0.21, "squash": 1.6, "kin": 3, "voices": [
		{"wave": "sine", "f0": 150.0, "f1": 45.0, "bend": 19.0, "len": 0.69, "attack": 0.0015, "decay": 7.5, "release": 0.3, "vol": 1.2, "drive": 0.9},
		{"wave": "noise", "f0": 7000.0, "len": 0.35, "attack": 0.001, "decay": 11.0, "vol": 1.4, "lp": 2100.0, "lp1": 320.0},
		{"wave": "modes", "modes": STONE, "f0": 600.0, "high": 2200.0, "grains": 14, "at": 0.03, "to": 0.65, "len": 0.03, "attack": 0.001, "decay": 160.0, "vol": 0.3}]},
	"rush": {"len": 0.3, "loud": 0.12, "squash": 0.6, "kin": 3, "voices": [
		{"wave": "noise", "f0": 20000.0, "len": 0.29, "attack": 0.008, "decay": 12.0, "lp": 7500.0, "lp1": 700.0, "bend": 9.0, "hp": 350.0},
		{"wave": "saw", "f0": 600.0, "f1": 95.0, "bend": 17.0, "len": 0.18, "attack": 0.004, "decay": 15.0, "vol": 0.4, "lp": 1500.0}]},
	"cloth": {"len": 0.15, "loud": 0.028, "kin": 4, "voices": [
		{"wave": "noise", "f0": 16000.0, "grains": 3, "at": 0.0, "to": 0.09, "len": 0.055, "attack": 0.016, "decay": 30.0, "lp": 4200.0, "hp": 1100.0}]},
	"cloth_big": {"len": 0.3, "loud": 0.05, "kin": 4, "voices": [
		{"wave": "noise", "f0": 11000.0, "grains": 4, "at": 0.0, "to": 0.2, "len": 0.09, "attack": 0.02, "decay": 22.0, "lp": 2600.0, "hp": 350.0}]},
	"ratchet": {"len": 0.2, "loud": 0.05, "kin": 3, "voices": [
		{"wave": "modes", "modes": METAL, "f0": 1900.0, "at": 0.0, "len": 0.03, "attack": 0.0005, "decay": 190.0},
		{"wave": "modes", "modes": METAL, "f0": 2020.0, "at": 0.042, "len": 0.03, "attack": 0.0005, "decay": 190.0, "vol": 1.1},
		{"wave": "modes", "modes": METAL, "f0": 2140.0, "at": 0.084, "len": 0.03, "attack": 0.0005, "decay": 190.0, "vol": 1.2},
		{"wave": "modes", "modes": METAL, "f0": 2270.0, "at": 0.126, "len": 0.06, "attack": 0.0005, "decay": 110.0, "vol": 1.5}]},

	# --- things that tell something: they own the middle, 500 to 3000 Hz, where little else is
	"hurt": {"len": 0.36, "loud": 0.18, "squash": 0.8, "kin": 3, "voices": [
		{"wave": "pulse", "f0": 780.0, "f1": 150.0, "bend": 9.0, "duty": 0.5, "duty1": 0.14, "len": 0.33, "decay": 8.0, "lp": 3600.0, "arp": [0, -5], "arp_hz": 45.0},
		{"wave": "noise", "f0": 7000.0, "f1": 1500.0, "len": 0.16, "attack": 0.001, "decay": 24.0, "vol": 0.7, "hp": 250.0}]},
	"fall": {"len": 1.3, "loud": 0.22, "squash": 0.8, "kin": 1, "voices": [
		{"wave": "bell", "f0": 146.8, "len": 1.3, "attack": 0.001, "decay": 3.0, "release": 0.3},
		{"wave": "pulse", "f0": 587.3, "f1": 73.4, "bend": 3.2, "duty": 0.5, "duty1": 0.12, "len": 1.1, "decay": 3.4, "vol": 0.4, "lp": 2400.0, "arp": [0, -3], "arp_hz": 30.0},
		{"wave": "noise", "f0": 6000.0, "f1": 700.0, "bend": 4.0, "len": 0.9, "decay": 5.0, "vol": 0.6, "lp": 2600.0, "lp1": 300.0}]},
	"warn": {"len": 0.3, "loud": 0.14, "kin": 2, "voices": [
		{"wave": "modes", "modes": METAL, "f0": 1174.7, "len": 0.12, "attack": 0.002, "decay": 18.0, "release": 0.03},
		{"wave": "modes", "modes": METAL, "f0": 1568.0, "at": 0.075, "len": 0.22, "attack": 0.002, "decay": 13.0, "vol": 1.2, "release": 0.06}]},
	"grind": {"len": 0.42, "loud": 0.11, "squash": 0.6, "kin": 2, "voices": [
		{"wave": "saw", "f0": 58.0, "f1": 92.0, "bend": 4.0, "len": 0.41, "attack": 0.09, "decay": 1.0, "release": 0.12, "vol": 0.6, "lp": 520.0},
		{"wave": "noise", "f0": 1500.0, "f1": 3200.0, "bend": 4.0, "len": 0.41, "attack": 0.09, "decay": 1.0, "release": 0.12, "lp": 1900.0, "hp": 180.0}]},
	"rubble": {"len": 1.2, "loud": 0.20, "squash": 1.0, "kin": 2, "voices": [
		{"wave": "noise", "f0": 9000.0, "f1": 900.0, "bend": 6.0, "len": 0.8, "attack": 0.002, "decay": 6.5, "vol": 0.8, "lp": 3800.0, "lp1": 350.0},
		{"wave": "modes", "modes": STONE, "f0": 420.0, "high": 1100.0, "grains": 9, "at": 0.02, "to": 0.7, "len": 0.09, "attack": 0.001, "decay": 60.0, "vol": 0.6},
		{"wave": "modes", "modes": STONE, "f0": 900.0, "high": 3000.0, "grains": 24, "at": 0.05, "to": 1.15, "len": 0.03, "attack": 0.001, "decay": 170.0, "vol": 0.35}]},
}


static func kin(id: String) -> int:
	return ALL[id].get("kin", 1)


static func render(id: String, brother: int = 0) -> PackedFloat32Array:
	var part: Dictionary = ALL[id]
	var out := SndChip.silence(part.len, RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + brother * 7919
	for v: Dictionary in part.voices:
		for grain in _strewn(v, rng) if v.has("grains") else [v.duplicate()]:
			grain.seed = rng.randi_range(1, 32767)
			var up := pow(2.0, rng.randf_range(-0.9, 0.9) / 12.0) if brother > 0 else 1.0
			for field: String in ["f0", "f1"]:
				if grain.get(field, 0.0) > 0.0:
					grain[field] *= up
			grain.decay = grain.get("decay", 0.0) * (rng.randf_range(0.9, 1.12) if brother > 0 else 1.0)
			SndTone.voice(out, RATE, grain)
	return SndChip.finish(out, RATE, part.loud, part.get("squash", 0.0))


static func _strewn(v: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(v.grains):
		var way: float = (i + rng.randf()) / v.grains
		var g: Dictionary = v.duplicate()
		g.at = lerpf(v.at, v.to, way * way * 0.5 + way * 0.5)      # thick at first, then single stones
		g.f0 = v.f0 * pow(v.get("high", v.f0) / v.f0, rng.randf())
		if v.has("rise"):
			g.merge({"f1": g.f0 * v.rise, "bend": 40.0}, true)
		g.vol = v.get("vol", 1.0) * rng.randf_range(0.45, 1.0) * (1.0 - 0.75 * way)
		out.append(g)
	return out

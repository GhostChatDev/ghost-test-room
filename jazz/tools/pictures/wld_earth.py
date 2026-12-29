"""The earth under a painted world: its inside, how it darkens with depth, the blocks of old walls and what lies sunk in it. wld_ground lays the turf on top.
    fill(kind, rng) -> [SIDE, SIDE, 5]       depth(kind, rng) -> [DEEP, W, 5]       finds(earth, rng) -> four pictures
"""
import math

import numpy as np
from scipy.ndimage import distance_transform_edt

import wld_brush as b
import wld_built as w
import wld_grow as g
import wld_stone
import wld_stroke


W, HIGH, LINE, SIDE = 2048, 288, 100, 1024
DEEP = 448           # px of the earth strip; under it the last colour goes on
EARTH = {"brown": ["40383f", "5a4b4b", "786250", "967b62", "b89c7a"], "dark": ["33343f", "464650", "5c5a5c", "777168", "97907e"], "clay": ["55423f", "76594c", "9a775c", "bd9672", "dcbb92"], "blue": ["2f3a4a", "42505e", "5a6a70", "78867f", "9ea692"]}


def _earth(rng, shape, colours, pebbles, size, loop_y=False):
    """Earth: soft lumps, a few layers, stones that sit in it, each with its lit head."""
    n = lambda c, o=4, s=(1, 1), k=0.5: b.noise(shape, c, rng, o, s, k, True)
    lump = n(120, 5, (1.8, 1), 0.52)
    gy, gx = np.gradient(b.blur(lump, 3, True))
    l = 0.34 + (gx * 0.8 + gy) * 15 + (n(320, 3) - 0.5) * 0.20
    p = b.Puffs(shape, rng, (-0.55, -0.72), 0.40, loop=True)
    for _ in range(pebbles):
        r = size * rng.uniform(0.35, 1.0) ** 1.5 * 2
        p.put(rng.uniform(0, shape[1]), shape[0] * rng.uniform(0.03, 0.97), r, -0.02, 0.95, rng.uniform(0.50, 0.78), 1.2)
    a = b.smooth(p.a, 0.35, 0.75)
    shade = b.smooth(np.roll(a, (5, 4), (0, 1)) - a, 0, 0.8)
    l = l * (1 - a) + (0.12 + 0.62 * p.t) * a - 0.16 * shade
    tone = 0.16 + 0.56 * l + (n(210, 4, (2, 1)) - 0.5) * 0.24
    rgb = b.ramp(colours, tone)
    rgb = b.mix(rgb, b.ramp(w.STONE["warm"], 0.05 + 0.65 * l), a * 0.62)
    return b.flat(shape, rgb, np.clip(l, 0, 1))


def fill(kind, rng, side=SIDE):
    """The inside of the ground. It has no upper and no lower end, and nothing in it that the eye would find again."""
    if kind == "stone":
        pic = _blocks(rng, (side, side), w.STONE["blue"], 150, 92)
    else:
        pic = _earth(rng, (side, side), EARTH[kind], 46, 15)
    half = side // 2                                                     # the seam between below and above is painted over once
    out = wld_stroke.brushed(pic, wld_stroke.flow_of(wld_stroke.gray(pic), 5, 0.15, True), rng, (20, 11, 6), 0.86, 0.010, 0.035, None, 0.030, loop=True)
    again = np.roll(out, half, 0)
    t = b.smooth(np.abs(np.arange(side) - half).astype(np.float32), 30, 150)[:, None, None]
    other = np.roll(out, (half // 2, 300), (0, 1))
    out = np.roll(again * t + other * (1 - t), -half, 0)
    out[..., 4] = 1.0
    return out


CALM = {"brown": "3a3238", "dark": "2c2f3a", "clay": "4a383a", "blue": "2a3340", "stone": "2e3646"}      # what the depth ends in


def depth(kind, rng):
    """The earth by its depth: a lit lip, a middle with a few large layers that lie slantwise and roots that hang into it, then a calm dark that ends in one colour. Few things in it, so that the eye rests."""
    shape = (DEEP, W)
    x, y = b.grid(shape)
    if kind == "stone":
        pic = _blocks(rng, shape, w.STONE["blue"], 158, 90)
        l, rgb = pic[..., 3] * 0.85, pic[..., :3]
    else:
        c = EARTH[kind]
        wave = (b.line_noise(W, 520, rng, 3, loop=True)[None] - 0.5) * 90
        way = 26 * np.sin(x / W * 2 * math.pi * 2 + 1.0)                                      # the layers lie slantwise, up and down twice in the strip
        level = y + wave + way + (b.noise(shape, 90, rng, 3, (3, 1), loop=True) - 0.5) * 16
        rgb, l = b.ramp(c, np.full(shape, 0.30, np.float32)), np.full(shape, 0.34, np.float32)
        rgb, l = b.ramp(c, np.full(shape, 0.44, np.float32)), np.full(shape, 0.46, np.float32)
        for top, tone, much in ((62, 0.62, 0.9), (112, 0.36, 0.9), (168, 0.55, 0.85), (232, 0.30, 0.9), (292, 0.40, 0.8), (350, 0.22, 1.0)):      # six of them, light and dark by turns, each with a soft light upper edge
            here = b.smooth(level, top, top + 7)
            t = tone + (b.noise(shape, 130, rng, 3, (2.6, 1), loop=True) - 0.5) * 0.18
            rgb = b.mix(rgb, b.ramp(c, t), here * much)
            l = l * (1 - here * 0.8) + here * 0.8 * (0.10 + 0.8 * t)
            l = l + 0.16 * np.exp(-((level - top - 8) / 8.0) ** 2) - 0.15 * np.exp(-((level - top + 7) / 10.0) ** 2)
            grain = b.smooth(b.noise(shape, 15, rng, 3, (7, 1), loop=True), 0.55, 0.75) * here * b.smooth(top + 62 - level, 0, 20)          # each has its own fine lines
            l = l + grain * (0.14 if tone > 0.38 else -0.10)
            rgb = rgb * (1 + grain[..., None] * (0.16 if tone > 0.38 else -0.14))
        lump = b.noise(shape, 70, rng, 4, (1.8, 1), loop=True)
        gy, gx = np.gradient(b.blur(lump, 3, True))
        l = l + (gx * 0.8 + gy) * 5
    pic = b.flat(shape, rgb, np.clip(l, 0, 1))
    lip = 1 - b.smooth(y, 8, 52)
    pic[..., 3] = np.clip(pic[..., 3] * (1 - 0.80 * b.smooth(y, 190, 420)) + 0.18 * lip, 0, 1)
    down = b.smooth(y + (b.noise(shape, 240, rng, 3, loop=True) - 0.5) * 90, 215, DEEP - 26)
    pic[..., :3] = b.mix(pic[..., :3], b.hexa(CALM[kind]), down)
    pic = wld_stroke.brushed(pic, wld_stroke.flow_of(wld_stroke.gray(pic), 5, 0.12, True), rng, (22, 12, 6), 0.86, 0.008, 0.025, None, 0.028, loop=True)
    if kind != "stone":                                                                      # what sits in it is drawn finer than the earth itself
        p = b.Pad(W, DEEP, loop=True)
        for cx in np.linspace(0, W, 9, endpoint=False) + rng.uniform(-70, 70, 9):              # roots that hang along the slope, thin, from the turf into the middle
            for _ in range(int(rng.integers(1, 4))):
                px, long_ = cx + rng.normal(0, 40), rng.uniform(80, 230)
                side = rng.normal(0, 46)
                g.trunk(p, rng, [(px, -8), (px + side * 0.2, long_ * 0.35), (px + side * 0.8, long_ * 0.7), (px + side, long_)], [rng.uniform(6, 12), 7, 4, 1.4], "brown" if kind != "blue" else "blue")
        warm = "warm" if kind != "blue" else "blue"
        for cx in rng.uniform(0, W, 6):                                                          # stones in small families, not strewn
            cy = rng.uniform(70, 280)
            for _ in range(int(rng.integers(2, 6))):
                _pebble(p, rng, (cx + rng.normal(0, 50)) % W, cy + rng.normal(0, 14), rng.uniform(7, 19), warm)
        for px in np.arange(0, W, 11):                                                           # the bed of an old brook: small round stones that follow one layer, thick here, thin there
            if rng.random() < 0.20 + 0.80 * b.smooth(math.sin(px / W * 4 * math.pi + 2) + 0.5 * math.sin(px / W * 10 * math.pi), -0.3, 0.8):
                _pebble(p, rng, px + rng.normal(0, 5), 180 - (wave + way)[0, int(px)] + rng.normal(0, 7), rng.uniform(4, 9), warm)
        _buried(p, rng, W)
        q = wld_stroke.finish(p.get(), rng, (5, 3), 0.028, 0.2, loop=True, r=1.5)
        q[..., 3] *= 0.92 * (1 - 0.80 * b.smooth(y, 170, 390))
        q[..., :3] = b.mix(q[..., :3], pic[..., :3], 0.26 + 0.70 * b.smooth(y, 170, 390))
        q[..., 4] *= 1 - b.smooth(y, DEEP - 110, DEEP - 60)
        pic = b.over(pic, q)
    end = b.smooth(y, DEEP - 54, DEEP - 8)
    pic[..., :3], pic[..., 3], pic[..., 4] = b.mix(pic[..., :3], b.hexa(CALM[kind]), end), pic[..., 3] * (1 - end), 1.0
    return pic


def _pebble(p, rng, x, y, r, stone):
    """A round stone with a shaded foot and a lit head."""
    flat, a = rng.uniform(0.62, 0.86), rng.normal(0, 0.25)
    tone = rng.uniform(-0.08, 0.10)
    f = lambda t: b.ramp(w.STONE[stone], np.float32(np.clip(t + tone, 0, 1)))
    p.oval(x + 1, y + r * 0.16, a, r * 1.10, r * flat * 1.12, "2c262e", 0.05)
    p.oval(x, y, a, r, r * flat, f(0.30), 0.32)
    p.oval(x - r * 0.12, y - r * flat * 0.18, a, r * 0.78, r * flat * 0.70, f(0.54), 0.58)
    p.oval(x - r * 0.24, y - r * flat * 0.36, a, r * 0.42, r * flat * 0.30, f(0.82), 0.86)


def _buried(p, rng, wide):
    """Small things strewn through the earth, quiet ones: snail shells, a nut, bulbs, a worm, a few bright grains."""
    for px in np.linspace(0, wide, 13, endpoint=False) + rng.uniform(-60, 60, 13):
        y, kind = rng.uniform(46, 250), int(rng.integers(0, 5))
        if kind == 0:                                                                         # a shell
            r = rng.uniform(9, 14)
            for k, (c, t) in enumerate((("8a6a5a", 0.35), ("c9a988", 0.62), ("8a6a5a", 0.40), ("e2cba6", 0.78))):
                p.oval(px - k * 0.8, y - k * 0.5, 0.2, r * (1 - k * 0.23), r * 0.88 * (1 - k * 0.23), c, t)
        elif kind == 1:                                                                       # a worm
            q = b.curve([(px - 26, y), (px - 10, y - 7), (px + 6, y + 5), (px + 24, y - 3)], 6)
            p.limb(q, 5.5, "8f5b58", 0.45)
            p.limb(q - (0, 1.4), 1.8, "d09a8c", 0.75)
        elif kind == 2:                                                                       # a bulb with its thread roots
            p.oval(px, y, 0, 10, 12, "8a5a48", 0.4)
            p.oval(px - 2.5, y - 2, 0, 5.5, 8, "d0a274", 0.7)
            for d in (-6, 0, 6):
                p.limb([(px + d * 0.4, y + 10), (px + d, y + 24)], 1.5, "b89a78", 0.5)
        elif kind == 3:                                                                       # a nut in its small den
            p.oval(px, y, 0, 19, 11, "2f2830", 0.05)
            p.oval(px - 4, y + 3, 0.3, 6.5, 5, "a5713f", 0.6)
            p.oval(px + 7, y + 4, -0.2, 6, 4.6, "8a5a38", 0.5)
        else:                                                                                 # bright grains
            for _ in range(7):
                p.oval(px + rng.normal(0, 24), y + rng.normal(0, 8), 0, rng.uniform(1.4, 3.0), rng.uniform(1.2, 2.4), "e6d3a8", 0.8)


def finds(earth, rng):
    """What the earth holds: seven larger things, half sunk. The game sets one down every now and then, never the same twice in a row."""
    out = []
    for k in range(7):
        W_, H_ = 260, 210
        p = b.Pad(W_, H_)
        x, y = b.grid((H_, W_))
        pic = np.zeros((H_, W_, 5), np.float32)
        if k == 0:                                                                            # posts of an old jetty
            for px, top, lean in ((96, 34, 10), (150, 62, -5)):
                w.post(p, rng, px, top, 190, 27, w.WOOD["brown"], 0.42, 0.5, lean)
            w.boards(p, rng, [(60, 92), (206, 74), (208, 92), (62, 111)], w.WOOD["brown"], 0.4, 2, upright=False)
        elif k == 1:                                                                          # a knot of roots round a stone
            pic = wld_stone.lay(pic, wld_stone.rock(rng, 130, 92, "gray", 0.0), 132, 158)
            for a, thick, far in ((-1.0, 9, 1.0), (-0.45, 15, 0.8), (0.35, 7, 0.55), (1.05, 11, 1.1)):       # they come from one side, thick and thin, and part round it
                g.trunk(p, rng, [(96 + a * 14, 4), (112 + a * 66, 62 + 20 * abs(a)), (126 + a * 86, 126 + rng.normal(0, 9)), (130 + a * 100 * far, 150 + 44 * far)], [thick, thick * 0.8, thick * 0.5, 1.5], "brown")
        elif k == 2:                                                                          # the corner of a sunken wall
            w.courses(p, rng, [(40, 66), (200, 44), (212, 168), (52, 184)], w.STONE["warm" if earth != "blue" else "blue"], 0.42, 3, 4)
        elif k == 4:                                                                          # a mole sleeps in its den, on leaves
            p.shape(b.curve([(34, 118), (60, 66), (128, 50), (202, 70), (228, 122), (196, 152), (70, 154), (34, 118)], 6), "2a222c", 0.02)
            for _ in range(26):
                p.leaf(rng.uniform(62, 204), 146 + rng.normal(0, 4), rng.normal(0, 0.4), 24, 9, ("b98a4a", "8f5f3c", "d6ae66")[int(rng.integers(0, 3))], rng.uniform(0.4, 0.8))
            p.oval(132, 118, 0, 50, 30, "57505e", 0.35)
            p.oval(124, 108, 0, 38, 18, "8c8290", 0.72)
            p.oval(180, 128, 0.25, 21, 13, "57505e", 0.45)
            p.oval(200, 134, 0.2, 7, 5, "d98f88", 0.8)
            p.limb([(178, 122), (183, 125), (188, 123)], 2.0, "1d1822", 0.1)
            for d in (0, 7, 14):
                p.limb([(160 + d, 142), (168 + d, 146)], 4, "e0a698", 0.7)
        elif k == 5:                                                                          # a jug that broke, a few coins ran out
            p.shape(b.curve([(82, 60), (118, 58), (128, 82), (152, 108), (140, 154), (92, 162), (62, 128), (68, 92), (82, 60)], 6), "8a4f3c", 0.35)
            p.shape(b.curve([(84, 66), (100, 64), (104, 88), (106, 130), (84, 146), (70, 124), (74, 94), (84, 66)], 6), "c98256", 0.75)
            p.limb([(78, 60), (122, 57)], 9, "a86446", 0.6)
            p.shape([(128, 96), (152, 108), (143, 146), (120, 132), (133, 118)], "2a2028", 0.05)
            for px, py in ((158, 150), (172, 158), (187, 152), (150, 161), (202, 161)):
                p.oval(px, py, 0.1, 8.5, 5, "8a6430", 0.4)
                p.oval(px - 1, py - 1.4, 0.1, 7, 3.6, "f0cb62", 0.95)
        elif k == 6:                                                                          # a great snail of stone, from when all this was sea
            stone = ["4a4240", "85756a", "c9b596"]
            p.oval(130, 104, 0, 72, 66, b.ramp(stone, np.float32(0.20)), 0.16)                                  # a whole, solid body first, then its turns with a bright back and a dark furrow
            for i, a in enumerate(np.linspace(0.4 * math.pi, 5.4 * math.pi, 120)[::-1]):
                r = 6 + 3.55 * a
                t = float(np.clip(0.52 - 0.34 * math.sin(a) - 0.24 * math.cos(a), 0.04, 1))
                at, half = (130 + math.cos(a) * r, 104 + math.sin(a) * r * 0.92), 6 + r * 0.15
                p.oval(at[0], at[1], a, half * 1.05, half * 0.9, b.ramp(stone, np.float32(t * 0.55)), t * 0.5)
                p.oval(at[0] - half * 0.16, at[1] - half * 0.22, a, half * 0.62, half * 0.7, b.ramp(stone, np.float32(t)), t)
                if i % 5 == 0:                                                                                 # its ribs
                    p.limb([(at[0] - math.cos(a) * half * 0.8, at[1] - math.sin(a) * half * 0.8), (at[0] + math.cos(a) * half * 0.8, at[1] + math.sin(a) * half * 0.8)], 1.8, b.ramp(stone, np.float32(t * 0.45)), t * 0.4)
        else:                                                                                 # a row of flat stones, a path of long ago
            for u in range(6):
                small = wld_stone.rock(rng, rng.uniform(42, 66), rng.uniform(26, 38), "gray", 0.0)
                pic = wld_stone.lay(pic, small, 30 + u * 40, 118 + 14 * math.sin(u * 1.1) + rng.normal(0, 4))
        pic = b.over(pic, p.get())
        solid = b.smooth(pic[..., 4], 0.25, 0.7)
        inside = distance_transform_edt(np.pad(solid > 0.5, 1))[1:-1, 1:-1].astype(np.float32)                 # px from its rim inward: also a wall that was cut straight goes over into the earth, torn, within 40 px
        wild = b.noise((H_, W_), 46, rng, 5) - 0.5
        rim = np.minimum(inside, np.minimum(np.minimum(x, W_ - 1 - x), np.minimum(y, H_ - 1 - y))) if k in (2, 4) else np.minimum(np.minimum(x, W_ - 1 - x), np.minimum(y, H_ - 1 - y)) * 0.7
        gone = b.smooth(rim + wild * 46, 2, 40)
        if k == 6:                                                                                             # half sunk: its lower third is still in the ground
            gone = gone * b.smooth(150 + wild * 60 - y, 0, 30)
        pic[..., 4] = b.blur(pic[..., 4], 0.6) * gone * 0.97
        pic[..., :3] = b.mix(pic[..., :3], b.ramp(EARTH[earth], 0.10 + 0.55 * pic[..., 3]), 0.55 if k < 4 else 0.18)
        pic[..., 3] *= 0.72 if k < 4 else 0.86
        out.append(wld_stroke.finish(pic, rng, (8, 5, 3), 0.03, 0.1))
    return out


def _blocks(rng, shape, colours, wide, high, leaf="blue"):
    """Old masonry: large blocks in rows, worn round, some sunk."""
    x, y = b.grid(shape)
    rows = max(1, round(shape[0] / high))
    cols = max(1, round(shape[1] / wide))
    n = lambda c, o=4: b.noise(shape, c, rng, o, loop=True) - 0.5
    v = (y + n(90) * 16) / (shape[0] / rows)
    row = np.floor(v)
    u = (x + n(90) * 18) / (shape[1] / cols) + np.mod(row * 0.38, 1.0)
    c = np.floor(u)
    own = np.mod(np.sin(np.mod(c, cols) * 127.1 + np.mod(row, rows) * 311.7) * 43758.5453, 1.0)
    fu, fv = np.mod(u, 1) * wide, np.mod(v, 1) * high
    left, top = np.minimum(fu, wide - fu), np.minimum(fv, high - fv)
    gap = np.minimum(left, top) + n(24, 3) * 7
    l = 0.40 + (own - 0.5) * 0.22 + 0.24 * b.smooth(11 - fv, 0, 9) + 0.16 * b.smooth(10 - fu, 0, 8) - 0.22 * b.smooth(fv - high + 15, 0, 13) - 0.12 * b.smooth(fu - wide + 13, 0, 11)
    l = l + n(70, 5) * 0.42 - 0.40 * b.smooth(5.0 - gap, 0, 4)
    rgb = b.ramp(colours, 0.10 + 0.62 * l + (own - 0.5) * 0.12)
    wet = b.smooth(n(170, 5) + 0.5, 0.60, 0.74)
    rgb = b.mix(rgb, b.mix(b.ramp(g.LEAF[leaf], l * 0.8), b.ramp(colours, l * 0.8), 0.4), wet * 0.50)
    return b.flat(shape, rgb, np.clip(l, 0, 1))

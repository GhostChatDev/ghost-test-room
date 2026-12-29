"""One small page with what hangs and what lives in a painted world: lampions, flags, bunches of flowers and washing for the strings between roofs; a cat, ducks, frogs, dragonflies, butterflies, a kite, a heron.
The game hangs them up and moves them (kit/world/wld_strings.gd, wld_small.gd).

    page(rng) -> (picture [512, 1024, 5], {name: [x, y, wide, high, hold x, hold y]})         hold: where it hangs or stands, px in its own box
"""
import math

import numpy as np

import wld_brush as b
import wld_built as w
import wld_home as m
import wld_stroke

CELL = 128


class _Clean:
    """The pad with clean forms: here dab is an oval by its half axes, leaf a petal with a point at each end."""

    def __init__(self, pad):
        self.shape, self.limb, self.oval, self.get = pad.shape, pad.limb, pad.oval, pad.get

    def dab(self, x, y, angle, long_, wide, colour, light, rng=None):
        self.oval(x, y, angle, long_, wide, colour, light)

    def leaf(self, x, y, angle, long_, wide, colour, light):
        a = np.linspace(-1, 1, 14)
        u, v = np.concatenate([a, a[::-1]]) * long_ * 0.5, np.concatenate([1 - a * a, a * a - 1]) * wide * 0.5
        self.shape(np.stack([x + u * math.cos(angle) - v * math.sin(angle), y + u * math.sin(angle) + v * math.cos(angle)], 1), colour, light)


NAMES = ("lampion_red", "lampion_gold", "lampion_long", "lampion_blue", "flag_red", "flag_gold", "flag_blue", "flag_cream",
         "bunch", "bunch_small", "shirt", "sheet", "trousers", "socks", "scarf", "net",
         "cat", "cat_lies", "cat_tail", "duck", "frog", "snail", "kite", "heron",
         "dragonfly", "dragon_wing", "wings", "bird", "bird_wing", "fish", "mouse", "hen")
WINGS = {"wing_gold": (0, 0), "wing_blue": (64, 0), "wing_white": (0, 64)}          # three small ones share the box "wings": they are painted as large as they are seen, or their edges would be stairs


def _cloth(p, rng, points, colour, folds=5, light=0.62):
    """A piece of cloth that hangs: folds from above, lit on their left."""
    q = np.asarray(points, float)
    p.shape(q, m.shade_of(colour, light), light)
    x0, x1, y0, y1 = q[:, 0].min(), q[:, 0].max(), q[:, 1].min(), q[:, 1].max()
    inside = lambda x, y: _in(q, x, y)
    for k in range(folds):
        x = x0 + (x1 - x0) * (k + rng.uniform(0.3, 0.7)) / folds
        for d, t in ((0, light - 0.22), (-(x1 - x0) * 0.05, light + 0.18)):
            line = [(x + d + math.sin(v * 3 + k) * 2.5, y0 + (y1 - y0) * v) for v in np.linspace(0.05, 0.96, 12)]
            line = [z for z in line if inside(*z)]
            if len(line) > 2:
                p.limb(line, np.linspace(1.0, (x1 - x0) * 0.055, len(line)), m.shade_of(colour, t), min(max(t, 0), 1))


def _in(q, x, y):
    n, hit = len(q), False
    for i in range(n):
        (xa, ya), (xc, yc) = q[i], q[(i + 1) % n]
        if (ya > y) != (yc > y) and x < (xc - xa) * (y - ya) / (yc - ya) + xa:
            hit = not hit
    return hit


def _lampion(p, rng, x, y, r, tall, colour):
    """Paper on hoops, a lid, a tassel; it is lighter in its middle, as paper is with the sun in it."""
    c = b.hexa(colour)
    a = np.linspace(0, 2 * math.pi, 30)
    top = y + 12
    cy = top + tall
    p.limb([(x, y), (x, top)], 2.2, "3a2e38", 0.3)
    p.shape(np.stack([x + np.cos(a) * r, cy + np.sin(a) * tall], 1), np.clip(c * 0.62, 0, 1), 0.28)
    for k, t in ((0.84, 0.50), (0.62, 0.68), (0.36, 0.86)):
        p.dab(x - r * 0.16 * (1 - k) * 2, cy - tall * 0.12, 0, r * k, tall * k * 0.98, np.clip(b.mix(c, b.hexa("fff0c0"), (t - 0.4) * 0.75), 0, 1), t, rng)
    for v in np.linspace(-0.78, 0.78, 7):
        half = r * math.sqrt(1 - v * v)
        p.limb([(x + u * half, cy + v * tall + (1 - u * u) * 2.6) for u in np.linspace(-1, 1, 9)], 1.5, np.clip(c * 0.55, 0, 1), 0.25)
    for v, k in ((-1.0, 0.42), (0.98, 0.36)):
        p.limb([(x - r * k, cy + v * tall), (x + r * k, cy + v * tall)], 6, "4a3a40", 0.35)
        p.limb([(x - r * k, cy + v * tall - 1.5), (x + r * k * 0.4, cy + v * tall - 1.5)], 2, "c9a064", 0.8)
    for d in (-3, 0, 3):
        p.limb([(x + d * 0.4, cy + tall + 3), (x + d, cy + tall + 19)], 2.0, np.clip(c * 0.9, 0, 1), 0.55)


def _bunch(p, rng, x, y, r):
    for _ in range(int(r * 1.6)):
        t = rng.uniform(0.15, 0.8)
        a, d = rng.uniform(0, 6.3), rng.random() ** 0.6
        p.leaf(x + math.cos(a) * d * r, y + r * 0.8 + math.sin(a) * d * r * 0.8, a, r * 0.40, r * 0.16, b.ramp(["41644c", "6f8a48", "b2b458"], np.float32(t)), t)
    for _ in range(int(r * 0.75)):
        a, d, t = rng.uniform(0, 6.3), rng.random() ** 0.5 * 0.85, rng.uniform(0.5, 1.0)
        c = ("e78a35", "f2c34a", "d9553f", "f4e6c6")[int(rng.integers(0, 4))]
        px, py = x + math.cos(a) * d * r, y + r * 0.8 + math.sin(a) * d * r * 0.7
        for k in range(6):
            p.dab(px + math.cos(k * 1.05) * 4, py + math.sin(k * 1.05) * 3.6, k * 1.05, 5, 3.4, m.shade_of(c, t), t, rng)
        p.dab(px, py, 0, 3.4, 3.2, "8a5a2c", 0.5, rng)


FUR = ["2c2734", "4d4250", "8a6e62", "c99f78"]


def _cat(p, rng, x, y, lies):
    f = lambda t: b.ramp(FUR, np.float32(np.clip(t * 0.9, 0, 1)))
    if lies:
        p.dab(x, y - 17, 0, 40, 18, f(0.30), 0.22, rng)
        p.dab(x - 5, y - 20, 0, 34, 13, f(0.52), 0.55, rng)
        p.dab(x - 10, y - 25, 0, 22, 7, f(0.85), 0.88, rng)
        hx, hy = x + 32, y - 22
        p.limb([(x + 20, y - 5), (x + 44, y - 4)], 8, f(0.45), 0.45)
    else:
        p.shape(b.curve([(x - 23, y), (x - 25, y - 22), (x - 10, y - 44), (x + 6, y - 58), (x + 17, y - 46), (x + 13, y - 22), (x + 19, y)], 6), f(0.28), 0.22)
        for q, r, t in (((x - 9, y - 20), (15, 19), 0.50), ((x - 5, y - 40), (10, 14), 0.62), ((x - 13, y - 26), (6, 13), 0.88)):
            p.dab(q[0], q[1], 0.15, r[0], r[1], f(t), t, rng)
        p.limb([(x + 11, y - 36), (x + 13, y - 3)], 8.5, f(0.40), 0.42)
        p.limb([(x + 9, y - 34), (x + 10.5, y - 4)], 2.6, f(0.9), 0.85)
        hx, hy = x + 13, y - 66
    p.dab(hx, hy, 0, 14.5, 12.5, f(0.32), 0.28, rng)
    p.dab(hx - 3, hy - 3, 0, 11, 8.5, f(0.60), 0.62, rng)
    for s, t in ((-1, 0.75), (1, 0.35)):
        p.shape([(hx + s * 13, hy - 5), (hx + s * 10.5, hy - 22), (hx + s * 2.5, hy - 11)], f(t), t)
        p.shape([(hx + s * 10.5, hy - 8), (hx + s * 9.4, hy - 16), (hx + s * 5, hy - 10)], "b77a78", 0.5)
    for s in (-1, 1):
        if lies:
            p.limb([(hx + 3 + s * 6 - 3, hy), (hx + 3 + s * 6, hy + 1.8), (hx + 3 + s * 6 + 3, hy)], 1.7, "1b1622", 0.1)
        else:
            p.dab(hx + 3 + s * 5.6, hy, 0, 3.1, 3.3, "f0d060", 0.95, rng)
            p.limb([(hx + 3 + s * 5.6, hy - 2.4), (hx + 3 + s * 5.6, hy + 2.4)], 1.5, "1b1622", 0.1)
    p.dab(hx + 4, hy + 5, 0, 4.6, 3.2, "e9d9c0", 0.8, rng)
    p.shape([(hx + 2.5, hy + 3), (hx + 6, hy + 3), (hx + 4.2, hy + 5.2)], "b0605c", 0.6)


def _wing(p, rng, x, y, colours, size):
    """The right wing of a butterfly, spread; it holds at its left."""
    for (a, l, wd), t in zip(((-0.70, 1.0, 0.80), (0.55, 0.78, 0.74)), (0.75, 0.55)):
        q = (x + math.cos(a) * size * l * 0.5, y + math.sin(a) * size * l * 0.5)
        p.leaf(q[0], q[1], a, size * l * 1.02, size * wd, colours[0], 0.25)
        p.leaf(q[0], q[1], a, size * l * 0.86, size * wd * 0.78, colours[1], t)
        p.leaf(q[0] - math.cos(a) * size * 0.08, q[1] - math.sin(a) * size * 0.08, a, size * l * 0.52, size * wd * 0.44, colours[2], min(1, t + 0.2))
        p.dab(x + math.cos(a) * size * l * 0.86, y + math.sin(a) * size * l * 0.86, 0, size * 0.045, size * 0.045, "fff4dc", 0.95, rng)


def _draw(p, rng, name, x, y):
    """-> hold"""
    mid, foot, top = x + 64, y + 122, y + 6
    if name.startswith("lampion"):
        c, r, t = {"red": ("d8452f", 31, 30), "gold": ("eba83c", 34, 27), "long": ("e8763a", 22, 38), "blue": ("4f8fa8", 28, 28)}[name[8:]]
        _lampion(p, rng, mid, top, r, t, c)
        return 64, 6
    if name.startswith("flag"):
        c = {"red": "c8483a", "gold": "e6ae45", "blue": "3f8390", "cream": "efe2c2"}[name[5:]]
        _cloth(p, rng, [(mid - 25, top), (mid + 25, top), (mid + 3, top + 62), (mid - 2, top + 62)], c, 3)
        return 64, 6
    if name.startswith("bunch"):
        _bunch(p, rng, mid, top, 30 if name == "bunch" else 19)
        return 64, 6
    cloth = {"shirt": ([(-40, 0), (-18, 0), (-9, 9), (9, 9), (18, 0), (40, 0), (54, 40), (37, 47), (28, 30), (31, 96), (-31, 96), (-28, 30), (-37, 47), (-54, 40)], "f0e8d4", 5), "sheet": ([(-56, 0), (56, 0), (52, 108), (18, 113), (-15, 107), (-54, 112)], "dfe6e2", 7),
             "trousers": ([(-24, 0), (24, 0), (31, 98), (7, 100), (0, 34), (-8, 100), (-31, 97)], "5f7f92", 4), "scarf": ([(-13, 0), (13, 0), (17, 100), (4, 108), (-13, 100)], "c4573f", 3)}
    if name in cloth:
        q, c, n = cloth[name]
        _cloth(p, rng, [(mid + a, top + d) for a, d in q], c, n)
        if name == "scarf":
            for v in (30, 62):
                p.limb([(mid - 14, top + v), (mid + 15, top + v + 2)], 7, "eed8a6", 0.75)
        for d in ((-0.7, 0.7) if name != "scarf" else (0,)):
            k = {"sheet": 48, "shirt": 30, "trousers": 20, "scarf": 0}[name]
            p.limb([(mid + d * k, top - 5), (mid + d * k, top + 8)], 3.4, "b88a58", 0.7)
        return 64, 6
    if name == "socks":
        for d, c in ((-24, "d9a441"), (10, "d9a441")):
            _cloth(p, rng, [(mid + d - 8, top), (mid + d + 9, top), (mid + d + 9, top + 36), (mid + d + 23, top + 45), (mid + d + 19, top + 55), (mid + d - 4, top + 51), (mid + d - 8, top + 38)], c, 2)
            p.limb([(mid + d - 8, top + 11), (mid + d + 9, top + 11)], 5, "8a3f3a", 0.5)
        return 64, 6
    if name == "net":
        for i in range(-6, 7):
            for s in (-1, 1):
                p.limb(b.curve([(mid + i * 9, top), (mid + i * 8 + s * 9, top + 45), (mid + i * 6 + s * 2, top + 92 - abs(i) * 5)], 6), 1.6, b.ramp(["5f6a70", "a5aa9c", "d8d4b4"], np.float32(rng.random())), rng.random())
        return 64, 6
    if name in ("cat", "cat_lies"):
        _cat(p, rng, mid - (6 if name == "cat" else 12), foot, name != "cat")
        return (58, 122) if name == "cat" else (52, 122)
    if name == "cat_tail":                                                                      # it holds at its left end, the game bends it
        long_ = np.linspace(0, 1, 25)
        p.limb([(x + 8 + 104 * u, y + 64) for u in long_], np.interp(long_, (0, 0.75, 1), (15, 13, 6)), b.ramp(FUR, np.float32(0.36)), 0.32)
        p.limb([(x + 8 + 98 * u, y + 61.5) for u in long_], np.interp(long_, (0, 0.75, 1), (5, 4.4, 2)), b.ramp(FUR, np.float32(0.80)), 0.74)
        return 8, 64
    if name == "duck":
        p.shape(b.curve([(mid - 46, foot - 22), (mid - 26, foot - 12), (mid + 4, foot - 2), (mid + 27, foot - 9), (mid + 30, foot - 25), (mid + 8, foot - 30), (mid - 20, foot - 28), (mid - 46, foot - 33)], 5), "6a5a58", 0.25)
        p.dab(mid - 6, foot - 20, -0.05, 27, 11, "9a7e66", 0.55, rng)
        p.dab(mid - 12, foot - 25, -0.1, 18, 5.5, "d8c09c", 0.85, rng)
        p.leaf(mid - 13, foot - 17, 0.15, 42, 13, "4f6f86", 0.5)
        p.limb([(mid + 22, foot - 22), (mid + 25, foot - 42)], 12, "2f5d52", 0.4)
        p.dab(mid + 28, foot - 48, 0, 12, 10, "2f5d52", 0.4, rng)
        p.dab(mid + 25, foot - 51, 0, 8, 5.5, "6fa07c", 0.85, rng)
        p.limb([(mid + 20, foot - 31), (mid + 31, foot - 30)], 3.2, "f0e8d8", 0.9)
        p.shape([(mid + 38, foot - 51), (mid + 55, foot - 45), (mid + 38, foot - 42)], "dd9d3e", 0.75)
        p.dab(mid + 32, foot - 50, 0, 2.3, 2.3, "14131c", 0.1, rng)
        return 64, 116
    if name == "frog":
        c = ["2f4d3a", "56803f", "93b04e", "d5dc86"]
        f = lambda t: b.ramp(c, np.float32(t))
        for s, t in ((-1, 0.45), (1, 0.25)):
            p.dab(mid + s * 21, foot - 10, s * -0.5, 15, 9, f(t), t, rng)
            p.limb([(mid + s * 22, foot - 4), (mid + s * 37, foot - 1)], 5, f(t + 0.1), t)
        p.dab(mid, foot - 19, 0, 25, 17, f(0.35), 0.3, rng)
        p.dab(mid - 4, foot - 24, 0, 19, 11, f(0.70), 0.68, rng)
        p.dab(mid, foot - 9, 0, 16, 7, "dfe0ae", 0.7, rng)
        for s in (-1, 1):
            p.dab(mid + s * 12, foot - 36, 0, 8, 7.5, f(0.6), 0.6, rng)
            p.dab(mid + s * 12, foot - 37, 0, 5.4, 5.4, "f4dd7a", 0.95, rng)
            p.dab(mid + s * 12 + 1, foot - 37, 0, 2.6, 3.4, "17141c", 0.1, rng)
        p.limb(b.curve([(mid - 15, foot - 23), (mid, foot - 17), (mid + 15, foot - 23)], 6), 1.8, "2a3a30", 0.15)
        return 64, 122
    if name == "snail":
        p.limb(b.curve([(mid - 30, foot - 2), (mid, foot - 5), (mid + 26, foot - 6), (mid + 34, foot - 17)], 8), 9, "b59a7a", 0.6)
        for d in (0, 7):
            p.limb([(mid + 33 + d * 0.4, foot - 20), (mid + 35 + d, foot - 32)], 2, "b59a7a", 0.7)
        for k, (cc, t) in enumerate((("5a3c3a", 0.2), ("a5673f", 0.55), ("d99c5c", 0.8), ("7a4a3c", 0.35), ("e6b878", 0.85))):
            p.dab(mid - 3 - k, foot - 20 - k * 0.6, 0, 20 - k * 4, 18 - k * 3.7, cc, t, rng)
        return 64, 122
    if name == "kite":
        cx, cy = mid, y + 52
        for q, c, t in ((((0, -44), (-32, -6), (0, -6)), "d9553f", 0.75), (((0, -44), (32, -6), (0, -6)), "eab04a", 0.55), (((-32, -6), (0, 46), (0, -6)), "eab04a", 0.8), (((32, -6), (0, 46), (0, -6)), "d9553f", 0.35)):
            p.shape([(cx + a, cy + d) for a, d in q], m.shade_of(c, t), t)
        p.limb([(cx, cy - 44), (cx, cy + 46)], 2.2, "5a4038", 0.3)
        p.limb([(cx - 32, cy - 6), (cx + 32, cy - 6)], 2.2, "5a4038", 0.3)
        return 64, 98
    if name == "heron":
        p.limb(b.curve([(mid - 4, foot - 48), (mid - 2, foot - 24), (mid - 5, foot)], 5), 2.8, "6a5a48", 0.4)
        p.limb([(mid + 5, foot - 48), (mid + 15, foot - 30), (mid + 4, foot - 26)], 2.8, "6a5a48", 0.5)
        p.leaf(mid - 6, foot - 58, -0.42, 62, 27, "5a6b80", 0.3)
        p.leaf(mid - 8, foot - 62, -0.42, 50, 17, "94a7b4", 0.65)
        p.leaf(mid - 14, foot - 60, -0.30, 40, 7, "dfe6e4", 0.9)
        neck = b.curve([(mid + 12, foot - 70), (mid + 25, foot - 82), (mid + 11, foot - 94), (mid + 17, foot - 108)], 8)
        p.limb(neck, 7, "8fa0ac", 0.45)
        p.limb(neck - (1.6, 0), 2.6, "eef0ea", 0.9)
        p.dab(mid + 20, foot - 110, 0, 8, 5.4, "e8ebe4", 0.85, rng)
        p.limb([(mid + 14, foot - 113), (mid - 3, foot - 108)], 2.6, "2c3444", 0.2)
        p.shape([(mid + 26, foot - 113), (mid + 52, foot - 106), (mid + 26, foot - 107)], "d8a148", 0.7)
        p.dab(mid + 22, foot - 111, 0, 1.8, 1.8, "14131c", 0.1, rng)
        return 62, 122
    if name == "dragonfly":
        p.limb([(x + 12, y + 65), (x + 78, y + 63)], 5, "26606a", 0.4)
        for i in range(8):
            p.limb([(x + 15 + i * 8, y + 63), (x + 19 + i * 8, y + 63)], 3.4, "6fd0c4", 0.9)
        p.dab(x + 86, y + 62, 0, 13, 7.6, "2f7a80", 0.5, rng)
        p.dab(x + 84, y + 59, 0, 8, 3.4, "9fe6d4", 0.95, rng)
        p.dab(x + 101, y + 62, 0, 6, 6, "8a3f4a", 0.6, rng)
        return 86, 62
    if name == "dragon_wing":
        p.leaf(x + 64, y + 64, 0, 104, 19, "9fc6cc", 0.7)
        p.leaf(x + 64, y + 62, 0, 88, 9, "e4f4f0", 0.95)
        p.limb([(x + 12, y + 62), (x + 112, y + 58)], 1.6, "4f7f88", 0.5)
        return 12, 64
    if name == "wings":
        for (dx, dy), c in zip(WINGS.values(), (("5a3230", "d9772f", "f6bf56"), ("2c3a62", "4a84b4", "a5d6de"), ("8d8a80", "ece4cc", "fffaf0"))):
            _wing(p, rng, x + dx + 8, y + dy + 33, c, 38)
        return 8, 33
    if name == "bird":                                                                          # a small marsh bird from the side: back, wing, breast in the light, an eye
        f = lambda t: b.ramp(["2a2834", "4b4656", "8a7a78", "c9b49c"], np.float32(t))
        p.shape(b.curve([(mid - 52, foot - 38), (mid - 26, foot - 40), (mid + 4, foot - 48), (mid + 26, foot - 40), (mid + 26, foot - 22), (mid + 6, foot - 12), (mid - 16, foot - 18), (mid - 32, foot - 30)], 6), f(0.18), 0.22)
        p.dab(mid + 12, foot - 24, 0.35, 17, 11, "b87a52", 0.62, rng)
        p.dab(mid + 15, foot - 28, 0.35, 11, 6, "e2b283", 0.85, rng)
        p.leaf(mid - 12, foot - 34, 0.10, 56, 19, f(0.34), 0.40)
        p.leaf(mid - 9, foot - 37, 0.08, 42, 8, f(0.80), 0.78)
        p.dab(mid + 27, foot - 50, 0, 14, 12.5, f(0.22), 0.28, rng)
        p.dab(mid + 24, foot - 54, 0, 9, 6, f(0.66), 0.70, rng)
        p.shape([(mid + 38, foot - 55), (mid + 57, foot - 48), (mid + 38, foot - 45)], "d8a052", 0.75)
        p.dab(mid + 31, foot - 52, 0, 2.6, 2.6, "f4e8d0", 0.95, rng)
        p.dab(mid + 31.6, foot - 52, 0, 1.6, 1.6, "14131c", 0.1, rng)
        for d in (-1, 9):
            p.limb([(mid + d, foot - 14), (mid + d + 1, foot - 1), (mid + d + 8, foot)], 3.0, "8a6a48", 0.5)
        return 64, 122
    if name == "bird_wing":                                                                     # it holds at its right end and beats
        for k, (dx, dy, cc, t) in enumerate(((-88, -28, "2a2834", 0.2), (-86, -14, "3c3846", 0.3), (-74, 0, "4b4656", 0.4), (-56, 10, "5c5664", 0.5))):
            p.leaf(x + 108 + dx / 2, y + 74 + dy / 2, math.atan2(dy, dx), math.hypot(dx, dy) + 14, 22 - k * 2, cc, t)
        p.leaf(x + 80, y + 66, math.atan2(-16, -66), 60, 10, "a08c84", 0.8)
        return 108, 74
    if name == "fish":
        p.leaf(mid, y + 64, 0.0, 88, 34, "4f6a7c", 0.35)
        p.leaf(mid - 2, y + 60, 0.0, 74, 16, "a9bfc2", 0.8)
        p.leaf(mid, y + 71, 0.0, 66, 10, "e9e2cc", 0.85)
        p.shape([(mid - 36, y + 64), (mid - 58, y + 46), (mid - 52, y + 66), (mid - 57, y + 83)], "5f7c8a", 0.5)
        p.dab(mid + 29, y + 61, 0, 3.4, 3.4, "16161e", 0.1, rng)
        return 64, 64
    if name == "mouse":
        p.dab(mid, foot - 13, 0, 24, 13, "6a5650", 0.35, rng)
        p.dab(mid - 4, foot - 17, 0, 18, 7, "ab8f7c", 0.75, rng)
        p.dab(mid + 23, foot - 14, 0.2, 13, 8.5, "8a7266", 0.55, rng)
        p.dab(mid + 15, foot - 24, 0, 6.4, 6.8, "d09c94", 0.7, rng)
        p.dab(mid + 27, foot - 16, 0, 2, 2, "14131c", 0.1, rng)
        p.limb(b.curve([(mid - 22, foot - 10), (mid - 40, foot - 4), (mid - 54, foot - 16)], 8), 2.8, "c08c84", 0.6)
        return 64, 122
    p.shape(b.curve([(mid - 38, foot - 52), (mid - 26, foot - 20), (mid + 2, foot - 11), (mid + 22, foot - 24), (mid + 26, foot - 52), (mid + 6, foot - 38), (mid - 18, foot - 36)], 5), "8a4a38", 0.35)       # hen
    p.dab(mid - 4, foot - 28, 0, 23, 13, "b8693f", 0.62, rng)
    p.leaf(mid - 8, foot - 27, 0.2, 36, 15, "e0a060", 0.85)
    for d in (0, 1, 2):
        p.leaf(mid - 36 + d * 4, foot - 50 - d * 3, -1.1 + d * 0.2, 30, 8, ("3a4a50", "6a3a38", "a5583c")[d], 0.4 + 0.15 * d)
    p.dab(mid + 23, foot - 56, 0, 9.5, 10, "b8693f", 0.6, rng)
    p.shape([(mid + 16, foot - 63), (mid + 18, foot - 75), (mid + 23, foot - 68), (mid + 27, foot - 75), (mid + 30, foot - 62)], "cc3a34", 0.75)
    p.shape([(mid + 31, foot - 58), (mid + 41, foot - 54), (mid + 31, foot - 52)], "e8b04a", 0.8)
    p.dab(mid + 27, foot - 57, 0, 2, 2, "14131c", 0.1, rng)
    for d in (-4, 7):
        p.limb([(mid + d, foot - 13), (mid + d + 1, foot)], 2.4, "d8953f", 0.7)
    return 64, 122


def page(rng):
    p = _Clean(b.Pad(CELL * 8, CELL * 4))
    where = {}
    for i, name in enumerate(NAMES):
        x, y = (i % 8) * CELL, (i // 8) * CELL
        hold = _draw(p, np.random.default_rng([int(rng.integers(0, 1 << 30)), i]), name, x, y)
        for one, (dx, dy) in (WINGS if name == "wings" else {name: (0, 0)}).items():
            wide = CELL // 2 if name == "wings" else CELL
            where[one] = [x + dx, y + dy, wide, wide, int(hold[0]), int(hold[1])]
    pic = p.get()
    for k in range(1, 8):                                                   # nothing runs over into the next box
        pic[:, k * CELL - 1:k * CELL + 1] = 0
    for k in range(1, 4):
        pic[k * CELL - 1:k * CELL + 1] = 0
    return painted(pic, rng), where


def painted(pic, rng):
    """The hand of the painter over the clean forms: strokes of a small brush, one side in shadow (right and below), and an edge as soft as that of a painted tree, about 1.5 px."""
    a = pic[..., 4]
    out = wld_stroke.finish(pic, rng, (5, 3, 2), 0.030, jitter=0.020, strong=0.80, r=2)
    round_ = b.blur(a, 7)
    gy, gx = np.gradient(round_)
    side = np.clip((gx * 0.62 + gy * 0.78) * 17, -1, 1) * -1                                    # 1: turned to the light from above left, -1: away from it
    side = -side
    out[..., :3] = np.clip(out[..., :3] * (1 + 0.24 * np.where(side > 0, side * 0.55, side))[..., None], 0, 1)
    out[..., 3] = np.clip(out[..., 3] + 0.22 * side, 0, 1)
    soft = b.blur(a, 0.8)
    out[..., 4] = np.where(a > 0, np.minimum(soft * 1.12, 1), soft * 0.8)
    return out.astype(np.float32)

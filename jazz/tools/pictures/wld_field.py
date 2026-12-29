"""Small things of fields, banks and squares that reward a look: sheaves, scythe, hay cart, a bough with apples, a broken lamp, washing, a reed hut for frogs, bird boxes, mushrooms, a stall, steps down to the ferry, a well, a bench, flower tubs.

Each is painted on a wld_brush.Pad, x: the middle, y: the floor, and gives back what the game lights ({"glows", "lamps", "smoke"}) or nothing.
"""
import math

import numpy as np

import wld_brush as b
import wld_built as w
import wld_grow as g
import wld_herb
import wld_home as m
import wld_roof
import wld_trees

STRAW = w.THATCH["straw"]


def sheaf(p, rng, x, y, high, wide=None):
    """Sheaves of corn that lean on each other: bound at the waist, ears that hang over."""
    for k, (dx, lean, s, l0) in enumerate(((0.26, -0.20, 0.92, 0.34), (-0.28, 0.20, 0.95, 0.52), (0.0, 0.02, 1.0, 0.62))):
        h = high * s
        cx = x + dx * high
        for i in range(120):
            u = rng.uniform(-1, 1)
            t = float(np.clip(l0 - 0.24 * u + rng.normal(0, 0.10), 0.03, 1))
            foot = (cx + u * high * 0.21, y + rng.uniform(-3, 4))
            waist = (cx + lean * h * 0.55 + u * high * 0.085, y - h * 0.52)
            top = (cx + lean * h + u * high * 0.25 * (1 + 0.3 * rng.random()), y - h * rng.uniform(0.80, 0.98) + abs(u) * h * 0.09)
            c = b.ramp(STRAW, np.float32(0.10 + 0.82 * t))
            p.limb(b.curve([foot, waist, top], 5), rng.uniform(1.6, 3.2), c, t)
            a = math.atan2(top[1] - waist[1], top[0] - waist[0]) + 0.5 * u
            for j in range(3):                                                              # the ear
                q = (top[0] + math.cos(a) * j * 6, top[1] + math.sin(a) * j * 6 + j * j * 0.8)
                p.leaf(q[0], q[1], a + 0.3 * u, 11, 5, b.ramp(["7d5a34", "b98a45", "e9c675", "fff0b4"], np.float32(np.clip(t + 0.1, 0, 1))), min(1, t + 0.08))
        z = (cx + lean * h * 0.55, y - h * 0.52)
        for d in (-3, 1, 5):
            p.limb(b.curve([(z[0] - high * 0.10, z[1] + d - 2), (z[0], z[1] + d + 3), (z[0] + high * 0.10, z[1] + d - 1)], 5), 3.0, b.ramp(STRAW, np.float32(0.25 if d > 0 else 0.7)), 0.4 if d > 0 else 0.7)


def scythe(p, rng, x, y, high):
    """A scythe that somebody leaned on a post at noon, with his hat."""
    w.post(p, rng, x + high * 0.10, y - high * 0.66, y + 5, high * 0.07, w.WOOD["gray"], 0.55, 0, high * 0.02)
    way = b.curve([(x - high * 0.32, y), (x - high * 0.10, y - high * 0.42), (x + high * 0.04, y - high * 0.70), (x + high * 0.12, y - high * 0.94)], 10)
    p.limb(way, high * 0.034, w.col(w.WOOD["brown"], 0.40), 0.42)                          # a whole pole under the strokes: a dry brush leaves its end open
    p.stroke(way, high * 0.030, w.col(w.WOOD["brown"], 0.6), 0.65, rng)
    for k in (0.36, 0.60):
        z = way[int(k * (len(way) - 1))]
        p.limb([z, z + (-high * 0.06, -high * 0.02)], high * 0.026, w.col(w.WOOD["brown"], 0.4), 0.5)
    e = way[-1]
    blade = b.curve([e + (high * 0.035, high * 0.035), e + (-high * 0.03, -high * 0.018), e + (-high * 0.20, -high * 0.065), e + (-high * 0.42, high * 0.005), e + (-high * 0.56, high * 0.135)], 10)
    n = len(blade)
    p.limb(blade, np.linspace(high * 0.058, 1, n), "5d6678", 0.4)
    p.limb(blade + (0, high * 0.012), np.linspace(high * 0.028, 0.8, n), "dfe8ea", 0.98)
    down = (way[-4] - way[-1]) / np.linalg.norm(way[-4] - way[-1])
    p.limb([e - down * high * 0.030, e + down * high * 0.125], high * 0.030, "444b5a", 0.45)                                   # its tang lies along the pole, over the end of it,
    p.limb([e - down * high * 0.026 + (-2, 0), e + down * high * 0.115 + (-2, 0)], high * 0.008, "aab4bd", 0.85)
    for k in (0.035, 0.085):                                                                                                  # and two rings hold both
        z = e + down * high * k
        p.limb([z + (-high * 0.029, -high * 0.009), z + (high * 0.029, high * 0.009)], high * 0.017, "2c313d", 0.28)
        p.limb([z + (-high * 0.029, -high * 0.013), z + (high * 0.004, -high * 0.002)], high * 0.006, "b9c3c9", 0.9)
    hx, hy = x + high * 0.125, y - high * 0.62                                             # the straw hat on the post
    for r, t in ((1.0, 0.25), (0.90, 0.62)):
        p.oval(hx, hy + 3 * (1 - r) * 5, 0.12, high * 0.17 * r, high * 0.045 * r, b.ramp(STRAW, np.float32(t)), t)
    for r, t in ((1.0, 0.45), (0.7, 0.80)):
        p.oval(hx - (1 - r) * 8, hy - high * 0.035 - (1 - r) * 5, 0.12, high * 0.085 * r, high * 0.055 * r, b.ramp(STRAW, np.float32(t)), t)
    p.limb([(hx - high * 0.075, hy - high * 0.015), (hx + high * 0.075, hy - high * 0.002)], high * 0.02, "a2443c", 0.6)


def cart(p, rng, x, y, wide, wood="brown"):
    """A hay cart: two tall wheels, a bed of slats, loaded so high that it hangs over, a fork in it."""
    c = w.WOOD[wood]
    r = wide * 0.165
    bed = y - r * 1.25
    p.stroke([(x + wide * 0.30, bed + 8), (x + wide * 0.48, bed + r * 0.45), (x + wide * 0.62, y - 8)], wide * 0.022, w.col(c, 0.5), 0.5, rng)       # the shaft lies on the ground
    for _ in range(520):                                                                       # the load
        a = rng.uniform(0, math.pi)
        q = rng.random() ** 0.55
        px, py = x - math.cos(a) * q * wide * 0.46, bed - 10 - math.sin(a) * q * wide * 0.33
        t = float(np.clip(0.46 - 0.26 * (px - x) / (wide * 0.46) + 0.34 * math.sin(a) * q - 0.10 + rng.normal(0, 0.12), 0.03, 1))
        an = rng.normal(0.3 if px > x else -0.3, 0.7)
        l = rng.uniform(16, 34)
        p.limb(b.curve([(px - math.cos(an) * l, py - math.sin(an) * l * 0.6), (px, py - 5), (px + math.cos(an) * l, py + math.sin(an) * l * 0.6 + 8)], 4), rng.uniform(2, 4.4), b.ramp(STRAW, np.float32(0.05 + 0.9 * t)), t)
    for _ in range(70):
        px = x + rng.uniform(-0.45, 0.45) * wide
        p.limb([(px, bed - 14), (px + rng.normal(0, 7), bed + rng.uniform(8, 40))], 2.4, b.ramp(STRAW, np.float32(rng.uniform(0.2, 0.7))), 0.4)
    f = (x + wide * 0.16, bed - wide * 0.24)
    p.stroke([f, (f[0] + wide * 0.05, f[1] - wide * 0.14), (f[0] + wide * 0.09, f[1] - wide * 0.27)], wide * 0.016, w.col(w.WOOD["brown"], 0.7), 0.7, rng)
    w.boards(p, rng, [(x - wide * 0.42, bed - r * 0.30), (x + wide * 0.40, bed - r * 0.30), (x + wide * 0.36, bed + r * 0.22), (x - wide * 0.38, bed + r * 0.22)], c, 0.56, 3, upright=False)
    for u in np.linspace(-0.40, 0.38, 6):
        m.beam(p, rng, [(x + u * wide * 1.02, bed - r * 0.62), (x + u * wide * 0.94, bed + r * 0.30)], wide * 0.020, wood, 0.6)
    for dx, l in ((0.22, 0.40), (-0.20, 0.62)):
        z = np.array([x + dx * wide, y - r])
        a = np.linspace(0, 2 * math.pi, 38)
        rim = lambda k: np.stack([z[0] + np.cos(a) * r * k, z[1] + np.sin(a) * r * k], 1)
        for k in range(10):
            q = k * math.pi / 5 + dx
            p.limb([z, z + (math.cos(q) * r * 0.94, math.sin(q) * r * 0.94)], wide * 0.014, w.col(c, 0.2 + 0.6 * l), l)
        p.limb(rim(0.95), wide * 0.034, w.col(c, 0.18), 0.15)
        p.limb(rim(0.96), wide * 0.022, w.col(c, 0.15 + 0.6 * l), l)
        p.limb(rim(1.0)[19:33], wide * 0.008, w.col(c, 0.95), 0.9)
        for k, t in ((1.0, 0.2), (0.72, 0.8)):
            p.dab(z[0], z[1], 0, wide * 0.034 * k, wide * 0.034 * k, w.col(c, t), t, rng)


def bough(p, rng, x, y, wide, high, leaf="green", fruit=9, bark="gray"):
    """A bough that comes in from one side and hangs heavy with apples: for the level, high over a ledge. x: the end where it is thick (left), y: the height it comes from."""
    way = b.curve([(x, y), (x + wide * 0.30, y - high * 0.16), (x + wide * 0.62, y - high * 0.04), (x + wide * 0.95, y + high * 0.22)], 14)
    c = g.LEAF[leaf]
    spots = [way[int(k * (len(way) - 1))] for k in np.linspace(0.28, 1.0, 7)]
    for z in spots:
        wld_trees.plate(p, rng, z[0], z[1] + high * 0.10, wide * 0.25, high * 0.20, c, -0.22, 8, 0.1, 0.7)
    g.trunk(p, rng, [tuple(way[0]), tuple(way[13]), tuple(way[27]), tuple(way[-1])], [high * 0.12, high * 0.09, high * 0.06, 3], bark, 1.4)
    for i in range(6):                                                                         # the wind has torn it off: pale splinters
        q = way[0] + (rng.uniform(-3, 5), (i - 2.5) * high * 0.020)
        p.limb([q + (12, 0), q + (-rng.uniform(6, 26), rng.normal(0, 3))], [high * 0.022, 1], w.col(w.WOOD["brown"], 0.95 - 0.12 * i), 0.9 - 0.12 * i)
    for k in (0.25, 0.45, 0.62, 0.8):
        z = way[int(k * (len(way) - 1))]
        s = 1 if rng.random() < 0.5 else -1
        g.trunk(p, rng, [tuple(z), (z[0] + 30, z[1] + s * high * 0.10), (z[0] + 74, z[1] + s * high * 0.16)], [high * 0.045, high * 0.028, 1.5], bark)
    for i, z in enumerate(spots):
        wld_trees.plate(p, rng, z[0] + rng.normal(0, 14), z[1] + high * rng.uniform(-0.10, 0.10), wide * rng.uniform(0.18, 0.27), high * rng.uniform(0.17, 0.25), c, 0.06 - 0.03 * i, 8, 0.12)
    for i in range(int(fruit)):
        z = way[int((0.30 + 0.68 * (i + 0.5) / fruit) * (len(way) - 1))]
        ax, ay = z[0] + rng.normal(0, 16), z[1] + high * rng.uniform(0.12, 0.30)
        p.limb([(ax, z[1] + high * 0.02), (ax + 2, ay + 4)], 2.2, "4b3a34", 0.25)
        wld_trees.apples(p, rng, ax, ay, rng.uniform(13, 17))


LANTERN, TILT = 0.185, 0.22             # of the broken lamp: its height beside that of the lamp, and how far it leans


def broken_lamp(p, rng, x, y, high, wood="gray"):
    """A lamp of the old way: snapped, it leans in the reeds, its lantern hangs with broken panes and is dark; a little light still creeps about in the glass."""
    c = w.WOOD[wood]
    g.trunk(p, rng, [(x, y + 6), (x + high * 0.03, y - high * 0.26), (x + high * 0.05, y - high * 0.40)], [high * 0.085, high * 0.070, high * 0.066], "gray")
    for i in range(6):
        u = (i - 2.5) / 2.5
        p.shape([(x + high * 0.05 + u * high * 0.03 - 5, y - high * 0.38), (x + high * 0.05 + u * high * 0.034, y - high * rng.uniform(0.43, 0.50)), (x + high * 0.05 + u * high * 0.03 + 5, y - high * 0.38)], w.col(w.WOOD["brown"], 0.75 - 0.3 * u), 0.7 - 0.4 * u)
    a, e = np.array([x + high * 0.06, y - high * 0.42]), np.array([x + high * 0.62, y - high * 0.60])                  # the upper part lies over
    arm = b.curve([a, (a + e) / 2 + (0, -high * 0.03), e], 8)
    p.limb(arm, np.linspace(high * 0.064, high * 0.044, len(arm)), w.col(c, 0.30), 0.32)                                       # whole wood under the strokes: a dry brush leaves gaps
    p.stroke(arm, np.linspace(high * 0.060, high * 0.040, len(arm)), w.col(c, 0.5), 0.55, rng)
    p.limb([a + (0, -high * 0.026), (a + e) / 2 + (0, -high * 0.056), e + (0, -high * 0.018)], high * 0.012, w.col(c, 0.95), 0.9)
    hook = b.curve([e - (high * 0.05, -high * 0.008), e + (high * 0.05, -high * 0.05), e + (high * 0.12, high * 0.012)], 8)
    p.limb(hook, np.linspace(high * 0.034, high * 0.020, len(hook)), w.col(c, 0.34), 0.36)
    p.limb(hook + (0, -high * 0.008), np.linspace(high * 0.010, high * 0.005, len(hook)), w.col(c, 0.9), 0.85)
    lx, ly, s = e[0] + high * 0.115, e[1] + high * 0.02, high * LANTERN
    d = w.WOOD["tar"]
    tilt = lambda u, v: (lx + u * s + v * s * TILT, ly + v * s)
    p.limb([(lx, ly - 5), tilt(0, 0.3)], 3.2, w.col(d, 0.5), 0.4)
    p.shape([tilt(-.27, .70), tilt(.27, .70), tilt(.31, 1.5), tilt(-.31, 1.5)], "39425a", 0.22)
    p.shape([tilt(-.22, .80), tilt(.05, .78), tilt(-.08, 1.12), tilt(-.24, 1.05)], "8fa6b0", 0.65)                    # what is left of the panes
    p.shape([tilt(.26, 1.45), tilt(.04, 1.47), tilt(.22, 1.18)], "76909e", 0.5)
    p.limb([tilt(-.10, 1.46), tilt(-.03, 1.38), tilt(0.05, 1.38), tilt(.12, 1.46)], s * 0.05, "8d6a48", 0.45)                 # a bowl with the end of a wick; the flame comes from the game
    p.limb([tilt(0.0, 1.40), tilt(0.02, 1.32)], s * 0.03, "3a2c2c", 0.3)
    for u in (-.29, .30):
        p.limb([tilt(u, .70), tilt(u * 1.08, 1.5)], s * 0.055, w.col(d, 0.45 if u < 0 else 0.15), 0.5 if u < 0 else 0.1)
        p.limb([tilt(u - .012, .72), tilt(u * 1.08 - .012, 1.5)], 1.4, w.col(d, 1.0), 0.8 if u < 0 else 0.4)
    p.shape([tilt(-.46, .74), tilt(0, .24), tilt(.46, .74)], w.col(d, 0.4), 0.4)
    p.limb([tilt(-.44, .72), tilt(-.02, .26)], 3.2, w.col(d, 1.0), 0.95)
    p.limb([tilt(-.39, 1.53), tilt(.39, 1.53)], s * 0.14, w.col(d, 0.35), 0.35)
    p.limb([tilt(-.38, 1.47), tilt(.38, 1.47)], 2.0, w.col(d, 1.0), 0.8)
    wld_herb.vines(p, rng, a[0] + 10, a[0] + high * 0.26, a[1] - high * 0.115, high * 0.20, "green", 9)
    lamp, glass = tilt(0.02, 1.22), tilt(0, 1.10)
    return {"lamps": [[round(lamp[0]), round(lamp[1]), 1.9, "ember"]],                                                   # "glows": the box round the tilted glass; the game puts a flame into it that never touches the frame
            "glows": [[round(glass[0] - s * 0.40), round(glass[1] - s * 0.40), round(s * 0.80), round(s * 0.80), "ember"]]}


def bridge(p, rng, x, y, wide, high, wood="gray"):
    """Half a bridge of planks: it climbs from the bank on crooked posts, and high over the water it is broken off. x, y: where it begins. One walks from there to wide * 0.78, high up."""
    c = w.WOOD[wood]
    at = lambda u: np.array([x + wide * 0.78 * u, y - high * u])
    for k, u in enumerate((0.10, 0.46, 0.90)):                                                 # the posts, a pair each, tied together
        for d, t in ((15, 0.16), (-4, 0.45)):
            z = at(u)
            w.post(p, rng, z[0] + d, z[1] + 4, y + 96 + rng.normal(0, 8), 19, w.WOOD["brown"], t, 0.35, rng.normal(0, 7))
    m.beam(p, rng, [at(0.46) + (6, 34), at(0.90) + (0, 88)], 10, "brown", 0.3)
    for d, t in ((8, 0.10), (0, 0.36)):
        p.limb([at(-0.02) + (d, 22), at(1.0) + (d, 22)], 15, w.col(w.WOOD["brown"], t), t)
    n = max(7, int(wide * 0.8 / 34))
    for i in range(n + 1):
        u = i / n
        if i == n - 2:
            continue                                                                         # one is missing
        z, off = at(u), rng.normal(0, 2)
        far = 0 if i < n else 14
        t = 0.72 + rng.normal(0, 0.08)
        q = [z + (-14, 4 + off - 13), z + (19 + far, -4 + off - 13), z + (16 + far, 9 + off - 13 + 8), z + (-18, 17 + off - 13 + 8)]
        p.shape(q, w.col(c, t), t + 0.06)
        p.shape([q[3], q[2], q[2] + (0, 12), q[3] + (0, 12)], w.col(c, 0.30), 0.26)
        p.limb([q[3], q[2]], 2.2, w.col(c, 0.98), 0.95)
        for _ in range(2):
            v = rng.uniform(0.2, 0.8)
            p.limb([q[0] * (1 - v) + q[3] * v, q[1] * (1 - v) + q[2] * v], 1.6, w.col(c, t - 0.25), t - 0.2)
    e = at(1.0)
    for i in range(5):                                                                         # splinters where it broke, and a plank that hangs by a rope
        p.shape([e + (20 + rng.uniform(0, 10), -6 + i * 7), e + (40 + rng.uniform(0, 26), -3 + i * 7 + rng.normal(0, 3)), e + (18, 1 + i * 7)], w.col(w.WOOD["brown"], 0.9 - 0.13 * i), 0.85 - 0.14 * i)
    h = e + (34, 74)
    p.limb(b.curve([e + (20, 8), e + (30, 40), h], 8), 3.4, b.ramp(STRAW, np.float32(0.45)), 0.45)
    w.boards(p, rng, [h + (-9, -6), h + (12, 0), h + (-6, 92), h + (-26, 86)], c, 0.55, 1)
    tops = []
    for u, tall in ((0.02, 92), (0.36, 84), (0.72, 88)):                                         # the rail: posts and a rope that hangs down where it tore
        z = at(u) + (-8, 0)
        w.post(p, rng, z[0], z[1] - tall, z[1] + 12, 14, w.WOOD["brown"], 0.6, 0.0, rng.normal(0, 6))
        tops.append(z + (0, -tall + 12))
    for a, d in zip(tops[:-1], tops[1:]):
        q = b.curve([a, (a + d) / 2 + (0, 24), d], 10)
        p.limb(q + (1, 2), 6, "4a3c3a", 0.15)
        p.limb(q, 4.2, b.ramp(STRAW, np.float32(0.68)), 0.7)
    p.limb(b.curve([tops[-1], tops[-1] + (16, 34), tops[-1] + (10, 78)], 8), 4, b.ramp(STRAW, np.float32(0.6)), 0.6)


def reed_hut(p, rng, x, y, wide, high):
    """A hut that frogs wove from reeds: a round body with bands, a door hole with a sill, a hat of straw, a stovepipe, a lantern no larger than a berry."""
    body = lambda u, v: np.array([x + u * wide * 0.40 * (0.80 + 0.32 * math.sin(math.pi * min(1, 0.15 + v * 0.8))), y - high * 0.52 * (1 - v)])
    p.shape([body(-1, v) for v in np.linspace(0, 1, 10)] + [body(1, v) for v in np.linspace(1, 0, 10)], b.ramp(g.REED, np.float32(0.12)), 0.10)
    for u in np.linspace(-0.98, 0.98, int(wide / 4.2)):
        t = float(np.clip(0.52 - 0.42 * u + rng.normal(0, 0.09), 0.02, 1))
        p.limb([body(u, v) + (rng.normal(0, 0.7), 0) for v in np.linspace(0, 1, 6)], rng.uniform(3.6, 5.6), b.ramp(["4c4a40", "857a4c", "bda960", "ead79a"], np.float32(t)), t)
    for v in (0.16, 0.48, 0.80):
        for k, t in ((3, 0.12), (0, 0.55), (-2.5, 0.85)):
            p.limb([body(u, v) + (0, 7 * (1 - u * u) + k) for u in np.linspace(-1, 1, 14)], 3.0, b.ramp(["4a3c36", "8a6a48", "cfa76c"], np.float32(t)), t)
    z = body(0.05, 1.0) - (0, high * 0.17)
    a = np.linspace(0, 2 * math.pi, 26)
    for k, col_, l in ((1.20, "9a7a50", 0.6), (1.0, "2c2434", 0.08), (0.80, "3e2e34", 0.12)):
        p.shape(np.stack([z[0] + np.cos(a) * wide * 0.135 * k, z[1] + np.sin(a) * high * 0.155 * k], 1), col_, l)
    m.beam(p, rng, [(z[0] - wide * 0.20, z[1] + high * 0.17), (z[0] + wide * 0.20, z[1] + high * 0.17)], 9, "brown", 0.7)
    out = {"glows": [[round(z[0] - wide * 0.11), round(z[1] - high * 0.13), round(wide * 0.22), round(high * 0.26), "round"]], "lamps": [], "smoke": []}
    px = x + wide * 0.17
    p.limb(b.curve([(px, y - high * 0.62), (px + 1, y - high * 0.92), (px + 9, y - high * 0.97)], 8), wide * 0.055, "4d4a5a", 0.35)
    p.limb([(px - 3, y - high * 0.62), (px - 3, y - high * 0.92)], 3, "a9a6b4", 0.85)
    out["smoke"].append([round(px + 10), round(y - high * 0.98)])
    cap = max(wide * 0.145, 47)                                                                 # its top is a flat bundle one can stand on, at least 94 px wide
    hat = wld_roof.side([(x - cap, y - high * 0.925), (x + cap, y - high * 0.925), (x + wide * 0.54, y - high * 0.44), (x - wide * 0.54, y - high * 0.44)], 0.10, 0.0)
    wld_roof.straw(p, rng, hat, w.THATCH["reed"], 0.58, 3, 12, 0.5)
    top = y - high * 0.94 + 9
    p.limb([(x - cap - 7, top + 4), (x + cap + 7, top + 4)], 21, b.ramp(g.REED, np.float32(0.18)), 0.14)
    for i in range(7):
        t = float(np.clip(0.95 - 0.12 * i + rng.normal(0, 0.05), 0.05, 1))
        p.limb([(x - cap - rng.uniform(4, 13), top - 7 + i * 2.7), (x, top - 8.5 + i * 2.7), (x + cap + rng.uniform(4, 13), top - 7 + i * 2.7)], 3.4, b.ramp(["4c4a40", "857a4c", "bda960", "ead79a"], np.float32(t)), t)
    for u in (-0.62, 0.0, 0.62):
        p.limb([(x + u * cap - 2, top - 8), (x + u * cap + 1, top + 13)], 4.2, "8a6a48", 0.5)
    out["lamps"].append(w.lantern(p, rng, x - wide * 0.36, y - high * 0.43, high * 0.115))
    return out


def bird_box(p, rng, x, y, high):
    """A little house for birds on a tall pole, painted once in red, somebody lives in it."""
    m.beam(p, rng, [(x, y + 5), (x + 3, y - high * 0.72)], high * 0.034, "gray", 0.6)
    s = high * 0.16
    top = y - high * 0.72
    p.shape([(x - s * .5, top - s * .85), (x + s * .30, top - s * .85), (x + s * .30, top), (x - s * .5, top)], m.shade_of("b4513f", 0.68), 0.66)
    p.shape([(x + s * .30, top - s * .85), (x + s * .62, top - s * .95), (x + s * .62, top - s * .10), (x + s * .30, top)], m.shade_of("b4513f", 0.15), 0.15)
    p.shape([(x - s * .5, top - s * .85), (x - s * .10, top - s * 1.42), (x + s * .30, top - s * .85)], m.shade_of("b4513f", 0.75), 0.72)
    for u in (-.3, -.1, .1):
        p.limb([(x + u * s, top - 2), (x + u * s, top - s * .9)], 1.6, m.shade_of("b4513f", 0.25), 0.3)
    p.oval(x - s * .10, top - s * .62, 0, s * .17, s * .17, "2a2030", 0.05)
    p.limb([(x - s * .10, top - s * .34), (x - s * .30, top - s * .30)], 3.6, "d8c09a", 0.8)
    for a, d, l in (((-.10, -1.55), (-.70, -.76), 0.78), ((-.10, -1.55), (.42, -.80), 0.35)):
        p.limb([(x + a[0] * s, top + a[1] * s), (x + d[0] * s, top + d[1] * s)], s * 0.17, w.col(w.THATCH["slate"], 0.15 + 0.7 * l), l)
    p.shape([(x - s * .10, top - s * 1.60), (x + s * .24, top - s * 1.66), (x + s * .80, top - s * .92), (x + s * .42, top - s * .76)], w.col(w.THATCH["slate"], 0.30), 0.32)
    m.beam(p, rng, [(x - s * .62, top + 2), (x + s * .66, top + 1)], s * 0.12, "gray", 0.7)


def mushrooms(p, rng, x, y, high, wide, cap="c8573c", count=6):
    """A family of mushrooms: caps with a lit crown, a pale skirt, thin stems; small ones between large ones."""
    c = b.hexa(cap)
    for i, u in enumerate(np.sort(np.clip(rng.normal(0, 0.45, count), -1, 1))):
        h = high * (1.0 if i == count // 2 else rng.uniform(0.35, 0.8))
        r = h * rng.uniform(0.34, 0.46)
        cx, lean = x + u * wide * 0.45, rng.normal(0, 0.10) * h
        p.limb(b.curve([(cx, y + 4), (cx + lean * 0.3, y - h * 0.5), (cx + lean, y - h * 0.80)], 6), r * 0.36, "8d8478", 0.3)
        p.limb([(cx - r * 0.09, y + 2), (cx + lean - r * 0.08, y - h * 0.78)], r * 0.20, "f1e6cc", 0.85)
        top = (cx + lean, y - h * 0.78)
        a = np.linspace(math.pi, 2 * math.pi, 16)
        under = [(top[0] + math.cos(q) * r, top[1] - math.sin(q) * r * 0.24) for q in a[::-1]]
        p.shape([(top[0] + math.cos(q) * r, top[1] + math.sin(q) * r * 0.78) for q in a] + under, b.mix(c * 0.55, b.hexa("3a2a44"), 0.25), 0.18)
        p.shape([(top[0] + math.cos(q) * r * 0.86, top[1] + r * 0.07 - math.sin(q) * r * 0.16) for q in np.linspace(0, 2 * math.pi, 16)], "b9a78c", 0.35)
        for k, t in ((0.86, 0.50), (0.60, 0.78), (0.30, 1.0)):
            p.oval(top[0] - r * 0.24 * (1.1 - k), top[1] - r * 0.36 - r * 0.14 * (1 - k), -0.12, r * 0.84 * k, r * 0.36 * k, np.clip(b.mix(c, b.hexa("ffe0b0"), (t - 0.5) * 0.7), 0, 1), t)
        for _ in range(4):
            q = rng.uniform(1.15 * math.pi, 1.85 * math.pi)
            d = rng.uniform(0.35, 0.8)
            p.dab(top[0] + math.cos(q) * r * d, top[1] + math.sin(q) * r * 0.70 * d, 0, r * 0.16, r * 0.11, "fff2da", 0.9, rng)
    wld_herb.tuft(p, rng, x, y + 3, wide * 0.38, high * 0.42, 20, "green", 3.4)


def stall(p, rng, x, y, wide, high, colours=("d98a3a", "f3e4c0")):
    """A stall for the feast: a cloth on four poles, a table with pies, jars and fruit, small flags on its rim."""
    for u in (-0.40, 0.40):
        m.beam(p, rng, [(x + u * wide * 0.92, y), (x + u * wide * 0.90, y - high * 0.80)], wide * 0.026, "gray", 0.40)
    p.shape([(x - wide * 0.37, y - high * 0.80), (x + wide * 0.37, y - high * 0.80), (x + wide * 0.36, y - high * 0.36), (x - wide * 0.36, y - high * 0.36)], "4d4258", 0.14)       # a cloth behind it
    for u in np.linspace(-0.34, 0.34, 9):
        p.limb([(x + u * wide, y - high * 0.79), (x + u * wide + rng.normal(0, 5), y - high * 0.40)], rng.uniform(5, 13), b.ramp(["3f3550", "6d5a70"], np.float32(rng.random())), rng.uniform(0.08, 0.26))
    m.awning(p, rng, (x - wide * 0.40, y - high * 0.98), (x + wide * 0.40, y - high * 0.98), wide * 0.24, high * 0.22, colours, 0.76, 9)
    w.boards(p, rng, [(x - wide * 0.45, y - high * 0.36), (x + wide * 0.45, y - high * 0.36), (x + wide * 0.43, y), (x - wide * 0.43, y)], w.WOOD["brown"], 0.56, 9)
    p.shape([(x - wide * 0.49, y - high * 0.385), (x + wide * 0.49, y - high * 0.385), (x + wide * 0.48, y - high * 0.345), (x - wide * 0.48, y - high * 0.345)], w.col(w.WOOD["brown"], 0.95), 0.9)
    folds = [(x - wide * 0.30 + wide * 0.60 * k / 12, y - high * 0.345 + high * (0.13 + 0.035 * math.sin(k * 2.4))) for k in range(13)]
    p.shape([(x - wide * 0.30, y - high * 0.385), (x + wide * 0.30, y - high * 0.385)] + folds[::-1], m.shade_of("e9dcc0", 0.6), 0.62)
    for k in range(1, 12, 2):
        p.limb([(folds[k][0], y - high * 0.36), folds[k]], 4, m.shade_of("e9dcc0", 0.2), 0.25)
    from wld_homes import loaf
    for i, u in enumerate(np.linspace(-0.40, 0.40, 9)):
        q = (x + u * wide, y - high * 0.385)
        if i % 3 == 0:
            loaf(p, rng, q[0], q[1], wide * 0.036, 1.3, 0.85)
        elif i % 3 == 1:                                                                       # a jar
            h, col_ = high * rng.uniform(0.07, 0.11), ("7fa6a0", "c8763f", "b04a58")[i // 3]
            p.shape([(q[0] - 9, q[1] - h), (q[0] + 9, q[1] - h), (q[0] + 13, q[1] - h * 0.5), (q[0] + 10, q[1]), (q[0] - 10, q[1]), (q[0] - 13, q[1] - h * 0.5)], m.shade_of(col_, 0.5), 0.5)
            p.limb([(q[0] - 6, q[1] - h * 0.85), (q[0] - 8, q[1] - h * 0.2)], 4, m.shade_of(col_, 1.0), 0.95)
            p.limb([(q[0] - 9, q[1] - h), (q[0] + 9, q[1] - h)], 6, "e6d2a4", 0.8)
        else:
            for d, up in ((-11, 0), (0, 0), (11, 0), (-5, 10), (6, 10)):
                wld_trees.apples(p, rng, q[0] + d, q[1] - up - 19, 7.5)
    lamps = [w.lantern(p, rng, x - wide * 0.27, y - high * 0.80, high * 0.12), w.lantern(p, rng, x + wide * 0.27, y - high * 0.80, high * 0.12)]
    return {"lamps": lamps}


def steps(p, rng, x, y, wide, high, wood="gray"):
    """Steps from the square down to the water, seen from the side, with a rope rail and mooring posts. y: the deck; high: how far down the water is."""
    c = w.WOOD[wood]
    n = max(4, int(high / 26))
    for d, t in ((14, 0.12), (0, 0.5)):                                                    # the two cheeks that carry them
        p.limb([(x - wide * 0.45 + d, y + 16), (x + wide * 0.36 + d, y + high + 26)], 17 - d * 0.3, w.col(c, t), t)
    for i in range(n, -1, -1):
        u = i / n
        sx, sy = x - wide * 0.42 + wide * 0.72 * u, y + high * u
        w.boards(p, rng, [(sx - 12, sy + 9), (sx + wide * 0.17, sy + 9), (sx + wide * 0.17, sy + 30), (sx - 12, sy + 30)], c, 0.30, 1, upright=False)
        p.shape([(sx - 6, sy - 4), (sx + wide * 0.19, sy - 4), (sx + wide * 0.17, sy + 10), (sx - 14, sy + 10)], w.col(c, 0.82 - 0.2 * u), 0.82 - 0.25 * u)
        p.limb([(sx - 14, sy + 10), (sx + wide * 0.17, sy + 10)], 2.4, w.col(c, 1.0), 0.95)
    tops = []
    for k, (u, h) in enumerate(((0.0, 78), (0.5, 84), (1.0, 92))):
        px, py = x - wide * 0.30 + wide * 0.72 * u, y + high * u
        w.post(p, rng, px, py - h, y + high + 70, 19, w.WOOD["brown"], 0.55, 0.35, rng.normal(0, 3))
        tops.append((px, py - h + 13))
        for d in range(3):
            p.limb([(px - 11, py - h + 16 + d * 5), (px + 11, py - h + 15 + d * 5)], 4.4, b.ramp(STRAW, np.float32(0.7 - 0.2 * d)), 0.7 - 0.2 * d)
    for a, d in zip(tops[:-1], tops[1:]):
        q = b.curve([a, ((a[0] + d[0]) / 2, (a[1] + d[1]) / 2 + 24), d], 10)
        p.limb(q + (1, 2), 6, "4a3c3a", 0.15)
        p.limb(q, 4.4, b.ramp(STRAW, np.float32(0.68)), 0.7)


def tub(p, rng, x, y, high, bloom="e2637a", leaf="green"):
    """Half a barrel full of flowers."""
    wide = high * 0.95
    p.shape([(x - wide * .46, y - high * .46), (x + wide * .46, y - high * .46), (x + wide * .38, y), (x - wide * .38, y)], w.col(w.WOOD["brown"], 0.1), 0.1)
    for i in range(8):
        u = -0.88 + 1.76 * i / 7
        t = float(np.clip(0.55 - 0.45 * u + rng.normal(0, 0.05), 0.05, 1))
        p.limb([(x + u * wide * .44, y - high * .46), (x + u * wide * .37, y - 1)], wide * .115, w.col(w.WOOD["brown"], 0.1 + 0.7 * t), t)
    for v in (0.10, 0.36):
        p.limb([(x - wide * (.385 + .16 * v), y - high * v), (x + wide * (.385 + .16 * v), y - high * v)], 5, w.col(w.WOOD["tar"], 0.45), 0.4)
    wld_trees.plate(p, rng, x, y - high * 0.42, wide * 1.12, high * 0.40, g.LEAF[leaf], 0.02, 6, 0, 1.0, 0.5)
    for _ in range(int(high * 0.55)):
        t = rng.uniform(0.4, 1)
        a, r = rng.uniform(0, 6.3), rng.random() ** 0.5
        px, py = x + math.cos(a) * r * wide * 0.52, y - high * 0.62 + math.sin(a) * r * high * 0.20
        for k in range(4):
            p.dab(px + math.cos(k * 1.57) * 3.4, py + math.sin(k * 1.57) * 3, 0, 5.5, 5, m.shade_of(bloom, t), t, rng)
        p.dab(px, py, 0, 3.4, 3, "ffe9a0", 0.95, rng)

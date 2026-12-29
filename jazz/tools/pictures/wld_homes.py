"""The houses of a painted village by what people do in them: bakery, smithy, inn, maphouse, cottage, beacon (a small tower with a lamp in its head). Walls, roofs and windows: wld_home.py.
    bakery(p, rng, x, y, wide, high, roof=..., wall=..., wood=...) -> {"glows", "lamps", "smoke"}          x: the middle, y: the floor
"""
import math

import numpy as np

import wld_brush as b
import wld_built as w
import wld_grow as g
import wld_home as m
import wld_roof


def loaf(p, rng, x, y, r, long_=1.6, t=0.7):
    """A loaf of bread with cuts in its crust."""
    c = ["6e3f2c", "a9643a", "d9984f", "f3cf86"]
    p.oval(x, y - r * 0.45, 0, r * long_ * 0.62, r * 0.60, b.ramp(c, np.float32(0.20)), 0.2)
    p.oval(x - r * 0.08, y - r * 0.55, 0, r * long_ * 0.58, r * 0.52, b.ramp(c, np.float32(0.5 * t + 0.15)), t * 0.8)
    p.oval(x - r * 0.2, y - r * 0.72, 0, r * long_ * 0.40, r * 0.26, b.ramp(c, np.float32(0.95 * t)), t)
    for k in (-0.4, 0.0, 0.4):
        p.limb([(x + k * r * long_ * 0.5 - r * 0.12, y - r * 0.92), (x + k * r * long_ * 0.5 + r * 0.16, y - r * 0.42)], r * 0.13, "fbe6b4", 0.9)


def _bread(p, x, y, s):
    loaf(p, np.random.default_rng(3), x, y + s * 0.28, s * 0.42, 1.7)


def _mug(p, x, y, s):
    p.shape([(x - s * .30, y - s * .34), (x + s * .18, y - s * .34), (x + s * .16, y + s * .38), (x - s * .28, y + s * .38)], "a8703c", 0.6)
    p.limb(b.curve([(x + s * .17, y - s * .20), (x + s * .42, y - s * .05), (x + s * .16, y + s * .20)], 8), s * 0.10, "a8703c", 0.6)
    for k in (-.18, -.04, .10):
        p.dab(x + k * s, y - s * .38, 0, s * .22, s * .18, "fff4da", 0.95, np.random.default_rng(1))


def _anvil(p, x, y, s):
    p.shape([(x - s * .48, y - s * .20), (x + s * .30, y - s * .22), (x + s * .30, y - s * .02), (x + s * .08, y + s * .06), (x + s * .10, y + s * .22), (x + s * .26, y + s * .36), (x - s * .24, y + s * .36), (x - s * .08, y + s * .22), (x - s * .10, y + s * .04), (x - s * .28, y - s * .04)], "34343f", 0.35)
    p.limb([(x - s * .44, y - s * .18), (x + s * .28, y - s * .20)], s * 0.07, "b9b8bc", 0.95)


def _rose(p, x, y, s):
    for k in range(8):
        a = k * math.pi / 4
        r = s * (0.46 if k % 2 == 0 else 0.26)
        for d, c in ((0.24, "2f5b66"), (-0.24, "e0b25c")):
            p.shape([(x, y), (x + math.cos(a + d) * r * 0.40, y + math.sin(a + d) * r * 0.40), (x + math.cos(a) * r, y + math.sin(a) * r)], c, 0.7)


def bakery(p, rng, x, y, wide, high, roof="straw", wall="cream", wood="brown"):
    """The bakery: a round oven behind an open arch that glows, a counter with loaves under a striped cloth, a wide chimney, flowers."""
    h = m.gabled(p, rng, x, y, wide, high, 0.47, 0.50, wall, wood, roof)
    c = w.WOOD[wood]
    z, W, H = h.front(0.5, 1.0), (h.corner - h.L) * 0.31, high * 0.255                  # the arch with the oven in it
    a = np.linspace(math.pi, 2 * math.pi, 20)
    arch = lambda k: [(z[0] - W * k, z[1])] + [(z[0] + math.cos(q) * W * k, z[1] - H + math.sin(q) * W * 0.62 * k) for q in a] + [(z[0] + W * k, z[1])]
    for i, q in enumerate(np.linspace(math.pi, 2 * math.pi, 12)):                             # stones round the arch
        t = 0.66 - 0.22 * math.cos(q) * -1 + rng.normal(0, 0.06)
        px, py = z[0] + math.cos(q) * W * 1.17, z[1] - H + math.sin(q) * W * 0.62 * 1.24
        p.dab(px, py, q + math.pi / 2, W * 0.34, W * 0.26, m.col(w.STONE["warm"], 0.08), 0.1, rng)
        p.dab(px - 1.5, py - 1.5, q + math.pi / 2, W * 0.30, W * 0.21, m.col(w.STONE["warm"], 0.15 + 0.7 * t), t, rng)
    for d in (-1, 1):
        w.courses(p, rng, [(z[0] + d * W * 1.17 - W * 0.14, z[1] - H), (z[0] + d * W * 1.17 + W * 0.14, z[1] - H), (z[0] + d * W * 1.17 + W * 0.14, z[1]), (z[0] + d * W * 1.17 - W * 0.14, z[1])], w.STONE["warm"], 0.58, 5, 1)
    p.shape(arch(1.0), "3a2630", 0.12)
    p.shape([(z[0] - W * 0.86, z[1]), (z[0] - W * 0.80, z[1] - H * 0.9), (z[0], z[1] - H * 1.28), (z[0] + W * 0.80, z[1] - H * 0.9), (z[0] + W * 0.86, z[1])], "5a3630", 0.2)
    oz = (z[0] + W * 0.05, z[1] - H * 0.86)                                                 # the mouth of the oven
    for k, col_ in ((1.0, "8a4a38"), (0.84, "3b1f24"), (0.72, "5e2c26"), (0.55, "7e3c28"), (0.34, "a45a34")):                 # only embers are painted: the flames are light, and light the game can put out
        p.shape([(oz[0] - W * 0.52 * k, oz[1] + H * 0.20)] + [(oz[0] + math.cos(q) * W * 0.52 * k, oz[1] + H * 0.04 + math.sin(q) * H * 0.40 * k) for q in a] + [(oz[0] + W * 0.52 * k, oz[1] + H * 0.20)], col_, 0.45 if k < 0.8 else 0.25)
    h.out["glows"].append([round(oz[0] - W * 0.42), round(oz[1] - H * 0.36), round(W * 0.84), round(H * 0.54), "arch", "fire"])
    cy = z[1] - H * 0.52                                                                    # the counter
    w.boards(p, rng, [(z[0] - W * 1.12, cy), (z[0] + W * 1.12, cy), (z[0] + W * 1.08, z[1]), (z[0] - W * 1.08, z[1])], c, 0.60, 7)
    p.shape([(z[0] - W * 1.24, cy - 9), (z[0] + W * 1.24, cy - 9), (z[0] + W * 1.20, cy + 5), (z[0] - W * 1.20, cy + 5)], m.col(c, 0.92), 0.88)
    for i, u in enumerate(np.linspace(-0.95, 0.9, 7) + rng.normal(0, 0.03, 7)):
        loaf(p, rng, z[0] + u * W, cy - 8, rng.uniform(17, 23) * high / 640, 1.15 if i % 3 == 0 else 1.7, rng.uniform(0.65, 0.9))
    m.awning(p, rng, (z[0] - W * 1.18, z[1] - H * 1.86), (z[0] + W * 1.18, z[1] - H * 1.86), W * 0.42, H * 0.36, ("c4523f", "f1dfbb"))
    m.window(p, rng, h, h.gable, 0.5, 0.50, wide * 0.062, high * 0.085, 0.64, "arch", None, "d86a5a")
    m.door(p, rng, h, h.side, 0.20, wide * 0.125, high * 0.325, 0.42, "3f7a78")
    m.window(p, rng, h, h.side, 0.62, 0.48, wide * 0.115, high * 0.125, 0.42, "square", "3f7a78", "f0c25a")
    flour = h.side(0.92, 1.0)                                                                   # sacks of flour, a basket
    for i, (dx, r) in enumerate(((-34, 25), (4, 28), (-16, 22))):
        q = (flour[0] + dx, flour[1] - (0 if i < 2 else 36))
        for k, t in ((1.0, 0.18), (0.86, 0.42), (0.55, 0.62)):
            p.dab(q[0] - (1 - k) * 9, q[1] - r * 0.85 - (1 - k) * 7, 0, r * k, r * 1.05 * k, b.ramp(["6a5e62", "a3947e", "d8c7a2", "f3e8c8"], np.float32(t)), t, rng)
        p.limb([(q[0] - 7, q[1] - r * 1.75), (q[0] + 8, q[1] - r * 1.70)], 4, "8a6a48", 0.5)
    m.chimney(p, rng, h, h.R - wide * 0.17, h.top - high * 0.05, h.top + high * 0.30, wide * 0.085)
    h.cover()
    m.hanging_sign(p, rng, h.L - wide * 0.005, h.low + high * 0.055, wide * 0.088, _bread)
    h.out["lamps"].append(w.lantern(p, rng, h.side(0.42, 0)[0], h.low + high * 0.075, high * 0.062))
    return h.out


def smithy(p, rng, x, y, wide, high, roof="rust", wall="stone", wood="tar"):
    """The smithy: low, heavy, of stone, with a wide open front in which the fire stands, a huge chimney, an anvil, horseshoes, tongs, a wheel at the wall."""
    h = m.gabled(p, rng, x, y, wide, high, 0.40, 0.47, wall, wood, roof, timber=True)
    c = w.WOOD[wood]
    a0, a1 = h.side(0.05, 0.14), h.side(0.66, 1.0)                                       # the open front, in the long side
    p.shape([(a0[0], a0[1]), (a1[0], a0[1]), (a1[0], a1[1]), (a0[0], a1[1])], "2b2233", 0.06)
    fw, fh = a1[0] - a0[0], a1[1] - a0[1]
    for _ in range(26):                                                                     # the back of it, red from the fire
        u, v = rng.random(), rng.random()
        t = 0.55 * math.exp(-((u - 0.66) ** 2 + (v - 0.5) ** 2) * 7)
        p.dab(a0[0] + u * fw * 0.94 + 8, a0[1] + v * fh * 0.9 + 6, 0, 28, 17, b.ramp(["35283a", "503238", "6e4238", "8a5a42"], np.float32(t + rng.normal(0, 0.04))), 0.20 + 0.6 * t, rng)
    hx, hy = a0[0] + fw * 0.66, a1[1]
    w.courses(p, rng, [(hx - fw * 0.20, hy - fh * 0.42), (hx + fw * 0.22, hy - fh * 0.42), (hx + fw * 0.23, hy), (hx - fw * 0.21, hy)], w.STONE["dark"], 0.5, 4, 4)
    p.shape([(hx - fw * 0.22, hy - fh * 0.98), (hx + fw * 0.24, hy - fh * 0.98), (hx + fw * 0.16, hy - fh * 0.72), (hx - fw * 0.14, hy - fh * 0.72)], "3a3444", 0.2)
    for k, col_, r in ((0, "4a2628", 0.62), (1, "7c3426", 0.44), (2, "a8542e", 0.26)):       # coals
        for i in range(9):
            u = (i - 4) / 4
            t = fh * 0.30 * r * (1 - 0.55 * abs(u)) * rng.uniform(0.7, 1.15)
            p.leaf(hx + u * fw * 0.15 * r, hy - fh * 0.42 - t * 0.42, -math.pi / 2 + u * 0.35 + rng.normal(0, 0.12), t, t * 0.62, col_, 0.45)
    h.out["glows"].append([round(hx - fw * 0.17), round(hy - fh * 0.74), round(fw * 0.34), round(fh * 0.34), "arch", "fire"])
    ax, ay = a0[0] + fw * 0.24, a1[1]                                                        # anvil on its block
    p.shape([(ax - 26, ay - fh * 0.26), (ax + 26, ay - fh * 0.26), (ax + 30, ay), (ax - 30, ay)], m.col(w.WOOD["brown"], 0.45), 0.45)
    _anvil(p, ax, ay - fh * 0.36, fh * 0.42)
    p.limb([(ax + 4, ay - fh * 0.49), (ax + 40, ay - fh * 0.56)], 5, "9a7452", 0.7)
    p.shape([(ax - 8, ay - fh * 0.54), (ax + 10, ay - fh * 0.56), (ax + 11, ay - fh * 0.46), (ax - 7, ay - fh * 0.45)], "55545e", 0.6)
    for i, u in enumerate((0.04, 0.12, 0.20, 0.30, 0.40)):                                      # tools that hang from the beam
        q = (a0[0] + u * fw + 14, a0[1] + 8)
        l = fh * rng.uniform(0.18, 0.30)
        p.limb([q, (q[0] + 1, q[1] + l)], 3.2, "8f8a90", 0.55)
        p.limb(b.curve([(q[0] - 7, q[1] + l + 13), (q[0] + 1, q[1] + l), (q[0] + 9, q[1] + l + 13)], 6), 3.2, "8f8a90", 0.6)
    for u in (0.03, 0.66):
        m.beam(p, rng, [h.side(u, 0.05), h.side(u, 1.0)], high * 0.036, wood, 0.42)
    m.beam(p, rng, [h.side(0.0, 0.10), h.side(0.70, 0.10)], high * 0.034, wood, 0.40)
    m.door(p, rng, h, h.front, 0.32, wide * 0.125, high * 0.345, 0.58, "7a4a34", arch=False)
    m.window(p, rng, h, h.front, 0.74, 0.44, wide * 0.09, high * 0.11, 0.60, "square", "5a6a78")
    m.window(p, rng, h, h.gable, 0.5, 0.60, wide * 0.055, high * 0.07, 0.60, "round", bars=(1, 1))
    q = h.side(0.86, 0.72)                                                                     # a cart wheel at the wall
    r = high * 0.105
    a = np.linspace(0, 2 * math.pi, 34)
    p.limb(np.stack([q[0] + np.cos(a) * r, q[1] + np.sin(a) * r], 1), 8, m.col(w.WOOD["brown"], 0.35), 0.4)
    p.limb(np.stack([q[0] - 1 + np.cos(a) * r * 1.02, q[1] - 1 + np.sin(a) * r * 1.02], 1)[16:31], 3, m.col(w.WOOD["brown"], 0.9), 0.85)
    for k in range(8):
        p.limb([q, (q[0] + math.cos(k * math.pi / 4 + 0.2) * r, q[1] + math.sin(k * math.pi / 4 + 0.2) * r)], 4.5, m.col(w.WOOD["brown"], 0.5), 0.5)
    p.dab(q[0], q[1], 0, 15, 15, m.col(w.WOOD["brown"], 0.7), 0.7, rng)
    m.chimney(p, rng, h, h.corner + (h.R - h.corner) * 0.50, h.top - high * 0.16, h.top + high * 0.24, wide * 0.13, "dark", pot=False)
    h.cover()
    m.hanging_sign(p, rng, h.L, h.low + high * 0.06, wide * 0.092, _anvil)
    h.out["lamps"].append(w.lantern(p, rng, h.side(0.80, 0)[0], h.low + high * 0.075, high * 0.068))
    return h.out


def inn(p, rng, x, y, wide, high, roof="sea", wall="rose", wood="brown"):
    """The inn: two floors, the upper one hangs over, a balcony along it with nets that dry, many windows, a mug on the sign, a bench before the door."""
    h = m.gabled(p, rng, x, y, wide, high, 0.42, 0.64, wall, wood, roof, back=0.022)
    c = w.WOOD[wood]
    for u in (0.27, 0.73):
        m.window(p, rng, h, h.front, u, 0.25, wide * 0.070, high * 0.095, 0.64, "square", "5f8f8a", "e8785e" if u < 0.5 else None)
    m.window(p, rng, h, h.gable, 0.5, 0.62, wide * 0.062, high * 0.075, 0.64, "arch", "5f8f8a")
    m.door(p, rng, h, h.front, 0.30, wide * 0.125, high * 0.268, 0.60, "a4553c")
    m.window(p, rng, h, h.front, 0.74, 0.71, wide * 0.105, high * 0.10, 0.60, "square", None, "f3d27a", (2, 1))
    for u in (0.16, 0.45, 0.76):
        m.window(p, rng, h, h.side, u, 0.27, wide * 0.062, high * 0.105, 0.42, "square", "5f8f8a")
    for u in (0.22, 0.52):
        m.window(p, rng, h, h.side, u, 0.74, wide * 0.090, high * 0.092, 0.40, "square", None, None, (2, 1))
    fl = h.side(0, 0.50)[1]                                                                     # the balcony on the long side
    a, d = h.side(-0.02, 0.485), h.side(1.04, 0.485)
    for u in (0.04, 0.50, 0.98):
        q = h.side(u, 0.50)
        m.beam(p, rng, [q + (0, 46), q + (18, 6)], high * 0.015, wood, 0.35)
    p.shape([a, d, d + (10, 15), a + (10, 15)], m.col(c, 0.75), 0.75)
    w.boards(p, rng, [a + (8, 13), d + (12, 13), d + (12, 25), a + (8, 25)], c, 0.42, 2, upright=False)
    p.shape([a + (0, 25), d + (4, 25), d + (-4, 52), a + (4, 60)], "221d30", 0.02, 120)
    m.rail(p, rng, a + (10, 4), d + (10, 4), high * 0.078, wood, 0.55, 8)
    top = a[1] - high * 0.070                                                                  # nets over the rail
    n = 15
    x0, x1 = a[0] + (d[0] - a[0]) * 0.34, a[0] + (d[0] - a[0]) * 0.74
    hangs = lambda i, j: (x0 + (x1 - x0) * i / n + rng.normal(0, 1), top + j * high * 0.022 + (1 + 0.5 * math.sin(i * 0.9)) * j * 3.0)
    grid = [[hangs(i, j) for j in range(7)] for i in range(n + 1)]
    for i in range(n + 1):
        for j in range(6):
            for s in (-1, 1):
                if 0 <= i + s <= n:
                    t = 0.62 + rng.normal(0, 0.1) - 0.05 * j
                    p.limb([grid[i][j], grid[i + s][j + 1]], 1.7, b.ramp(["4f5a62", "8a9490", "d4d2b4"], np.float32(np.clip(t, 0, 1))), min(1, t))
    for i in range(1, n, 2):
        p.dab(grid[i][6][0], grid[i][6][1], 0, 10, 9, "c87a4c", 0.7, rng)
    q = h.side(0.80, 1.0)                                                                       # a bench and a barrel table
    w.boards(p, rng, [q + (-44, -30), q + (40, -31), q + (40, -21), q + (-44, -20)], c, 0.72, 2, upright=False)
    for s in (-34, 30):
        m.beam(p, rng, [q + (s, -22), q + (s, 0)], 8, wood, 0.4)
    for i in range(4):                                                                          # mugs on the bench
        if i != 2:
            p.shape([q + (-30 + i * 17, -42), q + (-20 + i * 17, -42), q + (-20 + i * 17, -31), q + (-30 + i * 17, -31)], "c89a62", 0.7)
    m.chimney(p, rng, h, h.R - wide * 0.24, h.top - high * 0.035, h.top + high * 0.18, wide * 0.075)
    m.chimney(p, rng, h, h.corner + wide * 0.01, h.top - high * 0.01, h.top + high * 0.16, wide * 0.060, smoke=False)
    on = h.cover()
    for u in (0.36, 0.70):                                                                     # dormers
        dormer(p, rng, h, on(u, 0.62), wide * 0.115, high * 0.105, roof)
    m.hanging_sign(p, rng, h.L, h.low + high * 0.30, wide * 0.090, _mug)
    h.out["lamps"].append(w.lantern(p, rng, h.front(0.52, 0)[0], h.low + high * 0.345, high * 0.048))
    h.out["lamps"].append(w.lantern(p, rng, h.side(0.66, 0)[0], h.low + high * 0.345, high * 0.048))
    return h.out


def dormer(p, rng, h, z, wide, tall, roof, wall=None):
    """A small window with a roof of its own that looks out of a roof. z: the middle of its sill."""
    W = wide * 0.5
    p.shape([z + (-W * 0.72, 0), z + (-W * 0.72, -tall * 0.52), z + (0, -tall), z + (W * 0.72, -tall * 0.52), z + (W * 0.72, 0)], m.col(w.WOOD[h.wood], 0.5), 0.55)
    m.window(p, rng, h, lambda u, v: np.asarray(z) + (0, -tall * 0.36), 0, 0, wide * 0.42, tall * 0.42, 0.62)
    c = w.THATCH[roof] if roof in w.THATCH else wld_roof.SHINGLE[roof]
    for s, t in ((1, 0.30), (-1, 0.72)):
        a, d = z + (0, -tall * 1.06), z + (s * W * 1.12, -tall * 0.40)
        for k in np.linspace(0, 1, 7):
            q = a * (1 - k) + d * k
            l = t + rng.normal(0, 0.06)
            p.shape([q + (-s * 7, -9), q + (s * 7, -3), q + (s * 8, 8), q + (-s * 6, 5)], m.col(c, 0.10 + 0.74 * l), l)
        p.limb([a + (0, 9), d + (0, 9)], 3, m.col(c, 0.0), 0.02)


def maphouse(p, rng, x, y, wide, high, roof="plum", wall="blue", wood="gray"):
    """The house of the map maker: tall and narrow, a great round window over the door, rolls of maps in a rack, a balcony with a spyglass, a weather vane, a turret."""
    h = m.gabled(p, rng, x, y, wide, high, 0.62, 0.56, wall, wood, roof, back=0.02)
    c = w.WOOD[wood]
    r = (h.corner - h.L) * 0.60                                                                # the great window: over the line of the eaves, half in the gable
    m.window(p, rng, h, h.front, 0.5, -0.06, r, r, 0.68, "round", bars=(3, 3))
    z = h.front(0.5, -0.06)
    p.limb(np.stack([z[0] + np.cos(np.linspace(0, 6.3, 40)) * r * 0.24, z[1] + np.sin(np.linspace(0, 6.3, 40)) * r * 0.24], 1), 4, m.col(c, 0.75), 0.7)
    m.door(p, rng, h, h.front, 0.30, wide * 0.19, high * 0.270, 0.62, "2f6a7a")
    m.window(p, rng, h, h.front, 0.77, 0.66, wide * 0.135, high * 0.095, 0.62, "square", None, "c86a8a", (2, 1))
    q = h.front(0.54, 1.0)                                                                      # maps in a basket by the door
    for i in range(6):
        a = rng.normal(0, 0.22)
        l = high * rng.uniform(0.075, 0.115)
        s = q + (rng.normal(0, 9), -18)
        p.limb([s, s + (math.sin(a) * l, -math.cos(a) * l)], 9, b.ramp(["8a7258", "d8c08e", "f6ead0"], np.float32(0.45 + 0.1 * i)), 0.75)
        p.dab(s[0] + math.sin(a) * l, s[1] - math.cos(a) * l, 0, 8, 6, "8a6a4c", 0.4, rng)
    w.boards(p, rng, [q + (-23, -30), q + (23, -30), q + (18, 0), q + (-18, 0)], w.WOOD["brown"], 0.55, 5)
    for u, v in ((0.5, 0.30), (0.5, 0.74)):
        m.window(p, rng, h, h.side, u, v, wide * 0.105, high * 0.095, 0.42, "arch", None, "e9c765" if v > 0.5 else None)
    on = h.cover()
    tx, ty, tw = h.R - wide * 0.17, h.top + high * 0.12, wide * 0.20                               # the turret with its spyglass
    w.boards(p, rng, [(tx - tw * 0.46, ty - high * 0.13), (tx + tw * 0.46, ty - high * 0.13), (tx + tw * 0.50, ty + high * 0.10), (tx - tw * 0.50, ty + high * 0.07)], c, 0.55, 6)
    m.window(p, rng, h, lambda u, v: np.array([tx, ty - high * 0.055]), 0, 0, tw * 0.42, high * 0.085, 0.6, "arch")
    cone = wld_roof.side([(tx - 3, ty - high * 0.29), (tx + 3, ty - high * 0.29), (tx + tw * 0.70, ty - high * 0.115), (tx - tw * 0.70, ty - high * 0.115)], 0.10, 0.0)
    wld_roof.shingles(p, rng, cone, wld_roof.SHINGLE.get(roof, wld_roof.SHINGLE["plum"]), 0.60, 7, 15, eave=4)
    p.limb([(tx, ty - high * 0.285), (tx, ty - high * 0.345)], 4, "3a3444", 0.4)                    # the vane: a fish
    p.leaf(tx + 4, ty - high * 0.345, 0.0, 44, 17, "c9974c", 0.8)
    p.shape([(tx - 15, ty - high * 0.345), (tx - 30, ty - high * 0.358), (tx - 28, ty - high * 0.332)], "c9974c", 0.7)
    s = (tx - tw * 0.10, ty - high * 0.040)
    k = high / 900.0
    sill = s[1] + 34 * k                                                                        # it stands on a sill of its own, on three legs, and has rings of brass: a spyglass, no plank that came loose
    w.boards(p, rng, [(s[0] - 74 * k, sill), (s[0] + 6, sill), (s[0] + 6, sill + 11), (s[0] - 70 * k, sill + 11)], w.WOOD["brown"], 0.6, 1, upright=False)
    m.beam(p, rng, [(s[0] - 62 * k, sill + 10), (s[0] - 6, sill + 42 * k)], 7, "brown", 0.3)
    mid = (s[0] - 34 * k, s[1] - 12 * k)
    for dx in (-26, 0, 22):
        p.limb([mid, (mid[0] + dx * k, sill)], 4.5, w.col(w.WOOD["brown"], 0.25 + 0.2 * (dx < 0)), 0.4)
    for a_, d_, thick, c_ in ((4, 40, 13, "7c5a34"), (30, 66, 17, "b98440"), (60, 96, 21, "dca850")):
        q0, q1 = (s[0] - a_ * k, s[1] + (10 - a_ * 0.62) * k), (s[0] - d_ * k, s[1] + (10 - d_ * 0.62) * k)
        p.limb([q0, q1], thick * k, m.shade_of(c_, 0.35), 0.4)
        p.limb([(q0[0] - 1, q0[1] - thick * 0.24 * k), (q1[0] - 1, q1[1] - thick * 0.24 * k)], thick * 0.42 * k, m.shade_of(c_, 1.0), 0.92)
        p.oval(q1[0], q1[1], 0.98, 4.5 * k, thick * 0.66 * k, "f6dc8a", 0.95)
    p.oval(s[0] - 98 * k, s[1] + (10 - 98 * 0.62) * k, 0.98, 3 * k, 9 * k, "a8d8e0", 0.95)
    m.hanging_sign(p, rng, h.L, h.low + high * 0.20, wide * 0.13, _rose)
    h.out["lamps"].append(w.lantern(p, rng, h.front(0.12, 0)[0] + 6, h.low + high * 0.30, high * 0.048))
    return h.out


def cottage(p, rng, x, y, wide, high, roof="old", wall="ochre", wood="brown"):
    """A small house for the second row: one door, two windows, a flower box."""
    h = m.gabled(p, rng, x, y, wide, high, 0.45, 0.46, wall, wood, roof)
    m.window(p, rng, h, h.gable, 0.5, 0.62, wide * 0.060, high * 0.08, 0.64, "round")
    m.window(p, rng, h, h.front, 0.5, 0.48, wide * 0.12, high * 0.13, 0.64, "square", "7a9a6a", "e88a7a")
    m.door(p, rng, h, h.side, 0.26, wide * 0.115, high * 0.29, 0.44, "8a5a3a")
    m.window(p, rng, h, h.side, 0.70, 0.48, wide * 0.10, high * 0.12, 0.42, "square", "7a9a6a")
    m.chimney(p, rng, h, h.R - wide * 0.22, h.top - high * 0.06, h.top + high * 0.24, wide * 0.075)
    h.cover()
    h.out["lamps"].append(w.lantern(p, rng, h.side(0.48, 0)[0], h.low + high * 0.08, high * 0.070))
    return h.out


def beacon(p, rng, x, y, wide, high, roof="rust", wall="cream", wood="brown"):
    """The small tower with the lamp in its head: a waist of plaster over stones, a ladder round it, a gallery, and up there a room of glass with a great flame."""
    c = w.WOOD[wood]
    out = {"glows": [], "lamps": [], "smoke": []}
    W0, W1 = wide * 0.30, wide * 0.215
    gy = y - high * 0.66
    on = lambda u, v: np.array([x + (u - 0.5) * 2 * (W1 + (W0 - W1) * v ** 1.6), gy + (y - gy) * v])
    m.plaster(p, rng, on, m.PLASTER[wall], 0.60, 1.6)
    p.shape([on(u, 0) for u in (0.62, 1.0)] + [on(1, v) for v in np.linspace(0, 1, 9)] + [on(0.66, v) for v in np.linspace(1, 0, 9)], "2a2440", 0.05, 100)
    p.shape([on(0.84, v) for v in np.linspace(0, 1, 9)] + [on(1.0, v) for v in np.linspace(1, 0, 9)], "2a2440", 0.04, 90)
    w.courses(p, rng, [on(-0.02, 0.80), on(1.02, 0.80), on(1.04, 1.0), on(-0.04, 1.0)], w.STONE["warm"], 0.52, 4, 7)
    h = type("H", (), {"wood": wood, "out": out, "light": 0.6})()
    for u, v in ((0.42, 0.62), (0.56, 0.32)):
        m.window(p, rng, h, on, u, v, wide * 0.095, high * 0.058, 0.62, "arch")
    m.door(p, rng, h, on, 0.40, wide * 0.20, high * 0.150, 0.62, "8a3f36")
    for v in (0.02, 0.46):
        m.beam(p, rng, [on(0, v) - (4, 0), on(1, v) + (4, 0)], high * 0.016, wood, 0.55)
    # gallery
    gw = wide * 0.40
    for s in (-0.8, -0.3, 0.3, 0.8):
        m.beam(p, rng, [(x + s * W1, gy + high * 0.06), (x + s * gw, gy + 4)], high * 0.012, wood, 0.4)
    p.shape([(x - gw, gy), (x + gw, gy), (x + gw * 1.02, gy + 12), (x - gw * 1.02, gy + 12)], m.col(c, 0.85), 0.8)
    p.shape([(x - gw * 1.02, gy + 12), (x + gw * 1.02, gy + 12), (x + gw * 0.96, gy + 22), (x - gw * 0.96, gy + 22)], m.col(c, 0.25), 0.25)
    # the room of glass
    ty, rw = gy - high * 0.175, wide * 0.225
    p.shape([(x - rw, gy), (x - rw * 0.92, ty), (x + rw * 0.92, ty), (x + rw, gy)], "77705f", 0.45)
    for _ in range(50):
        u, v = rng.uniform(-0.8, 0.8), rng.random()
        t = math.exp(-(u * u * 3 + (v - 0.5) ** 2 * 5))
        p.dab(x + u * rw * 0.9, ty + (gy - ty) * (0.08 + 0.84 * v), -0.8, 15, 7, b.ramp(["6a7280", "8b9290", "aab0a0", "ccc8ae"], np.float32(t + rng.normal(0, 0.08))), 0.5 + 0.4 * t, rng)
    for k, col_ in ((1.0, "8a6a4e"), (0.70, "b08a5c"), (0.40, "d8bd8a")):                               # the great wick on its dish
        p.leaf(x, gy - high * 0.072 - high * 0.016 * (1 - k), -math.pi / 2, high * 0.098 * k, wide * 0.115 * k, col_, 0.6)
    p.shape([(x - wide * 0.07, gy - high * 0.032), (x + wide * 0.07, gy - high * 0.032), (x + wide * 0.03, gy - high * 0.010), (x - wide * 0.03, gy - high * 0.010)], "a5763c", 0.6)
    for s in (-0.98, -0.52, 0.0, 0.52, 0.98):
        m.beam(p, rng, [(x + s * rw, gy), (x + s * rw * 0.92, ty)], wide * 0.026, wood, 0.55 - 0.2 * s)
    m.beam(p, rng, [(x - rw, gy - high * 0.09), (x + rw, gy - high * 0.09)], wide * 0.014, wood, 0.5)
    m.rail(p, rng, (x - gw, gy), (x + gw, gy), high * 0.052, wood, 0.60, 9)
    cone = wld_roof.side([(x - 4, y - high * 0.985), (x + 4, y - high * 0.985), (x + wide * 0.36, ty + high * 0.012), (x - wide * 0.36, ty + high * 0.012)], 0.12, 0.0, 0.05)
    if roof in w.THATCH:
        wld_roof.straw(p, rng, cone, w.THATCH[roof], 0.58, 4, high * 0.02)
    else:
        wld_roof.shingles(p, rng, cone, wld_roof.SHINGLE[roof], 0.60, 8, 19, eave=5)
    p.limb([(x, y - high * 0.975), (x, y - high * 1.0)], 6, "b98a4a", 0.7)
    p.dab(x, y - high * 1.0, 0, 15, 15, "e6b861", 0.85, rng)
    out["lamps"].append([round(x), round(gy - high * 0.075), 2.0, "beacon"])
    out["glows"].append([round(x - rw * 0.9), round(ty + 4), round(rw * 1.8), round((gy - ty) * 0.92)])
    return out


KINDS = {"bakery": (bakery, 860, 780), "smithy": (smithy, 830, 710), "inn": (inn, 900, 900), "maphouse": (maphouse, 600, 900), "cottage": (cottage, 620, 600), "beacon": (beacon, 370, 960)}      # kind: (how, wide, high)

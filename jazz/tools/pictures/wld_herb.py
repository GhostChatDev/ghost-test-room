"""What grows low in a painted world: reeds, grass, flowers, bushes, ferns, water lilies, ivy. All drawn on a wld_brush.Pad; the colours are those of wld_grow.
"""
import math

import numpy as np

import wld_brush as b
import wld_grow as g


def reed(p, rng, x, y, high, lean, w=3.0, tail=False, light=None, colours=g.REED):
    """One reed: a stalk, two or three long leaves that bend over, and on some a brown cat's tail or a feathery plume."""
    l = float(np.clip(rng.beta(2, 2.6) + 0.05, 0, 1)) if light is None else light
    q = np.linspace(0, 1, 7)
    xs, ys = x + lean * q ** 1.8, y - high * q
    p.limb(np.stack([xs, ys], 1), np.linspace(w, w * 0.45, 7), g.col(colours, 0.1 + 0.6 * l), l)
    for _ in range(int(rng.integers(1, 4))):
        k = rng.uniform(0.05, 0.6)
        at = (x + lean * k ** 1.8, y - high * k)
        side = rng.choice((-1, 1))
        long_ = high * rng.uniform(0.28, 0.5)
        t = np.linspace(0, 1, 8)
        lx = at[0] + side * long_ * 0.55 * t ** 1.2 + lean * 0.2 * t
        ly = at[1] - long_ * (1.0 * t - 0.62 * t ** 2.6)
        t2 = float(np.clip(l + (0.16 if side < 0 else -0.06) + rng.normal(0, 0.08), 0, 1))
        p.limb(np.stack([lx, ly], 1), w * 1.5 * np.sin(np.linspace(0.5, math.pi, 8)) ** 0.8 + 0.4, g.col(colours, 0.1 + 0.75 * t2), t2)
    if tail == "cat":
        a = math.atan2(-high, lean * 1.8)
        c, s = math.cos(a), math.sin(a)
        long_, r = high * 0.13 + 8, w * 1.45
        cx, cy = xs[-1] - c * long_ * 0.35, ys[-1] - s * long_ * 0.35
        for off, tone, li in ((0, "5b3d33", 0.15), (-0.32, "8a5a3f", 0.6), (-0.62, "bb8455", 0.95)):
            e = np.linspace(-0.5, 0.5, 6)
            p.limb(np.stack([cx + e * long_ * c + off * r * abs(s), cy + e * long_ * s], 1), r * (2.0 if off == 0 else 0.75) * np.array([.6, .95, 1, 1, .95, .55]), tone, li * (0.6 + 0.4 * l))
        p.limb([(xs[-1], ys[-1]), (xs[-1] + c * long_ * 0.5, ys[-1] + s * long_ * 0.5)], [1.4, 0.8], g.col(colours, 0.5), l)
    elif tail == "plume":
        pale = ["8a7670", "b39d88", "d8c4a6", "f3e6cc"]
        long_ = high * 0.16 + 14
        nod = np.sign(lean or 1) * long_ * 0.30                       # it hangs over to the side to which the stalk leans
        for i in range(26):
            k = i / 25
            px, py = xs[-1] + nod * k ** 1.6 + rng.normal(0, 1.0), ys[-1] + long_ * (0.40 - k * (1 - 0.25 * k))
            wide = 6.5 * math.sin(0.35 + k * 2.6) + 1
            for side in (-1, 0, 1):
                t = float(np.clip(l + 0.12 - side * 0.22 + rng.normal(0, 0.08), 0, 1))
                p.leaf(px + side * wide * 0.55, py, -1.35 + side * 0.42 + 0.35 * np.sign(lean or 1) * k, 15, 4.4, b.ramp(pale, np.float32(t)), t)


def reeds(p, rng, x, y, half, high, count=46, tails="cat", wild=0.5, colours=g.REED, w=3.0, share=0.24):
    """A bed of reeds: high in the middle, dark at the foot, light on the left, some bent over."""
    u = np.clip(rng.normal(0, 0.5, count), -1, 1)
    deep = np.sort(rng.random(count))                        # far ones first
    for i in range(count):
        h = high * (1 - 0.42 * abs(u[i]) ** 1.5) * rng.uniform(0.62, 1.04) * (1.02 - 0.12 * deep[i])
        l = float(np.clip(0.16 + 0.52 * deep[i] - 0.18 * u[i] + rng.normal(0, 0.10), 0.02, 1))
        lean = (0.10 + rng.normal(0, 0.10 + 0.10 * wild) + 0.10 * u[i]) * h
        reed(p, rng, x + u[i] * half, y + 6 * deep[i], h, lean, w * rng.uniform(0.75, 1.25), tails if rng.random() < share else False, l, colours)
    for _ in range(count):                                   # the foot: a dark tangle, so that nothing stands on toes
        px = x + np.clip(rng.normal(0, 0.55), -1.1, 1.1) * half
        l = rng.uniform(0.05, 0.4)
        p.blade(px, y + 8, high * rng.uniform(0.10, 0.30), rng.normal(0, 0.4) * high * 0.2, w * 1.7, g.col(colours, 0.05 + 0.4 * l), l)


def tuft(p, rng, x, y, half, high, count=40, kind="green", w=4.0, spread=0.55, light=0.0):
    """A tuft of grass: blades from one root, dark inside, bright tips on the left."""
    colours = g.GRASS[kind]
    u = np.clip(rng.normal(0, 0.45, count), -1, 1)
    order = np.argsort(rng.random(count) + 0.4 * (1 - np.abs(u)))
    for n_, i in enumerate(order):
        k = n_ / count
        h = high * (1 - 0.38 * u[i] ** 2) * rng.uniform(0.55, 1.05) * (1.05 - 0.35 * k)
        l = float(np.clip(0.10 + 0.55 * k - 0.16 * u[i] + rng.normal(0, 0.09) + light, 0.02, 1))
        p.blade(x + u[i] * half * 0.55, y + 2 + 3 * k, h, (u[i] * spread + rng.normal(0.05, 0.13)) * h, w * rng.uniform(0.7, 1.25), g.col(colours, 0.05 + 0.75 * l), l * 0.75, min(1.0, l + 0.18))


def flower(p, rng, x, y, high, kind, lean=0.0):
    """marigold, iris, daisy, bell, foxglove: a few dabs each, light ones on the left."""
    p.limb([(x, y), (x + lean * 0.4, y - high * 0.55), (x + lean, y - high)], [2.6, 2.0, 1.4], g.col(g.GRASS["green"], 0.35), 0.4)
    hx, hy = x + lean, y - high
    if kind == "marigold":
        for a in np.linspace(0, 2 * math.pi, 6)[:-1] + rng.uniform(0, 1):
            t = 0.6 - 0.35 * math.cos(a) - 0.3 * math.sin(a)
            p.dab(hx + math.cos(a) * 4.6, hy + math.sin(a) * 3.4, a, 8, 6, b.ramp(["d08a24", "f2b632", "ffe070"], np.float32(t)), t, rng)
        p.dab(hx, hy, 0, 5, 4, "a8641c", 0.5, rng)
    elif kind == "daisy":
        for a in np.linspace(0, 2 * math.pi, 9)[:-1]:
            t = 0.65 - 0.3 * math.cos(a) - 0.3 * math.sin(a)
            p.leaf(hx + math.cos(a) * 5, hy + math.sin(a) * 3.8, a, 8, 3.4, b.ramp(["b9b6c8", "e9e4e0", "fffaf0"], np.float32(t)), t)
        p.dab(hx, hy, 0, 5, 4, "e0a838", 0.7, rng)
    elif kind == "iris":
        for a, l_, w_ in ((-2.3, 13, 7), (-0.8, 13, 7), (2.5, 14, 8), (0.6, 14, 8), (1.57, 13, 7), (-1.57, 14, 7)):
            t = 0.55 - 0.35 * math.cos(a) - 0.25 * math.sin(a)
            p.leaf(hx + math.cos(a) * 5.5, hy + math.sin(a) * 6, a, l_, w_, b.ramp(["4d4a96", "7a72c4", "aaa4e6"], np.float32(t)), t)
        p.leaf(hx, hy + 3, 1.57, 6, 3, "f2c84a", 0.8)
    else:                                                    # foxglove, bell: a tower of small bells
        for i in range(11):
            k = i / 10
            side = -1 if i % 2 else 1
            t = 0.55 - side * 0.22 + rng.normal(0, 0.06)
            r = 1.15 - 0.7 * k
            tones = ["9a4a74", "cf7a9c", "f2b2c2"] if kind == "foxglove" else ["4a63a0", "7a97cf", "b4cbee"]
            p.leaf(x + lean * (0.45 + 0.6 * k) + side * 4.5 * r, y - high * (0.45 + 0.62 * k), 1.57 - side * 0.6, 12 * r, 8 * r, b.ramp(tones, np.float32(t)), t)


def bush(p, rng, x, y, half, high, leaf="green", bloom=None, size=5.5):
    """Low clumps, larger ones in the middle; bloom: a colour, and it is in flower."""
    n = 7
    for i in range(n):
        u = -0.8 + 1.6 * i / (n - 1) + rng.normal(0, 0.08)
        r = half * 0.36 * (1.15 - 0.45 * abs(u))
        g.clump(p, rng, x + u * half * 0.75, y - r * 0.55, r * 1.05, 0.8, g.LEAF[leaf], -0.2, size, 0.8, 0.7)
    seats = [(x + u * half * 0.7, y - high * h + half * 0.18, half * r) for u, h, r in ((-0.62, 0.34, 0.30), (0.60, 0.30, 0.32), (-0.30, 0.62, 0.34), (0.32, 0.58, 0.33), (0.0, 0.84, 0.30), (0.02, 0.36, 0.34))]
    for sx, sy, r in seats:
        g.clump(p, rng, sx, sy, r, 0.74, g.LEAF[leaf], 0.02 - 0.12 * (sx - x) / half, size, 1.0, 1.0)
        if bloom:
            for _ in range(int(r * 0.42)):
                a, d = rng.uniform(0, 2 * math.pi), rng.random() ** 0.5 * 0.95
                u, v = math.cos(a) * d, math.sin(a) * d
                t = float(np.clip(0.52 - 0.36 * u - 0.42 * v, 0.05, 1))
                c = b.hexa(bloom)
                for _ in range(3):
                    p.dab(sx + u * r + rng.normal(0, 2.5), sy + v * r * 0.74 + rng.normal(0, 2), rng.uniform(0, 3), 6, 5, np.clip(c * (0.80 + 0.30 * t), 0, 1), t, rng)


def fern(p, rng, x, y, high, leaf="green"):
    for a in rng.permutation(np.linspace(-1.25, 1.25, 11)):
        long_ = high * rng.uniform(0.75, 1.1) * (1 - 0.12 * abs(a))
        t = np.linspace(0, 1, 15)
        xs, ys = x + np.sin(a) * long_ * t ** 1.1, y - long_ * (np.cos(a * 0.8) * t - 0.32 * abs(a) * t ** 2.4)
        l = float(np.clip(0.46 - 0.30 * a + rng.normal(0, 0.1), 0.05, 1))
        p.limb(np.stack([xs, ys], 1), np.linspace(2.4, 0.8, 15), g.col(g.LEAF[leaf], l * 0.6), l * 0.7)
        way = np.arctan2(np.gradient(ys), np.gradient(xs))
        for i in range(2, 15):
            s = high * 0.17 * math.sin(math.pi * (0.12 + 0.80 * t[i])) ** 0.8
            for side in (-1, 1):
                w = way[i] + side * 1.05
                q = float(np.clip(l + side * -0.10 + rng.normal(0, 0.05), 0, 1))
                p.leaf(xs[i] + math.cos(w) * s * 0.5, ys[i] + math.sin(w) * s * 0.5, w, s, s * 0.32, g.col(g.LEAF[leaf], q), q)


def lily(p, rng, x, y, half, count=9, bloom=True):
    """Leaves that lie on the water, seen flat, each with its notch and a lit rim."""
    for _ in range(count):
        px, py, r = x + rng.uniform(-1, 1) * half, y + rng.uniform(-1, 1) * half * 0.10, rng.uniform(16, 34)
        a0 = rng.uniform(0, 6.28)
        a = np.linspace(a0 + 0.25, a0 + 2 * math.pi - 0.25, 18)
        pts = [(px, py)] + [(px + math.cos(v) * r, py + math.sin(v) * r * 0.26) for v in a]
        t = rng.uniform(0.35, 0.75)
        p.shape([(u, v + 3) for u, v in pts], "22383f", 0.0, 150)
        p.shape(pts, g.col(g.LEAF["green"], t * 0.8), t)
        p.limb([(px + math.cos(v) * r * 0.94, py + math.sin(v) * r * 0.24) for v in np.linspace(math.pi, 1.55 * math.pi, 10)], 1.8, g.col(g.LEAF["willow"], 0.95), 1.0)
        if bloom and rng.random() < 0.3:
            for v in np.linspace(-2.7, -0.4, 6):
                k = 0.6 - 0.3 * math.cos(v)
                p.leaf(px + math.cos(v) * 6, py - 4 + math.sin(v) * 6, v, 13, 5.5, b.ramp(["c99ab0", "f2d2d8", "fff6ee"], np.float32(k)), k)


def vines(p, rng, x0, x1, y, drop, leaf="green", count=22):
    """Ivy or moss that hangs down from an edge."""
    for _ in range(count):
        x = rng.uniform(x0, x1)
        long_ = drop * rng.uniform(0.3, 1.0)
        n = max(3, int(long_ / 7))
        xs = x + np.cumsum(rng.normal(0, 1.4, n))
        for i in range(n):
            t = float(np.clip(0.62 - 0.4 * i / n + rng.normal(0, 0.12), 0.03, 1))
            p.leaf(xs[i] + rng.normal(0, 4), y + i * 7, rng.normal(1.4, 0.7), 11, 7, g.col(g.LEAF[leaf], t), t)

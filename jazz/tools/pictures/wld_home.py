"""Houses with a face of their own for a painted world: a gable to the left, the long side with its roof to the right, and what makes each somebody's: ovens, shutters, awnings, balconies, a great round window.

    gabled(p, rng, x, y, wide, high, ...)  paints walls and roof and gives the planes back:  .front(u, v) .side(u, v) .gable(u, v)      u along, v from the eave down to the floor, 0 to 1
    window, door, awning, balcony, chimney, dormer    are laid on such a plane;  out: what the game lights ({"glows", "lamps", "smoke"} as in wld_built)
The houses themselves: wld_homes.py. x: the middle, y: the floor.
"""
import math
from types import SimpleNamespace

import numpy as np

import wld_brush as b
import wld_built as w
import wld_grow as g
import wld_roof

PLASTER = {"cream": ["6b5e64", "95857c", "c2ad92", "e2cfab", "f7ebcc"], "rose": ["6a545e", "996f70", "c5927f", "e2b698", "f6dabb"], "blue": ["4c5a70", "6e8294", "97aeb4", "c0d0c8", "e6ead9"], "ochre": ["6a5450", "9a7856", "c89f5e", "e4c37e", "f8e4ae"], "green": ["4e5f5c", "71877a", "9aac90", "c2cbaa", "e6e5c8"], "stone": w.STONE["warm"]}


def col(ramp, t):
    return b.ramp(ramp, np.float32(min(max(t, 0.0), 1.0)))


def shade_of(colour, t):
    """A bright paint in the light t: darker and cooler in the shade."""
    c = b.hexa(colour)
    return np.clip(b.mix(c * np.array([0.50, 0.46, 0.60]), c * 1.12, float(np.clip(t, 0, 1))), 0, 1)


def plaster(p, rng, on, colours, light, bricks=0.5):
    """A wall somebody laid on by hand: patches, a few cracks, now and then the bricks show through. on(u, v): its plane."""
    rim = [on(u, 0) for u in np.linspace(0, 1, 8)] + [on(1, v) for v in np.linspace(0, 1, 6)] + [on(u, 1) for u in np.linspace(1, 0, 8)] + [on(0, v) for v in np.linspace(1, 0, 6)]
    p.shape(rim, col(colours, 0.14 + 0.72 * light), light)
    wide, tall = np.linalg.norm(on(1, .5) - on(0, .5)), np.linalg.norm(on(.5, 1) - on(.5, 0))
    patch = b.noise((64, 64), 22, rng, 4)
    for _ in range(int(wide * tall / 260)):
        u, v = rng.uniform(0.02, 0.98), rng.uniform(0.02, 0.98)
        t = light + (patch[int(v * 63), int(u * 63)] - 0.5) * 0.42 - 0.12 * (v > 0.86) + rng.normal(0, 0.03)
        z = on(u, v)
        r = min(24.0, wide * 0.10, tall * 0.12) * rng.uniform(0.5, 1.0) * min(1.0, 8 * min(u, 1 - u) + 0.25)
        p.dab(z[0], z[1], rng.normal(0, 0.5), r, r * 0.5, col(colours, 0.14 + 0.72 * t), t, rng)
    for _ in range(int(3 * bricks * wide / 120)):                                         # where it fell off
        u, v = rng.uniform(0.08, max(0.10, 0.90 - 60 / max(wide, 1))), rng.uniform(0.35, 0.84)
        for i in range(3):
            for j in range(int(rng.integers(2, 4))):
                z = on(u, v) + ((j + 0.5 * (i % 2)) * 17, i * 9)
                t = light * 0.8 + rng.normal(0, 0.08)
                p.shape([z, z + (14, 0), z + (14, 6.5), z + (0, 6.5)], b.ramp(["5a3d3f", "8c5a4c", "b87c5c"], np.float32(np.clip(t, 0, 1))), t)
    for _ in range(int(wide / 90)):
        u, v = rng.uniform(0.1, 0.9), rng.uniform(0.05, 0.7)
        z = on(u, v)
        q = np.cumsum(np.vstack([z, rng.normal((0, 9), (5, 4), (4, 2))]), 0)
        p.limb(q, [1.6, 1.4, 1.2, 1.0, 0.7], col(colours, 0.05), light * 0.4)


def beam(p, rng, points, wide, wood, light):
    """A beam: dark below, a worn light edge above."""
    q = np.asarray(points, float)
    c = w.WOOD[wood]
    p.limb(q + (1.5, 2.5), wide * 1.12, w.col(c, 0.0), 0.02)
    p.stroke(b.curve(q, 6) if len(q) > 2 else [q[0], (q[0] + q[1]) / 2, q[1]], wide, w.col(c, 0.08 + 0.60 * light), light, rng)
    d = q[-1] - q[0]
    up = np.array([d[1], -d[0]]) / max(np.linalg.norm(d), 1)
    up = up if up[1] < 0 or (abs(up[1]) < 0.1 and up[0] < 0) else -up
    p.limb(q + up * wide * 0.36, wide * 0.16, w.col(c, 0.35 + 0.62 * light), min(1.0, light + 0.25))


def gabled(p, rng, x, y, wide, high, gable=0.42, eave=0.46, wall="cream", wood="brown", roof="straw", timber=True, light=0.62, over=0.05, base="stone", back=0.03, side_wall=None, dip=0.05):
    """Walls and roof. gable: its part of the width; eave: how high the walls are, in parts of the height. roof: a word of THATCH, or of SHINGLE."""
    L, R = x - wide * 0.5 + wide * over, x + wide * 0.5 - wide * over
    corner = L + (R - L) * gable
    top, low = y - high, y - high * eave
    rise = high * back                                                                 # the long side goes away a little: its floor climbs
    apex = np.array([L + (corner - L) * 0.5, top + high * 0.03])
    end = np.array([R - (corner - L) * 0.26, top + high * 0.03 + rise * 0.3])
    front = lambda u, v: np.array([L + (corner - L) * u, low + (y - low) * v])
    side = lambda u, v: np.array([corner + (R - corner) * u, low - rise * 0.4 * u + (y - rise * 0.35 * u - low + rise * 0.4 * u) * v])
    out = {"glows": [], "lamps": [], "smoke": []}
    colours = PLASTER.get(wall)

    def tri(u, v):                                                                     # the triangle over the front: v 0 at the apex
        m = 0.5 + (u - 0.5) * v
        return np.array([L + (corner - L) * m, apex[1] + (low - apex[1]) * v])

    for on, l in ((side, light - 0.30), (front, light)):
        if colours is not None and (on is front or side_wall is None):
            plaster(p, rng, on, colours, l)
        else:
            q = [on(0, 0), on(1, 0), on(1, 1), on(0, 1)]
            w.boards(p, rng, q, w.WOOD[side_wall or (wall if wall in w.WOOD else wood)], l, max(5, int(np.linalg.norm(q[1] - q[0]) / 30)), worn=0.3)
    if colours is not None and timber != "boards":
        plaster(p, rng, tri, colours, light + 0.02, 0)
    else:
        n = max(6, int((corner - L) / 26))
        p.shape([tri(0, 1), tri(0.5, 0), tri(1, 1)], w.col(w.WOOD[wood], 0.1), 0.1)
        for i in range(n):
            u0, u1 = i / n + 0.004, (i + 1) / n - 0.004
            t = light + rng.normal(0, 0.07)
            hat = lambda m: apex[1] + (low - apex[1]) * abs(m - 0.5) * 2
            X = lambda m: L + (corner - L) * m
            p.shape([(X(u0), hat(u0)), (X(u1), hat(u1)), (X(u1), low), (X(u0), low)], w.col(w.WOOD[wood], 0.12 + 0.68 * t), t)
            for _ in range(3):
                m = rng.uniform(u0, u1)
                p.limb([(X(m), hat(m) + 4), (X(m), low - 2)], rng.uniform(1, 2.6), w.col(w.WOOD[wood], 0.12 + 0.68 * t + rng.normal(0, 0.12)), t)
    bw = high * 0.020
    if base:                                                                            # a foot of stones
        for on, l in ((side, light - 0.32), (front, light - 0.05)):
            q = [on(-0.01, 0.86), on(1.01, 0.86), on(1.01, 1.0), on(-0.01, 1.0)]
            w.courses(p, rng, q, w.STONE["warm" if base == "stone" else base], l, 2, max(4, int(np.linalg.norm(q[1] - q[0]) / 34)))
    if timber:
        for on, l, many in ((side, light - 0.26, 3), (front, light, 2)):
            for u in np.linspace(0, 1, many + 1):
                beam(p, rng, [on(u, 0), on(u, 0.87 if base else 1.0)], bw, wood, l)
            for v in ((0.02, 0.86) if base else (0.02, 0.98)):
                beam(p, rng, [on(0, v), on(1, v)], bw, wood, l)
        for u0, u1 in ((0.10, 0.36), (0.90, 0.64)):
            beam(p, rng, [tri(u0, 1.0) + (0, -2), tri(u1 * 0.6 + 0.2, 0.56)], bw * 0.8, wood, light)
        beam(p, rng, [tri(0.08, 0.58), tri(0.92, 0.58)], bw, wood, light)
    # the shade of the roof on the walls
    for on, deep in ((side, 0.26), (front, 0.0)):
        for much, a in ((deep, 110), (deep * 0.6, 120)):
            if much:
                p.shape([on(u, -0.02) for u in np.linspace(0, 1, 12)] + [on(u, much + rng.uniform(-0.03, 0.03)) for u in np.linspace(1, 0, 12)], "241f34", 0.04, a)
    house = SimpleNamespace(front=front, side=side, gable=tri, L=L, R=R, corner=corner, low=low, top=top, apex=apex, end=end, out=out, wood=wood, light=light, bw=bw, wide=wide, high=high, rng=rng, y=y)

    def cover():
        """The roof comes last: it hangs over what is painted on the walls."""
        o = wide * over
        thick = high * 0.034
        ends = [apex + (0, 0), end, np.array([R + o, low - rise + high * 0.045]), np.array([corner + o * 0.62, low + high * 0.045])]
        on = wld_roof.side(ends, dip, 0.02)
        straw = roof in w.THATCH
        c = w.THATCH[roof] if straw else wld_roof.SHINGLE[roof]
        lw = wide * 0.012
        for s, foot, l in ((-1, (L - o * 0.62, low + high * 0.045), light + 0.06),):                 # the edge of the far side over the gable
            q = [apex + (0, thick * 0.2), (apex + foot) / 2 + (high * dip * 0.10, high * dip * 0.16), np.array(foot)]
            line = b.curve(q, 14)
            for k, (d, t) in enumerate(((thick * 1.0, -0.36), (thick * 0.72, -0.1), (thick * 0.42, 0.16))):
                p.limb(line + (thick * 0.30 - k * thick * 0.18, thick * 0.35 - k * thick * 0.22), d, col(c, 0.12 + 0.76 * (l + t)), l + t)
            if straw:
                for m in rng.random(int(np.linalg.norm(q[0] - q[2]) * 1.1)):
                    z = line[int(m * (len(line) - 1))]
                    t = l + rng.normal(0, 0.10)
                    v = rng.uniform(-0.5, 0.5)
                    p.limb([z + (v * thick * 0.7 - 5, v * thick * 0.6 - 9), z + (v * thick * 0.7 + 2, v * thick * 0.6 + 7)], [2.4, 1.6], col(c, 0.12 + 0.76 * (t - v * 0.5)), t - v * 0.5)
        if straw:
            wld_roof.straw(p, rng, on, c, light - 0.06, 5, thick * 0.75)
            wld_roof.roll(p, rng, on, high * 0.034, c, light + 0.05, 4 if on.wide > 330 else 3)
        else:
            wld_roof.shingles(p, rng, on, c, light - 0.06, max(6, int(on.tall / 26)), 26, eave=lw)
            for k in np.linspace(0, 1, int(np.linalg.norm(apex - end) / 22)):                             # caps on the ridge
                z = apex * (1 - k) + end * k + (0, on.tall * 0.02 * 4 * k * (1 - k))
                t = light + 0.12 + rng.normal(0, 0.07)
                p.shape([z + (-13, 6), z + (-11, -6), z + (11, -7), z + (13, 5)], col(c, 0.12 + 0.76 * t), t)
        q = [ends[0] + (0, thick * 0.1), (ends[0] + ends[3]) / 2 + (-high * dip * 0.08, high * dip * 0.30), ends[3]]                     # the near edge over the gable
        line = b.curve(q, 14)
        for d, t, m in ((thick * 1.0, -0.40, 0.42), (thick * 0.62, -0.14, 0.20), (thick * 0.30, 0.10, 0.0)):
            p.limb(line + (-thick * m * 0.7, thick * m), d, col(c, 0.12 + 0.76 * (light + t)), light + t)
        if straw:
            for m in rng.random(int(np.linalg.norm(q[0] - q[2]) * 1.2)):
                z = line[int(m * (len(line) - 1))]
                v = rng.uniform(-0.3, 0.7)
                t = light - 0.10 - v * 0.42 + rng.normal(0, 0.08)
                p.limb([z + (-v * thick * 0.6 + 4, v * thick * 0.6 - 8), z + (-v * thick * 0.6 - 2, v * thick * 0.7 + 7)], [2.4, 1.4], col(c, 0.12 + 0.76 * t), t)
        return on

    house.cover = cover
    return house


# --- what is laid on a wall ---------------------------------------------------------------------------------------------------------------
def window(p, rng, h, on, u, v, wide, tall, light=0.6, form="square", shutters=None, box=None, bars=(1, 1)):
    """A window on a wall, u, v: its middle. form: square, arch or round. shutters: a colour; box: a word of LEAF, flowers on the sill."""
    z = on(u, v)
    c = w.WOOD[h.wood]
    s = max(3.0, wide * 0.07)
    if form == "round":
        way = np.linspace(0, 2 * math.pi, 40)
        ring = lambda r: np.stack([z[0] + np.cos(way) * wide * 0.5 * r, z[1] + np.sin(way) * tall * 0.5 * r], 1)
    else:
        def ring(r):
            W, H = wide * 0.5 * r, tall * 0.5 * r
            if form == "square":
                return [(z[0] - W, z[1] - H), (z[0] + W, z[1] - H), (z[0] + W, z[1] + H), (z[0] - W, z[1] + H)]
            a = np.linspace(math.pi, 2 * math.pi, 18)
            return [(z[0] - W, z[1] + H)] + [(z[0] + math.cos(q) * W, z[1] - H + W * 0.9 + math.sin(q) * W * 0.9) for q in a] + [(z[0] + W, z[1] + H)]
    grow = 1 + 2.4 * s / wide
    p.shape([(q[0] + 2, q[1] + 4) for q in ring(grow * 1.03)], "2a2436", 0.05, 170)
    p.shape(ring(grow), w.col(c, 0.35 + 0.55 * light), light + 0.12)
    p.shape(ring(1.0), "474a62", 0.30)
    for _ in range(int(6 + wide * tall / 500)):                                            # sky and room in the glass
        a, r = rng.uniform(0, 2 * math.pi), rng.random() ** 0.6 * 0.36
        q = z + (math.cos(a) * r * wide, math.sin(a) * r * tall)
        p.dab(q[0], q[1], -0.7, wide * 0.18, tall * 0.05 + 2, b.ramp(["3b3d56", "5f6a82", "8fa3ae", "c2ccc4"], np.float32(rng.random() ** 1.5)), 0.42, rng)
    for i in range(1, bars[0] + 1):
        k = i / (bars[0] + 1) * 2 - 1
        half = tall * 0.5 * (math.sqrt(1 - k * k) if form == "round" else 1.0)
        p.limb([(z[0] + k * wide * 0.5, z[1] - half), (z[0] + k * wide * 0.5, z[1] + half)], s * 0.62, w.col(c, 0.35 + 0.5 * light), light)
    for i in range(1, bars[1] + 1):
        k = i / (bars[1] + 1) * 2 - 1
        half = wide * 0.5 * (math.sqrt(1 - k * k) if form == "round" else 1.0)
        p.limb([(z[0] - half, z[1] + k * tall * 0.5), (z[0] + half, z[1] + k * tall * 0.5)], s * 0.62, w.col(c, 0.35 + 0.5 * light), light)
    if form == "round":
        p.limb(ring(1.02), s * 0.9, w.col(c, 0.25 + 0.5 * light), light)
        p.limb(ring(1.07)[17:33], s * 0.5, w.col(c, 0.95), min(1, light + 0.35))
    else:
        p.shape([(z[0] - wide * 0.62, z[1] + tall * 0.5), (z[0] + wide * 0.62, z[1] + tall * 0.5), (z[0] + wide * 0.64, z[1] + tall * 0.5 + s * 1.4), (z[0] - wide * 0.64, z[1] + tall * 0.5 + s * 1.4)], w.col(c, 0.82 * light + 0.2), light + 0.2)
    if shutters:
        for d in (-1, 1):
            x0, x1 = z[0] + d * (wide * 0.5 + s * 1.2), z[0] + d * (wide * 0.98 + s * 1.2)
            y0, y1 = z[1] - tall * 0.5, z[1] + tall * 0.5
            p.shape([(x0 + 3, y0 + 5), (x1 + 3, y0 + 5), (x1 + 3, y1 + 5), (x0 + 3, y1 + 5)], "2a2436", 0.05, 160)
            p.shape([(x0, y0 - 2), (x1, y0 - 2), (x1, y1 + 2), (x0, y1 + 2)], shade_of(shutters, light), light)
            for _ in range(7):
                m = rng.uniform(min(x0, x1) + 2, max(x0, x1) - 2)
                t = light + rng.normal(0, 0.12)
                p.limb([(m, y0), (m, y1)], rng.uniform(1.4, 4), shade_of(shutters, t), t)
            for k in (0.18, 0.80):
                p.limb([(x0, y0 + tall * k), (x1, y0 + tall * k)], s * 0.8, shade_of(shutters, light + 0.22), light + 0.2)
    if box:
        yy = z[1] + tall * 0.5 + s * 1.5
        w.boards(p, rng, [(z[0] - wide * 0.60, yy), (z[0] + wide * 0.60, yy), (z[0] + wide * 0.56, yy + wide * 0.22), (z[0] - wide * 0.56, yy + wide * 0.22)], c, light * 0.8, 2, upright=False)
        g.clump(p, rng, z[0], yy - 1, wide * 0.62, 0.30, g.LEAF["green"], 0.05, 5, 0.8)
        for _ in range(int(wide / 5)):
            t = rng.uniform(0.45, 1.0)
            p.dab(z[0] + rng.normal(0, wide * 0.30), yy - 4 + rng.normal(0, 6), 0, 7, 6, shade_of(box, t), t, rng)
    h.out["glows"].append([round(float(z[0] - wide * 0.5)), round(float(z[1] - tall * 0.5)), round(wide), round(tall)] + (["round"] if form == "round" else ["arch"] if form == "arch" else []))


def door(p, rng, h, on, u, wide, tall, light=0.6, colour=None, arch=True):
    z = on(u, 1.0)
    W = wide * 0.5
    a = np.linspace(math.pi, 2 * math.pi, 14)
    ring = lambda k: [(z[0] - W * k, z[1])] + ([(z[0] + math.cos(q) * W * k, z[1] - tall + W * 0.6 + math.sin(q) * (W * 0.6 + W * (k - 1))) for q in a] if arch else [(z[0] - W * k, z[1] - tall - W * (k - 1)), (z[0] + W * k, z[1] - tall - W * (k - 1))]) + [(z[0] + W * k, z[1])]
    p.shape(ring(1.24), w.col(w.WOOD[h.wood], 0.25 + 0.55 * light), light + 0.08)
    p.shape(ring(1.0), shade_of(colour or "6a4a3a", light - 0.1), light)
    for i in range(5):
        m = -0.8 + 1.6 * i / 4
        t = light + rng.normal(0, 0.10)
        top = tall - (W * 0.6 * (1 - math.sqrt(1 - m * m * 0.98)) if arch else 0) - 3
        p.limb([(z[0] + m * W, z[1] - 1), (z[0] + m * W, z[1] - top)], W * 0.32, shade_of(colour or "7a5642", t), t)
    for i in range(4):
        m = -0.6 + 0.4 * i
        p.limb([(z[0] + m * W, z[1] - 1), (z[0] + m * W, z[1] - tall * 0.93)], 1.8, "2a2230", 0.05)
    for k in (0.24, 0.74):
        p.limb([(z[0] - W * 0.95, z[1] - tall * k), (z[0] + W * 0.35, z[1] - tall * k)], 5.0, w.col(w.WOOD["tar"], 0.3), 0.35)
    p.dab(z[0] + W * 0.62, z[1] - tall * 0.46, 0, 8, 8, "d9b070", 0.8, rng)


def awning(p, rng, a, d, out_, drop, colours, light=0.75, folds=8):
    """A cloth over a shop: stripes from a to d along the wall, it comes out and down, its lower rim in scallops."""
    a, d = np.asarray(a, float), np.asarray(d, float)
    for i in range(folds):
        u0, u1 = i / folds, (i + 1) / folds
        t = light - 0.18 * u0 + 0.06 * (i % 2)
        q = [a * (1 - u0) + d * u0, a * (1 - u1) + d * u1]
        f = lambda u: a * (1 - u) + d * u + ((u - 0.5) * out_ * 0.5, drop)
        p.shape([q[0], q[1], f(u1), f(u0)], shade_of(colours[i % 2], t), t)
        m = (f(u0) + f(u1)) / 2
        r = np.linalg.norm(f(u1) - f(u0)) / 2
        p.shape([f(u0), f(u1)] + [(m[0] + math.cos(k) * r, m[1] + math.sin(k) * r * 0.75) for k in np.linspace(0, math.pi, 8)], shade_of(colours[i % 2], t - 0.18), t - 0.14)
        p.limb([q[0] + (2, 0), f(u0) + (2, 0)], 3, shade_of(colours[i % 2], t + 0.25), min(1, t + 0.2))
    p.limb([a + (-0.25 * out_, drop) + (0, 1), d + (0.25 * out_, drop) + (0, 1)], 2.5, "33283a", 0.15)


def chimney(p, rng, h, x, y0, y1, wide, stone="warm", smoke=True, pot=True):
    q = [(x - wide * 0.46, y0), (x + wide * 0.46, y0), (x + wide * 0.54, y1), (x - wide * 0.54, y1)]
    w.courses(p, rng, q, w.STONE[stone], h.light - 0.05, max(3, int((y1 - y0) / 22)), 3)
    p.shape([(x + wide * 0.2, y0), (x + wide * 0.46, y0), (x + wide * 0.54, y1), (x + wide * 0.24, y1)], "231f33", 0.05, 90)
    w.courses(p, rng, [(x - wide * 0.60, y0 - wide * 0.16), (x + wide * 0.60, y0 - wide * 0.16), (x + wide * 0.60, y0 + wide * 0.10), (x - wide * 0.60, y0 + wide * 0.10)], w.STONE[stone], h.light + 0.12, 1, 3)
    if pot:
        p.shape([(x - wide * 0.20, y0 - wide * 0.55), (x + wide * 0.20, y0 - wide * 0.55), (x + wide * 0.26, y0 - wide * 0.14), (x - wide * 0.26, y0 - wide * 0.14)], "a55f45", 0.55)
        p.limb([(x - wide * 0.13, y0 - wide * 0.52), (x - wide * 0.17, y0 - wide * 0.16)], wide * 0.10, "d99a70", 0.85)
        p.limb([(x - wide * 0.24, y0 - wide * 0.55), (x + wide * 0.24, y0 - wide * 0.55)], wide * 0.09, "c07a56", 0.7)
    if smoke:
        h.out["smoke"].append([round(x), round(y0 - wide * (0.62 if pot else 0.2))])


def rail(p, rng, a, d, high, wood, light=0.6, posts=6):
    """A balustrade from a to d."""
    a, d = np.asarray(a, float), np.asarray(d, float)
    for u in np.linspace(0, 1, posts):
        z = a * (1 - u) + d * u
        beam(p, rng, [z, z - (0, high)], high * 0.13, wood, light)
    for k in (1.0, 0.45):
        beam(p, rng, [a - (6, high * k), d + (6, -high * k)], high * (0.15 if k == 1.0 else 0.10), wood, light + 0.08)


def hanging_sign(p, rng, x, y, size, paint_it, wood="tar", side=-1):
    """A board on an iron arm; paint_it(p, x, y, size) puts the picture on it: no letters, every child must understand it."""
    beam(p, rng, [(x, y), (x + side * size * 1.15, y)], size * 0.09, wood, 0.5)
    p.limb(b.curve([(x, y + size * 0.5), (x + side * size * 0.35, y + size * 0.35), (x + side * size * 0.55, y + 2)], 8), 3, w.col(w.WOOD[wood], 0.3), 0.3)
    cx, cy = x + side * size * 0.62, y + size * 0.72
    for d in (-0.3, 0.3):
        p.limb([(cx + d * size, y + 2), (cx + d * size, cy - size * 0.40)], 2, w.col(w.WOOD[wood], 0.4), 0.4)
    a = np.linspace(0, 2 * math.pi, 28)
    for r, t in ((0.54, 0.30), (0.47, 0.75)):
        p.shape(np.stack([cx + np.cos(a) * size * r, cy + np.sin(a) * size * r * 0.86], 1), w.col(w.WOOD["brown"], t), t)
    paint_it(p, cx, cy, size * 0.62)

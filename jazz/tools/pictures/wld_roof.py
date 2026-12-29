"""Roofs of a painted world: straw that is straw when one looks close, shingles, the roll on the ridge, eaves that curl up at their ends.

A roof side is a function on(u, v): u along, 0 to 1, v from the ridge down to the eave, 0 to 1  -> a place on the pad. side() makes one from four corners.
    on = side([ridge left, ridge right, eave right, eave left], hollow=0.06, sag=0.03)
    straw(p, rng, on, colours, light)          shingles(p, rng, on, colours, light)          both paint the whole side, with its cut edge
"""
import math

import numpy as np

import wld_brush as b
import wld_grow as g

SHINGLE = {"cedar": ["46404a", "665859", "8d7464", "b3957a", "d8bd9c"], "rust": ["523a42", "7c4b47", "a86650", "cb8c66", "ebb98c"], "sea": ["34495a", "49677a", "678a94", "93afae", "c9d3c4"],
           "moss": ["414f4a", "5d7058", "838e5f", "aeae77", "d6cf9e"], "plum": ["423a54", "5f5070", "86708a", "b295a2", "dcc2bd"]}


def side(quad, hollow=0.06, sag=0.03, curl=0.0):
    """A side of a roof. hollow: it bends inward between ridge and eave; sag: the ridge hangs through; curl: the ends of the eave go up. All in parts of its height."""
    a, c, d, e = (np.asarray(q, float) for q in quad)
    tall = np.linalg.norm((d + e) / 2 - (a + c) / 2)
    wide = max(np.linalg.norm(d - e), 1.0)

    def on(u, v):
        q = (a * (1 - u) + c * u) * (1 - v) + (e * (1 - u) + d * u) * v
        low = hollow * tall * math.sin(math.pi * min(max(v, 0.0), 1.0)) + sag * tall * 4 * u * (1 - u) * (1 - v) - curl * tall * abs(2 * u - 1) ** 4 * max(v, 0.0) ** 2
        return q + (0, low)

    on.wide, on.tall = wide, tall
    return on


def outline(on, n=16):
    return [on(u, 0) for u in np.linspace(0, 1, n)] + [on(1, v) for v in np.linspace(0, 1, n)] + [on(u, 1) for u in np.linspace(1, 0, n)] + [on(0, v) for v in np.linspace(1, 0, n)]


def straw(p, rng, on, colours, light, rows=5, eave=20.0, moss=0.3, fall=0.14):
    """Straw in courses, laid as a thatcher lays it: from the eave up, each course over the one below, with cut ends that stand out, a shade under them, and straws that nobody combed."""
    wide, tall = on.wide, on.tall
    n = lambda cell, o=3: b.line_noise(512, cell, rng, o) - 0.5
    sink, patch = n(150), n(120, 4)
    wet = b.noise((128, 128), 60, rng, 4, (1, 1.4))
    at = lambda line, u: float(line[int(min(max(u, 0.0), 0.999) * 512)])
    p.shape(outline(on), b.ramp(colours, np.float32(0.10 + 0.55 * light)), light * 0.8)

    def tone(u, v, t):
        c = b.ramp(colours, np.float32(np.clip(0.10 + 0.78 * t, 0, 1)))
        w = float(wet[int(min(max(v, 0.0), 0.99) * 127), int(min(max(u, 0.0), 0.99) * 127)]) + 0.12 * v
        if moss and w > 0.86 - moss * 0.40:
            c = b.mix(c, b.ramp(g.LEAF["green"], np.float32(0.08 + t * 0.75)), min(0.60, (w - 0.86 + moss * 0.40) * 3.0))
        return c

    plane = lambda u, v: light - fall * (v - 0.35) + at(patch, u) * 0.18
    course = 1.0 / rows
    for k in range(rows, -1, -1):
        wave = n(46, 3) * 0.26 + n(16, 2) * 0.10                                       # its lower end is no ruler
        low = lambda u: (k + at(wave, u)) * course + at(sink, u) * 0.03
        if k < rows:                                                                    # the shade it throws on the one below
            for u in rng.random(int(wide * 0.50)):
                v = low(u)
                q = [on(u, min(1.0, v - 0.01)), on(u + rng.normal(0, 0.002), min(1.0, v + course * rng.uniform(0.10, 0.30)))]
                p.limb([q[0], (q[0] + q[1]) / 2, q[1]], [4.5, 3.4, 0.8], tone(u, v, max(0.02, plane(u, v) - 0.34)), max(0.0, plane(u, v) - 0.30))
        lanes = ((0.45, 3.6, -0.13, 0.04), (0.95, 2.5, -0.02, 0.075), (0.75, 1.7, 0.07, 0.10))   # broad dark ones below, then thinner and lighter ones
        for much, thick, up, differs in lanes:
            for u in rng.random(int(wide * much)):
                bundle = math.sin(u * wide / 15.0 + 2.2 * math.sin(u * wide / 47.0))          # straws come in bundles
                v1 = low(u) + rng.normal(0, 0.035) * course * 2 - 0.05 * course * (bundle < -0.5)
                v0 = v1 - course * rng.uniform(0.55, 1.35)
                if v1 <= 0.0:
                    continue
                lean = rng.normal(0, 0.0035) + 0.0022 * bundle
                q = [on(u + lean * s, min(max(v0 + (v1 - v0) * s, 0.0), 1.0)) for s in (0.0, 0.35, 0.7, 1.0)]
                t = plane(u, v1) + up + 0.07 * bundle + rng.normal(0, differs)
                p.limb(q, thick * np.array([0.5, 0.95, 1.0, 0.85]), tone(u, v1, t), t)
                if thick < 3 and rng.random() < 0.55:                                      # its cut end catches the light
                    p.limb([q[2] * 0.25 + q[3] * 0.75, q[3]], thick * 0.95, tone(u, v1, min(1.0, t + 0.22)), min(1.0, t + 0.24))
    for _ in range(int(wide / 16)):                                                    # few that nobody combed
        u, v = rng.random(), rng.uniform(0.08, 0.92)
        z = on(u, v)
        a = math.pi / 2 + rng.normal(0, 0.5)
        r = rng.uniform(10, 26)
        t = plane(u, v) + (0.26 if rng.random() < 0.7 else -0.25)
        p.limb([z, z + (math.cos(a) * r * 0.6, math.sin(a) * r * 0.5), z + (math.cos(a) * r, math.sin(a) * r)], [1.7, 1.5, 0.8], tone(u, v, t), t)
    hang = 0.75 + 0.5 * (n(40, 3) + 0.5)
    for deep, t, thick in ((1.10, -0.42, 4.2), (0.85, -0.20, 3.4), (0.62, 0.00, 2.4), (0.34, 0.17, 2.0)):      # the cut edge, thick as an arm: ends of straws, dark below, light on their heads
        for u in rng.random(int(wide / (1.1 + 0.25 * thick))):
            z = on(float(u), 1.0)
            d = eave * deep * at(hang, u) * rng.uniform(0.86, 1.10)
            l = float(np.clip(plane(u, 1.0) + t + rng.normal(0, 0.06), 0.0, 1.0))
            p.limb([z + (rng.normal(0, 1.2), -eave * 0.42), z + (0, d * 0.4), z + (rng.normal(0, 1.8), d)], [thick, thick, thick * 0.55], tone(u, 0.95, l), l)


def shingles(p, rng, on, colours, light, rows=9, size=30.0, moss=0.3, fall=0.10, eave=8.0):
    """Wooden shingles: each its own tone, its own crooked lower end, a shade under every row, some slipped, some gone."""
    wide = on.wide
    patch = b.noise((64, 64), 26, rng, 4)
    wet = b.noise((64, 64), 22, rng, 4, (1.3, 1))
    p.shape(outline(on), b.ramp(colours, np.float32(0.16)), 0.14)
    for k in range(rows - 1, -1, -1):
        cuts = [-0.02]
        while cuts[-1] < 1.02:
            cuts.append(cuts[-1] + size * rng.uniform(0.62, 1.30) / wide)
        for u0, u1 in zip(cuts[:-1], cuts[1:]):
            m = (u0 + u1) / 2
            if rng.random() < 0.012:                                                    # one is gone
                continue
            v0, v1 = (k - 0.25) / rows, (k + 1 + rng.uniform(-0.06, 0.12) + (0.22 if rng.random() < 0.03 else 0)) / rows
            i, j = int(np.clip((k + 0.5) / rows, 0, 0.99) * 63), int(np.clip(m, 0, 0.99) * 63)
            t = float(np.clip(light - fall * ((k + 0.5) / rows - 0.4) + (patch[i, j] - 0.5) * 0.34 + rng.normal(0, 0.075), 0.03, 0.97))
            c = b.ramp(colours, np.float32(0.10 + 0.74 * t))
            if moss and wet[i, j] > 0.84 - 0.40 * moss:
                c = b.mix(c, b.ramp(g.LEAF["green"], np.float32(0.1 + 0.7 * t)), min(0.6, (wet[i, j] - 0.84 + 0.40 * moss) * 3))
            c0, c1 = max(u0, 0.0), min(u1, 1.0)
            if c1 - c0 < 7.0 / wide:
                continue
            gap = 0.7 / wide
            tilt = rng.normal(0, 0.05) / rows
            q = [on(c0 + gap, max(v0, 0)), on(c1 - gap, max(v0, 0)), on(c1 - gap, v1 + tilt), on(m, v1 + 0.03 / rows), on(c0 + gap, v1 - tilt)]
            p.shape([z + (1.5, 3.2) for z in q], b.ramp(colours, np.float32(0.0)), 0.02)
            p.shape(q, c, t)
            for _ in range(2):                                                          # the grain
                u = rng.uniform(c0, c1)
                d = t + rng.normal(0, 0.11)
                p.limb([on(u, max((v0 + v1) / 2 - 0.3 / rows, 0)), on(u, v1 - 0.10 / rows)], rng.uniform(1.0, 2.6), b.ramp(colours, np.float32(np.clip(0.10 + 0.74 * d, 0, 1))), d)
            p.limb([q[4], q[3], q[2]], 1.6, b.ramp(colours, np.float32(min(1.0, 0.30 + 0.74 * t))), min(1.0, t + 0.22))
    p.limb([on(u, 1.0) + (0, eave) for u in np.linspace(0, 1, 16)], eave, b.ramp(colours, np.float32(0.0)), 0.0)


def roll(p, rng, on, thick, colours, light=0.7, sticks=5, wood=("2f2f3a", "6d6a70", "b0a99c")):
    """The roll of straw on the ridge: bound with rope at every step, with crossed sticks that hold it, its ends bushy."""
    line = [on(u, 0) + (0, -thick * 0.22) for u in np.linspace(-0.03, 1.03, 40)]
    q = np.array(line)
    p.limb(q + (0, thick * 0.32), thick * 1.18, b.ramp(colours, np.float32(0.08)), 0.08)
    for v in np.linspace(0.44, -0.44, 11):
        t = float(np.clip(light - 0.80 * v, 0.05, 1))
        for _ in range(9):
            i = int(rng.integers(0, 32))
            j = min(40, i + int(rng.integers(3, 9)))
            d = float(np.clip(t + rng.normal(0, 0.09), 0.02, 1))
            p.limb(q[i:j] + (0, v * thick + rng.normal(0, 0.8)), thick * rng.uniform(0.07, 0.16), b.ramp(colours, np.float32(0.10 + 0.80 * d)), d)
    for end, s in ((0, -1), (39, 1)):                                                   # bushy ends
        for _ in range(26):
            v = rng.uniform(-0.45, 0.5)
            d = float(np.clip(light - 0.6 * v + rng.normal(0, 0.12), 0.02, 1))
            z = q[end] + (0, v * thick)
            p.limb([z - (s * 6, 0), z + (s * rng.uniform(5, 15), v * 6 + rng.normal(0, 2))], [2.4, 0.9], b.ramp(colours, np.float32(0.10 + 0.80 * d)), d)
    for k in np.linspace(1, 38, max(6, sticks * 2 + 1)):                                  # rope
        z = q[int(k)]
        for d in (-1.6, 1.6):
            p.limb([z + (d - 2, -thick * 0.52), z + (d + 1.5, 0), z + (d - 1, thick * 0.56)], 1.8, wood[0], 0.18)
    for k in np.linspace(3, 36, sticks):
        z = q[int(k)] + (rng.normal(0, 2), 0)
        r = thick * rng.uniform(1.0, 1.35)
        for s in (-1, 1):
            way = [z + (s * r * 0.70, r * 1.0), z + (-s * r * 0.02, -r * 0.05), z + (-s * r * 0.50, -r * 0.85)]
            p.limb([v + (2, 2) for v in way], thick * 0.22, wood[0], 0.05)
            p.limb(way, thick * 0.19, wood[1] if s > 0 else wood[2], 0.40 if s > 0 else 0.75)

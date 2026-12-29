"""More trees for a painted world, each with a skeleton of its own, none with a ball for a crown:
poplar (a tall flame), pine (plates of needles on a bare red trunk), oak (long level limbs under flat roofs of leaves), pollard (a thick old head with a fan of rods),
alder (slim, in open tiers, often with several stems), apple (low and crooked, with fruit), thorn (all swept to one side by the wind).

Every tree takes (p, rng, x, y, high, wide, leaf, lean, more ...); x, y is its foot on the wld_brush.Pad. The light comes from the left and above.
"""
import math

import numpy as np

import wld_brush as b
import wld_grow as g


def tone(colours, t):
    return b.ramp(colours, np.float32(min(max(0.04 + 0.86 * t, 0.0), 1.0)))


def plate(p, rng, x, y, wide, high, colours, shift=0.0, size=6.5, tilt=0.0, full=1.0, hang=0.35):
    """A flat roof of leaves: torn into tufts, light on its upper side, dark and ragged below, with twigs that hang from it. x, y: its middle, on the underside."""
    n = int(wide * high / size ** 2 * 1.05 * full)
    bumps = b.line_noise(128, 26, rng, 3)
    teeth = b.line_noise(128, 9, rng, 2)
    u = np.clip(rng.normal(0, 0.52, n), -1.04, 1.04)
    k = ((u * 0.5 + 0.5) * 120 + 2).astype(int).clip(0, 127)
    roof = high * np.sqrt(np.clip(1 - np.abs(u) ** 2.4, 0.0, 1)) * (0.35 + 1.15 * bumps[k])
    sole = high * hang * (teeth[k] - 0.25) * (1 - 0.5 * np.abs(u))
    v = rng.random(n) ** 0.72
    ys = sole - v * (roof + sole)
    l = 0.16 + 0.56 * v ** 1.2 + 0.20 * (bumps[k] - 0.5) - 0.17 * u + shift + rng.normal(0, 0.055, n)
    slope = np.gradient(bumps)[k] * 6                                   # a tuft has a lit and a shaded side
    l = l + np.clip(slope, -0.16, 0.16)
    heart = np.nonzero((np.abs(u) < 0.72) & (v > 0.15) & (v < 0.75))[0]
    for j in rng.choice(heart, int(n * 0.10)) if len(heart) else ():      # the mass behind, dark, never at the rim
        p.dab(x + u[j] * wide * 0.5, y + ys[j] * 0.8 + u[j] * tilt * wide * 0.5, rng.normal(0, 0.4), size * 3.6, size * 2.0, tone(colours, 0.18 + shift * 0.6), max(0.0, 0.14 + shift * 0.5), rng)
    for i in np.argsort(l + rng.normal(0, 0.10, n)):
        a = rng.normal(0.25, 0.55) if v[i] > 0.25 else rng.normal(1.3, 0.5)
        s = size * rng.uniform(0.9, 1.9)
        t = float(l[i])
        p.leaf(x + u[i] * wide * 0.5, y + ys[i] + u[i] * tilt * wide * 0.5, a, s * 1.35, s * 0.62, tone(colours, t), min(max(t, 0.0), 1.0))
    for _ in range(int(wide / 16 * full)):                              # single leaves out in the air
        m = rng.uniform(-1.12, 1.12)
        t = float(np.clip(0.50 - 0.2 * m + shift + rng.normal(0, 0.1), 0.05, 1))
        p.leaf(x + m * wide * 0.5, y - high * rng.uniform(-0.3, 0.75) * math.sqrt(max(0.05, 1 - min(1, abs(m)) ** 2)) + m * tilt * wide * 0.5, rng.uniform(-1, 1.6), size * 1.5, size * 0.6, tone(colours, t), t)


def _stem(p, rng, x, y, way, foot, bark, foot_roots=4):
    g.trunk(p, rng, [(x, y + 6)] + way, [foot * 1.5, foot * 1.0] + [foot * (0.9 - 0.62 * k / max(1, len(way) - 1)) for k in range(len(way) - 1)], bark)
    if foot_roots:
        g.roots(p, rng, x, y, foot * 1.1, bark, foot_roots)


def poplar(p, rng, x, y, high, wide, leaf="green", lean=0.02, bark="gray"):
    """A flame: boughs that all go steeply up, bunches like licks of fire, with a notch here and there where the sky comes in."""
    c = g.LEAF[leaf]
    foot = high * 0.036
    spine = lambda k: x + lean * high * k ** 1.5 + 0.014 * high * math.sin(k * 5.0 + 1.0)
    form = lambda k: (0.30 + 0.70 * math.sin(min(1.0, max(0.0, (k - 0.10) / 0.90)) ** 0.62 * math.pi)) * wide * 0.5          # widest low, drawn out to the tip
    licks = []
    for k in np.linspace(0.16, 0.95, 30):
        for s in (-1, 1):
            if rng.random() < 0.14:                                      # a notch
                continue
            w = form(k) * rng.uniform(0.45, 1.02)
            licks.append((k + rng.normal(0, 0.012), s * w * rng.uniform(0.40, 0.95), high * rng.uniform(0.09, 0.19) * (1.12 - 0.5 * k), rng.random()))
    licks += [(k + rng.normal(0, 0.01), rng.normal(0, 0.16) * wide * 0.5, high * rng.uniform(0.10, 0.17), rng.uniform(0.3, 1.0)) for k in np.linspace(0.27, 0.90, 17)] + [(0.93, 0.0, high * 0.12, 0.9)]

    def lick(k, dx, long_, shift):
        n = int(long_ * 0.95)
        x0, y0 = spine(k), y - high * k
        for i in np.argsort(rng.random(n)):
            t = rng.random()
            wide_ = long_ * 0.21 * math.sin(math.pi * min(1.0, 0.12 + 0.88 * t)) ** 0.8
            v = rng.normal(0, 0.55)
            px = x0 + dx * (0.55 + 0.45 * t) + v * wide_
            py = y0 - (t - 0.35) * long_
            l = 0.40 + shift - 0.24 * v - 0.30 * (px - x) / (wide * 0.5) + 0.16 * t + rng.normal(0, 0.06)
            s = rng.uniform(5.5, 10.5)
            p.leaf(px, py, -math.pi / 2 + 0.5 * v + 0.35 * np.sign(dx) + rng.normal(0, 0.35), s * 1.45, s * 0.66, tone(c, l), float(np.clip(l, 0, 1)))

    for k, dx, long_, deep in licks:
        lick(k - 0.02, dx * 0.9, long_ * 1.15, -0.27)
    _stem(p, rng, x, y, [(spine(0.12), y - high * 0.12), (spine(0.4), y - high * 0.40), (spine(0.9), y - high * 0.90)], foot, bark)
    for k, dx, long_, deep in licks[::3]:
        g.trunk(p, rng, [(spine(k - 0.08), y - high * (k - 0.08)), (spine(k) + dx * 0.5, y - high * k), (spine(k) + dx * 0.9, y - high * (k + 0.06))], [foot * 0.32, foot * 0.2, 1.2], bark)
    for k, dx, long_, deep in sorted(licks, key=lambda q: q[0]):
        if k < 0.24 and abs(dx) < foot * 1.2:
            continue
        lick(k, dx, long_, 0.02 + 0.12 * (deep - 0.5))


def _needles(p, rng, x, y, wide, high, c, shift):
    """A cushion of needles: brushes that stand up on a flat dark sole."""
    for _ in range(int(wide / 5)):
        u = rng.uniform(-1, 1)
        p.dab(x + u * wide * 0.46, y - high * 0.18 * (1 - u * u) + rng.normal(0, 3), rng.normal(0, 0.15), wide * 0.13, high * 0.28, tone(c, 0.14 + shift * 0.5), max(0.0, 0.10 + shift * 0.4), rng)
    tufts = int(wide / 3.4)
    for u in np.sort(rng.uniform(-1, 1, tufts))[::-1]:
        top = high * math.sqrt(max(0.05, 1 - u * u)) * rng.uniform(0.15, 0.95)
        cx, cy = x + u * wide * 0.5, y - top
        l = 0.42 + shift - 0.22 * u + 0.26 * top / high + rng.normal(0, 0.05)
        for a in rng.normal(-math.pi / 2, 0.85, 11):
            r = high * rng.uniform(0.26, 0.46)
            t = float(np.clip(l - 0.10 * math.cos(a) + rng.normal(0, 0.07), 0.02, 1))
            p.limb([(cx, cy), (cx + math.cos(a) * r * 0.6, cy + math.sin(a) * r * 0.55), (cx + math.cos(a) * r, cy + math.sin(a) * r)], [2.4, 2.2, 0.7], tone(c, t), t)


def pine(p, rng, x, y, high, wide, leaf="blue", lean=0.12, bark="brown"):
    """The marsh pine: a long bare trunk that leans and turns back, boughs that go out level and bend up at their ends, and on each a flat cushion of needles, with much sky between."""
    c = g.LEAF[leaf]
    foot = high * 0.050
    way = [(x + lean * high * 0.30, y - high * 0.22), (x + lean * high * 0.95, y - high * 0.52), (x + lean * high * 0.70, y - high * 0.78), (x + lean * high * 0.90, y - high * 0.93)]
    q = b.curve([(x, y)] + way, 16)
    seats = []
    s = int(rng.choice((-1, 1)))
    for k in (0.50, 0.62, 0.71, 0.80, 0.89):
        at = q[int(k * (len(q) - 1))]
        long_ = wide * rng.uniform(0.34, 0.52) * (1.35 - 0.95 * (k - 0.45))
        end = (at[0] + s * long_, at[1] - high * rng.uniform(0.00, 0.05))
        seats.append((tuple(at), end, long_, k))
        s = -s
    top = q[-1]
    for at, end, long_, k in seats:                                       # behind
        _needles(p, rng, end[0] - np.sign(end[0] - at[0]) * long_ * 0.25, end[1] + 6, long_ * 0.95, high * 0.052, c, -0.22)
    _stem(p, rng, x, y, way, foot, bark, 5)
    for i, (at, end, long_, k) in enumerate(seats):
        d = np.sign(end[0] - at[0])
        g.trunk(p, rng, [at, (at[0] + d * long_ * 0.45, at[1] + high * 0.022), (end[0] - d * long_ * 0.12, at[1] + high * 0.012), end], [foot * 0.42, foot * 0.28, foot * 0.18, 1.5], bark)
        m = int(rng.integers(2, 4))
        for j in range(m):
            u = 1.0 - j * rng.uniform(0.30, 0.40)
            px = at[0] + d * long_ * u
            _needles(p, rng, px, end[1] + high * 0.014 * j - high * 0.008, long_ * rng.uniform(0.48, 0.74), high * rng.uniform(0.060, 0.088), c, 0.03 - 0.10 * (d > 0) + 0.05 * (k - 0.6))
        if rng.random() < 0.5:                                             # a dead stub below
            z = q[int((k - 0.12) * (len(q) - 1))]
            g.trunk(p, rng, [tuple(z), (z[0] - d * 26, z[1] - 6), (z[0] - d * 48, z[1] - 16)], [6, 3.5, 1], "gray")
    _needles(p, rng, top[0] - wide * 0.05, top[1] + 8, wide * 0.36, high * 0.085, c, 0.06)
    _needles(p, rng, top[0] + wide * 0.07, top[1] - high * 0.02, wide * 0.22, high * 0.07, c, 0.12)


def oak(p, rng, x, y, high, wide, leaf="green", lean=0.0, bark="brown"):
    """An old oak: a short thick trunk, limbs as heavy as trees that go out level with elbows in them, and flat roofs of leaves over each other, the sky between them."""
    c = g.LEAF[leaf]
    foot = high * 0.115
    fork = (x + lean * high * 0.3, y - high * 0.27)
    plan = [(-0.44, 0.44, 0.58), (0.46, 0.50, 0.60), (-0.30, 0.68, 0.55), (0.25, 0.75, 0.52), (-0.10, 0.88, 0.44)]
    limbs = []
    for u, h, w in plan:
        end = (fork[0] + u * wide * rng.uniform(0.90, 1.05), y - high * (h + rng.normal(0, 0.02)))
        elbow = (fork[0] + u * wide * 0.46 + rng.normal(0, wide * 0.03), (fork[1] + end[1]) / 2 + high * rng.uniform(-0.02, 0.05))
        knee = (fork[0] + u * wide * 0.70, end[1] + high * rng.uniform(-0.01, 0.05))
        limbs.append(([fork, elbow, knee, end], w))
    roofs = []
    for (pts, w), (u, h, _) in zip(limbs, plan):
        q = b.curve(pts, 10)
        roofs.append((pts[-1][0] - u * wide * 0.10, pts[-1][1] + high * 0.02, wide * w * rng.uniform(0.74, 0.92), high * rng.uniform(0.12, 0.17), h, u))
        for _ in range(2):                                                  # smaller ones along the limb, over and under it
            z = q[int(rng.uniform(0.45, 0.9) * (len(q) - 1))]
            roofs.append((z[0] + rng.normal(0, wide * 0.05), z[1] - high * rng.uniform(-0.03, 0.09), wide * rng.uniform(0.24, 0.38), high * rng.uniform(0.07, 0.12), h, u))
    for rx, ry, rw, rh, h, u in roofs:
        plate(p, rng, rx + rw * 0.06, ry + rh * 0.45, rw * 0.95, rh * 0.9, c, -0.24, 7.0, 0.04 * np.sign(u), 0.7)
    for pts, w in limbs:
        g.trunk(p, rng, [(pts[0][0], pts[0][1] + foot * 0.5)] + pts[1:], [foot * 0.56, foot * 0.34, foot * 0.18, 3], bark, 1.5)
        q = b.curve(pts, 10)
        for _ in range(3):
            z = q[int(rng.uniform(0.35, 0.9) * (len(q) - 1))]
            d = np.sign(pts[-1][0] - fork[0]) or 1
            g.trunk(p, rng, [tuple(z), (z[0] + d * 22, z[1] - high * 0.035), (z[0] + d * rng.uniform(15, 60), z[1] - high * rng.uniform(0.06, 0.10))], [foot * 0.16, foot * 0.10, 1.4], bark)
    g.trunk(p, rng, [(x, y + 8), (x - foot * 0.10, y - high * 0.10), (fork[0] + foot * 0.08, y - high * 0.20), (fork[0], fork[1] - foot * 0.2)], [foot * 1.75, foot * 1.08, foot * 1.0, foot * 1.15], bark, 1.5)
    g.roots(p, rng, x, y, foot * 1.25, bark, 5)
    for rx, ry, rw, rh, h, u in sorted(roofs, key=lambda r: r[4] + rng.normal(0, 0.04)):
        plate(p, rng, rx, ry, rw, rh, c, 0.10 * (h - 0.55) - 0.10 * (rx - x) / wide, 7.0, 0.05 * np.sign(u))


def pollard(p, rng, x, y, high, wide, leaf="willow", lean=0.05, bark="brown"):
    """A willow that people cut every few years for their baskets: a thick bent trunk, a head full of knots, and a fan of long rods with narrow leaves."""
    c = g.LEAF[leaf]
    foot = high * 0.13
    head = (x + lean * high * 0.5, y - high * 0.40)
    n = 84
    rods = []
    for a in np.linspace(-1.18, 1.18, n) + rng.normal(0, 0.06, n):
        long_ = high * rng.uniform(0.38, 0.58) * (1 - 0.16 * abs(a)) * (wide / (high * 0.95)) ** 0.4
        rods.append((a, long_, rng.random()))
    k = 0
    for a, long_, deep in sorted(rods, key=lambda r: r[2]):
        k += 1
        if k == n * 2 // 5:                                                    # the head stands between the rods behind and those before
            _stem(p, rng, x, y, [(x - foot * 0.25, y - high * 0.14), (head[0] - foot * 0.1, y - high * 0.30), head], foot * 0.80, bark, 5)
            p.shape([(head[0] + math.cos(v) * foot * 0.82, head[1] + foot * 0.02 - math.sin(v) * foot * 0.42) for v in np.linspace(0, 2 * math.pi, 20)], b.ramp(g.BARK[bark], np.float32(0.16)), 0.14)
            for u in np.linspace(-0.62, 0.62, 7) + rng.normal(0, 0.04, 7):
                r = foot * rng.uniform(0.24, 0.40)
                for d, l in ((1.0, 0.10), (0.78, 0.38), (0.45, 0.72)):
                    p.dab(head[0] + u * foot * 1.15 - r * (1 - d) * 0.5, head[1] - foot * 0.12 * (1 - u * u) - r * (1 - d) * 0.6, 0.3, r * d, r * d * 0.85, b.ramp(g.BARK[bark], np.float32(max(0.05, l - 0.35 * u))), max(0.05, l - 0.4 * u), rng)
        x0 = head[0] + math.sin(a) * foot * 0.55
        y0 = head[1] + foot * (0.10 - 0.25 * math.cos(a))
        t = np.linspace(0, 1, 12)
        bend = 0.42 * a + rng.normal(0, 0.16)
        ang = a * 0.74 + bend * t ** 2.2 * 2.0
        xs = x0 + np.cumsum(np.sin(ang)) * long_ / 12
        ys = y0 - np.cumsum(np.cos(ang)) * long_ / 12
        dark = -0.26 if deep < 0.4 else 0.0
        l0 = 0.44 + dark - 0.20 * a + 0.10 * (deep - 0.5)
        p.limb(np.stack([xs, ys], 1), np.linspace(5.0, 1.2, 12), b.ramp(["5a4438", "96683f", "cf9a58"], np.float32(np.clip(l0, 0, 1))), float(np.clip(l0, 0, 1)))
        way = np.arctan2(np.gradient(ys), np.gradient(xs))
        for i in np.linspace(2.2, 11, int(long_ / 8.5)) + rng.normal(0, 0.15, int(long_ / 8.5)):
            px, py, w = (np.interp(i, range(12), v) for v in (xs, ys, way))
            for s in (-1, 1):
                l = float(np.clip(l0 + 0.10 * (i / 11) - 0.05 * s + rng.normal(0, 0.06), 0.02, 1))
                q = w + s * rng.uniform(0.15, 0.95)
                size = rng.uniform(9, 19) * (1.1 - 0.4 * i / 11)
                p.leaf(px + math.cos(q) * size * 0.45 + rng.normal(0, 3), py + math.sin(q) * size * 0.45 + rng.normal(0, 3), q, size, size * 0.27, tone(c, l), l)


def alder(p, rng, x, y, high, wide, leaf="dark", lean=0.02, bark="gray", stems=3):
    """Alders at the water: two or three slim stems from one foot, open tiers of round leaves that get shorter upwards, small dark cones."""
    c = g.LEAF[leaf]
    foot = high * 0.026
    trunks = []
    for i in range(stems):
        u = (i - (stems - 1) / 2) / max(1, stems - 1) if stems > 1 else 0.0
        h = high * (1.0 - 0.20 * abs(u) - 0.10 * rng.random())
        top = (x + u * wide * 0.52 + lean * high, y - h)
        trunks.append(([(x + u * foot * 2.6, y + 5), (x + u * foot * 4.0 + rng.normal(0, 7), y - h * 0.3), (x + u * wide * 0.34 + rng.normal(0, 6), y - h * 0.68), top], h, u))
    tiers = []
    for way, h, u in trunks:
        q = b.curve(way, 12)
        k = 0.30 + 0.08 * rng.random()
        side = rng.choice((-1, 1))
        while k < 0.98:
            z = q[min(len(q) - 1, int(k * (len(q) - 1)))]
            r = wide * 0.40 * (1.10 - k) ** 0.75 * rng.uniform(0.7, 1.15)
            tiers.append((z[0] + side * r * 0.55, z[1] - r * 0.12, r, k, side, tuple(z)))
            side = -side
            k += rng.uniform(0.055, 0.095)
        tiers.append((q[-1][0], q[-1][1] + 8, wide * 0.09, 1.0, 1, tuple(q[-1])))
    for tx, ty, r, k, s, z in tiers:
        plate(p, rng, tx + 6, ty + r * 0.18, r * 1.35, r * 0.42, c, -0.24, 6.0, 0.10 * s, 0.7)
    for way, h, u in trunks:
        g.trunk(p, rng, way, [foot * 1.35, foot, foot * 0.7, 2], bark)
    g.roots(p, rng, x, y, foot * 2.0, bark, 5)
    for tx, ty, r, k, s, z in tiers:
        g.trunk(p, rng, [z, ((z[0] + tx) / 2, ty + r * 0.10), (tx + s * r * 0.5, ty + r * 0.02)], [foot * 0.30, foot * 0.2, 1.2], bark)
    for tx, ty, r, k, s, z in sorted(tiers, key=lambda t: t[3] + rng.normal(0, 0.08)):
        plate(p, rng, tx, ty, r * 1.45, r * 0.46, c, 0.02 + 0.10 * (k - 0.5) - 0.12 * (tx - x) / wide, 6.0, 0.10 * s)
        for _ in range(3):
            px, py = tx + rng.normal(0, r * 0.4), ty + rng.uniform(0, 14)
            p.leaf(px, py, 1.5, 8, 6, "4a3a38", 0.25)


def apples(p, rng, x, y, r, colours=("8e2f2c", "c8452f", "ef8a4a")):
    """One apple that hangs by its stalk from x, y."""
    p.limb([(x, y), (x + 1, y + r * 0.7)], 2.0, "4b3a34", 0.3)
    cy = y + r * 1.5
    p.oval(x, cy, 0, r * 0.90, r * 0.84, b.ramp(colours, np.float32(0.12)), 0.14)
    p.oval(x - r * 0.12, cy - r * 0.10, 0, r * 0.72, r * 0.68, b.ramp(colours, np.float32(0.50)), 0.54)
    p.oval(x - r * 0.28, cy - r * 0.28, 0, r * 0.38, r * 0.34, b.ramp(colours, np.float32(0.84)), 0.84)
    p.oval(x - r * 0.38, cy - r * 0.40, 0, r * 0.12, r * 0.10, "ffe9c0", 1.0)
    p.leaf(x + r * 0.5, y + r * 0.45, 0.5, r * 1.1, r * 0.5, b.ramp(g.LEAF["green"], np.float32(0.6)), 0.6)


def apple(p, rng, x, y, high, wide, leaf="green", lean=0.10, bark="gray", fruit=14):
    """An old apple tree: low, crooked, wider than high; its boughs go out and hang down again, heavy with fruit; one sees through it."""
    c = g.LEAF[leaf]
    foot = high * 0.085
    fork = (x + lean * high * 0.8, y - high * 0.34)
    seats, limbs = [], []
    for u, h in ((-0.52, 0.52), (0.55, 0.56), (-0.24, 0.80), (0.22, 0.88), (0.02, 0.66)):
        end = (fork[0] + u * wide * rng.uniform(0.86, 1.0), y - high * h * rng.uniform(0.96, 1.03))
        over = (fork[0] + u * wide * 0.62, end[1] - high * rng.uniform(0.05, 0.12))
        limbs.append([fork, (fork[0] + u * wide * 0.20 + rng.normal(0, 8), y - high * (0.42 + 0.3 * (h - 0.4))), over, end])
        q = b.curve(limbs[-1], 10)
        for k in (0.60, 0.80, 0.98):
            z = q[int(k * (len(q) - 1))]
            seats.append((z[0] + rng.normal(0, 8), z[1] + rng.uniform(-6, 12), wide * rng.uniform(0.20, 0.31), high * rng.uniform(0.11, 0.17), h, 0.22 * np.sign(u) * (k > 0.7)))
    for sx, sy, w, h_, h, t in seats:
        plate(p, rng, sx + 6, sy + h_ * 0.4, w, h_, c, -0.24, 7.0, t, 0.7)
    for way in limbs:
        g.trunk(p, rng, way, [foot * 0.62, foot * 0.46, foot * 0.26, 2], bark, 1.4)
    _stem(p, rng, x, y, [(x + lean * high * 0.1, y - high * 0.12), (x + lean * high * 0.6, y - high * 0.23), fork], foot, bark, 5)
    hung = []
    for sx, sy, w, h_, h, t in sorted(seats, key=lambda s: s[4] + rng.normal(0, 0.05)):
        plate(p, rng, sx, sy, w, h_, c, 0.14 * (h - 0.6) - 0.10 * (sx - x) / wide, 7.0, t)
        hung.append((sx + rng.normal(0, w * 0.24), sy + rng.uniform(-h_ * 0.3, h_ * 0.35)))
    for i in range(int(fruit)):
        ax, ay = hung[i % len(hung)]
        apples(p, rng, ax + rng.normal(0, 14), ay + rng.uniform(-10, 10), high * rng.uniform(0.016, 0.022))


def thorn(p, rng, x, y, high, wide, leaf="dark", lean=0.35, bark="gray", bloom=None):
    """A thorn on the bank: the wind of a hundred years has swept trunk, boughs and leaves to one side; its back is bare."""
    c = g.LEAF[leaf]
    d = 1 if lean >= 0 else -1
    foot = high * 0.075
    way = [(x - d * wide * 0.03, y - high * 0.22), (x + d * wide * 0.10, y - high * 0.48), (x + d * wide * 0.27, y - high * 0.70), (x + d * wide * 0.52, y - high * 0.84)]
    q = b.curve([(x, y)] + way, 14)
    arms = []
    for k in np.linspace(0.36, 0.97, 14):
        z = q[int(k * (len(q) - 1))]
        long_ = wide * rng.uniform(0.24, 0.42) * (1.2 - 0.5 * k)
        rise = high * rng.uniform(-0.06, 0.20) * (1.15 - 0.4 * k)
        arms.append((tuple(z), (z[0] + d * long_ * 0.45, z[1] - rise * 0.9), (z[0] + d * long_, z[1] - rise)))
    for a, m, e in arms:
        plate(p, rng, e[0] - d * 18, e[1] + high * 0.05, wide * 0.27, high * 0.075, c, -0.24, 6.0, -0.10 * d, 0.7)
    _stem(p, rng, x, y, way, foot, bark, 5)
    for a, m, e in arms:
        g.trunk(p, rng, [a, m, e], [foot * 0.34, foot * 0.2, 1.4], bark)
    for k in (0.22, 0.33, 0.47):                                                      # bare claws on the side of the wind
        z = q[int(k * (len(q) - 1))]
        g.trunk(p, rng, [tuple(z), (z[0] - d * high * 0.05, z[1] - high * 0.05), (z[0] - d * high * 0.03, z[1] - high * rng.uniform(0.09, 0.15))], [foot * 0.22, foot * 0.13, 1.0], bark)
    for a, m, e in sorted(arms, key=lambda r: -r[2][1]):
        plate(p, rng, e[0] - d * wide * 0.03, e[1] + high * 0.02, wide * rng.uniform(0.30, 0.44), high * rng.uniform(0.09, 0.15), c, 0.04 - 0.08 * (e[0] - x) / wide, 6.0, -0.10 * d)
        if bloom:
            for _ in range(16):
                t = rng.uniform(0.5, 1.0)
                p.dab(e[0] + rng.normal(0, wide * 0.08), e[1] - high * rng.uniform(-0.02, 0.08), 0, 5, 4.5, b.mix(b.hexa(bloom), b.hexa("fff8ec"), t * 0.5), t, rng)


KINDS = {"poplar": "a tall flame", "pine": "plates of needles on a bare bent trunk", "oak": "old, with level limbs under flat roofs of leaves", "pollard": "a cut willow: a thick head with a fan of rods",
         "alder": "slim, in open tiers, with several stems", "apple": "low and crooked, fruit= how many apples", "thorn": "swept to one side by the wind, bloom= its flowers"}

"""What grows in a painted world: willows, alders, birches, dead trees, reeds, grass, flowers, bushes, water plants, roots. All drawn on a wld_brush.Pad.

Every plant is built as a hand would do it: the skeleton, the dark mass behind it, the clumps in the light, and a few leaves at the rim that the eye finds.
The light comes from the left and from above (the kit turns a whole place round when the sun stands on the right). x, y: the foot.
"""
import math

import numpy as np

import wld_brush as b

# colours on a gray day: in the shade ... in the sun
LEAF = {"green": ["4a6a5e", "5f8260", "819a62", "a5b26e", "c6c68a"], "willow": ["50705f", "6a8b64", "94a56a", "b7ba78", "d6d094"], "gold": ["6b5a48", "94743f", "c39a45", "e0ba5c", "f2d98a"],
        "red": ["5c4048", "864a43", "b5653f", "d68a4e", "eeb876"], "blue": ["34505c", "456a70", "5f8a82", "86ab92", "b3cba8"], "dark": ["2f4a4c", "3f6054", "567a55", "7c9560", "a2ad74"]}
BARK = {"brown": ["4b3f44", "6b5650", "8c705c", "b08f70", "cdb08c"], "gray": ["4a4b58", "686874", "8b8a8e", "afaba6", "d2cbbd"], "white": ["6f7382", "a3a4ac", "cfccc6", "ece6d8", "fbf5e6"], "blue": ["343f54", "4a5a6c", "667885", "8b9a9c", "b5bdb2"]}
REED = ["4d6a55", "6d8453", "9a9c56", "c7b468", "e4d28e"]
GRASS = {"green": ["41644c", "5b7f48", "86984a", "b2b458", "d6cd7c"], "dry": ["6f6a4e", "93854f", "b9a257", "d6bd6e", "ecd996"], "blue": ["32525a", "457070", "5f8d7c", "88ad8a", "b4cca0"], "lush": ["376047", "4d7f46", "73994a", "a0b456", "c9cd78"]}


def col(name, t):
    return b.ramp(name, np.float32(t))


# --- wood ------------------------------------------------------------------------------------------------------------------------------
def trunk(p, rng, way, widths, bark="brown", rough=1.0):
    """A trunk or bough: a dark body, then long strokes along it, lit on the left, a cool light thrown back on the right rim."""
    c = BARK[bark]
    q = b.curve(way, 18)
    w = np.interp(np.linspace(0, 1, len(q)), np.linspace(0, 1, len(widths)), widths)
    w = w * (1 + 0.16 * rough * (b.line_noise(len(w), 14, rng, 3) - 0.5) * 2)
    d = np.gradient(q, axis=0)
    n = np.stack([-d[:, 1], d[:, 0]], 1) / np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None]
    n = n * np.where(n[:, :1] * 0.8 + n[:, 1:] * 0.6 > 0, -1, 1)                           # points to the light
    p.limb(q, w, col(c, 0.18), 0.08)
    big = float(w.max())
    rows = 13 if big > 40 else (8 if big > 16 else 4)
    for v in np.linspace(-0.94, 0.94, rows):
        l = float(np.clip(0.30 + 0.60 * v + (0.16 if v < -0.80 else 0), 0.02, 1))
        for _ in range(4 if big > 16 else 2):
            i = int(rng.integers(0, max(1, len(q) - 6)))
            j = min(len(q), i + int(rng.integers(6, 22)))
            wob = b.line_noise(j - i, 8, rng, 2) - 0.5
            s = q[i:j] + n[i:j] * (w[i:j] * (v * 0.48 + wob * 0.10))[:, None]
            thick = np.maximum(w[i:j] * rng.uniform(0.05, 0.15) * np.sin(np.linspace(0.25, math.pi - 0.15, j - i)), 0.8)
            t = l + rng.normal(0, 0.09)
            p.limb(s, thick, col(c, 0.15 + 0.75 * t), t)
    if big > 24:                                                                           # knots and cracks: few, dark, short
        for _ in range(int(len(q) / 14)):
            i = int(rng.integers(2, len(q) - 8))
            v = rng.uniform(-0.3, 0.6)
            s = q[i:i + 6] + n[i:i + 6] * (w[i:i + 6] * v * 0.45)[:, None]
            p.limb(s, np.array([0.6, 2.4, 3.2, 2.6, 1.6, 0.6]) * big / 60, col(c, 0.0), 0.05)
            p.limb(s + n[i:i + 6] * -big * 0.035, 1.3, col(c, 0.75), 0.7)
    return q


def roots(p, rng, x, y, wide, bark="brown", count=5):
    """The foot of a tree: it runs out into roots of different length that go under the ground."""
    for side in np.linspace(-1, 1, count) + rng.normal(0, 0.08, count):
        r = wide * rng.uniform(0.6, 1.6)
        trunk(p, rng, [(x + side * wide * 0.24, y - wide * 0.62), (x + side * wide * 0.44, y - wide * 0.20), (x + side * (wide * 0.40 + r * 0.7), y + wide * 0.10)], [wide * 0.16, wide * 0.26 * rng.uniform(0.8, 1.15), wide * 0.05], bark)


def stump(p, rng, x, y, high, wide, bark="brown"):
    """Old roots over the way: a broken stump that stands to one side, and four limbs of very different size that leave it, bend, fork and go into the earth."""
    s = rng.choice((-1, 1))
    cx = x - s * wide * 0.17
    head = (cx, y - high * 0.62)
    for k, (far, up, thick) in enumerate(((0.62, 0.52, 0.30), (0.40, 0.30, 0.17), (-0.26, 0.34, 0.22), (-0.10, 0.12, 0.13))):
        way = s if far > 0 else s                             # far < 0: to the other side
        end = x - s * wide * 0.17 + s * far * wide
        top = y - high * (up + 0.18) * rng.uniform(0.95, 1.1)
        line = [(head[0] + np.sign(far) * s * high * 0.10, head[1] + high * 0.10 * k), (head[0] + s * far * wide * 0.30, top), (head[0] + s * far * wide * 0.72, top + high * (0.22 + 0.1 * k)), (end, y + 10)]
        w0 = high * thick
        q = trunk(p, rng, line, [w0 * 1.05, w0 * 0.92, w0 * 0.62, w0 * 0.26], bark)
        if k < 3:                                             # it forks once on its way down
            at = q[int(len(q) * rng.uniform(0.50, 0.62))]
            trunk(p, rng, [(at[0], at[1]), (at[0] + np.sign(far) * way * high * 0.05, at[1] + (y - at[1]) * 0.55), (at[0] - np.sign(far) * way * high * rng.uniform(0.02, 0.12), y + 10)], [w0 * 0.42, w0 * 0.30, w0 * 0.14], bark)
    w = high * 0.40                                             # the stump itself, broken off in splinters
    trunk(p, rng, [(cx - s * w * 0.10, y + 10), (cx + s * w * 0.05, y - high * 0.30), head, (cx + s * w * 0.10, y - high * 0.84)], [w * 1.35, w * 1.0, w * 0.88, w * 0.72], bark)
    c = BARK[bark]
    for u in np.linspace(-0.42, 0.42, 8):
        h = high * rng.uniform(0.03, 0.17)
        px = cx + s * w * 0.10 + u * w * 0.74
        p.shape([(px - w * 0.08, y - high * 0.80), (px + rng.normal(0, 3), y - high * 0.83 - h), (px + w * 0.08, y - high * 0.80)], col(c, 0.62 - 0.6 * u), 0.62 - 0.7 * u)


# --- leaves ------------------------------------------------------------------------------------------------------------------------------
def clump(p, rng, x, y, r, flat_, colours, shift=0.0, size=6.0, dense=1.0, loose=1.0):
    """One bunch of leaves: a dark mass, planes of light on it, leaves in small groups, some that stick out at the rim."""
    lobes = rng.uniform(0, 2 * math.pi, 4)
    edge = lambda a: 1 + 0.13 * np.sin(3 * a + lobes[0]) + 0.10 * np.sin(5 * a + lobes[1]) + 0.07 * np.sin(8 * a + lobes[2])
    n = int(34 * dense)
    a, d = rng.uniform(0, 2 * math.pi, n), rng.random(n) ** 0.55 * 0.80
    for i in range(n):                                       # the mass: middle-sized dabs, never large ones, or its rim looks cut with scissors
        u, v = math.cos(a[i]) * d[i] * edge(a[i]), math.sin(a[i]) * d[i] * edge(a[i])
        l = 0.30 + shift * 0.7 - 0.20 * u - 0.30 * v + rng.normal(0, 0.05)
        p.dab(x + u * r, y + v * r * flat_, rng.normal(0.2, 0.7), r * 0.40, r * 0.26, col(colours, 0.08 + 0.55 * l), l * 0.75, rng)
    groups = int(dense * (r / size) ** 1.5 * 4.2)
    a, d = rng.uniform(0, 2 * math.pi, groups), rng.random(groups) ** 0.56 * 1.02
    d *= edge(a)
    u, v = np.cos(a) * d, np.sin(a) * d
    z = np.sqrt(np.clip(1 - np.minimum(d, 1) ** 2, 0, 1))
    where = np.sin(u * 7 + lobes[0]) * np.sin(v * 9 + lobes[1])      # leaves stand in tufts, the light finds the tops of them
    l = 0.40 - 0.36 * u - 0.44 * v + 0.12 * z + shift + 0.13 * where + rng.normal(0, 0.05, groups)
    l = l + 0.07 * np.tanh((l - 0.52) * 14)                  # two families of tones, with an edge between them: planes, not a ball
    for i in np.argsort(l + rng.normal(0, 0.10, groups)):
        gx, gy = x + u[i] * r, y + v[i] * r * flat_
        out = math.atan2(v[i], u[i])
        for _ in range(int(rng.integers(3, 6))):
            s = size * rng.uniform(0.75, 1.5)
            t = float(l[i] + rng.normal(0, 0.03))
            p.leaf(gx + rng.normal(0, size * 0.8), gy + rng.normal(0, size * 0.62), rng.normal(0.35, 0.6) if d[i] < 0.8 else out + rng.normal(0, 0.7), s * 1.35, s * 0.66, col(colours, 0.04 + 0.86 * t), t)
    for _ in range(int(groups * 0.20 * loose)):              # single leaves out in the air
        an = rng.uniform(0, 2 * math.pi)
        q = edge(an) * rng.uniform(0.98, 1.20)
        t = float(np.clip(0.34 - 0.36 * math.cos(an) - 0.46 * math.sin(an) + shift, 0.05, 1))
        p.leaf(x + math.cos(an) * r * q, y + math.sin(an) * r * q * flat_, an + rng.normal(0, 0.8), size * rng.uniform(0.9, 1.4), size * 0.5, col(colours, t), t)


def _limbs(rng, fork, wide, high, tall_side, count):
    """The boughs of a crown as a tree makes them: two or three main limbs that bend, each forks once or twice. One side reaches higher. -> [(points, thick at its root 0..1, main?)], px"""
    out = []
    angles = (-0.98, -0.10, 0.80) if count > 2 else (-0.66, 0.52)
    for i, a0 in enumerate(angles):
        a = a0 * tall_side + rng.normal(0, 0.09)
        reach = (1.0, 0.92, 0.72)[i % 3] if tall_side * a > 0 else (0.80, 1.0, 1.02)[i % 3]
        sx, sy = math.sin(a) * wide * 0.36 * reach, -math.cos(a) * high * 0.44 * reach
        bend = rng.uniform(0.08, 0.20) * (1 if a > 0 else -1)                                 # first up, then out: the weight pulls it over
        p1 = (fork[0] + sx * (0.38 - bend * 0.5), fork[1] + sy * 0.42 - abs(sx) * 0.10)
        p2 = (fork[0] + sx * 0.78 + rng.normal(0, 9), fork[1] + sy * 0.80 - abs(sx) * 0.08)
        end = (fork[0] + sx * 1.22, fork[1] + sy * 1.0)
        s = rng.choice((-1, 1)) * wide * rng.uniform(0.02, 0.05)                               # none is straight as a rule
        p1, p2 = (p1[0] + s * 1.2, p1[1]), (p2[0] - s, p2[1])
        main = [fork, p1, p2, end]
        out.append((main, 1.0 if i != 1 else 0.8, True))
        q = b.curve(main, 10)
        for k, side in ((rng.uniform(0.34, 0.46), -1), (rng.uniform(0.54, 0.68), 1), (rng.uniform(0.76, 0.86), -1)):
            at = q[int(k * (len(q) - 1))]
            a2 = a + side * rng.uniform(0.55, 0.95)
            r = high * rng.uniform(0.17, 0.30) * (1.15 - 0.5 * k)
            far = (at[0] + math.sin(a2) * r * wide / high * 1.05, at[1] - math.cos(a2) * r * 0.9)
            out.append(([tuple(at), ((at[0] + far[0]) / 2 + rng.normal(0, 6), (at[1] + far[1]) / 2 - r * 0.10), far], 0.50 * (1.2 - k), False))
    return out


def tree(p, rng, x, y, high, wide, leaf="green", bark="brown", lean=0.0, size=6.5, thin=1.0, full=1.0):
    """A broad tree with an open crown: three limbs that fork, tufts of very different size that grow into each other, and one large hole where the sky and the wood are seen."""
    colours = LEAF[leaf]
    foot = high * 0.075 * thin
    fork = (x + lean * high * 0.42, y - high * 0.37)
    tall = rng.choice((-1, 1))
    limbs = _limbs(rng, fork, wide, high, tall, 3)
    hole = (fork[0] - tall * wide * rng.uniform(0.10, 0.17), fork[1] - high * rng.uniform(0.17, 0.24), wide * rng.uniform(0.085, 0.11))
    seats = []
    for pts, thick, main in limbs:
        end = pts[-1]
        r = wide * (rng.uniform(0.145, 0.225) if main else rng.uniform(0.075, 0.165))
        seats.append((end[0], end[1], r, 0))
        for _ in range(2 if main else 1):                    # beside it a smaller one that grows into it
            an, far = rng.uniform(0, 2 * math.pi), r * rng.uniform(0.7, 1.05)
            seats.append((end[0] + math.cos(an) * far, end[1] + math.sin(an) * far * 0.7, r * rng.uniform(0.40, 0.75), 1))
    for _ in range(3):                                       # the heart of the crown, or it is a ring
        seats.append((fork[0] + tall * wide * rng.uniform(0.0, 0.2) + rng.normal(0, 0.05) * wide, fork[1] - high * rng.uniform(0.18, 0.42), wide * rng.uniform(0.11, 0.17), 1))
    seats = [q for q in seats if math.hypot(q[0] - hole[0], (q[1] - hole[1]) * 1.2) > hole[2] + q[2] * 0.62]
    top = min(q[1] for q in seats)
    low = max(q[1] for q in seats)
    for sx, sy, r, k in seats:                               # what is behind: dark, cool, one mass
        if rng.random() < 0.85 * full and math.hypot(sx + r * 0.25 - hole[0], sy + r * 0.45 - hole[1]) > hole[2] + r * 0.6:
            clump(p, rng, sx + rng.normal(0, r * 0.4) + r * 0.25, sy + r * 0.45, r * 0.95, 0.72, colours, -0.24, size * 1.1, 0.7, 0.6)
    for pts, thick, main in sorted(limbs, key=lambda q: q[2]):
        trunk(p, rng, [(pts[0][0], pts[0][1] + (foot * 0.25 if main else 0))] + pts[1:], [foot * 0.66 * thick, foot * 0.40 * thick, foot * 0.22 * thick, 2.0], bark)
    trunk(p, rng, [(x, y + 6), (x + lean * high * 0.06 - foot * 0.15, y - high * 0.12), (x + lean * high * 0.22 + foot * 0.12, y - high * 0.25), (fork[0], fork[1] - 4)], [foot * 1.45, foot * 0.92, foot * 0.80, foot * 0.84], bark)
    roots(p, rng, x, y, foot * 1.1, bark, 4)
    for sx, sy, r, k in sorted(seats, key=lambda q: -q[1] + rng.normal(0, 25) + q[3] * 20):      # what is in front: low ones first
        h = (low - sy) / max(low - top, 1)
        clump(p, rng, sx, sy, r, rng.uniform(0.58, 0.80), colours, -0.10 + 0.20 * h - 0.14 * (sx - x) / wide, size * (0.85 + 0.3 * min(1.0, r / wide / 0.2)), full)


def strand(p, rng, x, y, dx, drop, colours, shift, size=1.0, wind=0.0):
    """One hanging twig of a willow with its narrow leaves."""
    n = max(6, int(drop / 9))
    q = np.linspace(0, 1, n)
    out = np.sin(np.minimum(q * 2.2, 1) * math.pi / 2)
    xs = x + dx * out + wind * q ** 2 * drop * 0.25 + np.cumsum(rng.normal(0, 0.5, n))
    ys = y + abs(dx) * 0.38 * out + drop * np.maximum(q - 0.08, 0) ** 1.12
    way = np.arctan2(np.gradient(ys), np.gradient(xs))
    p.limb(np.stack([xs, ys], 1), np.linspace(2.0, 0.8, n) * size, col(colours, 0.25 + shift * 0.4), max(0.0, 0.15 + shift * 0.4))
    for i in range(n):
        big = (1 - 0.5 * q[i]) * rng.uniform(0.7, 1.25) * size
        l = 0.42 + shift + 0.34 * (1 - q[i]) ** 1.5 - 0.16 * q[i]
        for side in ((-1, 1) if q[i] < 0.75 else (rng.choice((-1, 1)),)):
            t = float(l - 0.06 * side + rng.normal(0, 0.05))
            p.leaf(xs[i] + side * 2.6 * big, ys[i] + rng.normal(0, 2.5), way[i] - side * 0.30 + rng.normal(0, 0.16), 15 * big, 5.0 * big, col(colours, t), t)


def willow(p, rng, x, y, high, wide, leaf="willow", bark="brown", lean=0.06, wind=0.0, size=1.0):
    """The tree of the marsh: a thick bent trunk, two or three limbs that fork, and hair that hangs from the whole length of each bough: long curtains to the ground on one side, short ones on the other, a hole between."""
    colours = LEAF[leaf]
    fork = (x + lean * high * 0.55, y - high * 0.36)
    foot = high * 0.085
    tall = rng.choice((-1, 1))
    limbs = _limbs(rng, fork, wide * 0.94, high * 1.12, tall, int(rng.integers(2, 4)))
    hole = (fork[0] - tall * wide * rng.uniform(0.02, 0.09), fork[1] - high * rng.uniform(0.05, 0.10), wide * rng.uniform(0.10, 0.13))
    hair = []                                                # [x, y, dx, drop, shift, depth]
    for pts, thick, main in limbs:
        q = b.curve(pts, 12)
        side = 1 if pts[-1][0] > fork[0] else -1
        wild = b.line_noise(64, 13, rng, 3)
        n = int((58 if main else 34) * (0.7 + 0.6 * rng.random()))
        for u in rng.random(n) ** 0.8:
            k = 0.30 + 0.70 * u if main else 0.12 + 0.88 * u
            at = q[int(k * (len(q) - 1))]
            free = y - 16 - at[1]                             # px down to the ground
            long_ = (0.80 if side == tall else 0.52) * (0.55 + 0.75 * wild[int(k * 63)]) * (0.72 + 0.28 * abs(at[0] - x) / (wide * 0.5)) + rng.normal(0, 0.05)
            dx = side * (rng.normal(0.35, 0.5) + 0.8 * max(0.0, k - 0.75)) * wide * 0.075
            hair.append((at[0] + rng.normal(0, 9), at[1] - 4 + rng.normal(0, 8), dx, free * min(0.97, max(0.16, long_)), 0.30 * (wild[int((k * 40 + 11) % 64)] - 0.5), rng.random()))
        for _ in range(int(n * 0.5)):                         # short sprays over the bough, so that no wood lies bare against the sky
            k = rng.uniform(0.45, 1.0)
            at = q[int(k * (len(q) - 1))]
            hair.append((at[0] + rng.normal(0, 10), at[1] - rng.uniform(2, 20), rng.normal(0.1 * side, 1) * wide * 0.05, high * rng.uniform(0.08, 0.20), 0.10, 0.95))
    inside = lambda h: math.hypot(h[0] + h[2] - hole[0], (h[1] + 30 - hole[1]) * 0.8) < hole[2]
    for hx, hy, dx, drop, shift, deep in hair:                 # behind the wood: the dark mass
        if deep < 0.55 and not (inside((hx, hy, dx)) and rng.random() < 0.85):
            strand(p, rng, hx + rng.normal(0, 16), hy + high * 0.04, dx * 1.2, drop * rng.uniform(0.75, 1.0), colours, -0.30 + rng.normal(0, 0.04), size * 1.08, wind)
    for pts, thick, main in sorted(limbs, key=lambda q: q[2]):
        trunk(p, rng, [(pts[0][0], pts[0][1] + (foot * 0.3 if main else 0))] + pts[1:], [foot * 0.72 * thick, foot * 0.44 * thick, foot * 0.24 * thick, 2.5], bark)
    trunk(p, rng, [(x, y + 6), (x + lean * high * 0.05 - foot * 0.2, y - high * 0.12), (x + lean * high * 0.30, y - high * 0.25), (fork[0], fork[1] - 8)], [foot * 1.6, foot * 1.0, foot * 0.88, foot * 0.92], bark)
    roots(p, rng, x, y, foot * 1.15, bark, 5)
    for hx, hy, dx, drop, shift, deep in sorted(hair, key=lambda h: h[5] + 0.25 * (h[1] < fork[1] - high * 0.25)):
        if inside((hx, hy, dx)) or (hx - x) ** 2 < (foot * 1.6) ** 2 and drop > (y - hy) * 0.55:      # the trunk stays free
            continue
        light = 0.02 - 0.22 * (hx - x) / wide - 0.0022 * dx + shift * 1.5 + 0.18 * (deep - 0.5) + rng.normal(0, 0.04)
        strand(p, rng, hx, hy, dx, drop, colours, light, size, wind)


def birch(p, rng, x, y, high, leaf="willow", lean=0.04, size=5.0):
    """White, thin, light: boughs that go up and hang over in long thin twigs with small leaves, never two at one height; they hide part of the trunk."""
    colours, foot = LEAF[leaf], high * 0.034
    way = [(x, y + 4), (x + lean * high * 0.3 - 6, y - high * 0.33), (x + lean * high * 0.7 + 7, y - high * 0.68), (x + lean * high, y - high * 0.97)]
    q = b.curve(way, 18)
    twigs, boughs = [], []
    k, side = 0.33, rng.choice((-1, 1))
    while k < 0.95:
        at = q[int(k * (len(q) - 1))]
        out = high * rng.uniform(0.11, 0.27) * (1.20 - 0.85 * k)
        rise = out * rng.uniform(0.35, 0.95)
        end = (at[0] + side * out, at[1] - rise * 0.75)
        line = [tuple(at), (at[0] + side * out * 0.42, at[1] - rise * 0.82), end]
        boughs.append((line, 1.15 - k))
        c = b.curve(line, 10)
        for _ in range(int(4 + out / 11)):                    # the twigs that hang from it
            m = c[int(np.clip(rng.uniform(0.30, 1.05), 0, 1) * (len(c) - 1))]
            twigs.append((m[0] + rng.normal(0, 4), m[1], side * rng.uniform(0.0, 0.30) * out, high * rng.uniform(0.05, 0.17) * (1.25 - 0.5 * k), rng.random()))
        k += rng.uniform(0.028, 0.085)
        side = -side if rng.random() < 0.68 else side
    for _ in range(9):                                       # the tip
        twigs.append((q[-1][0] + rng.normal(0, 5), q[-1][1] + rng.uniform(0, 30), rng.normal(0, 16), high * rng.uniform(0.04, 0.09), rng.random()))

    def spray(tx, ty, dx, drop, shift):
        n = max(5, int(drop / 6.5))
        u = np.linspace(0, 1, n)
        xs = tx + dx * np.sin(u * math.pi / 2) + np.cumsum(rng.normal(0, 0.5, n))
        ys = ty - 0.10 * abs(dx) * np.sin(u * math.pi) + drop * u ** 1.25
        p.limb(np.stack([xs, ys], 1), np.linspace(1.5, 0.7, n), "5a5058", 0.25)
        for i in range(n):
            for _ in range(int(rng.integers(2, 5))):
                t = float(np.clip(0.44 + shift - 0.22 * (xs[i] - x) / (high * 0.25) + 0.12 * (1 - u[i]) + rng.normal(0, 0.10), 0.03, 1))
                p.leaf(xs[i] + rng.normal(0, 6.5), ys[i] + rng.normal(0, 5), rng.normal(1.2, 0.7), size * rng.uniform(1.0, 1.7), size * rng.uniform(0.65, 0.95), col(colours, t), t)

    for tx, ty, dx, drop, deep in twigs:                       # behind the trunk
        if deep < 0.5:
            spray(tx + rng.normal(0, 8), ty + 10, dx, drop, -0.24)
    trunk(p, rng, way, [foot * 1.35, foot, foot * 0.7, 2.5], "white", 0.6)
    for k in np.sort(rng.uniform(0.02, 0.85, 24)):           # black marks, each a short stroke across
        at = q[int(k * (len(q) - 1))]
        w = foot * (1.2 - 0.7 * k)
        x0 = at[0] + rng.uniform(-0.5, 0.2) * w
        p.stroke([(x0, at[1]), (x0 + w * 0.2, at[1] + 1), (x0 + w * 0.5, at[1])], max(1.4, w * rng.uniform(0.08, 0.2)), "3a3844", 0.2, rng, hairs=2)
    for line, thick in boughs:
        trunk(p, rng, line, [foot * 0.42 * thick, foot * 0.24 * thick, 1.2], "gray")
    for tx, ty, dx, drop, deep in sorted(twigs, key=lambda t: -t[1] + 60 * t[4]):
        spray(tx, ty, dx, drop, 0.05 + 0.14 * (deep - 0.5))


def dead_tree(p, rng, x, y, high, bark="gray", lean=0.1):
    """A drowned tree: bare boughs that end in claws, a bird would like it."""
    foot = high * 0.075

    def bough(x0, y0, a, long_, w, deep):
        bend = rng.normal(0, 0.35)
        pts = [(x0, y0)]
        for i in range(3):
            a2 = a + bend * (i + 1) / 3
            pts.append((pts[-1][0] + math.sin(a2) * long_ / 3, pts[-1][1] - math.cos(a2) * long_ / 3))
        if deep > 0:
            for _ in range(3 if deep > 1 else 2):
                k = rng.uniform(0.4, 0.95)
                at = pts[1 + int(k * 2)]
                bough(at[0], at[1], a + rng.choice((-1, 1)) * rng.uniform(0.4, 1.0), long_ * rng.uniform(0.4, 0.65), w * 0.42, deep - 1)
        trunk(p, rng, pts, [w, w * 0.6, w * 0.36, 1.2], bark)

    fork = (x + lean * high * 0.5, y - high * 0.45)
    for a in (-0.95, -0.35, 0.25, 0.85):
        bough(fork[0], fork[1] + foot * 0.3, a + rng.normal(0, 0.1), high * rng.uniform(0.34, 0.52), foot * 0.5, 2)
    trunk(p, rng, [(x, y + 5), (x - foot * 0.2, y - high * 0.15), (x + lean * high * 0.3, y - high * 0.3), fork], [foot * 1.7, foot, foot * 0.8, foot * 0.62], bark)
    roots(p, rng, x, y, foot * 1.2, bark, 5)


# --- low plants --------------------------------------------------------------------------------------------------------------------------


KINDS = {"willow": "the tree of the marsh, with hanging hair", "tree": "a broad tree with an open crown", "birch": "white and thin", "dead_tree": "a bare drowned tree", "reeds": "a bed of reeds",
         "tuft": "a tuft of grass", "flowers": "a patch of flowers", "bush": "a low bush, with bloom= in flower", "fern": "ferns", "lily": "leaves that lie on the water"}

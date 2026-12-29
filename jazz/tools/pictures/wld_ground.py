"""The ground of a painted world: strips that a game lays along the ground line, uphill and downhill, and the earth under them.

Each strip is W wide and HIGH tall and goes on at its own start. The line on which feet stand lies LINE px under its upper edge: above it what grows behind the feet,
below it the edge that hangs over, and then the strip fades into the earth, a strip of its own that is laid by its depth under the line and ends in one calm dark colour.
Where a ground ends nothing is cut: a cap (the turf bends over, planks are broken, a block is chipped) and a painted face down the wall.
    edge(kind, rng) -> [HIGH, W, 5]       depth(kind, rng) -> [DEEP, W, 5]       ends(kinds, earth, rng) -> pictures by name       KINDS: what a ground can wear
"""
import math

import numpy as np

import wld_brush as b
import wld_built as w
import wld_grow as g
import wld_herb
import wld_stroke
from wld_earth import CALM, DEEP, EARTH, HIGH, LINE, SIDE, W, _blocks, _earth, depth, fill, finds  # noqa: F401  (whoever paints a ground finds them here)

CAP, OUT = 176, 48   # px a cap is wide, and how many of them hang out over the end
JOINTS = (0, 40, 84, CAP - OUT)      # px from the end of a deck inward to the joints of its last planks
SHUT = 28            # px under the line down to which the planks have a dark board behind them: no slit between them and the beam lets the sky through
FACE = 176           # px a face is wide, 512 high; its nominal edge lies OUT px inside


def joints():
    """Where the planks of the strip of wood meet, in px. The game lays the strip so that two of them fall on the inner ends of the caps, and nothing looks sawn off."""
    cuts = np.cumsum(np.random.default_rng(31).uniform(40, 66, 60))
    return [0.0] + [round(float(c), 1) for c in cuts[cuts < W - 30]]


def _down(rng, wave=14, cell=260):
    """How far under the line each px lies; the line itself is nearly straight, only the paint wavers."""
    x, y = b.grid((HIGH, W))
    return y - LINE - (b.line_noise(W, cell, rng, 5, loop=True)[None] - 0.5) * wave


def _apart(rng, count):
    """So many places from 0 to 1, by chance and never close together."""
    return (np.arange(count) + rng.uniform(0.15, 0.85, count)) / count


def _bent(strip, x0, right, radius, drop):
    """A piece of a painted edge, bent over the last corner: the outer `radius` px sink along a quarter of a circle, so that turf goes round it as skin does."""
    piece = np.roll(strip, -x0, 1)[:, :CAP]
    if right:
        piece = piece[:, ::-1]                                                               # reckon as if the end were at the left
    out = np.zeros_like(piece)
    for x in range(CAP):
        t = np.clip((OUT + radius - x) / radius, 0, 1.25)
        d = drop * (1 - math.sqrt(max(0.0, 1 - min(t, 1.0) ** 2))) + max(0.0, t - 1) * 60
        k = int(round(d))
        out[k:, x] = piece[:HIGH - k, x]
    return out[:, ::-1] if right else out


def cap(kind, strip, rng, right, stone="gray"):
    """How a ground ends in the open. The end lies OUT px from the outer side; inward the cap fades into the strip that goes on under it (planks end at a joint)."""
    x, y = b.grid((HIGH, CAP))
    inn = (CAP - 1 - x if right else x) - OUT                                                 # px from the end inward, below 0 outside
    lit_ = not right
    p = b.Pad(CAP, HIGH)
    X = (lambda v: CAP - OUT - v) if right else (lambda v: OUT + v)                             # px inward -> px of the picture
    s = 1 if right else -1                                                                    # the way outward
    if kind == "wood":
        c = w.WOOD["gray"]
        p.shape([(X(1), LINE - 9), (X(CAP - OUT), LINE - 9), (X(CAP - OUT), LINE + SHUT), (X(1), LINE + SHUT)], w.col(c, 0.08), 0.08)
        cuts = JOINTS
        for k in range(3):                                                                     # three planks; the outer one is split, the next stands a little up
            a0, a1 = cuts[k] + 2, cuts[k + 1] - 1.5
            off = (3.0, -2.5, 0.5)[k]
            far = (-9, 0, 0)[k]
            t = (0.60, 0.76, 0.70)[k]
            p.shape([(X(a0 + far + 4), LINE - 14 + off), (X(a1), LINE - 14 + off * 0.4), (X(a1 - 2), LINE + 4 + off * 0.4), (X(a0 + far), LINE + 4 + off)], w.col(c, t), t + 0.08)
            for _ in range(6):
                u = rng.uniform(a0 + far + 3, a1 - 3)
                p.limb([(X(u + 2), LINE - 13 + off * 0.7), (X(u - 1), LINE + 3 + off * 0.7)], rng.uniform(1, 3), w.col(c, t + rng.normal(0, 0.14)), t + rng.normal(0, 0.12))
            low = LINE + 21 + rng.normal(0, 1.5)
            if k == 0:                                                                          # broken: teeth of wood
                teeth = [(X(a0 + far + v), LINE + 4 + off + u) for v, u in ((0, 0), (-9, 4), (1, 6), (-4, 10), (4, 11), (-2, 16), (5, 18))]
                p.shape(teeth + [(X(a1), low), (X(a1), LINE + 4 + off * 0.4)], w.col(c, 0.34), 0.28 if right else 0.40)
                p.limb([(X(a0 + far + 1), LINE - 3 + off), (X(a0 + far + 12), LINE - 5 + off), (X(a0 + far + 27), LINE - 4 + off)], [3.4, 2.0, 0.6], w.col(c, 0.05), 0.05)
            else:
                p.shape([(X(a0), LINE + 4 + off), (X(a1), LINE + 4 + off * 0.4), (X(a1), low), (X(a0), low)], w.col(c, 0.36), 0.30)
            for _ in range(3):
                v = rng.uniform(7, 18)
                p.limb([(X(a0 + 2), LINE + v + off * 0.6), (X(a1 - 2), LINE + v + off * 0.4)], rng.uniform(1.2, 3), w.col(c, 0.36 + rng.normal(0, 0.12)), 0.30 + rng.normal(0, 0.1))
            p.limb([(X(a0 + far + 2), LINE + 4.5 + off), (X(a1), LINE + 4.5 + off * 0.4)], 2.2, w.col(c, 0.98), 0.95)
        dark = w.WOOD["brown"]                                                                  # the beam: it sticks out, its head shows the rings
        head = 6
        for v0, v1, t in ((LINE + 24, LINE + 47, 0.30),):
            p.shape([(X(-head), v0), (X(CAP - OUT), v0), (X(CAP - OUT), v1), (X(-head), v1)], w.col(dark, t), t)
            for v, u in ((v0 + 2, 0.45), (v0 + 11, 0.12), (v0 + 13, 0.34), (v1 - 2, 0.06)):
                p.limb([(X(-head + 2), v), (X(CAP - OUT), v + rng.normal(0, 1))], 3, w.col(dark, u), u)
            q = 0.80 if lit_ else 0.34
            p.shape([(X(-head - 7), v0 + 1), (X(-head + 1), v0 - 1), (X(-head + 1), v1 + 1), (X(-head - 7), v1 - 2)], w.col(c, q), q)
            p.limb([(X(-head - 3), v0 + 5), (X(-head - 4), v1 - 6)], 2, w.col(dark, 0.2), 0.2)
        for k in range(5):
            p.limb([(X(15 + 5 * k), LINE + 22), (X(16.5 + 5 * k), LINE + 49)], 4.4, b.ramp(w.THATCH["straw"], np.float32(0.62 - 0.07 * k)), 0.62 - 0.08 * k)
        p.limb([(X(24), LINE + 47), (X(20), LINE + 62), (X(25), LINE + 78)], [3.5, 2.5, 1.5], b.ramp(w.THATCH["straw"], np.float32(0.45)), 0.4)
        pic = p.get()
        soft = wld_stroke.finish(pic, rng, (5, 3), 0.022, 0.0, r=1.5, turn_by=0.06)
        soft[..., :4] = soft[..., :4] * 0.45 + pic[..., :4] * 0.55
        low_ = b.smooth(y, LINE + 21, LINE + 25)                                                # its beam goes over into the one of the strip within 40 px, its planks end at a joint
        soft[..., 4] *= 1 - low_ * b.smooth(inn, CAP - OUT - 40, CAP - OUT - 2)
        return soft
    x0 = int(rng.integers(0, W))
    turf = kind not in ("stone", "path")
    if kind == "stone":
        pic = np.roll(strip, -x0, 1)[:, :CAP].copy()
        wild = (b.noise((HIGH, CAP), 34, rng, 4) - 0.5) * 16
        corner = inn - 26 * np.exp(-np.maximum(y - LINE + 14, 0) / 16.0)                          # the upper corner is broken off
        step = 7 * (np.mod(np.floor((y - LINE) / 47.0), 2))                                       # every second block stands out a little
        d = corner + wild * 0.55 + step
        pic[..., 4] *= b.smooth(d, 0, 2.5)
        rim = b.smooth(15 - d, 0, 12)
        pic[..., 3] = np.clip(pic[..., 3] + rim * (0.42 if lit_ else -0.34), 0, 1)
        pic[..., :3] = b.mix(pic[..., :3], b.ramp(w.STONE[stone], 0.15 + 0.75 * pic[..., 3]), rim * 0.75)
        g.clump(p, rng, X(26), LINE + 3, 24, 0.5, g.LEAF[_moss(stone)], 0.10, 5, 1.0)
        wld_herb.vines(p, rng, X(4) - 12, X(4) + 14, LINE + 12, 92, _moss(stone), 7)
    else:
        pic = _bent(strip, x0, right, 62 if turf else 40, 46 if turf else 22)
        r = 62 if turf else 40
        t = np.clip((r - inn) / r, 0, 1)                                                      # outside of the round corner there is only air
        pic[..., 4] *= b.smooth(inn + (b.line_noise(HIGH, 30, rng, 3)[:, None] - 0.5) * 14, -3, 2) * b.smooth(y - LINE + 60 - 44 * (1 - np.sqrt(1 - t ** 2)) , 0, 10)
        colours = g.GRASS[{"grass": "green"}.get(kind, kind)] if turf else g.GRASS["dry"]
        for k in range(5 if turf else 3):                                                       # roots that lost their earth
            u = rng.uniform(-6, 40)
            long_ = rng.uniform(70, 150)
            g.trunk(p, rng, [(X(u), LINE + 30), (X(u - 9), LINE + 30 + long_ * 0.45), (X(u - 6 + rng.normal(0, 9)), LINE + 30 + long_)], [rng.uniform(5, 9), 4, 1.2], "brown" if kind != "blue" else "blue")
        for lane in range(5 if turf else 2):                                                    # leaves that hang over the round corner, dark ones below
            for _ in range(46 if turf else 14):
                q = rng.random()                                                              # the way round the corner, 0 above to 1 at the side
                a = q * math.pi / 2
                R = 58 - lane * 7
                px, py = 50 - R * math.sin(a), LINE + 50 - R * math.cos(a) + (4 - lane) * 5 + rng.normal(0, 3)
                t = float(np.clip((0.62 if lit_ else 0.40) - 0.10 * (4 - lane) + (0.10 if lit_ else -0.22) * q + rng.normal(0, 0.08), 0.03, 1))
                size = rng.uniform(15, 30)
                hang = math.pi / 2 + (-s) * (1.15 * (1 - q)) * 0.9 + rng.normal(0, 0.25)
                p.leaf(X(px) + s * size * 0.12, py + size * 0.22, hang, size, rng.uniform(4, 7), b.ramp(colours, np.float32(t)), t)
        for _ in range(9 if turf else 5):                                                       # some blades stand up and out
            h = rng.uniform(20, 46)
            u = rng.uniform(4, 40)
            t = float(np.clip(rng.normal(0.55, 0.14), 0.05, 1))
            p.blade(X(u), LINE + 8 + max(0, 20 - u) * 0.8, h, s * rng.uniform(0.2, 0.9) * h, rng.uniform(3, 5), b.ramp(colours, np.float32(t)), t, min(1, t + 0.15))
    pic = b.over(pic, p.get())
    pic[..., 4] *= b.smooth(CAP - OUT - 4 - inn - 26 * b.line_noise(HIGH, 26, rng, 3)[:, None], 0, 26)       # inward it goes over into the strip, along a wild line
    pic[..., 4] *= b.smooth(HIGH - 8 - y - 60 * b.line_noise(CAP, 40, rng, 3)[None], 0, 40)
    return wld_stroke.finish(pic, rng, (6, 4, 2) if turf else (8, 5, 3), 0.026, 0.1)


def face(kind, rng, right, stone="gray", high=512):
    """The side of a ground that ends or steps: a wall of its earth or its blocks, its rim bitten, lit on the side of the sun. Its upper and lower end meet when every second one is turned over."""
    x, y = b.grid((high, FACE))
    inn = (FACE - 1 - x if right else x) - OUT
    lit_ = not right
    n = lambda c, o=4: b.noise((high, FACE), c, rng, o) - 0.5
    if kind == "stone":
        base = _blocks(rng, (high, FACE), w.STONE[stone], 118, 85.3, _moss(stone))
        step = 9 * np.mod(np.floor(y / 85.3), 2)
        d = inn + step + n(40) * 14 - 2
        l, rgb = base[..., 3], base[..., :3]
    else:
        c = EARTH[kind]
        bulge = b.line_noise(high, 120, rng, 4)[:, None] - 0.5
        d = inn + bulge * 24 + n(46) * 16
        lump = n(64, 5)
        gy, gx = np.gradient(b.blur(lump, 3))
        l = 0.32 + (gx * (1 if not right else -1) * 0.9 + gy) * 14 + n(150) * 0.3
        layer = b.smooth(np.abs(np.mod(y + bulge * 40 + inn * 0.25, 128) - 64), 40, 46)
        l = l + layer * 0.10
        rgb = b.ramp(c, 0.12 + 0.55 * l + layer * 0.10)
    round_ = np.exp(-np.maximum(d, 0) / 26.0)
    l = l + round_ * (0.44 if lit_ else -0.26) - 0.16 * np.exp(-((d - 62) / 30.0) ** 2) * lit_
    rgb = b.mix(rgb, b.ramp(w.STONE[stone] if kind == "stone" else EARTH[kind], 0.10 + 0.72 * np.clip(l, 0, 1)), round_ * 0.8)
    pic = b.flat((high, FACE), rgb, np.clip(l, 0, 1), b.smooth(d, 0, 2.5))
    p = b.Pad(FACE, high)
    X = (lambda v: FACE - OUT - v) if right else (lambda v: OUT + v)
    if kind != "stone":
        for _ in range(5):                                                                    # roots and a few stones in the wall
            u, v, long_ = rng.uniform(8, 60), rng.uniform(10, high - 170), rng.uniform(70, 160)
            g.trunk(p, rng, [(X(u), v), (X(u - 8), v + long_ * 0.5), (X(u + rng.normal(0, 14)), v + long_)], [rng.uniform(4, 8), 4, 1.2], "brown" if kind != "blue" else "blue")
        for _ in range(6):
            t = rng.uniform(0.35, 0.8) * (1 if lit_ else 0.6)
            u, v, r = rng.uniform(6, 70), rng.uniform(20, high - 20), rng.uniform(12, 26)
            p.dab(X(u), v + 3, 0.1, r * 1.2, r * 0.8, b.ramp(w.STONE["warm"], np.float32(0.05)), 0.05, rng)
            p.dab(X(u), v, 0.1, r * 1.1, r * 0.7, b.ramp(w.STONE["warm"], np.float32(t)), t, rng)
    else:
        for _ in range(3):
            v = rng.uniform(20, high - 160)
            wld_herb.vines(p, rng, X(8) - 10, X(8) + 12, v, rng.uniform(70, 130), _moss(stone), 6)
    pic = b.over(pic, p.get())
    pic[..., 4] *= b.smooth(FACE - OUT - 6 - inn - 46 * b.line_noise(high, 60, rng, 4)[:, None], 0, 44)
    return wld_stroke.finish(pic, rng, (8, 5, 3), 0.026, 0.1)


def ends(kinds, strips, earth, rng, stone="gray"):
    """All that ends or lies in a ground, by name: cap_<kind>_left, cap_<kind>_right, face_earth_left ..., face_stone_left ..., find_0 to find_3. rng: what gives each its own luck by its name."""
    out = {}
    for kind, strip in zip(kinds, strips):
        for right in (False, True):
            name = "cap_%s_%s" % (kind, "right" if right else "left")
            out[name] = cap(kind, strip, rng(name), right, stone)
    for kind in ["earth"] + (["stone"] if "stone" in kinds else []):
        for right in (False, True):
            name = "face_%s_%s" % (kind, "right" if right else "left")
            out[name] = face(earth if kind == "earth" else "stone", rng(name), right, stone)
    for i, pic in enumerate(finds(earth, rng("finds"))):
        out["find_%d" % i] = pic
    return out


def _turf(p, rng, kind, deep=1.0, flowers=()):
    """Grass that stands behind the line and hangs over it: dark at the back, then lanes that get lighter, with a wild, uneven rim below."""
    colours = g.GRASS[kind]
    hang, patch = b.line_noise(W, 90, rng, 5, 0.65, loop=True), b.line_noise(W, 150, rng, 4, 0.6, loop=True)
    high = np.clip(b.line_noise(W, 190, rng, 5, 0.6, loop=True) * 2.2 - 0.65, 0.05, 1.4)
    low = (14 + 62 * np.clip(hang * 1.7 - 0.45, 0, 1.2) ** 1.5) * deep
    for px in rng.uniform(0, W, 1500):                                     # behind the feet, in the shade
        i = int(px)
        h = (22 + 46 * high[i]) * rng.uniform(0.5, 1.2)
        l = float(np.clip(0.22 + 0.4 * (patch[i] - 0.5) + rng.normal(0, 0.1), 0.02, 1))
        p.blade(px, LINE - 6 + rng.uniform(-5, 5), h, rng.normal(0.16, 0.34) * h, rng.uniform(3, 5.5), b.ramp(colours, np.float32(l)), l * 0.7, l + 0.12)
    p.shape([(0, LINE - 12)] + [(x, LINE - 9 + 5 * math.sin(x / W * 2 * math.pi * 9)) for x in range(0, W, 16)] + [(W, LINE - 12), (W, LINE + 12), (0, LINE + 12)], b.ramp(colours, np.float32(0.30)), 0.42)
    for lane in range(6):                                                  # what hangs over the edge, from below to above
        q0 = 1 - lane / 6
        for px in rng.uniform(0, W, 1050):
            i = int(px)
            q = max(0.0, q0 + rng.uniform(-0.14, 0.14))
            y = LINE + q * low[i]
            s = rng.uniform(13, 27)
            l = float(np.clip(0.58 - 0.50 * q + 0.42 * (patch[i] - 0.5) + rng.normal(0, 0.08), 0.02, 1))
            a = rng.normal(1.45, 0.42) if q > 0.12 else rng.normal(0.5, 1.0)
            p.leaf(px, y + s * 0.25, a, s, rng.uniform(4, 7), b.ramp(colours, np.float32(l)), l)
    for px in rng.uniform(0, W, 1500):                                     # short bright blades on the line itself, where the feet are
        i = int(px)
        h = (7 + 15 * high[i]) * rng.uniform(0.6, 1.2)
        l = float(np.clip(0.52 + 0.45 * (patch[i] - 0.5) + rng.normal(0, 0.13), 0.05, 1))
        p.blade(px, LINE + rng.uniform(-2, 12), h, rng.normal(0.2, 0.4) * h, rng.uniform(3, 5), b.ramp(colours, np.float32(l)), l, min(1, l + 0.15))
    for f in range(len(flowers) * 7):
        cx, kind_ = rng.uniform(0, W), flowers[f % len(flowers)]
        for _ in range(int(rng.integers(1, 6))):
            wld_herb.flower(p, rng, (cx + rng.normal(0, 24)) % W, LINE + rng.uniform(-8, 6), rng.uniform(18, 46), kind_, rng.normal(2, 5))


def _moss(stone):
    return "blue" if stone == "blue" else "green"


def edge(kind, rng, earth="brown", flowers=("daisy", "marigold"), stone="gray"):
    """grass, dry, lush, blue: turf. path: trodden earth. wood: planks on posts. stone: worn blocks with moss."""
    x, y = b.grid((HIGH, W))
    down = _down(rng, 12 if kind != "wood" else 2)
    fade = b.smooth(HIGH - 6 - y + (b.noise((HIGH, W), 60, rng, 4, loop=True) - 0.5) * 60, 0, 70) * b.smooth(HIGH - 2 - y, 0, 16)
    p = b.Pad(W, HIGH, loop=True)
    if kind == "wood":
        c = w.WOOD["gray"]
        p.shape([(0, LINE - 13), (W, LINE - 13), (W, LINE + SHUT), (0, LINE + SHUT)], w.col(c, 0.08), 0.08)
        cuts = joints() + [W]
        for a, d in zip(cuts[:-1], cuts[1:]):                                # planks that lie across: their tops, seen flat, and their ends
            t, off = 0.72 + rng.normal(0, 0.07), rng.normal(0, 1.6)
            p.shape([(a + 6, LINE - 14 + off), (d + 3, LINE - 14 + off), (d - 2, LINE + 4 + off), (a + 1.5, LINE + 4 + off)], w.col(c, t), t + 0.08)
            for _ in range(5):
                u = rng.uniform(a + 3, d - 3)
                p.limb([(u + 4, LINE - 13 + off), (u, LINE + 3 + off)], rng.uniform(1, 3), w.col(c, t + rng.normal(0, 0.14)), t + rng.normal(0, 0.12))
            p.shape([(a + 1.5, LINE + 4 + off), (d - 2, LINE + 4 + off), (d - 2, LINE + 21 + off + rng.normal(0, 2)), (a + 1.5, LINE + 21 + off + rng.normal(0, 2))], w.col(c, 0.36), 0.30)
            for _ in range(3):
                v = rng.uniform(6, 19)
                p.limb([(a + 3, LINE + v + off), (d - 4, LINE + v + off + rng.normal(0, 1))], rng.uniform(1.2, 3), w.col(c, 0.36 + rng.normal(0, 0.12)), 0.30 + rng.normal(0, 0.1))
            p.limb([(a + 2, LINE + 4.5 + off), (d - 2, LINE + 4.5 + off)], 2.2, w.col(c, 0.98), 0.95)
        for i in range(8):                                                   # the game takes one of them for all its posts, the beam lies before them
            px = (i + 0.5) * W / 8
            w.post(p, rng, px, LINE + 20, HIGH - 4, 26, w.WOOD["brown"], 0.42, 0.45)
            for k in range(4):
                p.limb([(px - 15, LINE + 52 + k * 5), (px + 15, LINE + 50 + k * 5)], 4.2, b.ramp(w.THATCH["straw"], np.float32(0.55 - 0.1 * k)), 0.5 - 0.1 * k)
        w.boards(p, rng, [(0, LINE + 24), (W, LINE + 24), (W, LINE + 46), (0, LINE + 46)], w.WOOD["brown"], 0.30, 2, upright=False)
        pic = p.get()
        return wld_stroke.finish(pic, rng, (6, 4, 2), 0.022, 0.0, loop=True)
    if kind == "stone":
        body = np.zeros((HIGH, W, 5), np.float32)
        blocks = _blocks(rng, (HIGH - LINE + 18, W), w.STONE[stone], 146, (HIGH - LINE + 18) / 2, _moss(stone))
        body[LINE - 18:] = blocks
        rim = b.smooth(down, -7, -4) * b.smooth(16 - down, 0, 6)
        body[..., 3] = np.clip(body[..., 3] + rim * 0.34, 0, 1)
        body[..., :3] = b.mix(body[..., :3], b.ramp(w.STONE[stone], 0.45 + 0.5 * body[..., 3]), rim * 0.8)
        body[..., 4] = b.smooth(down + 9, 0, 3) * fade
        for u in rng.random(15):                                              # moss and grass in the cracks
            g.clump(p, rng, u * W, LINE + rng.uniform(-4, 6), rng.uniform(16, 44), 0.42, g.LEAF[_moss(stone)], 0.10, 5, 1.0)
            if rng.random() < 0.6:
                wld_herb.vines(p, rng, u * W - 22, u * W + 22, LINE + 6, rng.uniform(40, 130), _moss(stone), 8)
            wld_herb.tuft(p, rng, u * W + rng.normal(0, 40), LINE, 26, rng.uniform(26, 52), 16, _moss(stone), 3.6)
        return wld_stroke.finish(b.over(body, p.get()), rng, (8, 5, 3), 0.022, 0.1, loop=True)
    body = _earth(rng, (HIGH, W), EARTH[earth], 20, 12)
    path = kind == "path"
    near = np.exp(-np.maximum(down, 0) / (16 if path else 26))
    body[..., 3] = np.clip(body[..., 3] + (0.50 * near if path else -0.20 * near), 0, 1)
    body[..., :3] = b.mix(body[..., :3], b.ramp(EARTH["clay"], 0.35 + 0.6 * body[..., 3]) if path else b.ramp(EARTH[earth], np.float32(0.06)), near * (0.8 if path else 0.6))
    body[..., 4] = b.smooth(down + (4 if path else 0), -1, 2) * fade
    for u in _apart(rng, 0 if path else 6):                                   # thin roots that hang out of the earth, far apart: many short ones look like cracks
        px, long_, way = u * W, rng.uniform(70, 150), rng.normal(0, 10)
        g.trunk(p, rng, [(px, LINE + 20), (px + way * 0.3, LINE + long_ * 0.45), (px + way + rng.normal(0, 7), LINE + long_ * 0.8), (px + way * 1.4, LINE + long_)], [rng.uniform(4, 7), 4, 2.4, 0.8], "brown")
    if path:
        for u in rng.random(26):                                              # a little grass at the side, stones on the way
            wld_herb.tuft(p, rng, u * W, LINE + rng.uniform(-6, 8), 20, rng.uniform(14, 40), 14, "dry" if u < 0.4 else "green", 3.4)
        for u in rng.random(40):
            t = rng.uniform(0.5, 0.9)
            p.dab(u * W, LINE + rng.uniform(-6, 5), 0, rng.uniform(8, 22), rng.uniform(5, 9), b.ramp(w.STONE["warm"], np.float32(t)), t, rng)
    else:
        _turf(p, rng, {"grass": "green"}.get(kind, kind), 1.0, flowers)
    return wld_stroke.finish(b.over(body, p.get()), rng, (6, 4, 2) if not path else (8, 5, 3), 0.026, 0.1, loop=True)


KINDS = {"grass": "turf that hangs over", "lush": "wet, deep green turf", "dry": "yellow turf", "blue": "turf of the night wood", "path": "trodden earth", "wood": "planks on posts", "stone": "worn blocks with moss"}

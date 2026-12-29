"""What people built and what lies about in a painted world: stilt houses, jetties, boats, lanterns, fences, barrels, a sunken tower, arches, steps, rocks.

Things with planes (houses) are drawn plane by plane on a wld_brush.Pad, each with its own light; round and stony things are arrays, reckoned from their form.
A drawing function gives back what the game lights later: {"glows": [[x, y, wide, high]], with "arch" when it is round above, "lamps": [[x, y, how strong]], "smoke": [[x, y]]}, px of the pad.
"""
import math

import numpy as np

import wld_brush as b
import wld_grow as g

WOOD = {"brown": ["4b4144", "6c5b56", "8f7965", "b09a7d", "d1be9e"], "gray": ["55545e", "75727a", "98938f", "bab2a4", "dad1bd"], "red": ["5a3a3c", "7d4c45", "a3664f", "c48a66", "deb48a"], "tar": ["34333f", "4a474f", "655e60", "857b74", "aa9e8f"]}
HAZY = {k: [b.toward(v, "9aa6ac", 0.42) for v in vs] for k, vs in WOOD.items()}                             # wood that stands farther away
THATCH = {"straw": ["66574f", "8a765c", "ad9669", "ccb888", "e6d8b2"], "old": ["545058", "78706a", "9b9078", "bcb08e", "d9cfae"], "reed": ["5b5a4c", "817c58", "a89f68", "cbbf82", "e6dcae"], "moss": ["4d5a4c", "69774f", "8c935a", "b0ac70", "d3cb95"], "slate": ["484e60", "63697a", "848892", "a7a7a6", "cdc8b8"]}
STONE = {"gray": ["4b4f63", "6b6e7e", "8f9094", "b5b2a8", "d8d2c0"], "warm": ["55505f", "7c7074", "a39184", "c7b39a", "e4d5ba"], "blue": ["434e68", "5e6d86", "8193a4", "a9b8bc", "d0dacf"], "dark": ["383c50", "535768", "727480", "94938f", "b9b4a4"]}


def col(ramp, t):
    return b.ramp(ramp, np.float32(t))


# --- planes ------------------------------------------------------------------------------------------------------------------------------
def at(quad, u, v):
    """The place u along, v down on a plane with the corners upper left, upper right, lower right, lower left."""
    a, c, d, e = (np.asarray(q, float) for q in quad)
    return (a * (1 - u) + c * u) * (1 - v) + (e * (1 - u) + d * u) * v


def boards(p, rng, quad, colours, light, count, upright=True, gap=0.07, worn=0.5, hang=0.0):
    """A plane of boards, none like the other: tones, crooked ends, dark gaps, a worn bright edge on each."""
    p.shape([at(quad, u, v) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))], col(colours, 0.02), 0.03)
    cuts = np.linspace(0, 1, count + 1) + np.pad(rng.normal(0, 0.12 / count, count - 1), 1)
    for i in range(count):
        a, c = cuts[i] + gap / count * 0.5, cuts[i + 1] - gap / count * 0.5
        e0, e1 = rng.uniform(-0.01, 0.015), 1 + rng.uniform(-0.02, 0.02) + hang * rng.random()
        t = light + rng.normal(0, 0.08)
        face = lambda u, v: at(quad, u, v) if upright else at(quad, v, u)
        long_ = np.linalg.norm(face((a + c) / 2, 1) - face((a + c) / 2, 0))
        wide = np.linalg.norm(face(c, 0.5) - face(a, 0.5))
        wob = rng.normal(0, 0.02 / count, 4)
        p.shape([face(a + wob[0], e0), face(c + wob[1], e0), face(c + wob[2], e1), face(a + wob[3], e1)], col(colours, 0.12 + 0.68 * t), t)
        for _ in range(max(2, int(wide / 3))):                        # grain
            v0 = rng.uniform(0, 0.8)
            v1 = min(e1, v0 + rng.uniform(0.15, 0.6))
            u = rng.uniform(a, c)
            q = [face(u + rng.normal(0, 0.05) * (c - a), v) for v in np.linspace(max(v0, e0), v1, 5)]
            d = rng.normal(0, 0.13)
            p.limb(q, rng.uniform(0.8, max(1.2, wide * 0.16)), col(colours, 0.12 + 0.68 * t + d), t + d)
        if worn and light > 0.25:
            q = [face(a + 0.05 * (c - a), v) for v in np.linspace(e0 + 0.01, e1 - 0.02, 7)]
            p.limb(q, max(1.0, wide * 0.09), col(colours, 0.95), min(1, t + 0.30))
        if long_ > 60 and rng.random() < 0.6:                         # a nail, a knot
            q = face((a + c) / 2, rng.uniform(0.05, 0.12))
            p.dab(q[0], q[1], 0, 3, 3, col(colours, 0.0), 0.05, rng)


def thatch(p, rng, quad, colours, light, rows=4, eave=16.0, sag=0.03, moss=0.35, fall=0.10, hollow=0.05):
    """One side of a roof of straw or reed. Large calm planes first, then rows that lie over each other, each with its shade below and a few loose straws, and last the cut edge.
    quad: ridge left, ridge right, eave right, eave left. hollow: how much the side bends inward between ridge and eave. fall: how much darker it gets downward."""
    q = [np.asarray(v, float) for v in quad]
    wide = max(np.linalg.norm(q[2] - q[3]), 1.0)
    slope = np.linalg.norm((q[3] + q[2]) / 2 - (q[0] + q[1]) / 2)
    n = lambda cell, o=3: b.line_noise(256, cell, rng, o) - 0.5
    sink, patch, wet = n(120), n(70, 4), b.noise((256, 256), 105, rng, 5, (1, 1.5))

    def on(u, v):
        k = int(np.clip(u, 0, 1) * 255)
        a = at(q, u, v)
        return a + (0, hollow * slope * math.sin(math.pi * min(max(v, 0.0), 1.0)) * 0.9 + (4 * u * (1 - u) * sag + sink[k] * 0.05) * slope * (1 - v))

    def tone(u, v, t):
        c = col(colours, 0.14 + 0.72 * t)
        w = wet[int(np.clip(v, 0, 0.99) * 255), int(np.clip(u, 0, 1) * 255)] + 0.10 * v
        if moss and w > 0.80 - moss * 0.42:
            c = b.mix(c, col(g.LEAF["green"], 0.10 + t * 0.70), min(0.62, (w - 0.80 + moss * 0.42) * 3.2))
        return c

    rim = [on(u, 0) for u in np.linspace(0, 1, 14)] + [on(1, v) for v in np.linspace(0, 1, 9)] + [on(u, 1) for u in np.linspace(1, 0, 14)] + [on(0, v) for v in np.linspace(1, 0, 9)]
    p.shape(rim, col(colours, 0.14 + 0.72 * light), light)
    plane = lambda u, v: light - fall * (v - 0.4) + patch[int(np.clip(u, 0, 1) * 255)] * 0.30

    def straw(u, v0, v1, w, t):
        pts = [on(u + rng.normal(0, 0.003), v) for v in np.linspace(max(v0, 0), min(v1, 1), 5)]
        p.limb(pts, w * np.array([0.5, 0.95, 1, 0.9, 0.35]), tone(u, (v0 + v1) / 2, t), t)

    for _ in range(int(wide * 1.1)):                                       # the calm planes: broad, long, close to each other in tone
        u, v = rng.random(), rng.uniform(-0.1, 0.9)
        straw(u, v, v + rng.uniform(0.25, 0.45), rng.uniform(6, 12), plane(u, v) + rng.normal(0, 0.022))
    cuts = [0.02] + [(k + rng.uniform(-0.12, 0.12)) / rows for k in range(1, rows)] + [1.0]
    for k in range(1, rows):                                               # rows: a soft shade under each, its own edge uneven, lit where it stands out
        wave = b.line_noise(256, 40, rng, 3) - 0.5
        there = b.smooth(b.line_noise(256, 75, rng, 2), 0.32, 0.62)          # here and there a row is lost: that is the quiet
        for _ in range(int(wide * 0.95)):
            u = rng.random()
            i = int(u * 255)
            v = cuts[k] + wave[i] * 0.16
            if there[i] > rng.random() * 0.9:
                straw(u, v - 0.01, v + rng.uniform(0.05, 0.11), rng.uniform(3, 6), plane(u, v) - 0.13 * there[i] + rng.normal(0, 0.02))
        for _ in range(int(wide * 0.80)):
            u = rng.random()
            i = int(u * 255)
            v = cuts[k] + wave[i] * 0.16
            if there[i] > rng.random():
                straw(u, v - rng.uniform(0.08, 0.20), v + rng.uniform(-0.004, 0.022), rng.uniform(2.6, 4.6), plane(u, v) + 0.10 * there[i] + rng.normal(0, 0.03))
    for _ in range(int(wide / 11)):                                        # few accents: a dark gap, a bright straw
        u, v = rng.random(), rng.uniform(0.05, 0.9)
        d = 0.20 if rng.random() < 0.55 else -0.26
        straw(u, v, v + rng.uniform(0.06, 0.16), rng.uniform(1.4, 2.6), plane(u, v) + d)
    hang = 0.72 + 0.56 * b.line_noise(256, 26, rng, 3)
    for lane, (deep, t) in enumerate(((1.0, -0.40), (0.70, -0.06), (0.30, 0.16))):   # the cut edge, thick as an arm: dark below, then the straws, lit on their heads
        for u in rng.random(int(wide / (1.5 + lane * 0.6))):
            a = on(float(u), 1.0)
            d = eave * deep * hang[int(u * 255)] * rng.uniform(0.90, 1.06)
            p.limb([a + (rng.normal(0, 2), -eave * 0.55), a + (0, d * 0.4), a + (rng.normal(0, 1.6), d)], [4.2, 4.6, 2.2], tone(float(u), 0.95, max(0.02, plane(float(u), 1.0) + t)), max(0.0, plane(float(u), 1.0) + t + rng.normal(0, 0.03)))


def ridge(p, rng, a, c, thick, colours, light=0.7, sticks=4):
    """The roll of straw that lies on the ridge, bound with rope, with crossed sticks that hold it."""
    a, c = np.asarray(a, float), np.asarray(c, float)
    way = c - a
    line = [a - way * 0.035 + (0, -thick * 0.30), a + way * 0.25 + (0, thick * 0.10), a + way * 0.55 + (0, thick * 0.16), a + way * 0.82 + (0, thick * 0.05), c + way * 0.03 + (0, -thick * 0.25)]
    q = b.curve(line, 8)
    p.limb(q + (0, thick * 0.34), thick * 1.25, col(colours, 0.10), 0.10)
    for v in np.linspace(0.42, -0.42, 9):
        t = float(np.clip(light - 0.85 * v, 0.05, 1))
        for _ in range(4):
            i = int(rng.integers(0, len(q) - 8))
            j = min(len(q), i + int(rng.integers(8, 22)))
            d = t + rng.normal(0, 0.05)
            p.limb(q[i:j] + (0, v * thick), thick * 0.20, col(colours, 0.12 + 0.76 * d), d)
    for k in np.linspace(0.06, 0.94, sticks * 2 + 1):
        z = q[int(k * (len(q) - 1))]
        for d in (-2, 1.5):
            p.limb([z + (d - 1.5, -thick * 0.56), z + (d + 2.5, 0), z + (d + 1, thick * 0.56)], 2.0, col(WOOD["tar"], 0.25), 0.3)
    for k in np.linspace(0.13, 0.87, sticks):
        z = q[int(k * (len(q) - 1))] + (rng.normal(0, 3), 0)
        r = thick * rng.uniform(1.15, 1.4)
        for s in (-1, 1):
            x0 = [z + (s * r * 0.75, r * 0.95), z + (-s * r * 0.05, -r * 0.15), z + (-s * r * 0.55, -r * 0.85)]
            p.limb([v + (2, 2) for v in x0], thick * 0.24, col(WOOD["tar"], 0.05), 0.05)
            p.limb(x0, thick * 0.21, col(WOOD["gray"], 0.45 if s > 0 else 0.68), 0.42 if s > 0 else 0.75)


def post(p, rng, x, y0, y1, wide, colours, light=0.5, wet=0.0, lean=0.0):
    """An upright post from y0 (above) to y1 (below): lit left, dark right, green and dark where the water stands."""
    long_ = y1 - y0
    p.limb([(x + lean, y0), (x + lean * 0.5, (y0 + y1) / 2), (x, y1)], [wide, wide * 1.04, wide * 1.1], col(colours, 0.06), 0.05)
    for v in np.linspace(-0.36, 0.40, max(3, int(wide / 4))):
        t = float(np.clip(light * 1.15 - 1.05 * v + 0.05, 0.02, 1))
        for _ in range(2):
            a, c = sorted(rng.uniform(0, 1, 2))
            c = min(1, c + 0.35)
            q = [(x + lean * (1 - k) + v * wide + rng.normal(0, 0.5), y0 + long_ * k) for k in np.linspace(a, c, 5)]
            d = t + rng.normal(0, 0.08)
            p.limb(q, max(1.0, wide * 0.20), col(colours, 0.10 + 0.72 * d), d)
    p.dab(x + lean, y0 + 1, 0, wide * 1.02, wide * 0.34, col(colours, 0.80), min(1.0, light + 0.35), rng)
    if wet:                                                              # green and dark where the water was, thinner upwards
        for _ in range(int(wide * 1.6)):
            v, k = rng.uniform(-0.5, 0.5), wet * rng.uniform(0.35, 1.25)
            p.limb([(x + v * wide * 0.92, y1), (x + v * wide * 0.92, y1 - long_ * k * 0.6), (x + v * wide * 0.92 + 1, y1 - long_ * k)], [3.6, 2.6, 0.8], b.mix(col(colours, 0.10), b.hexa("46604e"), float(rng.uniform(0.3, 0.8))), 0.20 - 0.24 * v)


def lantern(p, rng, x, y, size=26.0, colours=None):
    """A lantern that hangs from x, y: a ring, a small roof, four panes, a wick. It is painted unlit: the light comes from the game."""
    c = colours or WOOD["tar"]
    s = size
    p.limb([(x, y), (x, y + s * 0.30)], 2.2, col(c, 0.4), 0.4)
    top = y + s * 0.30
    p.shape([(x - s * 0.24, top + s * 0.40), (x + s * 0.24, top + s * 0.40), (x + s * 0.28, top + s * 1.10), (x - s * 0.28, top + s * 1.10)], "93a09a", 0.62)
    p.shape([(x - s * 0.20, top + s * 0.46), (x - s * 0.04, top + s * 0.46), (x - s * 0.12, top + s * 1.02), (x - s * 0.23, top + s * 1.02)], "d3d8c6", 0.92)
    p.limb([(x + s * 0.03, top + s * 1.05), (x + s * 0.03, top + s * 0.80)], s * 0.12, "e0b878", 0.7)
    for u in (-0.25, 0.02, 0.27):
        p.limb([(x + u * s, top + s * 0.40), (x + u * s * 1.12, top + s * 1.10)], 2.4, col(c, 0.35 if u < 0 else 0.10), 0.5 if u < 0 else 0.1)
    p.shape([(x - s * 0.42, top + s * 0.42), (x, top), (x + s * 0.42, top + s * 0.42)], col(c, 0.35), 0.35)
    p.limb([(x - s * 0.40, top + s * 0.40), (x - s * 0.02, top + 2)], 2.6, col(c, 0.95), 0.95)
    p.limb([(x - s * 0.34, top + s * 1.12), (x + s * 0.34, top + s * 1.12)], s * 0.14, col(c, 0.30), 0.35)
    return [round(x), round(top + s * 0.78), 1.0]


def lamp_post(p, rng, x, y, high, wood="brown"):
    c = WOOD[wood]
    post(p, rng, x, y - high, y + 6, high * 0.055, c, 0.55, 0.0, high * 0.03)
    tx = x + high * 0.03
    p.stroke(b.curve([(tx, y - high * 0.93), (tx + high * 0.12, y - high * 1.0), (tx + high * 0.25, y - high * 0.96)], 10), high * 0.032, col(c, 0.5), 0.55, rng)
    p.stroke(b.curve([(tx, y - high * 0.78), (tx + high * 0.10, y - high * 0.86), (tx + high * 0.14, y - high * 0.96)], 10), high * 0.022, col(c, 0.3), 0.3, rng)
    for i in range(4):
        p.limb([(x - high * 0.03, y - high * 0.60 + i * 5), (x + high * 0.05, y - high * 0.605 + i * 5)], 3.4, b.ramp(["6b5a4c", "b89f78", "e8d5a8"], np.float32(0.4 + 0.1 * i)), 0.5)
    return {"lamps": [lantern(p, rng, tx + high * 0.24, y - high * 0.955, high * 0.13)]}


DEEP = 80            # px that stilts go on under the foot line, so that water, turf or earth always hides where they end


def house(p, rng, x, y, wide, high, roof="straw", wood="brown", stilts=0.24, lit_window=True, side=0.30, chimney=True):
    """A house on stilts: front in the light, right side in the shade, a hipped roof of straw that hangs over, a gallery, ladder and lantern. x: the middle, y: the foot line."""
    c, r = WOOD[wood], THATCH[roof]
    out = {"glows": [], "lamps": [], "smoke": [], "posts": []}
    left, right = x - wide * 0.5, x + wide * 0.5
    corner = right - wide * side                                         # here the front ends and the shaded side begins
    deck = y - high * stilts
    eave = deck - high * 0.35
    ridge_y = max(y - high * 0.965, eave - 1.25 * (y - eave))             # a roof is never much higher than what carries it
    tall = eave - ridge_y
    back = high * 0.030                                                   # how much the side goes up as it goes away
    w = wide * 0.030
    for u in (0.12, 0.38, 0.63, 0.80, 0.93):                               # the far stilts: as long as the near ones, thinner, pale as things in haze
        px = left + wide * u
        post(p, rng, px, deck, y + DEEP - 14, w * 0.62, HAZY[wood], 0.34, 0.12)
        out["posts"].append(round(px))
    # walls
    front = [(left + wide * 0.05, eave), (corner, eave), (corner, deck), (left + wide * 0.05, deck)]
    dark = [(corner, eave), (right - wide * 0.03, eave - back), (right - wide * 0.03, deck - back), (corner, deck)]
    p.shape([(left + wide * 0.045, eave), (corner, eave), (corner, deck + 4), (left + wide * 0.045, deck + 4)], col(c, 0.3), 0.3)
    boards(p, rng, front, c, 0.60, max(7, int(wide / 34)), worn=0.3)
    boards(p, rng, dark, c, 0.14, max(4, int(wide * side / 30)), worn=0)
    for q, l in ((front, 0.60), (dark, 0.12)):                             # a beam along the foot and one under the roof
        for v in (0.03, 0.97):
            p.stroke([at(q, u, v) for u in np.linspace(0, 1, 8)], high * 0.024, col(c, 0.05 + l * 0.6), l, rng)
    for u in (0.0, 1.0):
        p.stroke([at(front, u, v) for v in np.linspace(0, 1, 6)], wide * 0.026, col(c, 0.55 if u == 0 else 0.35), 0.75 if u == 0 else 0.4, rng)
    # door and window
    door = [at(front, u, v) for u, v in ((0.56, 0.24), (0.80, 0.24), (0.80, 1.0), (0.56, 1.0))]
    p.shape([at(front, u, v) for u, v in ((0.535, 0.19), (0.825, 0.19), (0.825, 1.0), (0.535, 1.0))], col(c, 0.85), 0.72)
    boards(p, rng, door, WOOD["tar"], 0.42, 4)
    for v in (0.35, 0.80):
        p.stroke([at(door, u, v) for u in np.linspace(0.04, 0.8, 5)], 4.5, col(WOOD["tar"], 0.1), 0.2, rng)
    win = [(0.15, 0.34), (0.42, 0.34), (0.42, 0.70), (0.15, 0.70)]
    q = [at(front, u, v) for u, v in win]
    grow = wide * 0.014
    p.shape([(q[0][0] - grow, q[0][1] - grow), (q[1][0] + grow, q[1][1] - grow), (q[2][0] + grow * 1.7, q[2][1] + grow * 1.6), (q[3][0] - grow * 1.7, q[3][1] + grow * 1.6)], col(c, 0.88), 0.78)
    p.shape(q, "3a3f52" if not lit_window else "4e4a5c", 0.25)
    for _ in range(7):                                                     # what one sees in it: a little sky, a little room
        u, v = rng.uniform(0.18, 0.39), rng.uniform(0.38, 0.66)
        s = at(front, u, v)
        p.dab(s[0], s[1], -0.6, wide * 0.05, wide * 0.02, b.ramp(["47475a", "6d7180", "97a4ac"], np.float32(rng.random())), 0.4, rng)
    p.limb([(q[0] + q[1]) / 2, (q[3] + q[2]) / 2], grow * 0.7, col(c, 0.75), 0.7)
    p.limb([(q[0] + q[3]) / 2, (q[1] + q[2]) / 2], grow * 0.7, col(c, 0.75), 0.7)
    if lit_window:
        out["glows"].append([round(float(v)) for v in (q[0][0], q[0][1], q[1][0] - q[0][0], q[3][1] - q[0][1])])
    # the shade of the roof falls on the wall: deep, its edge torn
    n = 30
    for much, a in ((0.30, 90), (0.20, 150)):
        p.shape([at(front, u, -0.02) for u in np.linspace(-0.01, 1.01, n)] + [at(front, u, much + rng.uniform(-0.03, 0.03)) for u in np.linspace(1.01, -0.01, n)], col(c, 0.05), 0.05, a)
    # the gallery with its near posts
    p.shape([(left - wide * 0.04, deck), (right + wide * 0.01, deck - back * 0.6), (right + wide * 0.01, deck + high * 0.015), (left - wide * 0.04, deck + high * 0.02)], col(c, 0.9), 0.85)
    boards(p, rng, [(left - wide * 0.05, deck + 2), (right + wide * 0.02, deck + 2), (right + wide * 0.02, deck + high * 0.05), (left - wide * 0.05, deck + high * 0.05)], c, 0.44, 3, upright=False)
    p.shape([(left, deck + high * 0.05), (right, deck + high * 0.05), (right, deck + high * 0.075), (left, deck + high * 0.075)], col(c, 0.0), 0.0, 200)
    for u in (0.01, 0.36, 0.68, 0.98):
        px = left + wide * u
        post(p, rng, px, deck + high * 0.03, y + DEEP, w * 1.1, c, 0.50 if u < 0.7 else 0.28, 0.22, rng.normal(0, 3))
        out["posts"].append(round(px))
    for a, d in (((0.02, 0.1), (0.35, 0.8)), ((0.67, 0.12), (0.97, 0.75))):   # braces
        if high * stilts > 70:
            p.limb([(left + wide * (a[0] + (d[0] - a[0]) * k), deck + high * stilts * (a[1] + (d[1] - a[1]) * k)) for k in (0, 1)], w * 0.55, col(c, 0.18), 0.18)
            p.stroke([(left + wide * (a[0] + (d[0] - a[0]) * k), deck + high * stilts * (a[1] + (d[1] - a[1]) * k)) for k in np.linspace(0, 1, 5)], w * 0.55, col(c, 0.25), 0.25, rng)
    # the roof: chimney behind it, the shaded hip, the long bright side with its own hip to the left, the roll on the ridge
    over_ = wide * 0.090
    shift = wide * side * 0.42
    r0, r1 = np.array([left + wide * 0.155 + shift, ridge_y]), np.array([corner - wide * 0.085 + shift, ridge_y])
    low = eave + high * 0.050
    if chimney:
        cx = r0[0] + (r1[0] - r0[0]) * 0.24
        q = [(cx - w * 1.0, ridge_y - high * 0.080), (cx + w * 1.1, ridge_y - high * 0.080), (cx + w * 1.3, ridge_y + high * 0.10), (cx - w * 1.2, ridge_y + high * 0.10)]
        courses(p, rng, q, STONE["warm"], 0.55, 4, 2)
        p.limb([(cx - w * 1.35, ridge_y - high * 0.082), (cx + w * 1.45, ridge_y - high * 0.082)], high * 0.018, col(STONE["warm"], 0.8), 0.8)
        out["smoke"].append([round(cx), round(ridge_y - high * 0.092)])
    corner_low = (corner + over_ * 0.40, low)
    thatch(p, rng, [r1 + (-4, 2), r1 + (6, 3), (right + over_ * 0.85, low - back * 1.3), corner_low], r, 0.15, 4, high * 0.034, 0.0, 0.18, 0.02, 0.07)
    p.limb([(right + over_ * 0.8, low - back * 1.3 + 6), (corner_low[0], low + 6)], high * 0.02, col(c, 0.0), 0.0)
    thatch(p, rng, [r0, r1, corner_low, (left - over_, low)], r, 0.58, 4, high * 0.040, 0.03, 0.35, 0.16, 0.07)
    # the edge where the two sides meet: straws of the bright side end in a ragged, light line
    for k in np.sort(rng.random(max(0, int(tall / 3.2)))):
        z = r1 * (1 - k) + np.array(corner_low) * k + (0, 0.063 * tall * math.sin(math.pi * k))
        t = 0.68 - 0.16 * k + rng.normal(0, 0.05)
        p.limb([z + (-7, -8), z + (1, 0), z + (4 + rng.normal(0, 2), 9)], [3.5, 4.5, 1.5], col(r, 0.14 + 0.72 * t), t)
    ridge(p, rng, r0, r1, high * 0.034, r, 0.66, 4 if wide > 500 else 3)
    # small things that make it somebody's home
    out["lamps"].append(lantern(p, rng, at(front, 0.92, 0)[0], low + high * 0.035, high * 0.055))
    ladder(p, rng, left + wide * 0.50, deck + high * 0.03, y + DEEP * 0.8, wide * 0.075, c)
    for i in range(5):                                                      # fish or herbs on a string
        px = left + wide * (0.075 + 0.018 * i)
        p.leaf(px, low + high * 0.075, 1.5, high * 0.05, wide * 0.013, b.ramp(["6d7787", "a9b3b4", "e2e4d4"], np.float32(rng.random())), 0.5)
    return out


def ladder(p, rng, x, y0, y1, wide, c):
    for k in np.linspace(0.08, 0.95, max(3, int((y1 - y0) / 24))):
        yy = y0 + (y1 - y0) * k
        p.stroke([(x - wide * 0.55 + (1 - k) * 6, yy), (x + (1 - k) * 6, yy + 1), (x + wide * 0.55 + (1 - k) * 6, yy)], 5, col(c, 0.55), 0.6, rng)
    for s in (-1, 1):
        p.stroke([(x + s * wide * 0.5 + 6, y0 - 8), (x + s * wide * 0.5 + 3, (y0 + y1) / 2), (x + s * wide * 0.5, y1)], 6.5, col(c, 0.70 if s < 0 else 0.35), 0.75 if s < 0 else 0.3, rng)


def courses(p, rng, quad, colours, light, rows, cols, gap=0.12):
    """Stones in rows on a plane."""
    p.shape([at(quad, u, v) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))], col(colours, 0.02), 0.03)
    for i in range(rows):
        shift = 0.5 * (i % 2)
        for k in range(cols + 1):
            u0, u1 = (k - shift) / cols + gap / cols * 0.4, (k + 1 - shift) / cols - gap / cols * 0.4
            u0, u1 = max(u0, 0), min(u1, 1)
            if u1 - u0 < 0.2 / cols:
                continue
            v0, v1 = (i + gap * 0.4) / rows, (i + 1 - gap * 0.4) / rows
            t = light + rng.normal(0, 0.10)
            j = lambda: rng.normal(0, 0.03, 2) * (1 / cols, 1 / rows)
            pts = [at(quad, *(np.array(q) + j())) for q in ((u0, v0), ((u0 + u1) / 2, v0 - 0.02 / rows), (u1, v0), (u1, v1), (u0, v1))]
            p.shape(pts, col(colours, 0.1 + 0.7 * t), t)
            for _ in range(2):
                q = at(quad, rng.uniform(u0, u1), rng.uniform(v0, v1))
                d = t + rng.normal(0, 0.10)
                p.dab(q[0], q[1], rng.uniform(-0.3, 0.3), np.linalg.norm(pts[2] - pts[0]) * 0.5, np.linalg.norm(pts[3] - pts[2]) * 0.35, col(colours, 0.1 + 0.7 * d), d, rng)
            p.limb([pts[0], pts[1], pts[2]], max(1.0, np.linalg.norm(pts[3] - pts[2]) * 0.12), col(colours, 0.95), min(1.0, t + 0.28))


# --- stone, reckoned from its form -----------------------------------------------------------------------------------------------------------


KINDS = {"house": "a house on stilts", "boat": "a flat ferry boat; mast=yes carries a lantern", "lamp": "a post with a lantern", "fence": "an old fence", "nets": "nets that dry", "barrel": "a barrel",
         "crate": "a wooden box", "sign": "a way post", "rock": "a boulder", "tower": "a sunken tower", "arch": "a broken gate"}

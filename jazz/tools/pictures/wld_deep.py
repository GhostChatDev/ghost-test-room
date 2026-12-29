"""The layers in between, which make the depth that one feels when one walks: isles in the water, mown fields, the roofs of the next row of houses, a grove right behind the play.
wld_land knows them by name (NAMES); each is a strip whose left end goes on at its right one.
"""
import math

import numpy as np
from PIL import Image

import wld_brush as b
import wld_built as w
import wld_field
import wld_grow as g
import wld_herb
import wld_home
import wld_homes
import wld_roof
import wld_stroke
import wld_trees
import wld_yard

W = 2048
FAR_KINDS = ("poplar", "pine", "oak", "alder", "pollard", "thorn", "willow", "birch")


def shrunk(pic, k):
    """A picture made k times as large: colours weighed by their cover, so that no dark rim comes in."""
    H, W_ = pic.shape[:2]
    size = (max(1, round(W_ * k)), max(1, round(H * k)))
    less = lambda a: np.asarray(Image.fromarray(a.astype(np.float32), "F").resize(size, Image.BOX if k < 1 else Image.BICUBIC))
    a = less(pic[..., 4])
    return np.dstack([less(pic[..., i] * pic[..., 4]) / np.maximum(a, 1e-3) for i in range(4)] + [a]).clip(0, 1)


def put(strip, pic, x, y):
    """Lays a picture on a strip that goes round: its middle at x, its lower edge at y."""
    h, w_ = pic.shape[:2]
    y0 = int(y - h)
    v0, v1 = max(0, -y0), min(h, strip.shape[0] - y0)
    cols = (np.arange(w_) + int(x - w_ / 2)) % strip.shape[1]
    if v1 > v0:
        strip[y0 + v0:y0 + v1, cols] = b.over(strip[y0 + v0:y0 + v1, cols], pic[v0:v1])
    return strip


def little(rng, kind, high, leaf="green", zoom=2.0, wide=None):
    """A tree for the distance: painted large, then made small, so that its leaves are as small as it is far."""
    H = high * zoom
    of = {"poplar": 0.26, "pine": 0.82, "oak": 1.10, "alder": 0.64, "pollard": 0.98, "thorn": 1.15, "willow": 1.0, "birch": 0.6, "apple": 1.2}[kind]
    w_ = (wide * zoom if wide else H * of * rng.uniform(0.88, 1.12))
    p = b.Pad(int(max(w_, H * 0.4) * 2.0), int(H * 1.18), k=1)
    x, y = p.get().shape[1] / 2, int(H * 1.18) - 8
    lean = float(rng.choice((-1, 1)) * rng.uniform(0.02, 0.12))
    if kind == "willow":
        g.willow(p, rng, x, y, H, w_, "willow" if leaf == "green" else leaf, lean=lean, size=0.9)
    elif kind == "birch":
        g.birch(p, rng, x, y, H, "willow" if leaf == "green" else leaf, lean)
    elif kind == "thorn":
        wld_trees.thorn(p, rng, x - np.sign(lean) * w_ * 0.3, y, H, w_, leaf, 0.35 * np.sign(lean))
    else:
        getattr(wld_trees, kind)(p, rng, x, y, H, w_, {"pollard": "willow"}.get(kind, leaf) if leaf == "green" else leaf, lean)
    return shrunk(p.get(), 1.0 / zoom)


def soft(pic, much, pale=0.0, colour="a9b4b8"):
    pic = pic.copy()
    pic[..., 3] = 0.5 + (pic[..., 3] - 0.5) * (1 - much)
    pic[..., :3] = b.mix(pic[..., :3], b.hexa(colour), pale)
    return pic


def mirrored(pic, foot, long_, strong=0.55):
    """What stands in water stands in it twice: under the foot line the picture again, upside down, squeezed, drawn out sideways, and gone after long_ px."""
    H = pic.shape[0]
    out = pic.copy()
    down = min(long_, H - foot)
    rows = np.clip(foot - 1 - (np.arange(down) * 1.9).astype(int), 0, H - 1)
    back = pic[rows].copy()
    for i in range(down):                                                              # each line of it a little aside, as small waves do
        back[i] = np.roll(back[i], int(round(2.6 * math.sin(i * 0.9) + 1.7 * math.sin(i * 0.37 + 1))), 0)
    a = b.blur(back[..., 4], 1.2, True)
    fade = (1 - np.linspace(0, 1, down) ** 1.5)[:, None] * strong
    out[foot:foot + down, :, :4] = b.blur(back[..., :4], 1.0, True) * (0.86, 0.92, 0.98, 0.72)
    out[foot:foot + down, :, 4] = a * fade
    return out


def _fringe(p, rng, x0, x1, foot, tall, count, colours=g.REED):
    for _ in range(count):
        px = rng.uniform(x0, x1)
        u = (px - x0) / max(1, x1 - x0) * 2 - 1
        h = tall * (1 - 0.6 * u * u) * rng.uniform(0.35, 1.1)
        l = float(rng.beta(2, 2.2))
        p.blade(px, foot + rng.uniform(-3, 4), h, rng.normal(0.08, 0.22) * h, 3.0, b.ramp(colours, np.float32(l)), l * 0.75, l)


def isles(rng, words, high=340):
    """Small islands in the water, each with a face: pines on one, a hut on stilts on the next, an old willow, only reeds and a post. They stand in their own mirror."""
    leaf, foot = words.get("leaf", "green"), high - 84
    things = words.get("things", "hut boat").split()
    pic = np.zeros((high, W, 5), np.float32)
    count = int(float(words.get("count", 5)))
    at = (np.arange(count) + rng.uniform(0.15, 0.75, count)) / count * W
    faces = [("pine", "pine"), ("pollard",), ("alder", "birch"), ("thorn",), ("poplar", "poplar", "alder"), ("willow",)]
    order = rng.permutation(len(faces))
    glows = []
    for i, cx in enumerate(at):
        half = rng.uniform(75, 165)
        bare = i % count == count - 1                                                   # one only reeds: the eye rests
        for kind in () if bare else faces[order[i % len(faces)]]:
            t = little(rng, kind, rng.uniform(120, 225) * (0.62 if kind in ("pollard", "thorn") else 1.12 if kind == "poplar" else 1.0), leaf)
            put(pic, soft(t, 0.10, 0.06), cx + rng.normal(0, half * 0.42), foot - 6)
        p = b.Pad(W, high, loop=True)
        line = [(cx + u * half, foot - 15 * math.sqrt(max(0, 1 - u * u)) * rng.uniform(0.8, 1.1)) for u in np.linspace(-1, 1, 15)]
        p.shape(line + [(cx + half, foot + 3), (cx - half, foot + 3)], b.ramp(g.GRASS["green"], np.float32(0.28)), 0.42)
        for _ in range(46):
            u = rng.uniform(-0.95, 0.95)
            t = float(np.clip(0.55 - 0.2 * u + rng.normal(0, 0.12), 0.05, 1))
            p.leaf(cx + u * half, foot - rng.uniform(0, 14) * math.sqrt(max(0, 1 - u * u)), 0.1, 20, 5, b.ramp(g.GRASS["green"], np.float32(t)), t)
        _fringe(p, rng, cx - half * 1.12, cx + half * 1.12, foot, 30 if not bare else 66, int(half * 1.1))
        if i < len(things) and things[i] == "hut":
            q = b.Pad(520, 480, k=1)
            got = wld_homes.cottage(q, rng, 270, 380, 380, 330, ("old", "rust")[i % 2], "ochre", "gray")
            for u in (-0.4, -0.15, 0.12, 0.38):
                w.post(q, rng, 270 + u * 380, 372, 460, 13, w.WOOD["gray"], 0.45, 0.4)
            q = shrunk(q.get(), 0.40)
            put(pic, soft(q, 0.08, 0.05), cx + half * 0.3, foot + 6)
            for gl in got["glows"]:
                glows.append([round((cx + half * 0.3 - q.shape[1] / 2 + gl[0] * 0.40) % W), round(foot + 6 - q.shape[0] + gl[1] * 0.40), max(3, round(gl[2] * 0.40)), max(3, round(gl[3] * 0.40))])
        if i < len(things) and things[i] == "boat":
            wld_yard.boat(p, rng, (cx + half * 1.7) % W, foot + 4, 118, "brown", "a8503c")
        for u in (-1.35, 1.3):                                                           # mooring posts that stand alone
            if rng.random() < 0.6:
                w.post(p, rng, (cx + u * half) % W, foot - rng.uniform(26, 52), foot + 4, 6, w.WOOD["gray"], 0.45, 0.4, rng.normal(0, 5))
        pic = b.over(pic, p.get())
    pic[..., 4] *= b.smooth(foot + 6 - b.grid((high, W))[1], 0, 5)
    pic = wld_stroke.finish(pic, rng, (6, 4, 2), 0.022, 0.0, loop=True)
    return mirrored(pic, foot, 80), glows[:14]


FIELDS = 470                             # px of the mown land that one sees from the ground; what lies under it is seen from a high place only


def fields(rng, words, high=FIELDS + 190):
    """Mown land in soft waves: stubble in stripes, rows of sheaves, a hedge, a lane that goes over the hill, a tree or a mill far out."""
    x, y = b.grid((high, W))
    tone = words.get("tone", "dry")
    ramp_ = {"dry": ["6f5f50", "9c8150", "c6a358", "e3c67c", "f8e6ad"], "green": ["4d6a58", "6f8a55", "9aa85e", "c5c574", "e6e0a4"]}[tone]
    out = np.zeros((high, W, 5), np.float32)
    lines = [FIELDS * 0.36 + 24 * np.sin(x[0] / W * 2 * math.pi + 1.0) + 13 * np.sin(x[0] / W * 6 * math.pi), FIELDS * 0.52 + 22 * np.sin(x[0] / W * 4 * math.pi + 2.2) + 10 * np.sin(x[0] / W * 10 * math.pi + 1),
             FIELDS * 0.97 + 20 * np.sin(x[0] / W * 2 * math.pi + 3.1) + 9 * np.sin(x[0] / W * 8 * math.pi + 2)]
    trees = words.get("trees", 6)
    for k, line in enumerate(lines):
        if k == 0:                                                                        # what stands on the far hill
            for i, u in enumerate((np.arange(int(float(trees))) + rng.uniform(0.1, 0.8, int(float(trees)))) / max(1, float(trees))):
                kind = ("poplar", "oak", "poplar", "pollard", "alder", "thorn")[i % 6]
                for j in range(3 if kind == "poplar" else 1):
                    px = (u * W + j * 34) % W
                    put(out, soft(little(rng, kind, rng.uniform(80, 150) * (1.15 if kind == "poplar" else 0.85)), 0.14, 0.12), px, line[int(px)] + 7)
        down = y - line[None]
        along = x + down * (1.2, -1.7, 2.1)[k] + 40 * np.sin(x / W * 4 * math.pi + k)
        stripe = 0.5 + 0.5 * np.sin(along / W * 2 * math.pi * (46, 30, 20)[k])
        n = b.noise((high, W), 90, rng, 4, (3, 1), loop=True) - 0.5
        slope = np.gradient(line)[None]
        l = np.clip(0.56 + 0.18 * (stripe - 0.5) + n * 0.26 - slope * 0.5 - 0.0011 * np.minimum(down, 260) + 0.16 * np.exp(-np.maximum(down, 0) / 16), 0, 1)
        land = b.flat((high, W), b.ramp(ramp_, 0.10 + 0.78 * l), l, b.smooth(down + (b.noise((high, W), 7, rng, 2, loop=True) - 0.5) * 4, -1, 1))
        out = b.over(out, soft(land, (0.12, 0.0, 0.0)[k], (0.10, 0.0, 0.0)[k]))
        p = b.Pad(W, high, loop=True)
        for _ in range(4 if k else 2):                                                      # a hedge along the hill, with gaps
            a, long_ = rng.uniform(0, W), rng.uniform(140, 330)
            for px in np.arange(a, a + long_, 17):
                if rng.random() < 0.8:
                    d = 34 + 42 * k + 12 * math.sin(px * 0.01)
                    g.clump(p, rng, px % W, line[int(px) % W] + d, rng.uniform(13, 24) * (1 + 0.4 * k), 0.75, g.LEAF["green"], -0.04, 4.0, 0.7, 0.6)
        out = b.over(out, p.get())
        for row in range(2 if k < 2 else 1):                                                                # sheaves in rows that follow the hill, each row between the gaps of the one before
            step = (104 + 96 * k) * (1 + 0.25 * row)
            small = [shrunk(_sheaf(rng), (0.17 + 0.13 * k) * (1 + 0.25 * row)) for _ in range(4)]
            for i, px in enumerate(np.arange(step * 0.5 * row, W, step)):
                if rng.random() < 0.80:
                    q = (px + rng.normal(0, 12)) % W
                    put(out, small[i % 4], q, line[int(q)] + 24 + 34 * k + row * (44 + 58 * k))
    return wld_stroke.finish(out, rng, (8, 5, 3), 0.022, 0.0, loop=True)


def _sheaf(rng):
    p = b.Pad(330, 260, k=1)
    x, y, high = 165, 250, 220                                                              # so far away one sees four things: feet spread, a waist, ears that hang over, and which side the light is on
    at = lambda u, v: (x + u * high * (0.36 - 0.46 * v if v < 0.45 else 0.153 + 0.40 * (v - 0.45)), y - high * v - high * 0.05 * (1 - u * u) * (v > 0.8))
    tone = lambda u: float(np.clip(0.62 - 0.55 * u, 0.08, 0.98))
    for v0, v1 in ((0.0, 0.45), (0.45, 1.0)):
        for u in np.linspace(-0.95, 0.95, 13):
            t = float(np.clip(tone(u) + rng.normal(0, 0.05) - (0.16 if v0 == 0 else 0), 0.03, 1))
            a, d = at(u, v0), at(u * rng.uniform(0.92, 1.1), v1 * rng.uniform(0.93, 1.0))
            p.limb([a, ((a[0] + d[0]) / 2, (a[1] + d[1]) / 2), d], [26, 22, 24] if v0 == 0 else [20, 22, 27], b.ramp(["58402e", "96703c", "d3a753", "f7dd96"], np.float32(t)), t)
    for u in np.linspace(-1, 1, 9):                                                         # the ears
        q = at(u, 0.97)
        p.dab(q[0] + u * 9, q[1] + abs(u) * 14, 0.9 * u + 1.57, 34, 17, b.ramp(["6a4c30", "b98d48", "ffe9ae"], np.float32(tone(u))), tone(u), rng)
    p.limb([at(-1.1, 0.45), at(0, 0.44), at(1.1, 0.45)], 17, "6b4a32", 0.22)
    p.limb([at(-1.05, 0.462), at(-0.1, 0.452)], 6, "d9ab66", 0.8)
    return p.get()


ROW = (("cottage", "old", "ochre"), ("cottage", "rust", "cream"), ("maphouse", "sea", "rose"), ("cottage", "straw", "blue"), ("inn", "rust", "cream"), ("cottage", "plum", "rose"), ("cottage", "moss", "cream"), ("beacon", "sea", "cream"))


def sags(x):
    """How far an old quay has sunk at x, px: no ruler was ever laid on it."""
    return 5.0 * np.sin(2 * math.pi * 3 * x / W) + 3.5 * np.sin(2 * math.pi * 8 * x / W + 1.0)


def _quay(p, rng, foot):
    """The long deck that joins the houses: single planks seen from the front, each a little higher or lower than the next, on a beam in its own shade."""
    at = np.linspace(0, W, 60)
    p.limb([(x, foot - 41 + sags(x)) for x in at], 7, w.col(w.WOOD["brown"], 0.22), 0.22)
    x = 0.0
    while x < W - 4:
        to = min(x + rng.uniform(17, 34), W)
        y, t = foot - 51 + sags((x + to) / 2) + rng.normal(0, 1.1), float(np.clip(rng.normal(0.62, 0.13), 0.3, 0.95))
        p.shape([(x + 1, y), (to - 1, y + rng.normal(0, 0.7)), (to - 1, y + 8), (x + 1, y + 8)], w.col(w.WOOD["gray"], t), t)
        x = to


def roofs(rng, words, high=560):
    """The next row of houses over the water: on stilts, close together, steps between them, a few lit windows, nets, boats below. They stand in their own mirror."""
    foot = high - 90
    pic = np.zeros((high, W, 5), np.float32)
    glows, count = [], int(float(words.get("count", 7)))
    at = (np.arange(count) + rng.uniform(0.25, 0.60, count)) / count * W
    order = rng.permutation(len(ROW))
    p = b.Pad(W, high, loop=True)
    for u in np.linspace(0, W, 26, endpoint=False):                                              # a long deck that joins them
        if rng.random() < 0.9:
            w.post(p, rng, u + rng.normal(0, 8), foot - 44, foot + 4, 9, w.WOOD["gray"], 0.42, 0.45)
    _quay(p, rng, foot)
    pic = b.over(pic, p.get())
    for i, cx in enumerate(at):
        kind, roof, wall = ROW[order[i % len(ROW)]]
        how, wide_, high_ = wld_homes.KINDS[kind]
        k = rng.uniform(0.40, 0.47) * {"cottage": 1.12, "inn": 0.95, "maphouse": 0.86, "beacon": 0.92}.get(kind, 1.0)
        q = b.Pad(int(wide_ * 1.36), int(high_ * 1.12), k=1)
        got = how(q, rng, wide_ * 0.70, high_ * 1.12 - 6, wide_, high_, roof, wall, "gray" if i % 2 else "brown")
        small = shrunk(q.get(), k)
        base = foot - 48 - rng.uniform(0, 10) + sags(cx)
        put(pic, soft(small, 0.08, 0.05), cx, base)
        x0, y0 = cx - small.shape[1] / 2, base - small.shape[0]
        for gl in sorted(got["glows"], key=lambda v: -v[2] * v[3])[:3]:
            glows.append([round((x0 + gl[0] * k) % W), round(y0 + gl[1] * k), round(gl[2] * k), round(gl[3] * k)])
    p = b.Pad(W, high, loop=True)
    for u in (np.arange(3) + rng.uniform(0.1, 0.8, 3)) / 3:
        wld_yard.boat(p, rng, u * W, foot + 5, rng.uniform(150, 200), "brown", str(rng.choice(["a8503c", "3f7f86", "c99a45"])))
    for u in (np.arange(4) + rng.uniform(0.0, 0.7, 4)) / 4:                                         # masts with a pennon
        px, h = u * W, rng.uniform(190, 270)
        w.post(p, rng, px, foot - h, foot + 4, 7, w.WOOD["brown"], 0.5, 0.2, rng.normal(0, 6))
        for d in (-40, 44):
            p.limb([(px, foot - h * 0.92), (px + d, foot - 46)], 1.5, "57505a", 0.3)
        p.shape([(px + 2, foot - h), (px + 36, foot - h + 7), (px + 2, foot - h + 13)], str(rng.choice(["c4523f", "e0a845", "3f8390"])), 0.65)
    pic = b.over(pic, p.get())
    drawn = pic.copy()
    pic = wld_stroke.finish(pic, rng, (5, 3), 0.026, math.pi / 2, loop=True, r=1.5, turn_by=0.06)
    pic[..., :4] = pic[..., :4] * 0.45 + drawn[..., :4] * 0.55
    return mirrored(pic, foot + 4, 84), glows[:14]


def grove(rng, words, high=640):
    """Trees right behind the play, in few groups with wide gaps: three poplars, an oak, cut willows along a ditch, a leaning fence. One walks by them fast."""
    leaf, foot = words.get("leaf", "green"), high - 22
    kinds = words.get("trees", "poplar oak pollard alder").split()
    pic = np.zeros((high, W, 5), np.float32)
    n = len(kinds)
    at = (np.arange(n) + rng.uniform(0.25, 0.6, n)) / n * W
    for i, (kind, cx) in enumerate(zip(kinds, at)):
        many = {"poplar": 3, "pollard": 3, "birch": 3, "alder": 1}.get(kind, 1)
        for j in range(many):
            tall = {"poplar": 560, "oak": 520, "pollard": 300, "alder": 500, "pine": 590, "birch": 500, "willow": 520, "thorn": 300, "apple": 330}[kind] * rng.uniform(0.86, 1.05)
            t = little(rng, kind, min(tall, high * 0.94), leaf, 1.25)
            put(pic, t, cx + (j - (many - 1) / 2) * tall * (0.30 if kind == "poplar" else 0.62) + rng.normal(0, 12), foot + 6)
    p = b.Pad(W, high, loop=True)
    for u in (np.arange(7) + rng.uniform(0, 0.8, 7)) / 7:
        wld_herb.bush(p, rng, u * W, foot + 14, rng.uniform(60, 130), rng.uniform(40, 84), leaf, "f0e2c4" if rng.random() < 0.4 else None, 5.0)
    wld_yard.fence(p, rng, (at[0] + W * 0.13) % W, foot + 8, 250, 84, "gray", 4)
    for _ in range(900):                                                                    # high grass at their feet
        px = rng.uniform(0, W)
        h = rng.uniform(16, 58) * (0.6 + 0.4 * math.sin(px * 0.01))
        l = float(rng.beta(2, 2.4))
        p.blade(px, foot + rng.uniform(0, 14), h, rng.normal(0.1, 0.3) * h, 3.6, b.ramp(g.GRASS[words.get("grass", "green")], np.float32(l)), l * 0.8, l)
    pic = wld_stroke.finish(b.over(pic, p.get()), rng, (6, 4, 2), 0.026, 0.0, loop=True)
    pic[..., 4] *= 1 - b.smooth(b.grid((high, W))[1], high - 34, high - 4)
    return pic


NAMES = {"isles": (isles, "islands in the water, each with trees of its own: leaf=, count=, things= hut boat"), "fields": (fields, "mown land in soft waves with rows of sheaves: tone= dry green, trees= how many"),
         "roofs": (roofs, "the next row of houses, on stilts over the water: count="), "grove": (grove, "trees right behind the play, in few groups: trees= poplar oak pollard alder pine birch willow thorn apple, leaf=, grass=")}

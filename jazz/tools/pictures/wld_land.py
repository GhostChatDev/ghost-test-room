"""What lies behind the play of a painted world, as long strips whose left end goes on at their right one: far ridges, the other shore, the reeds this side of the water.

Between the shore and the reeds nothing is painted: there the game puts water that mirrors sky and shore. Haze is not painted in either, the game lays it on by the hour.
    strip(name, rng, words) -> picture [high, W, 5];  NAMES: which there are, with what each is and where it stands
"""
import math

import numpy as np

import wld_brush as b
import wld_built as w
import wld_grow as g
import wld_stone
import wld_herb
import wld_stroke
import wld_deep
import wld_trees

W = 2048
HILL = {"green": ["50655f", "6b7d66", "8f9670", "b5b182", "d6cc9e"], "blue": ["55657a", "6f8090", "8f9fa4", "b3bcb4", "d5d6c4"], "rust": ["5f5560", "83686a", "ab8472", "cfa683", "ecca9f"], "gray": ["585c70", "757888", "96979c", "b8b5ac", "d9d2c0"]}
REEDS = {"green": g.REED, "blue": ["3f5c5c", "567672", "7f9780", "aab690", "d4d4ac"], "gold": ["6a6048", "927d4c", "bd9e58", "dfc077", "f3dfa4"]}


def crest(rng, mid, tall, cell, high, knots=(), keep=0.5):
    """The line of a ridge, y in px from above: soft noise and big shapes set by hand, (place 0..1, how much higher in px)."""
    line = mid - (b.line_noise(W, cell, rng, 7, keep, loop=True) - 0.5) * 2 * tall
    for at_, up, half in knots:
        d = np.abs((np.arange(W) / W - at_ + 0.5) % 1.0 - 0.5) / half
        line = line - up * np.exp(-d ** 2.4)
    return np.clip(line, 4, high - 2)


def ridge(rng, line, high, colours, cell=150, steep=1.8, cliff=0.0, soft=0.0, folds=1.0):
    """Hills under a line: folds run down from the crest, those that look to the left lie in the sun. cliff: px under the crest that are bare rock."""
    x, y = b.grid((high, W))
    n = lambda c, o=4, s=(1, 1), k=0.5: b.noise((high, W), c, rng, o, s, k, True)
    down = y - line[None]
    fold = b.warped(n(cell, 6, (1, steep), 0.56), (n(cell * 2, 3) - 0.5) * cell * 1.4 + down * 0.30 * np.sin(x / W * 2 * math.pi * round(W * 0.8 / cell / 6.28)), 0, True)
    gy, gx = np.gradient(b.blur(fold, 2, True))
    slope = np.gradient(b.blur(np.tile(line.astype(np.float32), (3, 1)), 9, True)[1])
    l = (gx * 0.86 + gy * 0.36) * cell * 1.1 * folds - slope[None] * 1.1 * np.exp(-np.maximum(down, 0) / (cell * 1.2))
    if cliff:
        flute = b.warped(n(60, 5, (1, 5), 0.6), (n(90, 3) - 0.5) * 30, 0, True)
        up = b.smooth(cliff * (0.8 + 0.5 * n(170, 3)) - down, -10, 26)
        rock = np.gradient(b.blur(flute, 2, True), axis=1) * 34 + (n(26, 3, (14, 1), 0.6) - 0.5) * 0.7 - slope[None] * 0.35
        l = l * (1 - up) + rock * up
    t = np.clip(0.46 + 0.42 * np.tanh(l) + (n(90, 3) - 0.5) * 0.12, 0, 1)
    t = 0.5 + (t - 0.5) * (1 - soft)
    torn = (n(9, 2) - 0.5) * 5
    return b.flat((high, W), b.ramp(colours, 0.15 + 0.7 * t), t, b.smooth(down + torn, -0.8, 0.8))


def far_trees(p, rng, line, count, size, leaf, deep=30, clump=130, poplars=0.16):
    """Little trees along a ridge, in groups that keep to one kind: narrow flames, dark points, broad crowns with a flat foot. Never one beside the other like a fence."""
    where = b.line_noise(W, clump, rng, 3, loop=True) ** 3
    kinds = b.line_noise(W, clump * 1.7, rng, 3, loop=True)
    for x in np.sort(rng.choice(W, count, p=where / where.sum())):
        r = size * rng.uniform(0.45, 1.25)
        y = line[x] + rng.uniform(-0.1, 1) * deep * where[x] / where.max()
        form = "flame" if rng.random() < poplars or kinds[x] > 0.68 else "point" if kinds[x] < 0.40 else "broad"
        n = int(11 + r * 1.2)
        v = rng.random(n)                                                         # 0 at the foot, 1 at the tip
        half = {"flame": 0.34 * np.sin(np.pi * np.clip(0.12 + 0.88 * v, 0, 1)) ** 0.7, "point": 0.62 * (1.06 - v) * (0.75 + 0.25 * np.sin(v * 19)), "broad": 1.15 * np.sqrt(np.clip(1 - v ** 2.2, 0, 1)) * (0.72 + 0.28 * np.sin(v * 11 + x))}[form]
        tall = r * {"flame": 2.9, "point": 2.3, "broad": 1.25}[form]
        u = rng.uniform(-1, 1, n) * half
        l = 0.34 - 0.34 * u + 0.30 * v + rng.normal(0, 0.08, n)
        a = {"flame": 1.4, "point": 0.25, "broad": 0.0}[form]
        for i in np.argsort(l + rng.normal(0, 0.2, n)):
            p.leaf(x + u[i] * r, y - v[i] * tall, a * np.sign(u[i]) + rng.normal(0, 0.35), r * 0.72, r * 0.36, b.ramp(g.LEAF[leaf], np.float32(np.clip(0.1 + 0.8 * l[i], 0, 1))), float(np.clip(l[i], 0, 1)))


def _placed(rng, count, apart=0.6):
    """Places 0..1 with unlike gaps."""
    q = np.cumsum(rng.uniform(1 - apart, 1 + apart, count))
    return (q / (q[-1] + rng.uniform(0.6, 1.0)) + rng.random()) % 1.0


# --- the strips --------------------------------------------------------------------------------------------------------------------------
def hills(rng, words, high=360):
    """Two or three ranges, the last one pale and bare, the near ones under a coat of trees."""
    tone, leaf = HILL[words.get("tone", "blue")], words.get("leaf", "blue")
    out = ridge(rng, crest(rng, high * 0.42, 40, 420, high, ((0.22, 98, 0.10), (0.52, 26, 0.07), (0.78, 54, 0.17))), high, HILL["gray"], 260, 1.8, float(words.get("cliff", 0)), 0.45, 0.75)
    out[..., :3] = b.mix(out[..., :3], b.hexa("c9ccd2"), 0.42)
    for mid, tall, count, size, soft, pale in ((0.60, 40, 520, 8, 0.45, 0.34), (0.74, 30, 760, 12, 0.32, 0.20), (0.87, 18, 900, 17, 0.20, 0.08)):
        line = crest(rng, high * mid, tall, 400, high, ((rng.random(), tall * 1.1, 0.13), (rng.random(), tall * 0.8, 0.09)))
        hill = ridge(rng, line, high, tone, 240, 1.0, 0, soft, 0.45)
        p = b.Pad(W, high, loop=True)
        far_trees(p, rng, line, count, size, leaf, (1 - mid) * high * 0.9 + 12, 150 + size * 6)
        out = b.over(out, _soft(b.over(hill, p.get()), soft, "b8c2ca", pale))
    return wld_stroke.finish(out, rng, (10, 6, 3), 0.022, 0.0, soft=True, loop=True)


def _soft(pic, much, colour="b0b8bc", pale=0.0):
    """Farther away: light and shade come nearer to each other, colours pale."""
    pic = pic.copy()
    pic[..., 3] = 0.5 + (pic[..., 3] - 0.5) * (1 - much)
    pic[..., :3] = b.mix(pic[..., :3], b.hexa(colour), pale)
    return pic


def shore(rng, words, high=430):
    """The other side of the water: a low bank, trees in groups at many heights, now and then a roof or a landmark. Its foot is the water line, at the lower edge."""
    leaf, things = words.get("leaf", "green"), words.get("things", "").split()
    p = b.Pad(W, high, loop=True)
    foot = high - 16
    line = foot - 12 - 16 * b.line_noise(W, 300, rng, 3, loop=True)
    x, y = b.grid((high, W))
    bank = ridge(rng, line, high, HILL[words.get("tone", "green")], 90, 0.6)
    # a dark far wood first, then single trees before it, large ones in few places
    q = b.Pad(W, high, loop=True)
    wood = b.line_noise(W, 420, rng, 3, loop=True)
    for i in range(0, W, 26):
        tall = 34 + 120 * max(0.0, wood[i] - 0.38) * 1.6
        for k in range(3):
            r = tall * rng.uniform(0.30, 0.5)
            wld_trees.plate(q, rng, (i + rng.normal(0, 14)) % W, foot - 6 - tall * (0.24 + 0.30 * k) * rng.uniform(0.8, 1.1), r * 2.3 + 16, r * 0.9 + 9, g.LEAF[leaf], -0.16 + 0.09 * k, 5.0, 0, 0.8)
    out = b.over(_soft(q.get(), 0.30, "a9b4b8", 0.20), bank)
    trees = int(float(words.get("trees", 9)))
    at_ = _placed(rng, trees)
    crowd = np.zeros((high, W, 5), np.float32)
    kinds = [wld_deep.FAR_KINDS[i] for i in rng.permutation(len(wld_deep.FAR_KINDS))]
    for i, u in enumerate(at_):
        kind = "dead" if i % 9 == 8 else kinds[i % len(kinds)]
        px, tall = u * W, (120 + 190 * rng.random() ** 1.6) * float(words.get("tall", 1.0)) * {"poplar": 1.15, "pollard": 0.62, "thorn": 0.62}.get(kind, 1.0)
        if kind == "dead":
            g.dead_tree(p, rng, px, foot - 4, tall * 0.8)
            continue
        for k in range(3 if kind == "poplar" else 2 if kind in ("birch", "pollard") else 1):
            t = wld_deep.little(rng, kind, min(tall * rng.uniform(0.82, 1.05), high * 0.92), leaf if kind != "willow" else words.get("willow", "willow"))
            wld_deep.put(crowd, t, px + k * tall * (0.24 if kind == "poplar" else 0.55), foot - 1)
    spots = _placed(rng, max(1, len(things)), 0.3)
    glows = []
    for k, what in enumerate(things):
        px = float(spots[k] * W)
        if what == "house":
            px = min(max(px, 130), W - 130)
            got = w.house(p, rng, px, foot + 8, 190 * rng.uniform(0.85, 1.15), 185 * rng.uniform(0.9, 1.1), str(rng.choice(["old", "straw", "reed"])), "gray")
            glows += got["glows"]
    pic = b.over(crowd, p.get())
    out = b.over(out, _soft(pic, 0.12, "a9b4b8", 0.10))
    for k, what in enumerate(things):
        if what == "tower":
            t, _ = wld_stone.tower(rng, 120, 392, "blue", 0.5, 0.05, 3, 0.4)
            t = _soft(t, 0.15, "a9b4b8", 0.12)
            px = int(min(max(spots[k] * W, 140), W - 140))
            out = wld_stone.lay(out, t, px, high - 10)
    p = b.Pad(W, high, loop=True)
    many = b.line_noise(W, 110, rng, 3, loop=True) ** 2
    for px in rng.choice(W, 1500, p=many / many.sum()):                     # the edge of the water: reeds, small
        h = 17 * rng.uniform(0.5, 1.7) * (0.5 + many[px] / many.max())
        l = float(rng.beta(1.8, 2.4))
        p.blade(px, foot + rng.uniform(-6, 6), h, rng.normal(0.10, 0.22) * h, 2.8, b.ramp(g.REED, np.float32(l)), l)
    out = b.over(out, p.get())
    out[..., 4] *= b.smooth(foot + 12 + 5 * (b.line_noise(W, 40, rng, 3, loop=True)[None] - 0.5) - y, 0, 7)
    out = wld_stroke.finish(out, rng, (8, 5, 3), 0.020, 0.0, soft=True, loop=True)
    return out, glows


def reedbeds(rng, words, high=470):
    """This side of the water: islands of reed with gaps between them, bushes, a leaning pole, a sunken post. Nearer and darker than the shore."""
    p = b.Pad(W, high, loop=True)
    foot = high - 14
    leaf = words.get("leaf", "green")
    colours = REEDS[words.get("reed", "green")]
    gaps = b.line_noise(W, 300, rng, 2, loop=True)
    beds = int(float(words.get("beds", 15)))
    for u in _placed(rng, 5, 0.5):
        wld_herb.bush(p, rng, u * W, foot + 8, rng.uniform(90, 150), rng.uniform(80, 150), leaf, None, 5.0)
    for i, u in enumerate(_placed(rng, beds, 0.8)):
        px = u * W
        k = gaps[int(px)]
        if k < 0.47:
            wld_herb.reeds(p, rng, px, foot + 6, 60, 80 * rng.uniform(0.6, 1.2), 14, False, 0.6, colours, 2.6)
            continue
        tall = (150 + 420 * (k - 0.40)) * rng.uniform(0.8, 1.15)
        wld_herb.reeds(p, rng, px, foot + 6, rng.uniform(80, 150), tall, 52, "cat" if i % 3 else "plume", 0.5, colours, 3.0, 0.20)
    for u in _placed(rng, 3, 0.4):
        w.post(p, rng, u * W, foot - rng.uniform(90, 190), foot + 4, 13, w.WOOD["gray"], 0.45, 0.3, rng.normal(0, 14))
    for px in rng.uniform(0, W, 620):                                        # a low fringe all along, thin where the gaps are
        k = gaps[int(px)]
        h = (8 + 70 * max(0.0, k - 0.2)) * rng.uniform(0.5, 1.2)
        l = float(rng.beta(1.8, 2.6))
        p.blade(px, foot + 8, h, rng.normal(0.08, 0.25) * h, 4.0, b.ramp(colours, np.float32(l)), l * 0.7, l)
    pic = wld_stroke.finish(p.get(), rng, (6, 4, 2), 0.026, 0.0, loop=True)
    pic[..., 4] *= 1 - b.smooth(b.grid((high, W))[1], high - 44, high - 6)          # its foot sinks into the mist of the water: where nothing stands before it, no edge is seen
    return pic


def woods(rng, words, high=640):
    """Great trunks that stand close in the dark: for a wood at night. Pale ones behind, black ones before them, mist between."""
    leaf, bark = words.get("leaf", "blue"), words.get("bark", "gray")
    foot = high - 10
    pads = []
    edge = 6 + 250 * np.clip(b.line_noise(W, 300, rng, 4, 0.45, loop=True) * 1.9 - 0.42, 0, 1)      # how far under the upper end the crowns begin: high ones, low ones, gaps for the moon
    for lane, (count, wide_, much) in enumerate(((13, 34, 0.45), (8, 62, 0.15))):
        p = b.Pad(W, high, loop=True)
        for u in _placed(rng, count, 0.55):
            px, t = u * W, wide_ * rng.uniform(0.7, 1.35)
            lean = rng.normal(0, 46)
            top = edge[int(px + lean) % W] + 80                                # it ends inside its crown
            up = foot - top
            g.trunk(p, rng, [(px, foot + 8), (px + lean * 0.2, foot - up * 0.33), (px + lean * 0.8 + rng.normal(0, 14), foot - up * 0.72), (px + lean * 1.2, top)], [t * 1.35, t, t * 0.86, t * 0.62], bark)
            g.clump(p, rng, (px + lean * 1.2) % W, top + 20, rng.uniform(80, 110), 0.6, g.LEAF[leaf], -0.02, 6.5, 0.8, 1.4)
            g.roots(p, rng, px, foot + 2, t * 1.1, bark, 5)
            for _ in range(int(rng.integers(1, 4))):
                h, side = rng.uniform(0.42, 0.90), rng.choice((-1, 1))
                bx, by = px + lean * h, foot - high * h
                if by < edge[int(bx) % W] + 130:                            # it would stick out of the crown
                    continue
                long_ = rng.uniform(110, 230) * (0.8 + 0.4 * lane)
                g.trunk(p, rng, [(bx, by), (bx + side * long_ * 0.5, by - long_ * 0.18), (bx + side * long_, by - long_ * 0.16 + rng.normal(0, 24))], [t * 0.34, t * 0.18, 2], bark)
                wld_herb.vines(p, rng, bx + min(0, side * long_), bx + max(0, side * long_), by - long_ * 0.12, rng.uniform(50, 150), leaf, 10)
        for u in _placed(rng, 12 + 4 * lane, 0.6):                          # the roof of leaves, open in places
            for _ in range(3):
                px = (u * W + rng.normal(0, 60)) % W
                g.clump(p, rng, px, edge[int(px)] + rng.uniform(20, 120), rng.uniform(60, 125), 0.55, g.LEAF[leaf], -0.02, 6.5, 0.8, 1.4)
        for u in _placed(rng, 7, 0.6):
            if lane:
                wld_herb.fern(p, rng, u * W, foot + 8, rng.uniform(60, 120), leaf)
            else:
                wld_herb.bush(p, rng, u * W, foot + 10, rng.uniform(70, 130), rng.uniform(60, 100), leaf, None, 5.5)
        pads.append(_soft(p.get(), much, "9fb0c4", much * 0.8))
    x, y = b.grid((high, W))                                               # above, the crowns end in single leaves and let the sky through
    leafy = (b.noise((high, W), 20, rng, 3, loop=True) - 0.5) * 46
    for q in pads:
        q[..., 4] *= np.where(q[..., 4] > 0, b.smooth(y - edge[None] + leafy, -2, 3), 1)
    return wld_stroke.finish(b.over(*pads), rng, (8, 5, 3), 0.024, 1.3, loop=True)


def _sword(p, x, y, long_, lean, thick, snap=0.0):
    """One broad blade, drawn as a whole: straight for a while, then it bends over by its own weight. snap: it is broken there (0..1 of its length) and hangs."""
    t = np.linspace(0, 1, 15)
    xs = x + lean * long_ * (0.25 * t + 0.75 * t ** 2.2)
    ys = y - long_ * (t - 0.34 * abs(lean) * t ** 3.2)
    if snap:
        k = int(snap * 14)
        s = np.sign(lean) or 1
        far = np.linspace(0, 1, 15 - k)
        xs[k:] = xs[k] + s * long_ * (1 - snap) * 0.62 * far
        ys[k:] = ys[k] + long_ * (1 - snap) * (0.75 * far ** 1.3 - 0.08 * np.sin(far * math.pi))
    p.limb(np.stack([xs, ys], 1), thick * np.array([.75, .85, .95, 1, 1, 1, .97, .92, .86, .78, .68, .56, .42, .26, .08]), "4d686a", 0.0)
    return xs, ys


def _tail(p, x, y, long_, lean, thick):
    """A cat's tail before the eye: a stalk, a thick brown head, a thin tip."""
    t = np.linspace(0, 1, 9)
    xs, ys = x + lean * long_ * t ** 1.7, y - long_ * t
    p.limb(np.stack([xs, ys], 1), np.linspace(thick * 0.55, thick * 0.38, 9), "4d686a", 0.0)
    way = np.array([xs[-1] - xs[-2], ys[-1] - ys[-2]])
    way = way / np.linalg.norm(way)
    at = np.array([xs[-1], ys[-1]])
    p.limb([at - way * 14, at + way * 40], [2.5, 1.2], "4d686a", 0.0)
    p.limb([at - way * (92 - 13 * k) for k in range(8)], thick * np.array([.9, 1.35, 1.5, 1.55, 1.55, 1.5, 1.35, .85]), "5a514b", 0.0)


def _frond(p, x, y, long_, a, size):
    """A leaf of fern as one clear shape: a bent rib with leaflets that get smaller to the tip."""
    t = np.linspace(0, 1, 17)
    xs, ys = x + math.sin(a) * long_ * t ** 1.1, y - long_ * (math.cos(a * 0.8) * t - 0.42 * abs(a) * t ** 2.4)
    p.limb(np.stack([xs, ys], 1), np.linspace(7, 2, 17), "4d686a", 0.0)
    way = np.arctan2(np.gradient(ys), np.gradient(xs))
    for k in np.linspace(0.20, 0.97, 13):                                                   # leaflets with air between them: that is what makes it a fern and not a cactus
        i = k * 16
        px, py, w = np.interp(i, range(17), xs), np.interp(i, range(17), ys), np.interp(i, range(17), way)
        s = size * min(1.0, 3.2 * (k - 0.08)) * (1.05 - k) ** 0.8 + 7
        for side in (-1, 1):
            q = w + side * 0.95
            p.leaf(px + math.cos(q) * s * 0.5, py + math.sin(q) * s * 0.5, q, s, min(11.0, s * 0.26 + 2), "4d686a", 0.0)


def near(rng, words, high=300):
    """What stands before the eye: two clumps, far apart, each a clear dark shape of whole leaves with one thin rim of light. -> picture, [[middle, half wide, how high]]
    The game lets a clump rise only at the sides of the picture and never over water, so it needs to know where they are."""
    p = b.Pad(W, high, loop=True)
    kind = words.get("kind", "reeds")
    clumps = []
    for i, u in enumerate((0.23, 0.72)):
        px, foot = (u + rng.uniform(-0.03, 0.03)) * W, high + 30
        if kind == "fern":
            tall, half = (232, 215) if i == 0 else (190, 180)
            n = 6 if i == 0 else 5
            for a in np.linspace(-1.2, 1.15, n) + rng.normal(0, 0.08, n):
                _frond(p, px + a * 60, foot, (tall + 30) * rng.uniform(0.80, 1.05) * (1 - 0.06 * abs(a)), a, 66)
        else:
            tall, half = (255, 170) if i == 0 else (205, 150)
            n = 11 if i == 0 else 8
            for k, v in enumerate(np.linspace(-1, 1, n) + rng.normal(0, 0.09, n)):
                long_ = (tall + 30) * rng.uniform(0.62, 1.0) * (1 - 0.22 * abs(v))
                _sword(p, px + v * half * 0.45, foot, long_, 0.62 * v + rng.normal(0.08, 0.10), rng.uniform(13, 19), 0.62 if k == n - 3 else 0.0)
            for v in ((-0.35, 0.10, 0.42) if i == 0 else (-0.1, 0.3)):
                _tail(p, px + v * half * 0.6, foot, (tall - 32) * rng.uniform(0.80, 1.0), v * 0.35 + 0.04, 13)
        clumps.append([round(px), half, tall])
    pic = p.get()
    whole = pic[..., 4]
    a = b.smooth(b.blur(whole, 2.6, True), 0.12, 0.88)                                      # solid inside, a soft edge of some 8 px: a little out of focus
    used = np.nonzero(a.max(0) > 0.04)[0]
    for c in clumps:                                                                        # how wide it became, with the leaves that bend out
        way = np.abs((used - c[0] + W // 2) % W - W // 2)
        c[1] = int(way[way < W // 4].max()) + 4
    y, _ = b.grid(whole.shape)[::-1]
    rim = np.clip(whole - np.roll(b.blur(whole, 1.2, True), (3, 5), (0, 1)), 0, 1)          # the thin line of light on the side of the sun
    rim = b.blur(b.smooth(rim, 0.35, 0.9), 1.0, True) * b.smooth(high * 0.95 - y, 0, high * 0.55)
    rgb = b.fill(pic[..., :3], whole > 0.4) * (1.0 - 0.30 * b.smooth(y, high * 0.3, high * 1.0))[..., None]
    rgb = b.mix(rgb, b.hexa(g.LEAF.get(words.get("leaf", "green"), g.LEAF["green"])[-2]), rim * 0.55)
    return np.dstack([rgb, np.clip(0.04 + 0.86 * rim, 0, 1), a]).astype(np.float32), {"clumps": clumps}


NAMES = {"hills": (hills, "ranges far away: tone= green blue rust gray, cliff= px of bare rock"), "shore": (shore, "the other side of the water: leaf=, trees= how many, tall= 1, things= house tower"),
         "reeds": (reedbeds, "beds of reed this side of the water: reed= green gold blue, beds="), "woods": (woods, "great dark trunks: leaf=, bark="), **wld_deep.NAMES, "near": (near, "dark shapes before the eye, at the sides of the picture: kind= reeds fern")}


def strip(name, rng, words):
    """-> (picture, what the game wants to know of it: {"glows"} of windows, {"clumps"} of what stands near)"""
    got = NAMES[name][0](rng, words)
    pic, more = got if isinstance(got, tuple) else (got, {})
    return pic, more if isinstance(more, dict) else {"glows": more}

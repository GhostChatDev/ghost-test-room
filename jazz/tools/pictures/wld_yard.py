"""What lies about in a painted world: boats, fences, nets that dry, barrels, boxes, signposts. Drawn plane by plane with the boards and posts of wld_built.
"""
import math

import numpy as np

import wld_brush as b
import wld_built


MAST = 0.54                              # height of the mast beside the length of the boat


def boat(p, rng, x, y, long_, wood="brown", stripe="a8503c", mast=False):
    """A flat ferry boat with a raised bow, seen from the side and a little from above. y: the water line."""
    c = wld_built.WOOD[wood]
    t = np.linspace(-1, 1, 25)
    sheer = lambda k: -long_ * (0.115 + 0.115 * np.abs(k) ** 2.6 + 0.05 * np.maximum(k, 0) ** 3)
    xs = x + t * long_ * 0.5
    rim = y + sheer(t)
    keel = y + long_ * 0.035 * (1 - np.abs(t) ** 3) + np.where(np.abs(t) > 0.85, sheer(t) * np.maximum((np.abs(t) - 0.85) / 0.15, 0) ** 1.4 * 0.92, 0)
    far = rim - long_ * 0.045 * (1 - np.abs(t) ** 2.2)
    p.shape(np.concatenate([np.stack([xs, far], 1), np.stack([xs, rim], 1)[::-1]]), wld_built.col(c, 0.05), 0.08)
    for k in range(4):                                                       # thwarts and a bundle inside
        i = 5 + k * 4
        p.limb([(xs[i], far[i] + 2), (xs[i] + long_ * 0.012, rim[i] + 2)], long_ * 0.03, wld_built.col(c, 0.6), 0.65)
    p.limb(np.stack([xs, far], 1), long_ * 0.011, wld_built.col(c, 0.5), 0.5)
    rows = 5
    for r in range(rows):
        k0, k1 = r / rows, (r + 1) / rows
        top, low = rim * (1 - k0) + keel * k0, rim * (1 - k1) + keel * k1
        l = 0.56 - 0.40 * k0
        color = b.hexa(stripe) if r == 0 and stripe else None
        p.shape(np.concatenate([np.stack([xs, top], 1), np.stack([xs, low], 1)[::-1]]), color * 0.95 if color is not None else wld_built.col(c, 0.12 + 0.7 * l), l)
        for _ in range(15):
            i = int(rng.integers(0, 19))
            j = min(25, i + int(rng.integers(4, 9)))
            m = rng.uniform(0.15, 0.85)
            d = l + rng.normal(0, 0.10) - 0.10 * (i - 12) / 12
            p.limb(np.stack([xs[i:j], top[i:j] * (1 - m) + low[i:j] * m], 1), rng.uniform(1.0, long_ * 0.009), (np.clip(color * (0.75 + 0.6 * d), 0, 1) if color is not None else wld_built.col(c, 0.12 + 0.7 * d)), d)
        p.limb(np.stack([xs, low], 1), 1.7, wld_built.col(c, 0.0), 0.0)
    p.limb(np.stack([xs, rim], 1), long_ * 0.020, wld_built.col(c, 0.72), 0.80)
    p.limb(np.stack([xs, rim - long_ * 0.006], 1)[:20], long_ * 0.006, wld_built.col(c, 1.0), 1.0)
    for s in (-1, 1):
        i = 0 if s < 0 else 24
        p.stroke([(xs[i] - s * 3, y + sheer(1.0 if s > 0 else -1.0) * 0.1), (xs[i], rim[i]), (xs[i] + s * 4, rim[i] - long_ * 0.05)], long_ * 0.030, wld_built.col(c, 0.5), 0.6, rng)
    a = (x - long_ * 0.30, rim[5] - long_ * 0.02), (x + long_ * 0.34, rim[18] - long_ * 0.12)          # the oar lies across it
    p.stroke([a[0], ((a[0][0] + a[1][0]) / 2, (a[0][1] + a[1][1]) / 2 + 2), a[1]], long_ * 0.014, wld_built.col(wld_built.WOOD["gray"], 0.7), 0.75, rng)
    p.leaf(a[0][0] - long_ * 0.05, a[0][1] + long_ * 0.016, -0.2, long_ * 0.15, long_ * 0.036, wld_built.col(wld_built.WOOD["gray"], 0.7), 0.7)
    out = {"lamps": []}
    if mast:
        px, top = xs[20], rim[20] - long_ * MAST                                     # tall enough to be seen over boxes and posts, stepped into the boat with a block
        pole = [(px - long_ * 0.004, rim[20] + long_ * 0.03), (px + long_ * 0.004, (rim[20] + top) / 2), (px + long_ * 0.006, top)]
        p.limb(pole, [long_ * 0.030, long_ * 0.024, long_ * 0.018], wld_built.col(c, 0.30), 0.34)
        p.stroke(pole, long_ * 0.018, wld_built.col(c, 0.6), 0.66, rng)
        p.shape([(px - long_ * 0.03, rim[20] - long_ * 0.035), (px + long_ * 0.03, rim[20] - long_ * 0.035), (px + long_ * 0.035, rim[20] + long_ * 0.015), (px - long_ * 0.035, rim[20] + long_ * 0.015)], wld_built.col(c, 0.45), 0.5)
        arm = [(px - long_ * 0.035, top + long_ * 0.045), (px + long_ * 0.05, top + long_ * 0.030), (px + long_ * 0.135, top + long_ * 0.040)]
        p.limb(arm, long_ * 0.018, wld_built.col(c, 0.30), 0.32)
        p.limb([(u, v - long_ * 0.004) for u, v in arm], long_ * 0.007, wld_built.col(c, 0.85), 0.85)
        p.limb([(px + long_ * 0.005, top + long_ * 0.12), (px + long_ * 0.095, top + long_ * 0.040)], long_ * 0.012, wld_built.col(c, 0.35), 0.4)          # the brace that carries it
        for q in (-0.30, 0.055):                                                      # two stays hold the mast
            p.limb([(px, top + long_ * 0.02), (px + long_ * q, np.interp(px + long_ * q, xs, rim))], 1.6, "57505a", 0.35)
        out["lamps"].append(wld_built.lantern(p, rng, px + long_ * 0.125, top + long_ * 0.040, long_ * 0.075))
    return out


def fence(p, rng, x, y, wide, high, wood="gray", posts=4):
    c = wld_built.WOOD[wood]
    tops = []
    for i in range(posts):
        px = x - wide / 2 + wide * i / (posts - 1) + rng.normal(0, 4)
        h = high * rng.uniform(0.85, 1.1)
        lean = rng.normal(0, high * 0.05)
        tops.append((px + lean, y - h))
        wld_built.post(p, rng, px, y - h, y + 5, high * 0.10, c, 0.55, 0, lean)
    for k in (0.16, 0.52):
        for a, d in zip(tops[:-1], tops[1:]):
            if rng.random() < 0.14:
                continue
            q = [(a[0] - 8, a[1] + high * (k + rng.normal(0, 0.03))), ((a[0] + d[0]) / 2, (a[1] + d[1]) / 2 + high * (k + 0.02)), (d[0] + 8, d[1] + high * (k + rng.normal(0, 0.03)))]
            p.limb(b.curve(q, 6), high * 0.075, wld_built.col(c, 0.05), 0.05)
            p.stroke([(u, v - 2) for u, v in b.curve(q, 6)], high * 0.055, wld_built.col(c, 0.6), 0.62, rng)


def nets(p, rng, x, y, wide, high):
    """Nets that hang to dry between two poles, with corks."""
    c = wld_built.WOOD["brown"]
    for s in (-1, 1):
        wld_built.post(p, rng, x + s * wide / 2, y - high, y + 5, high * 0.05, c, 0.5 if s < 0 else 0.35, 0, s * 5)
    n, m = 17, 8
    grid_ = [[(x - wide / 2 + wide * i / n + rng.normal(0, 1.5), y - high * 0.95 + math.sin(math.pi * i / n) * high * 0.10 + (j / m) * high * (0.60 + 0.12 * math.sin(i * 1.3)) + rng.normal(0, 1.5)) for j in range(m + 1)] for i in range(n + 1)]
    for i in range(n + 1):
        for j in range(m):
            for d in (-1, 1):
                if 0 <= i + d <= n:
                    t = 0.55 - 0.25 * i / n + rng.normal(0, 0.1)
                    p.limb([grid_[i][j], grid_[i + d][j + 1]], 1.5, b.ramp(["4f5a62", "87908a", "c4c4a8"], np.float32(t)), t)
    top = [q[0] for q in grid_]
    p.limb(top, 3.2, wld_built.col(wld_built.THATCH["straw"], 0.6), 0.7)
    for i in range(1, n, 2):
        p.dab(top[i][0], top[i][1], 0, 11, 9, b.ramp(["7c4a34", "b9714a", "e2a676"], np.float32(0.65)), 0.7, rng)


def barrel(p, rng, x, y, high, wood="brown"):
    c, w = wld_built.WOOD[wood], high * 0.36
    t = np.linspace(0, 1, 9)
    belly = w * (0.82 + 0.18 * np.sin(t * math.pi))
    ys = y - high * (1 - t)
    p.shape(np.concatenate([np.stack([x - belly, ys], 1), np.stack([x + belly, ys], 1)[::-1]]), wld_built.col(c, 0.04), 0.05)
    for v in np.linspace(-0.88, 0.88, 7):
        l = float(np.clip(0.52 - 0.62 * v - (0.16 if v < -0.7 else 0), 0.03, 1))
        p.limb(np.stack([x + belly * v, ys], 1), w * 0.24 * math.sqrt(max(0.1, 1 - v * v * 0.8)), wld_built.col(c, 0.1 + 0.75 * l), l)
    for k in (0.16, 0.80):
        i = int(k * 8)
        for v in np.linspace(-0.95, 0.85, 12):
            l = float(np.clip(0.5 - 0.6 * v, 0.05, 1))
            p.limb([(x + belly[i] * v, ys[i] + 3 * (1 - v * v)), (x + belly[i] * (v + 0.18), ys[i] + 3 * (1 - (v + 0.18) ** 2))], high * 0.07, wld_built.col(wld_built.WOOD["tar"], 0.15 + 0.7 * l), l)
    a = np.linspace(0, 2 * math.pi, 20)
    p.shape(np.stack([x + np.cos(a) * w * 0.84, y - high + np.sin(a) * w * 0.20], 1), wld_built.col(c, 0.75), 0.80)
    p.shape(np.stack([x + np.cos(a) * w * 0.68, y - high + 1.5 + np.sin(a) * w * 0.14], 1), wld_built.col(c, 0.2), 0.25)


def crate(p, rng, x, y, size, wood="gray"):
    c, s = wld_built.WOOD[wood], size
    wld_built.boards(p, rng, [(x - s * .5, y - s * .80), (x + s * .28, y - s * .80), (x + s * .28, y), (x - s * .5, y)], c, 0.56, 4, upright=False)
    wld_built.boards(p, rng, [(x + s * .28, y - s * .80), (x + s * .55, y - s * .92), (x + s * .55, y - s * .12), (x + s * .28, y)], c, 0.14, 4, upright=False, worn=0)
    p.shape([(x - s * .5, y - s * .80), (x - s * .22, y - s * .92), (x + s * .55, y - s * .92), (x + s * .28, y - s * .80)], wld_built.col(c, 0.85), 0.88)


def sign(p, rng, x, y, high, wood="brown"):
    """A way post with two arrow boards, without letters."""
    c = wld_built.WOOD[wood]
    wld_built.post(p, rng, x, y - high, y + 5, high * 0.075, c, 0.55, 0, 5)
    for k, side in ((0.10, 1), (0.34, -1)):
        yy, w, h = y - high * (1 - k), high * 0.52, high * 0.17
        q = [(x - w * 0.3 * side, yy - h * 0.5), (x + w * 0.75 * side, yy - h * 0.55), (x + w * side, yy), (x + w * 0.75 * side, yy + h * 0.5), (x - w * 0.3 * side, yy + h * 0.5)]
        p.shape([(u + 2, v + 4) for u, v in q], wld_built.col(c, 0.0), 0.0, 180)
        p.shape(q, wld_built.col(c, 0.6), 0.62)
        for v in np.linspace(-0.35, 0.35, 5):
            p.stroke([(x - w * 0.28 * side, yy + v * h), (x + w * 0.3 * side, yy + v * h + 1), (x + w * 0.80 * side, yy + v * h * 0.8)], h * 0.15, wld_built.col(c, 0.55 - v * 0.4), 0.62 - v * 0.5, rng)

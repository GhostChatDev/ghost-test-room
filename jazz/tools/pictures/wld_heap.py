"""Heaped clouds for wld_sky: each is one closed body of a few large round heaps, smaller ones budding on their lit side, a flat soft foot.
The balls make one round surface (a height for each px), and the light falls on that, so a cloud has a body, folds and a shadow side, never a hole and never a line round it.

    heaps((high, wide), rng, [(middle px, foot px, half as wide px, how tall px)], sun)  -> light, cover        sun: 0..1, where it stands; the picture goes round
"""
import math

import numpy as np
from scipy import ndimage

import wld_brush as b

BUDS = (0.34, 0.54)                      # how large a bud is beside the ball it sits on


def _ball(z, x, y, h, r, flat=1.0):
    """One ball into the sheet of heights: the higher one wins."""
    x0, x1, y0, y1 = max(0, int(x - r) - 1), min(z.shape[1], int(x + r) + 2), max(0, int(y - r * flat) - 1), min(z.shape[0], int(y + r * flat) + 2)
    if x1 <= x0 or y1 <= y0:
        return
    v, u = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    d = 1 - ((u - x) / r) ** 2 - ((v - y) / (r * flat)) ** 2
    s = np.s_[y0:y1, x0:x1]
    z[s] = np.where(d > 0, np.maximum(z[s], h + r * np.sqrt(np.maximum(d, 0))), z[s])


def _body(rng, half, tall):
    """The large balls (x, y up from the foot, size), 3 to 5 heaps: the highest one off the middle, the others lower to both sides, and what fills them down to the foot."""
    crest, many = rng.uniform(-0.22, 0.22), int(rng.integers(3, 6)) if half > 120 else 3
    if tall < half * 0.75:                                        # a low bank: more of them, or they stand apart like stumps
        many = int(np.clip(math.ceil(1.6 * half / (tall * 0.62)), 3, 9))
    out = []
    for i in range(many):
        u = np.clip(-0.80 + 1.60 * i / (many - 1) + rng.normal(0, 0.05), -0.86, 0.86)
        near = math.exp(-((u - crest) / 0.50) ** 2)
        top = tall * ((0.30 if tall > half * 0.75 else 0.52) + (0.70 if tall > half * 0.75 else 0.48) * near) * rng.uniform(0.92, 1.05)
        r = min(half * (0.30 + 0.14 * near) * rng.uniform(0.92, 1.10), top * 0.62)
        y = top - r
        x = u * (half - r * 0.6)
        out.append((x, y, r))
        while y > r * 0.55:                                       # below its head: wider and wider, each a little to a side
            y -= r * rng.uniform(0.62, 0.86)
            x = x * 0.97 + rng.normal(0, r * 0.16)
            r = min(r * rng.uniform(1.02, 1.16), half * 0.52)
            out.append((x, max(y, r * 0.30), r))
    return out


def one(rng, half, tall, side):
    """A cloud on its own sheet. side: 1 the sun stands on its left, -1 on its right.  -> light, cover, (middle, foot) of the sheet"""
    rim = int(half * 0.30 + 40)
    w, h = int(half * 2 + rim * 2), int(tall * 1.12 + rim + 30)
    cx, foot = w / 2, h - 30
    z = np.full((h, w), -1e4, np.float32)
    big = [(cx + x, foot - y, r) for x, y, r in _body(rng, half, tall)]
    for x, y, r in big:
        _ball(z, x, y, 0.0, r)
    row = [(x, y, 0.0, r, 0) for x, y, r in big]
    while row:
        x, y, up, r, step = row.pop()
        if step == 3 or r < 9:
            continue
        for _ in range(int((9, 6, 4)[step] * rng.uniform(0.8, 1.3))):
            a = rng.uniform(-math.pi, 0) if rng.random() < 0.8 else rng.uniform(0, math.pi)      # most of them on its upper side
            tilt = rng.uniform(0.25, 1.35)                                                        # 0: towards us, more: on its outline
            dx, dy, dz = math.sin(tilt) * math.cos(a), math.sin(tilt) * math.sin(a), math.cos(tilt)
            q = r * rng.uniform(*BUDS) * (1.0 if dy < 0.2 else 0.8)
            k = r * rng.uniform(0.74, 0.96)
            px, py, pz = x + dx * k, y + dy * k * 0.92, up + dz * k
            if py + q * 0.5 > foot:
                continue
            _ball(z, px, py, pz, q)
            row.append((px, py, pz, q, step + 1))
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    inside = (z > -1e3) & (y < foot + 5 * np.sin(x / 47.0) + 3 * np.sin(x / 19.0 + 1))
    lab, many = ndimage.label(inside)
    if many > 1:                                                  # one body: what lies loose beside it goes
        inside = lab == 1 + int(np.argmax(ndimage.sum(inside, lab, range(1, many + 1))))
    inside = ndimage.binary_fill_holes(inside)
    z = np.where(inside, np.maximum(z, 0), 0)
    e = b.noise((h, w), 26, rng, 3) - 0.5
    f = b.noise((h, w), 90, rng, 3) - 0.5
    dx, dy = e * 5 + f * 12, np.roll(e, 90, 1) * 4 + np.roll(f, 60, 1) * 9
    z, a = b.warped(z, dx, dy), b.warped(inside.astype(np.float32), dx, dy)
    soft = b.smooth(foot - y, -4, tall * 0.16 + 10)               # the foot is mist, the head is crisp
    a = b.blur(a, 1.3) * soft + b.blur(a, 9) * (1 - soft)
    have = np.maximum(b.blur(inside.astype(np.float32), 3.0), 1e-3)
    lights = []
    for r, much in ((2.6, 0.30), (8.0, 0.34), (26.0, 0.36)):       # the small folds, the heaps, the whole cloud
        k = b.blur(z, r)
        gy, gx = np.gradient(k)
        n = np.sqrt(gx * gx + gy * gy + 1)
        lights.append(much * (0.5 + 0.5 * (-gx * -0.62 * side - gy * -0.66 + 0.42) / n))
    l = sum(lights)
    fold = np.clip((b.blur(z, 16) / np.maximum(b.blur(inside.astype(np.float32), 16), 0.2) - b.blur(z, 2) / have) / (half * 0.30), 0, 1)
    l = -0.04 + (l - 0.30) * 1.75 - 0.46 * fold - 0.26 * b.smooth((y - (foot - tall * 0.42)) / tall, 0, 0.42) - 0.17 * np.clip((x - cx) / half * side, -1, 1)
    l = 0.52 + 0.40 * np.tanh((l - 0.50) * 1.6)                  # both ends keep their folds: no flat white, no flat shade
    return l.astype(np.float32), np.clip(a, 0, 1), (cx, foot)


def spread(light, cover, r=5.0, loop=True):
    """The light of a cloud goes on beyond its outline. Else a brush mixes the rim with the empty sky beside it, and a bright line runs round the shadow side."""
    k = np.clip(cover, 0, 1) ** 2
    out, have = light * k, k
    for q in (r, r * 3, r * 9):
        c, w = b.blur(light * k, q, loop), b.blur(k, q, loop)
        out, have = out + c * (1 - np.clip(have, 0, 1)), have + w * (1 - np.clip(have, 0, 1))
    return np.where(have > 1e-3, out / np.maximum(have, 1e-3), light).astype(np.float32)


def heaps(shape, rng, clouds, sun):
    high, wide = shape
    light, cover = np.full(shape, 0.5, np.float32), np.zeros(shape, np.float32)
    for cx, base, half, tall in clouds:
        cx = cx % wide
        l, a, (mx, foot) = one(rng, half, tall, 1.0 if ((cx / wide - sun + 0.5) % 1.0) > 0.5 else -1.0)
        for by in (-wide, 0, wide):
            x0, y0 = int(cx - mx) + by, int(base - foot)
            u0, v0, u1, v1 = max(0, -x0), max(0, -y0), min(a.shape[1], wide - x0), min(a.shape[0], high - y0)
            if u1 <= u0 or v1 <= v0:
                continue
            s, t = np.s_[y0 + v0:y0 + v1, x0 + u0:x0 + u1], np.s_[v0:v1, u0:u1]
            sum_ = a[t] + cover[s] * (1 - a[t])
            light[s] += (l[t] - light[s]) * a[t] / np.maximum(sum_, 1e-4)
            cover[s] = sum_
    return light, cover

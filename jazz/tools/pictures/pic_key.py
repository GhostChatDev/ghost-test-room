"""The key: a picture on flat pink (#ff00ff) or green (#00ff00) -> a hero with clean soft edges, and helpers for masks.

    out = clear_key(image)      image: PIL. Answer: .rgba (uint8, straight alpha, colour bled under the clear edge), .key, .notes (facts for check)
    labels, boxes = parts(mask)          connected parts: 1, 2, 3 ... and [x0, y0, x1, y1, pixels] of each
    blur(a, r)  grow(mask, n)  fill(rgb, have)  resized(rgba, scale)  turned(rgba, degrees, points)  bleed(rgba)

How an edge pixel is read: the pink beside it is measured (it is never quite even), the hero's own colour comes from the nearest pixel that
is surely his, and alpha is how far the pixel lies on the way from the one to the other. So no pink rim stays and no dark one comes.
"""
import math
from types import SimpleNamespace

import numpy as np
from PIL import Image

RIM = 6                 # px from the ground inwards in which a pixel may be mixed with it (JPEG, soft halo)
NEIGHBOURS = [(dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]


# --- helpers ---------------------------------------------------------------------------------------------------------------------------
def _box(a, r, axis):
    pad = [(0, 0)] * a.ndim
    pad[axis] = (r + 1, r)
    c = np.cumsum(np.pad(a, pad, mode="edge"), axis, dtype=np.float64)
    n = c.shape[axis]
    return ((np.take(c, range(2 * r + 1, n), axis) - np.take(c, range(0, n - 2 * r - 1), axis)) / (2 * r + 1)).astype(np.float32)


def blur(a, r):
    """Soft blur of a float array; r about as in a Gaussian."""
    r = max(1, int(round(r)))
    for _ in range(3 if r < 40 else 2):
        a = _box(_box(a, r, 0), r, 1)
    return a


def grow(mask, n):
    """The mask n px wider on all sides (n < 0: smaller)."""
    if n < 0:
        return ~grow(~mask, -n)
    if n == 0:
        return mask
    m = mask.astype(np.float32)
    return _box(_box(m, n, 0), n, 1) > 0.5 / (2 * n + 1) ** 2


def fill(rgb, have):
    """Paints every pixel without a colour with the soft mean of the coloured ones around it (small pictures first, then larger ones)."""
    w = have.astype(np.float32)[..., None]
    if rgb.shape[0] <= 2 and rgb.shape[1] <= 2 or min(rgb.shape[:2]) < 2:
        return np.where(w > 0, rgb, (rgb * w).sum((0, 1)) / max(w.sum(), 1e-6))
    h, wide = rgb.shape[0] + rgb.shape[0] % 2, rgb.shape[1] + rgb.shape[1] % 2
    pad = ((0, h - rgb.shape[0]), (0, wide - rgb.shape[1]), (0, 0))
    sums, count = (np.pad(x, pad).reshape(h // 2, 2, wide // 2, 2, -1).sum((1, 3)) for x in (rgb * w, w))
    small = fill(sums / np.maximum(count, 1e-6), count[..., 0] > 0)
    big = np.dstack([np.asarray(Image.fromarray(small[..., i].astype(np.float32)).resize((wide, h), Image.BILINEAR)) for i in range(rgb.shape[2])])
    return np.where(w > 0, rgb, big[:rgb.shape[0], :rgb.shape[1]])


def bleed(rgba):
    """The colour of the visible pixels goes on under the clear ones, so that no scaling brings a rim."""
    a = np.asarray(rgba, np.float32)
    if a.shape[0] == 0 or not (a[..., 3] > 0).any():
        return np.asarray(rgba, np.uint8)
    out = np.dstack([fill(a[..., :3], a[..., 3] > 0), a[..., 3]])
    return np.uint8(np.clip(np.rint(out), 0, 255))


def _moved(rgba, size, how):
    """Applies a PIL step to the picture with its colour weighed by alpha."""
    a = np.asarray(rgba, np.float32)
    pre = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3]])
    out = np.dstack([np.asarray(how(Image.fromarray(pre[..., i]), size)) for i in range(4)])
    out[..., 3] = np.clip(out[..., 3], 0, 255)
    out[out[..., 3] < 3] = 0
    out[..., :3] = out[..., :3] / np.maximum(out[..., 3:], 1) * 255
    return bleed(np.clip(out, 0, 255))


def resized(rgba, scale):
    size = (max(1, round(rgba.shape[1] * scale)), max(1, round(rgba.shape[0] * scale)))
    return _moved(rgba, size, lambda im, s: im.resize(s, Image.LANCZOS))


def turned(rgba, degrees, points=()):
    """Turned with the clock; answers (picture, points). The points ([x, y] or None) go with it."""
    h, w = rgba.shape[:2]
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    nw, nh = int(math.ceil(abs(w * c) + abs(h * s))) + 2, int(math.ceil(abs(w * s) + abs(h * c))) + 2
    back = (c, s, w / 2 - c * nw / 2 - s * nh / 2, -s, c, h / 2 + s * nw / 2 - c * nh / 2)
    out = _moved(rgba, (nw, nh), lambda im, size: im.transform(size, Image.AFFINE, back, Image.BICUBIC))
    go = lambda p: None if p is None else [(p[0] - w / 2) * c - (p[1] - h / 2) * s + nw / 2, (p[0] - w / 2) * s + (p[1] - h / 2) * c + nh / 2]
    return out, [go(p) for p in points]


def parts(mask):
    """Connected parts (also over corners), by runs of pixels in a row."""
    m = np.pad(mask, ((0, 0), (1, 1))).astype(np.int8)
    d = np.diff(m, axis=1)
    ys, starts = np.nonzero(d == 1)
    ends = np.nonzero(d == -1)[1]
    n = len(ys)
    up = list(range(n))

    def root(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i

    first = np.searchsorted(ys, np.arange(mask.shape[0] + 1)).tolist()
    s, e = starts.tolist(), ends.tolist()
    for y in range(1, mask.shape[0]):
        i, j, i1, j1 = first[y - 1], first[y], first[y], first[y + 1]
        while i < i1 and j < j1:
            if s[i] <= e[j] and s[j] <= e[i]:
                a, b = root(i), root(j)
                up[max(a, b)] = min(a, b)
            if e[i] < e[j]:
                i += 1
            else:
                j += 1
    roots = np.array([root(i) for i in range(n)], int)
    _, ids = np.unique(roots, return_inverse=True)
    labels, count = np.zeros(mask.shape, np.int32), int(ids.max()) + 1 if n else 0
    line = np.zeros(mask.shape[0] * (mask.shape[1] + 1) + 1, np.int32)
    wide = mask.shape[1] + 1
    np.add.at(line, ys * wide + starts, ids + 1)
    np.add.at(line, ys * wide + ends, -(ids + 1))
    labels = np.cumsum(line)[:-1].reshape(mask.shape[0], wide)[:, :-1]
    boxes = []
    if n:
        x0, y0 = np.full(count, 1 << 30), np.full(count, 1 << 30)
        x1, y1, size = np.zeros(count, int), np.zeros(count, int), np.zeros(count, int)
        np.minimum.at(x0, ids, starts)
        np.minimum.at(y0, ids, ys)
        np.maximum.at(x1, ids, ends)
        np.maximum.at(y1, ids, ys + 1)
        np.add.at(size, ids, ends - starts)
        boxes = [[int(v) for v in b] for b in zip(x0, y0, x1, y1, size)]
    return labels, boxes


# --- the key ---------------------------------------------------------------------------------------------------------------------------
def tint(rgb, key):
    """How much of the key's own colour is in a pixel: 255 in the pure key, about 0 or less in the hero."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return g - np.maximum(r, b) if key == "green" else np.minimum(r, b) - g


def find_key(rgb):
    """The colour of the ground from the border of the picture: (its name, the colour, share of the border that has it)."""
    n = max(2, min(rgb.shape[:2]) // 200)
    edge = np.concatenate([rgb[:n].reshape(-1, 3), rgb[-n:].reshape(-1, 3), rgb[:, :n].reshape(-1, 3), rgb[:, -n:].reshape(-1, 3)])
    share = {name: float((tint(edge, name) > 90).mean()) for name in ("pink", "green")}
    name = max(share, key=share.get)
    if share[name] < 0.3:
        return "other", np.median(edge, 0), 0.0
    return name, np.median(edge[tint(edge, name) > 90], 0), share[name]


def _nearest(rgb, sure, wanted, steps):
    """For the wanted pixels: the colour of the nearest sure pixel, found step by step outwards; (rgb, found)."""
    out, have = rgb.copy(), sure.copy()
    ys, xs = np.nonzero(wanted & ~sure)
    h, w = sure.shape
    for _ in range(steps):
        if not len(ys):
            break
        total, count = np.zeros((len(ys), 3), np.float32), np.zeros(len(ys), np.float32)
        for dy, dx in NEIGHBOURS:
            y, x = np.clip(ys + dy, 0, h - 1), np.clip(xs + dx, 0, w - 1)
            k = have[y, x] * (1.0 if dy == 0 or dx == 0 else 0.6)
            total += out[y, x] * k[:, None]
            count += k
        got = count > 0
        out[ys[got], xs[got]] = total[got] / count[got][:, None]
        have[ys[got], xs[got]] = True
        ys, xs = ys[~got], xs[~got]
    return out, have


def ground_of(rgb, near):
    """The ground under the hero, from the ground around him, on an eighth of the size."""
    h, w = near.shape
    small = lambda a: np.add.reduceat(np.add.reduceat(a, np.arange(0, h, 8), 0), np.arange(0, w, 8), 1)
    count = small(near.astype(np.float32))
    mean = small(rgb * near[..., None]) / np.maximum(count, 1)[..., None]
    low = fill(mean, count > 20) if (count > 20).any() else mean
    low = blur(low, 2)
    pad = ((-h) % 8, (-w) % 8)
    big = [np.asarray(Image.fromarray(low[..., i]).resize((w + pad[1], h + pad[0]), Image.BILINEAR))[:h, :w] for i in range(3)]
    return np.dstack(big)


def share_of(rgb, t, ground, here, deep, name):
    """How much ground is in a rim pixel, and the tint he has there himself. The pixel is a lighter or darker shade of the colour farther in (deep),
    and ground: two unknowns, read off the tint and off the channels the ground does not have. So a black line stays black, and shade stays shade."""
    bare = lambda c: np.maximum(c[..., 0], c[..., 2]) if name == "green" else c[..., 1]
    own, shine, full = np.minimum(tint(deep, name), here * 0.1), np.maximum(bare(deep), 16), bare(ground)
    det = np.maximum(here * shine - own * full, 1)
    pink = np.clip((t * shine - bare(rgb) * own) / det, 0, 1)
    shade = np.clip((here * bare(rgb) - full * t) / det, 0, 2)
    return pink, own * np.minimum(shade / np.maximum(1 - pink, 0.05), 1.3)


def clear_key(image):
    seen = image.convert("RGBA")
    rgb = np.asarray(seen, np.float32)[..., :3]
    given = np.asarray(seen)[..., 3]
    if (given < 250).mean() > 0.05:                             # see-through already: nothing to key
        return SimpleNamespace(rgba=bleed(np.asarray(seen)), key="clear", notes={"ground": "clear", "uneven": 0.0, "noise": 0.0, "border": 1.0, "shadow": 0.0})
    name, key, border = find_key(rgb)
    t = tint(rgb, name) if name != "other" else 255 - np.linalg.norm(rgb - key, axis=2)
    full = float(tint(key, name)) if name != "other" else 255.0
    far = np.linalg.norm(rgb - key, axis=2)
    if name == "other":
        near = far < 60
    else:                                                       # the pure hue of the key, also where a shadow lies on it; not the mixed rim of the hero
        hue = t > 0.8 * (rgb[..., 1] if name == "green" else np.maximum(rgb[..., 0], rgb[..., 2]))
        near = hue & (t > full * 0.3) & (~grow((t < full * 0.07) & (far > 60), 4) | (far < 100))
    ground = ground_of(rgb, near)
    d = np.linalg.norm(rgb - ground, axis=2)
    noise = float(np.percentile(d[near & (far < 100)], 95)) if (near & (far < 100)).any() else 99.0
    low = float(np.clip(noise * 1.4, 14, 46))
    clear = (d < low) & (t > full * 0.3) | near & (far > 100)
    shadow = float((near & (far > 100)).mean())
    here = tint(ground, name) if name != "other" else np.full(t.shape, 255.0)
    rim = (grow(clear, RIM) | (t > here * 0.3)) & ~clear
    # The hero's own colour beside each rim pixel: from inside where there is an inside, else (thin things) from the least pink pixel near it.
    core = ~clear & ~rim
    deep, inside = _nearest(rgb, core & (t < here * 0.1), rim, RIM * 2)
    sure = ~clear & (t < here * 0.07) & (d > low * 3)
    own, found = _nearest(rgb, core | sure & ~grow(clear, 1), rim, RIM + 2)
    lone = rim & ~found
    if lone.any():
        thin, ok = _nearest(rgb, sure, rim, RIM)
        own, found = np.where((lone & ok)[..., None], thin, own), found | ok
    if name == "other":
        pink, most = np.clip(t / np.maximum(here, 1), 0, 1), np.zeros(t.shape)
    else:
        pink, most = share_of(rgb, t, ground, here, np.where(inside[..., None], deep, 0), name)      # the share of the ground in a pixel, by its tint
    way = own - ground
    a = np.clip(((rgb - ground) * way).sum(2) / np.maximum((way * way).sum(2), 1), 0, 1)     # ... and by its place between the two colours
    a = np.where(inside & found, a, np.where(found, np.maximum(a, 1 - pink), 1 - pink))
    a = np.where(rim & (d > low * 2), np.maximum(a, 1 - np.maximum(pink - 0.04, 0) * 2.5), a)      # no pink in it: it is his, also when it is darker than what lies beside it
    a = np.where(rim, np.clip((a - 0.09) / 0.82, 0, 1), np.where(clear, 0, 1))
    # The colour: the pixel with the ground taken out; where little of him is in it, the colour beside it.
    out = np.minimum(pink, 0.75)[..., None]
    free = np.clip((rgb - ground * out) / (1 - out), 0, 255)
    trust = (np.clip((0.75 - pink) / 0.5, 0, 1) * np.where(found, 1, 0) + np.where(found, 0, 1))[..., None]
    colour = np.where(rim[..., None], free * trust + own * (1 - trust), rgb) if name != "other" else np.where((rim & found & (a < 1))[..., None], own, rgb)
    if name != "other":
        over = np.where(rim, np.maximum(tint(colour, name) - most - 4, 0), 0)[..., None]
        colour = colour - over * (((-0.5, 0.5, -0.5) if name == "green" else (0.5, -0.5, 0.5)))
    rgba = np.dstack([np.clip(colour, 0, 255), a * 255])
    off, n = np.linalg.norm(ground[::8, ::8] - key, axis=2), max(2, min(ground.shape[:2]) // 160)
    uneven = float(np.percentile(np.concatenate([off[:n].ravel(), off[-n:].ravel(), off[:, :n].ravel(), off[:, -n:].ravel()]), 95))     # along the border
    return SimpleNamespace(rgba=np.uint8(np.rint(rgba)), key=name, notes={"ground": "#%02x%02x%02x" % tuple(int(v) for v in np.clip(key, 0, 255)),
                           "uneven": round(uneven, 1), "noise": round(noise, 1), "border": round(border, 3), "shadow": round(shadow, 4)})

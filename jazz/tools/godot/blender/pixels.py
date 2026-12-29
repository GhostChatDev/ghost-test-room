# Paints triangles as pixels by our own arithmetic: no graphics card, the same bytes everywhere. Seen from the side, light from above on the left, five tones of
# each colour, a dark line round it and between its parts, as the heroes of the starts are painted (kit/draw).
import colorsys

import numpy as np

FINE = 4                                 # so many rays across one pixel
GLOW = 2                                 # and so many of the light
LIGHT = np.array([-0.45, -0.50, 0.74]) / np.linalg.norm([-0.45, -0.50, 0.74])
STEPS = (0.16, 0.42, 0.80, 0.95)         # how light a place is, from one tone to the next


def ramp(colour):
    """Five tones: the dark ones go to blue, the light ones to yellow, as paint does in the sun."""
    r, g, b = (c / 255 for c in bytes.fromhex(colour.lstrip("#")))
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    out = []
    for dark, more, turn in ((0.34, 1.15, 0.055), (0.62, 1.10, 0.030), (1.0, 1.0, 0.0), (1.22, 0.80, -0.020), (1.42, 0.45, -0.035)):
        to = 0.68 if turn > 0 else 0.14
        away = ((to - h + 0.5) % 1.0) - 0.5
        hue = (h + max(min(away, abs(turn)), -abs(turn))) % 1.0
        value = v * dark if dark <= 1 else 1 - (1 - v) * (1 - (dark - 1) * 1.3)
        out.append([round(255 * c) for c in colorsys.hsv_to_rgb(hue, min(s * more, 1.0), min(max(value, 0.05), 1.0))])
    return np.array(out, dtype=np.uint8)


def lay(p, depth, extra, more):
    """Lays triangles p (x, y in rays; z: how far) over what is there: the nearest wins. more(i, v, u) says what a ray sees of triangle i."""
    h, w = depth.shape
    x0y0, x1y1 = np.floor(p[..., :2].min(1)).astype(int), np.ceil(p[..., :2].max(1)).astype(int) + 1
    ab, ac = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
    area = ab[:, 0] * ac[:, 1] - ac[:, 0] * ab[:, 1]
    for i in np.nonzero((np.abs(area) > 1e-9) & (x1y1[:, 0] > 0) & (x1y1[:, 1] > 0) & (x0y0[:, 0] < w) & (x0y0[:, 1] < h))[0]:
        (x0, y0), (x1, y1) = np.maximum(x0y0[i], 0), np.minimum(x1y1[i], (w, h))
        a = p[i, 0]
        x, y = np.arange(x0, x1) + 0.5 - a[0], (np.arange(y0, y1) + 0.5 - a[1])[:, None]
        v, u = (x * ac[i, 1] - ac[i, 0] * y) / area[i], (ab[i, 0] * y - x * ab[i, 1]) / area[i]
        z = a[2] + v * ab[i, 2] + u * ac[i, 2]
        part = (slice(y0, y1), slice(x0, x1))
        near = (v >= -1e-6) & (u >= -1e-6) & (u + v <= 1 + 1e-6) & (z < depth[part])
        if near.any():
            depth[part][near] = z[near]
            if more:
                more(i, part, near, v, u)


SIDE = np.cross([0.0, 0.0, 1.0], LIGHT) / np.linalg.norm(np.cross([0.0, 0.0, 1.0], LIGHT))
RISE = np.cross(LIGHT, SIDE)


def rays(spots, normals, which, wide, high, left, low, px, base=None):
    """What each ray sees: how far, which colour, how light, and the shadows that things throw. base: what stood still is there already."""
    w, h = wide * FINE, high * FINE
    if base is None:
        depth, colour, light, dark = np.full((h, w), np.inf), np.full((h, w), -1), np.zeros((h, w)), None
    else:
        depth, colour, light, dark = (a.copy() for a in base)
    p = np.stack([(spots[..., 0] * px - left) * FINE, (low + high - spots[..., 2] * px) * FINE, spots[..., 1] * px], -1)
    towards = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])[:, 2] if len(p) else np.zeros(0)

    def more(i, part, near, v, u):
        n = normals[i]
        normal = n[0] + v[..., None] * (n[1] - n[0]) + u[..., None] * (n[2] - n[0])
        normal /= np.maximum(np.linalg.norm(normal, axis=-1, keepdims=True), 1e-9)
        colour[part][near], light[part][near] = which[i], (normal @ LIGHT)[near] * 0.5 + 0.5
    front = np.nonzero(towards != 0)[0]
    lay(p[front], depth, None, lambda i, *a: more(front[i], *a))
    q = spots * px                                              # and once more as the light sees it, GLOW rays across one pixel
    size = (int(np.linalg.norm([wide, high]) * 1.6) + 8) * GLOW
    s = np.stack([q @ SIDE * GLOW + size / 2, size / 2 - (q - [0, 0, low + high / 2]) @ RISE * GLOW, -(q @ LIGHT)], -1)
    if dark is None:
        dark = np.full((size, size), np.inf)
    lay(s, dark, None, None)
    return depth, colour, light, dark


def shadows(depth, dark, wide, high, left, low):
    """Which rays end where the light does not come."""
    h, w = depth.shape
    x, z = np.meshgrid((np.arange(w) + 0.5) / FINE + left, low + high - (np.arange(h) + 0.5) / FINE)
    seen = np.isfinite(depth)
    q = np.stack([x, np.where(seen, depth, 0), z], -1)
    size = len(dark)
    a, b = np.clip((q @ SIDE * GLOW + size / 2).astype(int), 0, size - 1), np.clip((size / 2 - (q - [0, 0, low + high / 2]) @ RISE * GLOW).astype(int), 0, size - 1)
    return seen & (-(q @ LIGHT) - dark[b, a] > 3.0)


def white_line(who, far, tone, step):
    """The fine white line inside, as in a tattoo: along the edges that look to the light, right beside the dark line, only where there is room, and only a touch of it."""
    h, w = who.shape
    out = np.zeros((h, w), dtype=bool)
    for dy, dx in ((1, 0), (0, 1)):                             # under an upper edge, right of a left one
        def back(a, n, fill):
            b = np.full_like(a, fill)
            b[dy * n:, dx * n:] = a[:h - dy * n, :w - dx * n]
            return b
        def on(a, n, fill):
            b = np.full_like(a, fill)
            b[:h - dy * n, :w - dx * n] = a[dy * n:, dx * n:]
            return b
        behind, deep = back(who, 1, -1), np.where(np.isfinite(far), far, 1e9)
        edge = (behind != who) & ((behind == -1) | (back(deep, 1, 1e9) - deep > step))
        room = (on(who, 1, -1) == who) & (on(who, 2, -1) == who)
        line = (who >= 0) & edge & room & (tone >= 2)
        ways, open_ = [], {}                                    # an edge may climb or fall by one pixel from step to step
        for a in range(w if dy else h):
            new = {}
            for b in np.nonzero(line[:, a] if dy else line[a])[0]:
                one = next((open_.pop(b + s) for s in (0, -1, 1) if b + s in open_), [])
                one.append((b, a) if dy else (a, b))
                new[b] = one
            ways += open_.values()
            open_ = new
        for way in [*ways, *open_.values()]:
            n = len(way)
            if n >= (6 if dy else 9):                           # a short touch near its beginning, and a dot after it when it is long: more would be chalk
                first, many = max(n // 8, 1), min(max(n * 3 // 10, 3), 12)
                for q in way[first:first + many] + (way[first + many + 1:first + many + 3] if n > 16 else []):
                    out[q] = True
    return out


def paint(depth, colour, light, shaded, ramps, glow, step):
    shaded = shaded.reshape(shaded.shape[0] // FINE, FINE, -1, FINE).mean((1, 3)) > 0.5
    h, w = depth.shape[0] // FINE, depth.shape[1] // FINE
    blocks = lambda a: a.reshape(h, FINE, w, FINE).swapaxes(1, 2).reshape(h, w, -1)
    depth, colour, light = blocks(depth), blocks(colour), blocks(light)
    full = (colour >= 0).sum(-1) * 2 >= FINE * FINE
    votes = np.stack([(colour == c).sum(-1) for c in range(len(ramps))], -1)
    who = np.where(full, votes.argmax(-1), -1)
    mine = colour == who[..., None]
    some = np.maximum(mine.sum(-1), 1)
    shade = np.where(mine, light, 0).sum(-1) / some
    far = np.where(full, np.where(mine, np.where(np.isfinite(depth), depth, 0), 0).sum(-1) / some, np.inf)
    lean = np.where(full, np.where(mine, depth, -np.inf).max(-1) - np.where(mine, depth, np.inf).min(-1), 0)      # how much deeper one pixel gets by itself: a roof seen from the side is no edge
    out = np.zeros((h, w, 4), dtype=np.uint8)
    tone = np.digitize(shade, STEPS)
    tone = np.where(shaded, np.minimum(tone, 1), tone)          # in the shadow of something else
    white = white_line(who, far, tone, 2 * step)
    for y, x in zip(*np.nonzero(full)):
        c = who[y, x]
        t = 3 + int(tone[y, x] > 3) if glow[c] else int(tone[y, x])
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):       # a line on whatever lies behind the edge of something nearer
            a, b = y + dy, x + dx
            if not glow[c] and 0 <= a < h and 0 <= b < w and full[a, b] and far[y, x] - far[a, b] - 1.6 * max(lean[y, x], lean[a, b]) > step:
                t = 0
        out[y, x] = (*((ramps[c][4] * 0.25 + 255 * 0.75).astype(np.uint8) if white[y, x] and t and not glow[c] else ramps[c][t]), 255)
    ring = np.zeros_like(full)
    ring[1:] |= full[:-1]
    ring[:-1] |= full[1:]
    ring[:, 1:] |= full[:, :-1]
    ring[:, :-1] |= full[:, 1:]
    for y, x in zip(*np.nonzero(ring & ~full)):                 # the line round it: the dark tone of what it touches, darker still
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            a, b = y + dy, x + dx
            if 0 <= a < h and 0 <= b < w and full[a, b]:
                out[y, x] = (*(ramps[who[a, b]][0] * 0.55).astype(np.uint8), 255)
                break
    return out


def sheet(cells, colours, glow, px, still=0):
    """The first `still` cells are the same thing in its moves, the others show it from other sides. All cells of one size in rows, feet at the same place in each. Returns the picture (bottom row first, 0..1) and where things are."""
    every = np.concatenate([c[0].reshape(-1, 3) for c in cells]) * px
    left, low = int(np.floor(every[:, 0].min())) - 2, int(np.floor(every[:, 2].min())) - 2
    wide, high = int(np.ceil(every[:, 0].max())) + 2 - left, int(np.ceil(every[:, 2].max())) + 2 - low
    if wide * high > 512 * 512:
        raise ValueError(f"one picture of it would be {wide} x {high} px: a smaller px, please")
    across = max(min(len(cells), 1024 // wide), 1)
    down = -(-len(cells) // across)
    ramps = [ramp(c) for c in colours]
    out = np.zeros((down * high, across * wide, 4), dtype=np.uint8)
    same = [i for i, c in enumerate(cells) if i < still and len(c[0]) == len(cells[0][0])]
    rests = np.ones(len(cells[0][0]), dtype=bool)
    for i in same:
        rests &= np.abs(cells[i][0] - cells[0][0]).max((1, 2)) < 1e-5
    view = (wide, high, left, low, px)
    base = rays(cells[0][0][rests], cells[0][1][rests], cells[0][2][rests], *view) if len(same) > 1 else None      # what stands still in all moves is painted once
    for i, (spots, normals, which) in enumerate(cells):
        y, x = i // across * high, i % across * wide
        if base is not None and i in same:
            depth, colour, light, dark = rays(spots[~rests], normals[~rests], which[~rests], *view, base)
        else:
            depth, colour, light, dark = rays(spots, normals, which, *view)
        out[y:y + high, x:x + wide] = paint(depth, colour, light, shadows(depth, dark, wide, high, left, low), ramps, glow, 2.5)
    return out, {"cell": [wide, high], "feet": [-left, high + low], "across": across}

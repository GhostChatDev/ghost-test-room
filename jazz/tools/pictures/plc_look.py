"""look.jpg: the whole place side by side, three screens wide, with a body of the hero's size in each. Only to judge by; the game draws it itself (kit/paint).

    look(pack, scale)       pack: .json and .pictures as in plc_pack. Haze is laid on, things stand on hills, ground runs along flat, steep and upright edges
    old_way(raws)           for comparison: every picture as it came, stuck to itself, nothing matched
"""
import numpy as np
from PIL import Image, ImageDraw

import pic_key
import plc_order


def _small(rgba, k):
    return pic_key.resized(rgba, k) if k != 1 else rgba


def _lay(out, rgba, x, y, haze=None, much=0.0):
    """rgba onto the picture out (float), anywhere, also half outside."""
    h, w = rgba.shape[:2]
    x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, out.shape[1]), min(y + h, out.shape[0])
    if x1 <= x0 or y1 <= y0:
        return
    part = rgba[y0 - y:y1 - y, x0 - x:x1 - x].astype(np.float32)
    colour = part[..., :3] if haze is None else part[..., :3] + (haze - part[..., :3]) * much
    here = out[y0:y1, x0:x1]
    here += (colour - here) * (part[..., 3:] / 255)


WALL = 0.505                               # here stands an upright edge, in shares of the width
HILLS = ((-0.02, 0), (0.10, -14), (0.20, 26), (0.292, 40), (0.324, -122), (0.42, -128), (WALL - 0.004, -92), (WALL + 0.0035, 60), (0.60, 66), (0.70, 30), (0.80, 38), (0.90, -8), (1.02, 0))


def edge_line(wide, y, k):
    """The ground of the sample: hills, a steep place, an upright edge, a hollow, as one line without a corner. Points one px apart."""
    p = np.array([(u * wide, y + h * k) for u, h in HILLS])
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    line = np.stack([np.interp(np.arange(0, s[-1], 0.25), s, p[:, i]) for i in (0, 1)], 1).astype(np.float32)

    def round_(r):
        return pic_key.blur(np.pad(line, ((r, r), (0, 0)), mode="edge")[:, None], r // 2)[r:-r, 0]

    near = np.exp(-(np.maximum(np.abs(line[:, 0] - WALL * wide) - 20 * k, 0) / (90 * k)) ** 2)[:, None]
    way = round_(int(52 * k) * 4) * (1 - near) + round_(max(2, int(20 * k)) * 4) * near          # round knees on the hills, the upright edge a little sharper
    rng, n = np.random.default_rng(4), len(way)
    torn = sum(np.interp(np.arange(n), np.arange(0, n + cell, cell), rng.normal(0, much, len(np.arange(0, n + cell, cell)))) for cell, much in ((int(300 * k), 4.5 * k), (int(130 * k), 2.0 * k)))
    run = np.gradient(way, axis=0)
    way = way + pic_key.blur(torn[:, None].astype(np.float32), max(1, int(30 * k))) * np.stack([run[:, 1], -run[:, 0]], 1) * 4 * (0.4 + near)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(way, axis=0).T))]
    return np.stack([np.interp(np.arange(0, s[-1], 1.0), s, way[:, i]) for i in (0, 1)], 1)


def _tops(way, wide):
    """For each column the highest point of the ground."""
    x, top = np.rint(way[:, 0]).astype(int), np.full(wide, np.inf)
    there = (x >= 0) & (x < wide)
    np.minimum.at(top, x[there], way[there, 1])
    has = np.isfinite(top)
    return np.interp(np.arange(wide), np.nonzero(has)[0], top[has])


def _out(way):
    """The side of the air, for each point: across the way, of length 1."""
    run = np.gradient(way, axis=0)
    run /= np.maximum(np.hypot(*run.T), 1e-6)[:, None]
    return np.stack([run[:, 1], -run[:, 0]], 1)


def room(way, deep):
    """How many px one can go inwards from each point before another part of the way is nearer, or, below a hollow, before the strip is pulled out to twice its length: there it has to be gone."""
    out, free = _out(way), np.full(len(way), float(deep))
    for d in np.arange(deep, 0, -max(2, deep // 16)):
        at = way - out * d
        for i in range(0, len(way), 256):
            a, b = max(0, i - 2 * deep), i + 256 + 2 * deep
            off = (at[i:i + 256, None] - way[None, a:b:3])
            free[i:i + 256][np.sqrt((off ** 2).sum(2).min(1)) < d - 0.06 * d - 1] = d
    n = max(4, deep // 9)
    turn = np.unwrap(np.arctan2(out[:, 1], out[:, 0]))
    turn = np.pad(turn, n, mode="edge")
    free = np.minimum(free, 1.1 / np.maximum((turn[:-2 * n] - turn[2 * n:]) / (2 * n), 1e-4))
    n = max(4, deep // 4)
    free = np.pad(free, 2 * n, mode="edge")
    least = np.min([free[i:len(free) - 2 * n + i] for i in range(0, 2 * n + 1, 3)], 0)                # no sudden end beside it
    return np.convolve(least, np.ones(2 * n + 1) / (2 * n + 1), "valid")


def lit(out, light):
    """What a face that looks to `out` makes of its colours: level ground stays as it is, to the light a little brighter and warmer, away from it dark and cool."""
    way = np.array(light["from"], float) / max(1e-6, float(np.hypot(*light["from"])))
    t = (out * way).sum(1) - (np.array([0, -1.0]) * way).sum()
    shade = np.array([int(light["shade"][i:i + 2], 16) for i in (0, 2, 4)], float)
    cool = 0.42 + 0.30 * shade / shade.max()
    return 1 + np.clip(t, 0, 1)[:, None] * [0.16, 0.12, 0.04] - np.clip(-t, 0, 1)[:, None] * (1 - cool)


def _ground(out, pack, way, scale, k, crisp):
    strips = {n: _small(pack.pictures[f], scale) for n, f in pack.json["ground"].items() if n != "lip_px"}
    lip = pack.json["ground"]["lip_px"] * scale
    high, wide = out.shape[:2]
    f, m = strips["fill"], 1 if crisp else 3
    tile = np.tile(f, (high // f.shape[0] + 2, wide // f.shape[1] + 2, 1))[:high, :wide]
    body_ = Image.new("L", (wide * m, high * m))
    line = [(-9 * m, high * m + 9)] + [((x + 0.5) * m, (y + 0.5) * m) for x, y in way] + [(wide * m + 9, high * m + 9)]
    ImageDraw.Draw(body_).polygon(line, fill=255)
    _lay(out, np.dstack([tile[..., :3], np.asarray(body_.resize((wide, high), Image.BOX))]), 0, 0)
    _along(out, strips, way, lip, k, crisp, pack.json["light"])


def _along(out, strips, way, lip, k, crisp, light):
    """The strips along the way, block by block: for every px the nearest point of the way says which part of the strip lies there."""
    high, wide = out.shape[:2]
    run = np.gradient(way, axis=0)
    turn = np.degrees(np.abs(np.arctan2(run[:, 1], run[:, 0])))
    n = int(24 * k) * 2 + 1
    soft = lambda on: np.convolve(np.pad(on.astype(np.float32), n, mode="edge"), np.ones(n) / n, "same")[n:-n]
    share = {"side": soft(turn >= 62), "steep": soft((turn >= 32) & (turn < 62)), "top": soft(turn < 32)}
    deep = max(s.shape[0] for name, s in strips.items() if name != "fill") - lip
    free, shine = room(way, int(deep)), lit(_out(way), light).astype(np.float32)
    shine = pic_key.blur(np.pad(shine, ((n, n), (0, 0)), mode="edge")[:, None], n // 3)[n:-n, 0]
    for by in range(max(0, int(way[:, 1].min() - lip) - 2), high, 48):
        for bx in range(0, wide, 48):
            near = np.nonzero((np.abs(way[:, 0] - bx - 24) < deep + 26) & (np.abs(way[:, 1] - by - 24) < deep + 26))[0][::2]
            if not len(near):
                continue
            y, x = np.mgrid[by:min(by + 48, high), bx:min(bx + 48, wide)]
            far = (x[..., None] - way[near, 0]) ** 2 + (y[..., None] - way[near, 1]) ** 2
            i = far.argmin(2)
            s = near[i]
            inside = np.sign(run[s, 0] * (y - way[s, 1]) - run[s, 1] * (x - way[s, 0]))
            v = np.sqrt(np.take_along_axis(far, i[..., None], 2)[..., 0]) * inside + lip
            along = s + (x - way[s, 0]) * run[s, 0] + (y - way[s, 1]) * run[s, 1]
            gone = np.where(free[s] < deep - 1, np.clip((free[s] + lip - v) / (0.45 * free[s] + 6 * k), 0, 1), 1)
            for name in ("steep", "side", "top"):
                m = strips[name]
                a = np.where((v >= 0) & (v < m.shape[0]), 1.0, 0.0) * gone * np.clip(share[name][s] * 2.2 - 0.3 + (s * 7919 % 13) * 0.02, 0, 1)
                a = np.rint(a) if crisp else a
                if a.any():
                    px = _between(m, along, v, crisp)
                    here = out[y[0, 0]:y[-1, 0] + 1, x[0, 0]:x[0, -1] + 1]
                    colour = px[..., :3] if crisp else np.minimum(px[..., :3] * (1 + (shine[s] - 1) * np.clip(1.4 - (v - lip) / (90 * k), 0, 1)[..., None]), 255)
                    here += (colour - here) * (px[..., 3:] / 255 * a[..., None])


def _between(m, x, y, crisp):
    """The picture m between its px; it goes on sideways for ever."""
    if crisp:
        return m[np.clip(np.rint(y).astype(int), 0, m.shape[0] - 1), np.rint(x).astype(int) % m.shape[1]].astype(np.float32)
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    u, v = (x - x0)[..., None], (y - y0)[..., None]
    at = lambda i, j: m[np.clip(y0 + j, 0, m.shape[0] - 1), (x0 + i) % m.shape[1]].astype(np.float32)
    return (at(0, 0) * (1 - u) + at(1, 0) * u) * (1 - v) + (at(0, 1) * (1 - u) + at(1, 1) * u) * v


def body(k, side):
    """Somebody to see how large everything is: 240 px tall, dark, in a short cloak, with the light on one side. Looks to the right."""
    h = int(240 * k)
    m = 4 * h
    im = Image.new("L", (m // 2 + m // 4, m))
    d = ImageDraw.Draw(im)
    p = lambda pts: [(x * m, y * m) for x, y in _curved(pts)]
    d.polygon(p([(0.335, 0.52), (0.45, 0.50), (0.475, 0.62), (0.47, 0.74), (0.505, 0.94), (0.56, 0.975), (0.56, 1.0), (0.445, 1.0), (0.425, 0.86), (0.395, 0.74), (0.37, 0.64)]), fill=255)       # the front leg
    d.polygon(p([(0.30, 0.52), (0.42, 0.52), (0.385, 0.68), (0.325, 0.80), (0.262, 0.945), (0.30, 0.985), (0.29, 1.0), (0.185, 0.985), (0.20, 0.94), (0.245, 0.80), (0.285, 0.68)]), fill=255)        # the back one
    d.polygon(p([(0.33, 0.165), (0.42, 0.165), (0.468, 0.225), (0.475, 0.34), (0.455, 0.46), (0.475, 0.60), (0.38, 0.625), (0.29, 0.61), (0.31, 0.45), (0.295, 0.32), (0.30, 0.215)]), fill=255)     # the coat
    d.polygon(p([(0.345, 0.17), (0.30, 0.20), (0.235, 0.36), (0.16, 0.50), (0.105, 0.60), (0.17, 0.585), (0.20, 0.635), (0.26, 0.585), (0.31, 0.60), (0.34, 0.40)]), fill=255)                         # the cloak behind
    d.polygon(p([(0.43, 0.215), (0.475, 0.27), (0.495, 0.37), (0.555, 0.435), (0.575, 0.465), (0.545, 0.475), (0.475, 0.425), (0.435, 0.35)]), fill=255)                                               # an arm
    d.polygon(p([(0.355, 0.03), (0.42, 0.005), (0.465, 0.035), (0.47, 0.075), (0.485, 0.095), (0.468, 0.105), (0.465, 0.135), (0.43, 0.15), (0.425, 0.18), (0.355, 0.18), (0.345, 0.12), (0.325, 0.10), (0.335, 0.06)]), fill=255)
    a = np.asarray(im.resize((im.width // 4, h), Image.LANCZOS), np.float32) / 255
    rim = np.clip(a - np.roll(np.roll(a, max(1, round(h / 90)) * (1 if side == "left" else -1), 1), max(1, round(h / 140)), 0), 0, 1)
    return a, rim


def _curved(pts, n=8):
    """A closed line that goes softly through all points."""
    p = np.asarray(pts, float)
    t = np.linspace(0, 1, n, endpoint=False)[None, :, None]
    a, b, c, d = (np.roll(p, s, 0)[:, None] for s in (1, 0, -1, -2))
    return [tuple(v) for v in (0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3)).reshape(-1, 2)]


def seats(props, wide, k):
    """Where the things of the sample stand: [(x, thing, how large)], small ones last. A tall one stands there once; when there are few, the low ones come a second time, half the way further on and of another size."""
    if not props:
        return []
    by_size = sorted(props, key=lambda p: -p["box"][3])
    half = len(by_size) // 2
    tall, low = by_size[:half], by_size[half:]
    if len(by_size) >= 12:
        parts = [(tall[1::2], low[::2], 1.0), (tall[::2], low[1::2], 1.0)]
    else:
        parts = [(tall[::2], low, 1.0), (tall[1::2], low, 0.8)]
    rng, out = np.random.default_rng(5), []
    for n, (big, small, size) in enumerate(parts):
        row = [(p, size) for p in small]
        for i, p in enumerate(big):                                            # the tall ones between the low ones
            row.insert(min(len(row), 1 + i * (len(small) // max(1, len(big)) + 1)), (p, 1.0))
        for i, (p, size_) in enumerate(row):
            x = (n + (i + 0.5 + rng.uniform(-0.2, 0.2)) / len(row)) * 0.5 * wide
            x += next((130 * k * (1 if x > e * wide else -1) for e in (0.311, WALL) if abs(x - e * wide) < 130 * k), 0)      # not on the steep places
            out.append((float(np.clip(x, 0, wide - 1)), p, size_))
    return sorted(out, key=lambda s: -s[1]["box"][3])


def look(pack, scale=0.5):
    js = pack.json
    wide, high = (int(v * scale) for v in js["size"])
    out = np.zeros((high, wide, 3), np.float32)
    colour = lambda c: np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
    haze, done = colour(js["haze"]), False
    k = high / 1080                                                            # what a px of the place is in this picture
    crisp = js["size"][1] < 540                                                # pixel art: nothing between two colours
    way = edge_line(wide, high * plc_order.GROUND + 14 * k, k)

    def stage():
        if js["ground"]:
            top = _tops(way, wide)
            there = seats(js["props"], wide, k)
            for x, p, size in there:
                x0, y0, w, h = p["box"]
                size = scale if crisp else scale * size
                im = _small(pack.pictures[p["file"]][y0:y0 + h, x0:x0 + w], size)
                _lay(out, im, int(x - p["foot"][0] * size), int(top[int(x)] + 5 * k - p["foot"][1] * size))
            side = "left" if js["light"]["from"][0] < 0 else "right"
            a, rim = body(k, side)
            a, rim = (np.float32(a > 0.5), np.float32(rim > 0.6)) if crisp else (a, rim)
            for u in (0.135, 0.455, 0.835):                                    # where nothing stands behind him, near the middle of each screen
                hides = lambda x: sum(max(0, 130 * k - abs(at - x - a.shape[1] / 2)) for at, _, _ in there) + abs(x - u * wide) * 0.05
                x = min((int(u * wide + d * k) for d in range(-280, 281, 20)), key=hides)
                y = int(top[x + a.shape[1] // 2] - a.shape[0] + 3 * k)
                rgb = colour("20233a")[None, None] + (colour(js["light"]["colour"]) - colour("20233a")) * rim[..., None] * 0.9
                _lay(out, np.dstack([rgb, a * 255]), x, y)
            _ground(out, pack, way, scale, k, crisp)

    for l in js["layers"]:
        if l["depth"] >= 1 and not done:
            stage()
            done = True
        x, i = 0, 0
        pics = [_small(pack.pictures[f], scale) for f in l["files"]]
        while x < wide:
            _lay(out, pics[i % len(pics)], x, int(round(l["y"] * scale)), haze, l.get("haze", 0.0))
            x, i = x + pics[i % len(pics)].shape[1], i + 1
    if not done:
        stage()
    return Image.fromarray(np.uint8(np.clip(out + 0.5, 0, 255)))


def old_way(raws, scale=0.5):
    """raws: the pictures as they came, back to front, on their ground colour, already keyed."""
    wide, high = int(plc_order.VIEW[0] * 3 * scale), int(plc_order.VIEW[1] * scale)
    out = np.zeros((high, wide, 3), np.float32)
    for rgba in raws:
        im = _small(rgba, scale)
        for x in range(0, wide, im.shape[1]):
            _lay(out, im, x, 0)
    return Image.fromarray(np.uint8(np.clip(out + 0.5, 0, 255)))

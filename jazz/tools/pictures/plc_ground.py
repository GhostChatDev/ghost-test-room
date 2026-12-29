"""The ground: from one picture with four bands come four strips that go on for ever, and the inside that fills everything below.

    g = strips(rgba)            g.pictures {"top", "side", "steep": strips, "fill": a tile}, g.lip (px: so far under the upper rim of a strip lies the line one stands on), g.told

A strip is laid along the edge of the ground: its rim outside, its lower part melts into the fill. All three have the line at the same height, so a kit can go from one to the next.
"""
from types import SimpleNamespace

import numpy as np

import pic_key
import plc_order
import plc_seam

TILE = 1024                                 # px of the fill, both ways
DEEP = 200                                  # px of a strip below the line at most
LIP = 56                                    # px above it at most


def bands(rgba):
    """[(first row, last row)] of what goes from the left to the right border."""
    full = (rgba[..., 3] > 128).mean(1) > 0.55
    run = np.diff(np.pad(full, 1).astype(np.int8))
    return [(int(a), int(b)) for a, b in zip(np.nonzero(run == 1)[0], np.nonzero(run == -1)[0]) if b - a > rgba.shape[0] * 0.045]


def missing(found):
    """What to tell when there are not four bands."""
    return [] if len(found) == 4 else [(2, "I find %d bands of ground, there should be 4. Ask: \"exactly four level bands from border to border, with a wide empty gap of the background colour between them\"" % len(found))]


def _level(rgba):
    """The edge of a band made straight: only its large waves are taken out. Answers (rgba, the row of the edge)."""
    there = rgba[..., 3] > 128
    solid = there & np.roll(there, -6, 0) & np.roll(there, -12, 0)                 # blades of grass are thin, the ground is not
    edge = np.where(solid.any(0), solid.argmax(0), 0).astype(np.float32)
    n = max(8, len(edge) // 14)
    slow = np.array([np.median(edge[max(0, i - n):i + n]) for i in range(0, len(edge), 8)], np.float32)
    slow = np.interp(np.arange(len(edge)), np.arange(len(slow)) * 8, pic_key.blur(slow[:, None], 6)[:, 0])
    line = int(round(float(np.median(slow))))
    by = np.rint(line - slow).astype(int)
    rows = np.clip(np.arange(len(rgba))[:, None] - by[None], 0, len(rgba) - 1)
    out = rgba[rows, np.arange(rgba.shape[1])[None]]
    full = (out[..., 3] > 128).mean(1)
    return out, int(np.argmax(full > 0.90)) if (full > 0.90).any() else line


def _strip(rgba, band, room, lip):
    """One band: from as far above it as there is room, to its lower end."""
    y0 = max(0, band[0] - room)
    part, line = _level(rgba[y0:band[1]])
    up = np.zeros((max(0, lip - line), part.shape[1], 4), np.uint8)
    part = np.concatenate([up, part[max(0, line - lip):]])[:lip + DEEP]
    return pic_key.bleed(part)


def _melted(strip, lip, fill, rng):
    """Downwards the strip takes the colour of the fill, then it runs out: not along a line but in lumps, as the paint has them."""
    wide = strip.shape[1]
    round_ = np.arange(-120, wide + 120) % wide                                    # it goes on for ever, so must every blur
    strip = strip[:, round_]
    h, w = strip.shape[:2]
    u = np.clip((np.arange(h) - lip) / max(1, h - lip), 0, 1)[:, None]
    px = plc_seam.lab(strip[..., :3])
    low = pic_key.blur(px, 40)
    much = np.clip((u - 0.25) / 0.6, 0, 1) ** 1.5
    px = px + (plc_seam.lab(fill[::8, ::8, :3]).reshape(-1, 3).mean(0) - low) * much[..., None]
    lump = pic_key.blur(rng.random((h, wide, 1)).astype(np.float32)[:, round_], 9)[..., 0]
    lump = (lump - lump.mean()) / max(lump.std(), 1e-6) * 0.09 + (px[..., 0] - low[..., 0]) * 1.2
    a = np.clip((1.0 - u - 0.10 + lump * np.clip(4 * u, 0, 1)) / 0.32, 0, 1)
    a = a * a * (3 - 2 * a) * np.clip((1 - u) / 0.08, 0, 1)
    return np.dstack([np.uint8(np.clip(np.rint(plc_seam.unlab(px)), 0, 255)), np.uint8(strip[..., 3] * a)])[:, 120:-120]


def quilt(rgb, size, rng, patch=168, lap=48):
    """A large calm area sewn from pieces of a small one: each new piece is the one of twelve that fits best, cut in along the cheapest line."""
    h, w = rgb.shape[:2]
    patch = min(patch, h, w)
    lap = min(lap, patch // 3)
    hue = plc_seam.lab(rgb)
    n = int(np.ceil((size - lap) / (patch - lap)))
    out, seen = np.zeros((n * (patch - lap) + lap,) * 2 + (3,), np.float32), np.zeros((n * (patch - lap) + lap,) * 2 + (3,), np.float32)
    for j in range(n):
        for i in range(n):
            y, x = j * (patch - lap), i * (patch - lap)
            s = np.s_[y:y + patch, x:x + patch]
            picks = [(int(rng.integers(0, h - patch + 1)), int(rng.integers(0, w - patch + 1))) for _ in range(12)]

            def off(p):
                new = hue[p[0]:p[0] + patch, p[1]:p[1] + patch]
                return (((new - seen[s]) ** 2)[:, :lap].sum() if i else 0) + (((new - seen[s]) ** 2)[:lap].sum() if j else 0)

            a, c = min(picks, key=off)
            new, tone = rgb[a:a + patch, c:c + patch].astype(np.float32), hue[a:a + patch, c:c + patch]
            m, e = np.ones((patch, patch), np.float32), ((tone - seen[s]) ** 2).sum(2)
            rim = np.where(np.minimum(np.arange(lap), lap - 1 - np.arange(lap)) < 8, 9, 0)[None].astype(np.float32)      # not along the end of a piece
            if i:
                m = np.minimum(m, np.clip((np.arange(patch)[None] - plc_seam.cheapest(e[:, :lap] + rim)[0][:, None]) / 14 + 0.5, 0, 1))
            if j:
                m = np.minimum(m, np.clip((np.arange(patch)[:, None] - plc_seam.cheapest(e[:lap].T + rim)[0][None]) / 14 + 0.5, 0, 1))
            out[s] += (new - out[s]) * m[..., None]
            seen[s] += (tone - seen[s]) * m[..., None]
    return np.uint8(np.clip(np.rint(out[:size, :size]), 0, 255))


def _fill(rgba, rng):
    """The inside of the ground: no blot that would be seen again, calm, endless to all sides."""
    m = rgba.shape[0] // 14
    px = plc_seam.lab(rgba[m:-m, :, :3])
    low = pic_key.blur(px, 60)
    px = px - (low - px.reshape(-1, 3).mean(0)) * 0.85
    calm = min(1.0, 0.045 / max(float(px[..., 0].std()), 1e-3))
    px = px.reshape(-1, 3).mean(0) + (px - px.reshape(-1, 3).mean(0)) * calm
    rgb = np.uint8(np.clip(np.rint(plc_seam.unlab(px)), 0, 255))
    lap = TILE // 8
    tile = quilt(rgb, TILE + lap, rng)
    tile = np.dstack([tile, np.full(tile.shape[:2], 255, np.uint8)])
    for _ in range(2):
        tile = plc_seam.endless(tile, (lap / (TILE + lap) + 1e-4,)).rgba.transpose(1, 0, 2)
    return tile, calm


def strips(rgba, seed=3):
    rng, told = np.random.default_rng(seed), []
    found = bands(rgba)
    names = plc_order.BANDS
    told += missing(found)
    if not found:
        return SimpleNamespace(pictures={}, lip=0, told=told)
    where = dict(zip(names, found[:4])) if len(found) >= 4 else {n: found[min(i, len(found) - 1)] for n, i in zip(names, ((0, 1, 2, 2) if len(found) == 3 else (0, len(found) - 1, len(found) - 1, len(found) - 1)))}
    gap = min([b[0] - a[1] for a, b in zip(found, found[1:])] + [found[0][0], 2 * LIP])
    lip = 0
    for n in ("top", "side", "steep"):                                             # the highest blades that are more than one or two
        y0 = max(0, where[n][0] - int(gap * 0.8))
        part, line = _level(rgba[y0:where[n][1]])
        lip = max(lip, line - int(np.argmax((part[..., 3] > 128).mean(1) > 0.015)))
    lip = int(np.clip(lip + 2, 6, LIP))
    f = where["fill"]
    if len(found) < 3:                                                             # no plain band: the lower half of what there is
        f = (f[0] + (f[1] - f[0]) // 2, f[1])
    fill, calm = _fill(rgba[f[0]:f[1]], rng)
    if calm < 0.6:
        told.append((0, "the plain ground was lively, I calmed it, or one would see that it repeats. Ask: \"band 3 dark, even, nothing that catches the eye\""))
    out = {"fill": fill}
    for n in ("top", "side", "steep"):
        c = plc_seam.endless(_strip(rgba, where[n], int(gap * 0.8), lip))
        if c.step > 1.6:
            told.append((1, "%s: its ends do not fit, the join can be seen (%.1f). Ask: \"the left and the right end of each band look alike\"" % (n, c.step)))
        out[n] = _melted(c.rgba, lip, fill, rng)
    return SimpleNamespace(pictures=out, lip=lip, told=told)

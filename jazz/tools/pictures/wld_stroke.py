"""The bristle brush of the painted worlds: it paints a picture again with strokes, large ones first, small ones only where the picture needs them.
"""
import math

import numpy as np
from scipy import ndimage

import wld_brush as b


ANGLES = 24
_stamps = {}


def _stamp(r):
    """Strokes of a bristle brush, r px half wide, in all directions: (cover, thickness of the paint)."""
    if r in _stamps:
        return _stamps[r]
    rng = np.random.default_rng(1000 + r)
    n = int(r * 3.4) * 2 + 1
    x, y = b.grid((n, n))
    x, y = (x - n // 2) / r, (y - n // 2) / r
    out = []
    for i in range(ANGLES):
        row = []
        for _ in range(4):
            a = math.pi * i / ANGLES
            bend = rng.normal(0, 0.10)
            u, v = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
            v = v + bend * u * u
            hair = rng.random(64).astype(np.float32)
            hair = np.convolve(np.pad(hair, 1, mode="wrap"), [0.25, 0.5, 0.25], "valid")
            bristle = np.interp(v * 16 + 32, np.arange(64), hair)                 # one height for each hair
            start, end = -2.1 + 0.5 * bristle, 2.0 - 1.1 * np.interp(v * 16 + 32, np.arange(64), hair[::-1])
            cover = np.clip((1.02 - np.abs(v)) * r * 0.55, 0, 1) * np.clip((u - start) * r * 0.5, 0, 1) * np.clip((end - u) * r * 0.3 + 0.2, 0, 1)
            row.append(((cover * (0.62 + 0.38 * bristle)).astype(np.float32), ((bristle - 0.5) * cover).astype(np.float32)))
        out.append(row)
    _stamps[r] = out
    return out


def brushed(pic, flow, rng, sizes=(26, 13, 7), strong=0.9, jitter=0.012, relief=0.05, where=None, fine=0.035, dense=1.0, loop=False, turn_by=0.16):
    """The picture painted again. Large strokes everywhere, smaller ones only where the picture needs them: that is what keeps calm places calm.
    where: strokes are set only there. fine: how far off (0..1) the paint may be before a smaller stroke mends it. turn_by: how much a stroke may
    stray from the flow, in radians. Any number of channels."""
    rim = sizes[0] * 4 if loop else 0
    if loop:
        pic = np.pad(pic, ((0, 0), (rim, rim), (0, 0)), mode="wrap")
        flow = np.pad(flow, ((0, 0), (rim, rim)), mode="wrap") if np.ndim(flow) else flow
        where = np.pad(where, ((0, 0), (rim, rim)), mode="wrap") if where is not None else None
    high, wide, deep = pic.shape
    out = b.blur(pic, sizes[0] * 0.8)
    for level, r in enumerate(sizes):
        aim = b.blur(pic, max(0.6, r * 0.35))
        step = r * (1.05 if level else 0.9) / dense
        gx, gy = np.meshgrid(np.arange(step / 2, wide, step), np.arange(step / 2, high, step))
        px, py = (np.clip(g.ravel() + rng.uniform(-0.6, 0.6, g.size) * step, 0, m - 1).astype(int) for g, m in ((gx, wide), (gy, high)))
        if where is not None:
            keep = where[py, px]
            px, py = px[keep], py[keep]
        if level:
            off = b.blur(np.abs(out - aim).max(2), max(1, r / 2))
            keep = off[py, px] > fine * rng.uniform(0.6, 1.4, len(px))
            px, py = px[keep], py[keep]
        order = rng.permutation(len(px))
        px, py = px[order], py[order]
        colour = aim[py, px] + rng.normal(0, jitter, (len(px), 1)).astype(np.float32) + rng.normal(0, jitter * 0.5, (len(px), deep)).astype(np.float32)
        way = np.asarray(flow, np.float32)
        way = (way[py, px] if way.ndim else np.full(len(px), way)) + rng.normal(0, turn_by, len(px))
        turn = np.rint(way / math.pi * ANGLES).astype(int) % ANGLES
        kind = rng.integers(0, 4, len(px))
        stamps, half = _stamp(r), int(r * 3.4)
        for x, y, c, t, k in zip(px.tolist(), py.tolist(), colour, turn.tolist(), kind.tolist()):
            cover, thick = stamps[t][k]
            x0, y0, x1, y1 = max(x - half, 0), max(y - half, 0), min(x + half + 1, wide), min(y + half + 1, high)
            s = np.s_[y0 - y + half:y1 - y + half, x0 - x + half:x1 - x + half]
            here = out[y0:y1, x0:x1]
            here += (c + relief * thick[s][..., None] - here) * (cover[s] * strong)[..., None]
    out = np.clip(out, 0, 1)
    return _seamed(out, rim) if loop else out


def _seamed(a, rim):
    """Cuts the rims off again; at the right end the picture goes over softly into what lies left of its left end."""
    w = a.shape[1] - 2 * rim
    out = a[:, rim:rim + w].copy()
    t = np.linspace(0, 1, rim, dtype=np.float32)[None, :, None]
    t = t * t * (3 - 2 * t)
    out[:, w - rim:] = out[:, w - rim:] * (1 - t) + a[:, :rim] * t
    return out


def flow_of(gray, r=8, rest=0.0, loop=False):
    """The way strokes should run: along the edges of the picture, not across them; where nothing is, in the direction `rest`."""
    g = b.blur(gray, r, loop)
    gy, gx = np.gradient(g)
    xx, yy, xy = (b.blur(v, r * 2, loop) for v in (gx * gx, gy * gy, gx * gy))
    base = float(np.percentile(xx + yy, 60)) + 1e-9
    xx, yy, xy = xx - base * 0.6 * math.cos(2 * rest) / 2, yy + base * 0.6 * math.cos(2 * rest) / 2, xy - base * 0.6 * math.sin(2 * rest) / 2
    return 0.5 * np.arctan2(2 * xy, xx - yy) + math.pi / 2


def gray(pic):
    """How light a picture looks with its light: what strokes follow."""
    return pic[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32) * (0.45 + 0.75 * pic[..., 3])


def finish(pic, rng, sizes=(9, 5, 3), fine=0.022, rest=0.15, jitter=0.010, strong=0.86, soft=False, loop=False, r=4, turn_by=0.16):
    """The last pass over a cut-out thing. soft: also its outline is painted (for what is far away), else the outline stays as sharp as it was drawn.
    What has a grain (boards, straw) wants r=1.5, or the brush does not see the grain, goes across it and leaves a ripple."""
    a = pic[..., 4]
    base = pic.copy()
    base[..., :4] = b.fill(pic[..., :4], a > 0.45)
    where = ndimage.maximum_filter(a, 2 * sizes[0] + 1) > 0.02
    flow = flow_of(gray(base) * (0.4 + 0.6 * a) if soft else gray(base), r, rest, loop)
    out = brushed(base if soft else base[..., :4], flow, rng, sizes, strong, jitter, 0.03, where, fine, loop=loop, turn_by=turn_by)
    if not soft:
        out = np.concatenate([out, a[..., None]], -1)
    else:
        out[..., 4] = np.clip((out[..., 4] - 0.06) / 0.88, 0, 1)
    return out

"""The join: two pictures of a place, or the two ends of one, become one picture without a line.

    c = join(a, b)          a goes on into b. RGBA, uint8, equally high. c.rgba, c.line (x of the cut in each row), c.shift (px that b was moved down),
                            c.step (how visible the join is now, in usual steps from a column to its neighbour; an edge that one of the pictures had there itself is none)
    c = endless(a)          the right end goes on into the left end: the picture can stand beside itself for ever
    step(rgba, x)           how visible a line is: the step across it, in usual steps from a column to its neighbour. x: one number or one for each row
    fits(a, b)              the same for two ends as they come, without any work

How: both ends lie over each other for a sixth of the width. They are bent up or down till their crests meet (the bend runs out softly over half the
picture), the light of both is levelled (only its large soft part), and then the cheapest way from top to bottom is looked for: the line on which the two
pictures differ least. It goes through gaps and round things. 8 px are blended along it. No model, only numpy.
"""
from types import SimpleNamespace

import numpy as np

import pic_key

M1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929], [0.2119034982, 0.6806995451, 0.1073969566], [0.0883024619, 0.2817188376, 0.6299787005]], np.float32)
M2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468], [1.9779984951, -2.4285922050, 0.4505937099], [0.0259040371, 0.7827717662, -0.8086757660]], np.float32)
N1, N2 = np.linalg.inv(M1).astype(np.float32), np.linalg.inv(M2).astype(np.float32)
_TABLE = np.arange(256, dtype=np.float32) / 255
_TABLE = np.where(_TABLE <= 0.04045, _TABLE / 12.92, ((_TABLE + 0.055) / 1.055) ** 2.4).astype(np.float32)
LAPS = (1 / 6, 1 / 4, 1 / 3)            # shares of the width that lie over each other; the wider ones only when the first is no good
BEND = 0.09                             # at most so much of the height is bent
BLEND = 8                               # px


def lab(rgb):
    """OKLab of sRGB 0..255 (uint8 or float): light 0..1, green to red, blue to yellow."""
    a = _TABLE[rgb] if rgb.dtype == np.uint8 else np.interp(rgb, np.arange(256), _TABLE).astype(np.float32)
    return np.cbrt(a @ M1.T) @ M2.T


def unlab(oklab):
    a = np.clip((oklab @ N2.T) ** 3 @ N1.T, 0, 1)
    return (np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055) * 255).astype(np.float32)


def seen(rgba):
    """What counts for a difference: the colour as far as it is there, and the cover itself."""
    a = rgba[..., 3:].astype(np.float32) / 255
    return np.concatenate([lab(rgba[..., :3]) * a, a * 0.5], 2)


def _steps(rgba):
    """The step from each px to its right neighbour, the picture taken as a ring: [:, x] is the step from x - 1 to x."""
    s = seen(rgba)
    return np.linalg.norm(s - np.roll(s, 1, 1), axis=2)


def step(rgba, x):
    """How visible the line at x is (one number, or one for each row). About 1: like everywhere. A picture stuck to a copy of itself: 3 to 10."""
    d = _steps(rgba)
    rows, line = np.arange(len(d)), np.broadcast_to(np.asarray(x), len(d)).astype(int)
    return float(max(d[rows, (line + k) % d.shape[1]].mean() for k in range(-5, 6)) / max(d.mean(), 1e-6))


def _left(p, q, seam, line, usual):
    """What of the join can still be seen: only steps that neither of the two pictures has in that place."""
    own, new = np.maximum(_steps(p), _steps(q)), _steps(seam)
    d = np.where(new > own * 1.15 + usual, new, np.minimum(new, usual))[:, 1:]
    rows = np.arange(len(d))
    return float(max(d[rows, np.clip(line - 1 + k, 0, d.shape[1] - 1)].mean() for k in range(-5, 6)) / usual)


def fits(a, b):
    n = min(40, a.shape[1], b.shape[1])
    d = np.linalg.norm(seen(a[:, -1:]) - seen(b[:, :1]), axis=2).mean()
    usual = np.mean([np.linalg.norm(np.diff(seen(p), axis=1), axis=2).mean() for p in (a[:, -n * 8:], b[:, :n * 8])])
    return float(d / max(usual, 1e-6))


def cheapest(cost):
    """The cheapest way from the top to the bottom, at most one px aside in each row: (x of each row, mean cost)."""
    h, w = cost.shape
    total, best = cost.copy(), np.zeros(h, int)
    for y in range(1, h):
        up = np.pad(total[y - 1], 1, constant_values=np.inf)
        total[y] += np.minimum(np.minimum(up[:-2], up[1:-1]), up[2:])
    best[-1] = int(total[-1].argmin())
    for y in range(h - 2, -1, -1):
        lo = max(0, best[y + 1] - 1)
        best[y] = lo + int(total[y, lo:best[y + 1] + 2].argmin())
    return best, float(total[-1].min() / h)


def _small(rgba, k):
    h, w = rgba.shape[0] // k * k, rgba.shape[1] // k * k
    s = seen(rgba[:h, :w])
    return s.reshape(h // k, k, w // k, k, 4).mean((1, 3))


def _down(a, d):
    """d rows lower; what comes in from outside is the first or last row."""
    return a[np.clip(np.arange(len(a)) - d, 0, len(a) - 1)]


def meet(a, b, lap):
    """How far b has to go down so that the two ends meet best. Looked for on a quarter of the size.
    A difference of light that goes through the whole row does not count: levelled() takes it away."""
    k = 4 if a.shape[0] > 300 else 1
    p, q = _small(a[:, -lap:], k), _small(b[:, :lap], k)
    most, r = int(p.shape[0] * BEND), max(2, p.shape[0] // 24)

    def cost(d):
        low = _down(q, d)
        there = (np.minimum(p[..., 3], low[..., 3]) > 0.4).astype(np.float32)
        light = pic_key.blur(((low - p) * there[..., None]).sum(1)[:, None], r) / np.maximum(pic_key.blur(there.sum(1)[:, None, None], r), 1e-3)
        light[..., 3] = 0
        return cheapest(((low - p - light * there[..., None]) ** 2).sum(2))[1] * (1 + 0.6 * abs(d) / max(most, 1)) + 4e-6 * abs(d)

    found = min(sorted(range(-most, most + 1, 3), key=abs), key=cost)
    found = min(range(found - 2, found + 3), key=cost)
    return found * k


def bent(rgba, left, right):
    """The columns moved down, by `left` px at the left end and by `right` px at the right end; in the middle nothing moves."""
    if not left and not right:
        return rgba
    h, w = rgba.shape[:2]
    u = np.linspace(0, 1, w)
    ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
    by = left * ease(1 - u / 0.5) + right * ease((u - 0.5) / 0.5)
    y = np.arange(h)[:, None] - by[None]
    low = np.floor(y).astype(int)
    t = (y - low)[..., None].astype(np.float32)
    x = np.arange(w)[None]
    pre = rgba.astype(np.float32)
    pre[..., :3] *= pre[..., 3:] / 255
    out = pre[np.clip(low, 0, h - 1), x] * (1 - t) + pre[np.clip(low + 1, 0, h - 1), x] * t
    return plain(out)


def plain(pre):
    """From colour times cover back to colour and cover, 8 bit."""
    a = pre[..., 3:]
    out = np.concatenate([np.where(a > 1, pre[..., :3] / np.maximum(a, 1) * 255, pre[..., :3]), a], 2)
    return np.uint8(np.clip(np.rint(out), 0, 255))


def levelled(a, b, lap):
    """The large soft difference of the light at both ends is shared out: each side gives half, running out over two fifths of its width."""
    p, q = a[:, -lap:].astype(np.float32), b[:, :lap].astype(np.float32)
    both = (np.minimum(p[..., 3:], q[..., 3:]) > 200).astype(np.float32)
    if both.sum() < 0.02 * both.size:
        return a, b
    diff, w = ((q - p)[..., :3] * both).sum(1), both.sum(1)
    r = max(4, a.shape[0] // 24)
    soft = lambda v: pic_key.blur(v[:, None], r)[:, 0]
    # A crown beside a crown is another tree, no other light: rows count when most of them is covered on both sides, as land and sky are.
    d = soft(diff) / np.maximum(soft(w), 1e-3) * np.clip((soft(w) / lap - 0.45) / 0.3, 0, 1)
    out = []
    for im, sign, at_right in ((a, 0.5, True), (b, -0.5, False)):
        wide = im.shape[1]
        far = np.clip((wide - lap / 2 - np.arange(wide) if at_right else np.arange(wide) - lap / 2) / (wide * 0.4), 0, 1)
        t = (1 - far) ** 2 * (1 + 2 * far)
        new = im.copy()
        new[..., :3] = np.uint8(np.clip(np.rint(im[..., :3] + sign * d[:, None] * t[None, :, None]), 0, 255))
        out.append(new)
    return out


def _mixed(p, q, line):
    """Two ends over each other, cut along the line. A full picture (a sky) hands over its soft large part more slowly than its strokes."""
    x = np.arange(p.shape[1])[None] - line[:, None]
    at = lambda wide: np.clip(x / wide + 0.5, 0, 1)[..., None].astype(np.float32)
    p, q = (np.concatenate([v[..., :3].astype(np.float32) * (v[..., 3:] / 255), v[..., 3:].astype(np.float32)], 2) for v in (p, q))
    if min(p[..., 3].min(), q[..., 3].min()) < 250:
        return p + (q - p) * at(BLEND)
    lp, lq = pic_key.blur(p, 20), pic_key.blur(q, 20)
    return lp + (lq - lp) * at(p.shape[1] * 0.5) + (p - lp) + ((q - lq) - (p - lp)) * at(BLEND)


def _cut(right, left, lap, d):
    """The ends as they lie over each other -> the finished overlap, its line, and how visible it is."""
    p, q = right[:, -lap:], left[:, :lap]
    line, cost = cheapest(((seen(p) - seen(q)) ** 2).sum(2) + _border(lap))
    seam = plain(_mixed(p, q, line))
    usual = max(_steps(right)[:, 1:].mean(), _steps(left)[:, 1:].mean(), 1e-4)
    return seam, SimpleNamespace(line=line, shift=d, lap=lap, cost=cost, step=_left(p, q, seam, line, usual))


def _best(wide, laps, make):
    """The first overlap whose join can't be seen; if there is none, the best of all."""
    best = None
    for share in laps:
        c = make(int(wide * share) // 4 * 4)
        if best is None or c.step < best.step * 0.9:
            best = c
        if best.step < 1.4:
            break
    return best


def join(a, b, laps=LAPS):
    def make(lap):
        d = meet(a, b, lap)
        p, q = levelled(bent(a, 0, -(d // 2)), bent(b, d - d // 2, 0), lap)
        seam, c = _cut(p, q, lap, d)
        c.rgba = np.concatenate([p[:, :-lap], seam, q[:, lap:]], 1)
        c.line = c.line + p.shape[1] - lap
        return c

    return _best(min(a.shape[1], b.shape[1]), laps, make)


def _border(lap):
    """The line keeps off the very ends of the overlap: there one of the pictures stops."""
    x = np.arange(lap)
    return (np.clip(1 - np.minimum(x, lap - 1 - x) / BLEND, 0, 1) * 4)[None].astype(np.float32)


def endless(a, laps=LAPS):
    def make(lap):
        d, half = meet(a, a, lap), a.shape[1] // 2
        p = bent(a, d - d // 2, -(d // 2))
        right, left = levelled(p[:, half:], p[:, :half], lap)
        seam, c = _cut(right, left, lap, d)
        c.rgba = np.concatenate([seam[:, lap // 2:], left[:, lap:], right[:, :-lap], seam[:, :lap // 2]], 1)      # the join lies round the end
        c.line = (c.line - lap // 2) % c.rgba.shape[1]
        return c

    return _best(a.shape[1], laps, make)

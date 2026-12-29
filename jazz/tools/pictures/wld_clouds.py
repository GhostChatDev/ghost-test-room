"""More kinds of clouds for wld_sky, each as (light, cover): feathers that the high wind combs, a flock of small ones in rows, a thunder tower with a flat head, long quiet waves, torn rags after rain.

    more(kinds, rng, sun, wide, high) -> [(light [high, wide], cover)]        the far ones first
"""
import math

import numpy as np

import wld_brush as b
import wld_heap

KINDS = {"feathers": "ice clouds high up: hooked feathers that the wind has combed", "sheep": "a flock of small clouds in rows, wide apart above, close together far off",
         "anvil": "one thunder tower with a flat, drawn out head", "waves": "long quiet waves of cloud, one behind the other", "rags": "torn rags with bright rims, after the rain"}


def _feathers(rng, sun, wide, high):
    """Each feather: a bright quill that bends up at its end, and many hairs that trail from it, all the same way."""
    p = b.Pad(wide, high, k=1, loop=True)
    way = rng.choice((-1, 1))
    for _ in range(7):
        cx, cy, long_ = rng.uniform(0, wide), high * rng.uniform(0.10, 0.52), rng.uniform(260, 620)
        lean = rng.uniform(-0.12, 0.05)
        for h in range(int(long_ / 4.5)):
            u = rng.random()
            x0, y0 = cx + way * (u - 0.5) * long_, cy + (u - 0.5) * long_ * lean - 46 * u ** 3 + rng.normal(0, 5)
            fall = rng.uniform(40, 150) * (0.35 + math.sin(math.pi * min(1, u * 1.05)))
            line = [(x0 - way * fall * v * 1.5, y0 + fall * 0.42 * v ** 1.7) for v in np.linspace(0, 1, 7)]
            p.limb(line, np.linspace(rng.uniform(3, 6.5), 0.6, 7), (1, 1, 1), 0.9)
    a = p.get()[..., 4]
    a = b.blur(a, 5.0, True) * 0.55 + b.blur(a, 16, True) * 0.85
    a = np.clip(a, 0, 1) * (0.45 + 0.6 * b.noise((high, wide), 200, rng, 4, (2, 1), loop=True))
    return np.clip(0.80 + 0.2 * a, 0, 1), np.clip(a, 0, 1) * 0.72


def _sheep(rng, sun, wide, high):
    """Rows of flakes: large and wide apart above, small and close far off; whole parts of the flock are missing."""
    x, y = b.grid((high, wide))
    gone = b.noise((high, wide), 330, rng, 4, (1.6, 1), loop=True)
    flock = b.smooth(gone, *np.percentile(gone, (50, 86)))
    v, row, all_ = 0.10, 0, []
    while v < 0.80:
        size = 46 * (1.12 - v)
        n = int(wide / (size * 3.3))
        for i in range(n):
            px = (i + 0.5 * (row % 2) + rng.normal(0, 0.34)) / n * wide
            py = high * v + 24 * math.sin(px / wide * 4 * math.pi + row * 0.35) + rng.normal(0, size * 0.18)
            here = float(flock[int(np.clip(py, 0, high - 1)), int(px) % wide])
            if here > 0.10:                                                      # in the middle of the flock they are large and run together, at its rim they are crumbs
                own = size * (0.45 + 1.05 * here) * math.exp(rng.normal(0, 0.25))
                it = (px, py + own * 0.4, own * rng.uniform(1.0, 1.5), own * rng.uniform(0.62, 0.90))
                dx = lambda o: abs((it[0] - o[0] + wide / 2) % wide - wide / 2)
                if all((dx(o) / (it[2] + o[2])) ** 2 + ((it[1] - o[1]) / (0.62 * (it[3] + o[3]))) ** 2 > 1.0 for o in all_):      # two that only just touch would leave a slit of sky between them
                    all_.append(it)
        v += size / high * 1.55
        row += 1
    l, a = wld_heap.heaps((high, wide), rng, all_, sun)                           # each is a small body with a light side, a shadow side and a soft foot, no flat scale
    return l, b.blur(a, 1.6, True) * (0.55 + 0.45 * flock) * 0.94


def _anvil(rng, sun, wide, high):
    """A tower that grew until the cold wind up there pressed its head flat and drew it out to one side."""
    x, y = b.grid((high, wide))
    p = b.Puffs((high, wide), rng, (-0.74, -0.58), loop=True)
    cx, way = (sun + 0.42 + rng.uniform(-0.08, 0.08)) % 1.0 * wide, rng.choice((-1, 1))
    side = 1.0 if sun * wide < cx else -1.0
    for v in np.linspace(0, 1, 26):                                               # the trunk: narrow in its middle
        half = 190 * (1.25 - 1.55 * v + 0.95 * v * v) * rng.uniform(0.80, 1.20)
        for u in np.linspace(-1, 1, 7):
            r = rng.uniform(34, 66) * (1.15 - 0.3 * v)
            p.put(cx + u * half * 0.82 + rng.normal(0, 14), high * (1.02 - v * 0.74), r, 0.24 * v - 0.12 - 0.20 * u * side, 0.95, rng.uniform(0.75, 0.95), 1.4)
    e, f = (b.noise((high, wide), c, rng, 4, loop=True) - 0.5 for c in (44, 150))
    t, a = (b.warped(q, e * 26 + f * 40, np.roll(e, 400, 1) * 20 + np.roll(f, 300, 1) * 24, True) for q in (p.t, p.a))
    u = ((x - cx + wide / 2) % wide - wide / 2) * way
    top, long_ = high * 0.17, 640.0
    along = b.smooth(u, -300, -170) * (1 - b.smooth(u, 250, long_))
    thick = 30 + 84 * np.exp(-((u - 20) / 240) ** 2)
    rag = b.noise((high, wide), 120, rng, 5, (5, 1), 0.6, True) - 0.5
    dy = y - top + rag * 34 + 0.00004 * u * u
    head = along * b.smooth(dy, -8, 5) * (1 - b.smooth(dy, thick * 0.6, thick * 1.7))
    gy, gx = np.gradient(b.blur(a, 26, True))
    sidew = np.clip(((x / wide - sun + 0.5) % 1.0 - 0.5) * 9, -1, 1)
    l = 0.50 * t + 0.62 * np.clip(0.34 + 32 * (gx * sidew * 0.9 + gy * 0.6), 0, 1) - 0.08 - 0.24 * b.smooth(y / high, 0.6, 1.0)
    lh = np.clip(0.94 - 0.5 * b.smooth(dy, 0, thick * 1.5) + rag * 0.35, 0, 1)
    return np.clip(np.where(head > a, lh, l + (lh - l) * head * 0.7), 0, 1), np.clip(np.maximum(a * 0.97, head * 0.9), 0, 1)


def _waves(rng, sun, wide, high):
    """Rolls that lie one behind the other, each with a lit back and a soft shaded belly; they lie closer towards the horizon."""
    x, y = b.grid((high, wide))
    bend = (b.noise((high, wide), 420, rng, 4, (2.4, 1), loop=True) - 0.5)
    rag = b.noise((high, wide), 110, rng, 5, (5, 1), 0.6, True) - 0.5
    v = y / high
    phase = 21 * np.sqrt(np.clip(v, 0.01, 1)) + bend * 7 + rag * 1.7
    roll = 0.5 + 0.5 * np.sin(phase * 2 * math.pi / 2.6)
    where = b.smooth(b.noise((high, wide), 520, rng, 3, (2, 1), loop=True), 0.42, 0.62)
    a = b.smooth(roll + rag * 0.5, 0.42, 0.86) * where * b.smooth(v, 0.02, 0.2) * b.smooth(0.92 - v, 0, 0.25)
    l = 0.46 + 0.42 * np.cos(phase * 2 * math.pi / 2.6) + 0.1 * rag
    return np.clip(l, 0, 1), a * 0.72


def _rags(rng, sun, wide, high):
    x, y = b.grid((high, wide))
    n = b.warped(b.noise((high, wide), 260, rng, 6, (1.9, 1), 0.60, True), (b.noise((high, wide), 120, rng, 4, loop=True) - 0.5) * 130, 0, True)
    lo, hi = np.percentile(n, (58, 86))
    a = b.smooth(n, lo, hi) * b.smooth(1.02 - y / high, 0, 0.3)
    gy, gx = np.gradient(b.blur(n, 5, True))
    side = np.clip(((x / wide - sun + 0.5) % 1.0 - 0.5) * 9, -1, 1)
    rim = np.clip(1 - np.abs(a - 0.45) * 2.2, 0, 1)
    return np.clip(0.34 + 30 * (gy * 0.8 + gx * side) + 0.42 * rim, 0, 1), a * 0.92


HOW = {"feathers": _feathers, "waves": _waves, "anvil": _anvil, "sheep": _sheep, "rags": _rags}


def more(kinds, rng, sun, wide, high):
    return [how(rng, sun, wide, high) for name, how in HOW.items() if name in kinds]

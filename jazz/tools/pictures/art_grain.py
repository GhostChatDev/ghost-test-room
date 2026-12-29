"""Two small pictures that every art of kit/art is made with: the tooth of paper, fibres, the grain of wood, slow clouds of paint; pen lines, hairs of a brush, blooms, rubbed chalk.
Each picture goes on into itself on all four sides, and each of its four channels is a grain of its own, 0 to 255, evenly used (as many dark as light px).

    python3 tools/pictures/art_grain.py proof/arcade/kit/art          writes grain_a.png and grain_b.png there
    python3 tools/pictures/art_grain.py --look sheet.png              all eight side by side, two by two tiles, to look at

Red, green, blue, alpha of  grain_a: tooth, fibre, wood, cloud      grain_b: hatch, hairs, bloom, chalk
"""
import os
import sys

import numpy as np
from PIL import Image

SIZE = 512                                    # px on a side
A = ("tooth", "fibre", "wood", "cloud")
B = ("hatch", "hairs", "bloom", "chalk")


def _ways(size):
    f = np.fft.fftfreq(size) * size
    return np.meshgrid(f, f)


def noise(rng, low, high, size=SIZE, stretch=1.0):
    """Noise whose waves are between low and high to the picture; it goes on into itself because it is made of whole waves. stretch: so many times longer than high."""
    fx, fy = _ways(size)
    r = np.hypot(fx * stretch, fy)
    keep = np.exp(-((np.log(np.maximum(r, 1e-6) / np.sqrt(low * high))) / (0.5 * np.log(high / low))) ** 2)
    keep[0, 0] = 0
    out = np.fft.ifft2(np.fft.fft2(rng.standard_normal((size, size))) * keep).real
    return out / out.std()


def even(x):
    """Every brightness as often as every other: a limit in a shader then means a part of the px."""
    flat = x.ravel()
    out = np.empty(flat.size)
    out[np.argsort(flat, kind="stable")] = np.linspace(0.0, 1.0, flat.size)
    return out.reshape(x.shape)


def bent(x, dx, dy):
    """x, pushed by so many px at each place, round the edges."""
    n = x.shape[0]
    yy, xx = np.mgrid[0:n, 0:n]
    fx, fy = xx + dx, yy + dy
    x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
    u, v = fx - x0, fy - y0
    pick = lambda a, b: x[b % n, a % n]
    return (pick(x0, y0) * (1 - u) + pick(x0 + 1, y0) * u) * (1 - v) + (pick(x0, y0 + 1) * (1 - u) + pick(x0 + 1, y0 + 1) * u) * v


def tooth(rng):
    return even(noise(rng, 60, 190) + 0.55 * noise(rng, 22, 60))


def fibre(rng):
    """Short bent hairs that lie in the pulp in all directions, on a calm ground."""
    out = noise(rng, 30, 120) * 0.25
    for _ in range(520):
        x, y = rng.random(2) * SIZE
        a, bend, dark = rng.random() * 6.2832, rng.normal(0, 0.035), rng.choice((-1.0, 1.0), p=(0.4, 0.6)) * rng.uniform(1.2, 3.2)
        for _ in range(int(rng.uniform(14, 52))):
            x, y, a = x + np.cos(a), y + np.sin(a), a + bend
            xi, yi = int(np.floor(x)), int(np.floor(y))
            u, v = x - xi, y - yi
            for dx, dy, w in ((0, 0, (1 - u) * (1 - v)), (1, 0, u * (1 - v)), (0, 1, (1 - u) * v), (1, 1, u * v)):
                out[(yi + dy) % SIZE, (xi + dx) % SIZE] += dark * w
    return even(out)


def wood(rng):
    """The grain of a plank: long lines that part round a few knots."""
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE * 2 * np.pi
    push = noise(rng, 1, 3) * 7.0
    for _ in range(3):
        kx, ky = rng.random(2) * SIZE
        dx = (np.arange(SIZE)[None, :] - kx + SIZE / 2) % SIZE - SIZE / 2
        dy = (np.arange(SIZE)[:, None] - ky + SIZE / 2) % SIZE - SIZE / 2
        push = push + np.sign(dy) * 13.0 * np.exp(-(dx / 46.0) ** 2 - (dy / 24.0) ** 2) * (1 - np.exp(-(dy / 5.0) ** 2))
    rings = np.sin(bent(yy * 34 + 1.1 * np.sin(yy * 3), 0 * xx, 0 * xx) + push * 0.62)
    lines = bent(noise(rng, 40, 200, stretch=26.0), 0 * xx, push)
    return even(rings * 0.55 + lines)


def cloud(rng):
    c = noise(rng, 2, 6) + 0.55 * noise(rng, 6, 16) + 0.22 * noise(rng, 16, 60)
    return np.clip(0.5 + bent(c, noise(rng, 3, 8) * 5, noise(rng, 3, 8) * 5) * 0.2, 0, 1)


def hatch(rng):
    """Lines of a pen that fall to the left below, nearly beside each other; the ink swells and thins. Dark = in the middle of a line."""
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    lean = 44 * (xx + yy * 0.75 * (4 / 3)) / SIZE            # whole numbers of lines both ways: 44 and 44
    wander = noise(rng, 2, 7) * 0.13 + noise(rng, 12, 40, stretch=0.6) * 0.035
    wave = 0.5 - 0.5 * np.cos(2 * np.pi * (lean + wander))
    return np.clip(wave + noise(rng, 4, 16) * 0.10, 0, 1)      # not evened: it is a distance


def hairs(rng):
    """What a dry brush leaves: hairs along x, some with much paint, some with none."""
    h = noise(rng, 14, 110, stretch=34.0) + 0.7 * noise(rng, 5, 14, stretch=12.0) + 0.25 * noise(rng, 80, 200, stretch=5.0)
    return even(bent(h, np.zeros((SIZE, SIZE)), noise(rng, 1, 3) * 4))


def bloom(rng):
    """Where water ran back into wet paint: pools with a ragged rim. Light inside, darkest on the rim."""
    far = np.full((SIZE, SIZE), 9.0)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    rag = noise(rng, 5, 26) * 0.085 + noise(rng, 26, 70) * 0.03
    for _ in range(13):
        cx, cy, r = rng.random() * SIZE, rng.random() * SIZE, rng.uniform(34, 104)
        d = np.hypot((xx - cx + SIZE / 2) % SIZE - SIZE / 2, ((yy - cy + SIZE / 2) % SIZE - SIZE / 2) * 1.2) / r
        far = np.minimum(far, d)
    d = far + rag
    rim = np.exp(-((d - 1.0) / 0.055) ** 2) + 0.55 * np.exp(-np.maximum(1.0 - d, 0) / 0.22) * (d < 1.0)
    return np.clip(0.46 + 0.52 * rim - 0.40 * np.clip(1.0 - d, 0, 1) + noise(rng, 3, 12) * 0.05, 0, 1)


def chalk(rng):
    """Chalk drawn flat over rough paper: it catches the tops, in short lying lines, and misses the holes."""
    return even(noise(rng, 45, 170) + 0.75 * noise(rng, 24, 90, stretch=3.5) + 0.45 * noise(rng, 6, 18))


def grains(seed=11):
    """{name: picture 0 to 1}, always the same for one seed."""
    makers = {"tooth": tooth, "fibre": fibre, "wood": wood, "cloud": cloud, "hatch": hatch, "hairs": hairs, "bloom": bloom, "chalk": chalk}
    return {name: makers[name](np.random.default_rng([seed, i])) for i, name in enumerate(makers)}


def seam(x):
    """How much worse the step over the edge is than a usual step inside: 1 is as good as inside."""
    inside = max(np.abs(np.diff(x, axis=0)).mean(), np.abs(np.diff(x, axis=1)).mean())
    over = max(np.abs(x[0] - x[-1]).mean(), np.abs(x[:, 0] - x[:, -1]).mean())
    return over / inside


def pack(g, names):
    return Image.fromarray(np.stack([np.round(g[n] * 255).astype(np.uint8) for n in names], axis=-1), "RGBA")


def main(args):
    g = grains()
    if args and args[0] == "--look":
        rows = [np.hstack([np.tile(g[n], (2, 2))[: SIZE * 3 // 2, : SIZE * 3 // 2] for n in part]) for part in (A, B)]
        Image.fromarray(np.round(np.vstack(rows) * 255).astype(np.uint8)).save(args[1])
        return
    out = args[0] if args else "proof/arcade/kit/art"
    pack(g, A).save(os.path.join(out, "grain_a.png"), optimize=True)
    pack(g, B).save(os.path.join(out, "grain_b.png"), optimize=True)
    print("grain_a.png, grain_b.png in", out)


if __name__ == "__main__":
    main(sys.argv[1:])

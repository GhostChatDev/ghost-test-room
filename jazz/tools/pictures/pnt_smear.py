#!/usr/bin/env python3
"""Paints the strokes of the smears: one dry brush, drawn along a blow. kit/paint bends it along the true way of the blade and gives it the blade's colours.

    python3 tools/pictures/pnt_smear.py --out proof/arcade/kit/paint/strokes.png          only needed once, the kit has it

Across it: 0 the inner end of the blade, 1 its point. Along it: 0 the old end, 1 where the blade is now.
Red: light and dark of the paint. Green: how much paint there is, so that the stroke tears open as it gets old. Blue: which colour (0 ribbon, 0.5 blade, 1 its edge).
"""
import argparse
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter


def strokes(wide=512, high=160, seed=5):
    rng = np.random.default_rng(seed)
    tone = np.full((high, wide), 0.5)
    much = np.zeros((high, wide))
    x = np.linspace(0, 1, wide)
    for i in range(150):                       # hairs of the brush, each with its own beginning and its own gaps
        y = rng.uniform(0, 1)
        w = rng.uniform(0.018, 0.07)
        start = rng.beta(1.2, 2.0) * 0.8
        rows = np.abs((np.arange(high) + 0.5) / high - y) / w
        rows = np.flatnonzero(rows < 1)
        if not len(rows):
            continue
        k = np.clip((x - start) / 0.10, 0, 1)
        gap = 0.5 + 0.5 * np.sin(x * rng.uniform(5, 22) + rng.uniform(0, 6)) * np.clip(1.4 - 2.2 * x, 0, 1)
        a = k * np.clip(0.35 + gap, 0, 1) * rng.uniform(0.35, 1.0)
        for r in rows:
            f = (1 - (abs((r + 0.5) / high - y) / w) ** 2)
            aa = a * f
            much[r] = np.maximum(much[r], aa)
            tone[r] += (np.clip(0.5 + rng.normal(0, 0.17), 0, 1) - tone[r]) * aa * 0.8
    tone = gaussian_filter(tone, (3.2, 9))
    much = gaussian_filter(much, (1.4, 4))
    y = (np.arange(high) + 0.5)[:, None] / high
    wob = 0.03 * np.sin(x * 9)[None]
    kind = np.where(y + wob > 0.86, 1.0, np.where((y + wob > 0.13) & (y + wob < 0.18), 0.0, 0.5))
    much *= np.clip((1 - y) / 0.03, 0, 1) * np.clip(y / 0.06, 0, 1)
    much *= 0.25 + 0.75 * np.clip((y - 0.08) / 0.55, 0, 1)
    return Image.fromarray((np.clip(np.dstack([tone, much, kind]), 0, 1) * 255).astype(np.uint8), "RGB")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", required=True)
    ap.add_argument("--seed", type=int, default=5)
    a = ap.parse_args(argv)
    strokes(seed=a.seed).save(a.out, optimize=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())

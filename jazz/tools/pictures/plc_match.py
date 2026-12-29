"""One light for all pictures of a place. The sky says what light there is; every layer takes some of it, the farther the more.

    air = air_of(sky, side)                 air.light, air.shade, air.haze (OKLab), air.start (where the light comes from: x, y with y down)
    rgba, told = matched(rgba, base, air)   the colours of a layer in this light
    same_sky(rgba, first)                   a second sky at the hour of the first
    haze_for(rgba, base, air)               how much of the haze the game still lays over it (0..0.6)
    side_of(rgba)                           (-1..1): lit from the left (below 0), from the right (above 0), near 0: can't be seen
    sun_of(sky)                             the same for the sky: where its brightest place is
    lit(raw, side)                          what to tell when a picture has its light on the other side

Light from the wrong side is TOLD, never mended: a mirrored tree would be right, but not a bridge, letters or a place that goes on.
"""
from types import SimpleNamespace

import numpy as np

import pic_key
import plc_order
import plc_seam

TAKES = {"far": 0.42, "middle": 0.34, "trees": 0.24, "near": 0.14, "props": 0.20, "ground": 0.16}      # share of the light of the sky
SURE = 0.10                              # side_of below this says nothing


def hexa(oklab):
    return "%02x%02x%02x" % tuple(int(v) for v in np.clip(np.rint(plc_seam.unlab(np.asarray(oklab, np.float32)[None])[0]), 0, 255))


def smooth(t, a=0.0, b=1.0):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _few(rgba, most=60000):
    """(OKLab of the covered pixels, their weight), a few of them are enough for a mean."""
    k = max(1, int(np.sqrt(rgba.shape[0] * rgba.shape[1] / most)))
    p = rgba[::k, ::k].reshape(-1, 4)
    p = p[p[:, 3] > 128]
    return plc_seam.lab(p[:, :3]) if len(p) else np.zeros((1, 3), np.float32)


def sun_of(sky):
    light = plc_seam.lab(sky[::4, ::4, :3])[..., 0]
    big = pic_key.blur(light, light.shape[1] // 14)[: int(light.shape[0] * 0.75)]
    top = big >= np.percentile(big, 98)
    ys, xs = np.nonzero(top)
    left, right = big[:, : big.shape[1] // 3].mean(), big[:, -(big.shape[1] // 3):].mean()
    return float(np.clip((right - left) * 6 + (xs.mean() / big.shape[1] - 0.5), -1, 1)), float(ys.mean() / light.shape[0])


def air_of(sky, side="left"):
    high = sky.shape[0]
    px = _few(sky)
    order = np.argsort(px[:, 0])
    light, shade = px[order[-len(px) // 25:]].mean(0), px[order[: len(px) // 4]].mean(0)
    band = plc_seam.lab(sky[int(high * 0.55): int(high * 0.72): 3, ::5, :3]).reshape(-1, 3)
    haze = np.median(band, 0)
    light = np.array([max(light[0], 0.86), *(light[1:] * 0.6 + haze[1:] * 0.5)], np.float32)                    # the brightest place is nearly white: its hue is that of the air round it
    shade = np.array([np.clip(shade[0], 0.36, 0.58), *shade[1:]], np.float32)
    up = 0.35 + max(0.0, 0.62 - sun_of(sky)[1])
    start = np.array([-0.8 if side == "left" else 0.8, -up])
    return SimpleNamespace(light=light, shade=shade, haze=haze.astype(np.float32), start=[round(float(v), 2) for v in start / np.linalg.norm(start)])


def side_of(rgba):
    """Forms that look to the left are brighter than those that look to the right: how clearly, and which way round. Read at their outlines."""
    k = max(1, rgba.shape[0] // 540)
    a = rgba[::k, ::k, 3].astype(np.float32) / 255
    light = plc_seam.lab(rgba[::k, ::k, :3])[..., 0]
    if a.min() > 0.9:
        return 0.0
    here = pic_key.blur(light * a, 24) / np.maximum(pic_key.blur(a, 24), 0.05)
    total = weight = 0.0
    for r in (4, 9):
        n = -np.gradient(pic_key.blur(a, r), axis=1) * r                      # points out of the form
        off = np.clip(light - here, -0.25, 0.25) * (a > 0.95)
        edge = np.abs(n) > 0.05
        total += float((np.sign(n) * off * edge * np.minimum(np.abs(n), 0.3)).sum())
        weight += float((np.abs(off) * edge * np.minimum(np.abs(n), 0.3)).sum())
    return total / weight if weight > 1.0 else 0.0


def _wrong(side, what):
    here, there = side, plc_order.SIDES[side][1]
    return "%s on the %s, but the light of this place comes from the %s. I don't mend that. Ask: \"light from the %s, every %s side in shade\"" % (what, there, here, here, there)


def lit(raw, side):
    """[(2, words)] when a picture (as plc_read gives it) has its light on the other side than ordered."""
    if raw.base == "ground":
        return []
    s = sun_of(raw.rgba)[0] if raw.base == "sky" else side_of(raw.rgba)
    sure = abs(s) > (0.35 if raw.base == "sky" else SURE)
    return [(2, _wrong(side, "its bright side is" if raw.base == "sky" else "it is lit"))] if sure and (s < 0) != (side == "left") else []


def _wanted(px, air):
    """The hue this light would give: warm where it is bright, cool where it is dark."""
    low, top = np.percentile(px[:, 0], (8, 92))
    return low, max(top - low, 0.05), air.shade[1:], air.light[1:]


def matched(rgba, base, air):
    px = _few(rgba)
    low, span, cool, warm = _wanted(px, air)
    hue = lambda light: cool + (warm - cool) * smooth((light[:, None] - low) / span)
    off = float(np.linalg.norm((hue(px[:, 0]) - px[:, 1:]).mean(0)))
    much = TAKES[base] * smooth(off, 0.035, 0.12)                             # a picture that is right already stays as it is
    if much < 0.02:
        return rgba, []
    out = rgba.copy()
    for y in range(0, len(rgba), 64):                                         # in strips, for the memory
        part = plc_seam.lab(rgba[y:y + 64, :, :3]).reshape(-1, 3)
        part[:, 1:] += (hue(part[:, 0]) - part[:, 1:]) * much
        out[y:y + 64, :, :3] = np.uint8(np.clip(np.rint(plc_seam.unlab(part)), 0, 255)).reshape(out[y:y + 64, :, :3].shape)
    told = ["its colours came from another light, I drew them a good way to the light of the sky. Better: order it again with sky.png as the reference"] if off > 0.10 else []
    return out, told


def same_sky(rgba, first):
    """A second sky at the hour of the first: row by row its large tone is drawn half the way to that of the first one, its clouds stay."""
    k = 4
    rows = [plc_seam.lab(v[::k, ::k, :3]).mean(1) for v in (rgba, first)]
    if len(rows[0]) != len(rows[1]):
        return rgba
    by = pic_key.blur((rows[1] - rows[0])[:, None], max(2, len(rows[0]) // 10))[:, 0] * 0.5
    by = np.stack([np.interp(np.arange(len(rgba)) / k, np.arange(len(by)), by[:, i]) for i in range(3)], 1).astype(np.float32)
    out = rgba.copy()
    for y in range(0, len(rgba), 64):
        out[y:y + 64, :, :3] = np.uint8(np.clip(np.rint(plc_seam.unlab(plc_seam.lab(rgba[y:y + 64, :, :3]) + by[y:y + 64, None])), 0, 255))
    return out


def haze_for(rgba, base, air):
    """A far thing lies near the colour of the air, and its lights and darks near each other. What the picture lacks in that, the game adds."""
    wants = plc_order.LAYERS.get(base, {}).get("wants")
    if not wants:
        return 0.0
    px = _few(rgba)
    far, spread = float(np.linalg.norm(px.mean(0) - air.haze)), float(px[:, 0].std())
    return round(float(np.clip(max(1 - wants * 1.45 / max(far, 1e-3), 1 - wants * 1.05 / max(spread, 1e-3)), 0, 0.6)), 2)

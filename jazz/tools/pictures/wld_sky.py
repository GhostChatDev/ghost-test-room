"""The painted sky of a place, as three gray pictures one under the other:  light on the clouds, how thick the clouds are, the strokes of the brush.
No colour is in it: the game puts in the colours of the hour (kit/world/wld_sky.gdshader), so one sky serves morning, noon, evening and night. Its left end goes on at its right one.

    sky(rng, ["towers", "bars", "veil"], sun=0.3)  -> [3 * high, wide], numbers 0 to 1       KINDS: what a place text may ask for
"""
import math

import numpy as np

import wld_brush as b
import wld_clouds
import wld_heap
import wld_stroke

W, H = 2048, 640
GRAY = np.array([0.30, 0.59, 0.11], np.float32)
STEP = 0.07                               # so much brighter than the sky behind it is the darkest part of a cloud, at every hour: no body goes over into the sky
KINDS = {"towers": "great heaped clouds that stand on the horizon; towers@0.7: one great one, 0.7 of the way across the picture", "heaps": "small round clouds in a loose row", "bars": "long flat clouds, torn above, straight below",
         "veil": "thin clouds high up, drawn out by the wind", "bank": "a low far bank of cloud along the horizon", "cover": "a low, heavy, closed sky", **wld_clouds.KINDS}


def _cloud_lists(kinds, rng):
    """(middle 0..1, foot 0..1 of the height, half as wide in px, how tall in px), the far ones first."""
    out = []
    if "bank" in kinds:
        out.append([(rng.random(), 1.0, rng.uniform(170, 330), rng.uniform(40, 95)) for _ in range(7)])
    where = [float(k.split("@")[1]) for k in kinds if k.startswith("towers@")]
    if where:                                                                                  # one great heap at a place of its own, small ones far from it
        at = where[0]
        out.append([(at + u, foot, half, tall) for u, foot, half, tall in ((-0.11, 0.99, 330, 215), (0.42, 0.99, 380, 170), (0.65, 1.0, 220, 105))])
        out.append([(at + u, foot, half * rng.uniform(0.92, 1.1), tall * rng.uniform(0.94, 1.06)) for u, foot, half, tall in ((0.0, 1.04, 235, 400), (-0.17, 1.05, 170, 150), (0.50, 1.05, 190, 170), (0.25, 1.05, 160, 60))])
    if "towers" in kinds:
        at, turn = rng.uniform(0.0, 1.0), rng.choice((-1, 1))                                 # no two skies of a game have the same towers
        far = [(0.17, 0.99, 330, 215), (0.70, 0.99, 380, 180), (0.93, 1.0, 220, 110)]
        near_ = [(0.28, 1.04, 235, 400), (0.11, 1.05, 170, 150), (0.79, 1.05, 190, 210), (0.52, 1.05, 160, 60)]
        for row in (far, near_):
            out.append([(at + turn * (u + rng.normal(0, 0.03)), foot, half * rng.uniform(0.85, 1.2), tall * rng.uniform(0.82, 1.12)) for u, foot, half, tall in row])
    if "heaps" in kinds:
        out.append([((i + rng.uniform(0.2, 0.8)) / 6, rng.uniform(0.60, 0.92), rng.uniform(80, 170), rng.uniform(46, 92)) for i in range(6)])
    return out


def sky(rng, kinds=("towers", "veil"), sun=0.3, wide=W, high=H):
    x, y = b.grid((high, wide))
    n = lambda cell, octaves=4, stretch=(1, 1), keep=0.5: b.noise((high, wide), cell, rng, octaves, stretch, keep, True)
    light, cover = np.full((high, wide), 0.45, np.float32), np.zeros((high, wide), np.float32)

    def lay(t, a):
        nonlocal light, cover
        light = light + (t - light) * a / np.maximum(a + cover * (1 - a), 1e-4)
        cover = a + cover * (1 - a)

    far = np.abs((x / wide - sun + 0.5) % 1.0 - 0.5)           # how far from the sun, sideways
    if "veil" in kinds or "cover" in kinds:
        v = n(430, 6, (4.6, 1), 0.62)
        v = b.warped(v, 0, 60 * np.sin(x / wide * 2 * math.pi) + 26 * np.sin(x / wide * 6 * math.pi), True)
        lo, up = np.percentile(v, (56, 98))
        a = b.smooth(v, lo, up) * b.smooth(high * 0.93 - y, 0, 230) * 0.74
        lay(np.clip(0.94 - far * 0.9 - (v - lo) * 0.7, 0, 1), a)
    if "cover" in kinds:                                        # rolls of cloud, larger above, lit through the gaps
        v = b.warped(n(300, 6, (2.6, 1), 0.58), n(200) * 90, n(200) * 60, True)
        gy, gx = np.gradient(b.blur(v, 5, True))
        lay(np.clip(0.44 + gy * 34 - gx * 10 + (v - 0.5) * -0.5, 0, 1), np.clip(0.80 + 0.35 * (v - 0.35), 0, 1) * b.smooth(high * 1.15 - y, 0, high * 0.6))
    for t, a in wld_clouds.more(kinds, rng, sun, wide, high):
        lay(t, a)                                               # they swim high up and far off: behind the great heaps, never as stripes before them
    body = np.zeros((high, wide), np.float32)
    for i, bank in enumerate(_cloud_lists(kinds, rng)):
        t, a = wld_heap.heaps((high, wide), rng, [((cx % 1.0) * wide, foot * high, half, tall) for cx, foot, half, tall in bank], sun)
        lay(t * (1 - b.smooth(y / high, 0.80, 1.05) * 0.4), a * (0.72 if i == 0 and len(kinds) > 1 else 0.97))
        body = np.maximum(body, b.smooth(b.blur(a, 9, True), 0.02, 0.25))
    if "bars" in kinds:
        k, l = np.zeros((high, wide), np.float32), np.zeros((high, wide), np.float32)
        rag, curl = n(150, 5, (5, 1), 0.6), n(90, 5, (2.4, 1), 0.62) - 0.5
        for i in range(9):
            cx, cy = (i * 0.381966 + rng.uniform(0, 0.05)) % 1.0, 0.30 + 0.60 * ((i * 0.6180 + 0.13) % 1.0)
            half, thick = rng.uniform(0.06, 0.15) * (1.25 - 0.5 * cy), rng.uniform(0.018, 0.045) * (1.35 - 0.8 * cy)
            u = ((x / wide - cx + 0.5) % 1.0 - 0.5) / half + curl * 0.5
            v = (y / high - cy) / thick + curl * 1.6
            m = b.smooth(np.clip(1 - u * u, 0, 1) ** 0.8 * (rag * 1.6 - 0.10) - np.where(v > 0, v * 1.7, -v * 0.60), -0.10, 0.45)
            rim = np.clip(0.44 + 0.50 * b.smooth(v, -0.5, 0.5) * b.smooth(0.42 - far, 0, 0.4) + 0.22 * b.smooth(-v, 0.6, 1.8), 0, 1)
            k, l = np.maximum(k, m), np.where(m > k * 0.5, l + (rim - l) * np.clip(m, 0, 1), l)
        k = b.blur(k, 8.0, True)                                                               # an edge of some 24 px: a cloud, not a plank
        lay(b.blur(l, 3.0, True), k * 0.84 * (1.0 - 0.5 * np.exp(-(far / 0.13) ** 2)))          # near the sun the light eats half of them
    tone = np.clip(0.5 + (n(520, 4, (2.6, 1)) - 0.5) * 0.7, 0, 1)
    thin = 1 - b.smooth(b.blur(cover, 11, True), 0.35, 0.80)                                   # thin cloud is never in the shade: a dark seam would look like a shadow on the sky
    light = wld_heap.spread(light + (np.maximum(light, 0.46) - light) * thin * (1 - body), cover)
    pic = np.dstack([light, cover, tone])
    flow = wld_stroke.flow_of(light * cover + cover * 0.4, 7, 0.0, True)
    out = wld_stroke.brushed(pic, flow, rng, (28, 15, 8, 5, 3), 0.86, 0.018, 0.05, None, 0.026, loop=True)
    # calm sky: only the tone differs from stroke to stroke, and more than the eye would guess, for the game shows it softly
    calm = wld_stroke.brushed(tone[..., None], np.float32(0.0) + (n(400, 3) - 0.5) * 1.6, rng, (24, 12), 0.8, 0.075, 0.16, None, 0.02, loop=True)[..., 0]
    out[..., 2] = calm
    return np.concatenate([out[..., 0], out[..., 1], out[..., 2]], 0)


def coloured(three, hour, sun=(0.3, 0.75), size=None):
    """The sky of an hour, to look at: the same sums as in wld_sky.gdshader. sun: its place, 0..1."""
    high = three.shape[0] // 3
    light, cover, tone = three[:high], three[high:2 * high], three[2 * high:]
    x, y = b.grid(light.shape)
    x, y = x / light.shape[1], y / high
    c = {k: b.hexa(hour[k]) for k in ("sky", "middle", "low", "glow", "cloud", "cloud_shade", "haze")}
    t = np.clip(y + (tone - 0.5) * 0.16, 0, 1)
    rgb = b.mix(b.mix(np.broadcast_to(c["sky"], light.shape + (3,)), c["middle"], b.smooth(t, 0.10, 0.72)), c["low"], b.smooth(t, 0.55, 1.0))
    d = np.hypot((x - sun[0]) * light.shape[1] / high, (y - sun[1]) * 1.25)
    glow = 0.80 * np.exp(-(d / 0.10) ** 2) + 0.42 * np.exp(-(d / 0.42) ** 2) + 0.16 * np.exp(-(d / 0.9) ** 2)
    rgb = 1 - (1 - rgb) * (1 - np.clip(glow * (0.92 + 0.3 * (tone - 0.5)), 0, 0.88)[..., None] * c["glow"])
    l = np.clip(light + 0.16 * np.exp(-(d / 0.5) ** 2) - 0.04, 0, 1)
    middle = (c["cloud"] + c["cloud_shade"]) * 0.5 * np.array([1.08, 0.97, 0.99], np.float32)
    cl = b.mix(b.mix(np.broadcast_to(c["cloud_shade"], rgb.shape), middle, b.smooth(l, 0.14, 0.48)), c["cloud"], b.smooth(l, 0.42, 0.80))
    cl = b.mix(cl, c["low"], b.smooth(y, 0.55, 1.05) * 0.55)
    behind, dark, bright = rgb @ GRAY, float(c["cloud_shade"] @ GRAY), float(c["cloud"] @ GRAY)
    low = np.maximum(dark, behind + STEP + 0.02 * l)
    high_ = np.maximum(bright, low + 0.12)
    high_ = high_ + (np.minimum(high_, low + 0.15 + 0.5 * np.exp(-(d / 0.32) ** 2)) - high_) * hour.get("moon", 0.0)
    want = low + (high_ - low) * np.clip((cl @ GRAY - dark) / max(bright - dark, 0.05), 0, 1)
    cl = cl + (want - cl @ GRAY)[..., None] * (0.5 + 0.5 * c["cloud"] / bright)
    cl = np.clip(cl, 0, 1)                                                                      # before the glow of the sun one colour is full: what it cannot hold goes into the others
    cl = cl + (1 - cl) * np.clip((want - cl @ GRAY) / np.maximum(1 - cl @ GRAY, 0.02), 0, 1)[..., None]
    return np.clip(b.mix(rgb, cl, cover * 0.96), 0, 1)

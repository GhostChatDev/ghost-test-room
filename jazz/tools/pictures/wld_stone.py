"""What is made of stone in a painted world: rocks, the sunken tower, broken arches. Arrays that are reckoned from their form; moss and ivy come from wld_grow.
"""
import math

import numpy as np
from PIL import Image, ImageFilter

import wld_brush as b
import wld_built
import wld_grow as g
import wld_herb


def _facets(u, v, planes, rough):
    d = np.stack([(q[3] - q[0] * (u + rough[0]) - q[1] * (v + rough[1])) / q[2] for q in planes])
    first = d.argmin(0)
    z = np.take_along_axis(d, first[None], 0)[0]
    np.put_along_axis(d, first[None], 99, 0)
    return np.array([q[:3] for q in planes], np.float32)[first], z, d.min(0) - z


def mossy(leaf, stone, t):
    """Moss: the colour of the place's leaves, half way to the gray of the stone, so that no stone glows out of the picture."""
    return b.mix(b.ramp(g.LEAF[leaf], t), b.ramp(wld_built.STONE[stone], t), 0.48)


def rock(rng, wide, high, kind="gray", moss=0.5, leaf="green"):
    """A boulder with flat faces and broken edges, each face in its own light, moss where the rain stays. -> its own small picture"""
    h, w = int(high * 1.25), int(wide * 1.25)
    x, y = b.grid((h, w))
    u, v = (x - w / 2) / (wide / 2), (y - h * 0.5) / (high / 2)
    planes = [(0.05, -0.10, 0.99, 0.62)]
    for i in range(9):                                                                     # the outline
        a = 2 * math.pi * (i + rng.uniform(-0.28, 0.28)) / 9
        planes.append((math.cos(a) * 0.985, math.sin(a) * 0.985, 0.17, rng.uniform(0.80, 0.98) if math.sin(a) < 0.15 else rng.uniform(1.06, 1.2)))
    planes.append((0.0, 0.985, 0.17, 0.80))                                                # flat where it stands
    for i in range(8):                                                                     # the faces inside it
        a, t = 2 * math.pi * (i + rng.uniform(-0.4, 0.4)) / 8, rng.uniform(0.45, 0.85)
        planes.append((math.cos(a) * t, math.sin(a) * t, math.sqrt(1 - t * t), rng.uniform(0.70, 0.86)))
    rough = [(b.noise((h, w), wide * 0.30, rng, 6, keep=0.6) - 0.5) * 0.26 for _ in range(2)]
    n, z, gap = _facets(u, v, planes, rough)
    l = 0.30 - 0.52 * n[..., 0] - 0.46 * n[..., 1] + 0.10 * n[..., 2]
    l = l + (b.noise((h, w), wide * 0.18, rng, 5) - 0.5) * 0.30 - 0.10 * v
    l = l + 0.22 * b.smooth(0.07 - gap, 0, 0.07) * (n[..., 0] + n[..., 1] < 0.1)
    l = l - 0.30 * b.smooth(0.012 - np.abs(b.noise((h, w), wide * 0.55, rng, 5) - 0.5), 0, 0.012)
    rgb = b.ramp(wld_built.STONE[kind], 0.12 + l * 0.72 + (b.noise((h, w), wide * 0.4, rng, 3) - 0.5) * 0.2)
    if moss:
        up = -n[..., 1]                                                                    # only on what looks up, where rain stays
        wet = b.smooth(up * 1.0 - v * 0.30 + (b.noise((h, w), wide * 0.25, rng, 5) - 0.5) * 1.3 - 0.85 + moss * 0.75, 0, 0.14) * b.smooth(up, 0.15, 0.45)
        rgb = b.mix(rgb, mossy(leaf, kind, l * 0.75 + 0.10 + (b.noise((h, w), 9, rng, 2) - 0.5) * 0.5), wet * 0.90)
    return b.flat((h, w), rgb, np.clip(l, 0, 1), b.smooth(z, 0.0, 6.0 / wide))


def lay(pic, small, x, y):
    """Lays a small picture on a large one, its middle at x, its lower edge at y."""
    h, w = small.shape[:2]
    x0, y0 = int(x - w / 2), int(y - h)
    u0, v0, u1, v1 = max(0, -x0), max(0, -y0), min(w, pic.shape[1] - x0), min(h, pic.shape[0] - y0)
    if u1 > u0 and v1 > v0:
        s = np.s_[y0 + v0:y0 + v1, x0 + u0:x0 + u1]
        pic[s] = b.over(pic[s], small[v0:v1, u0:u1])
    return pic


def _no_needles(a, thin=6):
    """Takes away what is thinner than `thin` px and stands free in the air: no eye reads it, it only pricks."""
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    n = thin // 2 * 2 + 1
    body = im.filter(ImageFilter.MinFilter(n)).filter(ImageFilter.MaxFilter(n + 4))
    return np.minimum(a, np.asarray(body, np.float32) / 255)


def tower(rng, wide, high, kind="blue", broken=0.55, lean=0.04, windows=3, moss=0.5, leaf=None):
    """A round tower that sank into the marsh: courses of stone that bend round it, a broken crown, slits, moss and long dark stains. -> picture, glows"""
    W, H = int(wide * 1.9), int(high * 1.06)
    leaf = leaf or ("blue" if kind == "blue" else "green")
    x, y = b.grid((H, W))
    k = (H - y) / high                                                                      # 0 at the foot, 1 at the crown
    cx = W * 0.46 + lean * high * k
    r = wide / 2 * (1.10 - 0.16 * k + 0.05 * np.cos(np.clip(k, 0, 1) * 6)) * (1 + 0.10 * b.smooth(k, 0.80, 0.84) * b.smooth(1.0 - k, 0, 0.02))
    u = (x - cx) / r
    inside = np.abs(u) < 1
    turn = np.arcsin(np.clip(u, -0.999, 0.999))                                             # the way round
    crown = 1.0 - broken * 0.55 * b.smooth(u + 0.25 * np.sin(u * 5), -0.7, 1.0)
    crown = crown + 0.035 * (b.line_noise(W, 40, rng, 4)[None] - 0.5) + 0.02 * np.sign(np.sin(u * 13))
    # stones: rows that sag round the body, seen a little from below
    row_h = max(13.0, high / 34)
    v = (H - y + np.cos(turn) * wide * 0.045 * (0.4 + k)) / row_h + (b.noise((H, W), 60, rng, 3) - 0.5) * 0.5
    row = np.floor(v)
    c = turn * 5.6 + np.mod(row * 0.618, 1.0)
    cell = np.floor(c)
    own = np.mod(np.sin(cell * 127.1 + row * 311.7) * 43758.5453, 1.0)
    fc, fv = np.mod(c, 1), np.mod(v, 1)
    joint = np.minimum(np.minimum(fc, 1 - fc) * wide * 0.17 * np.cos(turn), np.minimum(fv, 1 - fv) * row_h)
    light = 0.50 - 0.62 * np.sin(turn + 0.18) - 0.20 * (np.abs(u) > 0.93) * (u < 0) + 0.10 * b.smooth(u, 0.86, 1.0)
    light = light + (own - 0.5) * 0.22 + 0.16 * b.smooth(3.2 - np.abs(fv * row_h - row_h + 3), 0, 2.4) - 0.26 * b.smooth(2.0 - joint, 0, 1.6)
    light = light + (b.noise((H, W), 120, rng, 5) - 0.5) * 0.34
    tone = 0.18 + 0.56 * light + (own - 0.5) * 0.16
    rgb = b.ramp(wld_built.STONE[kind], tone)
    stain = b.smooth(b.noise((H, W), 70, rng, 4, (0.35, 4.5)), 0.52, 0.80) * b.smooth(k, 0.10, 0.9)
    rgb = rgb * (1 - 0.30 * stain[..., None])
    light = light - stain * 0.14
    a = b.smooth((crown - k) * high + (own - 0.5) * row_h * 1.3, -1, 1.5) * b.smooth((1 - np.abs(u)) * wide / 2, 0, 1.8)
    # where the crown broke away one sees the inside of the far wall: the same courses in the shade, its own edge broken in steps, lit from behind
    steps = np.repeat(rng.uniform(-1, 1, 64), max(6, int(wide * 0.13)))[:W]
    steps = np.concatenate([steps, np.zeros(max(0, W - len(steps)))])[None]
    edge_far = 1.0 - 0.13 * broken + 0.030 * steps + 0.008 * (b.line_noise(W, 24, rng, 3)[None] - 0.5) - 0.08 * broken * b.smooth(u, 0.1, 0.9)
    bend = np.arcsin(np.clip(-u * 1.04, -0.999, 0.999))
    v2 = (H - y - np.cos(bend) * wide * 0.035) / (row_h * 0.92) + 0.4
    row2 = np.floor(v2)
    c2 = bend * 6.2 + np.mod(row2 * 0.618, 1.0)
    own2 = np.mod(np.sin(np.floor(c2) * 91.7 + row2 * 173.3) * 43758.5453, 1.0)
    f2, g2 = np.mod(c2, 1), np.mod(v2, 1)
    joint2 = np.minimum(np.minimum(f2, 1 - f2) * wide * 0.15 * np.cos(bend), np.minimum(g2, 1 - g2) * row_h)
    deep = b.smooth(edge_far - k, 0.0, 0.16)                                                # darker the farther down one looks into it
    l2 = (0.44 + 0.14 * b.smooth(u, -0.2, 0.8) + (own2 - 0.5) * 0.16 - 0.16 * b.smooth(2.0 - joint2, 0, 1.6)) * (1 - 0.72 * deep)
    lip = b.smooth(7 - np.abs((edge_far - k) * high - 4), 0, 5)
    l2 = np.clip(l2 + lip * 0.42, 0, 1)
    far = b.smooth((edge_far - k) * high, -0.5, 1.0) * b.smooth((0.95 - np.abs(u)) * wide / 2, 0, 1.5) * (1 - a)
    far = far * b.smooth(k, 0.3, 0.4)
    pic = b.flat((H, W), b.ramp(wld_built.STONE[kind], 0.06 + 0.56 * l2) * (1 - 0.35 * deep[..., None]), l2 * 0.9, np.clip(far, 0, 1))
    top = b.smooth(9 - np.abs((crown - k) * high - 5), 0, 7) * inside
    wall = b.flat((H, W), b.mix(rgb, b.ramp(wld_built.STONE[kind], light + 0.3), top * 0.8), np.clip(light + top * 0.32, 0, 1), a)
    pic = b.over(pic, wall)
    if moss:
        w = b.smooth(b.noise((H, W), wide * 0.35, rng, 5, (1.4, 1)) + 0.20 * b.smooth(0.24 - k, 0, 0.24) + 0.24 * top - 0.62 + moss * 0.18, 0, 0.09) * a
        pic[..., :3] = b.mix(pic[..., :3], mossy(leaf, kind, light * 0.8 + 0.08 + (b.noise((H, W), 9, rng, 2) - 0.5) * 0.4), w * 0.9)
    p = b.Pad(W, H)
    glows, ys = [], np.linspace(0.30, 0.86 - 0.4 * broken, windows)
    for i, q in enumerate(ys):
        t = (-0.45, 0.30, -0.12)[i % 3]
        wy = H - q * high
        wx = W * 0.46 + lean * high * q + math.sin(t) * wide * 0.49
        ww, wh = wide * 0.085 * math.cos(t), high * 0.062
        arch = lambda s: [(wx - ww * s, wy + wh), (wx - ww * s, wy - wh * 0.35 * s)] + [(wx - ww * s * math.cos(m), wy - wh * 0.35 * s - ww * 1.35 * s * math.sin(m)) for m in np.linspace(0.3, math.pi - 0.3, 7)] + [(wx + ww * s, wy - wh * 0.35 * s), (wx + ww * s, wy + wh)]
        p.shape(arch(1.45), wld_built.col(wld_built.STONE[kind], 0.80), 0.62 - 0.5 * math.sin(t))
        p.shape(arch(1.0), "20263c", 0.0)
        p.limb([(wx + ww * 0.8, wy - wh * 0.4), (wx + ww * 0.8, wy + wh)], ww * 0.35, wld_built.col(wld_built.STONE[kind], 0.85), 0.75)
        p.limb([(wx - ww * 1.7, wy + wh), (wx + ww * 1.7, wy + wh)], 6, wld_built.col(wld_built.STONE[kind], 0.95), 0.85)
        glows.append([round(wx - ww), round(wy - wh * 0.35 - ww * 1.35), round(ww * 2), round(wh * 1.35 + ww * 1.35), "arch"])
    for _ in range(5):                                                                       # ivy
        t = rng.uniform(-0.9, 0.9)
        q = rng.uniform(0.35, 0.95 - 0.4 * broken * (t > 0))
        wld_herb.vines(p, rng, W * 0.46 + math.sin(t) * wide * 0.44 - 22 + lean * high * q, W * 0.46 + math.sin(t) * wide * 0.44 + 22 + lean * high * q, H - q * high, high * rng.uniform(0.12, 0.30), leaf, 9)
    pic = b.over(pic, p.get())
    pic[..., 4] = _no_needles(pic[..., 4])
    return pic, {"glows": glows}


SUNK = 34            # px that old masonry goes on under its foot line, as rubble


def _rubble(pic, rng, x, y, half, kind, moss, leaf, size, count=6):
    """Broken blocks round a foot that sank: large ones low, small ones above, all partly under the foot line y."""
    for u in np.linspace(-1, 1, count) + rng.normal(0, 0.07, count):
        r = size * rng.uniform(0.7, 1.25) * (1.1 - 0.35 * abs(u))
        lay(pic, rock(rng, r * 1.7, r, kind, moss, leaf), int(x + u * half), int(y + SUNK * 0.9))
    return pic


def arch(rng, wide, high, kind="blue", moss=0.6, leaf="blue"):
    """What is left of a gate: two pillars, half a bow that leans on the left one, a stump of it on the right one, and the stones that fell at their feet. -> picture, {"foot"}"""
    W, H = int(wide * 1.5), int(high * 1.1) + SUNK
    p = b.Pad(W, H)
    c, x, y, w = wld_built.STONE[kind], W * 0.5, high * 1.08, wide * 0.19
    squeeze = high * 0.36 / (wide / 2)
    for s, h in ((-1, 0.62), (1, 0.62)):
        px = x + s * (wide / 2 - w / 2)
        l = 0.62 if s < 0 else 0.44
        wld_built.courses(p, rng, [(px - w / 2, y - high * h), (px + w * 0.30, y - high * h), (px + w * 0.34, y + SUNK), (px - w * 0.55, y + SUNK)], c, l, 10, 2)
        wld_built.courses(p, rng, [(px + w * 0.30, y - high * h), (px + w * 0.55, y - high * h - 5), (px + w * 0.58, y + SUNK - 5), (px + w * 0.34, y + SUNK)], c, 0.10, 10, 1)
        wld_built.courses(p, rng, [(px - w * 0.68, y - high * h - 12), (px + w * 0.66, y - high * h - 12), (px + w * 0.62, y - high * h + 8), (px - w * 0.62, y - high * h + 8)], c, l + 0.1, 1, 2)
    r0, r1, cy = wide / 2 - w, wide / 2, y - high * 0.62 - 10
    n = 13
    for i in (0, 1, 2, 3, 4, 5, 12, 11):                                                  # the bow broke from one end: nothing hangs in between
        a0, a1 = math.pi * (1 - i / n) - 0.012, math.pi * (1 - (i + 1) / n) + 0.012
        q = lambda r, a: (x + math.cos(a) * r, cy - math.sin(a) * r * squeeze)
        t = 0.44 + 0.34 * math.cos((a0 + a1) / 2 - 2.3) + rng.normal(0, 0.06)
        cut = 0.40 if i in (5, 11) else 0.0                                               # the last stone of each end is broken off slantwise
        o0, o1 = r1 * rng.uniform(0.98, 1.03), r1 * rng.uniform(0.98, 1.03)
        if i == 11:
            pts = [q(o0, a0 + (a1 - a0) * 0.42), q(o1, a1), q(r0, a1), q(r0, a0 + (a1 - a0) * 0.12)]
        elif i == 5:
            pts = [q(o0, a0), q(o1, a1 + (a0 - a1) * 0.40), q(r0, a1 + (a0 - a1) * 0.08), q(r0, a0)]
        else:
            pts = [q(o0, a0), q(o1, a1), q(r0, a1), q(r0, a0)]
        p.shape(pts, wld_built.col(c, 0.12 + 0.7 * t), t)
        for _ in range(4):
            u, v = rng.uniform(0.15, 0.85 - cut, 2)
            z = np.array(pts[0]) * (1 - u) * (1 - v) + np.array(pts[1]) * u * (1 - v) + np.array(pts[2]) * u * v + np.array(pts[-1]) * (1 - u) * v
            p.dab(z[0], z[1], rng.uniform(0, 3), w * 0.35, w * 0.18, wld_built.col(c, 0.12 + 0.7 * t + rng.normal(0, 0.08)), t + rng.normal(0, 0.08), rng)
        p.limb([pts[0], pts[1]], 4.5, wld_built.col(c, 0.98), min(1.0, t + 0.3))
        p.limb([pts[1], pts[2]], 2.0, wld_built.col(c, 0.0), 0.0)
    if moss:
        for a in rng.uniform(1.95, 3.0, 7):
            z = (x + math.cos(a) * r1, cy - math.sin(a) * r1 * squeeze)
            g.clump(p, rng, z[0], z[1], rng.uniform(14, 34), 0.6, g.LEAF[leaf], 0.02, 5, 1.0)
            wld_herb.vines(p, rng, z[0] - 14, z[0] + 14, z[1] + 5, high * 0.22, leaf, 5)
    pic = p.get()
    for s, size in ((-1, 0.42), (1, 0.55)):
        _rubble(pic, rng, x + s * (wide / 2 - w / 2), y, w * 0.85, kind, moss, leaf, w * size, 5)
    for u, size in ((0.08, 1.05), (0.47, 0.80)):                                          # the two that fell, where the bow is open
        lay(pic, rock(rng, w * size * 1.35, w * size, kind, moss, leaf), int(x + u * (wide / 2 - w)), int(y + 14))
    return pic, {"foot": [x, y]}

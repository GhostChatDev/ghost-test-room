"""The brush of the painted worlds: colours, soft noise, a pad to draw on and a bristle brush that paints a picture over. Needs Pillow, numpy and scipy.

A painted picture here is an array [y, x, 5], numbers 0 to 1:  red, green, blue of the thing itself (as on a gray day), LIGHT (0 in the shade, 1 in the sun), cover.
The light is kept apart from the colour, so that one picture can be a morning and a night: the game mixes them (kit/world/wld_paint.gdshader), and lit() here does the same.

    pad = Pad(wide, high)           shapes, leaves, blades, limbs, bristle strokes; each with a colour and its light
    pic = pad.get()                 the picture; over(low, high) lays one on another
    pic = brushed(pic, flow, rng)   paints it again with strokes, large ones first, small ones only where the picture needs them
"""
import math

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

M1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929], [0.2119034982, 0.6806995451, 0.1073969566], [0.0883024619, 0.2817188376, 0.6299787005]], np.float32)
M2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468], [1.9779984951, -2.4285922050, 0.4505937099], [0.0259040371, 0.7827717662, -0.8086757660]], np.float32)
N1, N2 = np.linalg.inv(M1).astype(np.float32), np.linalg.inv(M2).astype(np.float32)


# --- numbers and colours ------------------------------------------------------------------------------------------------------------------
def hexa(c):
    c = c.lstrip("#")
    return np.array([int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def lab(rgb):
    a = np.where(rgb <= 0.04045, rgb / 12.92, ((np.maximum(rgb, 0) + 0.055) / 1.055) ** 2.4)
    return np.cbrt(np.maximum(a @ M1.T, 0)) @ M2.T


def rgb_of(oklab):
    a = np.clip((oklab @ N2.T) ** 3 @ N1.T, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055).astype(np.float32)


_ramps = {}


def ramp(colours, t):
    """The colours laid along 0..1 and read at t, mixed so that no gray mud comes between two hues."""
    key = tuple(colours)
    if key not in _ramps:
        knots = lab(np.array([hexa(c) for c in colours]))
        at = np.linspace(0, 1, len(colours))
        _ramps[key] = rgb_of(np.stack([np.interp(np.linspace(0, 1, 512), at, knots[:, i]) for i in range(3)], 1).astype(np.float32))
    return _ramps[key][np.uint16(np.clip(np.nan_to_num(t), 0, 1) * 511)]


def toward(colour, other, much):
    """One hex colour a little like another one, as hex."""
    c = rgb_of(lab(hexa(colour)) * (1 - much) + lab(hexa(other)) * much)
    return "%02x%02x%02x" % tuple(int(round(float(v) * 255)) for v in c)


def mix(a, b, t):
    t = np.asarray(t, np.float32)
    return a + (b - a) * (t[..., None] if t.ndim == 2 else t)


def smooth(t, a=0.0, b=1.0):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grid(shape):
    y, x = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32)
    return x, y


def blur(a, r, loop=False):
    s = (r, r) + (0,) * (a.ndim - 2)
    return ndimage.gaussian_filter(np.asarray(a, np.float32), s, mode=("nearest", "wrap", "nearest")[:a.ndim] if loop else "nearest", truncate=2.5)


def noise(shape, cell, rng, octaves=4, stretch=(1, 1), keep=0.5, loop=False):
    """Soft noise 0..1 (about, mean 0.5). cell: px of the largest blots. loop: the right end goes on at the left one."""
    out, weight, total = np.zeros(shape, np.float32), 1.0, 0.0
    for o in range(octaves):
        c = cell / 2 ** o
        if c < 1.5:
            break
        ch, cw = c * stretch[1], c * stretch[0]
        nx = max(1, int(round(shape[1] / cw)))
        small = rng.random((int(shape[0] / ch) + 4, (nx if loop else int(shape[1] / cw)) + 4)).astype(np.float32)
        if loop:
            small = small[:, np.arange(nx + 4) % nx]
            cw = shape[1] / nx
        out += weight * np.asarray(Image.fromarray(small).resize((shape[1], shape[0]), Image.BICUBIC, (1, 1, 1 + shape[1] / cw, 1 + shape[0] / ch)))
        total += weight
        weight *= keep
    return np.clip((out / total - 0.5) * 1.5 + 0.5, 0, 1)


def line_noise(n, cell, rng, octaves=4, keep=0.5, loop=False):
    """The same along one line."""
    return noise((4, n), cell, rng, octaves, keep=keep, loop=loop)[1]


def warped(a, dx, dy, loop=False):
    """The picture read at places that lie dx, dy away."""
    x, y = grid(a.shape[:2])
    at = [y + dy, x + dx]
    mode = "grid-wrap" if loop else "nearest"
    if loop:
        at[0] = np.clip(at[0], 0, a.shape[0] - 1)
    if a.ndim == 2:
        return ndimage.map_coordinates(a, at, order=1, mode=mode)
    return np.dstack([ndimage.map_coordinates(a[..., i], at, order=1, mode=mode) for i in range(a.shape[2])])


def fill(a, have):
    """Every px without a colour gets the soft mean of the coloured ones around it."""
    h, w = a.shape[:2]
    if min(h, w) < 2 or (h <= 2 and w <= 2):
        k = have[..., None].astype(np.float32)
        return np.where(k > 0, a, (a * k).sum((0, 1)) / max(float(k.sum()), 1e-6)).astype(np.float32)
    k = have.astype(np.float32)[..., None]
    H, W = h + h % 2, w + w % 2
    pad = ((0, H - h), (0, W - w), (0, 0))
    s, n = (np.pad(v, pad).reshape(H // 2, 2, W // 2, 2, -1).sum((1, 3)) for v in (a * k, k))
    small = fill(s / np.maximum(n, 1e-6), n[..., 0] > 0)
    big = np.dstack([np.asarray(Image.fromarray(small[..., i]).resize((W, H), Image.BILINEAR)) for i in range(a.shape[2])])
    return np.where(k > 0, a, big[:h, :w]).astype(np.float32)


def curve(points, n=24):
    """A soft line through points."""
    p = np.array([points[0]] + list(points) + [points[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        t = np.linspace(0, 1, n, endpoint=i == len(p) - 3)[:, None]
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(out)


# --- the pad ------------------------------------------------------------------------------------------------------------------------------
class Pad:
    """A see-through pad, drawn twice as large. Every mark has a colour (0..1, or a hex word) and a light."""

    def __init__(self, wide, high, k=2, loop=False):
        self.k, self.size, self.loop = k, (int(wide), int(high)), loop
        self.im = Image.new("RGBA", (self.size[0] * k, self.size[1] * k))
        self.li = Image.new("L", self.im.size)
        self.d, self.e = ImageDraw.Draw(self.im), ImageDraw.Draw(self.li)

    def shape(self, points, colour, light, alpha=255):
        p = np.asarray(points, float) * self.k
        c = hexa(colour) if isinstance(colour, str) else np.asarray(colour)
        f = tuple(int(v) for v in np.clip(c * 255 + 0.5, 0, 255)) + (alpha,)
        g = int(min(max(light, 0.0), 1.0) * 255)
        for by in self._ways(p):
            q = [tuple(v) for v in (p + (by, 0)).tolist()] if by else [tuple(v) for v in p.tolist()]
            if alpha < 255:
                self._glaze(q, f, g)
                continue
            self.d.polygon(q, fill=f)
            self.e.polygon(q, fill=g)

    def _glaze(self, q, f, g):
        """A shape one can see through: laid over what is there, it does not cut a hole into it."""
        xs, ys = [v[0] for v in q], [v[1] for v in q]
        x0, y0 = max(0, int(min(xs)) - 1), max(0, int(min(ys)) - 1)
        x1, y1 = min(self.im.size[0], int(max(xs)) + 2), min(self.im.size[1], int(max(ys)) + 2)
        if x1 <= x0 or y1 <= y0:
            return
        top = Image.new("RGBA", (x1 - x0, y1 - y0), f[:3] + (0,))
        ImageDraw.Draw(top).polygon([(x - x0, y - y0) for x, y in q], fill=f)
        box = (x0, y0, x1, y1)
        self.im.paste(Image.alpha_composite(self.im.crop(box), top), box)
        self.li.paste(g, box, top.getchannel("A"))

    def _ways(self, p):
        if not self.loop:
            return (0,)
        w, out = self.size[0] * self.k, [0]
        if p[:, 0].min() < 0:
            out.append(w)
        if p[:, 0].max() > w:
            out.append(-w)
        return out

    def leaf(self, x, y, angle, long_, wide, colour, light):
        """One dab of a small pointed brush."""
        c, s = math.cos(angle), math.sin(angle)
        q = ((-.5, 0), (-.2, .5), (.2, .42), (.5, 0), (.15, -.5), (-.25, -.4))
        self.shape([(x + u * long_ * c - v * wide * s, y + u * long_ * s + v * wide * c) for u, v in q], colour, light)

    def dab(self, x, y, angle, long_, wide, colour, light, rng):
        """One dab of a round brush with torn ends: blunt, never twice the same."""
        c, s = math.cos(angle), math.sin(angle)
        n = 9
        a = np.arange(n) / n * 2 * math.pi
        r = 1 + rng.uniform(-0.24, 0.20, n)
        u, v = np.cos(a) * r * long_ / 2, np.sin(a) * r * wide / 2
        self.shape(np.stack([x + u * c - v * s, y + u * s + v * c], 1), colour, light)

    def oval(self, x, y, angle, half_long, half_wide, colour, light):
        """A clean round form, for small things that are looked at closely: half its length, half its width."""
        a = np.linspace(0, 2 * np.pi, 28)
        u, v = np.cos(a) * half_long, np.sin(a) * half_wide
        self.shape(np.stack([x + u * np.cos(angle) - v * np.sin(angle), y + u * np.sin(angle) + v * np.cos(angle)], 1), colour, light)

    def blade(self, x, y, high, lean, wide, colour, light, light_top=None):
        """A blade of grass, bent over by lean px at its tip. The upper part may have its own light."""
        way = [(x + lean * u * u, y - high * u * (1 - 0.12 * u * min(abs(lean) / max(high, 1), 1.5)), wide * (1 - u) ** 0.8 / 2) for u in (0, 0.35, 0.7, 1)]
        self.shape([(a - w, b) for a, b, w in way] + [(a + w, b) for a, b, w in reversed(way)], colour, light)
        if light_top is not None:
            up = way[1:]
            self.shape([(a - w, b) for a, b, w in up] + [(a + w, b) for a, b, w in reversed(up)], np.clip((hexa(colour) if isinstance(colour, str) else colour) * 1.12, 0, 1), light_top)

    def limb(self, points, widths, colour, light):
        """A band along points; widths at each of them."""
        p, w = np.array(points, float), np.broadcast_to(np.array(widths, float), (len(points),))
        way = np.gradient(p, axis=0)
        n = np.stack([-way[:, 1], way[:, 0]], 1) / np.maximum(np.linalg.norm(way, axis=1), 1e-6)[:, None] * w[:, None] / 2
        self.shape(np.concatenate([p + n, (p - n)[::-1]]), colour, light)

    def stroke(self, points, wide, colour, light, rng, differs=0.05, dry=0.35, hairs=None):
        """One stroke of a flat bristle brush: each hair has its own tone and runs dry at its own place."""
        p = np.array(points, float)
        if len(p) < 4:
            p = curve(points, 6)
        way = np.gradient(p, axis=0)
        n = np.stack([-way[:, 1], way[:, 0]], 1) / np.maximum(np.linalg.norm(way, axis=1), 1e-6)[:, None]
        w = np.broadcast_to(np.array(wide, float), (len(p),))
        hairs = hairs or max(2, int(w.max() / 2.2))
        c = hexa(colour) if isinstance(colour, str) else np.asarray(colour)
        last = len(p) - 1
        for v in rng.permutation(np.linspace(-0.5, 0.5, hairs)):
            i = int(rng.uniform(0, dry * 0.4) * last)
            j = max(i + 2, last + 1 - int(rng.uniform(0, dry) * last))
            tone = rng.normal(0, differs)
            self.limb(p[i:j] + n[i:j] * (w[i:j] * v)[:, None], np.maximum(w[i:j] / hairs * 1.7, 0.7), np.clip(c * (1 + tone) + tone * 0.15, 0, 1), light + tone * 1.2)

    def get(self):
        """The picture [y, x, 5], small again; under the clear parts colour and light go on."""
        k, (w, h) = self.k, self.size
        a = np.dstack([np.asarray(self.im, np.float32), np.asarray(self.li, np.float32)]) / 255
        a = a[..., [0, 1, 2, 4, 3]]
        a[..., :4] *= a[..., 4:]
        a = a.reshape(h, k, w, k, 5).mean((1, 3))
        alpha = a[..., 4]
        a[..., :4] = fill(a[..., :4] / np.maximum(alpha, 1e-4)[..., None], alpha > 0.02)
        return a


def flat(shape, colour, light=0.5, cover=1.0):
    """A picture of one colour. colour, light and cover may be arrays of that size."""
    out = np.zeros(tuple(shape) + (5,), np.float32)
    out[..., :3] = hexa(colour) if isinstance(colour, str) else colour
    out[..., 3], out[..., 4] = light, cover
    return out


def over(low, high):
    """high laid on low."""
    d, b = high[..., 4:], low[..., 4:]
    a = d + b * (1 - d)
    return np.concatenate([(high[..., :4] * d + low[..., :4] * (b * (1 - d))) / np.maximum(a, 1e-5), a], -1).astype(np.float32)


# --- round bodies in light -------------------------------------------------------------------------------------------------------------
class Puffs:
    """Clouds: many soft balls lie over each other in a sheet of light (0 in the shade, 1 in the sun) and a sheet of cover."""

    def __init__(self, shape, rng, light=(-0.62, -0.66), rough=0.30, loop=False):
        self.t, self.a = np.zeros(shape, np.float32), np.zeros(shape, np.float32)
        self.rng, self.kinds, self.loop = rng, [], loop
        x, y = grid((160, 160))
        x, y = (x - 79.5) / 64, (y - 79.5) / 64
        for _ in range(14):
            r = np.hypot(x, y) * (1 + rough * (noise((160, 160), 60, rng, 4) - 0.5) * 2)
            z = np.sqrt(np.clip(1 - r * r, 0, 1))
            lit = 0.5 + 0.5 * (x * light[0] + y * light[1] + z * 0.35)
            edge = 0.06 + 0.42 * smooth(0.55 - lit, -0.1, 0.35)                 # a hard rim to the sun, a soft one in the shade
            self.kinds.append((np.clip(lit + (noise((160, 160), 30, rng, 3) - 0.5) * 0.30, 0, 1), np.clip((1 - r) / edge, 0, 1)))

    def put(self, x, y, r, light=0.0, strong=0.95, flat_=1.0, gain=1.0):
        t, a = self.kinds[self.rng.integers(len(self.kinds))]
        w, h = max(3, int(r * 2.5)), max(3, int(r * 2.5 * flat_))
        t, a = (np.asarray(Image.fromarray(v).resize((w, h), Image.BILINEAR)) for v in (t, a))
        wide = self.t.shape[1]
        for by in ((-wide, 0, wide) if self.loop else (0,)):
            x0, y0 = int(x - w / 2) + by, int(y - h / 2)
            u0, v0, u1, v1 = max(0, -x0), max(0, -y0), min(w, wide - x0), min(h, self.t.shape[0] - y0)
            if u1 <= u0 or v1 <= v0:
                continue
            c = a[v0:v1, u0:u1] * strong
            s = np.s_[y0 + v0:y0 + v1, x0 + u0:x0 + u1]
            self.t[s] += (np.clip((t[v0:v1, u0:u1] - 0.5) * gain + 0.5 + light, 0, 1) - self.t[s]) * c
            self.a[s] += (1 - self.a[s]) * c


# --- the brush ----------------------------------------------------------------------------------------------------------------------------


# --- the light of an hour, as the game mixes it ----------------------------------------------------------------------------------------------
def lit(pic, hour, haze=0.0):
    """Colours to look at. hour: {"key", "key_power", "shade", "shade_power", "haze"} out of kit/world/data/hours.json. The same sums as in wld_paint.gdshader."""
    p, l = pic[..., :3], pic[..., 3:4]
    bright = p * hexa(hour["key"]) * hour["key_power"]
    dark = p * hexa(hour["shade"]) * hour["shade_power"]
    c = dark + (bright - dark) * smooth(l, 0.12, 0.88)
    c = c + hexa(hour["key"]) * hour["key_power"] * 0.16 * smooth(l, 0.80, 1.0) * p
    return np.clip(c + (hexa(hour["haze"]) - c) * haze, 0, 1)


def show(pic, hour, back="808890", haze=0.0):
    """As a PIL picture on a flat ground."""
    a = pic[..., 4:]
    ground = back if isinstance(back, np.ndarray) else hexa(back)
    return Image.fromarray((np.clip(lit(pic, hour, haze) * a + ground * (1 - a), 0, 1) * 255 + 0.5).astype(np.uint8))

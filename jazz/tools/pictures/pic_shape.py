"""Reads one piece by its shape: where its joints are, whether it hangs straight, looks right, stands upright.

    p = Shape(rgba, name)      .rgba .start .end ([x, y], end may be None) .widths (px at both joints) .turned (degrees it was slanted) .mirrored
    p.length()                 px from joint to joint (foot, hand, head: the size of the thing)
    p.scale(k)  p.trim()       trim: cut to the content and 2 px around

A joint lies in the middle of the round end: as far from the tip as the limb is wide there, halved.
"""
import math

import numpy as np

import pic_body
import pic_key

SOLID = 128


def rows(a):
    """(rows that have something, left, right) of a mask."""
    ys = np.nonzero(a.any(1))[0]
    return ys, a.argmax(1)[ys], a.shape[1] - a[:, ::-1].argmax(1)[ys]


def round_end(a, top=True, most=0.5):
    """The middle of the round end of a mask: (x, y, half its width there)."""
    ys, left, right = rows(a)
    if not top:
        ys, left, right = ys[::-1], left[::-1], right[::-1]
    half, n = (right - left) / 2, len(ys)
    s = np.arange(n) + 0.5
    small = np.nonzero((s < half * 0.97)[: int(n * most)])[0]     # the last row that is still inside the round: a lone tip does not count
    i = min(int(small[-1]) + 1 if len(small) else 0, int(n * most))
    near = slice(max(i - 2, 0), i + 3)
    return float((left[near] + right[near]).mean() / 2), float(ys[i] + 0.5), float(half[near].mean())


def slant(a):
    """How far to turn it with the clock (-90..90 degrees) so that its long axis stands upright."""
    ys, xs = np.nonzero(a)
    x, y = xs - xs.mean(), ys - ys.mean()
    return math.degrees(0.5 * math.atan2(2 * (x * y).mean(), (y * y).mean() - (x * x).mean()))


class Shape:
    def __init__(self, rgba, name, upright=True):
        self.rgba, self.name, self.fact = rgba, name, pic_body.kind(name)
        self.on, self.base = self.fact["on"], name if name in pic_body.PIECES else name.split("_f")[0]
        self.turned, self.mirrored, self.upside, self.scaled = 0.0, False, False, 1.0
        self.first, self.marks = rgba, {}                          # marks: more places that go with the picture, like the eye
        if upright:
            self._upright()
        self.read()
        if self.base == "foot" and self.start[0] > self._middle() + 0.06 * self.rgba.shape[1]:
            self.rgba, self.mirrored = self.rgba[:, ::-1].copy(), True
            self.read()

    def mask(self):
        return self.rgba[..., 3] >= SOLID

    def _middle(self):
        _, left, right = rows(self.mask())
        return (left.min() + right.max()) / 2

    def _upright(self):
        if self.base == "foot":
            return self._flat_sole()
        if self.base not in pic_body.HANGING and self.on != "cloth":
            return
        least = {"trunk": 9, "coat": 12, "cape": 12}.get(self.base, 3 if self.on != "cloth" else 7)
        first = slant(self.mask())
        if abs(first) >= max(least, 4):
            self._turn(first)
        if self.base in pic_body.LIMBS:
            (x0, y0, w0), (x1, y1, w1) = round_end(self.mask()), round_end(self.mask(), False)
            if abs(first) > 60 and w1 > w0 * 1.1:                  # it lay flat, and its thick end is below now
                self._turn(180)
                (x0, y0, w0), (x1, y1, w1) = round_end(self.mask()), round_end(self.mask(), False)
            rest = math.degrees(math.atan2(x1 - x0, y1 - y0))
            if abs(rest) > 3 or self.turned and abs(rest) > 0.8:
                self._turn(rest)

    def _turn(self, degrees):
        self.turned += degrees                                     # always from the first picture, so it is softened only once
        self.rgba, _ = pic_key.turned(self.first, self.turned)

    def _flat_sole(self):
        a = self.mask()
        xs = np.nonzero(a.any(0))[0]
        low = a.shape[0] - a[::-1].argmax(0)[xs]
        part = slice(len(xs) // 6, -max(len(xs) // 6, 1))
        if len(xs) > 12:
            tilt = math.degrees(math.atan(np.polyfit(xs[part], low[part], 1)[0]))
            if 6 < abs(tilt) < 40:
                self._turn(-tilt)

    def read(self):
        """Finds the joints."""
        a, on = self.mask(), self.on
        ys, left, right = rows(a)
        tall, top, bottom = len(ys), float(ys[0]), float(ys[-1] + 1)
        mid = (left + right) / 2
        self.end, self.widths = None, (0.0, 0.0)
        if self.base in pic_body.LIMBS:
            (x0, y0, w0), (x1, y1, w1) = round_end(a), round_end(a, False)
            self.start, self.end, self.widths = [x0, y0], [x1, y1], (w0 * 2, w1 * 2)
        elif self.base == "trunk":
            x1, y1, w1 = round_end(a, False, 0.2)
            i = int(tall * 0.07)
            self.start, self.end, self.widths = [x1, y1], [float(mid[: i + 1].mean()), float(ys[i])], (0.0, w1 * 2)
        elif self.base in ("hat", "belt", "shield"):                # a hat sits on its lower edge, the others on their middle
            self.start = [float(mid[-max(tall // 6, 1):].mean()), bottom - tall * 0.1 if self.base == "hat" else (top + bottom) / 2]
        elif self.base in ("plume", "ears"):
            self.start = [float(mid[-max(tall // 8, 1):].mean()), bottom - tall * 0.08]
        elif self.base == "beard":
            self.start = [float(mid[: max(tall // 8, 1)].mean()), top + tall * 0.06]
        elif on == "head":
            x, y, w = round_end(a, False, 0.2)
            self.start, self.widths = [x, y], (w * 2, 0.0)
        elif on == "hand":
            x, y, w = round_end(a, True, 0.35)
            low = ys > ys[0] + tall * 0.45
            self.start, self.end, self.widths = [x, y], [float(mid[low].mean()), float(ys[low].mean())], (w * 2, 0.0)
        elif on == "foot":
            self._foot(ys, left, right, tall)
        elif on == "weapon":
            self._weapon(ys, left, right, mid, tall)
        else:
            i, j = int(tall * 0.06), int(tall * 0.9)
            self.start = [float(mid[: i + 1].mean()), top + tall * 0.06]
            self.end = [float((left[j:].min() + right[j:].max()) / 2), bottom - tall * 0.03]
            self.widths = (float(right[i] - left[i]), 0.0)

    def _foot(self, ys, left, right, tall):
        width = right - left
        top = int(np.argmax(width > 0.4 * np.median(width[: max(tall // 3, 1)])))                                          # a stray row or a loop on top of a shoe is no ankle
        i = top + int(np.clip(np.argmax(np.arange(tall - top) + 0.5 >= width[top:] / 2 * 0.97), 1, tall * 0.5))
        x, wide = float(left[i] + right[i]) / 2, right.max() - left.min()
        if right[i] - left[i] > wide * 0.62:                       # a flat shoe without a shaft: the ankle is over the heel
            heel_left = right[: i + 1].mean() - left.min() < right.max() - left[: i + 1].mean()
            x = left.min() + wide * 0.28 if heel_left else right.max() - wide * 0.28
        self.start, self.widths = [x, float(ys[i])], (float(min(right[i] - left[i], wide * 0.5)), 0.0)

    def _guard(self, width):
        """How far up (0..0.45) the widest place of the lower part is, if it is a guard; else None."""
        n = len(width)
        part = width[::-1][: int(n * 0.45)]
        i = int(part.argmax())
        near = np.nonzero(part > part.max() * 0.7)[0]
        i = int(near[near >= i - n * 0.06].mean())
        grip = part[: max(int(i * 0.8), 1)]
        return i if i > n * 0.06 and np.median(grip) < part.max() * 0.62 else None

    def _weapon(self, ys, left, right, mid, tall):
        width = right - left
        guard = self._guard(width)
        if guard is None and self._guard(width[::-1]) is not None and not self.upside:
            self._turn(180)
            self.upside = True
            return self.read()
        up = guard / 2 if guard else tall * 0.22
        at = tall - 1 - int(up)
        self.start = [float(mid[max(at - 3, 0):at + 4].mean()), float(ys[at])]
        self.end = [float(mid[:3].mean()), float(ys[0])]

    # --- measures -------------------------------------------------------------------------------------------------------------------
    def length(self):
        if self.base in ("head", "foot", "hand", "hand_f") or self.end is None:
            ys, left, right = rows(self.mask())
            return float(self.start[1] - ys[0]) if self.base == "head" else float(right.max() - left.min()) if self.base == "foot" else float(len(ys))
        return math.dist(self.start, self.end)

    def bend(self):
        """How far the middle line of a limb leaves the straight line between its joints, as a share of its length."""
        if self.base not in pic_body.LIMBS:
            return 0.0
        ys, left, right = rows(self.mask())
        ys, middle = ys[(ys >= self.start[1]) & (ys <= self.end[1])], ((left + right) / 2)[(ys >= self.start[1]) & (ys <= self.end[1])]
        n = max(len(ys) // 12, 1)                                   # a fold or a buckle on one side is no bend
        off = np.convolve(middle - np.interp(ys, [self.start[1], self.end[1]], [self.start[0], self.end[0]]), np.ones(n) / n, "valid") if len(ys) >= n else np.zeros(1)
        return float(np.abs(off).max()) / max(self.length(), 1)

    def ankle(self):
        return float(np.nonzero(self.mask().any(1))[0][-1] + 1 - self.start[1])

    def scale(self, k):
        self.rgba = pic_key.resized(self.rgba, k)
        self.start, self.end = ([v * k for v in p] if p else None for p in (self.start, self.end))
        self.marks = {n: [v * k for v in p] for n, p in self.marks.items()}
        self.widths, self.scaled = tuple(w * k for w in self.widths), self.scaled * k

    def mirror(self):
        self.rgba, self.mirrored = self.rgba[:, ::-1].copy(), not self.mirrored
        self.start, self.end = ([self.rgba.shape[1] - p[0], p[1]] if p else None for p in (self.start, self.end))

    def trim(self, border=2):
        seen = self.rgba[..., 3] > 10
        ys, xs = np.nonzero(seen.any(1))[0], np.nonzero(seen.any(0))[0]
        x0, y0 = int(xs[0]) - border, int(ys[0]) - border
        h, w = int(ys[-1]) + 1 + border - y0, int(xs[-1]) + 1 + border - x0
        out = np.zeros((h, w, 4), np.uint8)
        out[border:-border, border:-border] = self.rgba[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
        out[..., 3][out[..., 3] <= 10] = 0
        self.rgba = pic_key.bleed(out)
        self.start, self.end = ([p[0] - x0, p[1] - y0] if p else None for p in (self.start, self.end))
        self.marks = {n: [p[0] - x0, p[1] - y0] for n, p in self.marks.items()}
        return self


def looks_left(head, hand):
    """Which way a head looks, by the skin (its colour is that of the hand): the face lies in front, the hair behind. None: nobody can tell."""
    skin = np.median(hand.rgba[hand.mask()][:, :3].astype(np.float32), 0)
    a = head.mask()
    ys, xs = np.nonzero(a)
    up = ys < ys.min() + (ys.max() - ys.min()) * 0.78                         # without the neck
    ys, xs = ys[up], xs[up]
    d = head.rgba[ys, xs, :3].astype(np.float32) - skin
    light = d.mean(1, keepdims=True)
    face = (np.abs(d - light).max(1) < 20) & (np.abs(light[:, 0]) < 70)
    if not 0.08 < face.mean() < 0.85:
        return None
    side = (xs[face].mean() - xs.mean()) / (xs.max() - xs.min())
    return None if abs(side) < 0.03 else bool(side < 0)

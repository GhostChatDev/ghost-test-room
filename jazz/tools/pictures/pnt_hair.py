"""Hair of painted people: a cap that follows the head and locks laid over it, each a bent, tapered strand as a brush would set it.

Styles: braid, bun, short, long, bald, topknot, curls; beard: short, long. Long parts hang on chains and swing.
"""
import numpy as np
from scipy.spatial import cKDTree

import pnt_mesh as M
from pnt_mesh import Piece
from pnt_hang import chain, hang_weight


LINE = 27                                       # degrees over the middle of the head where the hair begins above the forehead


class Scalp:
    """The head seen from its middle: how far it reaches in every direction."""

    def __init__(self, f):
        b = f.body
        k = b.share("head") > 0.7
        p = b.pos[k]
        eye = (b.mark["eye_l.mid"] + b.mark["eye_r.mid"]) / 2
        self.eye = eye
        self.high = p[:, 1].max() - eye[1]                      # eye to crown
        self.mid = np.array([0, eye[1] + self.high * 0.18, (p[:, 2].min() + eye[2]) / 2])
        d = p - self.mid
        self.r = np.linalg.norm(d, axis=1)
        self.tree = cKDTree(d / self.r[:, None])

    def dir(self, az, el):
        a, e = np.radians(az), np.radians(el)
        return np.stack([np.sin(a) * np.cos(e), np.sin(e) * np.ones_like(a), np.cos(a) * np.cos(e)], -1)

    def at(self, az, el, lift=0.0):
        """A place over the head: az 0 before her, 90 at her left ear, 180 behind; el 90 is the crown."""
        d = self.dir(np.asarray(az, float), np.asarray(el, float))
        dist, i = self.tree.query(d, 6)
        k = 1 / (dist + 0.02)
        r = (self.r[i] * k).sum(-1) / k.sum(-1)
        return self.mid + d * (r + lift)[..., None]


def line_of_hair(az, bald=0.0):
    """Lowest elevation of hair round the head, in degrees."""
    a = np.abs(np.asarray(az, float))
    return np.interp(a, [0, 25, 48, 62, 78, 95, 115, 180], [LINE + (78 - LINE) * bald, LINE - 1 + (76 - LINE) * bald, 24 + 30 * bald, 12, 2, 2, -28, -36])


def cap(f, s, stuff, lift=0.009, bald=0.0):
    b = f.body
    d = b.pos - s.mid
    r = np.linalg.norm(d, axis=1)
    az = np.degrees(np.arctan2(d[:, 0], d[:, 2]))
    el = np.degrees(np.arcsin(np.clip(d[:, 1] / np.maximum(r, 1e-9), -1, 1)))
    m = np.minimum((el - line_of_hair(az, bald)) * 0.0015, (b.share("head", "neck") - 0.6) * 0.05)
    p = M.shell(b, m, lift, stuff, 10, least=lift * 0.6, thick=0.008)
    q = p.pos - s.mid
    top = s.at(170, 40) - s.mid
    p.flow = np.cross(np.cross(q, top - q), q)
    
    return f.add(p, "hair")


def lock(f, stuff, path, wide, flat=0.42, weight=None, n=8, hint=None, root=0.7, end=0.05, group="hair", line=0.7, around=6):
    path = M.bend(path, n)
    k = np.linspace(0, 1, n)
    w = wide * np.interp(k, [0, 0.12, 0.45, 0.8, 1], [root, 0.95, 1.0, 0.62, end])
    if hint is None:
        hint = path[0] - f.scalp.mid
    q, t, par = M.tube(path, w, w * flat, around, hint, True, None)
    p = Piece(stuff, q, t, f.one(len(q), "head") if weight is None else weight(par[:, 0]), path[-1] - path[0], line=line)
    d = np.gradient(path, axis=0)
    p.flow = d[np.clip(np.round(par[:, 0] * (n - 1)).astype(int), 0, n - 1)]
    p.param = par
    return f.add(p, group)


def over(s, points, lift):
    """A path over the head through (az, el) or (az, el, lift) places."""
    return [s.at(p[0], p[1], p[2] if len(p) > 2 else lift) for p in points]


def braid(f, s, stuff, tie, length=0.30, thick=0.020, start=(180, -8), name="braid", out=0.022):
    a = s.at(start[0], start[1], out)
    n = 25
    d = np.array([0, -1.0, -0.10])
    d /= np.linalg.norm(d)
    path = np.array([a + d * length * k for k in np.linspace(0, 1, n)])
    path[:, 2] -= 0.018 * np.sin(np.linspace(0, 1.4, n))
    bones = 5
    ids = chain(f, name, "hair", "head", [path[int(round(i * (n - 1) / bones))] for i in range(bones + 1)])
    f.wide()
    k = np.linspace(0, 1, n)
    for turn in range(3):                       # three strands that cross
        ph = k * 2 * np.pi * 3.2 + turn * 2 * np.pi / 3
        w = thick * (1 - 0.45 * k)
        q = path + np.stack([np.sin(ph) * w * 0.55, 0 * k, np.cos(ph * 2) * w * 0.32], 1)
        ww = w * 0.72 * np.interp(k, [0, 0.05, 0.93, 1], [0.7, 1, 1, 0.8])
        qq, t, par = M.tube(q, ww, ww * 0.75, 7, (0, 0, -1), True)
        p = Piece(stuff, qq, t, hang_weight(f, ids, par[:, 0], "head", 0.08), d, line=0.8)
        dd = np.gradient(q, axis=0)
        p.flow = dd[np.clip(np.round(par[:, 0] * (n - 1)).astype(int), 0, n - 1)]
        p.param = par
        p.loose[:] = par[:, 0]
        f.add(p, "hair")
    e = path[-1]
    q, t, par = M.tube([e - d * 0.012, e + d * 0.012], thick * 0.66, thick * 0.55, 8, (0, 0, -1), True)
    f.add(Piece(tie, q, t, f.one(len(q), "%s_%d" % (name, bones - 1)), (1, 0, 0)), "hair")
    for i in range(4):                          # the brush at its end
        off = np.array([np.sin(i * 1.6), 0, np.cos(i * 1.6)]) * 0.007
        lock(f, stuff, [e + off * 0.5, e + d * 0.03 + off * 1.4, e + d * (0.055 + 0.006 * i) + off * 0.6], 0.010, 0.7, lambda x: f.one(len(x), "%s_%d" % (name, bones - 1)), 6, (0, 0, -1))


def hair(f, style, stuff, tie="tie", seed=2, length=None, thick=None):
    if style == "none":
        return
    s = f.scalp = Scalp(f)
    rng = np.random.default_rng(seed)
    h = s.high                                   # eye to crown: the measure of all locks
    if style == "bald":
        c = cap(f, s, stuff, 0.004, 1.0)
        for side in (-1, 1):
            for i in range(7):
                az = side * (72 + i * 17)
                lock(f, stuff, over(s, [(az, 14 - i * 2), (az + side * 5, -6 - i * 2), (az + side * 8, -24 - i * 2, 0.016)], 0.006), 0.016, 0.5, line=0.5)
        return
    lift = {"curls": 0.016, "short": 0.010}.get(style, 0.010)
    cap(f, s, stuff, lift)
    if style in ("braid", "bun", "topknot"):
        goal = {"braid": (180, -6), "bun": (180, 28), "topknot": (180, 74)}[style]
        # the parting is a seam, not a gap: one flat strand lies under it from the forehead to the nape
        lock(f, stuff, over(s, [(0, line_of_hair(0) + 2, 0.000), (0, 52, 0.012), (0, 74, 0.0165), (180, 72, 0.0165), (180, goal[1] + 18, 0.010)], 0.01), h * 0.26, 0.30, n=15, root=0.6, end=0.6, line=0.0)
        for side in (-1, 1):
            for i, (az, el) in enumerate([(8, 36), (20, 34), (33, 32), (46, 29), (58, 23), (70, 12), (84, 6), (100, 0), (118, -18), (138, -30), (158, -33)]):
                az = az * side
                q = [(az, el - 3, 0.004), (az + side * (14 + i), el + (14 if i < 5 else 6), 0.014), (side * (120 + 4 * i) if i < 7 else az + side * 8, (goal[1] + 34 - 2 * i) if i < 7 else el * 0.5 + goal[1] * 0.5, 0.013), (goal[0] * side - side * 8, goal[1], 0.012)]
                lock(f, stuff, over(s, q, 0.01), h * rng.uniform(0.17, 0.23), 0.34, n=18, root=0.55, end=0.5)
        # a few that got away
        for az, el, dx, dl, w in ((12, 33, 20, 0.70, 0.050), (17, 34, 31, 1.05, 0.065), (21, 33, 38, 1.35, 0.045), (-20, 32, -26, 1.00, 0.055), (-25, 31, -36, 1.45, 0.045), (4, 34, 17, 0.35, 0.040)):
            a = over(s, [(az, el + 5, 0.006), (az + dx * 0.45, el - 5, 0.016), (az + dx, el - 27, 0.013)], 0.01)
            a.append(a[-1] + np.array([0.003 * np.sign(dx), -0.35 * h * dl, -0.004]))
            lock(f, stuff, a, h * w, 0.6, n=11, root=0.7, end=0.04, line=0.45)
        if style == "braid":
            braid(f, s, stuff, tie, length or 0.30, thick or 0.021)
        else:
            c = s.at(*goal, 0.030 if style == "bun" else 0.036)
            r = h * (0.52 if style == "bun" else 0.42)
            for i in range(7):
                a = i / 7 * 2 * np.pi
                o = (c - s.mid) / np.linalg.norm(c - s.mid)
                u = np.cross(o, (1, 0, 0))
                u /= np.linalg.norm(u)
                v = np.cross(o, u)
                ring = [c + r * 0.55 * (np.cos(a + x) * u + np.sin(a + x) * v) + o * r * 0.35 * np.sin(x * 1.4) for x in np.linspace(0, 2.4, 5)]
                lock(f, stuff, ring, r * 0.50, 0.75, hint=o, n=8, root=0.7, end=0.5)
            q, t = M.ball(c, (r * 0.72,) * 3, 8, 12)
            f.add(Piece(stuff, q, t, f.one(len(q), "head"), (1, 0, 0)), "hair")
        return
    if style == "short":
        crown = (170, 66)
        for ring, el0, n in ((0, 62, 7), (1, 42, 12), (2, 20, 14)):
            for i in range(n):
                az = -180 + 360 * (i + 0.5 * (ring % 2)) / n + rng.uniform(-6, 6)
                a = abs(az)
                low = float(line_of_hair(az))
                if el0 < low - 6:
                    continue
                e1 = max(low + 2, el0 - 30)
                sweep = 16 * np.sign(az + 1e-3) * (1 if a < 90 else 0.3)
                pts = [(az, el0 + 16, 0.006), (az + sweep * 0.5, (el0 + e1) / 2 + 6, 0.018), (az + sweep, e1, 0.013 + 0.006 * (a < 60)), (az + sweep * 1.4, e1 - 12, 0.016)]
                lock(f, stuff, over(s, pts, 0.01), h * rng.uniform(0.22, 0.30), 0.40, n=8, root=0.6, end=0.05)
        return
    if style == "long":
        length = length or 0.20
        for i, az in enumerate(np.linspace(-168, 168, 17)):
            a, side = abs(az), np.sign(az)
            top = (side * max(8, a * 0.55), 70, 0.008)
            if a < 40:
                lock(f, stuff, over(s, [(side * 5, 64, 0.008), (az * 1.3, 48, 0.02), (side * (58 + 0.4 * a), 24, 0.02), (side * (74 + 0.3 * a), -8, 0.018), (side * 82, -34, 0.02)], 0.01), h * 0.25, 0.36, n=11, root=0.6, end=0.05)
                continue
            q = over(s, [top, (az, 40, 0.017), (az, 5, 0.02), (az, -28, 0.026)], 0.01)
            e = q[-1] + np.array([0.012 * side * (a < 150), -length, -0.012 * (a > 90)]) * rng.uniform(0.85, 1.1)
            ids = chain(f, "hair%d" % i, "hair", "head", [q[-2], (q[-2] + e) / 2, e], short=True)
            f.wide()
            lock(f, stuff, q + [(q[-1] + e) / 2 + rng.normal(0, 0.004, 3), e], h * rng.uniform(0.24, 0.32), 0.40, lambda x, ids=ids: hang_weight(f, ids, np.clip((x - 0.42) / 0.58, 0, 1), "head", 0.12), n=13, root=0.55, end=0.05)
        return
    if style == "curls":
        for i in range(46):
            el = np.degrees(np.arcsin(rng.uniform(-0.45, 1.0)))
            az = (i * 137.5) % 360 - 180
            if el < float(line_of_hair(az)) - 3:
                continue
            c = s.at(az, el, h * rng.uniform(0.14, 0.24))
            q, t = M.ball(c, h * rng.uniform(0.17, 0.25, 3), 6, 9)
            f.add(Piece(stuff, q, t, f.one(len(q), "head"), rng.normal(0, 1, 3), line=0.7), "hair")


def beard(f, stuff, long=0.05, moustache=True, seed=4):
    """Locks from the jaw down."""
    s = f.scalp if hasattr(f, "scalp") else Scalp(f)
    f.scalp = s
    b = f.body
    rng = np.random.default_rng(seed)
    face = b.share("head") > 0.7
    pts = b.pos[face]
    h = s.high
    for row, (el, n, k) in enumerate(((-30, 13, 0.45), (-38, 13, 0.7), (-46, 13, 0.9), (-55, 11, 1.1), (-64, 8, 1.2))):
        for i in range(n):
            az = np.linspace(-72 + row * 7, 72 - row * 7, n)[i] + rng.uniform(-3, 3)
            if row == 0 and abs(az) < 34:                 # the mouth stays free
                continue
            a = s.at(az, el + abs(az) * 0.30, 0.0)
            o = s.dir(np.array(az), np.array(el * 0.4))
            e = a + np.array([0, -1, 0]) * long * k * (1 - 0.35 * abs(az) / 66) + o * 0.010
            side = np.cross((0, 1, 0), o) * rng.uniform(-0.006, 0.006)
            lock(f, stuff, [a - o * 0.004, a * 0.6 + e * 0.4 + o * 0.009 + side, e - side], h * rng.uniform(0.085, 0.12), 0.6, n=8, hint=o, root=0.75, line=0.35)
    if moustache:
        tip = pts[np.abs(pts[:, 0]) < 0.006]
        nose = tip[tip[:, 2].argmax()]
        for side in (-1, 1):
            for k in range(2):
                a = nose + np.array([side * 0.003, -h * (0.20 + 0.03 * k), -0.010])
                lock(f, stuff, [a, a + np.array([side * h * 0.18, -h * 0.05, 0.002]), a + np.array([side * h * 0.36, -h * (0.17 + 0.05 * k), -0.012])], h * 0.075, 0.7, n=8, hint=(0, 0, 1), root=0.7, line=0.4)

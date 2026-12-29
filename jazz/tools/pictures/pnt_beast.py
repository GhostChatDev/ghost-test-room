"""Figures that are no people: the lantern moth, the nibbler of the marsh, the husk that flies. Same paint, same file, bones of their own.

Length 1 is their whole height; x their left, y up, z where they look. kit/paint (PntBeast) knows how each of the three moves.
"""
import numpy as np

import pnt_mesh as M
import pnt_wear as W
from pnt_body import Bones
from pnt_brush import bright, mix, noise, rgb, shadow, soft
from pnt_mesh import Piece
from pnt_read import number
import pnt_hang


class Nobody:
    """Stands where a person has a body: no points, only bones."""

    def __init__(self):
        self.bones = Bones()
        self.pos = np.zeros((0, 3))
        self.tri = np.zeros((0, 3), int)
        self.weight = np.zeros((0, 0))
        self.mark = {}

    def share(self, *names):
        return np.zeros(0)


def make(kind, d, told):
    f = W.Figure(Nobody(), int(number(d.get("seed", {}), "number", 1, 0, 9999, told, "seed")))
    f.stuffs = {}
    f.extra = {"paint": []}
    f.holds = "none"
    return {"moth": moth, "nibbler": nibbler, "flitter": flitter}[kind](f, d)


def _stuff(f, name, kind, colour, **more):
    f.stuffs[name] = dict({"kind": kind, "colour": colour}, **more)
    return name


def _ball(f, stuff, bone, mid, size, rows=11, cols=16, shape=None, group="", **more):
    q, t = M.ball((0, 0, 0), (1, 1, 1), rows, cols)
    if shape is not None:
        q = shape(q)
    p = Piece(stuff, q * size + np.asarray(mid, float), t, f.one(len(q), bone), **more)
    p.param = q[:, :2].copy()
    return f.add(p, group or bone)


def _tube(f, stuff, bone, path, wide, deep=None, around=9, n=10, weight=None, group="", line=1.0, hint=(0, 0, 1)):
    path = M.bend(path, n)
    k = np.linspace(0, 1, n)
    w = np.interp(k, np.linspace(0, 1, len(wide)), wide)
    q, t, par = M.tube(path, w, w * 0.9 if deep is None else np.interp(k, np.linspace(0, 1, len(deep)), deep), around, hint, True)
    d = np.gradient(path, axis=0)
    p = Piece(stuff, q, t, f.one(len(q), bone) if weight is None else weight(par[:, 0]), line=line)
    p.flow = d[np.clip(np.round(par[:, 0] * (n - 1)).astype(int), 0, n - 1)]
    p.param = par
    return f.add(p, group or bone)


def _eye(f, bone, at, r, look, iris, lid=None, white="#f3ecd8"):
    """A round eye that looks along `look`, painted with a big dark middle."""
    _stuff(f, "eye", "eye", white)
    at, look = np.asarray(at, float), np.asarray(look, float) / np.linalg.norm(look)
    q, t = M.ball(at, (r, r, r), 11, 16)
    p = Piece("eye", q, t, f.one(len(q), bone), line=0.7, fine=2.0)
    f.add(p, "eye")

    def paint(piece, P, N, Q, c):
        if piece is not p:
            return c
        v = (P - at) / r
        a = np.arccos(np.clip(v @ look, -1, 1))
        c = shadow(c, 0.5 * soft(v[:, 1], 0.1, 0.9))
        c = mix(c, rgb(iris), soft(0.78 - a, 0, 0.08))
        c = mix(c, np.array([0.06, 0.03, 0.06]), soft(0.50 - a, 0, 0.08))
        s = look + [0.32, 0.38, 0.1]
        s /= np.linalg.norm(s)
        return mix(c, np.ones(3), soft(0.20 - np.arccos(np.clip(v @ s, -1, 1)), 0, 0.05))
    f.extra["paint"].append(paint)
    return p


def _wing(f, name, stuff, parent, root, side, long, chord, back=0.0, rise=0.0, ragged=0.0, thick=0.008, rows=10, cols=8, paint=None):
    """A leaf of a wing: it lies flat to the side at rest. chord(u) -> (how far to the front, how far to the back) at u along it."""
    root = np.asarray(root, float)
    mid = root + [side * long * 0.5, rise * 0.5, -back * 0.5]
    end = root + [side * long, rise, -back]
    a = f.bone(name, parent, root, mid)
    b = f.bone(name + "_tip", name, mid, end)
    f.wide()
    u, v = np.meshgrid(np.linspace(0, 1, rows), np.linspace(0, 1, cols), indexing="ij")
    fr, bk = chord(u)
    z = fr + (-bk - fr) * v
    z = z - back * u - ragged * np.sin(u * 40) * v ** 3 * (u > 0.1)
    x = side * long * u * (1 - 0.10 * (v - 0.35) ** 2)
    y = rise * u + 0.05 * long * np.sin(u * np.pi) - 0.10 * long * (v - 0.4) ** 2 * u
    pos = np.stack([x, y, z], -1).reshape(-1, 3) + root
    tri = M.grid(rows, cols, False)
    n = M.normals(pos, tri)
    if n[:, 1].sum() < 0:
        tri, n = tri[:, ::-1], -n
    k = np.clip((u.reshape(-1) - 0.30) / 0.4, 0, 1)
    w = np.zeros((len(pos), len(f.bones.names)))
    w[:, a], w[:, b] = 1 - k, k
    q, t, w, ex = M.hem(pos, tri, w, n, thick)
    under = Piece(stuff, pos - n * thick, tri[:, ::-1], w[:len(pos)], (side, 0, -0.3))
    top = Piece(stuff, q, t, w, (side, 0, -0.3))
    par = np.stack([u.reshape(-1), v.reshape(-1)], 1)
    under.param = par
    top.param = np.vstack([par, par])[np.concatenate([np.arange(len(pos)), ex])]
    for p in (top, under):
        f.add(p, name)
    if paint:
        f.extra["paint"].append(lambda piece, P, N, Q, c: paint(Q, P, c) if piece is top or piece is under else c)


def _cord(f, name, kind, stuff, parent, start, way, long, wide, bones=4, tip=0.2, around=6):
    """A chain that hangs or trails: roots, a tail, feelers."""
    way = np.asarray(way, float) / np.linalg.norm(way)
    start = np.asarray(start, float)
    pts = [start + way * long * i / bones + np.array([0, 0, 0.0]) for i in range(bones + 1)]
    ids = pnt_hang.chain(f, name, kind, parent, pts)
    f.wide()
    n = bones * 3 + 1
    return _tube(f, stuff, parent, pts, [wide, wide * 0.8, wide * tip], n=n, around=around, weight=lambda t: pnt_hang.hang_weight(f, ids, t, parent, 0.05), group=name)


# --- the companion ------------------------------------------------------------------------------------------------------------------

def moth(f, d):
    c = lambda w, n=None, u=None: (d.get(w, {}).get(n) if n else d.get(w, {}).get("colour")) or u
    fur = _stuff(f, "fur", "hair", c("skin", u="#efe2c4"), second=c("skin", "second", "#c9a878"), stroke=1.6)
    dark = _stuff(f, "dark", "shell", c("shell", u="#4a3a4a"))
    wing = _stuff(f, "wing", "wing", c("wings", u="#e9dcb8"), stroke=1.6)
    glow = _stuff(f, "glow", "glow", c("glow", u="#ffcf6a"), stroke=2.0)
    brass = _stuff(f, "brass", "metal", c("glow", "edge", "#b98a3e"))
    f.bone("body", "", (0, 0.58, 0), (0, 0.58, 0.2))
    f.bone("head", "body", (0, 0.66, 0.13), (0, 0.72, 0.30))
    f.bone("lamp", "body", (0, 0.50, -0.06), (0, 0.10, -0.14))
    f.wide()
    _ball(f, fur, "body", (0, 0.58, 0.0), (0.135, 0.145, 0.165), 11, 16, lambda q: q * (1 + 0.06 * np.sin(q[:, :1] * 14) * np.sin(q[:, 1:2] * 13)))
    # a ruff of fur
    for i, a in enumerate(np.linspace(0, 2 * np.pi, 13)[:-1]):
        o = np.array([np.sin(a), np.cos(a), 0])
        _tube(f, fur, "body", [np.array([0, 0.61, 0.07]) + o * 0.08, np.array([0, 0.61, 0.10]) + o * 0.155, np.array([0, 0.60, 0.05]) + o * 0.205], [0.05, 0.045, 0.004], n=6, around=6, line=0.8)
    _ball(f, fur, "head", (0, 0.70, 0.20), (0.115, 0.105, 0.105), 10, 14)
    for s in (1, -1):
        _eye(f, "head", (s * 0.082, 0.715, 0.235), 0.058, (s * 0.75, 0.1, 0.8), c("eyes", u="#3a2436"), white="#2c1d2c")
        name = "feeler_%s" % ("l" if s > 0 else "r")
        pts = [np.array([s * 0.04, 0.785, 0.22]), np.array([s * 0.10, 0.93, 0.26]), np.array([s * 0.20, 1.02, 0.22])]
        f.bone(name, "head", pts[0], pts[2])
        f.wide()
        _tube(f, dark, name, pts, [0.012, 0.010, 0.005], n=8, around=6)
        path = M.bend(pts, 8)
        for i in range(2, 8):                       # like small ferns
            for q in (1, -1):
                e = path[i] + np.array([s * 0.03, 0.01, q * 0.05]) * (1.15 - 0.09 * i)
                _tube(f, dark, name, [path[i], e], [0.008, 0.003], n=3, around=5, line=0.4)
        for z in (0.05, -0.02):                    # legs, drawn up
            _tube(f, dark, "body", [(s * 0.05, 0.50, z + 0.04), (s * 0.10, 0.42, z + 0.09), (s * 0.07, 0.35, z + 0.05)], [0.014, 0.010, 0.006], n=6, around=6)
    # the lantern: a glowing belly in a small cage
    at = np.array([0, 0.30, -0.10])
    _ball(f, glow, "lamp", at, (0.115, 0.150, 0.115), 12, 16, line=0.5)
    for i in range(6):
        a = i / 6 * 2 * np.pi + 0.3
        o = np.array([np.sin(a), 0, np.cos(a)])
        _tube(f, brass, "lamp", [at + [0, 0.155, 0] + o * 0.04, at + [0, 0.07, 0] + o * 0.115, at + [0, -0.06, 0] + o * 0.118, at + [0, -0.155, 0] + o * 0.03], [0.010, 0.011, 0.010], n=9, around=6, line=0.7)
    _ball(f, brass, "lamp", at + [0, 0.165, 0.0], (0.062, 0.028, 0.062), 7, 12)
    _ball(f, brass, "lamp", at + [0, -0.165, 0.0], (0.045, 0.030, 0.045), 7, 12)
    _cord(f, "tassel", "ribbon", _stuff(f, "tassel", "cloth", c("sash", u="#2f7f86"), mud=0), "lamp", at + [0, -0.18, 0], (0, -1, -0.2), 0.20, 0.020, 3, 0.9)
    teal, warm, deep = rgb(c("wings", "second", "#2f7f86")), rgb(c("wings", "edge", "#d8883a")), rgb("#3a2a3a")

    def spots(Q, P, col):
        u, v = Q[:, 0], Q[:, 1]
        col = mix(col, teal, 0.75 * soft(u + 0.12 * np.sin(v * 9), 0.70, 0.80))
        col = mix(col, deep, 0.75 * soft(0.022 - np.abs(u + 0.12 * np.sin(v * 9) - 0.70), 0, 0.012))
        r = np.hypot((u - 0.52) * 1.5, v - 0.55)
        col = mix(col, deep, soft(0.20 - r, 0, 0.02) * 0.9)
        col = mix(col, warm, soft(0.165 - r, 0, 0.02))
        col = mix(col, rgb("#fff3cf"), soft(0.07 - r, 0, 0.02))
        rib = np.abs(np.sin((v - 0.3) * 13 / (0.35 + u)))
        return shadow(col, 0.30 * soft(0.10 - rib, 0, 0.08) * soft(u, 0.05, 0.2))
    for s, n in ((1, "l"), (-1, "r")):
        _wing(f, "wing_" + n, wing, "body", (s * 0.09, 0.66, 0.02), s, 0.62, lambda u: (0.05 + 0.13 * np.sin(u * 2.6) - 0.05 * u, 0.06 + 0.33 * np.sin(np.minimum(u * 1.25, 1) * 2.45) * (1 - 0.35 * u)), back=0.05, rise=0.10, ragged=0.012, paint=spots)
        _wing(f, "low_" + n, wing, "body", (s * 0.08, 0.56, -0.05), s, 0.42, lambda u: (0.03 + 0.09 * np.sin(u * 3.0), 0.05 + 0.26 * np.sin(np.minimum(u * 1.2, 1) * 2.4)), back=0.20, rise=-0.06, ragged=0.012, paint=spots)
    f.marks = {"eye": [0, 0.715, 0.235], "mouth": [0, 0.66, 0.30], "crown": 1.0, "middle": 0.55}
    return f


# --- the nibbler of the marsh ----------------------------------------------------------------------------------------------------------

def nibbler(f, d):
    c = lambda w, n=None, u=None: (d.get(w, {}).get(n) if n else d.get(w, {}).get("colour")) or u
    hide = _stuff(f, "hide", "shell", c("skin", u="#6f8a4e"), second=c("skin", "second", "#4a6a4a"), stroke=1.8)
    shell = _stuff(f, "shell", "shell", c("shell", u="#7a5a3a"), second=c("shell", "second", "#4a3a2e"), stroke=1.6)
    mouth = _stuff(f, "maw", "flat", c("belly", u="#8a2f34"))
    tooth = _stuff(f, "tooth", "flat", "#efe4c0")
    reed = _stuff(f, "reed", "reed", c("hair", u="#a9a04a"), stroke=1.4)
    nail = _stuff(f, "nail", "flat", "#3a2c28")
    belly = rgb(c("belly", "second", "#c9c08a"))
    f.bone("body", "", (0, 0.42, 0), (0, 0.80, 0.0))
    f.bone("jaw", "body", (0, 0.44, -0.04), (0, 0.36, 0.40))
    f.wide()
    # upper part: a big head that is the whole animal
    mid, size = np.array([0, 0.56, 0.0]), np.array([0.315, 0.31, 0.36])
    q, t = M.ball((0, 0, 0), (1, 1, 1), 22, 30)
    q = np.asarray(q, float)
    q[:, 0] *= 1 + 0.10 * (q[:, 1] < 0) * -q[:, 1]
    cutline = lambda p: p[:, 1] + 0.30 - 0.12 * p[:, 2]                 # where the mouth is, in its own round
    P0 = q * size + mid
    fld = cutline(q)
    for bone, sign in (("body", 1.0), ("jaw", -1.0)):
        got = M.clip(t, fld * sign)
        pos, tri = _cutpos(P0, got)
        ids = np.unique(tri)
        new = np.full(len(pos), -1)
        new[ids] = np.arange(len(ids))
        p = Piece(hide, pos[ids], new[tri], f.one(len(ids), bone), (0, -0.3, -1))
        f.add(p, bone)
        # the inside: the rim drawn to a hollow
        e = M.rim_of(p.tri)
        rim = np.unique(e)
        order = rim[np.argsort(np.arctan2(p.pos[rim, 0], p.pos[rim, 2]))]
        ring = p.pos[order]
        n = len(ring)
        cen = ring.mean(0)
        rows = [ring, cen + (ring - cen) * 0.88 + [0, 0.012 * sign, 0], cen + (ring - cen) * 0.55 + [0, 0.10 * sign, 0], cen + (ring - cen) * 0.10 + [0, 0.12 * sign, 0]]
        gp = np.vstack(rows)
        gt = M.grid(4, n, True)
        if (M.normals(gp, gt)[:n * 2, 1] * sign).sum() > 0:
            gt = gt[:, ::-1]
        f.add(Piece(mouth, gp, gt, f.one(len(gp), bone), line=0.0), "maw")
        # teeth along the front
        for i, a in enumerate(np.linspace(-1.25, 1.25, 9 if sign > 0 else 8)):
            j = np.abs(np.arctan2(ring[:, 0], ring[:, 2]) - a).argmin()
            r = cen + (ring[j] - cen) * 0.94
            h = (0.085 if i % 2 == 0 else 0.055) * (1.15 if sign > 0 else 0.9)
            _tube(f, tooth, bone, [r + [0, 0.02 * sign, 0], r + [0, -h * 0.5 * sign, 0.006], r + [0, -h * sign, 0]], [0.024, 0.018, 0.002], n=5, around=6, line=0.6)
    for s, n in ((1, "l"), (-1, "r")):
        # eyes on stumps, high up, so that they look over the water
        _ball(f, hide, "body", (s * 0.155, 0.845, 0.10), (0.092, 0.088, 0.090), 9, 12)
        _eye(f, "body", (s * 0.170, 0.865, 0.135), 0.070, (s * 0.42, 0.05, 0.9), c("eyes", u="#e8a83a"))
        lid = _ball(f, hide, "body", (s * 0.165, 0.880, 0.128), (0.082, 0.070, 0.080), 9, 12, lambda q: np.stack([q[:, 0], np.maximum(q[:, 1], 0.12 - 0.32 * (q[:, 2] > 0) * q[:, 2]), q[:, 2]], 1), line=0.8)
        # legs like a frog's
        hip, knee, ank = np.array([s * 0.22, 0.30, -0.08]), np.array([s * 0.30, 0.20, 0.10]), np.array([s * 0.24, 0.05, -0.02])
        f.bone("thigh_" + n, "body", hip, knee)
        f.bone("shin_" + n, "thigh_" + n, knee, ank)
        f.bone("foot_" + n, "shin_" + n, ank, ank + [0, -0.03, 0.16])
        f.wide()
        _tube(f, hide, "thigh_" + n, [hip + [s * 0.05, 0.0, -0.01], (hip + knee) / 2 + [s * 0.035, 0.005, 0], knee], [0.070, 0.088, 0.052], n=8)
        _tube(f, hide, "shin_" + n, [knee + [0, 0.02, 0], (knee + ank) / 2, ank], [0.055, 0.046, 0.036], n=7)
        for a in (-0.5, 0.0, 0.5):
            to = ank + np.array([np.sin(a) * 0.15 + s * 0.02, -0.035, np.cos(a) * 0.17])
            _tube(f, hide, "foot_" + n, [ank, (ank + to) / 2 + [0, 0.012, 0], to], [0.036, 0.026, 0.022], n=6, around=7)
            _ball(f, nail, "foot_" + n, to, (0.017, 0.013, 0.026), 6, 8)
        # small arms
        sh = np.array([s * 0.27, 0.42, 0.16])
        e = sh + [s * 0.05, -0.12, 0.10]
        f.bone("arm_" + n, "jaw", sh, e)
        f.wide()
        _tube(f, hide, "arm_" + n, [sh, sh + [s * 0.06, -0.06, 0.02], e], [0.040, 0.030, 0.026], n=7)
        for a in (-0.4, 0.3):
            _tube(f, nail, "arm_" + n, [e, e + [np.sin(a) * 0.05, -0.03, 0.06]], [0.013, 0.003], n=4, around=6)
    # a back of old shell, reeds grow on it
    for i, (y, z, w) in enumerate(((0.80, -0.10, 0.18), (0.70, -0.25, 0.20), (0.54, -0.33, 0.17), (0.40, -0.33, 0.12))):
        m = np.array([0, y, z])
        out = (m - mid) / np.linalg.norm(m - mid)
        _ball(f, shell, "body", m + out * 0.045, (w, 0.070, 0.060), 8, 14)
    for i, (x, y, z, l) in enumerate(((0.03, 0.87, -0.12, 0.34), (-0.07, 0.86, -0.16, 0.26), (0.09, 0.82, -0.22, 0.28), (-0.02, 0.78, -0.27, 0.30))):
        _cord(f, "reed%d" % i, "hair", reed, "body", (x, y, z), (x * 1.5, 1.0, -0.65), l, 0.021, 3, 0.15)
        f.loose[-1]["short"] = True

    def skin(piece, P, N, Q, col):
        if piece.stuff == "hide":
            col = mix(col, belly, 0.85 * soft(0.36 - P[:, 1] + 0.25 * P[:, 2] + 0.03 * noise(P, 0.1, 4), 0, 0.05) * (piece.group in ("jaw", "body")))
            n = noise(P, 0.11, 21)
            col = mix(col, rgb(c("skin", "second", "#4a6a4a")), 0.6 * soft(n, 0.35, 0.55) * soft(P[:, 1], 0.45, 0.60))
        return col
    f.extra["paint"].append(skin)
    f.marks = {"eye": [0, 0.865, 0.2], "mouth": [0, 0.47, 0.34], "crown": 0.96, "middle": 0.5}
    return f


def _cutpos(P, got):
    """pnt_mesh.clip says which old points and how much of two neighbours each new point has."""
    tri, a, b, k = got
    return P[a] + (P[b] - P[a]) * k[:, None], tri


# --- the husk that flies ------------------------------------------------------------------------------------------------------------------

def flitter(f, d):
    c = lambda w, n=None, u=None: (d.get(w, {}).get(n) if n else d.get(w, {}).get("colour")) or u
    pod = _stuff(f, "pod", "shell", c("shell", u="#6a4a6a"), second=c("shell", "second", "#8f5a4a"), stroke=1.8)
    leaf = _stuff(f, "leaf", "wing", c("wings", u="#b06a4a"), stroke=1.8)
    glow = _stuff(f, "glow", "glow", c("glow", u="#ffb04a"), stroke=2.0)
    root = _stuff(f, "root", "wood", c("hair", u="#5a4238"), stroke=1.2)
    f.bone("body", "", (0, 0.58, 0), (0, 0.58, 0.3))
    f.bone("beak", "body", (0, 0.52, 0.10), (0, 0.46, 0.44))
    f.wide()
    # a dry pod, open in front, light inside
    ribs = lambda q: q * (1 + 0.07 * np.cos(np.arctan2(q[:, 0], q[:, 1]) * 7))[:, None] * [1, 1, 1]
    _ball(f, pod, "body", (0, 0.58, -0.05), (0.20, 0.215, 0.30), 16, 28, ribs)
    _ball(f, glow, "body", (0, 0.575, 0.075), (0.155, 0.150, 0.185), 12, 16, line=0.3)
    for i in range(7):                              # petals of the husk round the light: a face without a face
        a = i / 7 * 2 * np.pi + 0.45
        o = np.array([np.sin(a), np.cos(a), 0])
        m = np.array([0, 0.58, 0.05])
        low = np.cos(a) < -0.3
        _tube(f, pod, "beak" if low else "body", [m + o * 0.185, m + o * 0.200 + [0, 0, 0.12], m + o * (0.10 if low else 0.135) + [0, 0, 0.27], m + o * 0.045 + [0, 0, 0.36]], [0.080, 0.075, 0.042, 0.003], [0.030, 0.028, 0.018, 0.003], n=10, around=8, hint=o)
    for s in (1, -1):
        _ball(f, _stuff(f, "pit", "flat", "#2a1420"), "body", (s * 0.075, 0.625, 0.235), (0.040, 0.052, 0.028), 8, 12, line=0.0)
    _tube(f, root, "body", [(0, 0.62, -0.30), (0, 0.72, -0.42), (0, 0.90, -0.40), (0.02, 0.98, -0.30)], [0.050, 0.032, 0.022, 0.006], n=10)
    for i, (x, y, z, l) in enumerate(((0.05, 0.42, -0.10, 0.44), (-0.06, 0.41, -0.05, 0.36), (0.0, 0.44, -0.24, 0.50), (0.09, 0.46, -0.20, 0.28), (-0.10, 0.46, -0.18, 0.30))):
        _cord(f, "root%d" % i, "sash", root, "body", (x, y, z), (x, -1, -0.35), l, 0.020, 4, 0.12)
        f.loose[-1]["kind"] = "tail" if i == 2 else "ribbon"
    two, dark = rgb(c("wings", "second", "#d9a04a")), rgb("#4a2a34")

    def veins(Q, P, col):
        u, v = Q[:, 0], Q[:, 1]
        col = mix(col, two, 0.8 * soft(0.5 + 0.5 * np.sin(u * 7 + v * 3) - 0.6 * u, 0.25, 0.7))
        col = mix(col, dark, 0.65 * soft(u + 0.25 * np.abs(v - 0.4) + 0.05 * np.sin(v * 25), 0.92, 1.05))
        col = mix(col, dark, 0.6 * soft(0.030 - np.abs(v - 0.34), 0, 0.02))
        side = np.abs(np.sin((u * 2.2 + np.abs(v - 0.34) * -1.3) * 9))
        return shadow(col, 0.40 * soft(0.16 - side, 0, 0.1))
    for s, n in ((1, "l"), (-1, "r")):
        _wing(f, "wing_" + n, leaf, "body", (s * 0.14, 0.68, 0.0), s, 0.88, lambda u: (0.02 + 0.12 * np.sin(u * 2.9), 0.04 + 0.32 * np.sin(np.minimum(u * 1.1, 1) * 2.8) ** 0.8), back=0.16, rise=0.12, ragged=0.030, rows=14, cols=8, paint=veins)
    f.marks = {"eye": [0, 0.625, 0.24], "mouth": [0, 0.50, 0.36], "crown": 0.98, "middle": 0.58}
    return f

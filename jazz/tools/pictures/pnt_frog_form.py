"""The form of the body "frog": how large everything is, soft round shapes that melt into one another, and his bones.
"""
import numpy as np

from pnt_body import Bones
import pnt_mesh as M


# moves of the face: mouth open, corners up more, corners down, small and round, a wavy line; the dark of the eye small; the mouth slid round to his right (whoever draws a face from
# the side turns its mouth to the one who looks), a smile on one side only,
# and the line on which his lids meet drawn as one bold bow
SHAPES = ["open", "smile", "frown", "round", "grit", "small", "aside", "smirk", "bow"]

EYE = np.array([0.130, 0.893, 0.052])       # its middle, on his left
EYE_R = 0.080
LID_R = 0.0884
EYE_OUT = np.radians(13)                    # so far they look past each other
UP, LOW = np.radians(80), np.radians(-72)   # where the edges of the lids are while he looks calmly
PUPIL = np.radians(50)
WIDE = np.radians(28)                       # his mouth goes so far round to each side
LIP, RISE = 0.690, 0.060                    # how high the middle of his mouth is, and how much higher its corners: his face at rest smiles
ASIDE = np.radians(44)                      # so far "aside" slides his mouth
R = 0.036                                   # the pencil, half its thickness
POINT, END = 0.95, -0.80                    # from the hand to its point and to the end of its eraser
TOES = np.radians([-33, 0, 33])
TOE = [0.155, 0.182, 0.158]
FAN = np.radians([-20, 0, 20])
CROSS = np.array([-0.036, 0.0, 0.036])      # where three fingers lie on the shaft, and the thumb between them from the other side
THUMB = 0.020
BENDS = [0.12, 0.38, 0.64]                  # where the pencil bends, from the middle of its hold towards the point


# --- soft round shapes ----------------------------------------------------------------------------------------------------------

def egg(mid, size):
    mid, size = np.asarray(mid, float), np.asarray(size, float)

    def f(p):
        q = (p - mid) / size
        a = np.linalg.norm(q, axis=1)
        return a * (a - 1) / np.maximum(np.linalg.norm(q / size, axis=1), 1e-9)
    return f


def rod(a, b, ra, rb):
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a

    def f(p):
        t = np.clip((p - a) @ d / (d @ d), 0, 1)
        return np.linalg.norm(p - a - t[:, None] * d, axis=1) - (ra + (rb - ra) * t)
    return f


class Lump:
    """Shapes that melt into each other: add(bone, shape, how softly). Knows how much each bone owns of a place."""

    def __init__(self):
        self.parts = []

    def add(self, bone, shape, melt=0.02):
        self.parts.append((bone, shape, melt))
        return self

    def __call__(self, p):
        d = None
        for _, f, k in self.parts:
            e = f(p)
            if d is None:
                d = e
                continue
            h = np.clip(0.5 + 0.5 * (d - e) / k, 0, 1)
            d = d + (e - d) * h - k * h * (1 - h)
        return d

    def slope(self, p, e=1e-4):
        g = np.stack([self(p + np.eye(3)[i] * e) - self(p - np.eye(3)[i] * e) for i in range(3)], 1)
        return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)

    def onto(self, p, off=0.0, times=5):
        """Places pushed onto its skin."""
        p = np.asarray(p, float).copy()
        for _ in range(times):
            p -= (self(p) - off)[:, None] * self.slope(p)
        return p

    def owners(self, p, bones, blend=0.016):
        near = np.full((len(p), len(bones.names)), 9.0)
        for b, f, _ in self.parts:
            i = bones.id(b)
            near[:, i] = np.minimum(near[:, i], f(p))
        w = np.exp(-(near - near.min(1, keepdims=True)) / blend) * (near < 8)
        w[w < 0.01] = 0
        return w / w.sum(1, keepdims=True)


def mould(lump, lo, hi, cell):
    """The skin of a lump as a net: one point in each cell through which it goes. -> points, triangles"""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    g = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * cell for i in range(3)], indexing="ij"), -1)
    v = lump(g.reshape(-1, 3)).reshape(n)
    v = np.where(np.abs(v) < 1e-9, 1e-9, v)
    c = np.array([[i, j, k] for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    at = lambda o: v[o[0]:n[0] - 1 + o[0], o[1]:n[1] - 1 + o[1], o[2]:n[2] - 1 + o[2]]
    inside = np.stack([at(o) < 0 for o in c], -1)
    mixed = inside.any(-1) & ~inside.all(-1)
    cells = np.argwhere(mixed)
    ids = np.full(tuple(n - 1), -1)
    ids[tuple(cells.T)] = np.arange(len(cells))
    s, cnt = np.zeros((len(cells), 3)), np.zeros(len(cells))
    for i in range(8):
        for j in range(i + 1, 8):
            if np.abs(c[i] - c[j]).sum() != 1:
                continue
            a, b = v[tuple((cells + c[i]).T)], v[tuple((cells + c[j]).T)]
            m = (a < 0) != (b < 0)
            t = (a[m] / (a[m] - b[m]))[:, None]
            s[m] += c[i] + (c[j] - c[i]) * t
            cnt[m] += 1
    pos = lo + (cells + s / cnt[:, None]) * cell
    tri = []
    for ax in range(3):
        o = np.eye(3, dtype=int)
        u, w = o[(ax + 1) % 3], o[(ax + 2) % 3]
        a = v[tuple(slice(None, -1) if i == ax else slice(1, -1) for i in range(3))]
        b = v[tuple(slice(1, None) if i == ax else slice(1, -1) for i in range(3))]
        e = np.argwhere((a < 0) != (b < 0)) + (1 - o[ax])
        flip = v[tuple(e.T)] > 0
        q = np.stack([ids[tuple((e - d).T)] for d in (u + w, w, 0 * u, u)], 1)
        q[flip] = q[flip][:, ::-1]
        # the shorter of the two ways to cut a square
        d1 = np.linalg.norm(pos[q[:, 0]] - pos[q[:, 2]], axis=1) <= np.linalg.norm(pos[q[:, 1]] - pos[q[:, 3]], axis=1)
        tri += [q[d1][:, [0, 1, 2]], q[d1][:, [0, 2, 3]], q[~d1][:, [0, 1, 3]], q[~d1][:, [1, 2, 3]]]
    tri = np.vstack(tri)
    pos = M.smooth(pos, tri, 2, 0.4)
    pos = lump.onto(pos, 0.0, 3)
    if (M.normals(pos, tri) * lump.slope(pos)).sum() < 0:
        tri = tri[:, ::-1]
    return pos, tri


# --- his bones ----------------------------------------------------------------------------------------------------------------------

def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def eye_frame(s):
    """Side, up and ahead of an eye."""
    z = np.array([s * np.sin(EYE_OUT), 0, np.cos(EYE_OUT)])
    return np.cross([0, 1, 0], z), np.array([0, 1.0, 0]), z


def hand_frame(elbow, wrist, s):
    """Fingers, across them towards the thumb, and out of the palm."""
    f = unit(np.subtract(wrist, elbow))
    a = np.array([0, 0, 1.0])
    a = unit(a - f * (a @ f))
    n = np.cross(a, f)
    return f, a, n if n[0] * s < 0 else -n


def finger_places(k):
    """k 0 to 2 a finger, 3 the thumb, in the frame of the hand (fingers, across, out of the palm). -> open: base, joint, tip; and the ways of its two bones round the shaft"""
    C = np.array([0.040, 0, 0.056])
    r = R + 0.012
    ring = lambda deg, a: C + [r * np.sin(np.radians(deg)), a, -r * np.cos(np.radians(deg))]
    if k < 3:
        a = FAN[k]
        base = np.array([0.055, CROSS[k] * 0.80, 0.002])
        way = np.array([np.cos(a), np.sin(a), 0.10])
        long, to = (0.058, 0.052), (ring(85, CROSS[k]), ring(152, CROSS[k]))
    else:
        base = np.array([0.018, 0.034, 0.006])
        way = unit([0.42, 0.90, 0.25])
        long, to = (0.055, 0.045), (ring(-80, THUMB), ring(-142, THUMB))
    joint = base + unit(way) * long[0]
    tip = joint + unit(way + np.array([0, 0, 0.16])) * long[1]
    return base, joint, tip, unit(to[0] - base), unit(to[1] - to[0])


def skeleton():
    b = Bones()
    b.add("hips", "", (0, 0.345, -0.005), (0, 0.40, 0))
    b.add("belly", "hips", (0, 0.395, 0), (0, 0.48, 0))
    b.add("chest", "belly", (0, 0.480, 0), (0, 0.58, 0))
    b.add("neck", "chest", (0, 0.580, 0), (0, 0.63, 0))
    b.add("head", "neck", (0, 0.635, 0), (0, 0.90, 0))
    b.add("throat", "head", (0, 0.655, 0.075), (0, 0.63, 0.16))
    grips = {}
    for s, n in ((1, "l"), (-1, "r")):
        at = EYE * [s, 1, 1]
        x, y, z = eye_frame(s)
        for name in ("eye_", "glint_", "lid_", "low_"):
            b.add(name + n, "head", at, at + z * 0.05)
    for s, n in ((1, "l"), (-1, "r")):
        sh, el, wr = np.array([s * 0.098, 0.553, 0.0]), np.array([s * 0.215, 0.440, 0.000]), np.array([s * 0.325, 0.335, 0.050])
        b.add("upper_" + n, "chest", sh, el)
        b.add("lower_" + n, "upper_" + n, el, wr)
        f, a, p = hand_frame(el, wr, s)
        b.add("hand_" + n, "lower_" + n, wr, wr + f * 0.05)
        F = np.stack([f, a, p])
        g = {"f": f, "a": a, "n": p, "ways": []}
        for k in range(4):
            q0, q1, q2, w1, w2 = finger_places(k)
            b.add("f%da_%s" % (k, n), "hand_" + n, wr + q0 @ F, wr + q1 @ F)
            b.add("f%db_%s" % (k, n), "f%da_%s" % (k, n), wr + q1 @ F, wr + q2 @ F)
            g["ways"] += [w1 @ F, w2 @ F]
        g["palm"] = np.array([0.040, 0, 0.056]) @ F
        grips[n] = g
        hip, kn, an, ball = np.array([s * 0.078, 0.335, 0.0]), np.array([s * 0.205, 0.225, 0.150]), np.array([s * 0.165, 0.092, -0.030]), np.array([s * 0.185, 0.024, 0.060])
        b.add("thigh_" + n, "hips", hip, kn)
        b.add("shin_" + n, "thigh_" + n, kn, an)
        b.add("foot_" + n, "shin_" + n, an, ball)
        b.add("toes_" + n, "foot_" + n, ball, ball + [0, 0, 0.1])
        for k in range(3):
            b.add("toe%d_%s" % (k, n), "toes_" + n, ball + toe_way(k, s) * 0.012, ball + toe_way(k, s) * TOE[k])
    return b, grips


def toe_way(k, s):
    a = TOES[k] + s * np.radians(16)
    return np.array([np.sin(a), 0, np.cos(a)])

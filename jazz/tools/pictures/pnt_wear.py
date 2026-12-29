"""What a painted person wears and carries: shirt, trousers, boots, coat, belt, bands, plates, hats, weapons. Every function adds pieces to a Figure.

Cloth that hangs gets bones of its own ("loose" chains); kit/paint lets them swing. All lengths in body heights.
"""
import numpy as np

import pnt_mesh as M
from pnt_mesh import Piece


class Figure:
    """The body, all pieces, all bones, and the chains that hang."""

    def __init__(self, body, seed=1):
        self.body = body
        self.bones = body.bones
        self.pieces = []
        self.loose = []                     # {"kind", "bones", ...}: chains
        self.plates = []                    # bones of plates that can fly off
        self.hidden = np.zeros(len(body.pos), bool)       # skin under clothes
        self.rng = np.random.default_rng(seed)
        self.over = []                      # torso pieces laid on so far: a belt goes round all of them

    def add(self, piece, group=""):
        piece.group = group
        self.pieces.append(piece)
        return piece

    def one(self, n, bone):
        """n points that follow one bone."""
        w = np.zeros((n, len(self.bones.names)))
        w[:, self.bones.id(bone)] = 1
        return w

    def bone(self, name, parent, at, tip):
        return self.bones.add(name, parent, at, tip)

    def wide(self):
        """All weights get a column for each bone that came later."""
        k = len(self.bones.names)
        for p in self.pieces + [self.body]:
            if p.weight.shape[1] < k:
                p.weight = np.column_stack([p.weight, np.zeros((len(p.pos), k - p.weight.shape[1]))])

    def at(self, bone):
        return self.bones.at[self.bones.id(bone)]

    def tip(self, bone):
        return self.bones.tip[self.bones.id(bone)]

    def girth(self, y, around, high=0.012, grow=0.0, soft=2):
        """How far the torso with all its clothes reaches in each direction at this height: radii, from (0, y, middle)."""
        b = self.body
        arms = b.share("upper_l", "lower_l", "hand_l", "fingers_l", "tips_l", "thumb_l", "upper_r", "lower_r", "hand_r", "fingers_r", "tips_r", "thumb_r")
        pts = [b.pos[arms < 0.3]]
        for p, keep in self.over:
            pts.append(p.pos[keep])
        q = np.vstack(pts)
        q = q[np.abs(q[:, 1] - y) < high]
        mid = np.array([0, y, (q[:, 2].min() + q[:, 2].max()) / 2])
        a = np.arange(around) / around * 2 * np.pi
        d = np.stack([np.sin(a), np.cos(a)], 1)
        r = (q[:, [0, 2]] - mid[[0, 2]]) @ d.T
        r = r.max(0)                                            # the hull seen from each side
        for _ in range(soft):
            r = 0.5 * r + 0.25 * (np.roll(r, 1) + np.roll(r, -1))
        return mid, a, r + grow


def fold_noise(seed, along, across, size):
    """Soft folds: waves that run one way. -> a function for pnt_mesh.shell"""
    rng = np.random.default_rng(seed)
    k = [(rng.uniform(0.6, 1.4), rng.uniform(0, 6.28), rng.normal(0, 0.35, 3)) for _ in range(5)]

    def f(pos, n):
        out = np.zeros(len(pos))
        for a, ph, skew in k:
            d = np.asarray(across, float) + skew
            out += np.sin(pos @ d * a * 2 * np.pi / size + ph + 1.5 * np.sin(pos @ np.asarray(along, float) * 9 + ph))
        return out / len(k)
    return f


def _soft(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- on the body ---------------------------------------------------------------------------------------------------------------

def both(*fields):
    return np.minimum.reduce(fields)


def either(*fields):
    return np.maximum.reduce(fields)


def _arm_field(b, s, end):
    """Above 0 on the arm down to `end`: 1 = elbow, 2 = wrist."""
    hand = b.share("hand_" + s, "fingers_" + s, "tips_" + s, "thumb_" + s)
    low, up = b.share("lower_" + s), b.share("upper_" + s)
    arm = (up + low + hand - 0.4) * 0.05
    if end <= 1:
        return both(arm, (end - b.along("upper_" + s)) * 0.14)
    return both(arm, (end - 1 - b.along("lower_" + s)) * 0.14, (0.5 - hand) * 0.05)


def shirt(f, stuff, sleeve=1.3, neck=0.80, low=0.50, loose=0.010, roll=False, group="shirt", split=0.0):
    b = f.body
    torso = b.share("chest", "belly", "spine", "hips", "clav_l", "clav_r", "neck")
    legs = b.share("thigh_l", "thigh_r")
    y, x, z = b.pos[:, 1], np.abs(b.pos[:, 0]), b.pos[:, 2]
    line = neck + 0.022 * _soft(z, 0.02, -0.03) - 0.016 * _soft(z, 0.02, 0.06)
    m = both((torso - 0.45) * 0.05, (0.6 - legs) * 0.05, line - y, y - low)
    if split:                                    # open at the throat, down to a point
        m = both(m, either(x - split * _soft(y, 0.715, 0.80), 0.03 - z))
    for s in "lr":
        if sleeve > 0:
            m = either(m, both(_arm_field(b, s, sleeve), line + 0.03 - y))
        else:
            m = both(m, (0.12 - b.along("upper_" + s)) * 0.14 + (b.share("upper_" + s) < 0.2))
    off = np.full(len(y), loose)
    for s in "lr":
        t = b.along("upper_" + s)
        arm = b.share("upper_" + s, "lower_" + s)
        off += arm * loose * (0.4 + 0.9 * np.exp(-((t - 0.95) / 0.35) ** 2))
    off += loose * 0.8 * np.exp(-((y - 0.62) / 0.035) ** 2)
    off += 0.010 * _soft(0.60 - y, 0.0, 0.04)      # over the trousers
    fold = fold_noise(3, (0, 1, 0), (0.7, 1.0, 0.3), 0.075)
    p = M.shell(b, m, off, stuff, 7, folds=lambda q, n, of: fold(q, n) * 0.0042, thick=0.007)
    p.param[:, 0] = p.pos[:, 1]
    f.add(p, group)
    f.over.append((p, p.weight[:, [f.bones.id(n) for n in ("chest", "belly", "spine", "hips")]].sum(1) > 0.6))
    f.hidden |= inner(b, m > 0)
    if roll:
        for s in "lr":
            cuff(f, "lower_" + s, max(sleeve - 1.0 - 0.10, 0.02), 0.15, stuff, 0.0095, group)
    return p


def inner(b, m, rings=2):
    """The skin that can't be seen: what is covered, less a border."""
    m = m.astype(float)
    e = M.neighbours(len(m), b.tri)
    for _ in range(rings):
        low = m.copy()
        np.minimum.at(low, e[:, 0], m[e[:, 1]])
        m = low
    return m > 0.5


def limb_ring(f, bone, t, around, grow, pieces=()):
    """A closed line round a limb with what it wears."""
    b = f.body
    i = f.bones.id(bone)
    a, e = f.bones.at[i], f.bones.tip[i]
    d = (e - a) / np.linalg.norm(e - a)
    mid = a + (e - a) * t
    hint = np.array([0, 0, 1.0]) if abs(d[2]) < 0.8 else np.array([0, 1.0, 0])
    front = hint - d * (hint @ d)
    front /= np.linalg.norm(front)
    side = np.cross(d, front)
    pts = [b.pos[b.share(bone) > 0.3]]
    for p in f.pieces:
        if p.group in pieces or not pieces and p.group in ("shirt", "trousers", "boots", "coat"):
            pts.append(p.pos[p.weight[:, i] > 0.4])
    q = np.vstack(pts)
    q = q[np.abs((q - mid) @ d) < 0.016]
    if len(q) < 4:
        q = b.pos[b.share(bone) > 0.3]
        q = q[np.argsort(np.abs((q - mid) @ d))[:14]]
    u = np.stack([(q - mid) @ side, (q - mid) @ front], 1)
    c = (u.min(0) + u.max(0)) / 2
    ang = np.arange(around) / around * 2 * np.pi
    r = ((u - c) @ np.stack([np.sin(ang), np.cos(ang)])).max(0)
    r = 0.5 * r + 0.25 * (np.roll(r, 1) + np.roll(r, -1)) + grow
    ring = mid + side * c[0] + front * c[1] + side * (np.sin(ang) * r)[:, None] + front * (np.cos(ang) * r)[:, None]
    return ring, d


def bandof(rings, stuff, weight, flow=(0, -1, 0)):
    """A band out of rings that lie one behind the other; the last joins the first, so it has an inside."""
    pos = np.vstack(rings)
    k = len(rings[0])
    t = [M.grid(len(rings), k, True)]
    z = (len(rings) - 1) * k
    t.append(np.array([(z + c, z + (c + 1) % k, c) for c in range(k)] + [(z + (c + 1) % k, (c + 1) % k, c) for c in range(k)]))
    tri = np.vstack(t)
    n = M.normals(pos, tri)
    if ((pos - pos.mean(0)) * n)[len(rings[0]):2 * len(rings[0])].sum() < 0:
        tri = tri[:, ::-1]
    p = Piece(stuff, pos, tri, weight(pos), flow)
    return p


def cuff(f, bone, t, high, stuff, thick, group="", around=16, bulge=1.0, pieces=()):
    """A thick band round a limb: a rolled sleeve, the top of a boot, a bracer. t, high: along the bone."""
    rings = []
    for k, g in ((0.0, 0.0), (0.06, thick * 0.9), (0.5, thick * (1 + 0.35 * bulge)), (0.94, thick * 0.9), (1.0, 0.0)):
        r, d = limb_ring(f, bone, t + high * k, around, g + 0.002, pieces)
        rings.append(r)
    p = bandof(rings, stuff, lambda q: M.near_weight(f.body, q, 4, f.body.share(bone) > 0.3), d)
    f.add(p, group or "band")
    return p


def trousers(f, stuff, end=1.0, loose=0.012, high=0.60, tuck=True):
    b = f.body
    y = b.pos[:, 1]
    legs = b.share("hips", "spine", "thigh_l", "thigh_r", "shin_l", "shin_r")
    m = both((legs - 0.5) * 0.05, high - y)
    off = np.full(len(y), loose * 0.7)
    knee = np.zeros(len(y))
    for s in "lr":
        t = b.along("shin_" + s)
        shin = b.share("shin_" + s, "foot_" + s, "toes_" + s)
        m = both(m, np.where(shin > 0.3, (end - t) * 0.25, 1), (0.6 - b.share("foot_" + s, "toes_" + s)) * 0.05)
        leg = b.share("shin_" + s, "thigh_" + s)
        off += leg * loose * ((0.9 * np.exp(-((t - 0.32) / 0.22) ** 2) + 0.5 * np.exp(-((t + 0.25) / 0.4) ** 2)) if tuck else _soft(t, -0.6, 0.9) * 1.2)
        knee += np.exp(-((t - 0.1) / 0.45) ** 2) * leg
    fold = fold_noise(5, (0, 1, 0), (0.5, 1.0, 0.5), 0.085)
    p = M.shell(b, m, off, stuff, 5, folds=lambda q, n, of: fold(q, n) * (0.0025 + 0.004 * of(knee)), thick=0.006)
    f.add(p, "trousers")
    f.over.append((p, p.weight[:, [f.bones.id("hips"), f.bones.id("spine")]].sum(1) > 0.5))
    f.hidden |= inner(b, m > 0)
    return p


def boots(f, stuff, high=0.55, loose=0.006, top=None, sole="sole"):
    """high: how much of the shin they cover."""
    b = f.body
    for s in "lr":
        foot = b.share("foot_" + s, "toes_" + s)
        shin = b.share("shin_" + s)
        t = b.along("shin_" + s)
        m = both((foot + shin - 0.4) * 0.05, either((foot - 0.35) * 0.05, (t - 1 + high) * 0.25))
        off = np.full(len(t), loose) + 0.006 * foot + 0.007 * shin * _soft(t, 0.9, 0.3)
        fold = fold_noise(7, (1, 0, 0), (0.1, 1, 0.3), 0.05)
        p = M.shell(b, m, off, stuff, 26, least=0.002, folds=lambda q, n, of: fold(q, n) * 0.0036 * _soft(of(foot), 0.7, 0.2), thick=0.006)
        low = p.pos[:, 1] < 0.016                # a flat sole on the ground
        p.pos[low, 1] = np.minimum(p.pos[low, 1], 0.0)
        p.pos[:, 1] = np.maximum(p.pos[:, 1], 0.0)
        f.add(p, "boots")
        q = p.pos[p.pos[:, 1] < 0.02]            # its edge: a line of darker leather round the foot
        mid = (q.min(0) + q.max(0)) / 2
        a = np.arange(22) / 22 * 2 * np.pi
        d = np.stack([np.sin(a), np.cos(a)], 1)
        r = ((q - mid)[:, [0, 2]] @ d.T).max(0)
        rings = [np.stack([mid[0] + d[:, 0] * (r + g), np.full(22, h), mid[2] + d[:, 1] * (r + g)], 1) for g, h in ((-0.006, 0.0), (0.003, 0.0), (0.0035, 0.009), (-0.004, 0.011))]
        f.add(bandof(rings, sole, lambda z: M.near_weight(b, z, 4, foot > 0.5)), "boots")
        f.hidden |= inner(b, m > 0, 1)
        if top:
            cuff(f, "shin_" + s, 1 - high - 0.03, 0.17, top, 0.008, "boots_top", pieces=("boots", "trousers"))


def belt(f, stuff, y=0.585, high=0.03, thick=0.006, buckle=None, tilt=0.0, group="belt"):
    rings = []
    for k, g in ((-0.5, 0.0), (-0.42, thick), (0.42, thick), (0.5, 0.0)):
        mid, a, r = f.girth(y + k * high, 28, 0.02, 0.003 + g)
        rings.append(np.stack([np.sin(a) * r, np.full(28, y + k * high) + tilt * np.sin(a) * r, mid[2] + np.cos(a) * r], 1))
    torso = f.body.share("hips", "spine", "belly", "chest") > 0.5
    p = f.add(bandof(rings, stuff, lambda q: M.near_weight(f.body, q, 6, torso), (1, 0, 0)), group)
    f.over.append((p, np.ones(len(p.pos), bool)))
    if buckle:
        mid, a, r = f.girth(y, 28, 0.02, 0.004)
        c = np.array([0.0, y, mid[2] + r[0] + 0.004])
        pos, tri = M.ball(c, (high * 0.62, high * 0.62, 0.006), 5, 10)
        f.add(Piece(buckle, pos, tri, M.near_weight(f.body, pos, 6, torso)), group)
    return p


def strap(f, stuff, width=0.017, side=1, thick=0.005):
    """A band over one shoulder, across the chest and round the back."""
    b = f.body
    a = np.linspace(0, 2 * np.pi, 34, endpoint=False)
    path = []
    for x in a:                                   # a slanted ring round the chest: from the shoulder down to the other hip
        y = 0.70 + 0.105 * np.cos(x)
        px = 0.0 + side * 0.068 * np.cos(x)
        front = np.sin(x) >= 0
        path.append((px, y, 1.0 if front else -1.0))
    out = []
    pts = np.vstack([p.pos[k] for p, k in f.over] + [b.pos[b.share("chest", "belly", "spine", "hips", "clav_l", "clav_r", "neck") > 0.5]])
    for px, y, d in path:
        q = pts[(np.abs(pts[:, 0] - px) < 0.022) & (np.abs(pts[:, 1] - y) < 0.022)]
        z = (q[:, 2] * d).max() * d if len(q) else 0
        out.append((px, y, z + d * 0.004))
    out = np.array(out)
    for _ in range(3):
        out = 0.5 * out + 0.25 * (np.roll(out, 1, 0) + np.roll(out, -1, 0))
    d = np.roll(out, -1, 0) - np.roll(out, 1, 0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    mid = np.array([0, 0.70, 0.01])
    o = out - mid
    o -= d * (o * d).sum(1, keepdims=True)
    o /= np.linalg.norm(o, axis=1, keepdims=True)
    s = np.cross(d, o)
    rings = [out + s * w + o * h for w, h in ((-width, -0.002), (-width * 0.9, thick), (width * 0.9, thick), (width, -0.002))]
    torso = b.share("chest", "belly", "spine", "hips", "clav_l", "clav_r") > 0.5
    return f.add(bandof(rings, stuff, lambda q: M.near_weight(b, q, 6, torso), (0.5, -1, 0)), "strap")

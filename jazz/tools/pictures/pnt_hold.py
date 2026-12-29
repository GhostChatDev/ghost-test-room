"""Plates, hats and things in the hand of a painted figure: oar, spear, maul.
"""
import numpy as np

from pnt_hang import ribbon
import pnt_mesh as M
from pnt_mesh import Piece
from pnt_wear import _soft


# --- plates, hats, things in hand -------------------------------------------------------------------------------------------------

def plate(f, name, stuff, parent, mid, out, up, size, curve=0.5, rows=6, cols=9, rim=None, flies=True, point=0.0, thick=0.008):
    """A bent plate of armour with a bone of its own, so that it can be knocked off. out: where it looks; size: half width, half height."""
    out = np.asarray(out, float) / np.linalg.norm(out)
    up = np.asarray(up, float)
    up = up - out * (up @ out)
    up /= np.linalg.norm(up)
    side = np.cross(up, out)
    mid = np.asarray(mid, float)
    bn = f.bone(name, parent, mid, mid + out * 0.05)
    if flies:
        f.plates.append(name)
    f.wide()
    u, v = np.meshgrid(np.linspace(-1, 1, cols), np.linspace(-1, 1, rows))
    k = np.sqrt(np.maximum(1 - 0.25 * (u * v) ** 2, 0))
    w, h = size
    wide = 1 - 0.12 * v ** 2 - point * np.maximum(-v, 0) ** 2
    d = -curve * (u ** 2 * w + 0.6 * v ** 2 * h)
    pos = mid + (u * w * k * wide)[..., None] * side + (v * h * k)[..., None] * up + d[..., None] * out
    pos = pos.reshape(-1, 3)
    tri = M.grid(rows, cols, False)
    n = M.normals(pos, tri)
    if (n @ out).sum() < 0:
        tri = tri[:, ::-1]
        n = -n
    pos2, tri2, w2, _ = M.hem(pos, tri, f.one(len(pos), name), n, thick)
    back = pos - n * thick
    kk = len(pos2)
    p = Piece(stuff, np.vstack([pos2, back]), np.vstack([tri2, tri[:, ::-1] + kk]), f.one(kk + len(back), name))
    p.param[:len(pos)] = np.stack([v.reshape(-1), u.reshape(-1)], 1)
    f.add(p, "plate")
    if rim:
        e = [(r, 0) for r in range(rows)] + [(rows - 1, c) for c in range(1, cols)] + [(r, cols - 1) for r in range(rows - 2, -1, -1)] + [(0, c) for c in range(cols - 2, 0, -1)]
        line = np.array([pos[r * cols + c] for r, c in e])
        line = np.vstack([line, line[:1]])
        q, t, par = M.tube(line, 0.0055, 0.0055, 5, out, False)
        f.add(Piece(rim, q, t, f.one(len(q), name)), "plate")
        for r, c in ((1, 1), (1, cols - 2), (rows - 2, 1), (rows - 2, cols - 2)):
            q, t = M.ball(pos[r * cols + c] + n[r * cols + c] * 0.002, (0.006,) * 3, 5, 7)
            f.add(Piece(rim, q, t, f.one(len(q), name)), "plate")
    return p


def turned(f, stuff, bone, path, wide, deep=None, around=16, hint=(0, 0, 1), flow=None, group="", shape=None, caps=True, line=1.0):
    """A turned thing that follows one bone: a shaft, a hat, a jug."""
    path = np.asarray(path, float)
    q, t, par = M.tube(path, wide, wide if deep is None else deep, around, hint, caps, shape)
    p = Piece(stuff, q, t, f.one(len(q), bone), path[-1] - path[0] if flow is None else flow, line=line)
    p.param = par
    return f.add(p, group or "thing")


def reed_hat(f, stuff, band, y=0.965, high=0.17, wide=0.155):
    """A pointed hat of woven reed: a tall outline."""
    c = np.array([0, y, 0.012])
    k = np.linspace(0, 1, 9)
    turned(f, stuff, "head", c + np.outer(k, (0, high, -0.015)), wide * (1 - k) ** 0.85 + 0.004, around=22, flow=(0, -1, 0), group="hat")
    turned(f, "shade", "head", c + np.outer([0.02, 0.0], (0, 1, 0)) + [0, -0.001, 0], [wide * 0.6, wide * 0.985], around=22, group="hat", caps=False)
    r = 0.62
    turned(f, band, "head", c + np.array([(0, high * 0.40, -0.006), (0, high * 0.52, -0.0075)]), [wide * r + 0.004, wide * (r - 0.10) + 0.004], around=22, caps=False, group="hat")


def weapon(f, points_y, name="weapon"):
    """The bone of what is in the hand: it stands in the grip, the thing points up from it."""
    f.bone(name, "", (0, 0, 0), (0, points_y, 0))
    f.wide()


def oar(f, wood, metal, wrap, tie, reach=0.82, behind=0.34):
    """The long oar-blade of a ferrywoman: ash wood, a broad blade with a metal edge, leather at the grip."""
    weapon(f, reach)
    top = reach - 0.43
    turned(f, wood, "weapon", [(0, -behind, 0), (0, -behind + 0.02, 0), (0, 0, 0), (0, top + 0.03, 0)], [0.013, 0.0115, 0.0105, 0.012], around=10, group="weapon")
    turned(f, metal, "weapon", [(0, -behind - 0.035, 0), (0, -behind - 0.02, 0), (0, -behind + 0.012, 0)], [0.006, 0.017, 0.015], around=10, group="weapon")
    turned(f, wrap, "weapon", M.bend([(0, -0.10, 0), (0, 0.10, 0)], 9), [0.0135, 0.0145, 0.0135, 0.0145, 0.0135, 0.0145, 0.0135, 0.0145, 0.0135], around=10, flow=(1, 0.4, 0), group="weapon")
    k = np.linspace(0, 1, 13)
    # a leaf of a blade: narrow neck, broad shoulder, a slanted point
    back = 0.016 + 0.040 * _soft(k, 0.02, 0.35) * (1 - 0.35 * _soft(k, 0.6, 1.0)) - 0.034 * _soft(k, 0.84, 1.0)
    edge = 0.016 + 0.052 * _soft(k, 0.02, 0.40) * (1 - 0.15 * _soft(k, 0.55, 0.9)) - 0.066 * _soft(k, 0.80, 1.0) ** 1.3
    y = top + k * (reach - top)
    prof = [(-1.0, 0.0), (-0.80, 0.55), (0.0, 1.0), (0.62, 0.62), (1.0, 0.0), (0.62, -0.62), (0.0, -1.0), (-0.80, -0.55)]
    pos, stu = [], []
    for i in range(len(k)):
        t = 0.012 * (1 - 0.55 * k[i])
        for u, v in prof:
            pos.append((u * (edge[i] if u > 0 else back[i]), y[i] + (0.022 * u * _soft(k[i], 0.75, 1.0)), v * t))
    pos = np.array(pos)
    tri = M.grid(len(k), 8, True)
    n = len(pos)
    pos = np.vstack([pos, pos[-8:].mean(0) + [0, 0.004, 0]])
    tri = np.vstack([tri, [(n, n - 8 + c, n - 8 + (c + 1) % 8) for c in range(8)]])
    if (M.normals(pos, tri)[:, 2] * pos[:, 2]).sum() < 0:
        tri = tri[:, ::-1]
    col = np.arange(n) % 8
    rim = np.isin(col, (3, 4, 5))[tri % (n + 1) % n].all(1) & (tri < n).all(1)
    rim |= (tri >= n - 16).all(1)
    for s, keep in ((metal, rim), (wood, ~rim)):
        ids, t = M.cut(tri[keep], np.ones(len(pos), bool))
        p = Piece(s, pos[ids], t, f.one(len(ids), "weapon"), (0, 1, 0))
        p.param[:, 0] = (pos[ids][:, 1] - top) / (reach - top)
        p.param[:, 1] = pos[ids][:, 0]
        p.blade = (k, back, edge)
        f.add(p, "weapon")
    turned(f, metal, "weapon", [(0, top - 0.035, 0), (0, top - 0.03, 0), (0, top + 0.02, 0), (0, top + 0.026, 0)], [0.013, 0.0175, 0.0175, 0.013], around=10, group="weapon")
    ribbon(f, "tie", tie, "weapon", (0, top - 0.045, 0.012), (0.25, -1, 0.1), 0.17, 0.014, 3)
    ribbon(f, "tie2", tie, "weapon", (0, top - 0.045, -0.012), (-0.2, -1, -0.1), 0.12, 0.011, 2)


def spear(f, wood, metal, tie, reach=0.80, behind=0.62):
    weapon(f, reach)
    top = reach - 0.17
    turned(f, wood, "weapon", [(0, -behind, 0), (0, 0, 0), (0, top, 0)], [0.010, 0.0115, 0.0105], around=9, group="weapon")
    k = np.linspace(0, 1, 9)
    w = np.interp(k, [0, 0.12, 0.35, 0.5, 1], [0.012, 0.036, 0.030, 0.026, 0.001])
    turned(f, metal, "weapon", [(0, top + x * 0.17, 0) for x in k], w, 0.010 * (1 - 0.7 * k), 8, group="weapon", flow=(0, 1, 0))
    # a hook, so it is no plain spear
    turned(f, metal, "weapon", M.bend([(0.01, top + 0.005, 0), (0.05, top + 0.01, 0), (0.07, top - 0.035, 0), (0.05, top - 0.065, 0)], 9), np.linspace(0.011, 0.002, 9), 0.006, 6, group="weapon")
    turned(f, tie, "weapon", [(0, top - 0.05, 0), (0, top, 0)], [0.015, 0.016], around=9, group="weapon", flow=(1, 0.3, 0))
    ribbon(f, "tie", tie, "weapon", (0, top - 0.04, 0.01), (0.2, -1, 0), 0.13, 0.014, 2)


def maul(f, wood, metal, wrap, reach=0.62, behind=0.30):
    """A heavy pole with the iron head of a mooring post."""
    weapon(f, reach)
    turned(f, wood, "weapon", [(0, -behind, 0), (0, 0, 0), (0, reach - 0.05, 0)], [0.016, 0.0155, 0.017], around=10, group="weapon")
    turned(f, wrap, "weapon", M.bend([(0, -0.12, 0), (0, 0.10, 0)], 7), [0.018, 0.0195, 0.018, 0.0195, 0.018, 0.0195, 0.018], around=10, group="weapon", flow=(1, 0.3, 0))
    k = [0, 0.02, 0.05, 0.155, 0.17, 0.2, 0.205]
    turned(f, metal, "weapon", [(0, reach - 0.2 + x, 0) for x in k], [0.03, 0.062, 0.066, 0.066, 0.075, 0.072, 0.03], around=8, group="weapon", flow=(0, 1, 0))

"""What hangs from a painted figure and moves with the wind: skirts, coats, ribbons, and the chains of bones that carry them.
"""
import numpy as np

import pnt_mesh as M
from pnt_mesh import Piece
from pnt_wear import _arm_field, _soft, both, either, fold_noise


# --- what hangs -----------------------------------------------------------------------------------------------------------------

def chain(f, name, kind, parent, points, **how):
    """Bones along a line, that swing. -> their numbers"""
    ids = []
    pts = [np.asarray(p, float) for p in points]
    names = []
    for i in range(len(pts) - 1):
        n = "%s_%d" % (name, i)
        ids.append(f.bone(n, parent, pts[i], pts[i + 1]))
        parent = n
        names.append(n)
    f.loose.append(dict({"kind": kind, "bones": names}, **how))
    return ids


def hang_weight(f, ids, t, root, take=0.12):
    """Points at t (0 top, 1 end) along a chain; at the top they still follow the bone `root`."""
    w = np.zeros((len(t), len(f.bones.names)))
    x = np.clip(t, 0, 1) * len(ids) - 0.5
    lo = np.clip(np.floor(x).astype(int), 0, len(ids) - 1)
    hi = np.clip(lo + 1, 0, len(ids) - 1)
    k = np.clip(x - lo, 0, 1)
    ids = np.array(ids)
    np.add.at(w, (np.arange(len(t)), ids[lo]), 1 - k)
    np.add.at(w, (np.arange(len(t)), ids[hi]), k)
    r = np.clip(1 - t / take, 0, 1) if take > 0 else np.zeros(len(t))
    w *= (1 - r)[:, None]
    w[:, f.bones.id(root)] += r
    return w


def skirt(f, stuff, lining, top=0.585, low=0.27, gap=20, vent=True, flare=0.07, waves=7, name="coat", edge=None, thick=0.005, front=1.0, rows=9, cols=34, bones=3, strands=8, deep=1.0):
    """The hanging part of a coat, a skirt or an apron. gap: half the open angle before her, in degrees; vent: open at the back; front: length of the front part.
    strands, bones: so many chains hang round her, each of so many bones: more of them fold finer. deep: how deep its folds are painted into its shape."""
    around = 72
    mid, a, r = f.girth(top, around, 0.02, 0.004)
    hip_mid, _, rh = f.girth(top - 0.10, around, 0.03, 0.012)
    ang = np.linspace(np.radians(gap), 2 * np.pi - np.radians(gap), cols)
    half = cols // 2
    if vent:                                     # two neighbours at the back stand on both sides of the cut
        ang[:half] = np.linspace(np.radians(gap), np.pi - 0.02, half)
        ang[half:] = np.linspace(np.pi + 0.02, 2 * np.pi - np.radians(gap), cols - half)
    look = lambda rr, x: np.interp(x, np.append(a, 2 * np.pi), np.append(rr, rr[0]))
    t = np.linspace(0, 1, rows)
    pos = np.zeros((rows, cols, 3))
    rng = f.rng
    ph = rng.uniform(0, 6.28, 3)
    for i, k in enumerate(t):
        lowhere = low + (1 - front) * (top - low) * 0.5 * (1 + np.cos(ang)) + 0.008 * np.sin(ang * 5 + ph[0])
        y = top + (lowhere - top) * k
        base = look(r, ang) * (1 - _soft(k, 0, 0.35)) + np.maximum(look(rh, ang), look(r, ang)) * _soft(k, 0, 0.35)
        wave = 0.5 * np.sin(ang * waves + ph[1]) + 0.35 * np.sin(ang * (waves * 1.7) + ph[2] + 2 * k)
        rad = base + flare * k ** 1.2 + (0.006 + 0.026 * k) * _soft(k, 0.0, 0.2) * wave * deep
        z0 = mid[2] * (1 - min(k * 3, 1)) + hip_mid[2] * min(k * 3, 1)
        pos[i] = np.stack([np.sin(ang) * rad, y, z0 + np.cos(ang) * rad], 1)
    # the chains hang at these angles
    n_ch = strands
    if vent:
        n_ch += n_ch % 2                         # as many on each side of the cut
        w = np.linspace(np.radians(gap) + 0.12, np.pi - (0.22 if strands <= 8 else 0.14), n_ch // 2)
        ca = np.concatenate([w, 2 * np.pi - w[::-1]])
    else:
        ca = np.linspace(np.radians(gap) + 0.12, 2 * np.pi - np.radians(gap) - 0.12, n_ch)
    chains = []
    for j, x in enumerate(ca):
        c = np.abs(ang - x).argmin()
        pts = [M.bend(pos[:, c], 40)[int(round(39 * k / bones))] for k in range(bones + 1)]
        chains.append(chain(f, "%s%d" % (name, j), "coat", "hips", pts, angle=float(np.degrees(x)), ring=name, cut=bool(vent)))
    f.wide()
    W = np.zeros((rows * cols, len(f.bones.names)))
    for c, x in enumerate(ang):
        d = np.sort(np.abs(ca - x))
        same = np.ones(n_ch, bool) if not vent else (ca < np.pi) == (x < np.pi)
        o = np.flatnonzero(same)
        k = np.interp(x, ca[o], np.arange(len(o)))
        lo = int(np.floor(k))
        hi = min(lo + 1, len(o) - 1)
        m = k - lo
        for i in range(rows):
            W[i * cols + c] = (1 - m) * hang_weight(f, chains[o[lo]], t[i:i + 1], "hips")[0] + m * hang_weight(f, chains[o[hi]], t[i:i + 1], "hips")[0]
    tri = M.grid(rows, cols, False)
    if vent:
        cut = ((tri % cols) == half - 1).any(1) & ((tri % cols) == half).any(1)
        tri = tri[~cut]
    P = pos.reshape(-1, 3)
    n = M.normals(P, tri)
    out = P - np.array([0, 0, 1]) * hip_mid[2]
    if (n * out * [1, 0, 1]).sum() < 0:
        tri = tri[:, ::-1]
        n = -n
    p = Piece(stuff, P, tri, W, line=1.0)
    p.param = np.stack([np.repeat(t, cols), np.tile(np.linspace(0, 1, cols), rows)], 1)
    p.loose[:] = p.param[:, 0]
    p.edge = edge
    p.waves = waves * 1.3
    f.add(p, name)
    # the inside, with a hem between
    q = P - n * thick
    e = M.rim_of(tri)
    if gap < 2 and not vent:                     # closed all round: only its hem has an edge
        e = np.array([x for x in e if x[0] >= (rows - 1) * cols and x[1] >= (rows - 1) * cols])
    k = len(P)
    ptri = tri[:, ::-1]
    inn = Piece(lining, q, ptri, W.copy(), line=1.0)
    inn.param = p.param.copy()
    inn.loose[:] = p.param[:, 0]
    f.add(inn, name)
    rimp = np.vstack([P, q])
    rt = np.array([(b, a_, a_ + k) for a_, b in e] + [(b, a_ + k, b + k) for a_, b in e])
    use = np.unique(rt)
    new = np.full(2 * k, -1)
    new[use] = np.arange(len(use))
    r_ = Piece(edge or stuff, rimp[use], new[rt], np.vstack([W, W])[use])
    r_.loose[:] = np.concatenate([p.param[:, 0]] * 2)[use]
    f.add(r_, name)
    return p


def ribbon(f, name, stuff, parent, start, way, length, width, bones=4, thick=0.004, kind="ribbon", tip=1.15, twist=0.3, group=""):
    """A flat band with loose end: a sash, a scarf, a tie on a weapon."""
    way = np.asarray(way, float) / np.linalg.norm(way)
    start = np.asarray(start, float)
    n = bones * 3 + 1
    path = np.array([start + way * length * k + np.array([0.004 * np.sin(k * 7), 0, 0.006 * np.sin(k * 6)]) for k in np.linspace(0, 1, n)])
    ids = chain(f, name, kind, parent, [path[int(round(i * (n - 1) / bones))] for i in range(bones + 1)])
    f.wide()
    k = np.linspace(0, 1, n)
    wide = width * (0.75 + (tip - 0.75) * k)
    pos, tri, par = M.tube(path, wide, np.full(n, thick), 8, (np.sin(twist), 0, np.cos(twist)), True, [1, 0.9, 1, 0.9, 1, 0.9, 1, 0.9])
    # a slanted end
    end = (n - 1) * 8
    pos[end:end + 8] += way * (0.35 * ((pos[end:end + 8] - path[-1]) @ np.cross(way, (0, 0, 1)))[:, None])
    p = Piece(stuff, pos, tri, hang_weight(f, ids, par[:, 0], parent, 0.05), way)
    p.param = par
    p.loose[:] = par[:, 0]
    return f.add(p, group or name)


def coat(f, stuff, lining, sleeve=0.0, low=0.27, gap=18, open_=0.045, loose=0.016, collar=True, edge=None, flare=0.07, vent=True, neck=0.835, front=1.0, strands=8, bones=3, waves=7, deep=1.0):
    """A long coat, open before her: body, collar and hanging part."""
    b = f.body
    y, x, z = b.pos[:, 1], np.abs(b.pos[:, 0]), b.pos[:, 2]
    torso = b.share("chest", "belly", "spine", "hips", "clav_l", "clav_r", "neck")
    m = both((torso - 0.4) * 0.05, y - 0.612, neck + 0.02 * _soft(z, 0.01, -0.02) - y, (0.3 - b.share("head", "thigh_l", "thigh_r")) * 0.05)
    m = both(m, either(x - open_ * (0.55 + 0.75 * _soft(y, 0.64, 0.80)), 0.01 - z))
    for s in "lr":
        t = b.along("upper_" + s)
        m = either(m, _arm_field(b, s, sleeve)) if sleeve > 0 else both(m, np.where(b.share("upper_" + s) > 0.02, (0.17 - t) * 0.14, 1))
    off = loose + 0.004 + 0.004 * _soft(y, 0.7, 0.8) + 0.005 * np.exp(-((y - 0.62) / 0.03) ** 2)
    if sleeve > 1:
        for s in "lr":
            off = off + loose * 0.8 * b.share("lower_" + s) * _soft(b.along("lower_" + s), 0, 1)
    fold = fold_noise(11, (0, 1, 0), (0.8, 0.8, 0.4), 0.09)
    p = M.shell(b, m, off, stuff, 9, least=0.009, folds=lambda q, n, of: fold(q, n) * 0.004, thick=0.012)
    p.param[:, 0] = p.pos[:, 1]
    p.edge = edge
    f.add(p, "coat")
    f.over.append((p, p.weight[:, [f.bones.id(n) for n in ("chest", "belly", "spine", "hips")]].sum(1) > 0.6))
    skirt(f, stuff, lining, 0.625, low, gap, vent, flare, edge=edge, front=front, cols=44 if strands <= 8 else 52, rows=9 if bones <= 3 else 12, strands=strands, bones=bones, waves=waves, deep=deep)
    if collar:
        around = 26
        ang = np.linspace(np.radians(38), 2 * np.pi - np.radians(38), around)
        c = f.at("neck") * 0.45 + f.tip("neck") * 0.55
        rows = []
        for h, rx, rz, o in ((-0.034, 0.050, 0.046, 0.0), (-0.010, 0.046, 0.044, 0.004), (0.012, 0.050, 0.050, 0.006), (0.006, 0.060, 0.060, 0.006), (-0.022, 0.071, 0.066, 0.004)):
            drop = -0.03 * np.maximum(np.cos(ang), 0) ** 2
            rows.append(np.stack([np.sin(ang) * rx, c[1] - 0.022 + h + drop, c[2] - 0.006 + np.cos(ang) * rz], 1))
        pos = np.vstack(rows)
        tri = M.grid(len(rows), around, False)
        k = len(pos)
        nn = M.normals(pos, tri)
        pos = np.vstack([pos, pos - nn * 0.003])
        tri = np.vstack([tri, tri[:, ::-1] + k])
        only = b.share("chest", "clav_l", "clav_r", "neck") > 0.6
        pp = Piece(lining, pos, tri, M.near_weight(b, pos, 6, only))
        f.add(pp, "collar")
    return p

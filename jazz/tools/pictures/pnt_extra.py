"""More things to wear for a painted person: scarf, cape, bag, hats, mask, plates of armour.
"""
import numpy as np

import pnt_hair
import pnt_mesh as M
from pnt_mesh import Piece
import pnt_wear as W
import pnt_hold
import pnt_hang


# --- more things to wear ------------------------------------------------------------------------------------------------------------

def scarf(f, stuff, long):
    b = f.body
    c = f.at("neck") * 0.5 + f.tip("neck") * 0.5
    only = b.share("chest", "clav_l", "clav_r", "neck") > 0.6
    for i, (y, rx, rz, w) in enumerate(((-0.038, 0.062, 0.060, 0.019), (-0.018, 0.056, 0.055, 0.017))):
        a = np.linspace(0, 2 * np.pi, 21)
        ring = np.stack([np.sin(a) * rx, c[1] + y - 0.018 * np.cos(a) + 0.003 * np.sin(a * 5 + i), c[2] + 0.004 + np.cos(a) * rz], 1)
        q, t, par = M.tube(ring, w * (1 + 0.12 * np.sin(a * 4 + i)), w * 0.9, 8, (0, 1, 0), False)
        p = Piece(stuff, q, t, M.near_weight(b, q, 6, only), (1, 0, 0))
        p.param = par
        f.add(p, "scarf")
    if long:
        at = np.array([-0.030, c[1] - 0.045, c[2] - 0.052])
        pnt_hang.ribbon(f, "scarf_a", stuff, "chest", at, (-0.2, -0.6, -1), long, 0.024, 5, 0.006, "scarf")
        pnt_hang.ribbon(f, "scarf_b", stuff, "chest", at + [0.02, -0.004, 0], (0.1, -0.8, -1), long * 0.7, 0.021, 4, 0.006, "scarf")


def over_the_head(b, p, lift):
    """A hat grows where the head would come through it: every head has its own forehead."""
    head = b.pos[b.share("head", "neck") > 0.9]
    mid = np.array([0.0, head[:, 1].max() - 0.075, head[:, 2].mean()])
    d = head - mid
    far = np.linalg.norm(d, axis=1)
    d /= far[:, None]
    q = p.pos - mid
    r = np.linalg.norm(q, axis=1)
    near = (q / r[:, None]) @ d.T
    need = np.where(near > 0.97, far, 0).max(1) + lift
    k = np.maximum(need / r, 1.0)
    p.pos = mid + q * np.stack([k, np.where(q[:, 1] > 0.03, k, 1.0), k], 1)       # its lower edge goes out, not up


def cape(f, stuff, lining, low):
    """A round cape from the neck, over both arms' tops."""
    b = f.body
    y0 = 0.852
    rows, cols = 8, 30
    ang = np.linspace(np.radians(34), 2 * np.pi - np.radians(34), cols)
    t = np.linspace(0, 1, rows)
    pos = []
    for k in t:
        y = y0 - (y0 - low) * k - 0.02 * np.cos(ang) * (1 - k)
        rx = np.interp(k, [0, 0.22, 0.5, 1], [0.050, 0.150, 0.190, 0.205])
        rz = np.interp(k, [0, 0.22, 0.5, 1], [0.052, 0.098, 0.128, 0.150])
        w = 1 + 0.07 * k * np.sin(ang * 9) + 0.04 * k * np.sin(ang * 17 + 1)
        pos.append(np.stack([np.sin(ang) * rx * w, y + 0.012 * k * np.sin(ang * 13), -0.004 + np.cos(ang) * rz * w], 1))
    pos = np.vstack(pos)
    chains = []
    ca = np.radians([60, 110, 155, 205, 250, 300])
    for j, x in enumerate(ca):
        c = np.abs(ang - x).argmin()
        pts = [pos[int(round((2 + i * 5 / 2))) * cols + c] if i < 2 else pos[(rows - 1) * cols + c] for i in range(3)]
        chains.append(pnt_hang.chain(f, "cape%d" % j, "cape", "chest", pts, angle=float(np.degrees(x))))
    f.wide()
    w = np.zeros((len(pos), len(f.bones.names)))
    only = b.share("chest", "clav_l", "clav_r", "neck", "belly") > 0.5
    root = M.near_weight(b, pos, 6, only)
    for c, x in enumerate(ang):
        k = np.interp(x, ca, np.arange(6))
        lo, hi = int(np.floor(k)), min(int(np.floor(k)) + 1, 5)
        for i in range(rows):
            tt = np.array([np.clip((t[i] - 0.28) / 0.72, 0, 1)])
            z = (1 - (k - lo)) * pnt_hang.hang_weight(f, chains[lo], tt, "chest", 0)[0] + (k - lo) * pnt_hang.hang_weight(f, chains[hi], tt, "chest", 0)[0]
            q = np.clip((t[i] - 0.15) / 0.25, 0, 1)
            w[i * cols + c] = z * q + root[i * cols + c] * (1 - q)
    tri = M.grid(rows, cols, False)
    n = M.normals(pos, tri)
    if (n * pos * [1, 0, 1]).sum() < 0:
        tri, n = tri[:, ::-1], -n
    q2, t2, w2, ex = M.hem(pos, tri, w, n, 0.006)
    p = Piece(stuff, q2, t2, w2)
    p.param = np.vstack([np.stack([np.repeat(t, cols), np.tile(np.linspace(0, 1, cols), rows)], 1)] * 2)[np.concatenate([np.arange(len(pos)), ex])]
    p.loose[:] = p.param[:, 0]
    f.add(p, "cape")
    i = Piece(lining, pos - n * 0.006, tri[:, ::-1], w)
    i.loose[:] = np.repeat(t, cols)
    i.param = p.param[:len(pos)]
    f.add(i, "cape")


def bag(f, stuff, side):
    mid, a, r = f.girth(0.53, 28, 0.02, 0.008)
    x = side * (r[7] + 0.018)
    c = np.array([x, 0.515, mid[2] - 0.01])
    q, t = M.ball(c, (0.026, 0.045, 0.050), 9, 14)
    q[:, 1] = np.maximum(q[:, 1], c[1] - 0.036)
    f.add(Piece(stuff, q, t, f.one(len(q), "hips")), "bag")
    q, t = M.ball(c + [side * 0.006, 0.016, 0.002], (0.027, 0.033, 0.053), 8, 14)
    f.add(Piece(stuff, q, t, f.one(len(q), "hips")), "bag")


def hat(f, w, stuff, told):
    b = f.body
    eye = b.mark["eye_l.mid"][1]
    crown = b.pos[:, 1].max()
    col = w.get("colour", "#8a7448")
    kind = ([x for x in w["words"] if x in ("reed", "cap", "pot", "hood")] or ["cap"])[0]
    c = np.array([0, 0, 0.012])
    if kind == "reed":
        pnt_hold.reed_hat(f, stuff("hat", "reed", col, second=w.get("second")), stuff("band", "cloth", w.get("band", "#a8402e")), eye + 0.030, w.get("high", 0.17), w.get("wide", 0.155))
    elif kind == "cap":                          # a soft fisherman's cap
        n = stuff("hat", "wool", col)
        k = [(-0.004, 0.071, 0.079), (0.012, 0.075, 0.083), (0.022, 0.078, 0.087), (0.040, 0.080, 0.088), (0.056, 0.062, 0.070), (0.062, 0.025, 0.028)]
        t = pnt_hold.turned(f, n, "head", [c + [0, eye + 0.045 + y, -0.008 - 0.3 * max(y - 0.02, 0)] for y, _, _ in k], [x for _, x, _ in k], [z for _, _, z in k], 20, group="hat")
        over_the_head(b, t, 0.007)
        front = t.pos[t.pos[:, 1] < eye + 0.056][:, 2].max()
        q = [[0, eye + 0.047 - 0.003 * i, front - 0.006 + 0.0115 * i] for i in range(4)]
        p = pnt_hold.turned(f, n, "head", q, [0.062, 0.058, 0.046, 0.024], [0.006] * 4, 14, hint=(0, 1, 0), group="hat")
    elif kind == "pot":                          # a barrel of a helmet with a slit
        n = stuff("hat", "metal", col, second=w.get("second"))
        k = [(-0.075, 0.066, 0.076), (-0.02, 0.080, 0.092), (0.02, 0.082, 0.094), (0.062, 0.070, 0.080), (0.080, 0.040, 0.046), (0.084, 0.004, 0.004)]
        pnt_hold.turned(f, n, "head", [c + [0, eye + 0.012 + y, 0] for y, _, _ in k], [x for _, x, _ in k], [z for _, _, z in k], 20, group="hat")
        a = np.linspace(-1.15, 1.15, 13)
        slit = np.stack([np.sin(a) * 0.0825, np.full(13, eye + 0.006), 0.012 + np.cos(a) * 0.0945], 1)
        q, t, _ = M.tube(slit, 0.0075, 0.0035, 6, (0, 0, 1), True)
        f.add(Piece("shade", q, t, f.one(len(q), "head"), line=0), "hat")
        r = stuff("hat_rim", "metal", w.get("band", "#c79a4a"))
        pnt_hold.turned(f, r, "head", M.bend([(0, eye - 0.06, 0.092), (0, eye + 0.05, 0.103), (0, eye + 0.098, 0.03), (0, eye + 0.07, -0.075)], 12), 0.007, 0.007, 7, hint=(1, 0, 0), group="hat")
        pnt_hold.turned(f, r, "head", [c + [0, eye - 0.070, 0], c + [0, eye - 0.055, 0]], [0.071, 0.075], [0.081, 0.085], 20, group="hat", caps=False)
    else:                                        # hood
        n = stuff("hat", "cloth", col)
        s = pnt_hair.Scalp(f)
        d = b.pos - s.mid
        az = np.degrees(np.arctan2(d[:, 0], d[:, 2]))
        el = np.degrees(np.arcsin(np.clip(d[:, 1] / np.linalg.norm(d, axis=1), -1, 1)))
        m = W.both((b.share("head", "neck") - 0.6) * 0.05, W.either((el - 36) * 0.0015, (np.abs(az) - 62) * 0.0015), b.pos[:, 1] - 0.85)
        f.add(M.shell(b, m, 0.022, n, 14, least=0.012, thick=0.014), "hat")


def mask(f, stuff):
    """A plain face of wood with two slits: whose face it is, nobody knows."""
    b = f.body
    eye = b.mark["eye_l.mid"]
    c = np.array([0, eye[1] - 0.012, eye[2] - 0.040])
    u, v = np.meshgrid(np.linspace(-1, 1, 13), np.linspace(-1, 1, 11))
    k = np.sqrt(np.maximum(1 - 0.5 * (u * v) ** 2, 0))
    x = np.sin(u * 1.15) * 0.062 * (1 - 0.22 * np.maximum(-v, 0) ** 1.5) * k
    y = v * 0.074
    z = np.cos(u * 1.15) * 0.080 * np.sqrt(np.maximum(1 - 0.35 * v ** 2, 0)) + 0.010 * np.exp(-(u / 0.16) ** 2) * (np.abs(v + 0.1) < 0.45)
    pos = np.stack([x, y, z], -1).reshape(-1, 3) + c
    tri = M.grid(11, 13, False)
    n = M.normals(pos, tri)
    if n[:, 2].sum() < 0:
        tri, n = tri[:, ::-1], -n
    q, t, w, _ = M.hem(pos, tri, f.one(len(pos), "head"), n, 0.008)
    p = f.add(Piece(stuff, q, t, w, (0, -1, 0), fine=1.8), "mask")
    for s in (-1, 1):
        a = np.linspace(-1, 1, 7)
        line = np.stack([s * (0.024 + a * 0.013), c[1] + 0.020 + 0.004 * a, 0 * a], 1)
        ti = [np.abs(pos[:, :2] - l[:2]).sum(1).argmin() for l in line]
        line[:, 2] = pos[ti, 2] + 0.002
        qq, tt, _ = M.tube(line, 0.0052 * np.sqrt(np.maximum(1 - a ** 2, 0.02)), 0.003, 6, (0, 0, 1), True)
        f.add(Piece("shade", qq, tt, f.one(len(qq), "head"), line=0), "mask")
    f.masked = True


def plates(f, stuff, rim, under):
    """Shoulders, breast, back, skirts of iron and shins. Each hangs on a bone of its own and can fly off."""
    b = f.body
    gm, a, r = f.girth(0.70, 28, 0.03, 0.012)
    pnt_hold.plate(f, "plate_breast", stuff, "chest", (0, 0.705, gm[2] + r[0] + 0.020), (0, 0.05, 1), (0, 1, 0), (0.108, 0.094), 0.42, rim=rim, point=0.25)
    pnt_hold.plate(f, "plate_back", stuff, "chest", (0, 0.710, gm[2] - r[14] - 0.018), (0, 0.05, -1), (0, 1, 0), (0.110, 0.098), 0.42, rim=rim)
    for s, k in (("l", 1), ("r", -1)):
        up = f.at("upper_" + s)
        e = f.tip("upper_" + s)
        d = (e - up) / np.linalg.norm(e - up)
        pnt_hold.plate(f, "plate_shoulder_" + s, stuff, "upper_" + s, up + d * 0.028 + np.array([k * 0.044, 0.044, 0]), (k, 0.95, 0.05), (-k * 0.4, 0.4, 0.0), (0.112, 0.096), 0.85, 7, 9, rim=rim)
        pnt_hold.plate(f, "plate_arm_" + s, stuff, "upper_" + s, up + d * 0.095 + np.array([k * 0.040, 0.030, 0]), (k, 0.80, 0.05), (-k * 0.4, 0.4, 0.0), (0.080, 0.050), 0.8, 5, 8, rim=rim)
        hm, _, hr = f.girth(0.53, 28, 0.03, 0.010)
        pnt_hold.plate(f, "plate_hip_" + s, stuff, "thigh_" + s, (k * (hr[5] * 0.86), 0.475, hm[2] + hr[2] * 0.66 + 0.026), (k * 0.75, 0.10, 0.75), (0, 1, 0), (0.074, 0.078), 0.5, 5, 8, rim=rim)
        kn = f.at("shin_" + s)
        pnt_hold.plate(f, "plate_shin_" + s, stuff, "shin_" + s, (kn[0] * 1.02, kn[1] - 0.090, kn[2] + 0.074), (0, 0.05, 1), (0, 1, 0), (0.054, 0.108), 0.6, 7, 7, rim=rim)

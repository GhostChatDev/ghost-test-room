"""What the body "frog" wears and holds: dungarees, a long scarf, the giant pencil.
"""
import numpy as np

from pnt_brush import soft
from pnt_frog_form import BENDS, END, Lump, POINT, R, unit
from pnt_frog_skin import disc
import pnt_mesh as M
from pnt_mesh import Piece
import pnt_wear as W
import pnt_hang


# --- what he wears ------------------------------------------------------------------------------------------------------------------------

def band(f, stuff, path, out, wide, thick, weight, group, line=1.0):
    """A flat strip along a path; out: which way its face looks at each place."""
    d = np.gradient(path, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    side = np.cross(d, out)
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    prof = [(-1, 0.0), (-0.92, 1.0), (0, 1.15), (0.92, 1.0), (1, 0.0), (0, -0.5)]
    pos = np.array([[p + sd * wide * u + o * thick * v for u, v in prof] for p, sd, o in zip(path, side, out)]).reshape(-1, 3)
    t = M.grid(len(path), len(prof), True)
    if (M.normals(pos, t) * np.repeat(out, len(prof), 0))[np.arange(len(pos)) % 6 == 2].sum() < 0:
        t = t[:, ::-1]
    p = Piece(stuff, pos, t, weight(pos), np.repeat(d, len(prof), 0), line=line)
    p.param = np.stack([np.repeat(np.linspace(0, 1, len(path)), len(prof)), np.tile([u for u, _ in prof], len(path))], 1)
    return f.add(p, group)


def dungarees(f, b, lump, loose):
    y, x, z = f.body.pos[:, 1], np.abs(f.body.pos[:, 0]), f.body.pos[:, 2]
    body = f.body
    arms = body.share("upper_l", "lower_l", "upper_r", "lower_r")
    legs = body.share("thigh_l", "thigh_r", "shin_l", "shin_r")
    front = soft(z, -0.01, 0.03)
    top = 0.440 + front * (0.104 * soft(0.094 - x, -0.012, 0.020))             # a waist, and before him a bib
    m = np.minimum.reduce([top - y, (0.35 - arms) * 0.05, (0.7 - body.share("foot_l", "foot_r")) * 0.05])
    for n in "lr":
        t = body.along("thigh_" + n)
        m = np.minimum(m, np.where(body.share("thigh_" + n, "shin_" + n) > 0.4, np.minimum((0.80 - t) * 0.22, (0.62 - body.share("shin_" + n, "foot_" + n)) * 0.05), 1))
    m = np.minimum(m, (0.62 - body.share("shin_l", "foot_l", "toes_l", "shin_r", "foot_r", "toes_r")) * 0.05)
    wide = np.zeros(len(y))
    for n in "lr":
        wide += body.share("thigh_" + n) * soft(body.along("thigh_" + n), 0.1, 0.85)
    off = loose * (0.9 + 1.25 * wide) + 0.004 * np.exp(-((y - 0.40) / 0.05) ** 2)
    fold = W.fold_noise(5, (0, 1, 0), (0.6, 1.0, 0.4), 0.10)
    p = M.shell(body, m, off, "denim", 5, folds=lambda q, n, of: fold(q, n) * (0.0022 + 0.0050 * of(wide)), thick=0.007)
    p.fine *= 1.1
    # the cloth between his legs hangs on his hips more than on his thighs: a thigh that goes far ahead does not pull it down to a pouch
    more = 0.62 * np.exp(-(p.pos[:, 0] / 0.060) ** 2)
    for n in "lr":
        i = b.id("thigh_" + n)
        p.weight[:, b.id("hips")] += p.weight[:, i] * more
        p.weight[:, i] *= 1 - more
    f.add(p, "dungarees")
    f.hidden |= W.inner(body, m > 0, 2)
    torso = body.share("chest", "belly", "hips", "neck") > 0.6
    near = lambda q: M.near_weight(body, q, 5, torso)
    # turned-up ends of the legs
    for n in "lr":
        ring = []
        i = b.id("thigh_" + n)
        a, e = b.at[i], b.tip[i]
        d = unit(e - a)
        side = unit(np.cross(d, [0, 0, 1.0]))
        up = np.cross(d, side)
        for k, g in ((0.66, 0.000), (0.665, 0.009), (0.735, 0.0125), (0.805, 0.0095), (0.815, 0.0)):
            c = a + (e - a) * k
            r = []
            for o in np.arange(20) / 20 * 2 * np.pi:
                w = side * np.sin(o) + up * np.cos(o)
                s = np.linspace(0.02, 0.14, 60)
                v = lump(c + s[:, None] * w)
                r.append(s[np.argmax(v > 0)] if (v > 0).any() else 0.08)
            r = np.minimum(np.array(r), 0.075)
            r = 0.5 * r + 0.25 * (np.roll(r, 1) + np.roll(r, -1)) + loose * 1.9 + g
            o = np.arange(20) / 20 * 2 * np.pi
            ring.append(c + (np.sin(o) * r)[:, None] * side + (np.cos(o) * r)[:, None] * up)
        only = body.share("thigh_" + n, "shin_" + n) > 0.5
        f.add(W.bandof(ring, "cuff", lambda q: M.near_weight(body, q, 5, only), d), "dungarees")
    # a pocket on the belly
    X, Y = f.body.pos[:, 0], y
    box = 0.050 - np.maximum(np.abs(X), np.abs(Y - 0.440) * 1.22 + 0.0) - 0.014 * soft(np.abs(X) + (0.44 - Y), 0.055, 0.095)
    p = M.shell(body, np.minimum(box, z - 0.02), loose * 0.9 + 0.0085, "pocket", 1, thick=0.006)
    f.add(p, "dungarees")
    face = [p for p in f.pieces if p.stuff in ("denim", "pocket")]

    def stitches(points, on):
        """Small slanted stitches along a line that is seen from the front, laid on the cloth that is there."""
        pts = M.bend(points, 200)
        far = np.append(0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1)))
        q, n = on.pos, on.normal()
        ok = n[:, 2] > 0.1
        for at in np.arange(0.008, far[-1], 0.0225):
            x, y_ = np.interp(at, far, pts[:, 0]), np.interp(at, far, pts[:, 1])
            way = np.array([np.interp(at + 0.004, far, pts[:, 0]) - x, np.interp(at + 0.004, far, pts[:, 1]) - y_])
            d2 = (q[ok][:, 0] - x) ** 2 + (q[ok][:, 1] - y_) ** 2
            near4 = np.argsort(d2)[:4]
            k = 1 / (d2[near4] + 1e-6)
            k /= k.sum()
            o = unit(k @ n[ok][near4])
            z_ = q[ok][near4][:, 2].max() + 0.0005
            disc(f, "stitch", np.array([x, y_, z_]), o, 0.0026, 0.0072, lambda m: near(np.repeat([[x, y_, z_]], m, 0)), "stitch", turn=-np.arctan2(way[0], way[1]))
    stitches([(-0.075, 0.415, 0), (-0.077, 0.47, 0), (-0.073, 0.522, 0)], face[0])
    stitches([(0.075, 0.415, 0), (0.077, 0.47, 0), (0.073, 0.522, 0)], face[0])
    stitches([(-0.042, 0.4655, 0), (0, 0.4640, 0), (0.044, 0.4655, 0)], face[1])
    for s in (1, -1):                             # straps: over the shoulder and crossed at the back
        pts = M.bend([(s * 0.066, 0.512, 0.10), (s * 0.070, 0.565, 0.075), (s * 0.070, 0.602, 0.0), (s * 0.052, 0.560, -0.08), (s * 0.018, 0.490, -0.10), (-s * 0.030, 0.425, -0.11)], 26)
        chest = Lump()
        chest.parts = [q for q in lump.parts if q[0] in ("chest", "belly", "hips", "neck", "upper_l", "upper_r")]
        pts = chest.onto(pts, 0.009)
        out = chest.slope(pts)
        band(f, "denim", pts, out, 0.0165, 0.0045, near, "dungarees")
        c = pts[1] + out[1] * 0.007
        q, t = M.ball((0, 0, 0), (0.0145, 0.0145, 0.0055), 6, 12)
        e1 = unit(np.cross([0, 1, 0], out[1]))
        q = q @ np.stack([e1, np.cross(out[1], e1), out[1]]) + c
        f.add(Piece("button", q, t, near(q), line=0.8, fine=1.3), "dungarees")


def scarf(f, b, long):
    chest = lambda q: M.near_weight(f.body, q, 5, f.body.share("chest", "neck") > 0.7)
    a = np.arange(30) / 30 * 2 * np.pi
    for y, rx, rz, r, tilt, turn in ((0.590, 0.098, 0.090, 0.030, 0.10, 0.0), (0.604, 0.088, 0.082, 0.027, -0.16, 1.1)):       # wound twice
        path = np.stack([np.sin(a) * rx, y + tilt * 0.12 * np.sin(a + turn) - 0.018 * np.maximum(np.cos(a), 0), np.cos(a) * rz + 0.004], 1)
        t = M.grid(30, 10, True)
        c = np.arange(10) / 10 * 2 * np.pi
        t = np.vstack([t, [(290 + i, 290 + (i + 1) % 10, i) for i in range(10)], [(290 + (i + 1) % 10, (i + 1) % 10, i) for i in range(10)]])
        out = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
        rr = r * (1 + 0.10 * np.sin(a * 3 + turn) + 0.05 * np.sin(a * 7))
        q = path[:, None] + out[:, None] * (np.sin(c)[None, :] * (0.72 * rr)[:, None])[..., None] + np.array([0, 1, 0]) * (np.cos(c)[None, :] * rr[:, None])[..., None]
        wr = 1 + 0.10 * np.sin(c * 3 + a[:, None] * 2)
        q = path[:, None] + (q - path[:, None]) * wr[..., None]
        q = q.reshape(-1, 3)
        if (M.normals(q, t) * (q - np.repeat(path, 10, 0))).sum() < 0:
            t = t[:, ::-1]
        p = Piece("scarf", q, t, chest(q), np.repeat(np.roll(path, -1, 0) - path, 10, 0))
        p.param = np.stack([np.repeat(a, 10), np.tile(c, 30)], 1)
        f.add(p, "scarf")
    knot = np.array([-0.052, 0.596, -0.084])
    q, t = M.ball(knot, (0.034, 0.030, 0.028), 9, 12)
    f.add(Piece("scarf", q, t, chest(q), (1, 0.3, 0)), "scarf")
    for name, start, way, l, w, n in (("tail_a", knot + [0.006, -0.004, -0.012], (-0.20, -0.62, -0.78), long, 0.058, 8), ("tail_b", knot + [-0.016, -0.006, -0.010], (0.12, -0.80, -0.60), long * 0.74, 0.050, 6)):
        p = pnt_hang.ribbon(f, name, "scarf", "chest", start, way, l, w, n, 0.0055, "scarf", 1.12, 0.35, "tails")
        p.line[:] = 0.9


def pencil(f, wood):
    """Old Cedar: six sides, a cone of wood, a point of graphite, a ring of metal, a pink eraser. The point is up."""
    b = f.body.bones
    b.add("weapon", "", (0, 0, 0), (0, POINT, 0))
    for i, y in enumerate(BENDS):                 # so that it can bend a little when it is swung hard
        b.add("bend%d" % i, "weapon" if i == 0 else "bend%d" % (i - 1), (0, y, 0), (0, y + 0.1, 0))
    f.wide()
    six = np.radians(np.sort(np.concatenate([np.arange(6) * 60 + 5.5, np.arange(6) * 60 - 5.5]) % 360))
    y0, y1 = END + 0.145, POINT - 0.215

    def ring(y, r, round_):
        k = np.cos(np.pi / 6) / np.cos((six + np.pi / 6) % (np.pi / 3) - np.pi / 6)        # six flat sides, the edges a little worn
        k = np.minimum(k * 1.075, 1.03)
        k = k + (0.965 - k) * round_
        return np.stack([np.sin(six) * r * k, np.full(12, y), np.cos(six) * r * k], 1)

    def turn(stuff, ys, rs, rounds, group="weapon", fine=1.0, cap0=False, cap1=False, line=1.0):
        q = np.vstack([ring(y, r, o) for y, r, o in zip(ys, rs, rounds)])
        t = M.grid(len(ys), 12, True)
        n = len(q)
        for yes, row, y in ((cap0, 0, ys[0]), (cap1, len(ys) - 1, ys[-1])):
            if yes:
                q = np.vstack([q, [[0, y, 0]]])
                t = np.vstack([t, [(len(q) - 1, row * 12 + c, row * 12 + (c + 1) % 12) if row else (len(q) - 1, (c + 1) % 12, c) for c in range(12)]])
        nn = M.normals(q, t)
        if (nn[:n] * q[:n] * [1, 0, 1]).sum() < 0:
            t = t[:, ::-1]
        w = np.zeros((len(q), len(b.names)))
        far = np.interp(q[:, 1], [BENDS[0] - 0.12] + [y + 0.12 for y in BENDS], [0, 1, 2, 3])        # 0: the stiff part, 1 to 3 the joints one after the other
        for i, name in enumerate(["weapon", "bend0", "bend1", "bend2"]):
            w[:, b.id(name)] = np.maximum(1 - np.abs(far - i), 0)
        p = Piece(stuff, q, t, w, (0, 1, 0), fine=fine, line=line)
        p.param = np.stack([q[:, 1], np.arctan2(q[:, 0], q[:, 2])], 1)
        return f.add(p, group)
    k = np.linspace(0, 1, 15)
    turn("lacquer", y0 + (y1 - y0) * k, R * (1 + 0.012 * np.sin(k * 23)), 0 * k)
    c = np.linspace(0, 1, 8)
    turn("cedar", y1 + (POINT - 0.062 - y1) * c, R + (0.0135 - R) * c, soft(c, 0, 0.25), fine=1.2)
    g = np.linspace(0, 1, 5)
    turn("graphite", POINT - 0.062 + 0.062 * g, 0.0135 + (0.0022 - 0.0135) * g, 0 * g + 1, cap1=True, fine=1.2)
    ys = np.array([0.0, 0.004, 0.018, 0.022, 0.030, 0.034, 0.048, 0.052, 0.060, 0.064, 0.080, 0.084])
    rs = np.array([1.00, 1.10, 1.10, 1.02, 1.02, 1.12, 1.12, 1.02, 1.02, 1.10, 1.10, 1.00])
    turn("ring", END + 0.063 + ys, R * rs, 0 * ys + 1)
    e = np.linspace(0, 1, 7)
    turn("rubber", END + 0.066 * e, R * np.array([0.42, 0.76, 0.93, 0.99, 1.0, 1.0, 1.0]), 0 * e + 1, cap0=True)
    return y0, y1

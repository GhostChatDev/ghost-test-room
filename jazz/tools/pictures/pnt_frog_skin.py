"""The skin of the body "frog": trunk and limbs, the wide head with its mouth, the eyes, fingers with pads, webbed feet.
"""
import numpy as np

from pnt_brush import soft
from pnt_frog_form import ASIDE, egg, EYE, eye_frame, EYE_R, finger_places, hand_frame, LID_R, LIP, LOW, Lump, mould, PUPIL, RISE, rod, SHAPES, TOE, toe_way, unit, UP, WIDE
import pnt_mesh as M
from pnt_mesh import Piece


# --- his skin -------------------------------------------------------------------------------------------------------------------------

def torso_and_limbs(b):
    at, tip = (lambda n: b.at[b.id(n)]), (lambda n: b.tip[b.id(n)])
    t = Lump()
    t.add("belly", egg((0, 0.415, 0.016), (0.122, 0.118, 0.112)))
    t.add("hips", egg((0, 0.350, -0.006), (0.112, 0.078, 0.098)), 0.05)
    t.add("chest", egg((0, 0.525, 0.0), (0.096, 0.080, 0.080)), 0.06)
    t.add("neck", rod((0, 0.57, 0), (0, 0.655, 0.0), 0.062, 0.070), 0.03)
    for n in "lr":
        u, l, h = at("upper_" + n), at("lower_" + n), at("hand_" + n)
        t.add("upper_" + n, rod(u, l, 0.037, 0.029), 0.035)
        t.add("lower_" + n, rod(l, h, 0.030, 0.0235), 0.012)
        th, sh, fo, ba = at("thigh_" + n), at("shin_" + n), at("foot_" + n), at("toes_" + n)
        t.add("thigh_" + n, rod(th, sh, 0.070, 0.043), 0.035)
        t.add("thigh_" + n, egg(th + (sh - th) * 0.42 + [0, 0.004, -0.004], (0.071, 0.071, 0.080)), 0.03)
        t.add("shin_" + n, rod(sh, fo, 0.042, 0.024), 0.014)
        t.add("shin_" + n, egg(sh + (fo - sh) * 0.34 + [0, -0.006, -0.004], (0.043, 0.056, 0.050)), 0.02)
        t.add("foot_" + n, rod(fo, ba + [0, 0.004, 0], 0.026, 0.025), 0.012)
    return t


def head_shape():
    h = Lump()
    h.add("head", egg((0, 0.765, 0.010), (0.222, 0.130, 0.180)))
    h.add("head", egg((0, 0.712, 0.018), (0.252, 0.093, 0.196)), 0.06)
    h.add("head", egg((0, 0.742, 0.130), (0.150, 0.078, 0.088)), 0.09)
    for s in (1, -1):                             # cheeks that a smile pushes up
        h.add("head", egg((s * 0.182, 0.757, 0.070), (0.066, 0.046, 0.072)), 0.045)
    for s in (1, -1):
        h.add("head", egg((s * 0.128, 0.868, 0.008), (0.088, 0.086, 0.088)), 0.055)
    return h


def around(p):
    return np.arctan2(p[:, 0], p[:, 2] + 0.02)


def lips(phi):
    """How high his mouth runs, there: a clear U."""
    u = np.minimum(np.abs(phi) / WIDE, 1.0)
    return LIP + RISE * (0.75 * u ** 2 + 0.25 * u ** 5)


def moved(shape, p, low, head):
    """Where a place of his face goes in this shape. low: it belongs to the lower lip and the chin."""
    phi = around(p)
    u = np.abs(phi) / WIDE
    dy = p[:, 1] - lips(phi)
    m = np.sqrt(np.maximum(1 - np.minimum(u, 1) ** 2, 0))
    corner = np.exp(-((u - 1) / 0.42) ** 2) * np.exp(-(dy / 0.070) ** 2)
    middle = np.exp(-(phi / 0.50) ** 2) * np.exp(-(dy / 0.050) ** 2)
    beside = np.where(u < 1, 1.0, soft(1.75 - u, 0.0, 0.75))         # the whole mouth, and it fades on the cheeks
    side = np.sign(p[:, 0])
    q = p.copy()
    if shape == "open":
        jaw = m ** 0.9 * soft(p[:, 2], -0.04, 0.09)
        q[:, 1] += np.where(low, -0.108 * jaw, 0.026 * m * np.exp(-np.maximum(dy, 0) / 0.045))
        q[:, 2] += np.where(low, -0.020 * jaw, 0)
        q[:, 0] *= np.where(low, 1 - 0.05 * jaw, 1)
    elif shape == "smile":
        q[:, 1] += 0.026 * corner - 0.008 * middle
        q[:, 0] += side * 0.010 * corner
        lifted = np.exp(-((u - 1.15) / 0.40) ** 2) * np.exp(-((dy - 0.030) / 0.035) ** 2)
        q[:, 1] += 0.010 * lifted
    elif shape == "frown":
        to = LIP + 0.026 - 0.046 * np.minimum(u, 1.0) ** 2
        q[:, 1] += (to - lips(phi)) * beside * np.exp(-(dy / 0.095) ** 2)
    elif shape == "smirk":
        q[:, 1] += np.where(p[:, 0] < 0, 0.022, -0.058) * corner * np.minimum(u, 1)
        q[:, 0] += np.where(p[:, 0] < 0, -0.012, -0.010) * corner
    elif shape == "round":
        k = np.exp(-(dy / 0.085) ** 2)
        to = np.where(u < 1, 0.32 * u, np.where(u < 2.4, 0.32 + (u - 1) * 2.08 / 1.4, u))          # the lips slide round his head to the middle, the cheeks are drawn after them
        a = np.sign(phi) * (u + (to - u) * k) * WIDE - phi
        q = turned(p, a)
        q[:, 1] -= (lips(phi) - LIP) * k * 0.95
    elif shape == "aside":
        k = np.exp(-(dy / np.where(dy > 0, 0.075, 0.19)) ** 2) * soft(np.radians(150) - np.abs(phi), 0, np.radians(95))
        k *= np.where(phi > 0, soft(2.1 - u, 0.0, 1.0), 1.0)         # the far cheek stays where it is, with its freckles
        q = turned(p, -ASIDE * k)
    elif shape == "grit":
        q[:, 1] += 0.0130 * np.sin(phi * 9.5 + 0.4) * np.exp(-(dy / 0.034) ** 2) * (u < 1.05)
    if shape != "open" and head is not None:
        q = head.onto(q, head(p), 2)
    return q


def turned(p, a):
    """Round the upright axis of his head."""
    q = p.copy()
    z = p[:, 2] + 0.02
    q[:, 0], q[:, 2] = p[:, 0] * np.cos(a) + z * np.sin(a), z * np.cos(a) - p[:, 0] * np.sin(a) - 0.02
    return q


def disc(f, stuff, at, out, wide, high, weight, group, shapes=None, turn=0.0):
    """A small flat drop of paint on a surface: a freckle, a stitch. It stays sharp however large he is shown."""
    side = unit(np.cross([0, 1, 0], out))
    up = np.cross(out, side)
    side, up = side * np.cos(turn) + up * np.sin(turn), up * np.cos(turn) - side * np.sin(turn)
    a = np.arange(12) / 12 * 2 * np.pi
    q = at + out * 0.0012 + np.outer(np.sin(a) * wide, side) + np.outer(np.cos(a) * high, up)
    q = np.vstack([q, at + out * 0.0030])
    t = np.array([(12, (i + 1) % 12, i) for i in range(12)])
    if (M.normals(q, t) @ out).sum() < 0:
        t = t[:, ::-1]
    p = Piece(stuff, q, t, weight(len(q)), line=0.0, fine=0.8)
    mid = np.repeat(np.asarray(at, float)[None], len(q), 0)
    p.shapes = {s: go(mid) - mid for s, go in (shapes or {}).items()}
    return f.add(p, group)


def head_pieces(f, b, skin):
    shape = head_shape()
    pos, tri = mould(shape, (-0.30, 0.58, -0.24), (0.30, 0.99, 0.26), 0.0165)
    phi = around(pos)
    field = pos[:, 1] - lips(phi)
    field = np.where(np.abs(field) < 1e-6, 1e-6, field)
    made, out, all_tri = {}, [], []
    rims = {True: [], False: []}
    for low in (False, True):
        t, i, j, k = M.clip(tri, -field if low else field)
        P = pos[i] + (pos[j] - pos[i]) * k[:, None]
        ids = np.zeros(len(P), int)
        inner = np.abs(around(P)) < WIDE * 0.985
        for n in range(len(P)):
            cut = i[n] != j[n]
            key = (int(i[n]), int(j[n]), low if not cut or inner[n] else None)
            if key not in made:
                made[key] = len(out)
                out.append((P[n], low))
                if cut and inner[n]:
                    rims[low].append(made[key])
            ids[n] = made[key]
        all_tri.append(ids[t])
    P, low = np.array([q for q, _ in out]), np.array([x for _, x in out])
    tri = np.vstack(all_tri)
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
    w = np.zeros((len(P), len(b.names)))
    sac = 0.95 * np.exp(-(np.linalg.norm((P - [0, 0.640, 0.085]) / [0.115, 0.055, 0.095], axis=1)) ** 2) * low * soft(lips(around(P)) - P[:, 1], 0.012, 0.045)
    w[:, b.id("throat")] = sac
    w[:, b.id("head")] = 1 - sac
    head = Piece(skin, P, tri, w, (0, -1, 0), fine=1.7)
    head.front = 0.45 * soft(P[:, 2], -0.02, 0.08)
    head.shapes = {s: moved(s, P, low, shape) - P for s in SHAPES if s != "small"}
    f.add(head, "head")
    one = lambda n, bone="head": f.one(n, bone)
    # the edge of his lips: a dark line on the upper and on the lower one; shut they are one
    a = np.linspace(-WIDE * 1.05, WIDE * 1.05, 33)
    line = shape.onto(np.stack([np.sin(a) * 0.23, lips(a), np.cos(a) * 0.20 - 0.02], 1))
    line[:, 1] = lips(around(line))
    line = shape.onto(line, 0.0, 2)
    thick = 0.0074 * np.sqrt(np.maximum(1 - (np.linspace(-1, 1, 33)) ** 8, 0.30))
    for is_low in (False, True):
        q, t, _ = M.tube(line, thick, thick, 6, (0, 1, 0))
        p = Piece("ink", q, t, one(len(q)), line=0.0, fine=0.4)
        l = np.full(len(q), is_low)
        mid = np.vstack([np.repeat(line, 6, 0), line[:1], line[-1:]])
        p.shapes = {s: moved(s, mid, l, shape) - mid for s in SHAPES if s != "small"}
        f.add(p, "mouth")
    for s in (1, -1):                             # a dimple where the smile goes into the cheek
        t_ = np.linspace(-1, 1, 9)
        a = s * WIDE * (0.985 + 0.070 * (1 - t_ ** 2))
        q = np.stack([np.sin(a) * 0.23, LIP + RISE + 0.002 + 0.0135 * t_, np.cos(a) * 0.20 - 0.02], 1)
        q = shape.onto(q, 0.0, 4)
        mid = np.vstack([np.repeat(q, 6, 0), q[:1], q[-1:]])
        r_ = 0.0056 * np.sqrt(np.maximum(1 - t_ ** 2, 0.06))
        at, t, _ = M.tube(q, r_, r_, 6, (0, 1, 0))
        p = Piece("ink", at, t, one(len(at)), line=0.0, fine=0.4)
        p.shapes = {w: moved(w, mid, np.zeros(len(mid), bool), shape) - mid for w in SHAPES if w != "small"}
        for w in ("frown", "round"):              # who does not smile has none: it draws in to a point under the end of his lips
            p.shapes[w] = p.shapes[w][4 * 6] + (q[4] - [0, 0.010, 0] - at) * 0.98 - shape.slope(q[4][None])[0] * 0.006
        f.add(p, "mouth")
    # inside: a roof and a floor that meet far back
    n = len(line)
    k = np.linspace(0, 1, 6)
    back = line * [0.62, 0, 0.30] + [0, LIP + 0.015, 0]
    for is_low in (False, True):
        rows = np.array([line + (back - line) * x - [0, 0.0015 if x == 0 else 0, 0] for x in k])
        q = rows.reshape(-1, 3)
        t = M.grid(6, n, False)
        nn = M.normals(q + (np.array([0, 0.05, 0]) * np.sin(np.repeat(k, n) * np.pi)[:, None] * (-1 if is_low else 1)), t)
        if (nn[:, 1].sum() > 0) != is_low:
            t = t[:, ::-1]
        p = Piece("maw", q, t, one(len(q)), line=0.0, fine=0.5)
        far = np.repeat(k, n)[:, None]
        lead = np.tile(line, (6, 1))
        p.shapes = {s: (moved(s, lead, np.full(len(q), is_low), shape) - lead) * (1 - 0.72 * far) for s in SHAPES if s != "small"}
        if not is_low:                            # far back the roof goes down with the floor: no hole
            for s in p.shapes:
                p.shapes[s][-n:] = (moved(s, line, np.full(n, True), shape) - line) * 0.28
        if is_low:
            p.shapes["open"][:, 1] -= 0.012 * np.sin(np.repeat(k, n) * np.pi)
        p.param[:, 0] = far[:, 0]
        f.add(p, "mouth")
    q, t = M.ball((0, 0, 0), (1, 1, 1), 9, 14)
    q[:, 1] += 0.35 * soft(q[:, 2], 0.0, 1.0) - 0.25 * np.exp(-(q[:, 0] / 0.25) ** 2) * (q[:, 1] > 0)
    at = q * [0.062, 0.024, 0.062] + [0, LIP - 0.010, 0.104]
    p = Piece("tongue", at, t, one(len(at)), (0, 0, 1), line=0.35, fine=0.7)
    drop = 0.108 * (0.46 + 0.34 * soft(at[:, 2], 0.03, 0.16))
    p.shapes = {"open": np.stack([0 * drop, -drop + 0.012, 0.004 + 0 * drop], 1), "round": np.stack([-0.45 * at[:, 0], 0 * drop, 0 * drop], 1), "aside": turned(at, np.full(len(at), -ASIDE * 0.9)) * [0.80, 1, 0.80] - at}          # further in, or it would look out through his cheek
    f.add(p, "mouth")
    for at, r in _spots(shape):                   # three freckles on each cheek
        up = shape.slope(at[None])[0]
        disc(f, "freckle", at, up, r * 1.22, r, one, "face", {s: (lambda q, s=s: moved(s, q, np.zeros(len(q), bool), shape)) for s in SHAPES if s != "small"})
    for s in (1, -1):                             # nostrils
        c = shape.onto(np.array([[s * 0.024, 0.782, 0.21]]))[0]
        q, t = M.ball(c, (0.0085, 0.0062, 0.0060), 6, 9)
        p = Piece("ink", q, t, one(len(q)), line=0.0, fine=0.5)
        p.shapes = {}
        f.add(p, "nose")
    return shape


def eyes(f, b, skin):
    for s, n in ((1, "l"), (-1, "r")):
        c = EYE * [s, 1, 1]
        X, Y, Z = eye_frame(s)
        F = np.stack([X, Y, Z])
        q, t = M.ball((0, 0, 0), (1, 1, 1), 15, 22)
        p = Piece("eye", q[:, [0, 2, 1]] * [1, 1, 1] @ F * EYE_R + c, t[:, ::-1], f.one(len(q), "eye_" + n), line=0.0, fine=1.5)
        f.add(p, "eye")
        # the dark of it: a cap, so that it can get small
        rows, cols = 7, 24
        r = np.linspace(0, 1, rows)
        a = np.arange(cols) / cols * 2 * np.pi

        def cap(k):
            th = r * PUPIL * k
            y = np.stack([np.outer(np.sin(th), np.cos(a)), np.outer(np.sin(th), np.sin(a)), np.repeat(np.cos(th)[:, None], cols, 1)], -1).reshape(-1, 3)
            return y @ F * EYE_R * (1.020 if k == 1.0 else 1.060) + c
        q, t = cap(1.0), M.grid(rows, cols, True)
        if (M.normals(q, t) * (q - c)).sum() < 0:
            t = t[:, ::-1]
        t = t[(np.linalg.norm(np.cross(q[t[:, 1]] - q[t[:, 0]], q[t[:, 2]] - q[t[:, 0]]), axis=1) > 1e-9)]
        p = Piece("pupil", q, t, f.one(len(q), "eye_" + n), line=0.0, fine=1.0)
        p.shapes = {"small": cap(0.50) - q}
        f.add(p, "eye")
        for x, y, size in ((-0.33, 0.36, 0.0185), (0.27, -0.25, 0.0095)):
            d = unit([x, y, np.sqrt(1 - x * x - y * y)]) @ F
            q, t = M.ball((0, 0, 0), (size, size, 0.0035), 5, 12)
            e1 = unit(np.cross([0, 1, 0], d))
            q = q @ np.stack([e1, np.cross(d, e1), d]) + d * EYE_R * 1.064
            q = q / np.linalg.norm(q, axis=1, keepdims=True) * EYE_R * 1.066 + c          # round like the eye, so a shut lid covers it
            p = Piece("glint", q, t, f.one(len(q), "glint_" + n), line=0.0, fine=0.6)
            p.shapes = {"small": np.zeros((len(q), 3))}
            f.add(p, "eye")
        # two lids like half shells; they turn round the ball
        be = np.linspace(-np.pi / 2, np.pi / 2, 15)
        for lid, edge, way in (("lid_", UP, 1), ("low_", LOW, -1)):
            th = edge + way * np.linspace(0, np.radians(165), 13)
            place = lambda t_, r_: (np.outer(np.sin(be), X)[None] + np.cos(be)[None, :, None] * (np.cos(t_)[:, None, None] * Z + np.sin(t_)[:, None, None] * Y)) * r_ + c
            q = place(th, LID_R).reshape(-1, 3)
            t = M.grid(len(th), len(be), False)
            if (M.normals(q, t) * (q - c)).sum() < 0:
                t = t[:, ::-1]
            ok = np.linalg.norm(np.cross(q[t[:, 1]] - q[t[:, 0]], q[t[:, 2]] - q[t[:, 0]]), axis=1) > 1e-8
            p = Piece(skin, q, t[ok], f.one(len(q), lid + n), Z, fine=1.0)
            p.shapes = {"small": np.zeros((len(q), 3))}
            f.add(p, "lid")
            rim = place(np.array([edge]), LID_R + 0.0005)[0]
            r_ = (0.0062 if way > 0 else 0.0046) * np.sqrt(np.maximum(np.cos(be), 0.12))
            q, t, _ = M.tube(rim, r_, r_, 6, Z)
            p = Piece("ink", q, t, f.one(len(q), lid + n), line=0.0, fine=0.4)
            middle = np.vstack([np.repeat(rim, 6, 0), rim[0], rim[-1]])
            p.shapes = {"small": np.zeros((len(q), 3)), "bow": (q - middle) * (1.7 if way > 0 else 1.2) + unit(middle - c) * 0.004}
            f.add(p, "lid")


def hands(f, b, skin):
    for s, n in ((1, "l"), (-1, "r")):
        el, wr = b.at[b.id("lower_" + n)], b.at[b.id("hand_" + n)]
        F = np.stack(hand_frame(el, wr, s))
        put = lambda q: wr + np.asarray(q, float) @ F
        h = Lump()
        h.add("lower_" + n, rod(wr - F[0] * 0.05, wr, 0.0255, 0.0238))
        h.add("hand_" + n, rod(put([0.012, 0, 0]), put([0.045, 0, 0.0]), 0.026, 0.024), 0.02)
        h.add("hand_" + n, rod(put([0.034, -0.022, 0]), put([0.034, 0.022, 0]), 0.021, 0.021), 0.02)
        pads = []
        for k in range(4):
            q0, q1, q2, _, _ = finger_places(k)
            h.add("f%da_%s" % (k, n), rod(put(q0), put(q1), 0.0145, 0.0130), 0.008)
            h.add("f%db_%s" % (k, n), rod(put(q1), put(q2), 0.0130, 0.0125), 0.004)
            h.add("f%db_%s" % (k, n), egg(put(q2), (0.0212,) * 3), 0.006)
            pads.append(put(q2))
        lo = np.min([put(q) for k in range(4) for q in finger_places(k)[:3]] + [wr - F[0] * 0.06], 0) - 0.035
        hi = np.max([put(q) for k in range(4) for q in finger_places(k)[:3]] + [wr - F[0] * 0.06], 0) + 0.035
        q, t = mould(h, lo, hi, 0.0096)
        keep = ((q - (wr - F[0] * 0.034)) @ F[0]) > 0                # its end lies in the arm
        ids, t = M.cut(t, keep)
        q = q[ids]
        w = h.owners(q, b, 0.005)
        p = f.add(Piece(skin, q, t, M.smooth(w, t, 1), F[0]), "hand")
        p.pads = np.array(pads)


def feet(f, b, skin):
    for s, n in ((1, "l"), (-1, "r")):
        an, ball = b.at[b.id("foot_" + n)], b.at[b.id("toes_" + n)]
        h = Lump()
        h.add("foot_" + n, rod(an + (ball - an) * 0.45, ball, 0.0265, 0.0265))
        h.add("toes_" + n, egg(ball + [0, -0.002, 0.006], (0.040, 0.021, 0.034)), 0.015)
        pads = []
        for k in range(3):
            d = toe_way(k, s)
            tip = ball + d * TOE[k] + [0, -0.006, 0]
            h.add("toe%d_%s" % (k, n), rod(ball + d * 0.02 - [0, 0.003, 0], tip, 0.0185, 0.0145), 0.012)
            h.add("toe%d_%s" % (k, n), egg(tip, (0.0300, 0.0190, 0.0300)), 0.008)
            pads.append(tip)
        q, t = mould(h, np.array([min(p[0] for p in pads) - 0.05, -0.02, ball[2] - 0.09]), np.array([max(p[0] for p in pads) + 0.05, 0.10, max(p[2] for p in pads) + 0.05]), 0.0105)
        ids, t = M.cut(t, (q - an) @ unit(ball - an) > 0.050)
        q = q[ids]
        q[:, 1] = np.maximum(q[:, 1], 0.0)
        p = f.add(Piece(skin, q, t, M.smooth(h.owners(q, b, 0.008), t, 1), (0, 0, 1)), "foot")
        p.pads = np.array(pads)
        # the web between them, thin, with a hollow front edge
        for k in (0, 1):
            u, v = np.meshgrid(np.linspace(0.10, 0.90, 7), np.linspace(0, 1, 7), indexing="ij")
            uu = u * (1 - 0.24 * 4 * v * (1 - v) * soft(u, 0.3, 0.8))
            A, B = toe_way(k, s) * TOE[k], toe_way(k + 1, s) * TOE[k + 1]
            q = ball + (A * (1 - v)[..., None] + B * v[..., None]) * uu[..., None] + np.array([0, 1, 0]) * (-0.008 + 0.004 * np.sin(v * np.pi))[..., None]
            q = q.reshape(-1, 3)
            t = M.grid(7, 7, False)
            if M.normals(q, t)[:, 1].sum() < 0:
                t = t[:, ::-1]
            w = np.zeros((49, len(b.names)))
            vv = v.reshape(-1)
            w[:, b.id("toe%d_%s" % (k, n))], w[:, b.id("toe%d_%s" % (k + 1, n))] = 1 - vv, vv
            two = np.vstack([q, q - [0, 0.006, 0]])
            rim = M.rim_of(t)
            side = np.array([(y, x, x + 49) for x, y in rim] + [(y, x + 49, y + 49) for x, y in rim])
            p = f.add(Piece("web", two, np.vstack([t, t[:, ::-1] + 49, side]), np.vstack([w, w]), (0, 0, 1), line=0.8), "foot")
            p.param[:, 0] = np.concatenate([u.reshape(-1)] * 2)


FRECKLES = [(0.176, 0.776, 0.0165), (0.209, 0.752, 0.0140), (0.180, 0.727, 0.0125)]          # beside, how high, how large, as we see them from the front: between eye and corner of the mouth, as on the page


def _spots(head):
    """Places on his cheeks that lie there when one looks from the front."""
    out = []
    for x, y, r in FRECKLES:
        z = np.linspace(0.0, 0.26, 105)
        z = z[head(np.stack([np.full(105, x), np.full(105, y), z], 1)) < 0].max()
        for s in (1, -1):
            out.append((head.onto(np.array([[s * x, y, z]]))[0], r))
    return out

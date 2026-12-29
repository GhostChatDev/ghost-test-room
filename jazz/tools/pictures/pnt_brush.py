"""The painter: gives every place of a figure its colour and then goes over it with brush strokes, on the body itself, so that no seam shows.

The finished picture has the paint in its three colours. Its fourth channel is the height of the strokes: kit/paint lets the edge of a shadow break on it.
"""
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
from scipy.spatial import cKDTree

import pnt_mesh as M

KEY = np.array([0.30, 0.74, 0.60])          # the light that is painted in, weakly: from above and before him
KINDS = {   # how a stuff is painted: length and width of its strokes (body heights), how much each one differs, gloss
    "skin": dict(long=0.018, wide=0.0065, differs=0.028, gloss=0.25),
    "cloth": dict(long=0.045, wide=0.0085, differs=0.055, gloss=0.0),
    "wool": dict(long=0.022, wide=0.0085, differs=0.08, gloss=0.0),
    "leather": dict(long=0.030, wide=0.008, differs=0.075, gloss=0.45),
    "metal": dict(long=0.034, wide=0.006, differs=0.09, gloss=1.0),
    "wood": dict(long=0.055, wide=0.0040, differs=0.09, gloss=0.2),
    "hair": dict(long=0.060, wide=0.0036, differs=0.13, gloss=0.5),
    "reed": dict(long=0.045, wide=0.0036, differs=0.14, gloss=0.1),
    "shell": dict(long=0.026, wide=0.008, differs=0.08, gloss=0.35),
    "wing": dict(long=0.040, wide=0.006, differs=0.06, gloss=0.1),
    "glow": dict(long=0.012, wide=0.006, differs=0.04, gloss=0.0),
    "eye": dict(long=0.0, wide=0.0, differs=0.0, gloss=0.9),
    "flat": dict(long=0.020, wide=0.008, differs=0.03, gloss=0.0),
}


def rgb(c):
    c = c.lstrip("#")
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


def mix(a, b, k):
    k = np.asarray(k, float)
    return a + (b - a) * (k[..., None] if k.ndim else k)


def soft(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def shadow(c, k=1.0):
    """The same colour in the shade: darker, cooler, not gray."""
    s = c * np.array([0.52, 0.47, 0.60]) + np.array([0.012, 0.006, 0.035])
    return mix(c, s, k)


def bright(c, k=1.0):
    s = 1 - (1 - c) * np.array([0.62, 0.68, 0.80])
    return mix(c, s, k)


def noise(p, size, seed):
    """Soft spots in space, -1 to 1."""
    rng = np.random.default_rng(seed)
    out = np.zeros(len(p))
    for _ in range(5):
        d = rng.normal(0, 1, 3)
        d /= np.linalg.norm(d)
        q = rng.normal(0, 1, 3)
        out += np.sin(p @ d * 6.28 / size * rng.uniform(0.6, 1.5) + rng.uniform(0, 6.28) + 1.3 * np.sin(p @ q * 5 / size))
    return out / 3


def raster(uv, tri_values, side):
    """Fills triangles. uv (m,3,2) in px; tri_values: list of (m,3,k). -> which triangle lies on each px (-1 none) and the mixed values."""
    who = np.full((side, side), -1, np.int32)
    bary = np.zeros((side, side, 3), np.float32)
    for i, t in enumerate(uv):
        x0, y0 = np.floor(t.min(0) - 0.8).astype(int)
        x1, y1 = np.ceil(t.max(0) + 0.8).astype(int)
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, side), min(y1, side)
        if x1 <= x0 or y1 <= y0:
            continue
        a, b, c = t
        d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(d) < 1e-9:
            continue
        X = np.arange(x0, x1) + 0.5 - a[0]
        Y = (np.arange(y0, y1) + 0.5 - a[1])[:, None]
        v = (X * (c[1] - a[1]) - Y * (c[0] - a[0])) / d
        w = (Y * (b[0] - a[0]) - X * (b[1] - a[1])) / d
        u = 1 - v - w
        m = (u >= -0.02) & (v >= -0.02) & (w >= -0.02)
        if m.any():
            sub = who[y0:y1, x0:x1]
            sub[m] = i
            bary[y0:y1, x0:x1][m] = np.stack([u[m], v[m], w[m]], -1)
    ys, xs = np.nonzero(who >= 0)
    t, k = who[ys, xs], bary[ys, xs]
    out = [(q[t] * k[..., None]).sum(1) for q in tri_values]
    return who, ys, xs, t, out


def paint(pieces, stuffs, extra, side, seed=1):
    """pieces with .stuff (a name in stuffs: {"kind", "colour", ...}); extra(piece, place, colour) paints what only this figure has. -> picture (side, side, 4), uv for each piece"""
    uvs, scale = M.lay(pieces, side)
    ao = M.join_shade(pieces)
    uv, vals, owner = [], [[], [], [], [], [], []], []
    for i, p in enumerate(pieces):
        n = p.normal()
        soft_ = M.smooth(p.pos, p.tri, 4)
        size = max(np.linalg.norm(p.pos.max(0) - p.pos.min(0)), 1e-6)
        bump = ((p.pos - soft_) * n).sum(1)
        bump = M.smooth(bump, p.tri, 1)
        bump = np.clip(bump / (np.percentile(np.abs(bump), 92) + 1e-6), -1.5, 1.5) * (1 if size > 0.02 else 0)
        ao[i] = np.maximum(ao[i], getattr(p, "open", 0.0))
        p.ao = ao[i]
        for k, q in enumerate((p.pos, n, p.flow, p.param, ao[i][:, None], bump[:, None])):
            vals[k].append(q[p.tri])
        uv.append(uvs[i])
        owner.append(np.full(len(p.tri), i))
    owner = np.concatenate(owner)
    who, ys, xs, t, (P, N, F, Q, A, B) = raster(np.concatenate(uv), [np.concatenate(v) for v in vals], side)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    own = owner[t]
    A, B = A[:, 0], B[:, 0]
    col = np.zeros((len(P), 3))
    high = np.full(len(P), 0.5)
    rng = np.random.default_rng(seed)
    order = {}
    for i, p in enumerate(pieces):
        order.setdefault(p.stuff, []).append(i)
    for stuff, ids in order.items():
        spec = stuffs[stuff]
        kind = KINDS[spec["kind"]]
        m = np.isin(own, ids)
        if not m.any():
            continue
        base = np.zeros((m.sum(), 3))
        oo = own[m]
        for i in ids:
            j = oo == i
            if j.any():
                base[j] = under(spec, pieces[i], P[m][j], N[m][j], Q[m][j], A[m][j], B[m][j], extra)
        c = np.clip(base, 0, 1)
        h = np.full(len(c), 0.5)
        if kind["long"] > 0:
            strokes(c, h, P[m], N[m], F[m], kind, rng, spec.get("stroke", 1.0), extra.get("fine") if spec["kind"] == "skin" else None)
        for f in extra.get("over", []):
            for i in ids:
                j = oo == i
                if j.any():
                    c[j] = c[j] * 0.25 + np.clip(f(pieces[i], P[m][j], c[j]), 0, 1) * 0.75
        col[m], high[m] = c, h
    img = np.zeros((side, side, 4))
    img[ys, xs, :3] = col
    img[ys, xs, 3] = high
    # the paint runs on past the edge of every island
    near = distance_transform_edt(who < 0, return_distances=False, return_indices=True)
    img = img[near[0], near[1]]
    return Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA"), uvs


def under(spec, piece, P, N, Q, A, B, extra):
    """The colour under the strokes: the stuff, its pattern, a weak light from above, and the shade between things."""
    c = np.broadcast_to(rgb(spec["colour"]), (len(P), 3)).copy()
    kind = spec["kind"]
    two = rgb(spec["second"]) if spec.get("second") else None
    if kind == "hair" or kind == "reed":
        k = 0.5 + 0.5 * np.sin(Q[:, 1] * 6.28 * 5 + noise(P, 0.03, 3) * 1.5) if kind == "hair" else 0.5 + 0.5 * noise(P, 0.02, 5)
        c = mix(c, two if two is not None else bright(c, 0.45), 0.55 * soft(k, 0.45, 1.0))
        if kind == "reed":                       # woven rows
            c = shadow(c, 0.45 * soft(np.sin(P[:, 1] * 6.28 / 0.022 + 0.6 * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 12)), 0.2, 0.9))
    elif kind == "wood":
        k = noise(P * [1, 0.12, 1], 0.012, 6)
        c = mix(c, two if two is not None else shadow(c, 0.7), 0.45 * soft(k, -0.1, 0.9))
        if getattr(piece, "blade", False):       # painted waves on the blade, and a worn, pale edge all along it
            y, x = Q[:, 0], Q[:, 1]
            k, back, edge = piece.blade
            u = np.abs(x) / np.where(x > 0, np.interp(y, k, edge), np.interp(y, k, back))
            worn = soft(u + 0.10 * noise(P, 0.02, 21), 0.52, 0.78)
            c = mix(c, np.clip(rgb(spec["colour"]) * 1.35 + 0.10, 0, 1), 0.75 * worn)
            w = np.sin(x * 70 + 1.0) * 0.045
            for at in (0.20, 0.30, 0.40):
                c = mix(c, rgb(spec.get("mark", "#2f7f86")), 0.85 * soft(0.022 - np.abs(y - at - w), 0, 0.006))
    elif kind == "metal":
        c = mix(c, bright(c, 1.0), 0.5 * soft(noise(P, 0.06, 8), 0.0, 1.0))
        c = shadow(c, 0.35 * soft(noise(P, 0.035, 9), 0.2, 1.0))
        if getattr(piece, "blade", False):       # the lip that strikes is worn bright
            c = bright(c, 0.55)
        if two is not None:                      # verdigris, rust, mud: in the hollows
            c = mix(c, two, 0.7 * soft(-B + 0.8 * noise(P, 0.05, 11), 0.5, 1.4))
    elif kind in ("cloth", "wool", "leather", "flat", "shell"):
        c = mix(c, two if two is not None else bright(c, 0.5), 0.26 * soft(noise(P, 0.12, 12), -0.2, 1.0))
        c = shadow(c, 0.16 * soft(noise(P, 0.07, 13), 0.1, 1.0))
        if spec.get("stripe"):
            c = mix(c, rgb(spec["stripe"]), 0.8 * soft(np.sin(P[:, 1] * 6.28 / spec.get("every", 0.045)), 0.72, 0.84))
        c = folds(c, piece, P, Q, kind)
        if piece.loose.max() > 0 and spec.get("mud", 0.5):       # wet hem
            c = shadow(c, spec.get("mud", 0.5) * soft(Q[:, 0] + 0.10 * noise(P, 0.05, 15), 0.72, 1.05))
    for f in extra.get("paint", []):
        c = f(piece, P, N, Q, c)
    if kind in ("eye", "glow"):
        return c
    # form: hollows are dark and full, edges light
    light = 0.5 + 0.5 * (N @ KEY)
    c = shadow(c, 0.42 * soft(-B, 0.1, 1.2) + 0.80 * (1 - soft(A, 0.10, 0.85)) * (0.75 if kind == "skin" else 1.0))
    c = shadow(c, 0.28 * (1 - soft(light, 0.15, 0.55)))
    c = bright(c, 0.40 * soft(B, 0.35, 1.3) * light + 0.22 * soft(light, 0.72, 1.0))
    return c


def folds(c, piece, P, Q, kind):
    """Painted folds: a dark line on one side, a light one beside it. On what hangs they fall from the belt, elsewhere they lie across the pull."""
    if kind in ("flat", "leather", "shell"):
        return c
    if piece.loose.max() > 0:
        k = Q[:, 1] * 6.28 * getattr(piece, "waves", 9) + 0.9 * np.sin(Q[:, 0] * 4 + Q[:, 1] * 21)
        w = np.sin(k)
        deep = soft(Q[:, 0], -0.05, 0.25) * (0.75 + 0.25 * np.sin(k * 0.37 + 2))
        c = shadow(c, 0.62 * soft(w, 0.45, 0.98) * deep)
        return bright(c, 0.42 * soft(np.sin(k + 1.9), 0.55, 1.0) * deep)
    q = P * [1.0, 0.75, 1.0]
    n = noise(q, 0.085, 31)
    line = soft(1 - np.abs(n) * 5.5, 0.15, 0.95)
    where = soft(noise(P, 0.10, 32), -0.35, 0.45)
    c = shadow(c, 0.50 * line * where)
    return bright(c, 0.38 * soft(1 - np.abs(n - 0.16) * 6.5, 0.2, 1.0) * where)


def strokes(c, h, P, N, F, kind, rng, size, fine):
    """Lays strokes: first broad ones, then smaller ones on top. Each takes the colour under its middle and changes it a little."""
    n = len(P)
    tree = cKDTree(P)
    area = n and (np.median(tree.query(P[rng.integers(0, n, min(n, 400))], 2)[0][:, 1]) ** 2) * n
    src = c.copy()
    for k, cover, solid in ((1.35, 1.5, 0.85), (0.8, 1.6, 0.75), (0.5, 0.9, 0.65)):
        L, W = kind["long"] * k * size, kind["wide"] * k * size
        count = int(np.clip(cover * area / (L * W * 1.6), 6, 9000))
        at = rng.integers(0, n, count)
        s = np.ones(count)
        if fine is not None:
            s = fine(P[at])
        reach = tree.query_ball_point(P[at], L * s)
        jit = rng.normal(0, 1, (count, 4))
        for j in range(count):
            q = np.array(reach[j])
            i = at[j]
            if len(q) < 2:
                continue
            nn = N[i]
            d = F[i] + 0.35 * jit[j, 3] * np.cross(nn, F[i])
            d = d - nn * (d @ nn)
            ln = np.linalg.norm(d)
            if ln < 1e-6:
                continue
            d /= ln
            e = np.cross(nn, d)
            r = P[q] - P[i]
            u, v = r @ d / (L * s[j]), r @ e / (W * s[j])
            v = v + 0.35 * u * u * jit[j, 2]
            o = u * u + v * v
            m = (o < 1) & (N[q] @ nn > 0.35)
            if not m.any():
                continue
            q, u, v, o = q[m], u[m], v[m], o[m]
            tone = src[i] * (1 + kind["differs"] * jit[j, 0]) + kind["differs"] * 0.25 * jit[j, 1] * np.array([1, 0.1, -1])
            hair_ = 0.72 + 0.28 * np.sin(v * 9 + jit[j, 2] * 5)
            a = (solid * np.clip((1 - o) * 3, 0, 1) * hair_ * np.clip(1.25 - 0.6 * (u + 1) * 0.5, 0, 1))[:, None]
            c[q] += (tone - c[q]) * a
            h[q] += (np.clip(0.5 + 0.22 * jit[j, 0] + 0.16 * np.sin(v * 9 + jit[j, 2] * 5), 0, 1) - h[q]) * a[:, 0]
    np.clip(c, 0, 1, out=c)


# --- a look without Godot ---------------------------------------------------------------------------------------------------------

def view(pos, normal, uv, tri, picture, yaw=35.0, tall=480, wide=None, paper="#6f8a86"):
    """The figure drawn as it stands in its file: for the sheet that the maker looks at. A plain light, a dark edge."""
    a = np.radians(yaw)
    R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    p, n = pos @ R.T, normal @ R.T
    k = tall * 0.80
    wide = wide or int(tall * 1.0)
    x = p[:, 0] * k + wide * 0.45
    y = tall * 0.94 - p[:, 1] * k
    z = p[:, 2]
    depth = np.full((tall, wide), -1e9)
    out = np.broadcast_to(rgb(paper), (tall, wide, 3)).copy()
    pic = np.asarray(picture, float) / 255.0
    side = len(pic)
    t = np.stack([x, y], -1)[tri]
    f = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    light = np.array([0.45, 0.62, 0.64])
    for i in np.flatnonzero(f[:, 2] > 0):
        q = t[i]
        x0, y0 = np.maximum(np.floor(q.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 1, (wide, tall))
        if x1 <= x0 or y1 <= y0:
            continue
        a_, b_, c_ = q
        d = (b_[0] - a_[0]) * (c_[1] - a_[1]) - (b_[1] - a_[1]) * (c_[0] - a_[0])
        if abs(d) < 1e-9:
            continue
        X = np.arange(x0, x1) + 0.5 - a_[0]
        Y = (np.arange(y0, y1) + 0.5 - a_[1])[:, None]
        v = (X * (c_[1] - a_[1]) - Y * (c_[0] - a_[0])) / d
        w = (Y * (b_[0] - a_[0]) - X * (b_[1] - a_[1])) / d
        u = 1 - v - w
        m = (u >= 0) & (v >= 0) & (w >= 0)
        if not m.any():
            continue
        zz = u * z[tri[i, 0]] + v * z[tri[i, 1]] + w * z[tri[i, 2]]
        m &= zz > depth[y0:y1, x0:x1]
        if not m.any():
            continue
        depth[y0:y1, x0:x1][m] = zz[m]
        ks = np.stack([u[m], v[m], w[m]], -1)
        st = ks @ uv[tri[i]] * side
        cc = pic[np.clip(st[:, 1].astype(int), 0, side - 1), np.clip(st[:, 0].astype(int), 0, side - 1)]
        nn = ks @ n[tri[i]]
        l = soft(nn @ light + 0.25 * (cc[:, 3] - 0.5), 0.02, 0.32)
        out[y0:y1, x0:x1][m] = mix(shadow(cc[:, :3], 0.8), cc[:, :3] * 1.06, l)
    edge = np.zeros((tall, wide), bool)
    for s in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        edge |= (np.roll(depth, s, (0, 1)) - depth) > 0.03
    out[edge] = out[edge] * 0.3
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))

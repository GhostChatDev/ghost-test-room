"""Shapes of painted figures: pieces made of triangles, how they are cut out of a body, blown up into cloth, drawn as tubes, and laid flat for the paint.

Length 1 is the body from sole to crown. x to the figure's own left, y up, z where it looks. A piece remembers for every point which bones move it.
"""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree


FINE = {"hair": 0.62, "beard": 0.7, "sole": 0.5, "skirt_in": 0.6, "lining": 0.7, "shade": 0.3, "wood": 0.8, "coat": 0.8, "boots": 0.8, "trousers": 0.7}      # room in the picture for stuffs that need less


class Piece:
    """pos (n,3), tri (m,3), weight (n, bones), stuff: a word for the paint, shapes: moves of the face, flow: where brush and threads run."""

    def __init__(self, stuff, pos, tri, weight, flow=(0, -1, 0), shapes=None, line=1.0, fine=1.0, loose=0.0):
        self.stuff = stuff
        self.pos = np.asarray(pos, float)
        self.tri = np.asarray(tri, int).reshape(-1, 3)
        self.weight = np.asarray(weight, float)
        n = len(self.pos)
        self.flow = np.broadcast_to(np.asarray(flow, float), (n, 3)).copy()
        self.shapes = shapes or {}
        self.line = np.broadcast_to(np.asarray(line, float), (n,)).copy()        # how thick its dark line is
        self.fine = fine * FINE.get(stuff, 1.0)                                                         # how much room in the picture
        self.loose = np.broadcast_to(np.asarray(loose, float), (n,)).copy()      # how far the wind may shake it
        self.param = np.zeros((n, 2))                                            # along and around, for patterns
        self.group = ""

    def normal(self):
        return normals(self.pos, self.tri)


def normals(pos, tri):
    a, b, c = pos[tri[:, 0]], pos[tri[:, 1]], pos[tri[:, 2]]
    f = np.cross(b - a, c - a)
    n = np.zeros_like(pos)
    for k in range(3):
        np.add.at(n, tri[:, k], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def neighbours(n, tri):
    """For smoothing: pairs of points that share an edge, both ways."""
    e = np.vstack([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    e = np.unique(np.sort(e, 1), axis=0)
    return np.vstack([e, e[:, ::-1]])


def smooth(values, tri, times, share=0.6, hold=None):
    """Every value goes towards the mean of its neighbours."""
    v = np.asarray(values, float).copy()
    e = neighbours(len(v), tri)
    count = np.maximum(np.bincount(e[:, 0], minlength=len(v)), 1)
    k = share if hold is None else share * (1 - hold)
    if v.ndim > 1 and np.ndim(k):
        k = k[:, None]
    for _ in range(times):
        s = np.zeros_like(v)
        np.add.at(s, e[:, 0], v[e[:, 1]])
        s = s / (count[:, None] if v.ndim > 1 else count)
        v += (s - v) * k
    return v


def rim_of(tri):
    """The open edges of a piece: pairs of points, in the way of their triangle."""
    e = np.vstack([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    key = np.sort(e, 1)
    _, inv, cnt = np.unique(key, axis=0, return_inverse=True, return_counts=True)
    return e[cnt[inv.reshape(-1)] == 1]


def cut(tri, mask):
    """Triangles whose points are all in the mask, and the points they use."""
    t = tri[mask[tri].all(1)]
    ids = np.unique(t)
    new = np.full(len(mask), -1)
    new[ids] = np.arange(len(ids))
    return ids, new[t]


def clip(tri, field):
    """Cuts a net along the line where the field is 0, with clean edges. -> triangles over new points, and for each new point: two old points and the way between them."""
    keep = field > 0
    new, made, out = {}, [], []

    def old(i):
        if (i, i) not in new:
            new[(i, i)] = len(made)
            made.append((i, i, 0.0))
        return new[(i, i)]

    def between(i, j):
        k = (min(i, j), max(i, j))
        if k not in new:
            i, j = k
            new[k] = len(made)
            made.append((i, j, float(np.clip(field[i] / (field[i] - field[j]), 0.02, 0.98))))
        return new[k]
    some = keep[tri].any(1)
    for t in tri[some].tolist():
        if keep[t].all():
            out.append([old(i) for i in t])
            continue
        ring = []
        for k in range(3):
            i, j = t[k], t[(k + 1) % 3]
            if keep[i]:
                ring.append(old(i))
            if keep[i] != keep[j]:
                ring.append(between(i, j))
        out += [[ring[0], ring[k], ring[k + 1]] for k in range(1, len(ring) - 1)]
    m = np.array(made)
    return np.array(out, int).reshape(-1, 3), m[:, 0].astype(int), m[:, 1].astype(int), m[:, 2]


def shell(body, field, off, stuff, times=6, least=0.004, folds=None, thick=0.006, **more):
    """Cloth: the part of the body where the field is above 0, blown up by `off` (one number or one for each point of the body), smoothed so that muscles don't show,
    with a hem that has thickness. folds: function (place, normal, of) where of(values of the body) gives them for the points of the cloth."""
    field = np.asarray(field, float)
    if field.dtype == bool or set(np.unique(field)) <= {0.0, 1.0}:
        field = field - 0.5
    tri, i, j, t = clip(body.tri, field)
    of = lambda v: v[i] * (1 - t.reshape((-1,) + (1,) * (v.ndim - 1))) + v[j] * t.reshape((-1,) + (1,) * (v.ndim - 1))
    base, n = of(body.pos), of(body.normal())
    o = of(np.broadcast_to(np.asarray(off, float), (len(field),)))
    pos = smooth(base + n * o[:, None], tri, times)
    # its edge keeps its line
    e = rim_of(tri)
    ring = np.unique(e)
    link = np.vstack([e, e[:, ::-1]])
    cnt = np.maximum(np.bincount(link[:, 0], minlength=len(pos)), 1)[:, None]
    q = base + n * o[:, None]
    for _ in range(6):
        z = np.zeros_like(q)
        np.add.at(z, link[:, 0], q[link[:, 1]])
        q[ring] += 0.5 * (z / cnt - q)[ring]
    pos[ring] = q[ring]
    # never under the skin
    lack = least - ((pos - base) * n).sum(1)
    pos += n * np.maximum(lack, 0)[:, None]
    nn = normals(pos, tri)
    if folds is not None:
        pos = pos + nn * folds(pos, nn, of)[:, None]
    w = of(body.weight)
    pos, tri, w, extra = hem(pos, tri, w, nn, thick)
    p = Piece(stuff, pos, tri, w, **more)
    p.of = lambda v: np.concatenate([of(v), of(v)[extra]])
    return p


def hem(pos, tri, w, n, thick):
    """Turns the open edges inwards, so cloth has a thickness that catches light and line."""
    e = rim_of(tri)
    ids = np.unique(e)
    new = {i: len(pos) + k for k, i in enumerate(ids)}
    add = pos[ids] - n[ids] * thick
    t = []
    for a, b in e:
        t += [(b, a, new[a]), (b, new[a], new[b])]
    return np.vstack([pos, add]), np.vstack([tri, np.array(t, int).reshape(-1, 3)]), np.vstack([w, w[ids]]), ids


def grid(rows, cols, closed):
    """Triangles of a net of rows x cols points; closed: the last column joins the first."""
    t = []
    for r in range(rows - 1):
        for c in range(cols if closed else cols - 1):
            a, b = r * cols + c, r * cols + (c + 1) % cols
            t += [(a, b, a + cols), (b, b + cols, a + cols)]
    return np.array(t, int)


def frames(path, hint):
    """A side and a front for every place of a path, without sudden turns."""
    path = np.asarray(path, float)
    d = np.gradient(path, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-12)
    front = np.asarray(hint, float)
    fr = []
    for x in d:
        front = front - x * (front @ x)
        front = front / max(np.linalg.norm(front), 1e-9)
        fr.append(front.copy())
    fr = np.array(fr)
    return d, np.cross(d, fr), fr


def tube(path, wide, deep, around, hint, caps=True, shape=None):
    """A tube along a path. wide, deep: half its width to the side and to the front at each place. shape: a list of radii round it (1 = round)."""
    path = np.asarray(path, float)
    m = len(path)
    _, side, front = frames(path, hint)
    a = np.arange(around) / around * 2 * np.pi
    r = np.ones(around) if shape is None else np.asarray(shape, float)
    wide = np.broadcast_to(wide, (m,))
    deep = np.broadcast_to(deep, (m,))
    pos = path[:, None] + side[:, None] * (np.sin(a) * r)[None, :, None] * wide[:, None, None] + front[:, None] * (np.cos(a) * r)[None, :, None] * deep[:, None, None]
    tri = grid(m, around, True)
    pos = pos.reshape(-1, 3)
    param = np.stack(np.broadcast_arrays(np.linspace(0, 1, m)[:, None], (a / (2 * np.pi))[None]), -1).reshape(-1, 2)
    if caps:
        k = len(pos)
        pos = np.vstack([pos, path[0], path[-1]])
        param = np.vstack([param, [0, 0], [1, 0]])
        t = [(k, (c + 1) % around, c) for c in range(around)]
        z = (m - 1) * around
        t += [(k + 1, z + c, z + (c + 1) % around) for c in range(around)]
        tri = np.vstack([tri, t])
    # the net must look outwards
    n = normals(pos, tri)
    mid = np.repeat(path, around, 0)
    if ((pos[:m * around] - mid) * n[:m * around]).sum() < 0:
        tri = tri[:, ::-1]
    return pos, tri, param


def bend(points, n):
    """A soft curve through a few points, n places on it."""
    p = np.asarray(points, float)
    if len(p) < 3:
        return p[0] + (p[-1] - p[0]) * np.linspace(0, 1, n)[:, None]
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    u = np.linspace(0, len(p) - 1, n)
    i = np.minimum(u.astype(int), len(p) - 2)
    t = (u - i)[:, None]
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3)


def ball(mid, size, rows=9, cols=14):
    """An egg: size = its three half lengths."""
    a = np.linspace(0, np.pi, rows)
    path = np.stack([np.zeros(rows), np.cos(a), np.zeros(rows)], 1)
    ring = np.sin(a)
    b = np.arange(cols) / cols * 2 * np.pi
    pos = np.stack([np.outer(ring, np.sin(b)), np.repeat(path[:, 1:2], cols, 1), np.outer(ring, np.cos(b))], -1).reshape(-1, 3)
    tri = grid(rows, cols, True)
    pos, inv = np.unique(np.round(pos, 9), axis=0, return_inverse=True)
    tri = inv.reshape(-1)[tri]
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
    if (normals(pos, tri) * pos).sum() < 0:
        tri = tri[:, ::-1]
    return pos * np.asarray(size, float) + np.asarray(mid, float), tri


def near_weight(body, pos, most=6, only=None):
    """Weights for new points, from the nearest places of the body."""
    ok = np.arange(len(body.pos)) if only is None else np.flatnonzero(only)
    d, i = cKDTree(body.pos[ok]).query(pos, most)
    k = 1 / np.maximum(d, 1e-4) ** 2
    w = (body.weight[ok[i]] * k[..., None]).sum(1)
    return w / w.sum(1, keepdims=True)


def join_shade(pieces, cells=110):
    """How much sky every point sees, 0 to 1: the figure is filled into small cells, blurred, and each point looks at what is before it."""
    allp = np.vstack([p.pos for p in pieces])
    lo, hi = allp.min(0) - 0.08, allp.max(0) + 0.08
    size = (hi - lo).max() / cells
    shape = np.ceil((hi - lo) / size).astype(int) + 1
    occ = np.zeros(shape, np.float32)
    for p in pieces:
        t = p.pos[p.tri]
        for k in ((1 / 3, 1 / 3, 1 / 3), (0.6, 0.2, 0.2), (0.2, 0.6, 0.2), (0.2, 0.2, 0.6), (1, 0, 0), (0, 1, 0), (0, 0, 1)):
            q = ((t * np.array(k)[None, :, None]).sum(1) - lo) / size
            q = np.round(q).astype(int)
            occ[q[:, 0], q[:, 1], q[:, 2]] = 1
    out = []
    small, big = gaussian_filter(occ, 1.2), gaussian_filter(occ, 3.2)
    for p in pieces:
        n = p.normal()
        s = map_coordinates(small, ((p.pos + n * size * 2.2 - lo) / size).T, order=1)
        b = map_coordinates(big, ((p.pos + n * size * 5.0 - lo) / size).T, order=1)
        a = np.clip(1.12 - 1.5 * s - 2.6 * b, 0, 1)
        out.append(smooth(a, p.tri, 2))
    return out


# --- laid flat ------------------------------------------------------------------------------------------------------------------

AXES = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)


def charts(p):
    """Cuts a piece into flat islands by where it looks. -> number of the island for each triangle, and the place of each corner on it."""
    a, b, c = (p.pos[p.tri[:, k]] for k in range(3))
    n = np.cross(b - a, c - a)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    vn = p.normal()
    soft = vn[p.tri].mean(1) * 0.7 + n * 0.3
    score = soft @ AXES.T
    if getattr(p, "front", None) is not None:                 # the face stays in one island
        score[:, 4] += p.front[p.tri].mean(1)
    axis = score.argmax(1)
    e = {}
    for i, t in enumerate(p.tri.tolist()):
        for x, y in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            e.setdefault((min(x, y), max(x, y)), []).append(i)
    pairs = np.array([(q[0], q[1]) for q in e.values() if len(q) == 2], int).reshape(-1, 2)
    for _ in range(4):                                        # lonely triangles go with their neighbours
        votes = np.zeros((len(axis), 6))
        np.add.at(votes, (pairs[:, 0], axis[pairs[:, 1]]), 1)
        np.add.at(votes, (pairs[:, 1], axis[pairs[:, 0]]), 1)
        best = votes.argmax(1)
        ok = (votes.max(1) >= 2) & ((n * AXES[best]).sum(1) > 0.2)
        axis = np.where(ok, best, axis)
    root = np.arange(len(axis))

    def find(x):
        while root[x] != x:
            root[x] = root[root[x]]
            x = root[x]
        return x
    for x, y in pairs:
        if axis[x] == axis[y]:
            x, y = find(x), find(y)
            if x != y:
                root[x] = y
    isl = np.unique([find(i) for i in range(len(axis))], return_inverse=True)[1]
    corner = p.pos[p.tri]
    u = np.where((axis < 2)[:, None], corner[..., 2], corner[..., 0])
    v = np.where(((axis == 2) | (axis == 3))[:, None], corner[..., 2], -corner[..., 1])
    return isl, np.stack([u, v], -1)


def lay(pieces, side, gap=3):
    """Packs all islands of all pieces into one square picture. -> for each piece the picture place (px) of each corner."""
    items = []
    for i, p in enumerate(pieces):
        isl, uv = charts(p)
        uv = uv * p.fine
        p._uv, p._isl = uv, isl
        for k in range(isl.max() + 1):
            q = uv[isl == k].reshape(-1, 2)
            lo, hi = q.min(0), q.max(0)
            turn = hi[1] - lo[1] < hi[0] - lo[0]             # upright, so the shelves pack well
            s = hi - lo
            items.append([i, k, lo, s[::-1] if turn else s, turn])
    order = sorted(range(len(items)), key=lambda j: -items[j][3][1])

    def fits(scale):
        x = y = row = gap
        row = 0
        at = {}
        for j in order:
            w, h = np.ceil(items[j][3] * scale).astype(int) + 2 * gap
            if x + w > side:
                x, y, row = 0, y + row, 0
            if y + h > side or w > side:
                return None
            at[j] = (x + gap, y + gap)
            x += w
            row = max(row, h)
        return at
    lo, hi = 1.0, 20000.0
    for _ in range(26):
        mid = (lo * hi) ** 0.5
        if fits(mid) is None:
            hi = mid
        else:
            lo = mid
    at = fits(lo)
    out = [np.zeros_like(p._uv) for p in pieces]
    for j, (i, k, start, _, turn) in enumerate(items):
        p = pieces[i]
        m = p._isl == k
        q = (p._uv[m] - start) * lo
        out[i][m] = (q[..., ::-1] if turn else q) + np.array(at[j])
    return out, lo

# Smooth forms by formula: distances to bodies, melted into each other, and the skin of the result as a net. numpy only.
import numpy as np


def grid(low, high, step):
    axes = [np.arange(a, b + step, step) for a, b in zip(low, high)]
    return axes, np.stack(np.meshgrid(*axes, indexing="ij"), -1)


def ball(p, c, r):
    """An egg: r one number or three."""
    r = np.broadcast_to(np.asarray(r, float), 3)
    q = (p - c) / r
    k0, k1 = np.linalg.norm(q, axis=-1), np.linalg.norm(q / r, axis=-1)
    return np.where(k1 > 1e-9, k0 * (k0 - 1.0) / np.maximum(k1, 1e-9), -r.min())


def bone(p, a, b, ra, rb, flat=(1, 1, 1)):
    """A limb from a to b, ra thick at a and rb at b."""
    a, b, flat = (np.asarray(v, float) for v in (a, b, flat))
    p, a, b = p / flat, a / flat, b / flat
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return (np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)) * flat.min()


def way(p, points, radii, flat=(1, 1, 1)):
    d = None
    for a, b, ra, rb in zip(points, points[1:], radii, radii[1:]):
        e = bone(p, a, b, ra, rb, flat)
        d = e if d is None else melt(d, e, 0.012)
    return d


def box(p, c, half, r=0.0):
    q = np.abs(p - c) - (np.asarray(half, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def melt(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def carve(a, b, k=0.004):
    return -melt(-a, b, k)


def common(a, b, k=0.004):
    return -melt(-a, -b, k)


def bump(x, at, wide):
    return np.exp(-((x - at) / wide) ** 2)


def skin(d, axes):
    """The surface where d is 0, as points and faces of four corners (surface nets)."""
    inside = d < 0
    n = np.array(d.shape)
    corners = np.stack([inside[i:n[0] - 1 + i, j:n[1] - 1 + j, k:n[2] - 1 + k] for i in (0, 1) for j in (0, 1) for k in (0, 1)], -1)
    many = corners.sum(-1)
    cells = np.argwhere((many > 0) & (many < 8))
    number = np.full(n - 1, -1)
    number[tuple(cells.T)] = np.arange(len(cells))
    total, count = np.zeros((len(cells), 3)), np.zeros(len(cells))
    offsets = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    for a in offsets:
        for axis in range(3):
            if a[axis]:
                continue
            b = tuple(v + (i == axis) for i, v in enumerate(a))
            da, db = d[tuple((cells + a).T)], d[tuple((cells + b).T)]
            cross = (da < 0) != (db < 0)
            t = np.where(cross, da / np.where(cross, da - db, 1), 0)
            spot = np.asarray(a, float) + t[:, None] * (np.asarray(b) - a)
            total += np.where(cross[:, None], spot, 0)
            count += cross
    spots = cells + total / count[:, None]
    step = np.array([ax[1] - ax[0] for ax in axes])
    spots = spots * step + np.array([ax[0] for ax in axes])
    faces = []
    for axis in range(3):
        u, v = [i for i in range(3) if i != axis]
        cut = [slice(1, n[i] - 1) if i != axis else slice(0, n[i] - 1) for i in range(3)]
        next_ = [slice(1, n[i] - 1) if i != axis else slice(1, n[i]) for i in range(3)]
        a, b = inside[tuple(cut)], inside[tuple(next_)]
        at = np.argwhere(a != b) + np.array([1 if i != axis else 0 for i in range(3)])
        out = inside[tuple(at.T)]
        du, dv = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[v]
        quad = np.stack([number[tuple((at - s).T)] for s in (du + dv, dv, 0 * du, du)], -1)
        flip = out ^ (axis == 1)
        quad[~flip] = quad[~flip][:, ::-1]
        faces.append(quad)
    faces = np.concatenate(faces)
    return spots, faces[(faces >= 0).all(1)]


def lock(path, wide, deep, out, turns=22, lean=0.0):
    """A lock of hair along a way: broad and thick as told at some places of it, a ridge in its middle, its flat side to `out` (a middle to look away from). Points and faces."""
    path = np.asarray(path, float)
    t = np.linspace(0, 1, turns)
    n = len(path) - 1                                            # a soft line through all points (Catmull-Rom)
    ext = np.concatenate([[2 * path[0] - path[1]], path, [2 * path[-1] - path[-2]]])
    line = []
    for s in t * n:
        i = min(int(s), n - 1)
        f = s - i
        a, b, c, d = ext[i:i + 4]
        line.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    line = np.array(line)
    ahead = np.gradient(line, axis=0)
    ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
    up = line - np.asarray(out, float)
    up -= (up * ahead).sum(1, keepdims=True) * ahead
    up /= np.maximum(np.linalg.norm(up, axis=1, keepdims=True), 1e-6)
    side = np.cross(ahead, up)
    w, h = np.interp(t, np.linspace(0, 1, len(wide)), wide) / 2, np.interp(t, np.linspace(0, 1, len(deep)), deep) / 2
    shape = [(-1, 0), (-0.62, 0.62), (-0.12 + lean, 1.0), (0.12 + lean, 1.0), (0.62, 0.62), (1, 0), (0.5, -0.6), (-0.5, -0.6)]
    rings = np.stack([line + side * (x * w)[:, None] + up * (y * h)[:, None] for x, y in shape], 1)
    m, spots, faces = len(shape), rings.reshape(-1, 3), []
    for i in range(turns - 1):
        for j in range(m):
            k = (j + 1) % m
            faces.append((i * m + j, i * m + k, (i + 1) * m + k, (i + 1) * m + j))
    faces.append(tuple(range(m))[::-1])
    faces.append(tuple((turns - 1) * m + j for j in range(m)))
    return spots, faces

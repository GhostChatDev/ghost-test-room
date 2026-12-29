#!/usr/bin/env python3
"""Makes pnt_base.npz, the plain human body from which pnt_make.py builds painted figures. Needed only once; the finished file lies beside this one.

    python3 tools/pictures/pnt_base.py --makehuman DIR --mpfb DIR --pack DIR

Only open data files are read (all CC0 1.0): the base body, shape targets and bones of the MakeHuman team, the face units of Mika Suominen
(pack faceunits01). None of their programs is used. The body is thinned out here: a point that goes is laid on a neighbour that stays,
so every shape target and every bone weight still fits the points that are left.
"""
import argparse
import heapq
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SKIN_END = 13380
LEFT = 4600                                 # points that stay
# bones of the figure -> bones of the source whose weights they take
BONES = {
    "hips": ["pelvis", "Root"], "spine": ["spine_01"], "belly": ["spine_02"], "chest": ["spine_03"], "neck": ["neck_01"], "head": ["head"],
    "clav_l": ["clavicle_l"], "upper_l": ["upperarm_l"], "lower_l": ["lowerarm_l"], "hand_l": ["hand_l"],
    "fingers_l": ["index_01_l", "middle_01_l", "ring_01_l", "pinky_01_l"],
    "tips_l": ["index_02_l", "middle_02_l", "ring_02_l", "pinky_02_l", "index_03_l", "middle_03_l", "ring_03_l", "pinky_03_l"],
    "thumb_l": ["thumb_01_l", "thumb_02_l", "thumb_03_l"],
    "clav_r": ["clavicle_r"], "upper_r": ["upperarm_r"], "lower_r": ["lowerarm_r"], "hand_r": ["hand_r"],
    "fingers_r": ["index_01_r", "middle_01_r", "ring_01_r", "pinky_01_r"],
    "tips_r": ["index_02_r", "middle_02_r", "ring_02_r", "pinky_02_r", "index_03_r", "middle_03_r", "ring_03_r", "pinky_03_r"],
    "thumb_r": ["thumb_01_r", "thumb_02_r", "thumb_03_r"],
    "thigh_l": ["thigh_l"], "shin_l": ["calf_l"], "foot_l": ["foot_l"], "toes_l": ["ball_l"],
    "thigh_r": ["thigh_r"], "shin_r": ["calf_r"], "foot_r": ["foot_r"], "toes_r": ["ball_r"],
}
PLACE = {"fingers": "middle_01", "tips": "middle_02", "thumb": "thumb_01"}      # where a joined bone stands
FACE = {                                    # face shapes of a figure, made of face units
    "blink": {"eyeBlinkLeft": 1.0, "eyeBlinkRight": 1.0},
    "talk": {"jawOpen": 0.36, "mouthLowerDownLeft": 0.2, "mouthLowerDownRight": 0.2, "mouthUpperUpLeft": 0.42, "mouthUpperUpRight": 0.42},
    "smile": {"mouthSmileLeft": 0.95, "mouthSmileRight": 0.88, "cheekSquintLeft": 0.6, "cheekSquintRight": 0.6, "eyeSquintLeft": 0.35, "eyeSquintRight": 0.35, "mouthDimpleLeft": 0.3, "mouthDimpleRight": 0.3},
    "effort": {"browDownLeft": 1.0, "browDownRight": 1.0, "noseSneerLeft": 0.8, "noseSneerRight": 0.8, "mouthPressLeft": 0.3, "mouthPressRight": 0.3, "eyeSquintLeft": 0.5, "eyeSquintRight": 0.5,
               "mouthStretchLeft": 0.6, "mouthStretchRight": 0.6, "mouthUpperUpLeft": 0.5, "mouthUpperUpRight": 0.5, "mouthLowerDownLeft": 0.6, "mouthLowerDownRight": 0.6},
    "worry": {"browInnerUp": 1.0, "mouthFrownLeft": 0.8, "mouthFrownRight": 0.8, "mouthShrugLower": 0.3},
    "wide": {"eyeWideLeft": 1.0, "eyeWideRight": 1.0, "browOuterUpLeft": 0.7, "browOuterUpRight": 0.7, "browInnerUp": 0.6},
}
# what a line "face:" of a figure may name -> targets of the source
TRAITS = {
    "round head": "head/head-round", "oval head": "head/head-oval", "square head": "head/head-square", "long head": "head/head-rectangular",
    "wide jaw": "chin/chin-width-incr", "narrow jaw": "chin/chin-width-decr", "strong chin": "chin/chin-prominent-incr", "small chin": "chin/chin-prominent-decr",
    "jaw bones": "chin/chin-bones-incr", "high cheeks": "cheek/lr-cheek-bones-incr", "full cheeks": "cheek/lr-cheek-volume-incr", "hollow cheeks": "cheek/lr-cheek-volume-decr",
    "large nose": "nose/nose-scale-vert-incr", "small nose": "nose/nose-scale-vert-decr", "bent nose": "nose/nose-hump-incr", "short nose": "nose/nose-hump-decr", "wide nose": "nose/nose-width2-incr", "narrow nose": "nose/nose-width2-decr",
    "large eyes": "eyes/lr-eye-scale-incr", "small eyes": "eyes/lr-eye-scale-decr", "slanted eyes": "eyes/lr-eye-corner2-up", "tired eyes": "eyes/lr-eye-corner2-down", "eye bags": "eyes/lr-eye-bag-incr",
    "wide mouth": "mouth/mouth-scale-horiz-incr", "small mouth": "mouth/mouth-scale-horiz-decr", "full lips": "mouth/mouth-lowerlip-volume-incr", "full upper lip": "mouth/mouth-upperlip-volume-incr",
    "low brows": "eyebrows/eyebrows-trans-down", "high brows": "eyebrows/eyebrows-trans-up", "laugh lines": "mouth/mouth-laugh-lines-in",
    "long neck": "neck/neck-scale-vert-incr", "short neck": "neck/neck-scale-vert-decr", "thick neck": "neck/neck-scale-horiz-incr",
}


def thin(v, f, keep, worth):
    """Edges fall together, the least important first, until `keep` points are left; every point that stays is one of the old ones."""
    n = len(v)
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    nn = np.cross(b - a, c - a)
    area = np.linalg.norm(nn, axis=1)
    nn /= np.maximum(area, 1e-12)[:, None]
    p = np.column_stack([nn, -(nn * a).sum(1)])
    q = np.einsum("i,ij,ik->ijk", area, p, p)
    Q = np.zeros((n, 4, 4))
    for k in range(3):
        np.add.at(Q, f[:, k], q)
    faces = [set() for _ in range(n)]
    tri = [list(t) for t in f.tolist()]
    for i, t in enumerate(tri):
        for x in t:
            faces[x].add(i)
    edge = {}
    for t in tri:
        for x, y in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            edge[(min(x, y), max(x, y))] = edge.get((min(x, y), max(x, y)), 0) + 1
    rim = np.zeros(n, bool)
    for (x, y), k in edge.items():
        if k == 1:
            rim[[x, y]] = True
    h = np.column_stack([v, np.ones(n)])
    alive, stamp = np.ones(n, bool), np.zeros(n, int)

    def cost(x, y):                          # x falls onto y
        e = h[y] @ (Q[x] + Q[y]) @ h[y]
        d = v[x] - v[y]
        return (e + 1e-5 * (d @ d) ** 1.5) * worth[x]

    heap = []

    def push(x, y):
        if not rim[x]:
            heapq.heappush(heap, (cost(x, y), x, y, stamp[x], stamp[y]))
    for x, y in edge:
        push(x, y)
        push(y, x)
    left = n
    while left > keep and heap:
        _, x, y, sx, sy = heapq.heappop(heap)
        if not (alive[x] and alive[y]) or sx != stamp[x] or sy != stamp[y]:
            continue
        nx = {z for i in faces[x] for z in tri[i]} - {x}
        ny = {z for i in faces[y] for z in tri[i]} - {y}
        if len(nx & ny) != 2:
            continue
        bad = False
        for i in faces[x]:
            t = tri[i]
            if y in t:
                continue
            o = [v[z] for z in t]
            m = [v[y] if z == x else v[z] for z in t]
            n0, n1 = np.cross(o[1] - o[0], o[2] - o[0]), np.cross(m[1] - m[0], m[2] - m[0])
            if n0 @ n1 < 0.3 * np.linalg.norm(n0) * np.linalg.norm(n1):
                bad = True
                break
        if bad:
            continue
        for i in list(faces[x]):
            if y in tri[i]:
                for z in tri[i]:
                    faces[z].discard(i)
                tri[i] = None
            else:
                tri[i][tri[i].index(x)] = y
                faces[y].add(i)
        Q[y] += Q[x]
        alive[x] = False
        left -= 1
        stamp[y] += 1
        for z in {z for i in faces[y] for z in tri[i]} - {y}:
            push(y, z)
            push(z, y)
    ids = np.flatnonzero(alive)
    new = np.full(n, -1)
    new[ids] = np.arange(len(ids))
    return ids, new[np.array([t for t in tri if t is not None])]


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    for w in ("makehuman", "mpfb", "pack"):
        ap.add_argument("--" + w, required=True)
    ap.add_argument("--out", default=os.path.join(HERE, "pnt_base.npz"))
    a = ap.parse_args()
    sys.path.insert(0, os.path.join(HERE, "..", "..", "web", "world", "people"))
    import body as B
    src = B.Source(a.makehuman, a.mpfb, a.pack)
    ob = src.base
    ok = (ob.f < SKIN_END).all(1)
    f = ob.f[ok]
    base = B.shape(src, {"male": 0.5, "age": 25, "race": {"caucasian": 1.0}})
    # joined bones and their weights
    w = np.zeros((B.SPOTS, len(BONES)))
    names = list(BONES)
    for i, n in enumerate(names):
        for s in BONES[n]:
            r = src.weights.get(s)
            if r:
                r = np.array(r)
                w[r[:, 0].astype(int), i] += r[:, 1]
    w = w[:SKIN_END]
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    # what must stay fine: the face, then the hands
    v = base[:SKIN_END]
    worth = np.ones(SKIN_END)
    hd = w[:, names.index("head")] > 0.5
    z = v[:, 2]
    worth[hd] = np.where(z[hd] > np.percentile(z[hd], 45), 14.0, 1.5)
    for s in "lr":
        for part in ("hand_", "fingers_", "tips_", "thumb_"):
            worth[w[:, names.index(part + s)] > 0.5] = 5.0
        for part in ("foot_", "toes_"):
            worth[w[:, names.index(part + s)] > 0.5] = 0.5
    used = np.unique(f)
    new = np.full(SKIN_END, -1)
    new[used] = np.arange(len(used))
    ids, tri = thin(v[used], new[f], LEFT, worth[used])
    ids = used[ids]
    print("points %d, triangles %d" % (len(ids), len(tri)))
    out = {"tri": tri.astype(np.uint16), "names": np.array(names)}
    ww = w[ids]
    top = np.argsort(-ww, 1)[:, :4]
    tw = np.take_along_axis(ww, top, 1)
    out["bone"] = top.astype(np.uint8)
    out["weight"] = np.round(tw / tw.sum(1, keepdims=True) * 255).astype(np.uint8)
    # places of bones and eyes are the middle of small groups of points; those groups are carried along as extra points
    marks, where = [], []
    for n in names:
        s = BONES[n][0]
        for k, p in PLACE.items():
            if n.startswith(k):
                s = p + n[-2:]
        for end in ("head", "tail"):
            d = src.bones[s][end]
            marks.append(src.spots(d["cube_name"]))
            where.append("%s.%s" % (n, end))
    for s in "lr":
        marks.append(src.spots("helper-%s-eye" % s))
        where.append("eye_%s.mid" % s)
        for n in ("index", "pinky"):
            marks.append(src.spots(src.bones["%s_01_%s" % (n, s)]["head"]["cube_name"]))
            where.append("fingers_%s.%s" % (s, n))
    out["marks"] = np.array(where)

    def small(d):
        """The moves of the points that stay, then of the marks. Tenths of a millimetre."""
        e = np.vstack([d[ids]] + [d[m].mean(0)[None] for m in marks])
        return np.round(e * 1000).astype(np.int16)
    out["base"] = small(src.base.v)
    eye = src.base.v[src.spots("helper-l-eye")]
    out["eye_size"] = np.array([(eye.max(0) - eye.min(0)).max() / 2 * 0.1])
    keep = {}
    for s in ("male", "female"):
        for g in ("child", "young", "old"):
            for m, wt in (("average", "average"), ("max", "average"), ("min", "average"), ("average", "max"), ("average", "min")):
                keep["build/%s-%s-%s-%s" % (s, g, m, wt)] = src.target("macrodetails/universal-%s-%s-%smuscle-%sweight" % (s, g, m, wt))
            keep["ideal/%s-%s" % (s, g)] = src.target("macrodetails/proportions/%s-%s-averagemuscle-averageweight-idealproportions" % (s, g))
            for r in ("caucasian", "african", "asian"):
                keep["folk/%s-%s-%s" % (r, s, g)] = src.target("macrodetails/%s-%s-%s" % (r, s, g))
    for n, parts in FACE.items():
        keep["face/" + n] = sum(src.target("faceunits/" + p) * k for p, k in parts.items())
    keep["face/close"] = src.target("faceunits/mouthClose")
    for n, t in TRAITS.items():
        d, k = t.split("/")
        keep["trait/" + n] = sum(src.target(d + "/" + o) for o in ([k] if not k.startswith("lr-") else ["l-" + k[3:], "r-" + k[3:]]))
    for n, d in keep.items():
        out[n] = small(d)
    np.savez_compressed(a.out, **out)
    print("%s: %d shapes, %d KB" % (a.out, len(keep), os.path.getsize(a.out) // 1024))


if __name__ == "__main__":
    main()

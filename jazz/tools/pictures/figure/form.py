# A person in clay: every form by formula, sized in metres, standing with arms a little out. x ahead, y to the side (-y: his right hand), z up.
import math

import numpy as np

from clay import ball, bone, box, bump, carve, common, grid, lock, melt, skin, way

A = math.radians(30)


def frame(p):
    """Where the joints are."""
    b, tall = p.get("broad", 1.0), p.get("tall", 1.0)
    j = {"pelvis": [0, 0, 0.93], "waist": [0, 0, 1.05], "neck": [-0.014, 0, 1.335], "head": [-0.008, 0, 1.43], "crown": [-0.01, 0, 1.64]}
    for s, y in (("n", -1), ("f", 1)):
        sh = np.array([-0.008, y * 0.138 * b, 1.292])
        d = np.array([0.0, y * math.sin(A), -math.cos(A)])
        j |= {"shoulder_" + s: sh, "elbow_" + s: sh + d * 0.232, "wrist_" + s: sh + d * 0.445, "fist_" + s: sh + d * 0.515,
              "hip_" + s: [0.0, y * 0.068 * b, 0.90], "knee_" + s: [0.008, y * 0.076 * b, 0.495], "ankle_" + s: [-0.012, y * 0.082 * b, 0.085], "toe_" + s: [0.10, y * 0.09 * b, 0.03]}
    return {k: np.asarray(v, float) for k, v in j.items()}


def head(q):
    d = ball(q, [-0.014, 0, 1.532], [0.100, 0.086, 0.100])
    d = melt(d, ball(q, [0.012, 0, 1.468], [0.082, 0.072, 0.076]), 0.03)
    for y in (-1, 1):
        d = melt(d, bone(q, [-0.02, y * 0.048, 1.462], [0.050, y * 0.007, 1.400], 0.027, 0.0185), 0.028)
        d = melt(d, ball(q, [0.050, y * 0.033, 1.444], [0.034, 0.027, 0.025]), 0.022)      # the cheek
    d = melt(d, ball(q, [0.056, 0, 1.400], [0.022, 0.017, 0.015]), 0.020)
    d = melt(d, bone(q, [0.086, 0, 1.462], [0.0985, 0, 1.4405], 0.002, 0.0045), 0.012)       # a small nose
    d = melt(d, ball(q, [0.083, 0, 1.4215], [0.008, 0.013, 0.0035]), 0.008)
    return d


def torso(q, p):
    b, soft = p.get("broad", 1.0), p.get("soft", False)
    d = ball(q, [-0.008, 0, 1.215], [0.084, 0.116 * b, 0.115])
    d = melt(d, ball(q, [0.0, 0, 1.075], [0.066, (0.080 if soft else 0.092) * b, 0.13]), 0.05)
    d = melt(d, ball(q, [-0.006, 0, 0.935], [0.086, (0.124 if soft else 0.112) * b, 0.095]), 0.05)
    for y in (-1, 1):
        d = melt(d, bone(q, [-0.012, y * 0.02, 1.318], [-0.008, y * 0.138 * b, 1.292], 0.040, 0.043), 0.045)
        if soft:
            d = melt(d, ball(q, [0.052, y * 0.046, 1.195], [0.040, 0.044, 0.042]), 0.028)
        else:
            d = melt(d, ball(q, [0.045, y * 0.05 * b, 1.225], [0.040, 0.055 * b, 0.045]), 0.03)
    return d


def neck(q):
    return bone(q, [-0.022, 0, 1.30], [-0.016, 0, 1.45], 0.040, 0.036)


def arm(q, j, s, r=(0.040, 0.034, 0.026), more=0.0):
    return way(q, [j["shoulder_" + s], j["elbow_" + s], j["wrist_" + s]], [x + more for x in r])


def leg(q, j, s, more=0.0, soft=False):
    y = j["hip_" + s][1]
    d = way(q, [j["hip_" + s], j["knee_" + s], j["ankle_" + s]], [0.072 + more, 0.047 + more, 0.033 + more])
    return melt(d, bone(q, [-0.018, y * 1.08, 0.40], [-0.022, y * 1.12, 0.28], 0.044 + more, 0.036 + more), 0.03)      # the calf


def hand(q, j, s):
    """A fist that can hold a grip along x."""
    c, w = j["fist_" + s], j["wrist_" + s]
    d = (c - w) / np.linalg.norm(c - w)
    side = np.array([0.0, math.copysign(1, c[1]) * d[2] * -1, abs(d[1])])
    side /= np.linalg.norm(side)
    ahead = np.array([1.0, 0, 0])
    e = melt(bone(q, w - d * 0.01, w + d * 0.025, 0.023, 0.027), ball(q, c - d * 0.018, [0.033, 0.028, 0.036]), 0.02)
    for i in range(4):
        k = c + ahead * (0.026 - i * 0.0178)
        r = 0.0112 - 0.0009 * abs(i - 1)
        f = way(q, [k + side * 0.018 - d * 0.008, k + side * 0.023 + d * 0.020, k + side * 0.002 + d * 0.033, k - side * 0.018 + d * 0.020, k - side * 0.015 + d * 0.004], [r, r, r, r * 0.95, r * 0.85])
        e = melt(e, f, 0.005)
    t = way(q, [c + ahead * 0.022 - side * 0.012 - d * 0.03, c + ahead * 0.040 - side * 0.018 - d * 0.004, c + ahead * 0.030 - side * 0.030 + d * 0.014], [0.0125, 0.0115, 0.0095])
    return melt(e, t, 0.006)


def folds(q, at, wide, deep, many, tilt=0.0, turn=0.0):
    """Cloth that gathers: ridges round a place, stronger where it bends."""
    z = (q[..., 2] - at[2]) / wide
    a = np.arctan2(q[..., 1] - at[1], q[..., 0] - at[0])
    r = np.sin(z * many + tilt * np.sin(a + turn) * 2.2 + 0.9 * np.sin(2 * a + turn))
    return deep * np.exp(-z * z) * (np.maximum(r, -0.3) * (0.55 + 0.45 * np.cos(a - turn)))


def body(p, step=0.0048):
    """name -> (points, faces, material, bones that may move it)"""
    j, out, soft, b = frame(p), {}, p.get("soft", False), p.get("broad", 1.0)

    def make(name, low, high, f, colour, bones, fine=step):
        axes, q = grid(low, high, fine)
        spots, faces = skin(f(q), axes)
        out[name] = (spots, faces, colour, bones)
    make("face", [-0.13, -0.11, 1.36], [0.115, 0.11, 1.65], head, "skin", ["head"], 0.0030)
    make("ears", [-0.05, -0.105, 1.42], [0.03, 0.105, 1.52], lambda q: np.minimum(*(carve(ball(q, [-0.014, y * 0.082, 1.470], [0.019, 0.010, 0.030]), ball(q, [-0.006, y * 0.094, 1.472], [0.011, 0.008, 0.020]), 0.004) for y in (-1, 1))), "skin", ["head"], 0.0026)
    make("neck", [-0.08, -0.07, 1.27], [0.05, 0.07, 1.46], neck, "skin", ["trunk", "head"], 0.0045)
    make("shirt", [-0.12, -0.16, 0.93], [0.12, 0.16, 1.37], lambda q: common(torso(q, p) - 0.004 - folds(q, [0, 0, 1.06], 0.07, 0.004, 5.0, 0.6), q[..., 2] - 1.338 + 0.30 * np.maximum(q[..., 0], 0), 0.006), "shirt", ["trunk"])

    def trousers(q):
        d = torso(q, p) - 0.008
        d = np.maximum(d, q[..., 2] - 0.99)
        for s in "nf":
            e = leg(q, j, s, 0.014, soft) - folds(q, j["knee_" + s] + [0, 0, 0.03], 0.085, 0.0065, 5.2, 0.8, 0.4) - folds(q, j["knee_" + s] + [0, 0, -0.10], 0.07, 0.010, 5.5, 0.9, 2.0) - folds(q, j["hip_" + s] + [0, 0, -0.06], 0.09, 0.005, 4.0, 1.2, 0.0)
            d = melt(d, e, 0.022)
        return np.maximum(d, 0.33 - q[..., 2])
    make("trousers", [-0.15, -0.20, 0.32], [0.15, 0.20, 1.0], trousers, "legs", ["trunk", "thigh_n", "thigh_f", "shin_n", "shin_f"])
    for s, y in (("n", -1), ("f", 1)):
        k, a = j["knee_" + s], j["ankle_" + s]
        top = 0.375

        def boot(q):
            shaft = leg(q, j, s, 0.017) - folds(q, a + [0, 0, 0.055], 0.05, 0.006, 5.0, 0.7, 0.2)
            shaft = np.maximum(shaft, q[..., 2] - top + 0.10 * q[..., 0])
            return np.maximum(melt(shaft, foot(q, a, y), 0.035), 0.012 - q[..., 2])
        low, high = [-0.12, a[1] - 0.085, 0.0], [0.17, a[1] + 0.085, 0.42]
        make("boot_" + s, low, high, boot, "boots", ["shin_" + s, "foot_" + s], 0.0044)
        make("sole_" + s, [-0.12, a[1] - 0.085, -0.01], [0.17, a[1] + 0.085, 0.06], lambda q: np.maximum(np.maximum(foot(q, a, y) - 0.0045, q[..., 2] - np.where(q[..., 0] < 0.035, 0.030, 0.022)), 0.001 - q[..., 2]), "sole", ["foot_" + s], 0.004)
        make("cuff_" + s, [-0.12, k[1] - 0.10, 0.30], [0.12, k[1] + 0.10, 0.44], lambda q: common(carve(leg(q, j, s, 0.030), leg(q, j, s, 0.012), 0.004), np.abs(q[..., 2] - top + 0.10 * q[..., 0] + 0.012) - 0.026, 0.008), "trim", ["shin_" + s], 0.0040)
        make("hand_" + s, j["fist_" + s] - 0.085, j["fist_" + s] + 0.085, lambda q: hand(q, j, s), "skin", ["hand_" + s], 0.0032)

    def jacket(q, more):
        d = torso(q, p) - 0.016 - more - (folds(q, [0, 0, 1.07], 0.06, 0.007, 4.6, 0.8, 1.0) if more else 0)
        for s in "nf":
            e = arm(q, j, s, (0.046, 0.040, 0.041), 0.004 + more)
            if more:
                e = e - along(q, j, s, 0.0075)
            d = melt(d, e, 0.026)
        return d

    def coat(q):
        d = carve(jacket(q, 0.008), jacket(q, 0.0) + 0.006, 0.002)
        open_ = 0.010 + np.clip(q[..., 2] - 1.10, 0, 1) * 0.30                 # it stands open in a V
        d = np.where(q[..., 0] > -0.015, np.maximum(d, open_ - np.abs(q[..., 1])), d)
        d = np.maximum(d, 0.965 - q[..., 2])
        d = np.maximum(d, neck(q) * -1 + 0.012)
        for s in "nf":
            w, e = j["wrist_" + s], j["elbow_" + s]
            n = (w - e) / np.linalg.norm(w - e)
            d = np.where((q - w) @ n > -0.03, np.maximum(d, (q - w) @ n + 0.004), d)
        return d
    reach = abs(j["fist_n"][1]) + 0.04
    make("coat", [-0.16, -reach, 0.84], [0.16, reach, 1.40], coat, "coat", ["trunk", "upper_n", "lower_n", "upper_f", "lower_f"], 0.0050)
    for s in "nf":
        w, e = j["wrist_" + s], j["elbow_" + s]
        n = (w - e) / np.linalg.norm(w - e)
        make("sleeve_" + s, w - 0.09, w + 0.09, lambda q: common(carve(bone(q, w - n * 0.075, w + n * 0.03, 0.050, 0.054), bone(q, w - n * 0.09, w + n * 0.05, 0.040, 0.044), 0.004), np.abs((q - w) @ n + 0.022) - 0.028, 0.008), "trim", ["lower_" + s], 0.0040)

    def tail(q):
        z = q[..., 2]
        t = np.clip((1.0 - z) / 0.50, 0, 1)
        x, y = q[..., 0] + 0.006, q[..., 1] / (1.30 * b - 0.18 * t)
        a, r = np.arctan2(y, x), np.hypot(x, y)
        want = 0.106 + 0.010 * np.minimum(t * 6, 1) + 0.075 * t ** 1.2 + (0.002 + 0.019 * t) * np.sin(a * 6 + 0.9 + t * 0.9) * np.where(np.abs(a) > 0.6, 1, 0.5)
        d = np.maximum((np.abs(r - want) - 0.0068) * 0.85, z - 0.966)
        d = np.maximum(d, (0.20 + 0.62 * t ** 0.8 - np.abs(a)) * r)                                   # open ahead, wider and wider
        d = np.where(t > 0.34, np.maximum(d, (0.05 * (t - 0.34) * 3 + 0.02 - np.abs(np.abs(a) - np.pi)) * r), d)      # a slit behind
        return np.maximum(d, 0.50 + 0.06 * np.cos(a) - z)
    if p.get("cape"):
        def cape(q):
            z = q[..., 2]
            t = np.clip((1.30 - z) / 0.78, 0, 1)
            a, r = np.arctan2(q[..., 1] / (1.35 * b - 0.25 * t), -q[..., 0] - 0.0), np.hypot(q[..., 1] / (1.35 * b - 0.25 * t), q[..., 0])
            want = 0.118 + 0.018 * np.minimum(t * 5, 1) + 0.105 * t ** 1.3 + 0.026 * t * np.sin(a * 7 + 0.5 + t)
            d = np.maximum((np.abs(r - want) - 0.0064) * 0.85, z - 1.325)
            return np.maximum(np.maximum(d, (np.abs(a) - 1.15 + 0.25 * t) * r), 0.50 + 0.03 * np.sin(a * 5) - z)
        make("cape", [-0.33, -0.36, 0.44], [0.12, 0.36, 1.34], cape, "lining", ["trunk", "tails_0", "tails_1"], 0.0050)
    if p.get("cape"):
        pass
    elif not p.get("skirt"):
        make("tails", [-0.27, -0.29, 0.44], [0.27, 0.29, 1.0], tail, "coat", ["trunk", "tails_0", "tails_1", "thigh_n", "thigh_f"], 0.0050)
    else:
        def skirt(q):
            z = q[..., 2]
            t = np.clip((1.0 - z) / 0.28, 0, 1)
            a, r = np.arctan2(q[..., 1] / (1.1 * b), q[..., 0]), np.hypot(q[..., 1] / (1.1 * b), q[..., 0])
            d = np.abs(r - 0.104 - 0.10 * t - 0.016 * t * np.sin(a * 11)) - 0.0042
            return np.maximum(np.maximum(d * 0.8, z - 0.985), 0.72 - z)
        make("skirt", [-0.27, -0.28, 0.70], [0.27, 0.28, 1.0], skirt, "coat", ["trunk", "thigh_n", "thigh_f"], 0.0048)
    make("belt", [-0.16, -0.19, 0.93], [0.16, 0.19, 1.03], lambda q: common(carve(torso(q, p) - 0.040, torso(q, p) - 0.018, 0.002), np.abs(q[..., 2] - 0.982) - 0.021, 0.006), "belt", ["trunk"], 0.0042)
    make("buckle", [0.06, -0.05, 0.94], [0.17, 0.05, 1.03], lambda q: carve(box(q, [0.116, 0, 0.982], [0.010, 0.028, 0.026], 0.006), box(q, [0.122, 0, 0.982], [0.012, 0.017, 0.015], 0.003), 0.002), "gold", ["trunk"], 0.0026)
    if p.get("scarf") is not None:
        def scarf(q):
            c = q - np.array([-0.012, 0, 1.352])
            a = np.arctan2(c[..., 1], c[..., 0])
            r, z = np.hypot(c[..., 0], c[..., 1] * 0.93), c[..., 2] + 0.022 * np.cos(a)
            tube = np.hypot((r - 0.070 - 0.006 * np.cos(a)) / 1.0, z / 1.25)
            swirl = np.arctan2(z, r - 0.070)
            return tube - 0.034 - 0.0045 * np.sin(4 * swirl + 2.0 * a + 0.8) - 0.0025 * np.sin(9 * a + 2 * swirl)
        make("scarf", [-0.15, -0.14, 1.27], [0.13, 0.14, 1.43], scarf, "scarf", ["trunk"], 0.0036)
    if p["hair"] == "hat":
        def hat(q):
            c = (q - np.array([-0.022, 0, 1.585])) @ np.array([[math.cos(0.14), 0, math.sin(0.14)], [0, 1, 0], [-math.sin(0.14), 0, math.cos(0.14)]])
            r, z = np.hypot(c[..., 0], c[..., 1]), c[..., 2]
            brim = (np.abs(z + 0.10 * r - 0.004 - 0.30 * np.maximum(r - 0.15, 0) ** 1.5 * np.cos(2 * np.arctan2(c[..., 1], c[..., 0]))) - 0.0062) * 0.9
            brim = np.maximum(brim, r - 0.225)
            tip = np.stack([c[..., 0] + 0.9 * np.maximum(z - 0.08, 0) ** 1.5, c[..., 1], z], -1)
            cone = bone(tip, [0, 0, -0.02], [0, 0, 0.215], 0.130, 0.010) - folds(tip, [0, 0, 0.10], 0.07, 0.007, 4.0, 1.0, 1.2)
            return melt(brim, np.maximum(cone, -0.012 - z), 0.018)
        make("hat", [-0.33, -0.26, 1.50], [0.24, 0.26, 1.90], hat, "straw", ["head"], 0.0046)
        make("band", [-0.17, -0.14, 1.55], [0.13, 0.14, 1.68], lambda q: np.maximum(np.abs(np.hypot(q[..., 0] + 0.028, q[..., 1]) - 0.130 + 0.45 * (q[..., 2] - 1.605)) - 0.008, np.abs(q[..., 2] - 1.612 - 0.14 * (q[..., 0] + 0.022)) - 0.013), "trim", ["head"], 0.0040)
    if p.get("plates"):
        for s, y in (("n", -1), ("f", 1)):
            c = j["shoulder_" + s] + [0, y * 0.012, 0.012]
            make("plate_" + s, c - 0.12, c + 0.12, lambda q: np.minimum(*(np.maximum(carve(ball(q, c + [0, y * i * 0.022, -i * 0.040], [0.080, 0.074, 0.072]), ball(q, c + [0, y * i * 0.022, -i * 0.040], [0.072, 0.066, 0.064]), 0.002), c[2] - 0.012 - i * 0.040 - q[..., 2]) for i in (0, 1))), "plate", ["upper_" + s], 0.0040)
    return j, out


def foot(q, a, y):
    heel, ball_, toe = a + [-0.024, 0, -0.040], a + [0.048, y * 0.005, -0.050], a + [0.122, y * 0.010, -0.060]
    return melt(bone(q, heel, ball_, 0.041, 0.040), bone(q, ball_, toe, 0.040, 0.031, [1, 1.10, 1]), 0.02)


def along(q, j, s, deep):
    """Folds of a sleeve: round the elbow, and pushed together above the cuff."""
    a, e, w = j["shoulder_" + s], j["elbow_" + s], j["wrist_" + s]
    n = (w - a) / np.linalg.norm(w - a)
    z = (q - e) @ n
    ang = np.arctan2(q[..., 0] - e[0], (q - e) @ np.cross(n, [1.0, 0, 0]))
    r = np.sin(z * 95 + 1.3 * np.sin(ang + 0.6)) * np.exp(-(z / 0.055) ** 2) + 0.8 * np.sin(z * 110 + 1.5 * np.sin(ang - 1.0)) * np.exp(-((z - 0.15) / 0.05) ** 2)
    return deep * np.maximum(r, -0.35)


# --- hair -------------------------------------------------------------------------------------------------------------------------------

MIDDLE = np.array([-0.014, 0, 1.525])


def on_head(turn, up, off=0.0):
    """A place on the head: turn 0 ahead, 180 behind (degrees), up 90 at the crown."""
    a, u = math.radians(turn), math.radians(up)
    r = np.array([0.108, 0.095, 0.118]) + off
    return MIDDLE + r * np.array([math.cos(a) * math.cos(u), math.sin(a) * math.cos(u), math.sin(u)])


def hair(p):
    kind, rnd, out = p["hair"], np.random.default_rng(p.get("seed", 5)), []

    def cap(q):
        d = ball(q, MIDDLE, [0.106, 0.093, 0.115])
        d = np.maximum(d, -(ball(q, MIDDLE, [0.094, 0.082, 0.103])))
        front = q[..., 2] - 1.545 - 0.9 * np.maximum(0, -(q[..., 0] - 0.035)) * -1
        face = np.maximum(q[..., 0] - -0.004, 0) > 0
        d = np.where(face & (q[..., 2] < 1.548), np.maximum(d, np.minimum(1.0, (q[..., 0] + 0.004))), d)
        return np.maximum(d, 1.425 - q[..., 2])
    axes, q = grid([-0.14, -0.11, 1.41], [0.11, 0.11, 1.65], 0.0042)
    s, f = skin(cap(q), axes)
    out.append((s, f, "hair", ["head"]))
    add = lambda path, wide, deep=(0.010, 0.022, 0.018, 0.002), bones=("head",), c="hair", lean=0.0: out.append((*lock(path, wide, deep, MIDDLE - [0, 0, 0.02], lean=lean), c, list(bones)))
    j = lambda v, a: v + rnd.uniform(-a, a)
    long = kind in ("long", "hat")
    # the back, from low to high, each layer over the one below
    if kind in ("spiky", "short"):
        far = 1.0 if kind == "spiky" else 0.5
        for up, many, start, stop, reach, down in ((-16, 8, 86, 274, 0.050, 0.98), (4, 9, 82, 278, 0.074, 0.85), (24, 10, 66, 294, 0.082, 0.76), (44, 9, 44, 316, 0.082, 0.70), (62, 8, 10, 350, 0.074, 0.62), (80, 6, 0, 360, 0.062, 0.45)):
            for i in range(many):
                t = start + (i + 0.5) * (stop - start) / many + j(0, 5)
                m, above = on_head(t, up, 0.012), on_head(t, up + 8, 0.012)
                n = (m - MIDDLE) / np.linalg.norm(m - MIDDLE)
                fall = (m - above) / np.linalg.norm(m - above)
                go = n * (1 - down) + fall * down + np.array([-0.36, 0, 0.22])              # everything is swept back a little
                go /= np.linalg.norm(go)
                long = reach * far * j(1, 0.25)
                tip = m + go * long
                a = on_head(t, min(up + 36, 88), 0.000)
                add([a, on_head(t, up + 16, 0.012), m, m + (n * 0.35 + fall * 0.65) * long * 0.45, tip], [0.018, 0.044, 0.050, 0.036, 0.0015], (0.006, 0.020, 0.024, 0.017, 0.001), lean=j(0, 0.2))
    else:
        low = {"long": 0.62, "hat": 0.50, "parted": 0.13, "bun": 0.05}[kind]
        for layer, (off, w) in enumerate(((0.004, 0.056), (0.012, 0.052))):
            many = 11
            for i in range(many):
                t = 74 + (i + 0.5 * layer + 0.25) * 212 / many
                side = math.sin(math.radians(t))
                a, m, k = on_head(t, 76, 0.001), on_head(t, 34, off + 0.006), on_head(j(t, 2), -14, off + 0.010)
                end = k + np.array([-0.018 + 0.03 * math.cos(math.radians(t)), side * 0.014 + j(0, 0.008), -low * j(0.93, 0.10)])
                bend = (k + end) / 2 + np.array([-0.020, side * 0.022 + j(0, 0.010), 0])
                near = k + (end - k) * 0.22 + np.array([-0.004, side * 0.006, 0])
                bones = ("head", "mane_0", "mane_1", "mane_2", "mane_3") if low > 0.3 else ("head",)
                add([a, m, k, near, bend, end] if low > 0.2 else [a, m, k, end + [0.012, -side * 0.014, 0]], [0.016, w, w * 1.05, w, w * 0.95, 0.004] if low > 0.2 else [0.016, w, w * 1.05, 0.005], (0.006, 0.018, 0.022, 0.022, 0.018, 0.002), bones, lean=j(0, 0.2))
    if kind == "bun":
        c = on_head(180, 48, 0.052)
        for i in range(7):
            a = i * math.tau / 7
            u, v = np.array([0, 1.0, 0]), np.array([0.62, 0, 0.78])
            rim = [c + (u * math.cos(a + t) + v * math.sin(a + t)) * 0.036 * (1 if k else 0.8) + np.array([-0.55, 0, 0.45]) * (0.02 - 0.01 * k) for k, t in enumerate((0, 0.8, 1.6, 2.4))]
            out.append((*lock(rim, [0.012, 0.036, 0.036, 0.006], (0.01, 0.026, 0.026, 0.004), c), "hair", ["head"]))
    # crown to brow: the fringe, points of different length that part at one side
    part = {"parted": -24, "bun": -20}.get(kind, 12)
    rows = [(-62, 1.462, 0.034), (-46, 1.478, 0.036), (-31, 1.470, 0.038), (-15, 1.488, 0.034), (0, 1.474, 0.036), (15, 1.490, 0.034), (30, 1.472, 0.038), (46, 1.480, 0.036), (62, 1.462, 0.034)]
    for i, (t, z, w) in enumerate(rows):
        away = 1 if t > part else -1
        a, m = on_head(part + (t - part) * 0.35, 80, 0.001), on_head(t * 0.92, 40, 0.012)
        k = on_head(t + away * 3, 13, 0.0135)
        tip = on_head(t + away * (10 if kind in ("parted", "bun") else 5), -14, 0.009)
        tip[2] = z + (0.012 if kind in ("parted", "bun") and abs(t - part) < 25 else 0) + j(0, 0.004)
        add([a, m, k, tip], [0.012, w, w * 1.08, 0.0025], (0.004, 0.017, 0.017, 0.0015), lean=0.15 * away)
    for y in (-1, 1):                                             # before the ears
        for n, (t, z, w) in enumerate(((78, {"long": 1.28, "hat": 1.25, "parted": 1.37, "bun": 1.33}.get(kind, 1.415), 0.030), (92, {"long": 1.33, "hat": 1.30, "parted": 1.40}.get(kind, 1.43), 0.034))):
            a, m, k = on_head(y * t * 0.8, 72, 0.002), on_head(y * t, 32, 0.012), on_head(y * t, -6, 0.014)
            tip = np.array([k[0] + 0.012, k[1] - y * 0.006, z])
            mid = (k + tip) / 2 + np.array([0.004, y * 0.008, 0])
            add([a, m, k, mid, tip], [0.012, w, w, w * 0.9, 0.003], (0.004, 0.016, 0.018, 0.014, 0.0015))
    if kind != "hat":                                               # one that never lies down
        a = on_head(part, 84, 0.004)
        add([a, a + [0.012, 0.006, 0.030], a + [0.045, 0.016, 0.040], a + [0.070, 0.018, 0.018]], [0.010, 0.014, 0.012, 0.002], (0.006, 0.010, 0.008, 0.001))
    return out


def eyes(p, front):
    """Flat shapes laid on the face. front(y, z) says how far ahead the face is there."""
    soft, out = p.get("soft", False), []
    cy, cz, w, h = 0.0365, 1.4655, 0.0215, (0.0235 if soft else 0.0205)

    def flat(shape, colour, lift, s):
        """shape: points [across, up] round the middle of the eye, across to the outside; filled from its middle in rings, so that it follows the face."""
        pts = np.asarray(shape, float)
        c, rings = pts.mean(0), 7
        grid2 = np.concatenate([[c]] + [c + (pts - c) * (r / rings) for r in range(1, rings + 1)])
        y, z = s * (cy + grid2[:, 0]), cz + grid2[:, 1]
        spots = np.stack([front(y, z) + lift, y, z], -1)
        n = len(pts)
        faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)] + [(1 + (r - 1) * n + i, 1 + r * n + i, 1 + r * n + (i + 1) % n, 1 + (r - 1) * n + (i + 1) % n) for r in range(1, rings) for i in range(n)]
        out.append((spots, faces if s > 0 else [f[::-1] for f in faces], colour, ["head"]))
    ring = lambda x, z, a, b, n=28, start=0, stop=math.tau: [[x + a * math.cos(t), z + b * math.sin(t)] for t in np.linspace(start, stop, n, endpoint=stop - start < math.tau - 0.01)]
    for s in (-1, 1):
        up = [[-w, -0.002], [-w * 0.92, h * 0.52], [-w * 0.5, h * 0.90], [0, h * 1.0], [w * 0.55, h * 0.86], [w * 0.93, h * 0.42], [w * 1.02, 0.0]]
        down = [[w * 0.84, -h * 0.55], [w * 0.45, -h * 0.86], [0, -h * 0.95], [-w * 0.45, -h * 0.84], [-w * 0.82, -h * 0.5]]
        flat(up + down, "white", 0.0010, s)
        ix, iw, ih = -0.0015, 0.0150, h * 0.98
        clip = lambda q: [[x, min(z, h * (1.0 - 0.95 * (abs(x) / w) ** 2.6))] for x, z in q]
        flat(clip(ring(ix, -0.0005, iw, ih)), "iris_dark", 0.0015, s)
        flat(clip(ring(ix, -0.0032, iw * 0.86, ih * 0.80)), "iris", 0.0019, s)
        flat(ring(ix, -0.0100, iw * 0.66, ih * 0.40), "iris_light", 0.0022, s)
        flat(ring(ix, 0.0008, iw * 0.40, ih * 0.46), "pupil", 0.0025, s)
        flat(ring(ix - s * 0.0052 * 1, 0.0092, 0.0050, 0.0058), "glint", 0.0030, s)
        flat(ring(ix + s * 0.0062, -0.0095, 0.0024, 0.0028), "glint", 0.0030, s)
        top = [[-w * 1.08, -0.004], [-w * 1.0, h * 0.56], [-w * 0.52, h * 1.05], [0, h * 1.18], [w * 0.60, h * 1.06], [w * 1.02, h * 0.60], [w * 1.20, h * 0.34]]
        low = [[-w * 0.98, -0.003], [-w * 0.90, h * 0.46], [-w * 0.48, h * 0.86], [0, h * 0.96], [w * 0.54, h * 0.82], [w * 0.92, h * 0.36], [w * 1.17, h * 0.31]]
        strip(out, top, low, "lash", 0.0033, s, cy, cz, front)
        strip(out, [[-w * 0.55, -h * 0.98], [0, -h * 1.10], [w * 0.55, -h * 0.98], [w * 0.95, -h * 0.56]], [[-w * 0.52, -h * 0.92], [0, -h * 1.02], [w * 0.52, -h * 0.90], [w * 0.86, -h * 0.54]], "lash", 0.0028, s, cy, cz, front)
        by = h * (1.72 if soft else 1.60)
        strip(out, [[-w * 0.80, by - 0.001], [0, by + 0.0062], [w * 0.8, by + 0.0050], [w * 1.30, by - 0.0010]], [[-w * 0.80, by - (0.0040 if soft else 0.0058)], [0, by + 0.0026], [w * 0.8, by + 0.0022], [w * 1.30, by - 0.0016]], "brow", 0.0028, s, cy, cz, front)
    strip(out, [[-0.0095, 1.4192 - cz], [0, 1.4178 - cz], [0.0095, 1.4192 - cz]], [[-0.0095, 1.4186 - cz], [0, 1.4160 - cz], [0.0095, 1.4186 - cz]], "mouth", 0.0016, 1, 0, cz, front)
    return out


def strip(out, top, low, colour, lift, s, cy, cz, front, many=26):
    line = lambda v: np.stack([np.interp(np.linspace(0, 1, many), np.linspace(0, 1, len(v)), np.asarray(v)[:, i]) for i in (0, 1)], -1)
    soft = lambda v: np.concatenate([v[:1], (v[:-2] + 2 * v[1:-1] + v[2:]) / 4, v[-1:]])
    a, b = line(top), line(low)
    for _ in range(4):
        a, b = soft(a), soft(b)
    rows = [a + (b - a) * t for t in (0, 0.33, 0.67, 1)]
    q = np.concatenate(rows)
    y, z = s * (cy + q[:, 0]) if cy else q[:, 0], cz + q[:, 1]
    spots = np.stack([front(y, z) + lift, y, z], -1)
    faces = [(r * many + i, (r + 1) * many + i, (r + 1) * many + i + 1, r * many + i + 1) for r in range(3) for i in range(many - 1)]
    out.append((spots, faces if s > 0 else [f[::-1] for f in faces], colour, ["head"]))

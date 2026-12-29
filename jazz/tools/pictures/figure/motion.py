# The moves of the drawn hero (kit/draw/tools/bones.gd) for a body with depth: same angles, own lengths. All matrices are of the world, x ahead, z up.
import math

import numpy as np

M = 0.0217                                    # metres for one px of the drawn hero, by the length of the leg
CHAINS = {"tails": 2, "mane": 4, "sash": 4, "sash_end": 3}


def turn(axis, degrees):
    a, (x, y, z) = math.radians(degrees), np.asarray(axis, float) / np.linalg.norm(axis)
    c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
    return np.array([[t * x * x + c, t * x * y - s * z, t * x * z + s * y], [t * x * y + s * z, t * y * y + c, t * y * z - s * x], [t * x * z - s * y, t * y * z + s * x, t * z * z + c]])


def onto(a, b):
    """The shortest turn that brings a onto b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    if np.linalg.norm(v) < 1e-7:
        return np.eye(3) if c > 0 else turn([0, 0, 1], 180)
    return turn(v, math.degrees(math.atan2(np.linalg.norm(v), c)))


def rest(j):
    """Each bone where the clay stands: from, to."""
    b = {"trunk": [j["pelvis"], j["neck"]], "head": [j["head"], j["crown"]]}
    for s in "nf":
        b |= {"upper_" + s: [j["shoulder_" + s], j["elbow_" + s]], "lower_" + s: [j["elbow_" + s], j["wrist_" + s]], "hand_" + s: [j["wrist_" + s], j["fist_" + s] * 1.0],
              "thigh_" + s: [j["hip_" + s], j["knee_" + s]], "shin_" + s: [j["knee_" + s], j["ankle_" + s]], "foot_" + s: [j["ankle_" + s], j["toe_" + s]]}
    down = lambda at, many, long: [[np.array(at) - [0, 0, long * i], np.array(at) - [0, 0, long * (i + 1)]] for i in range(many)]
    for name, at, long in (("tails", [-0.15, 0, 0.95], 0.23), ("mane", [-0.115, 0, 1.46], 0.165), ("sash", [-0.105, -0.035, 1.35], 0.15), ("sash_end", [-0.10, 0.04, 1.35], 0.13)):
        for i, seg in enumerate(down(at, CHAINS[name], long)):
            b[f"{name}_{i}"] = seg
    b["weapon"] = [j["fist_n"], j["fist_n"] + [0.3, 0, 0]]
    return {k: [np.asarray(x, float) for x in v] for k, v in b.items()}


def about(at, r, to):
    m = np.eye(4)
    m[:3, :3] = r
    m[:3, 3] = to - r @ at
    return m


def pose(said, j, b):
    """One step of bones.gd -> bone: matrix that takes the clay to where it is now."""
    hang = lambda deg, side=0.0: np.array([-math.sin(math.radians(deg)) * math.cos(math.radians(side)), math.sin(math.radians(side)), -math.cos(math.radians(deg)) * math.cos(math.radians(side))])
    yaw = lambda n, f, wide: math.degrees(math.asin(max(-0.85, min(0.85, (said[n][0] - said[f][0]) * M / wide))))
    chest, hips = yaw("upper_n", "upper_f", 0.30), yaw("thigh_n", "thigh_f", 0.20) * 0.6
    out, at = {}, {}
    lean = turn([0, 1, 0], said["trunk"][2])
    r_trunk = lean @ turn([0, 0, 1], (chest + hips) / 2)
    p = j["pelvis"]
    legs = {}
    for s, side in (("n", -4), ("f", 4)):
        hip = turn([0, 0, 1], hips) @ (j["hip_" + s] - p)
        thigh, shin = hang(said["thigh_" + s][2], side), hang(said["shin_" + s][2], side * 0.3)
        knee = hip + thigh * np.linalg.norm(b["thigh_" + s][1] - b["thigh_" + s][0])
        ankle = knee + shin * np.linalg.norm(b["shin_" + s][1] - b["shin_" + s][0])
        flat = turn([0, 1, 0], said["foot_" + s][2])
        sole = min((ankle + flat @ (np.array(q) - j["ankle_" + s]))[2] for q in ([-0.065, 0, 0.0], [0.15, 0, 0.0]) for q in [[q[0], j["ankle_" + s][1], q[2]]])
        legs[s] = (hip, thigh, shin, knee, ankle, flat, sole)
    low = min("nf", key=lambda s: legs[s][6])
    up = max(0.0, (min(said["foot_n"][1], said["foot_f"][1]) - 3.6) * M)            # how high the lower foot is over the floor
    here = np.array([said["foot_" + low][0] * M - legs[low][4][0], 0.0, up - legs[low][6]])
    out["trunk"] = about(p, r_trunk, here)
    for s in "nf":
        hip, thigh, shin, knee, ankle, flat, _ = legs[s]
        toes = turn([0, 0, 1], hips * 0.6 + (-7 if s == "n" else 7))
        out["thigh_" + s] = about(b["thigh_" + s][0], onto(b["thigh_" + s][1] - b["thigh_" + s][0], thigh) @ turn([0, 0, 1], hips * 0.5), here + hip)
        out["shin_" + s] = about(b["shin_" + s][0], onto(b["shin_" + s][1] - b["shin_" + s][0], shin) @ turn([0, 0, 1], hips * 0.4), here + knee)
        out["foot_" + s] = about(b["foot_" + s][0], flat @ toes, here + ankle)
    r_up = lean @ turn([0, 0, 1], chest)
    sway = lambda q: here + r_trunk @ (q - p)
    neck = sway(j["head"])
    out["head"] = about(j["head"], turn([0, 1, 0], said["head"][2]) @ turn([0, 0, 1], -10 + chest * 0.25), neck)
    for s, side in (("n", -13), ("f", 13)):
        sh = here + r_up @ (j["shoulder_" + s] - p)
        upper, lower = hang(said["upper_" + s][2], side), hang(said["lower_" + s][2], side * -0.35)
        elbow = sh + upper * np.linalg.norm(b["upper_" + s][1] - b["upper_" + s][0])
        wrist = elbow + lower * np.linalg.norm(b["lower_" + s][1] - b["lower_" + s][0])
        out["upper_" + s] = about(b["upper_" + s][0], onto(b["upper_" + s][1] - b["upper_" + s][0], upper), sh)
        out["lower_" + s] = about(b["lower_" + s][0], onto(b["lower_" + s][1] - b["lower_" + s][0], lower), elbow)
        rest_d = (b["hand_" + s][1] - b["hand_" + s][0]) / np.linalg.norm(b["hand_" + s][1] - b["hand_" + s][0])
        if s == "n":                                       # the grip lies along the weapon, the arm behind it
            a = math.radians(said["weapon"][2])
            g = np.array([math.cos(a), -0.10, -math.sin(a)])
            g /= np.linalg.norm(g)
            d = lower - (lower @ g) * g
            d = d / np.linalg.norm(d) if np.linalg.norm(d) > 0.25 else np.cross(g, [0, 1.0, 0]) * np.sign(np.cross(g, [0, 1.0, 0])[2] or 1) * -1
            d = d - (d @ g) * g
            d /= np.linalg.norm(d)
            frame = lambda x, y: np.stack([x, y, np.cross(x, y)], 1)
            r = frame(g, d) @ frame(np.array([1.0, 0, 0]), rest_d).T
            out["hand_n"] = about(b["hand_n"][0], r, wrist)
            fist = wrist + d * np.linalg.norm(b["hand_n"][1] - b["hand_n"][0])
            out["weapon"] = about(b["weapon"][0], r @ np.eye(3), fist)
        else:
            out["hand_f"] = about(b["hand_f"][0], onto(rest_d, lower), wrist)
    for name, many in CHAINS.items():
        first = b[name + "_0"][0]
        top = (out["head"] if name == "mane" else out["trunk"]) @ np.append(first, 1)
        top = top[:3]
        for i in range(many):
            bone = f"{name}_{i}"
            deg = max(-38.0, min(165.0, (said[bone][2] + 90.0) % 360.0 - 90.0)) * (0.8 if name == "mane" else 1.0) + (6 if name == "mane" else 0) if bone in said else (said["trunk"][2] * -0.3 + 8)
            out[bone] = about(b[bone][0], turn([0, 1, 0], deg) @ turn([0, 0, 1], (chest if name != "tails" else hips)), top)
            top = top + hang(deg) * np.linalg.norm(b[bone][1] - b[bone][0])
    return out


def weights(spots, allowed, b, soft=0.055):
    """How much each bone moves each point: by how near it lies."""
    d = []
    for name in allowed:
        a, c = b[name]
        ac = c - a
        t = np.clip((spots - a) @ ac / (ac @ ac), 0, 1)
        d.append(np.linalg.norm(spots - a - t[:, None] * ac, axis=1) - (0.055 if name == "trunk" else 0.0))
    d = np.stack(d, 1)
    w = np.maximum(1 - (d - d.min(1, keepdims=True)) / soft, 0) ** 2
    return w / w.sum(1, keepdims=True)


def bend(spots, allowed, w, mats):
    q = np.concatenate([spots, np.ones((len(spots), 1))], 1)
    return sum(w[:, i:i + 1] * (q @ mats[n].T)[:, :3] for i, n in enumerate(allowed))

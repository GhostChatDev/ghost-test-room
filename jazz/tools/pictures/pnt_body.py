"""The plain body under a painted figure: from words like "woman, strong, age 30" to points, bones and weights. Reads pnt_base.npz.

    body = Body.of({"sex": "woman", "age": 30, "build": "strong", "face": ["high cheeks"]})
"""
import os

import numpy as np

from pnt_mesh import Piece, normals

HERE = os.path.dirname(os.path.abspath(__file__))
BUILDS = {      # word -> muscle, weight: -1 to 1
    "usual": (0.0, 0.0), "slim": (-0.2, -0.7), "thin": (-0.6, -1.0), "strong": (0.9, 0.05), "lean": (0.5, -0.5), "stout": (0.2, 0.8), "heavy": (1.3, 1.2), "soft": (-0.5, 0.5),
}
PARENT = {"hips": "", "spine": "hips", "belly": "spine", "chest": "belly", "neck": "chest", "head": "neck"}
for _s in "lr":
    PARENT.update({"clav_" + _s: "chest", "upper_" + _s: "clav_" + _s, "lower_" + _s: "upper_" + _s, "hand_" + _s: "lower_" + _s, "fingers_" + _s: "hand_" + _s, "tips_" + _s: "fingers_" + _s,
                   "thumb_" + _s: "hand_" + _s, "thigh_" + _s: "hips", "shin_" + _s: "thigh_" + _s, "foot_" + _s: "shin_" + _s, "toes_" + _s: "foot_" + _s, "eye_" + _s: "head"})
FACES = ["blink", "talk", "smile", "effort", "worry", "wide"]


class Bones:
    def __init__(self):
        self.names, self.parent, self.at, self.tip = [], [], [], []

    def add(self, name, parent, at, tip):
        self.names.append(name)
        self.parent.append(parent)
        self.at.append(np.asarray(at, float))
        self.tip.append(np.asarray(tip, float))
        return len(self.names) - 1

    def id(self, name):
        return self.names.index(name)


class Body(Piece):
    """A piece of skin with bones. `eyes`: middle of each eye, `eye_size`."""

    @staticmethod
    def of(look):
        d = np.load(os.path.join(HERE, "pnt_base.npz"))
        n = len(d["bone"])
        sex = {"woman": "female", "man": "male"}[look.get("sex", "woman")]
        age = float(look.get("age", 30))
        ages = [("child", 10.0), ("young", 26.0), ("old", 85.0)]
        part = {}
        age = min(max(age, 10.0), 85.0)
        for (a, x), (b, y) in zip(ages, ages[1:]):
            if x <= age <= y:
                k = (age - x) / (y - x)
                part = {a: 1 - k, b: k}
                break
        muscle, weight = BUILDS[look.get("build", "usual")]
        muscle, weight = look.get("muscle", muscle), look.get("weight", weight)
        q = d["base"].astype(float)
        for g, w in part.items():
            b = lambda m, t: d["build/%s-%s-%s-%s" % (sex, g, m, t)].astype(float)
            mid = b("average", "average")
            q += w * mid
            q += w * abs(muscle) * (b("max" if muscle > 0 else "min", "average") - mid)
            q += w * abs(weight) * (b("average", "max" if weight > 0 else "min") - mid)
            q += w * look.get("ideal", 0.7) * d["ideal/%s-%s" % (sex, g)]
            folk = look.get("folk") or ["caucasian"]
            for f in folk:
                q += w / len(folk) * d["folk/%s-%s-%s" % (f, sex, g)]
        for t in look.get("face", []):
            t, k = t if isinstance(t, (list, tuple)) else (t, 1.0)
            q += k * d["trait/" + t]
        q += 0.25 * d["face/close"]
        shapes = {f: d["face/" + f][:n].astype(float) for f in FACES}
        mark = {str(m): q[n + i] for i, m in enumerate(d["marks"])}
        names = [str(x) for x in d["names"]]
        w = np.zeros((n, len(names)))
        np.put_along_axis(w, d["bone"].astype(int), d["weight"] / 255.0, 1)
        w /= w.sum(1, keepdims=True)
        pos = q[:n]
        # a painted figure has a little more head, hand and foot than a real one, or nobody reads them at 240 px
        more = {"head": 1.13, "hand_l": 1.13, "hand_r": 1.13, "foot_l": 1.05, "foot_r": 1.05}
        more.update(look.get("more", {}))
        tree = {"head": ["head"], "hand": ["hand", "fingers", "tips", "thumb"], "foot": ["foot", "toes"]}
        for b, k in more.items():
            root = b.split("_")[0]
            side = b[len(root):]
            mid = mark[b + ".head"].copy()
            kin = [x + side for x in tree.get(root, [root])]
            ww = w[:, [names.index(x) for x in kin]].sum(1, keepdims=True)
            pos = pos + ww * (pos - mid) * (k - 1)
            for m in mark:
                if m.split(".")[0] in kin or (root == "head" and m.startswith("eye")):
                    mark[m] = mid + (mark[m] - mid) * k
            if root == "head":
                for f in shapes:
                    shapes[f] = shapes[f] * k
        low, high = pos[:, 1].min(), pos[:, 1].max()
        mid = np.array([0, low, (mark["foot_l.head"][2] + mark["foot_r.head"][2]) / 2])
        size = high - low
        self = Body("skin", (pos - mid) / size, d["tri"].astype(int), w)
        self.size = size
        self.shapes = {f: s / size for f, s in shapes.items()}
        self.mark = {m: (v - mid) / size for m, v in mark.items()}
        self.eye_size = float(d["eye_size"][0]) * 10000 / size * more["head"] * (1.0 + 0.0)
        self.bones = Bones()
        for b in names + ["eye_l", "eye_r"]:
            if b.startswith("eye"):
                a = self.mark[b + ".mid"]
                self.bones.add(b, PARENT[b], a, a + np.array([0, 0, 0.03]))
            else:
                self.bones.add(b, PARENT[b], self.mark[b + ".head"], self.mark[b + ".tail"])
        self.weight = np.column_stack([self.weight, np.zeros((n, 2))])
        return self

    def share(self, *names):
        """How much each point follows these bones, all together."""
        return self.weight[:, [self.bones.id(n) for n in names]].sum(1)

    def along(self, bone, pos=None):
        """Where a point stands along a bone: 0 at its joint, 1 at its end."""
        i = self.bones.id(bone)
        a, b = self.bones.at[i], self.bones.tip[i]
        p = self.pos if pos is None else pos
        return ((p - a) @ (b - a)) / ((b - a) @ (b - a))

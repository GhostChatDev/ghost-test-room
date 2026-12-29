"""Way B: one picture of the whole hero and a list of joint points -> a pack.

    pack = split(image, joints, order, far)        joints: {"neck": [x, y], ...} in px of the picture, see NEEDED and MORE
    guess(image)                                   a first list by the rules of the body, to be put right by somebody who looks
    grid(image, joints, zoom)                      the picture with a numbered grid and the points on it, to read places off

Each bone gets a shape: how wide the limb is on both sides is read off the picture, at the edge of the hero or where the colour jumps.
What lies in front takes its pixels; what was hidden behind it is painted in the colours around it. Both sides of a joint keep the round end.
"""
import math

import numpy as np
from PIL import Image, ImageDraw

import pic_body
import pic_doubt
import pic_key
import pic_pack
from pic_cut import ground_problems
from pic_shape import Shape

NEEDED = ["crown", "neck", "hip", "shoulder_n", "elbow_n", "wrist_n", "knee_n", "ankle_n"]
MORE = ["elbow_f", "wrist_f", "knee_f", "ankle_f", "shoulder_f", "hip_n", "hip_f", "grip", "tip", "guard"]          # guard: one end of the bar over the grip
CLOTH = "a cloth: \"tail_from\" and \"tail_to\" (also coat, scarf, cape, hair, sash)"
# piece: its bone, half its width at both ends (share of the bone), front to back
SHAPES = {"hand": ("wrist", None, 0.55, 0.55), "lower": ("elbow", "wrist", 0.24, 0.19), "upper": ("shoulder", "elbow", 0.30, 0.22),
          "foot": ("ankle", None, 0.45, 0.35), "shin": ("knee", "ankle", 0.20, 0.15), "thigh": ("hip", "knee", 0.26, 0.19)}
ARM, LEG = ["hand", "lower", "upper"], ["foot", "shin", "thigh"]


class Bone:
    """A stretch from a to b and how wide the thing round it is: .q(x, y) is 1 on its outline, 0 on the bone."""

    def __init__(self, name, a, b, ra, rb, group, flat=1.0):       # flat: its round ends are so many times lower than wide
        self.name, self.a, self.b, self.group = name, np.array(a, float), np.array(b, float), group
        self.long = max(float(np.hypot(*(self.b - self.a))), 1.0)
        self.u = (self.b - self.a) / self.long
        self.bar, self.flat = None, flat
        self.n = np.array([self.u[1], -self.u[0]])                 # to the front when it hangs down
        self.t = np.linspace(0, 1, 25)
        self.usual = (ra + (rb - ra) * self.t) * self.long
        self.wide = np.stack([self.usual, self.usual])             # [behind, in front]

    def measure(self, alpha, soft, blocked):
        """Reads the width off the picture; where something else lies in front, the places beside it tell."""
        h, w = alpha.shape
        for side, turn in ((0, -1), (1, 1)):
            out = np.full(25, np.nan)
            for i, t in enumerate(self.t):
                r = np.arange(0, int(self.usual[i] * 1.9) + 3)
                p = self.a + self.u * t * self.long + self.n * turn * r[:, None]
                x, y = np.clip(np.rint(p[:, 0]).astype(int), 0, w - 1), np.clip(np.rint(p[:, 1]).astype(int), 0, h - 1)
                least = int(self.usual[i] * 0.45)
                if blocked[y, x][least:].mean() > 0.35:
                    continue
                gone = np.nonzero(alpha[y, x][least:] < 128)[0]
                end = least + gone[0] if len(gone) else 1 << 20
                c = soft[y, x]
                jump = np.linalg.norm(c[4:] - c[:-4], axis=1)
                place = np.arange(len(jump)) + 2
                jump = np.where((place >= least) & (place < end * 0.9 - 2), jump, 0) * np.exp(-((place / self.usual[i] - 1) / 0.4) ** 2)
                best = float(jump.max()) if len(jump) else 0.0
                if best > (45 if len(gone) else 22):                # something of another colour begins there
                    out[i] = place[jump.argmax()]
                elif len(gone):
                    out[i] = end
            ok = ~np.isnan(out)
            line = np.interp(self.t, self.t[ok], out[ok]) if ok.sum() > 3 else self.usual
            if self.name.split("_")[0] in pic_body.LIMBS:           # near the body other things lie beside it: there it is hardly wider than in its middle
                line = np.minimum(line, np.median(line[5:18]) * np.interp(self.t, [0, 0.3, 1], [1.12, 1.25, 1.2]))
            if self.name == "weapon":                               # a blade is never wider than the eye sees; its guard is a point of its own
                line = np.minimum(line, self.usual * 1.7)
            if self.name == "trunk":                                # round shoulders
                line = line * np.sqrt(1 - 0.75 * np.clip((self.t - 0.8) / 0.2, 0, 1) ** 2)
            line = np.pad(line, 2, mode="edge")
            line = np.array([np.median(line[i:i + 5]) for i in range(25)])
            self.wide[side] = np.convolve(np.pad(line, 1, mode="edge"), [0.25, 0.5, 0.25], "valid")

    def box(self, shape):
        """The part of the picture it can lie in, and the places in it."""
        r = self.wide.max() + 10
        lo, hi = np.minimum(self.a, self.b) - r, np.maximum(self.a, self.b) + r
        x0, y0, x1, y1 = max(int(lo[0]), 0), max(int(lo[1]), 0), min(int(hi[0]) + 1, shape[1]), min(int(hi[1]) + 1, shape[0])
        yy, xx = np.mgrid[y0:y1, x0:x1]
        return np.s_[y0:y1, x0:x1], xx, yy

    def q(self, x, y):
        """(place on the outline scale, px from the outline inwards)"""
        dx, dy = x - self.a[0], y - self.a[1]
        along, off = (dx * self.u[0] + dy * self.u[1]) / self.long, dx * self.n[0] + dy * self.n[1]
        t = np.clip(along, 0, 1)
        r = np.where(off > 0, np.interp(t, self.t, self.wide[1]), np.interp(t, self.t, self.wide[0]))
        past = np.abs(along - t) * self.long * self.flat
        dist = np.hypot(off, past)
        i = np.where(t > 0.5, 24, 0)                                # the round end runs from the one width to the other
        back, front = self.wide[0][i], self.wide[1][i]
        r = np.where(past > 0, (back + front) / 2 + (front - back) / 2 * off / np.maximum(dist, 1), r)
        q, inside = dist / np.maximum(r, 1), r - dist
        if self.bar is not None:                                    # the guard of a sword, across the blade
            dx, dy = np.abs((x - self.bar[0]) * self.n[0] + (y - self.bar[1]) * self.n[1]), np.abs((x - self.bar[0]) * self.u[0] + (y - self.bar[1]) * self.u[1])
            thick = self.bar[2] * 0.36
            also = np.hypot(np.maximum(dx - self.bar[2], 0), dy) / thick
            q, inside = np.minimum(q, also), np.maximum(inside, thick * (1 - also))
        return q, inside


def girth(bones, alpha):
    """How stout he is next to the usual limbs: 1, up to 2.3. Read where a limb has clear ground on one side."""
    high, wide = alpha.shape
    got = []
    for b in bones:
        if b.name.split("_")[0] in ("hand", "lower", "upper", "shin", "thigh"):
            sides = []
            for turn in (-1, 1):
                r, t = np.arange(0, int(b.usual.max() * 4)), np.linspace(0.2, 0.8, 9)
                p = b.a + b.u * (t[:, None, None] * b.long) + b.n * turn * r[:, None]
                clear = alpha[np.clip(np.rint(p[..., 1]).astype(int), 0, high - 1), np.clip(np.rint(p[..., 0]).astype(int), 0, wide - 1)] < 128
                sides.append(np.median(np.where(clear.any(1), clear.argmax(1), 1e6) / np.interp(t, b.t, b.usual)))
            got.append(min(sides))
    got = sorted(v for v in got if v < 4)
    g = got[int(len(got) * 0.4)] if len(got) > 2 else 1.0
    return min(g, 2.3) if g > 1.25 else 1.0


def bones_of(j, tall, stout=1.0):
    """The bones from the points, front to back. Points that are missing come from the near side or are left out."""
    j = {k: np.array(v, float) for k, v in j.items()}
    get = lambda n, s: j.get(n + s, j["neck"] + (j["hip"] - j["neck"]) * 0.13 if n == "shoulder" else j["hip"] if n == "hip" else None)
    out = []

    def limb(names, side, group):
        for n in names:
            one, two, ra, rb = SHAPES[n]
            a = get(one, side)
            b = get(two, side) if two else None
            if two is None and a is not None:                      # hand and foot end a little beyond their joint
                before = get("elbow" if n == "hand" else "knee", side)
                way = (a - before) / max(np.hypot(*(a - before)), 1) if before is not None else np.array([0, 1.0])
                b = a + way * tall * 0.055 if n == "hand" else a + np.array([0.105, 0.04]) * tall
                a = a + np.array([0, 0.012]) * tall if n == "foot" else a
            if a is not None and b is not None:
                k = 1 + (stout - 1) * (0.3 if n == "foot" else 1)
                out.append(Bone(n + ("_f" if side == "_f" else ""), a, b, ra * k, rb * k, group))

    cloth = [n[:-5] for n in j if n.endswith("_from") and n[:-5] + "_to" in j]
    cloth.sort(key=lambda n: {"scarf": 0, "cape": 1, "hair": 3, "tail": 4}.get(n, 2))                                        # front to back
    drape = lambda n: out.append(Bone(n, j[n + "_from"], j[n + "_to"], 0.12 if n not in ("coat", "cape") else 0.3, 0.12 if n not in ("coat", "cape") else 0.4, n))
    limb(ARM, "_n", "arm")
    if "grip" in j and "tip" in j:
        way = j["tip"] - j["grip"]
        out.append(Bone("weapon", j["grip"] - way * 0.12, j["tip"], 0.055, 0.03, "weapon"))
        if "guard" in j:
            off, sword = j["guard"] - j["grip"], out[-1]
            sword.bar = (*(j["grip"] + sword.u * (off @ sword.u)), abs(off @ sword.n))
    for n in cloth:
        if n in ("coat", "sash"):
            drape(n)
    out.append(Bone("head", j["neck"], j["neck"] + (j["crown"] - j["neck"]) * 0.80, 0.16, 0.55, "body"))
    out.append(Bone("trunk", j["hip"], j["neck"], 0.24 * stout, 0.22 * stout, "body", stout))
    limb(LEG, "_n", "leg")
    limb(ARM, "_f", "arm_f")
    limb(LEG, "_f", "leg_f")
    for n in cloth:
        if n not in ("coat", "sash"):
            drape(n)
    return out


def _owners(bones, alpha):
    """For each pixel of the hero the number of the bone it belongs to (0: ground). What lies in front comes first; what lies in no shape goes to the nearest."""
    ys, xs = np.nonzero(alpha > 12)
    q, inside = (np.stack(v).astype(np.float32) for v in zip(*[b.q(xs, ys) for b in bones]))
    names = [b.name for b in bones]
    head, trunk = names.index("head"), names.index("trunk")         # they meet at the neck
    above = (xs - bones[head].a[0]) * bones[head].u[0] + (ys - bones[head].a[1]) * bones[head].u[1] > 0
    q[head], q[trunk] = np.where(above, q[head], 9), np.where(above, 9, q[trunk])
    out = np.zeros(len(ys), np.int16)
    for group in dict.fromkeys(b.group for b in bones):             # within one limb the nearest bone, between limbs the one in front
        i = np.array([k for k, b in enumerate(bones) if b.group == group])
        hit = (out == 0) & (q[i].min(0) <= 1.03)
        out[hit] = i[q[i].argmin(0)[hit]] + 1
    far = np.where(np.isin(np.arange(len(bones)), (head, trunk))[:, None] & (q >= 9), 1e6, -inside)                          # px to its outline
    far += np.array([0.03 * alpha.shape[0] if n[:4] in ("hand", "lowe", "uppe", "weap") else 0 for n in names], np.float32)[:, None]     # what lies on top takes nothing beside it
    out = np.where(out == 0, far.argmin(0) + 1, out)
    own = np.zeros(alpha.shape, np.int16)
    own[ys, xs] = out
    return own


def _paint_hidden(rgba, known, wanted, all_colours=False):
    """Paints the wanted pixels that nobody saw: in the main colours of the piece around them, with its grain."""
    rgb = rgba[..., :3].astype(np.float32)
    hue = (rgb[..., :2] - rgb[..., 1:]) // 28                       # light or dark does not matter here
    ids = hue @ np.array([100, 1], np.float32)
    names, count = np.unique(ids[known], return_counts=True)
    main = known & np.isin(ids, names[count > 0.10 * known.sum()])  # a strap or a bit of something else does not run into the new part
    main = main if main.sum() > 40 and not all_colours else known
    soft = pic_key.fill(rgb, main)
    for _ in range(3):
        soft = np.where(main[..., None], rgb, pic_key.blur(soft, max(2, min(rgb.shape[:2]) // 30)))
    if not all_colours:                                             # farther in, more and more the middle tone: a dark rim is not smeared over all of it
        away = np.clip(1 - 2.2 * pic_key.blur(main.astype(np.float32), max(2, min(rgb.shape[:2]) // 12)), 0, 0.7)[..., None]
        soft = soft * (1 - away) + np.median(rgb[main], 0) * away
    inner = pic_key.grow(known, -4)
    grain = 1.5 * float(np.median(np.abs((rgb - pic_key.blur(rgb, 2))[inner]))) if inner.any() else 0.0
    noise = pic_key.blur(np.random.default_rng(1).normal(0, 1, rgb.shape[:2]).astype(np.float32), 1) * grain * 4
    out, new = rgba.copy(), wanted & ~known
    out[new, :3] = np.clip(soft + noise[..., None], 0, 255)[new]
    out[new, 3] = 255
    return out


def split(image, joints, order=None, name="hero", far=False):
    order = order or {}
    keyed = pic_key.clear_key(image)
    alpha, j = keyed.rgba[..., 3], {k: v for k, v in joints.items() if isinstance(v, list) and len(v) == 2}
    lost = [n for n in NEEDED if n not in j]
    if lost:
        raise ValueError("these points are missing: " + " ".join(lost))
    if joints.get("faces") == "left":
        keyed.rgba, alpha = keyed.rgba[:, ::-1], alpha[:, ::-1]
        j = {k: [alpha.shape[1] - v[0], v[1]] for k, v in j.items()}
    problems = ground_problems(keyed, order.get("key", "pink"))
    dist = lambda a, b: math.dist(j[a], j[b])
    tall = dist("crown", "neck") + dist("neck", "hip") + math.dist(j.get("hip_n", j["hip"]), j["knee_n"]) + dist("knee_n", "ankle_n") * 1.25
    stout = girth(bones_of(j, tall), alpha)
    bones, guessed, strips = bones_of(j, tall, stout), {}, {}
    soft, blocked, waiting, chain = pic_key.blur(keyed.rgba[..., :3].astype(np.float32), 1), np.zeros(alpha.shape, bool), np.zeros(alpha.shape, bool), None
    for b in bones:
        if b.group != chain:                                        # its own limb does not hide a bone, what came before does
            blocked, waiting, chain = blocked | waiting, np.zeros(alpha.shape, bool), b.group
        b.measure(alpha, soft, blocked)
        box, xx, yy = b.box(alpha.shape)
        waiting[box] |= b.q(xx, yy)[0] < 1
    own, shapes = _owners(bones, alpha), {}
    for i, b in enumerate(bones):
        if b.name.endswith("_f") and not far:
            continue
        mine = own == i + 1
        ys, xs = np.nonzero(mine)
        if len(ys):                                                 # room for what lies farther out than its shape: locks, a hem
            b.wide = np.maximum(b.wide, 1)
            lo, hi = np.array([xs.min(), ys.min()]), np.array([xs.max(), ys.max()])
        whole, _, _ = b.box(alpha.shape)
        box = np.s_[min(whole[0].start, lo[1] - 8 if len(ys) else 9 ** 9):max(whole[0].stop, hi[1] + 9 if len(ys) else 0), min(whole[1].start, lo[0] - 8 if len(ys) else 9 ** 9):max(whole[1].stop, hi[0] + 9 if len(ys) else 0)]
        box = np.s_[max(box[0].start, 0):box[0].stop, max(box[1].start, 0):box[1].stop]
        yy, xx = np.mgrid[box[0].start:min(box[0].stop, alpha.shape[0]), box[1].start:min(box[1].stop, alpha.shape[1])]
        (q, inside), mine, here, a = b.q(xx, yy), mine[box], own[box], alpha[box]
        rounds = q <= 1                                             # its whole shape with both round ends, also where another piece lies in front
        if b.name == "trunk":
            rounds &= (xx - b.b[0]) * b.u[0] + (yy - b.b[1]) * b.u[1] < b.long * 0.05
        if b.name == "head":
            rounds &= np.hypot(xx - b.a[0], yy - b.a[1]) < b.wide[:, 0].mean()
        group = np.isin(here, [k + 1 for k, o in enumerate(bones) if o.group == b.group])
        front = np.isin(here, [k + 1 for k in range(i) if bones[k].group != b.group])
        known = (mine | rounds & group & (b.name != "head")) & (a > 200) & ~pic_key.grow(front, 3)
        wanted = mine | rounds & (front | group)
        if known.sum() < 60 or b.name.endswith("_f") and known.sum() < 0.6 * wanted.sum():
            if b.name in pic_body.BODY:
                problems.append("%s: hardly anything of it is to be seen. Ask for a picture with the limbs apart, or set the points better (hero.py points)." % b.name)
            continue
        rgba = _paint_hidden(keyed.rgba[box], known, wanted & (front | (a > 200)), b.name == "weapon")
        belongs = np.clip(pic_key.blur((mine | (here == 0)).astype(np.float32), 1) * 1.6 - 0.6, 0, 1) * mine      # soft where the cut goes through the hero
        rgba[..., 3] = np.uint8(rgba[..., 3] * np.maximum(belongs, np.where(rounds & wanted, np.clip(inside + 0.5, 0, 1), 0)))
        labels, bits = pic_key.parts(rgba[..., 3] > 60)
        small = [k + 1 for k, bit in enumerate(bits) if bit[4] < 0.05 * max(b[4] for b in bits)]                          # crumbs of a neighbour
        rgba[..., 3][pic_key.grow(np.isin(labels, small), 2) & ~np.isin(labels, [k + 1 for k in range(len(bits)) if k + 1 not in small])] = 0
        solid = rgba[..., 3] > 127
        guessed[b.name], strips[b.name] = float((solid & wanted & ~known & (front | (a < 128))).sum() / max(solid.sum(), 1)), pic_doubt.sliver(rgba)
        problems += _put(shapes, b, rgba, np.array([box[1].start, box[0].start]), j)
    strange = {bones[i].name: v for i, v in pic_doubt.foreign(soft, own, bones).items() if bones[i].name in shapes}
    told, notes = pic_doubt.judge(guessed, strange, strips, stout > 1)
    pack = pic_pack.make(shapes, name, "split", order.get("heads", 6.0), problems + told)
    pack["notes"] = pack.get("notes", []) + notes
    pack["ground"] = keyed.key
    for n in shapes:                                                # a cloth hangs where it hung in the picture
        e, base = pack["pieces"][n], {"head": "neck", "trunk": "hip"}
        if "at" in e and n + "_from" in j:
            e["at"] = [round(j[n + "_from"][k] - j[base[e["hangs"]]][k], 1) for k in (0, 1)]
    return pack


def _put(shapes, b, rgba, corner, j):
    """Turns a piece upright and takes its joints from the points."""
    start, end = b.a - corner, b.b - corner
    if b.name == "weapon":
        start = np.array(j["grip"]) - corner
    if b.name[:4] == "foot":
        start = np.array(j["ankle" + ("_f" if b.name.endswith("_f") else "_n")]) - corner
    way, up = end - start, b.name in ("trunk", "weapon")
    degrees = 0.0
    if b.name not in ("head",) and b.name[:4] != "foot":
        degrees = math.degrees(math.atan2(way[0], way[1])) if not up else -math.degrees(math.atan2(way[0], -way[1]))
    if abs(degrees) > 1:
        rgba, (start, end) = pic_key.turned(rgba, degrees, [start, end])
    s = Shape(rgba, b.name, upright=False) if (rgba[..., 3] > 127).sum() > 60 else None
    if s is None:
        return ["%s: nothing was found at its points. Look at them: hero.py points" % b.name]
    s.start, s.end = [float(v) for v in start], None if b.name[:4] in ("head", "foot") else [float(v) for v in end]
    shapes[b.name] = s
    return []


# --- to read places off -------------------------------------------------------------------------------------------------------------------
def guess(image):
    """Points by the rules of the body, from the outline of the hero. Only a start: each one must be looked at."""
    a = pic_key.clear_key(image).rgba[..., 3] > 128
    ys, xs = np.nonzero(a)
    top, foot = float(ys.min()), float(ys.max())
    h = foot - top
    up = xs[ys < top + h * 0.12]
    cx = float(np.median(up)) if len(up) else float(np.median(xs))
    at = lambda x, y: [round(cx + x * h), round(top + y * h)]
    return {"faces": "right", "crown": at(0, 0), "neck": at(-0.01, 0.19), "hip": at(-0.02, 0.47), "shoulder_n": at(-0.03, 0.23), "elbow_n": at(-0.08, 0.37), "wrist_n": at(-0.06, 0.50),
            "shoulder_f": at(0.02, 0.23), "elbow_f": at(0.08, 0.36), "wrist_f": at(0.16, 0.46), "hip_n": at(-0.03, 0.48), "knee_n": at(-0.09, 0.71), "ankle_n": at(-0.15, 0.93),
            "hip_f": at(0.0, 0.48), "knee_f": at(0.08, 0.71), "ankle_f": at(0.11, 0.93)}


def grid(image, joints=None, zoom=None):
    """The picture with lines and numbers in px of the picture; zoom: [x, y] shows the place round it four times as large."""
    im = image.convert("RGB")
    x0, y0, x1, y1 = 0, 0, *im.size
    if zoom:
        r = max(im.size) // 9
        x0, y0, x1, y1 = max(int(zoom[0]) - r, 0), max(int(zoom[1]) - r, 0), min(int(zoom[0]) + r, im.width), min(int(zoom[1]) + r, im.height)
    k = 1400 / max(x1 - x0, y1 - y0)
    out = im.crop((x0, y0, x1, y1)).resize((round((x1 - x0) * k), round((y1 - y0) * k)), Image.LANCZOS)
    d = ImageDraw.Draw(out, "RGBA")
    step = next(s for s in (5, 10, 20, 25, 50, 100, 200, 500) if s * k >= 62)
    for axis, (lo, hi) in enumerate(((x0, x1), (y0, y1))):
        for v in range(-(-lo // step) * step, hi, step):
            p = (v - lo) * k
            line = [(p, 0), (p, out.height)] if axis == 0 else [(0, p), (out.width, p)]
            d.line(line, fill=(0, 0, 0, 150), width=1)
            d.line([(a + 1, b + 1) for a, b in line], fill=(255, 255, 255, 110), width=1)
    for vx in range(-(-x0 // step) * step, x1, step):               # numbers at every second crossing, so none must be counted
        for vy in range(-(-y0 // step) * step, y1, step):
            if (vx + vy) // step % 2 == 0:
                p = ((vx - x0) * k + 3, (vy - y0) * k + 2)
                text = "%d,%d" % (vx, vy)
                d.rectangle([p[0] - 1, p[1], p[0] + 6 * len(text) + 1, p[1] + 11], fill=(0, 0, 0, 140))
                d.text(p, text, fill=(255, 255, 160, 255))
    spot = {n: ((v[0] - x0) * k, (v[1] - y0) * k) for n, v in (joints or {}).items() if isinstance(v, list)}
    for s in ("_n", "_f"):
        colour = (255, 40, 40, 255) if s == "_n" else (40, 110, 255, 255)
        for chain in (("shoulder", "elbow", "wrist"), ("hip", "knee", "ankle")):
            have = [spot[n + s] for n in chain if n + s in spot]
            if len(have) > 1:
                d.line(have, fill=colour, width=3)
    for n, (x, y) in spot.items():
        d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(40, 110, 255, 255) if n.endswith("_f") else (255, 40, 40, 255), outline=(255, 255, 255, 255), width=2)
        d.rectangle([x + 9, y - 7, x + 13 + 6 * len(n), y + 6], fill=(0, 0, 0, 200))
        d.text((x + 11, y - 6), n, fill=(255, 255, 255, 255))
    return out

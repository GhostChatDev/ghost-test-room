"""How large each piece is next to the others. A hero keeps the body he was drawn with: stout, lanky, big hands. Only a clear fault is mended.

    problems, notes = same_scale(shapes, share, as_drawn)      share: pic_body.shares(heads, build), what a usual body of this kind has
    fit(shapes, name, share, height, old)                      one piece from a picture of its own, in any scale, comes to the size of the old one

Three cases: all pieces drawn as large as their places (then the sizes say nothing, and the usual body is taken); one lone piece off (it is brought
back, and told); more than one off (that is his body: nothing is changed, and it is noted).
"""
import math

import numpy as np

import pic_body

LOOSE = {"head": 1.6, "hand": 1.6, "foot": 1.6, "trunk": 1.35}          # how far off the usual body a piece may be before it is odd; limbs 1.25
ASK = "ask for it again: \"in the same scale as the other pieces\""


def _measure(shapes, share):
    """(how tall he would be by each piece, the middle of these, how much wider each limb is at the joint than its partner)"""
    size = {n: s.length() / share[n] for n, s in shapes.items() if n in pic_body.BODY}
    tall = float(np.median([v for n, v in size.items() for _ in range(2 if n in pic_body.LIMBS + ["trunk"] else 1)])) if size else 0.0
    joint = {}
    for one, two in pic_body.JOINTS.values():
        if one in shapes and two in shapes:
            joint[one] = shapes[one].widths[1] / max(shapes[two].widths[0], 1)
            joint[two] = 1 / max(joint[one], 0.01)
    return size, tall, joint


def _odd(name, size, tall, joint):
    """How far off the usual size, when that is no part of a style: 1.4 = too big. None: fine. A limb is odd only when it is too wide at the joint as well."""
    off, wide = size[name] / tall, joint.get(name)
    most = LOOSE.get(name, 1.25)
    if 1 / most <= off <= most:
        return None
    if wide is None:
        return off
    return math.sqrt(off * wide) if (wide - 1) * (off - 1) > 0 and abs(math.log(wide)) > math.log(1.12) else None


def same_scale(shapes, share, as_drawn=False):
    size, tall, joint = _measure(shapes, share)
    off = {n: v / tall for n, v in size.items() if not 1 / LOOSE.get(n, 1.25) <= v / tall <= LOOSE.get(n, 1.25)}
    notes = ["sizes kept as drawn. Next to the usual body: %s. If he looks wrong in raw/sheet.png, set one: hero.py joint <pack> %s.size=%.2f"
             % (", ".join("%s %.1f" % (n, k) for n, k in off.items()), min(off, key=lambda n: -abs(math.log(off[n]))), 1 / off[min(off, key=lambda n: -abs(math.log(off[n])))])] if off else []
    if as_drawn or len(size) < 5:
        return [], notes
    spans = [math.log(max(np.ptp(np.nonzero(shapes[n].mask()), axis=1))) for n in size]
    if np.std(spans) < 0.16:
        for n in size:
            shapes[n].scale(tall / size[n])
        return ["picture: all pieces are drawn equally large, a hand like a leg. I took the sizes of a usual body. Ask: \"all pieces in the same scale, the hand much smaller than the trunk\"; "
                "or set sizes: hero.py joint <pack> hand.size=1.2. If he is meant so: cut again with --as-drawn."], []
    odd = {n: k for n in size for k in [_odd(n, size, tall, joint)] if k}
    if len(odd) == 1 and (len(off) == 1 or next(iter(odd)) in joint):          # the others are usual, or the joint proves it
        (n, k), = odd.items()
        shapes[n].scale(1 / k)
        said = "came %.2f times too big for this body; I made it smaller" % k if k > 1 else "came too small, %.2f of its size; I blew it up, so it is soft" % k
        return ["%s: %s. Look at raw/sheet.png: if it fits, take it with --ok %s; if he should have it as it was drawn, cut again with --as-drawn; else %s." % (n, said, n, ASK)], []
    return ["%s: at the joint it is %.2f times as wide as the piece it belongs to, that is another scale. I left it as drawn: %s, or set it: hero.py joint <pack> %s.size=%.2f." % (n, joint[n], ASK, n, 1 / k)
            for n, k in odd.items() if n in joint], notes


def fit(shapes, name, share, height, old=None):
    """A single picture has any scale: the piece gets the size of the one it replaces, a new one that of a usual body."""
    shape = shapes[name]
    if old is not None:
        return shape.scale(old.length() / shape.length())
    k = shape.length() / (share.get(name, pic_body.kind(name)["size"]) * height)
    wide = _measure(shapes, share)[2].get(name)
    shape.scale(1 / (math.sqrt(k * wide) if wide and 0.6 < k / wide < 1.7 else k))

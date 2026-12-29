"""Bones for a dressed figure in its rest pose, and which of them carry each piece. The angles come from the drawn moves (kit/draw/tools/bones.gd), so that he moves just as the game was tuned.
Here x is ahead and -y is his right side, as in ../figure/motion.py; the wardrobe looks to -y."""
from wardrobe import V                                       # first: it knows where ../figure is
import motion, numpy as np

motion.M = 0.0235                                            # metres for one px of the drawn hero: the longer legs of these figures
motion.CHAINS.update(tails=3, cape=3, mane=4, sash=4)
HERE = lambda p: np.stack([-V(p)[..., 1], V(p)[..., 0], V(p)[..., 2]], -1)
HELD = ('hardblade', 'hardguard', 'hardknob', 'stick', 'hardgun', 'hardbig', 'hardcross', 'hardpommel', 'hardhead', 'hardface', 'hardring', 'hardtip', 'hardscythe', 'hardsocket')
BOOT = ('boot', 'sole', 'cuff', 'strap', 'hardbuckle', 'hardgreave', 'hardsabaton')


def joints(f):
    j = {'pelvis': [0, 0, 0.99], 'neck': [-0.012, 0, 1.56], 'head': f.HC + V([0, 0.030, -0.055]), 'crown': f.HC + V([0, 0, 0.15])}; j = {k: (HERE(v) if k in ('head', 'crown') else V(v, float)) for k, v in j.items()}
    for k, s in (('R', 'n'), ('L', 'f')): j |= {n + '_' + s: HERE(f.J[m + k]) for n, m in (('shoulder', 'sh'), ('elbow', 'el'), ('wrist', 'wr'), ('fist', 'fi'), ('hip', 'hi'), ('knee', 'kn'), ('ankle', 'an'), ('toe', 'to'))}
    return j


def bones(j):
    b = motion.rest(j)
    for name, at, long in (('tails', [-0.10, 0, 1.08], 0.29), ('cape', [-0.13, 0, 1.50], 0.43), ('mane', [-0.13, 0, 1.70], 0.18), ('sash', [-0.14, 0, 1.60], 0.18)):
        for i in range(motion.CHAINS[name]): b[f'{name}_{i}'] = [V(at) - [0, 0, long * i], V(at) - [0, 0, long * (i + 1)]]
    return b


def carried(name):
    """-> (the bones that may move this piece, how softly it goes over from one to the next)"""
    if name.startswith(HELD): return ['weapon'], 0.05
    chain = lambda n: [f'{n}_{i}' for i in range(motion.CHAINS[n])]; both = lambda n: [n + '_n', n + '_f']; side = {'R': 'n', 'L': 'f'}
    for p in BOOT:
        if name.startswith(p) and name[len(p):len(p) + 1] in side: s = side[name[len(p)]]; return (['foot_' + s] if p in ('sole', 'hardsabaton') else ['shin_' + s, 'foot_' + s] if p == 'boot' else ['shin_' + s]), 0.05
    for p, on, soft in (('hardknee', ['shin_'], 0.05), ('hardshoulder', ['upper_', 'trunk'], 0.16), ('hardspike', ['upper_', 'trunk'], 0.16), ('hardarm', ['lower_'], 0.05), ('bandage', ['lower_'], 0.05), ('arm', ['upper_', 'lower_'], 0.05), ('finger', ['hand_'], 0.05), ('hand', ['hand_', 'lower_'], 0.030), ('wrap', ['lower_', 'hand_'], 0.05), ('cuff_', ['lower_'], 0.05)):
        rest = name[len(p):].lstrip('_t')
        if name.startswith(p) and rest[:1] in side: return [o + side[rest[0]] if o.endswith('_') else o for o in on], soft
    for p, on, soft in (('trousers', ['trunk'] + both('thigh') + both('shin'), 0.06), ('coat', ['trunk'] + both('upper') + both('lower'), 0.05), ('shirt', ['trunk'] + both('upper'), 0.05), ('tails', ['trunk'] + chain('tails') + both('thigh'), 0.16), ('tabard', ['trunk'] + both('thigh'), 0.16), ('cape', ['trunk'] + chain('cape'), 0.14), ('mantle', ['trunk'] + both('upper'), 0.10),
                        ('fur', ['trunk'] + both('upper'), 0.10), ('hood', ['head', 'trunk'], 0.05), ('neck', ['trunk', 'head'], 0.06), ('waist', ['trunk'] + both('thigh'), 0.16), ('ribbon', chain('sash'), 0.10), ('sash', ['trunk'], 0.05), ('longhair', ['head'] + chain('mane'), 0.09)):
        if name.startswith(p): return on, soft
    return (['head'], 0.05) if name.startswith(('face', 'ears', 'hair', 'scalp', 'hat', 'mask', 'pony')) else (['trunk'], 0.05)


def said(step, last=None):
    """The angles of one drawn step, with those that only our people have."""
    s = dict(step); lie = lambda n, i, other: s.get(f'{n}_{i}', [0, 0, other])[2]; t = [lie('tails', i, None) for i in range(2)]
    if t[0] is None: t = [s['trunk'][2] * -0.3 + 8] * 2
    t = [max(-25.0, min(78.0 - 10 * i, q if q is not None else t[0])) for i, q in enumerate(t)]      # a heavy coat does not stand up
    for i in range(3): s[f'tails_{i}'] = [0, 0, t[min(i, 1)]]
    a = [lie('sash', i, None) for i in range(4)]; a = [q for q in a if q is not None] or [t[0]]
    for i in range(4): s[f'sash_{i}'] = [0, 0, a[min(i, len(a) - 1)]]; s.setdefault(f'mane_{i}', [0, 0, (a[min(i, len(a) - 1)] * 0.5 + t[0] * 0.5)])
    lean = s['trunk'][2]                                     # what hangs down his back lies on it when he bends forward
    for i in range(3): s[f'cape_{i}'] = [0, 0, max(t[min(i, 1)] * 0.75 + a[min(i, len(a) - 1)] * 0.15, min(lean, 90) + 4 - 9 * i)]
    for i in range(4): s[f'mane_{i}'] = [0, 0, max(s[f'mane_{i}'][2], min(lean, 90) + 12 - 8 * i)]
    return s


def thinned(said, gap=2):
    """Thirty pictures in a second: of two that stand less than `gap` steps apart the later one goes, but never the first of a phase, nor the last. What stays is shown longer."""
    out = {}
    for clip, phases in said['clips'].items():
        for phase, steps in phases.items():
            when, long, keep = said['sheet']['times'][clip][phase], said['sheet']['steps'][clip][phase], []
            for i in range(len(steps)):
                at = round(when[i] * long + 0.49)
                if not keep or at - keep[-1][1] >= gap or i == len(steps) - 1 and phase != 'loop': keep.append((i, at))
            out[clip, phase] = [i for i, _ in keep]
    return out


class Moved:
    """The clay once, then for each pose where every point is."""
    facing = -20                                             # degrees the head turns to whoever looks on
    big = 1.12                                               # the head, a little: at this size a face has few dots

    def __init__(s, f):
        s.f, s.j = f, joints(f); s.b = bones(s.j); s.parts = []
        for name, p, faces, mat in f.parts:
            q = HERE(p); on, soft = carried('longhair' if name.startswith('hair') and (p[:, 2].min() < f.HC[2] - 0.24) else name)
            if on[0] == 'head' and 'trunk' not in on: q = (q - s.j['head']) * s.big + s.j['head']
            s.parts.append((name, q, faces, mat, on, motion.weights(q, on, s.b, soft)))
    def at(s, step):
        s.mats = motion.pose(said(step), s.j, s.b); s.mats['head'] = s.mats['head'] @ motion.about(s.j['head'], motion.turn([0, 0, 1], s.facing), s.j['head']); out = [[n, motion.bend(q, on, w, s.mats) if len(on) > 1 else (q @ s.mats[on[0]][:3, :3].T + s.mats[on[0]][:3, 3]), fc, m] for n, q, fc, m, on, w in s.parts]; out = [[n, np.maximum(q, [-9, -9, 0.004]) if n.startswith(('tails', 'cape', 'ribbon', 'waist', 'tabard', 'hair')) else q, fc, m] for n, q, fc, m in out]; return out
    def spot(s, bone, p): return (s.mats[bone] @ np.append(p, 1.0))[:3]

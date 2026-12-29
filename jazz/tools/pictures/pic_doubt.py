"""What a cut out of one whole picture (way B) cannot know, in numbers: it must be told, not hidden behind clean edges.

    foreign(colours, own, bones)    {number of the bone: share of its pixels that have the colours of a neighbour, not its own}
    sliver(rgba)                    share of a piece that hangs on it as one thin strip
    judge(guessed, strange, strips, stout)      (problems, notes) in plain words; guessed, strange, strips: {piece: share}
"""
import numpy as np

import pic_key

MANY = 0.35                                 # so much of a stout hero may be guessed; the usual body is known better
USUAL = 0.60
WIDE = ("cape", "hair", "beard", "plume", "ears")                    # no shape is known for these


def _tones(colours):
    """The main colours in a list of pixels."""
    _, inv, count = np.unique((colours // 24).astype(int), axis=0, return_inverse=True, return_counts=True)
    inv = np.ravel(inv)
    return np.array([colours[inv == k].mean(0) for k in np.nonzero(count > 0.015 * len(colours))[0]]).reshape(-1, 3)


def _away(colours, tones):
    return np.sqrt(((colours[:, None] - tones[None]) ** 2).sum(-1)).min(1) if len(tones) else np.full(len(colours), 999.0)


def foreign(colours, own, bones):
    core, out = {}, {}
    for i, b in enumerate(bones):
        ys, xs = np.nonzero(own == i + 1)
        if len(ys) > 50:
            near = b.q(xs, ys)[0] < 0.6                             # what lies near the bone is surely his
            core[i] = _tones(colours[ys[near], xs[near]])
    for i in core:
        c = colours[pic_key.grow(own == i + 1, -2)][::3]
        others = [_away(c, core[k]) for k in core if bones[k].group != bones[i].group]
        if len(c) and others:
            out[i] = float(((_away(c, core[i]) > 45) & (np.min(others, 0) < 22)).mean())
    return out


def sliver(rgba):
    mask = np.pad(rgba[..., 3] > 127, 4)
    r = max(2, round(0.06 * min(rgba.shape[:2])))
    mask = np.pad(mask, r)
    strips = pic_key.parts(mask & ~pic_key.grow(pic_key.grow(mask, -r), r + 1))[1]
    return max([b[4] for b in strips] + [0]) / max(mask.sum(), 1)


def judge(guessed, strange, strips, stout):
    problems, much = [], {n: s for n, s in guessed.items() if s > MANY}
    bad = {n: s for n, s in much.items() if s > USUAL or stout or n in WIDE}
    listed = lambda d: ", ".join("%s %.0f %%" % (n, 100 * d[n]) for n in sorted(d, key=d.get, reverse=True))
    if bad:
        problems.append("picture: too much of him is hidden in it, I had to guess: %s. Take way A with this picture as the reference: hero.py order --who \"...\" --have <picture>" % listed(bad))
    for n, s in strange.items():
        if s > 0.25 and n != "weapon":
            problems.append("%s: %.0f %% of it is cut from its neighbours. Set its points better (hero.py points); if it stays, ask for it alone: hero.py order --again %s" % (n, 100 * s, n))
    for n, s in strips.items():
        if s > 0.02 and n not in WIDE + ("weapon", "head", "tail", "scarf", "sash", "coat", "hat"):
            problems.append("%s: a thin strip hangs on it, the cut went wrong there. Set its points better (hero.py points); if it stays, ask for it alone: hero.py order --again %s" % (n, n))
    notes = [] if bad or not much else ["hidden in the picture and painted in by guess: %s. LOOK at these; one looks wrong: hero.py order --who \"...\" --have <picture> gives way A" % listed(much)]
    return problems, notes

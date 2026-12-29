"""What lies on a sheet and is no part of the hero: painted lines and frames between the pieces, letters, numbers. It is taken away, and named.

    drop_lines(rgba)                    clears lines that run through most of the picture; True when there were some. A piece that touches one stays whole
    letters(rgba, labels, boxes)        the numbers of the parts that are letters (labels and boxes of pic_key.parts)
    TOLD                                what to say about both
"""
import numpy as np

import pic_key

TOLD = {"lines": "there were lines or frames between the pieces; I took them away. Look whether a rest hangs on a piece. For the next picture ask: \"no lines, no frames, no grid\"",
        "letters": "there were letters or numbers on the picture; I took them away. Look whether a rest hangs on a piece. For the next picture ask: \"no text, no labels, no numbers\""}
UP = 5                          # px


def _lines(solid):
    """Marks the upright lines of a mask: narrow, and there in more than half of all rows."""
    high, wide = solid.shape
    thin, out = max(3, wide // 100), np.zeros(solid.shape, bool)
    full = np.pad(solid.mean(0) > 0.55, 1).astype(np.int8)
    for a, b in zip(np.nonzero(np.diff(full) == 1)[0], np.nonzero(np.diff(full) == -1)[0]):
        if b - a > thin:
            continue
        x0, x1 = max(a - 3, 0), min(b + 3, wide)
        beside = np.zeros(high, bool)                               # here a piece or another line goes through it
        for x in (x0 - 2, x1 + 1):
            beside |= solid[:, x] if 0 <= x < wide else False
        out[~beside, x0:x1] = True
    return out


def drop_lines(rgba):
    solid = rgba[..., 3] > 40
    lines = _lines(solid)
    lines |= _lines(solid.T).T
    if not lines.any():
        return False
    near = pic_key.grow(lines, 6)                                   # crossings are left over: small bits that only touch lines
    rgba[..., 3][lines] = 0
    labels, boxes = pic_key.parts(near & (rgba[..., 3] > 0))
    small = [i + 1 for i, b in enumerate(boxes) if max(b[2] - b[0], b[3] - b[1]) <= 18]
    whole, all_ = pic_key.parts(rgba[..., 3] > 0)
    tiny = [i + 1 for i, b in enumerate(all_) if max(b[2] - b[0], b[3] - b[1]) <= 18]
    rgba[..., 3][np.isin(labels, small) & np.isin(whole, tiny)] = 0
    return True


def letters(rgba, labels, boxes):
    """Small parts of one plain colour and about one height: three in a row are a word, five of them alone in their places are numbers."""
    high, wide = labels.shape
    small = np.zeros(len(boxes) + 1, bool)
    small[1:] = [b[3] - b[1] < 0.06 * high and b[2] - b[0] < 0.25 * wide for b in boxes]
    mask = small[labels]                                            # soft letters come in crumbs: what lies close over each other is one letter
    signs, places = pic_key.parts(pic_key._box(mask.astype(np.float32), UP, 0) > 0.5 / (2 * UP + 1))
    some, ids = [], {}
    for i, (x0, y0, x1, y1, _) in enumerate(places):
        own = mask[y0:y1, x0:x1] & (signs[y0:y1, x0:x1] == i + 1)
        px, h, w = rgba[y0:y1, x0:x1][own][:, :3].astype(np.float32), y1 - y0 - 2 * UP, x1 - x0
        ids[i], colour = set(np.unique(labels[y0:y1, x0:x1][own]).tolist()), np.median(px, 0)
        if 0.005 * high < h < 0.06 * high and w < 8 * h and np.median(np.abs(px - colour).max(1)) < 40:
            some.append((i, x0, (y0 + y1) / 2, x1, h, colour))
    some.sort(key=lambda s: s[1])
    alike = lambda a, b, k: 1 / k < a[4] / b[4] < k and np.abs(a[5] - b[5]).max() < 70
    rows = []
    for s in some:                                                  # from left to right: each letter goes on with the word that ends just before it
        word = next((w for w in rows if alike(s, w[-1], 1.8) and abs(s[2] - w[-1][2]) < 0.45 * max(s[4], w[-1][4]) and -0.3 * s[4] < s[1] - w[-1][3] < 0.9 * max(s[4], w[-1][4])), None)
        if word is None:
            rows.append([s])
        else:
            word.append(s)
    found = [s for w in rows if len(w) >= 3 or len(w) == 2 and w[-1][3] - w[0][1] > 2.2 * w[0][4] for s in w]
    for s in some:                                                  # numbers: one or two signs under each piece, all alike
        if len({(int(o[1] * 4 / wide), int(o[2] * 6 / high)) for o in some if alike(s, o, 1.25)}) >= 5:
            found.append(s)
    if len(found) < 3:
        return set()
    out, tall = {s[0] for s in found}, np.median([s[4] for s in found])
    for i, (x0, y0, x1, y1, _) in enumerate(places):                # dots and strokes beside them
        if max(y1 - y0 - 2 * UP, x1 - x0) < tall and min(abs((y0 + y1) / 2 - s[2]) + max(s[1] - x1, x0 - s[3], 0) for s in found) < 1.2 * tall:
            out.add(i)
    return {n - 1 for i in out for n in ids[i]}

"""The things of a place: from one picture on the ground colour, each with the line on which it stands, packed into sheets.

    found, told = split(rgba, names)        names: {"willow": "old willow", ...}, four across. found: {name: rgba of its own}; touching ones are cut apart at the thinnest place
    x, y = foot_of(rgba)                    where it stands: the middle of what touches the ground, a little above its lowest grass, so that it sinks in
    sheets, entries = packed(things)        things: {name: (rgba, foot, sway)}; entries as in place.json: "box" [x, y, wide, high] on the sheet, "foot" px from the corner of the box
"""
import numpy as np

import pic_key
import plc_order
import plc_seam

SIDE = 2048                                 # px, no sheet is larger
HERO = 240                                  # px, his height at 1080 lines
GAP = 4


def _way(cover, at, reach):
    """The line from top to bottom near x = at that crosses the least of the things: (x of each row, how many px of a thing it cuts)."""
    x0, x1 = max(0, int(at - reach)), min(cover.shape[1], int(at + reach))
    part = cover[:, x0:x1]
    off = np.abs(np.arange(x0, x1) - at) / reach
    line, _ = plc_seam.cheapest((part + 0.004 * off[None] + 1e-4).astype(np.float32))
    return line + x0, float(part[np.arange(len(line)), line].sum())


def split(rgba, names):
    names, told = list(names), []
    across = 4 if len(names) > 4 else max(1, len(names))
    down = (len(names) + across - 1) // across
    high, wide = rgba.shape[:2]
    cover = pic_key.grow(rgba[..., 3] > 60, 1).astype(np.float32)
    row, cell = np.zeros((high, wide), int), np.zeros((high, wide), int)
    ys, xs = np.arange(high)[:, None], np.arange(wide)[None]
    touch = {}
    for r in range(1, down):
        line, cut = _way(cover.T, high * r / down, high / down * 0.35)
        row += ys >= line[None]
        if cut > 3:
            touch["row %d and row %d" % (r, r + 1)] = cut
    for r in range(down):
        own = cover * (row == r)
        for c in range(1, across):
            line, cut = _way(own, wide * c / across, wide / across * 0.38)
            cell += (xs >= line[:, None]) & (row == r)
            pair = [names[r * across + i] if r * across + i < len(names) else "" for i in (c - 1, c)]
            if cut > 3 and all(pair):
                touch["%s and %s" % tuple(pair)] = cut
        for c in range(min(across, len(names) - r * across)):                  # a free field beside a full one: the line went round both
            free = [i for i in (c - 1, c + 1) if 0 <= i < min(across, len(names) - r * across)] if (own * (cell == c)).sum() < 0.03 * own.sum() / across else []
            both = max(free, key=lambda i: (own * (cell == i)).any(0).sum(), default=None)
            cols = np.nonzero((own * (cell == both)).any(0))[0] if both is not None else []
            if len(cols) > 0.06 * wide / across and abs((cols[0] + cols[-1]) / 2 - max(c, both) * wide / across) < 0.28 * wide / across:      # it stands on the border of both fields
                line, cut = _way(own * (cell == both), (cols[0] + cols[-1]) / 2, (cols[-1] - cols[0]) * 0.36)
                hers = (row == r) & (cell == both) & ((xs < line[:, None]) if c < both else (xs >= line[:, None]))
                cell[hers] = c
                touch["%s and %s" % (names[r * across + min(c, both)], names[r * across + max(c, both)])] = cut
    told += [(1, "%s touch each other; I cut them apart where they are thinnest (%d px). LOOK at them in look.jpg. Ask: \"a wide gap between all things\"" % (k, v)) for k, v in touch.items()]
    found = {}
    for i, name in enumerate(names):
        mine = np.where((row * across + cell) == i, rgba[..., 3], 0)
        inside = mine > 40
        if inside.sum() < 0.002 * high * wide / len(names) * across:
            told.append((2, "%s is missing (row %d, column %d is empty). Ask: \"exactly %d things\"" % (name, i // across + 1, i % across + 1, len(names))))
            continue
        rows, cols = np.nonzero(inside.any(1))[0], np.nonzero(inside.any(0))[0]
        if cols[0] <= 1 or cols[-1] >= wide - 2 or rows[0] <= 1 or rows[-1] >= high - 2:
            told.append((1, "%s is cut off by the border of the picture. Ask: \"each thing whole, away from the border\"" % name))
        y0, y1, x0, x1 = max(rows[0] - 2, 0), rows[-1] + 3, max(cols[0] - 2, 0), cols[-1] + 3
        found[name] = pic_key.bleed(np.dstack([rgba[y0:y1, x0:x1, :3], mine[y0:y1, x0:x1]]))
    return found, told


def foot_of(rgba):
    there = rgba[..., 3] > 128
    wide = there.sum(1)
    high = len(wide)
    low = int(np.nonzero(wide)[0][-1]) if wide.any() else high - 1
    slab = wide[max(0, low - max(3, high // 12)): low + 1]
    stands = max(0, low - max(3, high // 12)) + int(np.nonzero(slab >= 0.45 * slab.max())[0][-1])          # the lowest row that is not only a few tips
    y = stands - max(1, round(high * 0.012))
    cols = np.nonzero(there[max(0, y - max(3, high // 20)): y + 1])[1]
    return [round(float(np.median(cols)), 1) if len(cols) else rgba.shape[1] / 2, int(y)]


def sized(rgba, tall):
    """As tall as it should be beside the hero; blown up by no more than a third, so that the strokes stay strokes. (rgba, how much is still missing)"""
    want = tall * HERO * plc_order.VIEW[1] / 1080
    k = want / rgba.shape[0]
    use = float(np.clip(k, 0.2, 1.33))
    use = min(use, (SIDE - 2 * GAP) / max(rgba.shape[:2]))
    return (rgba if abs(use - 1) < 0.02 else pic_key.resized(rgba, use)), k / use


def packed(things, side=SIDE):
    """Rows from the tallest to the smallest; a sheet is as small as it can be."""
    order = sorted(things, key=lambda n: -things[n][0].shape[0])
    places, x, y, row, sheet = {}, GAP, GAP, 0, 0
    for n in order:
        h, w = things[n][0].shape[:2]
        if x + w + GAP > side:
            x, y, row = GAP, y + row + GAP, 0
        if y + h + GAP > side:
            x, y, row, sheet = GAP, GAP, 0, sheet + 1
        places[n] = (sheet, x, y)
        x, row = x + w + GAP, max(row, h)
    sheets, entries = [], []
    for s in range(sheet + 1):
        mine = [n for n in order if places[n][0] == s]
        size = [max(places[n][i] + things[n][0].shape[2 - i] for n in mine) + GAP for i in (1, 2)]
        im = np.zeros((size[1], size[0], 4), np.uint8)
        for n in mine:
            _, x, y = places[n]
            h, w = things[n][0].shape[:2]
            im[y:y + h, x:x + w] = things[n][0]
        sheets.append(im)
    for n in things:
        rgba, foot, sway = things[n]
        s, x, y = places[n]
        entries.append({"id": n, "file": "props_%d.png" % s, "box": [x, y, rgba.shape[1], rgba.shape[0]], "foot": foot, "sway": sway})
    return sheets, entries

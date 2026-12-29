"""Way A: one picture with the pieces of a hero in a grid -> a pack.

    pack = cut(image, order)       order: the facts from the order command (pic_order.order), or {} for the usual 12 pieces; as_drawn=True: no size is changed
    shape, problems = one(image, name, order)       a picture of one single piece

A piece is known by the place it lies in and by its shape together, so a piece that slipped or changed places is still found.
"""
import math

import numpy as np

import pic_body
import pic_key
import pic_litter
import pic_order
import pic_pack
import pic_size
from pic_shape import Shape, looks_left, rows

SEEN = 90           # alpha from which a pixel counts as part of a piece
LEFT = 2.4          # what it costs to leave a part or a place over, against the cost of a bad match


def _parts(keyed):
    """The parts on the picture without lines and letters: (labels, boxes, what was taken away)."""
    told = ["lines"] if pic_litter.drop_lines(keyed.rgba) else []
    labels, boxes = pic_key.parts(keyed.rgba[..., 3] >= SEEN)
    words = pic_litter.letters(keyed.rgba, labels, boxes)
    if words:
        gone = np.isin(labels, [i + 1 for i in words])
        keyed.rgba[..., 3][pic_key.grow(gone, 4) & ((labels == 0) | gone)] = 0
        labels, boxes = pic_key.parts(keyed.rgba[..., 3] >= SEEN)
        told.append("letters")
    return labels, boxes, [pic_litter.TOLD[w] for w in told]


def _join(labels, boxes, near):
    """Small bits go to the nearest big part. Answers ([[ids] of each big part], bits that lie alone)."""
    sizes = sorted((b[4] for b in boxes), reverse=True)
    middle = np.median(sizes[:12]) if sizes else 0
    big = [i for i, b in enumerate(boxes) if b[4] > max(middle * 0.05, 30)]
    groups, alone = {i: [i] for i in big}, 0
    for i, b in enumerate(boxes):
        if i in groups or b[4] < 4:
            continue
        gap = lambda c: math.hypot(max(b[0] - c[2], c[0] - b[2], 0), max(b[1] - c[3], c[1] - b[3], 0))
        best = min(big, key=lambda j: gap(boxes[j]), default=None)
        if best is not None and gap(boxes[best]) < near:
            groups[best].append(i)
        else:
            alone += b[4] > 12
    return list(groups.values()), alone


def _assign(parts_, cells, share, w, h):
    """Which part is which piece: the cheapest answer over all (place in the grid and shape). {cell: part}"""
    cw, ch = w / pic_body.COLUMNS, h / pic_body.ROWS
    named = [i for i, n in enumerate(cells) if n]
    near = [min(named, key=lambda i: math.hypot((p["x"] / cw - i % 4 - 0.5), (p["y"] / ch - i // 4 - 0.5))) for p in parts_]
    tall = float(np.median([p["long"] / pic_body.whole_length(cells[i], share) for p, i in zip(parts_, near)] or [h / 2]))

    def cost(p, i):
        fact = pic_body.kind(cells[i])
        away = math.hypot(p["x"] / cw - i % 4 - 0.5, p["y"] / ch - i // 4 - 0.5)
        lies = -1 if cells[i] in ("foot", "belt", "hat") else 1                          # wider than high, or higher than wide
        looks = 1.0 * abs(math.log(p["slim"]) * (1 if p["high"] else -1) - math.log(fact["long"]) * lies) + 0.8 * abs(math.log(p["long"] / tall / pic_body.whole_length(cells[i], share)))
        return min(2.2 * away * away, 0.5) + min(looks, 3.0)

    best = {0: (0.0, ())}                                       # over the parts one by one: used cells -> (cost, choice)
    for p in parts_:
        price, new = {i: cost(p, i) for i in named}, {}
        for used, (total, choice) in best.items():
            for i in named + [None]:
                bit = 0 if i is None else 1 << i
                if used & bit:
                    continue
                one = (total + (LEFT if i is None else price[i]), choice + (i,))
                if used | bit not in new or one[0] < new[used | bit][0]:
                    new[used | bit] = one
        best = new
    left = lambda used: sum(1 for i in named if not used >> i & 1)
    _, choice = min(best.items(), key=lambda kv: kv[1][0] + LEFT * left(kv[0]))[1]
    return {i: j for j, i in enumerate(choice) if i is not None}


def take(rgba, labels, ids, box, room=6):
    """The piece alone: its own pixels with their soft rim, nothing of a neighbour."""
    h, w = labels.shape
    x0, y0, x1, y1 = max(box[0] - room, 0), max(box[1] - room, 0), min(box[2] + room, w), min(box[3] + room, h)
    here = labels[y0:y1, x0:x1]
    own = np.isin(here, [i + 1 for i in ids])
    others = (here > 0) & ~own
    keep = pic_key.grow(own, 4) & ~pic_key.grow(others, 2) | own
    out = rgba[y0:y1, x0:x1].copy()
    out[..., 3][~keep] = 0
    return np.pad(out, ((room, room), (room, room), (0, 0)))


def _solid(rgba, name, problems):
    """A piece that came half clear, because the ground shines through it or its paint is pink: made solid, so that it can be measured at all."""
    seen = rgba[..., 3] >= SEEN
    if np.median(rgba[..., 3][seen]) < 215:
        problems.append("%s: the ground shines through it, or its colour is that of the ground. Ask: \"solid, no pink, purple or magenta anywhere on the character\"." % name)
        rgba[..., 3] = np.where(seen, 255, rgba[..., 3])
    return rgba


def _box(boxes, ids):
    b = np.array([boxes[i] for i in ids])
    return [int(b[:, 0].min()), int(b[:, 1].min()), int(b[:, 2].max()), int(b[:, 3].max()), int(b[:, 4].sum())]


def _ends_flat(mask, box, w, h):
    """The side on which a piece is cut off straight, by the border of the picture or of its cell; or None."""
    x0, y0, x1, y1 = box[:4]
    part, n = mask[y0:y1, x0:x1], 2
    line = {"left": (x0, part[:, :n]), "right": (x1, part[:, -n:]), "top": (y0, part[:n].T), "bottom": (y1, part[-n:].T)}
    for side, (at, edge) in line.items():
        full, cell = (w, w / 4) if side in ("left", "right") else (h, h / 3)
        run = edge.any(1).sum()
        if (at <= 1 or at >= full - 1) and run > 3:
            return side, "the border of the picture"
        if abs(at / cell - round(at / cell)) * cell < full * 0.006 and edge.all(1).sum() > 0.4 * len(edge):
            return side, "the border of its cell"
    return None


def _over_the_border(box, i, empty, w, h):
    """The empty place beside place i into which a part reaches with a quarter of itself or more; or None."""
    x0, y0, x1, y1 = box[:4]
    for k in empty:
        over = min(x1, (k % 4 + 1) * w / 4) - max(x0, k % 4 * w / 4), min(y1, (k // 4 + 1) * h / 3) - max(y0, k // 4 * h / 3)
        beside = abs(k % 4 - i % 4) + abs(k // 4 - i // 4) == 1
        if beside and over[0] > 0 and over[1] > 0 and over[0] * over[1] > 0.25 * (x1 - x0) * (y1 - y0) and (over[0] < 0.9 * (x1 - x0) or over[1] < 0.9 * (y1 - y0)):
            return k
    return None


def cut(image, order=None, name="hero", as_drawn=False):
    order = order or {}
    cells, heads = order.get("cells") or pic_body.sheet(), order.get("heads", pic_body.BUILDS[order.get("build", "usual")]["heads"])
    keyed = pic_key.clear_key(image)
    h, w = keyed.rgba.shape[:2]
    labels, boxes, litter = _parts(keyed)
    groups, alone = _join(labels, boxes, h * 0.02)
    problems, share = ground_problems(keyed, order.get("key", "pink")), pic_body.shares(heads, order.get("build", "usual"))
    if not groups:
        problems.append("picture: there is nothing on it but the ground. Ask for the 12 pieces again.")
        return pic_pack.make({}, name, "pieces", heads, problems)
    parts_ = []
    for ids in groups:
        b = _box(boxes, ids)
        a, b2 = b[3] - b[1], b[2] - b[0]
        ys, left, right = rows(np.isin(labels[b[1]:b[3], b[0]:b[2]], [i + 1 for i in ids]))
        parts_.append({"ids": ids, "box": b, "x": (b[0] + b[2]) / 2, "y": (b[1] + b[3]) / 2, "long": max(a, b2), "high": a >= b2, "slim": max(a, b2) ** 2 / b[4] * 0.85})
    parts_.sort(key=lambda p: -p["box"][4])
    parts_, crowd = parts_[:16], len(parts_) > 16
    found = _assign(parts_, cells, share, w, h)
    # A bigger bit left over: it belongs to its neighbour when it lies close to it, else it is one too many.
    for j, p in enumerate(parts_):
        if j in found.values():
            continue
        gap = lambda q: math.hypot(max(p["box"][0] - q[2], q[0] - p["box"][2], 0), max(p["box"][1] - q[3], q[1] - p["box"][3], 0))
        i = min(found, key=lambda i: gap(parts_[found[i]]["box"]))
        host = parts_[found[i]]
        if gap(host["box"]) < h * 0.012 and p["box"][4] < host["box"][4] * 0.6:
            host["ids"] = host["ids"] + p["ids"]
            host["box"] = _box(boxes, host["ids"])
        else:
            twin = min(found, key=lambda i: abs(math.log(parts_[found[i]]["box"][4] / p["box"][4])) + abs(math.log(parts_[found[i]]["slim"] / p["slim"])) + (parts_[found[i]]["high"] != p["high"]))
            problems.append("%s: it seems to be there twice (the second one in row %d, column %d). Ask: \"exactly one piece in each place, nothing twice\"." % (cells[twin], p["y"] * 3 // h + 1, p["x"] * 4 // w + 1))
    if crowd or alone > 12:
        problems.append("picture: %d loose crumbs lie about. Ask: \"nothing else on the picture, no sparks, no letters\"." % max(alone, 13))
    missing, shapes, mask = [cells[i] for i in range(len(cells)) if cells[i] and i not in found], {}, labels > 0
    for i in sorted(found):
        two = _over_the_border(parts_[found[i]]["box"], i, [k for k, n in enumerate(cells) if n in missing], w, h)
        if two is not None:                                         # both are lost: one picture of two arms would spoil the sizes of all
            problems.append("%s: it touches %s, they came as one piece and I can use neither. Ask for the picture again: \"a wide gap between all pieces\"; or for both alone: hero.py order --again %s" % (cells[i], cells[two], cells[i]))
            missing = [n for n in missing if n != cells[two]] + [cells[two]]
            del found[i]
    for i in sorted(found):
        n, p = cells[i], parts_[found[i]]
        b = p["box"]
        if missing and max((b[2] - b[0]) / (w / 4), (b[3] - b[1]) / (h / 3)) > 1.25:
            problems.append("%s: it touches %s, they came as one piece. Ask: \"a wide gap between all pieces\"." % (n, " or ".join(missing)))
        off = _ends_flat(mask, b, w, h)
        if off:
            problems.append("%s: cut off at the %s by %s. Ask: \"every piece whole, with empty space around it\"." % (n, *off))
        shapes[n] = Shape(_solid(take(keyed.rgba, labels, p["ids"], b), n, problems), n)
        problems += shape_problems(shapes[n], order)
    if "head" in shapes and "hand" in shapes and looks_left(shapes["head"], shapes["hand"]):
        if "foot" in shapes and shapes["foot"].mirrored:                        # the whole sheet looks left: turn all of it
            problems = [p for p in problems if not p.startswith("foot: it faces left")]
            problems.append("picture: the hero faces left; I turned all pieces round. If the light may come from the right, take it with --ok picture, else ask: \"facing RIGHT\".")
            for n, s in shapes.items():
                if n != "foot" and s.on != "weapon":
                    s.mirror()
        else:
            shapes["head"].mirror()
            problems.append("head: it faces left; I turned it round, so its light comes from the wrong side. Ask: \"the face looks to the RIGHT\".")
    problems += ["%s: it is missing. Ask for it alone: hero.py order --again %s" % (n, n) for n in missing]
    told, notes = pic_size.same_scale(shapes, share, as_drawn)
    problems += told
    pack = pic_pack.make(shapes, name, "pieces", heads, problems)
    place = lambda p: int(p["y"] * 3 // h) * 4 + int(p["x"] * 4 // w)
    pack.update(ground=keyed.key, build=order.get("build", "usual"))
    pack["notes"] = litter + notes + ["%s: found by its shape in row %d, column %d, where it was not ordered" % (cells[i], place(parts_[j]) // 4 + 1, place(parts_[j]) % 4 + 1)
                     for i, j in sorted(found.items()) if place(parts_[j]) != i]
    return pack


def one(image, name, order=None):
    """A picture with one single piece: (Shape, problems)."""
    keyed = pic_key.clear_key(image)
    h, w = keyed.rgba.shape[:2]
    labels, boxes, _ = _parts(keyed)
    groups, _ = _join(labels, boxes, h * 0.04)
    problems = ground_problems(keyed, (order or {}).get("key", "pink"))
    if not groups:
        return None, ["%s: there is nothing on the picture but the ground. Ask again." % name]
    ids = max(groups, key=lambda g: _box(boxes, g)[4])
    b = _box(boxes, ids)
    if len([g for g in groups if _box(boxes, g)[4] > b[4] * 0.3]) > 1:
        problems.append("%s: there is more than one thing on the picture; I took the biggest. Ask: \"ONE single piece\"." % name)
    if min(b[0], b[1], w - b[2], h - b[3]) <= 1:
        problems.append("%s: cut off by the border of the picture. Ask: \"the whole piece, with empty space around it\"." % name)
    shape = Shape(_solid(take(keyed.rgba, labels, ids, b), name, problems), name)
    return shape, problems + shape_problems(shape, order or {})


# --- what only the raw picture can tell --------------------------------------------------------------------------------------------------
def ground_problems(keyed, key="pink"):
    n, out = keyed.notes, []
    colour = pic_order.KEYS[key][0]
    if keyed.key == "clear":
        return out
    if keyed.key == "other" or n["border"] < 0.9:
        out.append("ground: it is not one flat %s (here %s). Ask: \"one flat solid %s everywhere, no floor, no scenery\"." % (colour, n["ground"], colour))
    elif n["uneven"] > 34:
        out.append("ground: it is not flat, it changes by %d of 255. Edges can be wrong. Ask: \"one flat solid %s, no gradient, no light on it\"." % (n["uneven"], colour))
    elif n["shadow"] > 0.003:
        out.append("ground: there are shadows on it (%.1f %% of the picture); I took them away. Ask: \"no shadow, no glow\"." % (100 * n["shadow"]))
    return out


def shape_problems(shape, order):
    out, n = [], shape.name
    if shape.bend() > 0.12:
        out.append("%s: it is drawn bent (%.0f %% of its length to the side), it would bend a second time at its joint. Ask: \"straight like a sausage, hanging straight down\"." % (n, 100 * shape.bend()))
    if shape.mirrored:
        out.append("%s: it faces left; I turned it round, so its light comes from the wrong side. Ask: \"toes to the RIGHT\"." % n)
    if shape.upside:
        out.append("%s: it stood on its head; I turned it. If the grip is wrong in sheet.png, ask: \"grip at the bottom\"." % n)
    return out

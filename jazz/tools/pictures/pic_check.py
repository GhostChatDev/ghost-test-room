"""The eyes of a strict art director, by numbers. Each answer is one sentence: "piece: what is wrong. Ask: what to say to the picture maker."

    pack_problems(pack, ref)        a pack in memory (pic_pack.load); ref: the picture of the whole hero (RGBA, keyed) or None
    sheet_problems(picture, json)   a sheet for SprSheet: RGBA array and its JSON

It finds what numbers can find. Whether he is beautiful you see only in raw/sheet.png.
"""
import numpy as np

import pic_body
import pic_key

SMALL = 360                     # px: a painted hero lower than this looks soft on a screen of 1080 lines
LACE = ("weapon", "tail", "hair", "scarf", "sash", "cape", "hat", "belt", "head", "beard", "plume", "ears")       # these may have gaps and fringes


def _long(mask):
    """Length of the outline, px (each step between in and out counts)."""
    m = np.pad(mask, 1)
    return float((m[1:] != m[:-1]).sum() + (m[:, 1:] != m[:, :-1]).sum())


def _holes(mask):
    """Sizes of the gaps inside a mask."""
    gap = ~np.pad(mask, 1)
    return [b[4] for b in pic_key.parts(gap)[1][0:] if b[0] > 0 and b[1] > 0]


def edges(rgba):
    """(half-clear pixels for each px of outline, share of the inside that is see-through, how ragged: 1 = smooth)."""
    a = np.pad(rgba[..., 3], 12)
    mask = a >= 128
    if mask.sum() < 40:
        return 0.0, 0.0, 1.0
    line = _long(mask)
    half = ((a > 25) & (a < 230)).sum()
    inside = pic_key.grow(pic_key.grow(mask, 3), -8)
    n = max(2, int(min(rgba.shape[:2]) * 0.03))
    smooth = pic_key.blur(np.pad(mask, 3 * n).astype(np.float32), n) > 0.5
    return half / max(line, 1), float((a[inside] < 235).mean()) if inside.any() else 0.0, line / max(_long(smooth), 1)


def _axes(px):
    """Colours as brightness (halved) and two axes of hue."""
    px = px.astype(np.float32)
    return np.stack([px.mean(1) * 0.35, px[:, 0] - px[:, 1], px[:, 2] - px[:, 1]], 1)


def _tones(px, most=6):
    """The main colours: [(brightness halved, two colour axes), share]."""
    q = (px.astype(int) // 24) @ [121, 11, 1]
    ids, count = np.unique(q, return_counts=True)
    got = []
    for i in np.argsort(-count)[:80]:
        t = _axes(px[q == ids[i]].mean(0)[None])[0]
        near = next((g for g in got if np.linalg.norm(g[0] - t) < 26), None)
        if near:
            near[1] += count[i] / len(px)
        else:
            got.append([t, count[i] / len(px)])
    return sorted(got, key=lambda g: -g[1])[:most]


def bigger(rgba, first):
    """How many times bigger a figure is drawn than another one in another pose: by the areas of its main colours, the middle one of the answers.
    One colour can be hidden behind an arm, most of them are not."""
    of = lambda p: p[p[..., 3] > 200][:, :3].astype(np.float32)
    tones = np.array([t for t, share in _tones(of(first), 12) if share > 0.02])
    count = [np.bincount(np.linalg.norm(_axes(of(p))[:, None] - tones[None], axis=2).argmin(1), minlength=len(tones)) for p in (rgba, first)]
    return float(np.median(np.sqrt(count[0] / np.maximum(count[1], 1))))


def strange_colours(rgba, others, least=0.002):
    """How far the colours of a piece are from the nearest ones that the others have, the mean over its pixels: about 5 when they are the same."""
    seen = rgba[..., 3] > 200
    inner = pic_key.grow(seen, -3)                                  # the rim is mixed with the ground: it says little about his paint
    mine, rest = rgba[inner if inner.sum() > 0.3 * seen.sum() else seen][:, :3], []
    for o in others:
        ids, count = np.unique(_axes(o[o[..., 3] > 200][:, :3]) // 10, axis=0, return_counts=True)
        rest.append(ids[count > max(count.sum() * least, 2)] * 10 + 5)
    if not len(mine) or not sum(len(r) for r in rest):
        return 0.0
    mine = _axes(mine[::max(1, len(mine) // 1500)])
    return float(np.linalg.norm(mine[:, None] - np.concatenate(rest)[None], axis=2).min(1).mean())


def picture_problems(name, rgba, key="pink", pixel=False, ragged_from=1.17, whole=False):
    """What one picture shows by itself. whole: a whole figure, with gaps between arm and body."""
    out, base = [], name if name in pic_body.PIECES else name.split("_f")[0]
    a, mask = rgba[..., 3], rgba[..., 3] >= 128
    if not mask.any():
        return ["%s: the picture is empty. Ask for it again." % name]
    for ground, never in (("pink", "pink, purple or magenta"), ("green", "bright green")):
        if key in (ground, "clear", "other") and (key == ground or ground == "pink"):
            t = pic_key.tint(rgba[..., :3].astype(np.float32), ground)
            left = float(((t > 70) & (a > 40)).sum() / (a > 40).sum())
            if left > 0.004:
                out.append("%s: %.1f %% of it is still %s. Ask: \"no %s anywhere on the character\"; if his clothes have that colour, order him on the other ground (order --key %s)."
                           % (name, 100 * left, ground, never, "green" if ground == "pink" else "pink"))
    if pixel:
        return out
    soft, clear, ragged = edges(rgba)
    if clear > (0.12 if base in LACE else 0.03):
        out.append("%s: %.0f %% of its inside is see-through. Ask: \"solid, no glass, no mist, no fading\"." % (name, 100 * clear))
    elif soft > (3.6 if base in LACE or whole else 2.6):
        out.append("%s: its edge is a soft blur, %.1f px wide. Ask: \"clean hard outline, no glow, no blur\"." % (name, soft))
    if base not in LACE and not whole and ragged > ragged_from:
        out.append("%s: its edge is ragged. Ask: \"clean smooth outline\"." % name)
    gaps = [g for g in _holes(mask) if g > max(12, mask.sum() * 0.0012)]
    if base not in LACE and not whole and gaps:
        out.append("%s: there %s in it. Ask: \"one solid piece without gaps, no %s in it\"." % (name, "is a hole" if len(gaps) == 1 else "are %d holes" % len(gaps), key if key in ("pink", "green") else "ground colour"))
    return out


def pack_problems(pack, ref=None):
    out, pics, key = [], pack["_pictures"], pack.get("ground", "pink")
    for name, rgba in pics.items():
        e = pack["pieces"][name]
        out += picture_problems(name, rgba, key, False, 1.17 if pack["source"] == "pieces" else 1.45)          # what was cut out of a whole hero has rougher edges by itself
        for point in ("from", "to"):
            if point in e and e["on"] in ("trunk", "upper", "lower", "thigh", "shin", "head") and "hangs" not in e:
                x, y = (int(v) for v in e[point])
                h, w = rgba.shape[:2]
                if not (0 <= x < w and 0 <= y < h and rgba[y, x, 3] > 128):
                    out.append("%s: its joint `%s` lies beside it. Read the place off raw/sheet.png and set it: hero.py joint <pack> %s.%s=x,y" % (name, point, name, point))
        if e["on"] != "cloth" and name in pic_body.PIECES:
            others = [p for n, p in pics.items() if n != name] if ref is None else [ref]
            far = strange_colours(rgba, others, 0.002 if ref is None else 0.0004)
            if name in pic_body.BODY and far > (55 if ref is None else 13) or name not in pic_body.BODY and ref is not None and far > 24:
                out.append("%s: its colours are %s (%d away). Ask: \"exactly the colours of the reference\". If he is meant so, take it with --ok %s." % (name, "on no other piece" if ref is None else "not those of raw/ref.png", far, name))
    for name in pic_body.BODY:
        if name not in pics:
            out.append("%s: it is missing. Ask for it alone: hero.py order --again %s" % (name, name))
    b = pack["bones"]
    for one, two, least, most in (("thigh", "shin", 0.65, 1.5), ("upper", "lower", 0.65, 1.5), ("trunk", "thigh", 0.6, 3.0)):
        if b.get(one) and b.get(two) and not least < b[one] / b[two] < most:
            out.append("%s: %.2f times as long as the %s, that is no body. Look at the joints in raw/sheet.png; else ask: \"%s and %s about equally long\"." % (one, b[one] / b[two], two, one, two))
    if 0 < pack["height"] < SMALL:
        out.append("picture: too small, the hero is only %d px high. Fine for a pixel hero; for a painted one ask for a bigger picture (2K) or fill the cells more." % pack["height"])
    return out


def sheet_problems(rgba, sheet):
    out, pixel, clips = [], bool(sheet.get("palette")), sheet.get("clips", {})
    size = {}
    for clip, phases in clips.items():
        for phase, frames in phases.items():
            for i, (x, y, w, h, fx, fy) in enumerate(frames):
                name, part = "%s %s %d" % (clip, phase, i + 1), rgba[y:y + h, x:x + w]
                if part.shape[:2] != (h, w) or not (part[..., 3] > 127).any():
                    out.append("%s: this frame is empty or lies outside the sheet. Make the sheet again." % name)
                    continue
                out += picture_problems(name, part, sheet.get("ground", "pink"), pixel, whole=True)
                if pixel:
                    a = part[..., 3]
                    if ((a > 0) & (a < 255)).any():
                        out.append("%s: half-clear pixels in a pixel hero. Make the sheet again with pixel=." % name)
                    crumbs = sum(1 for b in pic_key.parts(a > 0)[1] if b[4] < 4)
                    if crumbs:
                        out.append("%s: %d stray pixels. Make the sheet again; is there dust on the picture?" % (name, crumbs))
                size.setdefault(clip, []).append((name, float((part[..., 3] > 127).sum()) ** 0.5))
    middle = np.median([s for v in size.values() for _, s in v]) if size else 1
    for name, s in (p for v in size.values() for p in v):
        if not 0.72 < s / middle < 1.4:
            out.append("%s: the hero has %.2f of his usual size here. Ask: \"as large as in the reference\", or give the frame its \"height\"." % (name, s / middle))
    if pixel and len(sheet["palette"]) > 32:
        out.append("sheet: %d colours, a recolour takes at most 32." % len(sheet["palette"]))
    return out

#!/usr/bin/env python3
"""Weapons from one drawing each: closed paths with a material (game/arms.json). The line drawing and the pixels both come from it, so they never drift apart.
Python 3.9 or newer with Pillow and numpy. No network, no graphics card: the same drawing gives the same bytes everywhere.

  python3 tools/pictures/arms.py game/arms.json art/arms                 bakes all of them, in 48 directions, into art/arms.png and art/arms.json; game/arm.gd shows them
  python3 tools/pictures/arms.py game/arms.json look=shots/arms.svg      the line drawings, to look at BEFORE anything is baked
  python3 tools/pictures/arms.py game/arms.json look=shots/arms.png      line and pixels side by side
"""
import json
import math
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

LINE = (11, 10, 16)      # round everything, as round the people of our games
WAYS = 48                # directions
PX = 0.25                # px of the game for one unit of the drawing
GRAIN = 2                # dots of the sheet in one px of the game, as in the sheets of the people who hold them
FINE = 8                 # times finer a shape is measured before it becomes px
BLADES = ("steel", "leaf", "thorn", "volt", "star")      # their edge shines, wherever the light comes from


def points(path):
    """A path of M L C Z as points; a curve becomes ten straight pieces."""
    words, out, i, what, at = re.findall(r"[MLCZ]|-?\d+(?:\.\d+)?", path), [], 0, "", (0.0, 0.0)
    while i < len(words):
        if words[i] in "MLCZ":
            what, i = words[i], i + 1
            if what == "Z":
                break
        n = 6 if what == "C" else 2
        v = [float(w) for w in words[i:i + n]]
        i += n
        if what == "C":
            for k in range(1, 11):
                u, w = k / 10, 1 - k / 10
                out.append(tuple(w**3 * at[q] + 3 * w * w * u * v[q] + 3 * w * u * u * v[2 + q] + u**3 * v[4 + q] for q in (0, 1)))
            at = (v[4], v[5])
        else:
            at = (v[0], v[1])
            out.append(at)
            what = "L"
    return out


def depth(mask, far=11):
    """How deep inside, in steps, up to `far`: layer by layer, now over the sides, now over the corners too."""
    d, m = np.zeros(mask.shape), np.pad(mask, 1)
    for k in range(far):
        d += m[1:-1, 1:-1]
        n = m.copy()
        n[1:] &= m[:-1]; n[:-1] &= m[1:]; n[:, 1:] &= m[:, :-1]; n[:, :-1] &= m[:, 1:]
        if k % 2:
            n[1:, 1:] &= m[:-1, :-1]; n[:-1, :-1] &= m[1:, 1:]; n[1:, :-1] &= m[:-1, 1:]; n[:-1, 1:] &= m[1:, :-1]
        m = n
    return d


def reach(arm):
    """How far it goes from the fist, in units: [behind it, before it, to its side]."""
    all_ = [p for q in arm["parts"] for p in points(q["path"])]
    return [-min(p[0] for p in all_), max(p[0] for p in all_), max(abs(p[1]) for p in all_)]


def paint(arm, ramps, degrees=0.0, size=0, scale=PX):
    """An RGBA picture, square, with the fist in the middle."""
    sharp = max(scale / PX, 1.0)             # a finer picture has a broader bevel
    size = size or 2 * (math.ceil(math.hypot(max(reach(arm)[:2]), reach(arm)[2]) * scale) + 2)
    c, s, mid = math.cos(math.radians(degrees)), math.sin(math.radians(degrees)), size / 2

    def put(path, k):
        return [(((x * c - y * s) * scale + mid) * k, ((x * s + y * c) * scale + mid) * k) for x, y in points(path)]

    def cover(draw, k=FINE):
        im = Image.new("L", (size * k, size * k))
        draw(ImageDraw.Draw(im), k)
        return np.array(im) > 0

    def mean(fine):
        return fine.reshape(size, FINE, size, FINE).mean((1, 3))

    tone, part, mat = np.zeros((size, size), int), np.full((size, size), -1), np.full((size, size), "", dtype=object)
    for n, q in enumerate(arm["parts"]):
        on = mean(cover(lambda d, k: d.polygon(put(q["path"], k), fill=255))) >= 0.45
        if not q["ramp"]:                    # a hole
            part[on] = -1
            continue
        deep = depth(cover(lambda d, k: d.polygon(put(q["path"], k), fill=255), 3), int(11 * sharp))[1::3, 1::3] / 3
        gy, gx = np.gradient(np.where(on, np.minimum(deep, 3.2 * sharp), 0))
        light = (gx * 0.45 + gy * 0.9) * (1.0 if sharp == 1.0 else np.clip(1.35 - deep / (3.2 * sharp) * 0.75, 0.6, 1.35)) * (-1 if q["ramp"] in BLADES and arm.get("kind") != "gun" else 1)
        tone = np.where(on, np.clip(2 + np.round(light * 1.9).astype(int), 1, 4), tone)
        mat, part = np.where(on, q["ramp"], mat), np.where(on, n, part)
        for stroke in q.get("line", []):
            thin = mean(cover(lambda d, k: d.line(put(stroke, k), fill=255, width=int(k * 0.8)))) > 0.42
            tone = np.where(thin & on, 4 if q["ramp"] in BLADES else np.maximum(tone - 1, 0), tone)
    solid = part >= 0
    for dy, dx in ((1, 0), (0, 1)):          # where a part lies on another its lower edge is dark
        a, b = (slice(0, size - dy), slice(0, size - dx)), (slice(dy, size), slice(dx, size))
        low = np.zeros((size, size), bool)
        low[a] = solid[a] & solid[b] & (part[b] < part[a]) & (mat[b] != mat[a])
        tone = np.where(low, np.minimum(tone, 1), tone)
    out = np.zeros((size, size, 4), np.uint8)
    for name, ramp in ramps.items():
        on = solid & (mat == name)
        out[on, :3] = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in ramp])[tone[on]]
        out[on, 3] = 255
    ring = np.zeros((size, size), bool)
    ring[1:] |= solid[:-1]; ring[:-1] |= solid[1:]; ring[:, 1:] |= solid[:, :-1]; ring[:, :-1] |= solid[:, 1:]
    out[ring & ~solid] = (*LINE, 255)
    return Image.fromarray(out)


def bake(book, wide=3072):
    """(picture, what lies where): {"ways": 48, "grain": 2, "arms": {name: {"kind", "reach": px before the fist, "mouth": where a shot leaves a gun, "at": [[x, y, w, h, fist x, fist y], ...]}}}"""
    cells = []
    for name, arm in book["arms"].items():
        for k in range(WAYS):
            im = paint(arm, book["ramps"], k * 360 / WAYS, 0, PX * GRAIN)
            box = im.getbbox()
            cells.append((name, k, im.crop(box), im.width // 2 - box[0], im.height // 2 - box[1]))
    cells.sort(key=lambda c: (-c[2].height, c[0], c[1]))
    x = y = high = 0
    places = {name: {"kind": arm.get("kind", "blade"), "pace": arm.get("pace", 45), "reach": round(reach(arm)[1] * PX, 1), **({"mouth": [round(v * PX, 1) for v in arm["mouth"]]} if "mouth" in arm else {}), **({"other": arm["other"]} if "other" in arm else {}), "at": [None] * WAYS} for name, arm in book["arms"].items()}
    spots = []
    for name, k, im, fx, fy in cells:
        if x + im.width + 1 > wide:
            x, y, high = 0, y + high + 1, 0
        spots.append((x, y, im))
        places[name]["at"][k] = [x, y, im.width, im.height, fx, fy]
        x, high = x + im.width + 1, max(high, im.height)
    sheet = Image.new("RGBA", (wide, y + high))
    for x, y, im in spots:
        sheet.paste(im, (x, y))
    return sheet, {"ways": WAYS, "grain": GRAIN, "ink": [c[1:] for c in book["ramps"].get("orange", [])], "arms": places}


def drawing(book, wide=760, high=250):
    """The lines alone, as SVG."""
    out = []
    for i, arm in enumerate(book["arms"].values()):
        back, front, _ = reach(arm)
        k = min(0.9, 600 / (back + front))
        x, y = i % 2 * wide + wide / 2 - (front - back) / 2 * k, i // 2 * high + high / 2 + 24
        out.append(f'<text x="{i % 2 * wide + 30}" y="{i // 2 * high + 36}" font-family="sans-serif" font-size="22" font-weight="700">{arm["name"]}</text>')
        out.append(f'<g transform="translate({x:.1f} {y:.1f}) rotate(-12) scale({k:.3f})" fill="#fffaf0" stroke="#17202e" stroke-width="{6 / k:.2f}" stroke-linejoin="round" stroke-linecap="round">')
        for q in arm["parts"]:
            out.append(f'<path d="{q["path"]}"/>' + "".join(f'<path d="{s}" fill="none" stroke-width="{4 / k:.2f}"/>' for s in q.get("line", [])))
        out.append("</g>")
    w, h = wide * 2, high * ((len(book["arms"]) + 1) // 2)
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><rect width="{w}" height="{h}" fill="#fffaf0"/>' + "\n".join(out) + "</svg>\n"


def side_by_side(book, k=3):
    """Pixels, enlarged, two in a row."""
    all_ = [paint(a, book["ramps"], -12) for a in book["arms"].values()]
    all_ = [im.crop(im.getbbox()) for im in all_]
    w, h = max(i.width for i in all_) + 16, max(i.height for i in all_) + 12
    out = Image.new("RGB", (w * 2 * k, h * k * ((len(all_) + 1) // 2)), (58, 92, 112))
    for i, im in enumerate(all_):
        big = im.resize((im.width * k, im.height * k), 0)
        out.paste(big, (i % 2 * w * k + (w * k - big.width) // 2, i // 2 * h * k + (h * k - big.height) // 2), big)
    return out


def strip(book, wide=88, high=52):
    """One cell for each, in the order of the book, for a page that lets somebody pick."""
    all_ = [a for n, a in book["arms"].items() if not any(b.get("other") == n for b in book["arms"].values())]
    out = Image.new("RGBA", (wide * len(all_), high))
    for i, arm in enumerate(all_):
        im = paint(arm, book["ramps"], -22)
        im = im.crop(im.getbbox())
        if im.width > wide - 4:
            im = paint(arm, book["ramps"], -22, 0, PX * (wide - 6) / im.width)
            im = im.crop(im.getbbox())
        out.paste(im, (i * wide + (wide - im.width) // 2, (high - im.height) // 2))
    return out


def main(words):
    if len(words) != 2:
        print(__doc__)
        return 2
    with open(words[0], encoding="utf-8") as f:
        book = json.load(f)
    if words[1].startswith("strip="):
        strip(book).save(words[1][6:], optimize=True)
        print("ARMS: " + words[1][6:])
        return 0
    if words[1].startswith("look="):
        to = words[1][5:]
        if to.endswith(".svg"):
            with open(to, "w", encoding="utf-8") as f:
                f.write(drawing(book))
        else:
            side_by_side(book).save(to)
        print("ARMS: " + to)
        return 0
    sheet, places = bake(book)
    if sheet.height > 4096:
        print(f"ARMS: the sheet is {sheet.height} px high, some phones show no more than 4096")
        return 1
    sheet.quantize(255, Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(words[1] + ".png", optimize=True)
    with open(words[1] + ".json", "w", encoding="utf-8") as f:
        json.dump(places, f, separators=(",", ":"))
        f.write("\n")
    print(f"ARMS: {words[1]}.png {sheet.width} x {sheet.height}, {len(book['arms'])} weapons in {WAYS} directions")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

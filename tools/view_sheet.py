#!/usr/bin/env python3
"""view_sheet.py: cut a four-view character sheet into four see-through PNGs.

   python3 tools/view_sheet.py sheet.png --out out/views
   python3 tools/view_sheet.py sheet.png --out out/views --key 216,216,218 --tolerance 24
   python3 tools/view_sheet.py sheet.png --out out/views --names hero_front,hero_a,hero_side,hero_back

Needs Python 3 and Pillow (python3 -m pip install pillow).

What it writes in the --out folder:
   front.png  three_quarter.png  side.png  back.png   all the same size, RGBA
   views.json   the size of the canvas and the box of each figure, with the feet line
The four pictures can be swapped for one another as frames: same height, same feet line,
the figure centred left to right.

The background:
   A flat key colour gives the cleanest cut. Every pixel of that colour goes, also inside the figure.
   With --key auto (the start) the tool looks at the edge of the sheet. If the edge is one flat
   colour it uses it as the key. Otherwise it fits a smooth gradient from the edge pixels and
   removes what is joined to the edge, plus soft grey floor shadows. Gaps fully enclosed by the
   figure stay unless --holes is given; on a painted sheet a pale blade can look like the background.
"""
import argparse
import json
import sys
from array import array
from collections import deque
from pathlib import Path

from PIL import Image

NAMES = ["front", "three_quarter", "side", "back"]
PAD = 2


def parse_args(argv):
    p = argparse.ArgumentParser(description="Cut a four-view character sheet into four see-through PNGs.")
    p.add_argument("sheet", help="the sheet picture (PNG, JPEG, ...)")
    p.add_argument("--out", required=True, help="folder to write into; made if missing")
    p.add_argument("--key", default="auto", help="auto, or the flat key colour as R,G,B (0 to 255)")
    p.add_argument("--tolerance", type=int, default=24, help="how far a pixel may be from the key and still go (default 24)")
    p.add_argument("--names", default=",".join(NAMES), help="four file names without .png, left to right")
    p.add_argument("--holes", action="store_true", help="on a gradient sheet, also remove enclosed background gaps")
    args = p.parse_args(argv)
    key = args.key.strip().lower()
    if key != "auto":
        try:
            parts = [int(v) for v in key.split(",")]
        except ValueError:
            parts = []
        if len(parts) != 3 or any(v < 0 or v > 255 for v in parts):
            p.error("--key must be auto or three numbers 0-255, for example 216,216,218")
        args.key = tuple(parts)
    args.names = [n.strip() for n in args.names.split(",")]
    if len(args.names) != 4 or any(not n or "/" in n or n.startswith(".") for n in args.names):
        p.error("--names must be four plain names, separated by commas")
    if not 0 <= args.tolerance <= 255:
        p.error("--tolerance must be between 0 and 255")
    return args


def edge_pixels(w, h):
    for x in range(w):
        yield x
        yield (h - 1) * w + x
    for y in range(1, h - 1):
        yield y * w
        yield y * w + w - 1


def solve(a, b):
    """Solve the small system a * x = b (lists of lists, changed in place)."""
    n = len(b)
    for c in range(n):
        best = max(range(c, n), key=lambda r: abs(a[r][c]))
        if abs(a[best][c]) < 1e-9:
            raise ValueError("the background could not be measured from the edge of the sheet")
        a[c], a[best], b[c], b[best] = a[best], a[c], b[best], b[c]
        for r in range(c + 1, n):
            f = a[r][c] / a[c][c]
            for k in range(c, n):
                a[r][k] -= f * a[c][k]
            b[r] -= f * b[c]
    x = [0.0] * n
    for r in range(n - 1, -1, -1):
        x[r] = (b[r] - sum(a[r][k] * x[k] for k in range(r + 1, n))) / a[r][r]
    return x


def basis(u, v):
    """The ten terms of a smooth picture up to the third degree: 1, u, v, u*u, u*v, v*v, u*u*u, u*u*v, u*v*v, v*v*v."""
    return (1.0, u, v, u * u, u * v, v * v, u * u * u, u * u * v, u * v * v, v * v * v)


def fit_gradient(raw, w, h):
    """Coefficients of a smooth background (one list of ten per channel), fitted to a band of pixels along the edge of the sheet.

    Figures, shadows and labels that reach into the band are left out by repeating the fit on the samples that fit best."""
    terms = len(basis(0.0, 0.0))
    cx, cy = w / 2.0, h / 2.0
    every = max(1, min(w, h) // 120)
    border = max(2, int(min(w, h) * 0.04))
    samples = [(x, y) for y in range(0, h, every) for x in range(0, w, every)
               if x < border or x >= w - border or y < border or y >= h - border]
    if len(samples) < terms * 12:
        raise ValueError("the sheet is too small to measure its background from the edge")
    pick, coef = samples, None
    for _ in range(8):
        rows = [basis((x - cx) / w, (y - cy) / h) for x, y in pick]
        ata = [[sum(r[a] * r[b] for r in rows) for b in range(terms)] for a in range(terms)]
        coef = []
        for c in range(3):
            rhs = [sum(rows[n][a] * raw[3 * (pick[n][1] * w + pick[n][0]) + c] for n in range(len(rows))) for a in range(terms)]
            coef.append(solve([row[:] for row in ata], rhs))
        scored = []
        for x, y in samples:
            b = basis((x - cx) / w, (y - cy) / h)
            i = 3 * (y * w + x)
            scored.append((max(abs(raw[i + c] - sum(k * t for k, t in zip(coef[c], b))) for c in range(3)), x, y))
        scored.sort()
        keep = max(terms * 12, len(samples) * 7 // 10)
        new = [(x, y) for _, x, y in scored[:keep]]
        if new == pick:
            break
        pick = new
    return coef, (cx, cy)


def find_views(mask, w, h, count):
    """Count boxes (x0, y0, x1, y1) around the figures in a column mask. Raises ValueError with a plain message."""
    col = [0] * w
    for y in range(h):
        row = y * w
        for x in range(w):
            if mask[row + x]:
                col[x] += 1
    if not any(col):
        raise ValueError("nothing was found on the sheet: the key colour is probably wrong")
    if count == 4:
        gaps, best = 0, None
        # A figure (with a sword or cloak sticking out) leaves no empty column between views, so the
        # cut is made where the column count is lowest: the sum over three cut points, found by
        # trying each one in turn. Prefer the lowest total, then the most even spacing of the cuts.
        for a in range(w):
            if col[a] > h * 0.03:
                continue
            for b in range(a + w // 12, w):
                if col[b] > h * 0.03:
                    continue
                for c in range(b + w // 12, w):
                    if col[c] > h * 0.03:
                        continue
                    total = col[a] + col[b] + col[c]
                    spread = max(b - a, c - b, w - c) - min(b - a, c - b, w - c)
                    if best is None or total < best[0] or (total == best[0] and spread < best[1]):
                        best = (total, spread, a, b, c)
        if best is None:
            raise ValueError("could not find four separate views: expected four figures side by side with a gap between each")
        first = 0
        while not col[first]:
            first += 1
        last = w - 1
        while not col[last]:
            last -= 1
        cuts = [first - PAD, best[2], best[3], best[4], last + PAD]
    else:
        raise ValueError("only four views in a row are supported for now")
    boxes = []
    for n in range(count):
        x0 = max(0, cuts[n])
        x1 = min(w - 1, cuts[n + 1])
        ys = [y for y in range(h) if any(mask[y * w + x] for x in range(x0, x1 + 1))]
        if not ys:
            raise ValueError(f"view {n + 1} is empty")
        boxes.append((x0, min(ys), x1, max(ys)))
    return boxes


def flood_from_edges(w, h, take):
    """Mark every pixel joined to the edge of the sheet that passes take(i, x, y, w, h)."""
    seen = bytearray(w * h)
    q = deque()
    for i in edge_pixels(w, h):
        if not seen[i] and take(i, i % w, i // w, w, h):
            seen[i] = 1
            q.append(i)
    while q:
        i = q.popleft()
        x = i % w
        if x > 0 and (j := i - 1) >= 0 and not seen[j] and take(j, x - 1, i // w, w, h):
            seen[j] = 1
            q.append(j)
        if x < w - 1 and (j := i + 1) < w * h and not seen[j] and take(j, x + 1, i // w, w, h):
            seen[j] = 1
            q.append(j)
        if i >= w and (j := i - w) >= 0 and not seen[j] and take(j, x, i // w - 1, w, h):
            seen[j] = 1
            q.append(j)
        if (j := i + w) < w * h and not seen[j] and take(j, x, i // w + 1, w, h):
            seen[j] = 1
            q.append(j)
    return seen


def cut_flat(raw, w, h, key, tol):
    """True for every pixel within tol of the flat key colour, wherever it is (also inside the figure)."""
    gone = bytearray(w * h)
    kr, kg, kb = key
    for i in range(w * h):
        j = 3 * i
        if abs(raw[j] - kr) <= tol and abs(raw[j + 1] - kg) <= tol and abs(raw[j + 2] - kb) <= tol:
            gone[i] = 1
    return gone


def darker_than_background(raw, coef, cx, cy, w, h, i, x, y):
    """How much darker than the fitted background pixel i is: the biggest difference over the channels."""
    u, v = (x - cx) / w, (y - cy) / h
    j = 3 * i
    terms = basis(u, v)
    return max(sum(k * b for k, b in zip(coef[c], terms)) - raw[j + c] for c in range(3))


def cut_gradient(raw, w, h, tol, holes):
    """True for the smooth background joined to the edge of the sheet, and for soft grey floor shadows."""
    coef, (cx, cy) = fit_gradient(raw, w, h)
    top, floor = int(h * 0.78), int(h * 0.94)
    smallest = max(24, w * h // 2000)

    def shade_at(i, x, y):
        """0 = the plain background, 1 = at the edge of a floor shadow, 2 = picture that stays."""
        shade = darker_than_background(raw, coef, cx, cy, w, h, i, x, y)
        if abs(shade) <= tol:
            return 0
        if top <= y < floor and tol < shade <= 95 and max(raw[3 * i:3 * i + 3]) - min(raw[3 * i:3 * i + 3]) <= 10:
            return 1
        return 2

    gone = flood_from_edges(w, h, lambda i, x, y, ww, hh: shade_at(i, x, y) == 0)
    for i in range(w * h):
        s = shade_at(i, i % w, i // w)
        if s == 1 or (holes and s == 0):
            gone[i] = 1
    drop_small_pieces(gone, w, h, top, floor, smallest)
    return gone


def drop_small_pieces(gone, w, h, y0, y1, smallest):
    """In the floor band (rows y0 to y1), set gone for every separate piece of picture smaller than smallest pixels.

    That removes labels, floor guide lines and bits of shadow that are not joined to a figure."""
    for start in range(y0 * w, y1 * w):
        if gone[start]:
            continue
        piece, stack = [start], [start]
        gone[start] = 1
        while stack:
            i = stack.pop()
            x, y = i % w, i // w
            for j in ((i - 1, i + 1, i - w, i + w, i - w - 1, i - w + 1, i + w - 1, i + w + 1)
                      if 0 < x < w - 1 else tuple(k for k in (i - 1, i + 1, i - w, i + w, i - w - 1, i - w + 1, i + w - 1, i + w + 1)
                                                    if 0 <= k < w * h and x - 1 <= k % w <= x + 1)):
                if y0 * w <= j < y1 * w and not gone[j]:
                    gone[j] = 1
                    piece.append(j)
                    stack.append(j)
        if len(piece) >= smallest:
            for i in piece:
                gone[i] = 0


def edge_is_flat(raw, w, h, tol):
    """The key colour when the whole edge of the sheet is one flat colour, else None."""
    first = raw[0:3]
    return tuple(first) if all(max(raw[3 * i], raw[3 * i + 1], raw[3 * i + 2]) - min(raw[3 * i], raw[3 * i + 1], raw[3 * i + 2]) <= 6
                             and all(abs(raw[3 * i + c] - first[c]) <= tol for c in range(3)) for i in edge_pixels(w, h)) else None


def figure_box(gone, w, h, box):
    """Tight box (x0, y0, x1, y1) of what is left inside box, or None when nothing is left."""
    x0, y0, x1, y1 = box
    left, right, top, bottom = x1 + 1, -1, y1 + 1, -1
    for y in range(y0, y1 + 1):
        row = y * w
        for x in range(x0, x1 + 1):
            if not gone[row + x]:
                left, right, top, bottom = min(left, x), max(right, x), min(top, y), max(bottom, y)
    return None if right < 0 else (left, top, right, bottom)


def build_views(sheet, gone, boxes, names, out):
    """Write the PNGs and views.json. Returns the report dict."""
    w, h = sheet.size
    figs = [(name, box, figure_box(gone, w, h, box)) for name, box in zip(names, boxes)]
    if any(fig is None for _, _, fig in figs):
        raise ValueError("one of the four views has nothing left after removing the background")
    feet = max(f[3] for _, _, f in figs)
    top = min(f[1] for _, _, f in figs)
    widest = max(f[2] - f[0] + 1 for _, _, f in figs)
    cw, ch = widest + 2 * PAD, feet - top + 1 + 2 * PAD
    report = {"canvas": [cw, ch], "feet_y": feet - top + PAD, "views": {}}
    out.mkdir(parents=True, exist_ok=True)
    for name, box, fig in figs:
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        crop = sheet.crop((fig[0], fig[1], fig[2] + 1, fig[3] + 1)).convert("RGBA")
        row_bytes = fig[2] - fig[0] + 1
        keep = bytearray()
        for y in range(fig[1], fig[3] + 1):
            keep += bytes(0 if gone[y * w + x] else 255 for x in range(fig[0], fig[2] + 1))
        alpha = Image.frombytes("L", (row_bytes, fig[3] - fig[1] + 1), bytes(keep))
        crop.putalpha(alpha)
        x = (cw - crop.width) // 2
        canvas.paste(crop, (x, fig[3] - top + PAD - crop.height + 1))
        canvas.save(out / f"{name}.png")
        report["views"][name] = {"file": f"{name}.png", "x": x, "y": fig[3] - top + PAD - crop.height + 1, "w": crop.width, "h": crop.height, "source_box": list(box)}
    (out / "views.json").write_text(json.dumps(report, indent=2) + "\n", "utf-8")
    return report


def run(sheet_path, out, key="auto", tol=24, names=None, holes=False):
    """Cut the sheet and write the four views. Returns the report dict (the same as views.json)."""
    names = names or NAMES
    sheet = Image.open(sheet_path)
    if sheet.mode not in ("RGB", "RGBA"):
        sheet = sheet.convert("RGB")
    w, h = sheet.size
    if w < 8 or h < 8:
        raise ValueError("the sheet is too small to hold four views")
    if sheet.mode == "RGBA":
        flat = Image.new("RGB", (w, h), sheet.getpixel((0, 0))[:3])
        flat.paste(sheet, mask=sheet.getchannel("A"))
        sheet = flat
    raw = array("B", sheet.tobytes())
    if key == "auto":
        found = edge_is_flat(raw, w, h, tol)
        key = found
    if key is not None:
        how = "flat key %d,%d,%d" % key
        gone = cut_flat(raw, w, h, key, tol)
    else:
        how = "smooth gradient"
        gone = cut_gradient(raw, w, h, tol, holes)
    boxes = find_views(gone, w, h, 4)
    report = build_views(sheet, gone, boxes, names, Path(out))
    report["source"] = Path(sheet_path).name
    report["background"] = how
    (Path(out) / "views.json").write_text(json.dumps(report, indent=2) + "\n", "utf-8")
    return report


def main(argv=None):
    args = parse_args(argv)
    try:
        report = run(args.sheet, args.out, args.key, args.tolerance, args.names, args.holes)
    except (OSError, ValueError) as e:
        print(f"view_sheet: {e}")
        return 1
    print(f"Background: {report['background']}. Canvas {report['canvas'][0]} x {report['canvas'][1]}, feet line y = {report['feet_y']}.")
    for name, v in report["views"].items():
        print(f"  {v['file']}: figure {v['w']} x {v['h']} at ({v['x']}, {v['y']})")
    return 0


if __name__ == "__main__":
    sys.exit(main())

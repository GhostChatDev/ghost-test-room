#!/usr/bin/env python3
"""Makes a painted figure from a short text file. No picture from outside, no network: body, clothes and paint come out of these files.

    python3 tools/pictures/pnt_make.py game/art/kesra/figure.txt            writes figure.json and paint.webp beside it (or --out folder)
    ... --sheet kesra.png                                                    and a picture to look at: four sides, the face, the paint
    python3 tools/pictures/pnt_make.py words                              what may stand in the text file

In the game:  PntSkin.wear(hero, "res://art/kesra")        kit/paint
Needs Python 3.9 or newer with Pillow, numpy and scipy.
"""
import argparse
import base64
import json
import os
import sys
import zlib

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pnt_mesh as M          # noqa: E402
from pnt_body import FACES    # noqa: E402
from pnt_brush import KINDS, paint, rgb, view          # noqa: E402
from pnt_read import LINES, Told, number, read      # noqa: E402

KIND = "studio painted figure"
VERSION = 1


def build(text, told):
    """The text -> a Figure with all its pieces, not painted yet."""
    d = read(text, told)
    words = [x for w in d.get("body", {}).get("words", []) for x in w.split()]
    beasts = [w for w in words if w in ("moth", "nibbler", "flitter", "frog")]
    if beasts:
        import importlib
        f = importlib.import_module("pnt_frog" if beasts[0] == "frog" else "pnt_beast").make(beasts[0], d, told)
        f.kind = beasts[0]
    else:
        import pnt_person
        f = pnt_person.person(d, told)
        f.kind = "person"
    f.told_of = d
    f.name = " ".join(d.get("name", {}).get("words", [])) or "figure"
    f.wide()
    return f


def flat(f, side, seed):
    """Paint, and one list of points for each of the two parts: "face" (it has shapes) and "body"."""
    pic, uvs = paint(f.pieces, f.stuffs, getattr(f, "extra", {}), side, seed)
    parts = {}
    moves = any(p.shapes for p in f.pieces)
    in_face = [bool(p.shapes) or moves and p.stuff == "eye" for p in f.pieces]          # the eyes too: what is drawn over a small face is drawn over them
    for name, ids in (("face", [i for i, yes in enumerate(in_face) if yes]), ("body", [i for i, yes in enumerate(in_face) if not yes])):
        if not ids:
            continue
        cols = {k: [] for k in ("pos", "normal", "uv", "bones", "weights", "colour", "tri")}
        faces = getattr(f, "faces", FACES)          # a frog has a face of its own
        shapes = {k: [] for k in faces}
        start = 0
        for i in ids:
            p = f.pieces[i]
            uv = np.round(uvs[i].reshape(-1, 2) * 16).astype(np.int64)
            c = p.tri.reshape(-1)
            _, first, inv = np.unique(np.column_stack([c, uv]), axis=0, return_index=True, return_inverse=True)
            at = c[first]
            cols["pos"].append(p.pos[at])
            cols["normal"].append(p.normal()[at])
            cols["uv"].append(uvs[i].reshape(-1, 2)[first] / side)
            w = p.weight[at]
            top = np.argsort(-w, 1)[:, :4]
            tw = np.take_along_axis(w, top, 1)
            tw = np.round(tw / np.maximum(tw.sum(1, keepdims=True), 1e-9) * 255)
            tw[:, 0] += 255 - tw.sum(1)               # together they are one
            top = np.where(tw > 0, top, 0)
            cols["bones"].append(top)
            cols["weights"].append(tw / 255)
            gloss = KINDS[f.stuffs[p.stuff]["kind"]]["gloss"]
            glow = 1.0 if f.stuffs[p.stuff]["kind"] == "glow" else 0.0
            cols["colour"].append(np.column_stack([p.line[at] * 0.5, p.ao[at], np.full(len(at), gloss), np.full(len(at), glow)]))
            cols["tri"].append(inv.reshape(-1, 3)[:, ::-1] + start)          # Godot counts the other way round
            for k in faces:
                shapes[k].append(p.shapes[k][at] if k in p.shapes else np.zeros((len(at), 3)))
            start += len(at)
        parts[name] = {k: np.vstack(v) for k, v in cols.items()}
        if name == "face":
            parts[name]["shapes"] = {k: np.vstack(v) for k, v in shapes.items()}
        parts[name] = in_order(parts[name])
    return pic, parts


def tight(a, kind, step=0.0):
    """Numbers as packed bytes in letters that JSON can hold. f: 4 bytes, h: 2 bytes, b: one byte for 0 to 1, i: whole numbers. Coarse steps pack better."""
    a = np.asarray(a)
    n = int(a.size)
    if step:
        a = np.round(a.astype(np.float64) / step) * step
    if kind == "b":
        a = np.clip(np.round(a * 255), 0, 255)
        n += -n % 1024                          # full rows: kit/paint unpacks them as a picture, that is the quick way there
        a = np.append(a.reshape(-1), np.zeros(n - a.size))
    elif kind == "h":
        n += -n % 768
        a = np.append(a.reshape(-1), np.zeros(n - a.size))
    raw = a.astype({"f": "<f4", "h": "<f2", "b": np.uint8, "i": "<i4"}[kind]).tobytes()
    return {"n": n, "as": kind, "data": base64.b64encode(zlib.compress(raw, 9)).decode()}


def in_order(c):
    """Points in the order in which the triangles meet them: neighbours stand together, that packs well and draws quickly."""
    t = c["tri"].reshape(-1)
    _, first = np.unique(t, return_index=True)
    old = t[np.sort(first)]
    new = np.zeros(len(c["pos"]), int)
    new[old] = np.arange(len(old))
    out = {k: v[old] for k, v in c.items() if k not in ("tri", "shapes")}
    out["tri"] = new[c["tri"]]
    if "shapes" in c:
        out["shapes"] = {k: v[old] for k, v in c["shapes"].items()}
    return out


def write(f, pic, parts, folder, tall):
    os.makedirs(folder, exist_ok=True)
    pic.save(os.path.join(folder, "paint.webp"), quality=80, alpha_quality=20, method=6, exact=True)
    r = lambda v: [round(float(x), 5) for x in v]
    body = f.body
    j = {"kind": KIND, "version": VERSION, "name": f.name, "is": f.kind, "paint": "paint.webp", "tall": tall, "light": [0.30, 0.74, 0.60],
         "bones": [{"name": n, "parent": p, "at": r(a), "tip": r(t)} for n, p, a, t in zip(f.bones.names, f.bones.parent, f.bones.at, f.bones.tip)],
         "loose": f.loose, "plates": f.plates, "shapes": getattr(f, "faces", FACES) if "face" in parts else [], "marks": getattr(f, "marks", {}), "parts": {}}
    if f.kind == "person":
        import pnt_person
        m, x = pnt_person.mouth_of(body)
        j["marks"] = {"eye": r((body.mark["eye_l.mid"] + body.mark["eye_r.mid"]) / 2), "mouth": r(m), "knuckles": {k: r(body.mark["fingers_%s.index" % k] - body.mark["fingers_%s.pinky" % k]) for k in "lr"}, "crown": float(round(max(p.pos[:, 1].max() for p in f.pieces if p.group != "weapon" and not p.group.startswith("tie")), 4))}
        j["marks"]["holds"] = f.holds
        low = lambda c: "#%02x%02x%02x" % tuple(int(v * 255) for v in (rgb(c) if isinstance(c, str) else c))
        said = f.told_of.get
        skin = said("skin", {})
        base = rgb(skin.get("colour", "#c08a68"))
        lips = rgb(skin["lips"]) if "lips" in skin else base * [0.86, 0.60, 0.58]
        j["marks"]["face"] = {"wide": round(float(x), 5), "iris": low(said("eyes", {}).get("colour", "#4f6a4a")), "lips": low(lips), "skin": low(base), "open": round(0.90 - 0.22 * min(max((said("age", {}).get("number", 30) - 45) / 40, 0), 1), 3), "hair": low(said("brows", {}).get("colour") or said("hair", {}).get("colour", "#3a2a26"))}
        if f.holds != "none":
            y0, y1, wide = {"oar": (0.43, 0.0, 0.062), "spear": (0.17, 0.0, 0.034), "maul": (0.20, 0.0, 0.070)}[f.holds]
            tip = float(f.tip("weapon")[1])
            ys = np.concatenate([p.pos[:, 1] for p in f.pieces if p.group == "weapon"]) - f.at("weapon")[1]
            j["marks"]["ends"] = [round(float(ys.min()), 4), round(float(ys.max()), 4)]       # from the hand to both ends: neither goes into the floor
            j["marks"]["blade"] = {"from": round(tip - y0, 4), "to": round(tip, 4), "wide": wide, "colours": [f.stuffs["metal"]["colour"], f.stuffs["wood"]["colour"] if f.holds == "oar" else f.stuffs["metal"]["colour"], f.stuffs["ribbon"]["colour"] if f.holds != "maul" else f.stuffs["wood"]["colour"]]}
    for name, c in parts.items():
        e = {"points": len(c["pos"])}
        for k, kind, step in (("pos", "f", 1 / 4096), ("normal", "h", 1 / 32), ("uv", "f", 1 / 4096), ("bones", "i", 0), ("weights", "b", 0), ("colour", "b", 1 / 15), ("tri", "i", 0)):
            e[k] = tight(c[k], kind, step)
        if "shapes" in c:
            e["shapes"] = {k: tight(v, "f", 1 / 8192) for k, v in c["shapes"].items()}
        j["parts"][name] = e
    with open(os.path.join(folder, "figure.json"), "w") as o:
        json.dump(j, o, separators=(",", ":"))


def sheet(f, pic, parts, path, tall=620):
    """The figure from four sides, its face large, its paint."""
    pos = np.vstack([c["pos"] for c in parts.values()])
    n = np.vstack([c["normal"] for c in parts.values()])
    uv = np.vstack([c["uv"] for c in parts.values()])
    start, tri = 0, []
    for c in parts.values():
        tri.append(c["tri"][:, ::-1] + start)
        start += len(c["pos"])
    tri = np.vstack(tri)
    if "weapon" in f.bones.names:                # laid beside him
        k = np.concatenate([np.isin(c["bones"][:, 0], [i for i, b in enumerate(f.bones.names) if b == "weapon" or b.startswith("tie")]) for c in parts.values()])
        beside = [pos[k] * [1, 0.80, 1] + [-0.42, 0.33, 0]]
    else:
        k, beside = np.zeros(len(pos), bool), None
    body = ~k[tri].any(1)
    views = [view(pos, n, uv, tri[body], pic, y, tall, int(tall * 0.62)) for y in (0, 40, 90, 180)]
    if beside is not None:
        q = pos.copy()
        q[k] = beside[0]
        views[0] = view(q, n, uv, tri, pic, 0, tall, int(tall * 0.72))
    if "face" in parts:
        eye = (f.body.mark["eye_l.mid"] + f.body.mark["eye_r.mid"]) / 2
        q = (pos - eye) * 4.2 + [0, 0.62, 0]
        views.append(view(q, n, uv, tri[body], pic, 32, tall, int(tall * 0.72)))
    wide = sum(v.width for v in views) + tall
    out = Image.new("RGB", (wide, tall), "#2a2a30")
    x = 0
    for v in views:
        out.paste(v, (x, 0))
        x += v.width
    out.paste(pic.convert("RGB").resize((tall, tall)), (x, 0))
    ImageDraw.Draw(out).text((8, 8), "%s   %d points   %d triangles   %d bones" % (f.name, len(pos), len(tri), len(f.bones.names)), fill="#ffffff")
    out.save(path)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("text", help="the text file, or the word: words")
    ap.add_argument("--out", help="folder of the figure; left out: where the text file lies")
    ap.add_argument("--sheet", help="write a picture to look at into this file")
    a = ap.parse_args(argv)
    if a.text == "words":
        for w, s in LINES.items():
            print("%-10s %s" % (w, s))
        return 0
    if not os.path.exists(a.text):
        print("There is no file %s" % a.text)
        return 2
    told = Told()
    f = build(open(a.text, encoding="utf-8").read(), told)
    side = int(number(f.told_of.get("picture", {}), "number", 1024, 256, 2048, told, "picture"))
    pic, parts = flat(f, side, int(f.told_of.get("seed", {}).get("number", 1)))
    out = a.out or os.path.dirname(os.path.abspath(a.text))
    write(f, pic, parts, out, f.told_of.get("tall", {}).get("number", 1.0))
    if a.sheet:
        sheet(f, pic, parts, a.sheet)
    for s in told:
        print("told: " + s)
    n = sum(len(c["pos"]) for c in parts.values())
    kb = sum(os.path.getsize(os.path.join(out, x)) for x in ("figure.json", "paint.webp")) // 1024
    print("%s: %d points, %d triangles, %d bones, %d KB, paint %d px = %.1f MB in memory" % (out, n, sum(len(c["tri"]) for c in parts.values()), len(f.bones.names), kb, side, side * side * 4 * 1.34 / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main())

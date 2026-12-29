"""The pack: a folder with the pieces as PNG and pack.json (see chapter 43 for every word of it).

    pack = make(shapes, name, source, heads, problems)     {name: Shape} -> the dictionary of pack.json, with the pictures under "_pictures"
    save(pack, folder)   load(folder)                      also writes raw/sheet.png: every piece with its joints, and the hero put together
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw

import pic_body
import pic_key

def place(name, shapes, hangs=None):
    """Where a cloth, a hat or a belt hangs: px from the joint `from` of the piece it hangs on."""
    hangs = hangs or pic_body.kind(name).get("hangs", "")
    base = shapes.get(hangs)
    if base is None or hangs not in ("head", "trunk"):
        return [0.0, 0.0]
    if hangs == "head":
        a, high = base.mask(), base.length()
        if name in pic_body.ALOFT:
            return [v * high for v in pic_body.ALOFT[name]]
        row = np.nonzero(a[int(np.clip(base.start[1] - high * (0.24 if name == "beard" else 0.55), 0, a.shape[0] - 1))])[0]
        if name == "beard":                                         # on the chin
            return [float(row[-1] - base.start[0]) * 0.62 if len(row) else high * 0.25, -0.24 * high]
        back = row[0] + (row[-1] - row[0]) * 0.10 if len(row) else base.start[0]
        return [float(back - base.start[0]), -0.55 * high]
    neck = [base.end[0] - base.start[0], base.end[1] - base.start[1]]
    if name == "cape":                                              # over the back of the shoulders
        row = np.nonzero(base.mask()[int(np.clip(base.start[1] + neck[1] * 0.86, 0, base.rgba.shape[0] - 1))])[0]
        return [float(row[0] + (row[-1] - row[0]) * 0.2 - base.start[0]) if len(row) else neck[0], neck[1] * 0.94]
    if name == "scarf":
        return [neck[0] + neck[1] * 0.06, neck[1] * 0.98]
    return [neck[0] * 0.3, neck[1] * {"shield": 0.55}.get(name, 0.13)]


def bones(shapes):
    out, tall = {}, 0.0
    for n in pic_body.LIMBS:
        if n in shapes:
            out[n] = shapes[n].length()
    if "trunk" in shapes:
        t = shapes["trunk"]
        nx, ny = t.end[0] - t.start[0], t.end[1] - t.start[1]
        high = out["trunk"] = math.hypot(nx, ny)
        out.update(neck=[nx, ny], shoulder_n=[nx * 0.88 - high * 0.045, ny * 0.88], shoulder_f=[nx * 0.88 + high * 0.045, ny * 0.88],
                   hip_n=[-high * 0.03, 0.0], hip_f=[high * 0.04, 0.0])
    if "foot" in shapes:
        f = shapes["foot"]
        xs = np.nonzero(f.mask()[int(f.start[1]):].any(0))[0]
        toe = xs[-1] + 1 - f.start[0]
        out.update(ankle=f.ankle(), heel=float(xs[0] - f.start[0]), ball=float(toe * 0.58), toe=float(toe))
    if "head" in shapes:
        out["head"] = shapes["head"].length() * 0.55
        tall += shapes["head"].length()
    if "weapon" in shapes:
        w = shapes["weapon"]
        out.update(reach=w.length(), grip=-0.6 * float(np.nonzero(w.mask().any(1))[0][-1] - w.start[1]))
    tall += sum(out.get(n, 0) for n in ("thigh", "shin", "ankle", "trunk"))
    rounded = lambda v: [round(float(x), 1) for x in v] if isinstance(v, (list, tuple)) else round(float(v), 1)
    return {n: rounded(v) for n, v in out.items()}, round(float(tall), 1)


def colours(pictures, most=12):
    """The colours most of the hero is made of."""
    px = np.concatenate([p[p[..., 3] > 200][::7, :3] for p in pictures] or [np.zeros((1, 3), np.uint8)])
    im = Image.fromarray(px[None]).quantize(most, Image.MEDIANCUT)
    pal = im.getpalette()[: 3 * most]
    count = np.bincount(np.asarray(im).ravel(), minlength=most)
    return ["#%02x%02x%02x" % tuple(pal[i * 3:i * 3 + 3]) for i in np.argsort(-count) if count[i]]


def make(shapes, name="hero", source="pieces", heads=6.0, problems=()):
    pack = {"kind": "studio picture pack", "version": 1, "name": name, "source": source, "height": 0.0, "heads": heads, "faces": "right",
            "about": "px, y down, looking right. from: the joint that hangs on the body; to: the other end; at: from the joint `from` of the piece it hangs on",
            "pieces": {}, "bones": {}, "colours": [], "problems": list(problems), "_pictures": {}}
    for n, s in shapes.items():
        s.trim()
        spot = lambda p: [round(float(v), 1) for v in p]
        entry = {"file": n + ".png", "on": s.on, "from": spot(s.start)}
        if s.end is not None:
            entry["to"] = spot(s.end)
        entry.update({k: spot(p) for k, p in s.marks.items()})
        if "hangs" in s.fact:
            entry.update(hangs=s.fact["hangs"], at=None)
        entry["size"] = [s.rgba.shape[1], s.rgba.shape[0]]
        pack["pieces"][n], pack["_pictures"][n] = entry, s.rgba
    for n, s in shapes.items():
        if "hangs" in s.fact:
            pack["pieces"][n]["at"] = [round(v, 1) for v in place(n, shapes)]
    pack["bones"], pack["height"] = bones(shapes)
    pack["colours"] = colours(pack["_pictures"].values())
    return pack


def save(pack, folder):
    os.makedirs(folder, exist_ok=True)
    for n, picture in pack["_pictures"].items():
        Image.fromarray(picture).save(os.path.join(folder, n + ".png"))
    write_json(pack, folder)
    raw = raw_folder(folder)
    look(pack).save(os.path.join(raw, "sheet.png"))


def raw_folder(folder):
    """art/hero/raw: the orders, the pictures as they came and sheet.png. Godot leaves it alone (.gdignore)."""
    raw = os.path.join(folder, "raw")
    os.makedirs(raw, exist_ok=True)
    open(os.path.join(raw, ".gdignore"), "a").close()
    return raw


def write_json(pack, folder):
    text = lambda v: json.dumps(v, ensure_ascii=False)
    table = lambda d: "{\n  " + ",\n  ".join("%s: %s" % (text(k), text(v)) for k, v in d.items()) + "}"      # one line for a piece: short to read
    lines = "{" + ",\n ".join("%s: %s" % (text(k), table(v) if k in ("pieces", "bones") else text(v)) for k, v in pack.items() if not k.startswith("_")) + "}"
    with open(os.path.join(folder, "pack.json"), "w", encoding="utf-8") as f:
        f.write(lines + "\n")


def load(folder):
    with open(os.path.join(folder, "pack.json"), encoding="utf-8") as f:
        pack = json.load(f)
    pack["_pictures"] = {n: np.array(Image.open(os.path.join(folder, e["file"])).convert("RGBA")) for n, e in pack["pieces"].items()}
    return pack


# --- to look at ------------------------------------------------------------------------------------------------------------------------
STAND = [("upper_f", 18), ("lower_f", 40), ("hand_f", 40), ("thigh_f", 16), ("shin_f", 2), ("foot_f", 0), ("tail", 0), ("hair", 0), ("cape", -8), ("scarf", 8), ("thigh", -9), ("shin", -14), ("foot", 0),
         ("trunk", 0), ("coat", 0), ("belt", 0), ("sash", 0), ("shield", 0), ("plume", 0), ("head", 0), ("beard", 0), ("ears", 0), ("hat", 0), ("weapon", 245), ("upper", -12), ("lower", 14), ("hand", 14)]


def together(pack, k=1.0):
    """The hero standing, put together from the pack, cut to what is there."""
    b, tall = pack["bones"], max(pack["height"], 1) * k
    side = int(tall * 2.6)
    canvas = Image.new("RGBA", (side, int(tall * 2.2)))
    at = {"hip": np.array([side * 0.45, tall * 1.6 - (b.get("thigh", 0) + b.get("shin", 0) + b.get("ankle", 0)) * k * 0.985])}
    go = lambda p, v: p + np.array(v, float) * k
    down = lambda p, deg, n: p + np.array([math.sin(math.radians(deg)), math.cos(math.radians(deg))]) * n * k
    at["neck"] = go(at["hip"], b.get("neck", [0, 0]))
    deg_of = dict(STAND)
    for s in ("_n", "_f"):
        t = "_f" if s == "_f" else ""
        at["upper" + t], at["thigh" + t] = go(at["hip"], b.get("shoulder" + s, [0, 0])), go(at["hip"], b.get("hip" + s, [0, 0]))
        at["lower" + t] = down(at["upper" + t], deg_of["upper" + t], b.get("upper", 0))
        at["hand" + t] = down(at["lower" + t], deg_of["lower" + t], b.get("lower", 0))
        at["shin" + t] = down(at["thigh" + t], deg_of["thigh" + t], b.get("thigh", 0))
        at["foot" + t] = down(at["shin" + t], deg_of["shin" + t], b.get("shin", 0))
    at["trunk"], at["head"] = at["hip"], at["neck"]
    hand = pack["pieces"].get("hand", {})
    at["weapon"] = down(at["hand"], 14, math.dist(hand["from"], hand["to"]) if "to" in hand else 0)
    stand = STAND[:6] + [(n, 0) for n in pack["pieces"] if n not in deg_of] + STAND[6:]
    for n, deg in stand:
        own = n if n in pack["pieces"] else n[:-2] if n.endswith("_f") and n[:-2] in pack["pieces"] else None
        if own is None:
            continue
        e, picture = pack["pieces"][own], pack["_pictures"][own]
        if "at" in e:
            at[n] = go(at[e["hangs"]], e["at"])
        if n.endswith("_f"):
            picture = picture.copy()
            picture[..., :3] = picture[..., :3] * 0.62
        small = pic_key.resized(picture, k)
        start = [v * k for v in e["from"]]
        if "to" in e and n != "trunk" and e["on"] in ("upper", "lower", "thigh", "shin", "cloth"):
            deg = deg - math.degrees(math.atan2(e["to"][0] - e["from"][0], e["to"][1] - e["from"][1]))
        small, (p,) = pic_key.turned(small, -deg, [start])
        canvas.alpha_composite(Image.fromarray(small), tuple(int(round(max(v, 0))) for v in at[n] - p))
    return canvas.crop(canvas.getbbox() or (0, 0, 1, 1))


def look(pack, wide=1500):
    """sheet.png: every piece on grey with its joints (red: from, blue: to) and its name, and the hero put together."""
    k = min(1.0, 420 / max([e["size"][1] for e in pack["pieces"].values()] + [1]))
    spots, x, y, line = {}, 14, 26, 0
    for n, e in pack["pieces"].items():                             # first the places, then the paper: as high as it needs
        w, h = max(1, round(e["size"][0] * k)), max(1, round(e["size"][1] * k))
        if x + w > wide * 0.60:
            x, y, line = 14, y + line + 34, 0
        spots[n] = (x, y, w, h)
        x, line = x + max(w, 60) + 22, max(line, h)
    whole = together(pack, min(800 / max(pack["height"], 1), 1.0))
    fits = min(1.0, wide * 0.385 / whole.width, 960 / whole.height)
    whole = whole.resize((max(1, round(whole.width * fits)), max(1, round(whole.height * fits))), Image.LANCZOS)
    paper = Image.new("RGB", (wide, max(y + line + 16, whole.height + 40, 700)), (128, 128, 128))
    d = ImageDraw.Draw(paper)
    paper.paste(whole, (wide - whole.width - 12, paper.height - whole.height - 20), whole)
    for n, (x, y, w, h) in spots.items():
        e, small = pack["pieces"][n], Image.fromarray(pic_key.resized(pack["_pictures"][n], k))
        paper.paste(small, (x, y), small)
        d.rectangle([x, y, x + w, y + h], outline=(150, 150, 150))
        for point, colour in (("to", "#2060ff"), ("from", "#ff2020")):
            if point in e:
                px, py = x + e[point][0] * k, y + e[point][1] * k
                d.ellipse([px - 5, py - 5, px + 5, py + 5], outline="#ffffff", fill=colour)
        d.text((x, y - 14), n, fill="#ffffff")
    return paper

"""Looks at the painted pictures of a place and says in plain words what is wrong with them. The level is looked at by the game's own check (kit/world/tools/check.gd).

    look(folder) -> [sentences]         seams, the same spot twice, holes in the earth, faded light, memory, too large files
"""
import json
import os

import numpy as np
from PIL import Image

import wld_brush as b
import wld_pack

MOST_MB, MOST_BYTES = 90.0, 3.6e6
STONY = ("rock", "tower", "pillar", "arch")
LOUD = 1.4                                  # times as colourful as the rest: a thing of stone may not be more


def _open(path):
    with Image.open(path) as im:
        return np.asarray(im.convert("RGBA"), np.float32) / 255


def seam(a, rows=slice(None)):
    """How much harsher the step from the right end to the left end is than the steps inside. 1: like everywhere."""
    p = a[rows, :, :3] * a[rows, :, 3:]
    step = np.abs(p[:, 0] - p[:, -1]).mean()
    inside = np.abs(np.diff(p[:, ::1], axis=1)).mean((0, 2))
    return float(step / max(np.percentile(inside, 90), 1e-4))


def again(a, least=300):
    """Does the same shape stand twice in a strip? -> (how alike 0..1, px between them)"""
    g = (a[..., :3].mean(2) * a[..., 3])[::4, ::4]
    g = g - b.blur(g[..., None], 24)[..., 0]
    f = np.fft.rfft(g, axis=1)
    c = np.fft.irfft((np.abs(f) ** 2).sum(0), g.shape[1])
    c = c / max(c[0], 1e-9)
    c[:least // 4] = c[-(least // 4):] = 0
    k = int(np.argmax(c))
    return float(c[k]), min(k, len(c) - k) * 4


def spots(a):
    """The brightest single thing in the earth against the rest: what the eye finds again after each tile."""
    g = b.blur(a[..., :3].mean(2)[..., None], 14, True)[..., 0]
    g = g - b.blur(g[..., None], 90, True)[..., 0]           # wide bands of light and dark earth are no spots, and may not hide one
    return float((g.max() - g.mean()) / max(g.std(), 0.012))


def loud(folder, props):
    """Stones that are more colourful than what stands around them: at night they would seem to glow. -> [(id, how many times)]"""
    pages, tones = {}, {}
    for p in props:
        path = os.path.join(folder, p["file"])
        if not os.path.isfile(path):
            continue
        page = pages[path] if path in pages else pages.setdefault(path, _open(path))
        x, y, wide, high = (int(v) for v in p["box"])
        part = page[y:y + high, x:x + wide]
        in_ = part[..., 3] > 0.6
        if in_.any():
            tones[p["id"]] = float((part[..., :3].max(2) - part[..., :3].min(2))[in_].mean())
    out = []
    for p in props:
        others = [t for i, t in tones.items() if i != p["id"] and i.split("~")[0] != p["id"].split("~")[0]]
        if p.get("kind") in STONY and p["id"] in tones and len(others) > 2 and tones[p["id"]] > LOUD * max(float(np.median(others)), 0.03):
            out.append((p["id"], tones[p["id"]] / max(float(np.median(others)), 0.03)))
    return out


def look(folder):
    out = []
    path = os.path.join(folder, "place.json")
    if not os.path.isfile(path):
        return ["there is no place.json in %s: paint it first" % folder]
    with open(path, encoding="utf-8") as f:
        js = json.load(f)
    out += js.get("told", [])
    for layer in js.get("layers", []):
        files = [os.path.join(folder, f) for f in layer["files"]]
        gone = [f for f in files if not os.path.isfile(f)]
        if gone:
            out.append("the picture %s is missing: paint it again" % gone[0])
            continue
        a = np.concatenate([_open(f) for f in files], 1)
        s = seam(a)
        if s > 3.0:
            out.append("the layer %s has a seam: its right end does not go on into its left end (%.1f times a usual step). Give another seed" % (layer["id"], s))
        much, far = again(a)
        if much > 0.62:
            out.append("the layer %s shows the same shape again after %d px (%.0f %% alike). Give another seed or fewer things" % (layer["id"], far, much * 100))
    ground = js.get("ground", {})
    if ground.get("fill") and os.path.isfile(os.path.join(folder, ground["fill"])):
        a = _open(os.path.join(folder, ground["fill"]))
        if spots(a) > 7.5:
            out.append("one spot in the earth is much brighter than the rest, the eye finds it again every %d px." % a.shape[1] + " Give another seed")
        if a[..., 3].min() < 0.9:
            out.append("the earth has a hole")
        for name, q in (("right and left", a),) + ((("lower and upper", a.transpose(1, 0, 2)),) if not ground.get("deep") else ()):
            if seam(q) > 3.0:
                out.append("the earth has a seam between its %s end" % name)
    for id_, times in loud(folder, js.get("props", [])):
        out.append('the thing "%s" is %.1f times as colourful as the things around it, it will seem to glow: give it leaf=blue, stone=gray or less moss' % (id_, times))
    mb = wld_pack.memory(folder)
    if mb > MOST_MB:
        out.append("the pictures need %.0f MB on the graphics card, %.0f are the limit. Fewer or smaller things, or one layer less" % (mb, MOST_MB))
    size = sum(os.path.getsize(os.path.join(folder, f)) for f in os.listdir(folder) if f.endswith((".webp", ".png")))
    if size > MOST_BYTES and js.get("made", "").startswith("painted"):
        out.append("the files have %.1f MB, three places like that are too much for a web page" % (size / 1e6))
    return out


def sheet(folder, hour=None):
    """Everything that was painted, on one picture, in the light of its hour. -> PIL picture"""
    from PIL import ImageDraw
    with open(os.path.join(folder, "place.json"), encoding="utf-8") as f:
        js = json.load(f)
    now = hour_at(js.get("hour", 12.0) if hour is None else hour)
    rows, wide = [], 2048
    if "sky" in js:
        import wld_sky
        three = np.asarray(Image.open(os.path.join(folder, js["sky"]["file"])).convert("L"), np.float32) / 255
        rows.append(("sky", Image.fromarray((wld_sky.coloured(three, now, (js["light"]["sun"], 0.8 - 0.6 * now["high"])) * 255).astype(np.uint8))))
    files = [(l["id"], f) for l in js["layers"] for f in l["files"]] + [("ground", js["ground"].get("file")), ("ends of the ground", js["ground"].get("ends", {}).get("file")), ("earth", js["ground"].get("fill")), ("grass", js.get("grass", {}).get("file"))] + [("things", f) for f in sorted({p["file"] for p in js.get("props", [])})]
    for name, file in files:
        if not file or not os.path.isfile(os.path.join(folder, file)):
            continue
        a = _open(os.path.join(folder, file))
        light = os.path.join(folder, os.path.splitext(file)[0] + "_light.webp")
        l = np.asarray(Image.open(light).convert("L"), np.float32) / 255 if os.path.isfile(light) else np.full(a.shape[:2], 0.8, np.float32)
        rows.append((name, b.show(np.dstack([a[..., :3], l, a[..., 3]]), now, now["haze"], 0.0)))
    out = Image.new("RGB", (wide, sum(im.height + 34 for _, im in rows)), "#1d2230")
    d, y = ImageDraw.Draw(out), 0
    for name, im in rows:
        d.text((10, y + 10), "%s  %d x %d" % (name, im.width, im.height), fill="#e8e4d8")
        out.paste(im.crop((0, 0, wide, im.height)), (0, y + 34))
        y += im.height + 34
    return out


def hour_at(hour):
    """One moment of the day as words -> colours, from the same table as the game."""
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "proof", "arcade", "kit", "world", "data", "hours.json")
    with open(here, encoding="utf-8") as f:
        rows = json.load(f)["hours"]
    k = max(i for i, r in enumerate(rows) if r["at"] <= hour % 24)
    one, two = rows[k], rows[(k + 1) % len(rows)]
    t = ((hour % 24) - one["at"]) / (((two["at"] - one["at"]) % 24) or 24)
    mixed = {}
    for w, v in one.items():
        if isinstance(v, str) and w != "name":
            c = b.hexa(v) + (b.hexa(two[w]) - b.hexa(v)) * t
            mixed[w] = "%02x%02x%02x" % tuple(int(round(float(x) * 255)) for x in np.ravel(c))
        else:
            mixed[w] = v if w == "name" else v + (two[w] - v) * t
    return mixed

"""The finished place in its folder: layers, ground, things and place.json.

    pack = make(folder, order)      reads raw/, joins, matches, cuts. pack.json as in place.json, pack.pictures {file: rgba}, pack.told [(how grave, picture, words)]
    write(pack, folder)             the PNGs (no side over 2048 px, together under 12 MB) and place.json
"""
import io
import json
import os
from types import SimpleNamespace

import numpy as np
from PIL import Image

import pic_key
import plc_ground
import plc_match
import plc_order
import plc_props
import plc_read
import plc_seam

SIDE, MOST = 2048, 11.5e6                  # px, bytes of all pictures together


def make(folder, order, say=lambda t: None):
    there, told, pictures = plc_read.files(folder), [], {}
    note = lambda name, some: told.extend((g, name, t) for g, t in some)
    (wide, high), side = plc_order.VIEW, order.get("light", "left")
    sky = plc_read.read(there["sky"][0], "sky", order)
    note("sky", sky.told + plc_match.lit(sky, side))
    air = plc_match.air_of(sky.rgba, side)
    layers, crest = [], {}
    for base in ("sky", "far", "middle", "trees", "near"):
        if base not in there:
            note(base, [(2, "there is no %s/raw/%s.png" % (folder, base))])
            continue
        say(base)
        raws = [sky] if base == "sky" else []
        for path in there[base][len(raws):]:
            raws.append(plc_read.read(path, os.path.splitext(os.path.basename(path))[0], order))
            note(raws[-1].name, raws[-1].told + plc_match.lit(raws[-1], side))
            if base == "sky":
                raws[-1].rgba = plc_match.same_sky(raws[-1].rgba, sky.rgba)
        rgba = _joined(base, raws, note)
        layers.append(_layer(base, rgba, air, note, pictures, crest))
    horizon = int(round(np.percentile(crest["far"], 80))) if "far" in crest else int(high * 0.57)
    js = {"format": 1, "name": os.path.basename(os.path.abspath(folder)), "view": [wide, high], "size": [wide * 3, high], "horizon": horizon,
          "light": {"from": air.start, "colour": plc_match.hexa(air.light), "shade": plc_match.hexa(air.shade)}, "haze": plc_match.hexa(air.haze), "layers": layers, "ground": {}, "props": []}
    if "ground" in there:
        say("ground")
        raw = plc_read.read(there["ground"][0], "ground", order)
        rgba, some = plc_match.matched(raw.rgba, "ground", air)
        g = plc_ground.strips(rgba)
        note("ground", raw.told + [(1, t) for t in some] + g.told)
        for n, im in g.pictures.items():
            pictures[n + ".png"] = im
            js["ground"][n] = n + ".png"
        js["ground"]["lip_px"] = g.lip
    else:
        note("ground", [(2, "there is no %s/raw/ground.png" % folder)])
    if "props" in there:
        say("props")
        js["props"] = _props(there["props"], order, air, side, note, pictures)
    else:
        note("props", [(1, "there is no %s/raw/props.png" % folder)])
    js["told"] = ["%s: %s" % (n, t) for g, n, t in sorted(told, key=lambda t: -t[0])]
    return SimpleNamespace(json=js, pictures=pictures, told=sorted(told, key=lambda t: -t[0]))


def _joined(base, raws, note):
    """All pictures of a layer in a row, and the last one goes on into the first."""
    rgba, first = raws[0].rgba, raws[0].rgba.shape[1]
    for r in raws[1:]:
        c = plc_seam.join(rgba, r.rgba, tuple(s * r.rgba.shape[1] / min(rgba.shape[1], r.rgba.shape[1]) for s in plc_seam.LAPS))
        rgba = c.rgba
        _seen(r.name, c, note)
    c = plc_seam.endless(rgba, tuple(s * first / rgba.shape[1] for s in plc_seam.LAPS))
    _seen(raws[0].name, c, note)
    wide = plc_order.VIEW[0]
    if base == "sky" and len(raws) == 1:
        note(base, [(0, "one sky stands still behind the whole way, the same clouds are always there. A second and a third go by slowly: order --more sky")])
    if base == "sky" and c.rgba.shape[1] < wide:                              # it stands still: once over the whole screen
        k = wide / c.rgba.shape[1]
        rows = int(c.rgba.shape[0] * k)
        return np.asarray(Image.fromarray(c.rgba).resize((wide, rows), Image.LANCZOS))[int((rows - c.rgba.shape[0]) * 0.55):][:c.rgba.shape[0]]
    seen = wide + plc_order.LAYERS[base]["depth"] * wide * 2
    if base != "sky" and base != "near" and c.rgba.shape[1] < seen * 0.8:
        note(base, [(0, "it goes on without a join, but the same things come again after %d px. A second picture makes it longer: order --more %s" % (c.rgba.shape[1], base))])
    return c.rgba


def _seen(name, c, note):
    if c.step > 1.6:
        note(name, [(1, "its ends do not fit, the join can be seen a little (%.1f times a usual step). LOOK in look.jpg. Ask: \"the left and the right end at the same height, nothing cut off there\"" % c.step)])


def crest_of(rgba):
    """The first row of each column that belongs to the body, not to a single twig."""
    there = rgba[..., 3] > 128
    body = there & np.roll(there, -8, 0) & np.roll(there, -24, 0)
    return np.where(body.any(0), body.argmax(0), len(rgba))


def _layer(base, rgba, air, note, pictures, crests):
    facts, high = plc_order.LAYERS[base], rgba.shape[0]
    entry = {"id": base, "files": [], "depth": facts["depth"], "y": 0, "loop": True}
    if base == "sky" and rgba.shape[1] > plc_order.VIEW[0] * 1.3:             # more than one picture: it goes by, very slowly, so another cloud comes
        entry["depth"] = plc_order.LONG_SKY
    if base != "sky":
        rgba, some = plc_match.matched(rgba, base, air)
        note(base, [(1, t) for t in some])
        crest = crest_of(rgba)
        middle, (least, most) = float(np.median(crest[crest < high] if base == "near" and (crest < high).any() else crest)) / high, facts["top"]      # before the eye there may be wide gaps
        by = int((least - middle if middle < least else most - middle if middle > most else 0) * high)
        if abs(by) > high * 0.02:
            note(base, [(0, "it stands too %s in the picture, I moved it by %d px. Ask: \"its upper edge at %d %% of the height\"" % ("high" if by > 0 else "low", abs(by), (least + most) * 50))])
            rgba = plc_seam._down(rgba, by) if by < 0 else np.concatenate([np.zeros((by,) + rgba.shape[1:], np.uint8), rgba[:-by]])
            crest = crest + by
        crests[base] = np.clip(crest, 0, high)
        rgba = _to_the_floor(rgba, base)
        haze = plc_match.haze_for(rgba, base, air)
        if haze >= 0.04:
            entry["haze"] = haze
        if facts.get("blur"):
            pre = rgba.astype(np.float32)
            pre[..., :3] *= pre[..., 3:] / 255
            pre = pic_key.blur(np.pad(pre, ((0, 0), (16, 16), (0, 0)), mode="wrap"), facts["blur"])[:, 16:-16]
            rgba, entry["blur"] = plc_seam.plain(pre), facts["blur"]
        rows = np.nonzero((rgba[..., 3] > 8).any(1))[0]
        entry["y"] = int(rows[0]) if len(rows) else 0
        rgba = pic_key.bleed(rgba[entry["y"]:])
    count = int(np.ceil(rgba.shape[1] / SIDE))
    cuts = [rgba.shape[1] * i // count for i in range(count + 1)]
    for i in range(count):
        entry["files"].append("%s_%d.png" % (base, i))
        pictures[entry["files"][-1]] = rgba[:, cuts[i]:cuts[i + 1]]
    return entry


def _to_the_floor(rgba, base):
    """The body of a layer goes down to the lower border: a strip that hangs in the air is painted on, its last colours running down."""
    low = rgba[..., 3] > 128
    last = len(rgba) - 1 - np.argmax(low[::-1], 0)
    if base == "near":
        by = len(rgba) - 1 - int(last[low.any(0)].max()) if low.any() else 0
        return plc_seam._down(rgba, by) if by > 2 else rgba
    if low[-1].mean() > 0.97:
        return rgba
    edge = pic_key.blur(np.where(low.any(0), last, np.median(last))[:, None].astype(np.float32), 20)[:, 0]
    under = np.clip((np.arange(len(rgba))[:, None] - edge[None] + 14) / 12, 0, 1)
    colour = pic_key.fill(rgba[..., :3].astype(np.float32), low)
    a = np.maximum(rgba[..., 3], np.uint8(under * 255))
    return np.dstack([np.uint8(np.where(low[..., None], rgba[..., :3], np.clip(colour, 0, 255))), a])


def _props(paths, order, air, side, note, pictures):
    names, found, things = {}, {}, {}
    for path in paths:
        name = os.path.splitext(os.path.basename(path))[0]
        raw = plc_read.read(path, name, order)
        rgba, some = plc_match.matched(raw.rgba, "props", air)
        mine = order.get(name) or ({} if name in ("props", "props_1") else None)
        if mine is None:
            note(name, [(1, "nobody ordered it, so I don't know what is on it and left it out. Order more things: order --more props --props \"...\"")])
            continue
        cut, told = plc_props.split(rgba, mine)
        note(name, raw.told + plc_match.lit(raw, side) + [(1, t) for t in some] + told)
        names.update(mine)
        found.update(cut)
    for n, im in found.items():
        tall, sway = order.get("set", {}).get(n + ".tall"), order.get("set", {}).get(n + ".sway")
        usual = plc_order.kind(names[n])
        im, short = plc_props.sized(im, usual[0] if tall is None else tall)
        if short > 1.25:
            note("props", [(0, "%s came small: it should be %.1f times larger. Order it alone or with fewer things" % (n, short))])
        things[n] = (im, plc_props.foot_of(im), usual[1] if sway is None else sway)
    if not things:
        return []
    sheets, entries = plc_props.packed(things)
    pictures.update({"props_%d.png" % i: s for i, s in enumerate(sheets)})
    return entries


# --- writing -----------------------------------------------------------------------------------------------------------------------------
def png(rgba, step=1):
    """The picture as PNG; step: so many levels of a colour become one, that saves much and is not seen under brush strokes."""
    a = rgba if step == 1 else np.dstack([np.uint8(np.clip(np.rint(rgba[..., :3] / step) * step, 0, 255)), rgba[..., 3]])
    a = np.where(a[..., 3:] > 0, a, a // 8 * 8)                                # under the clear parts nobody looks
    full = (a[..., 3] == 255).all()
    out = io.BytesIO()
    Image.fromarray(np.uint8(a[..., :3] if full else a)).save(out, "PNG", compress_level=6)
    return out.getvalue()


def write(pack, folder):
    """Answers the bytes of all pictures together."""
    data = {n: png(im) for n, im in pack.pictures.items()}
    for step in (2, 3, 4, 6):
        if sum(map(len, data.values())) <= MOST:
            break
        data = {n: png(im, step) for n, im in pack.pictures.items()}
    for old in os.listdir(folder):                                             # what an earlier cut left behind
        if old.endswith(".png") and old not in data:
            os.remove(os.path.join(folder, old))
    for n, d in data.items():
        with open(os.path.join(folder, n), "wb") as f:
            f.write(d)
    with open(os.path.join(folder, "place.json"), "w", encoding="utf-8") as f:
        json.dump(pack.json, f, ensure_ascii=False, indent=1)
    return sum(map(len, data.values()))

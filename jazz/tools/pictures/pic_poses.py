"""Way C: pictures of poses -> one sheet for SprSheet: <name>.png and <name>.json. Same size, feet on one line, steps at 60 a second.

    frames = read_list(path)                a folder with poses.json, or atlas.json of the Ghost sprite kit
    sheet, json, problems = make(frames, height, pixel)
poses.json: {"frames": [{"file": "slash_2.png", "clip": "sword_1", "phase": "active", "steps": 4}, ...]}, in the order they are shown. More words of a frame:
    "ms" instead of steps; "height" 0.7 (a crouch, next to 1 = standing); "lift" px above the ground; "x" the place between the feet in px of the picture
pixel=72: a real pixel hero, 72 px high with his outline: hard pixels, at most 24 colours for all frames together, no lonely pixels.
"""
import json
import math
import os
import re

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import pic_check
import pic_cut
import pic_key

COLOURS = 24
FINE = 4                # small pixels to a side of each finished one, they vote for its colour
CLIPS = {"idle": "idle stand ready", "walk": "walk", "run": "run sprint", "sword_1": "slash attack strike sword cut", "dash": "dash", "jump": "jump rise", "fall": "fall",
         "land": "land", "crouch": "crouch duck", "hurt": "hit hurt recoil", "ko": "ko die dead death", "aim": "aim shoot"}
PHASES = {"startup": "anticipation windup wind startup prepare", "active": "strike active contact smash", "recovery": "recovery recover follow end"}
USUAL = {"idle": "loop", "walk": "loop", "run": "loop", "fall": "loop", "crouch": "loop", "aim": "loop", "hurt": "stun", "ko": "stun", "land": "recovery"}
STEPS = {"startup": 4, "active": 3, "recovery": 8, "loop": 8, "stun": 9}


def named(name):
    """ "slash_1_anticipation" -> ("sword_1", "startup") """
    words = re.findall(r"[a-z]+", name.lower())
    exact = re.match(r"(sword_\d|[a-z]+)", name.lower())
    clip = next((c for c, all_ in CLIPS.items() for w in words if w in all_.split() and w not in ("strike",)), None) or (words[0] if words else "idle")
    clip = exact.group(1) if exact and exact.group(1).startswith("sword_") else clip
    phase = next((p for p, all_ in PHASES.items() for w in words[1:] if w in all_.split()), USUAL.get(clip, "active"))
    return clip, phase


def read_list(path):
    """[{"image", "name", "clip", "phase", "steps", ...}]. A folder without a list gets one from the names of its pictures."""
    folder = path if os.path.isdir(path) else os.path.dirname(path)
    if os.path.isdir(path):
        path = next((p for p in (os.path.join(folder, n) for n in ("poses.json", "sprite.json", "atlas.json")) if os.path.isfile(p)), None)
        if path is None:
            files = sorted(f for f in os.listdir(folder) if f.lower().endswith((".png", ".jpg", ".jpeg", ".webp")))
            rows = [dict(zip(("clip", "phase"), named(f)), file=f) for f in files]
            rows = [{"file": r["file"], "clip": r["clip"], "phase": r["phase"], "steps": STEPS.get(r["phase"], 4)} for r in rows]
            path = os.path.join(folder, "poses.json")
            with open(path, "w", encoding="utf-8") as f:
                f.write('{"frames": [\n ' + ",\n ".join(json.dumps(r) for r in rows) + "]}\n")
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    atlas = Image.open(os.path.join(folder, data["image"])).convert("RGBA") if "image" in data else None
    out = []
    for r in data.get("frames", []):
        r = dict(r)
        r["name"] = r.get("name") or os.path.splitext(r.get("file", "frame"))[0]
        clip, phase = named(r["name"])
        r.setdefault("clip", clip)
        r.setdefault("phase", phase)
        r["steps"] = max(1, int(round(float(r["ms"]) * 0.06))) if "steps" not in r and "ms" in r else int(r.get("steps", STEPS.get(r["phase"], 4)))
        if atlas is not None:                                       # cut out and laid on one line already: its pivot is the place of the feet
            r["image"] = atlas.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
            r.update(fixed=True, x=r["pivot"]["x"], ground=r["pivot"]["y"])
        else:
            r["image"] = Image.open(os.path.join(folder, r["file"]))
        out.append(r)
    return out


def _cut(frame):
    """The hero of one picture without crumbs: RGBA, and his box."""
    keyed = pic_key.clear_key(frame["image"])
    rgba = keyed.rgba.copy()
    labels, boxes = pic_key.parts(rgba[..., 3] > 60)
    if not boxes:
        raise ValueError("%s: there is nothing on the picture but the ground" % frame["name"])
    most = max(b[4] for b in boxes)
    crumbs = [i + 1 for i, b in enumerate(boxes) if b[4] < most * 0.004]
    rgba[..., 3][np.isin(labels, crumbs)] = 0
    rgba[..., 3][(labels == 0) & ~pic_key.grow((labels > 0) & ~np.isin(labels, crumbs), 3)] = 0
    ys, xs = np.nonzero(rgba[..., 3] >= 128)
    return keyed, rgba, (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def _middle(rgba, box, loop):
    """The place between the feet. In a loop, where the legs change, the middle of the trunk stands steadier."""
    a, high = rgba[..., 3] >= 128, box[3] - box[1]
    low = np.nonzero(a[box[3] - max(2, high // 8):box[3]].any(0))[0]             # a back foot on its toes counts too
    feet = (low[0] + low[-1] + 1) / 2
    if not loop:
        return feet
    trunk = np.nonzero(a[box[1] + int(high * 0.3):box[1] + int(high * 0.5)])[1]
    return float(np.median(trunk))


def make(frames, height=256, pixel=0):
    problems, cut = [], []
    for f in frames:
        keyed, rgba, box = _cut(f)
        problems += [p.replace("ground:", f["name"] + ":", 1) for p in _ground(keyed)]
        if min(box[0], box[1], rgba.shape[1] - box[2], rgba.shape[0] - box[3]) <= 1 and not f.get("fixed"):
            problems.append("%s: cut off by the border of the picture. Ask: \"the whole figure and weapon, with empty space around\"." % f["name"])
        cut.append((f, rgba, box))
    stand = next((c for c in cut if c[0]["clip"] == "idle"), cut[0])
    tall, first = stand[2][3] - stand[2][1], stand[1]
    goal = (pixel - 2) if pixel else min(height, tall)
    done = []
    for f, rgba, box in cut:
        k, off = goal / tall, pic_check.bigger(rgba, first)
        if "height" in f:
            k = goal * f["height"] / (box[3] - box[1])
        elif not f.get("fixed") and not 0.86 < off < 1.16:
            k /= off
            problems.append("%s: he is drawn %.2f times as big as in %s; I brought him to the same size. If that is wrong (he kneels, he is hidden), give this frame its \"height\"." % (f["name"], off, stand[0]["name"]))
        drift = pic_check.strange_colours(rgba, [first], 0.0004)
        if drift > 13:
            problems.append("%s: his colours are not those of %s (%d away). Ask: \"exactly the colours of the reference\"." % (f["name"], stand[0]["name"], drift))
        x = f.get("x", _middle(rgba, box, f["phase"] == "loop"))
        ground = f.get("ground", box[3]) + f.get("lift", 0)
        part = np.pad(rgba[box[1]:box[3], box[0]:box[2]], ((4, 4), (4, 4), (0, 0)))
        fine = k * (FINE if pixel else 1)
        small = pic_key.resized(part, fine)
        done.append([f, small, (x - box[0] + 4) * k, (ground - box[1] + 4) * k])
    palette = []
    if pixel:
        palette, tables = _palette([d[1] for d in done])
        face = None
        for d in sorted(done, key=lambda d: d[0] is not stand[0]):  # the one that stands comes first
            d[1], (d[2], d[3]), face, eye = _pixels(d[1], palette, tables, d[2], d[3], face)
            if d[0] is stand[0] and eye is None:
                problems.append("picture: I found no eye on %s, so no frame has one. Fine under a visor; else ask: \"one clear dark eye\"." % d[0]["name"])
            elif eye is None and face is not None:
                problems.append("%s: I found no eye in his face, he would blink there. Set one dark pixel by hand, or take more pixels (--pixel 72)." % d[0]["name"])
        problems += ["picture: %d px of a hero for %d pixels; ask for pictures at least three times as high." % (tall, pixel)] if tall < pixel * 3 else []
    image, js = _sheet(done)
    js.update(height_px=int(round(goal + (2 if pixel else 0))), palette=["%02x%02x%02x" % tuple(int(v) for v in c) for c in palette], ground="clear")
    return image, js, problems


def _ground(keyed):
    return pic_cut.ground_problems(keyed, "green" if keyed.key == "green" else "pink")


def _sheet(done):
    """Puts the frames on shelves and writes where they lie."""
    clips, times, steps, rects = {}, {}, {}, []
    trimmed = []
    for f, a, x, y in done:
        ys, xs = np.nonzero(a[..., 3] > 0)
        x0, y0 = xs.min(), ys.min()
        trimmed.append((f, a[y0:ys.max() + 1, x0:xs.max() + 1], int(round(x - x0)), int(round(y - y0))))
    wide = min(4096, max(max(t[1].shape[1] for t in trimmed) + 2, int(math.sqrt(sum((t[1].shape[0] + 2) * (t[1].shape[1] + 2) for t in trimmed)) * 1.3)))
    x = y = line = 0
    for _, a, _, _ in trimmed:
        h, w = a.shape[:2]
        if x + w + 1 > wide:
            x, y, line = 0, y + line + 1, 0
        rects.append((x, y, w, h))
        x, line = x + w + 1, max(line, h)
    image = np.zeros((y + line, max(r[0] + r[2] for r in rects), 4), np.uint8)
    for (f, a, fx, fy), (x, y, w, h) in zip(trimmed, rects):
        image[y:y + h, x:x + w] = a
        clips.setdefault(f["clip"], {}).setdefault(f["phase"], []).append([x, y, w, h, fx, fy])
        times.setdefault(f["clip"], {}).setdefault(f["phase"], []).append(f["steps"])
    for clip, phases in times.items():
        for phase, n in phases.items():
            steps.setdefault(clip, {})[phase] = sum(n)
            phases[phase] = [round(sum(n[:i]) / sum(n), 4) for i in range(len(n))]
    clips = dict(sorted(clips.items(), key=lambda c: c[0] != "idle"))          # SprSheet shows the first one where a clip is missing
    return image, {"begins": True, "clips": clips, "times": times, "steps": steps}


# --- a real pixel hero ------------------------------------------------------------------------------------------------------------------
def _eye(rgb):
    """Colours in a space nearer to the eye: brightness and two axes."""
    rgb = np.asarray(rgb, np.float32)
    return np.stack([rgb @ np.array([0.30, 0.59, 0.11], np.float32) * 1.2, rgb[..., 0] - rgb[..., 1], (rgb[..., 2] - rgb[..., 1]) * 0.7], -1)


def _palette(pictures):
    """One palette for all frames: the outline and up to 23 colours; small strong colours (an eye, a buckle) get a place too."""
    px = np.concatenate([p[p[..., 3] > 200][:, :3] for p in pictures]).astype(np.float32)
    ids, back, count = np.unique((px // 12) @ np.array([529, 23, 1], np.float32), return_inverse=True, return_counts=True)
    mean = np.stack([np.bincount(back, px[:, i]) / count for i in range(3)], 1)
    keep = count > max(3, len(px) * 0.0004)
    mean, count = mean[keep], count[keep].astype(np.float32)
    eye, chosen = _eye(mean), [int(count.argmax())]
    for _ in range(min(COLOURS - 1, len(mean)) - 1):               # each new one: far from the others, and there is something of it
        far = np.min([np.linalg.norm(eye - eye[c], axis=1) for c in chosen], 0)
        if far.max() < 9:
            break
        chosen.append(int((far * count ** 0.25).argmax()))
    pal = mean[chosen]
    for _ in range(8):
        near = np.linalg.norm(eye[:, None] - _eye(pal)[None], axis=2).argmin(1)
        pal = np.stack([np.average(mean[near == i], 0, count[near == i]) if (near == i).any() else pal[i] for i in range(len(pal))])
    share = np.bincount(near, count, len(pal)) / count.sum()
    dark = pal[_eye(pal)[:, 0].argmin()]
    pal = np.rint(np.vstack([dark * 0.45, pal]))
    return pal, np.concatenate([[0], np.clip((0.03 / np.maximum(share, 1e-4)) ** 0.25, 1, 2.2)])


def _the_eye(may, colours, mask, face):
    """An eye is one pixel and loses every vote: it comes back, once in a frame. may: how dark each place is that looks like one (0: does not).
    The figure that stands shows where it is: high up and in front. Then (y, x) and the face round it; in the other frames it is where the same face is."""
    round_ = lambda y, x: np.pad(np.where(mask[..., None], colours, 0), ((4, 4), (4, 4), (0, 0)))[y:y + 9, x:x + 9]
    spots = np.argwhere(may > 0)
    if face is None:
        rows = np.nonzero(mask.any(1))[0]
        top, high = rows[0], len(rows)
        head = np.nonzero(mask[top + int(0.04 * high):top + int(0.26 * high)])[1]
        spots = [s for s in spots if 0.04 * high < s[0] - top < 0.26 * high and s[1] > (head.min() + head.max()) / 2]
        spot = max((tuple(s) for s in spots), key=lambda s: may[s], default=None)
        return spot, None if spot is None else round_(*spot)
    spots = [s for s in spots if s[0] < np.nonzero(mask.any(1))[0].mean()]
    off = [float(np.abs(round_(*s) - face).mean()) for s in spots]
    return tuple(spots[int(np.argmin(off))]) if off and min(off) < 75 else None, face


def _pixels(fine, palette, weight, x, y, face=None):
    """Four times four small pixels vote for one. The grid lies so that the feet stand on a full pixel. face: what _the_eye gave for the figure that stands."""
    ox, oy = int(round(x * FINE)) % FINE, int(round(y * FINE)) % FINE
    left, top = (FINE - ox) % FINE + 2 * FINE, (FINE - oy) % FINE + 2 * FINE
    h, w = fine.shape[0] + top, fine.shape[1] + left
    a = np.pad(fine, ((top, (-h) % FINE + 2 * FINE), (left, (-w) % FINE + 2 * FINE), (0, 0)))
    flat = np.asarray(Image.fromarray(pic_key.bleed(a)[..., :3]).filter(ImageFilter.MedianFilter(5)), np.float32)      # brush strokes would become noise
    near = np.linalg.norm(_eye(flat)[:, :, None] - _eye(palette[1:])[None, None], axis=3).argmin(2) + 1
    h, w = a.shape[0] // FINE, a.shape[1] // FINE
    cell = lambda v: v.reshape(h, FINE, w, FINE).swapaxes(1, 2).reshape(h, w, -1)
    solid, near = cell(a[..., 3] / 255.0), cell(near)
    votes = np.stack([((near == i) * solid).sum(2) * weight[i] for i in range(len(palette))], 2)
    mask, best = solid.mean(2) > 0.42, votes.argmax(2)
    labels, boxes = pic_key.parts(mask)
    mask &= ~np.isin(labels, [i + 1 for i, b in enumerate(boxes) if b[4] < max(5, mask.sum() * 0.006)])
    around = lambda v, by=pic_key.NEIGHBOURS: np.stack([np.roll(v, o, (0, 1)) for o in by])
    hole = ~mask & (around(mask).sum(0) >= 7)
    best[hole] = np.where(around(mask), around(best), 0).max(0)[hole]
    mask |= hole
    for _ in range(2):                                              # a pixel that has no neighbour of its colour takes the colour that is most around it
        ring = np.where(around(mask), around(best), -1)
        lonely = mask & ((ring == best).sum(0) == 0)
        most = np.stack([(ring == i).sum(0) for i in range(len(palette))], 2).argmax(2)
        best = np.where(lonely, most, best)
    # what could be an eye: one dark place, all around it plain and much lighter
    light = np.where(solid > 0.9, cell(_eye(pic_key.bleed(a)[..., :3])[..., 0]), 999)
    white = np.where(light < 900, light, 0).max(2)
    ring, light = around(light.mean(2), [(y, x) for y in (-2, 0, 2) for x in (-2, 0, 2) if x or y]), np.percentile(light, 25, axis=2)          # it can lie across two pixels
    usual = np.median(ring, 0)
    may = mask & (usual < 250) & (usual - light > 65) & (ring - light > 30).all(0) & ((np.abs(ring - usual) < 35).sum(0) >= 4) & (light <= around(light).min(0))
    white = np.clip(np.maximum(white, around(white).max(0)) - usual, 0, 150)      # the white of an eye beside it: that is one
    spot, face = _the_eye(np.where(may, usual - light + 2 * white, 0), flat.reshape(h, FINE, w, FINE, 3).mean((1, 3)), mask, face)
    if spot:
        best[spot] = 0
    line = ~mask & around(mask, [(0, 1), (1, 0), (0, -1), (-1, 0)]).any(0)
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = palette[np.where(line, 0, best)]
    out[..., 3] = np.where(mask | line, 255, 0)
    out[out[..., 3] == 0] = 0
    return out, ((x * FINE + left) / FINE, (y * FINE + top) / FINE + 1), face, spot


def look(image, js, wide=1500):
    """All frames on grey, on one ground line, with their names; pixel heroes also three times as large."""
    frames = [(c, p, i, f) for c, ps in js["clips"].items() for p, fs in ps.items() for i, f in enumerate(fs)]
    k = 3 if js["palette"] else min(1.0, 420 / max(f[3] for *_, f in frames))
    up, down = int(max(f[5] for *_, f in frames) * k), int(max(f[3] - f[5] for *_, f in frames) * k)
    spots, x, y = [], 14, 16
    for c, p, i, f in frames:
        w = max(int(f[2] * k), 96) + 14
        if x + w > wide:
            x, y = 14, y + up + down + 34
        spots.append((x, y))
        x += w
    paper = Image.new("RGB", (wide, y + up + down + 24 + (up // 3 + 30 if js["palette"] else 0)), (128, 128, 128))
    d, sheet, tx = ImageDraw.Draw(paper), Image.fromarray(image), 14
    for (c, p, i, f), (x, y) in zip(frames, spots):
        part = sheet.crop((f[0], f[1], f[0] + f[2], f[1] + f[3]))
        big = part.resize((max(1, round(f[2] * k)), max(1, round(f[3] * k))), Image.NEAREST if js["palette"] else Image.LANCZOS)
        ground = y + up
        d.line([x, ground, x + big.width, ground], fill=(90, 90, 90))
        paper.paste(big, (x, ground - round(f[5] * k)), big)
        d.line([x + f[4] * k, ground, x + f[4] * k, ground + 6], fill=(255, 40, 40), width=2)
        d.text((x, ground + down + 4), "%s %s %d" % (c, p, i + 1), fill=(255, 255, 255))
        if js["palette"] and tx + f[2] < wide:                      # the true size
            paper.paste(part, (tx, paper.height - 8 - f[5]), part)
            tx += f[2] + 8
    return paper

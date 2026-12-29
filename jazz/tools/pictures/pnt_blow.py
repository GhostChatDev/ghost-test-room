#!/usr/bin/env python3
"""Own drawings for a blow of a painted figure (kit paint): makes the folder  <figure>/blows/<blow>/  with 01.png, 02.png ... and timing.txt.

  python3 tools/pictures/pnt_blow.py my_drawings/ --figure game/art/kesra --blow reed_1 --startup 2 --active 2 --recovery 2 --tall 480
  python3 tools/pictures/pnt_blow.py --check game/art/kesra/blows/reed_1

The drawings are taken in the order of their names. They look to the right, have a see-through background and are all of one size, as a drawing
program writes the layers of one paper. --startup, --active, --recovery say how many of them belong to which part; the first active one is the contact.
--tall: px from sole to crown when the figure stands. --feet x,y: where it stands on the paper; left out: under the middle of the lowest pixels of the first drawing.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image

PHASES = ("startup", "active", "recovery")
MOST = 640          # px: a figure is never kept taller than this
FLOOR = 0.05        # of its height: a standing foot may be so far from the line of the floor


def load(paths):
    """-> pictures, complaints"""
    out, told = [], []
    for p in paths:
        i = Image.open(p)
        clear = "A" in i.getbands() or "transparency" in i.info
        i = i.convert("RGBA")
        a = np.asarray(i)[..., 3]
        name = os.path.basename(p)
        if not clear or a.min() > 250:
            told.append("%s: the background is not see-through" % name)
        elif a.max() < 40:
            told.append("%s: there is nothing on it" % name)
        out.append(i)
    if len({i.size for i in out}) > 1:
        told.append("the drawings are not all of one size: " + ", ".join(sorted({"%dx%d" % i.size for i in out})))
    return out, told


def feet_of(img):
    """Under the middle of the lowest pixels."""
    a = np.asarray(img)[..., 3] > 100
    ys, xs = np.nonzero(a)
    if len(ys) == 0:
        return img.width / 2, img.height
    low = ys.max()
    near = xs[ys > low - max(4, img.height * 0.03)]
    return float((near.min() + near.max()) / 2), float(low + 1)


def write(imgs, counts, folder, tall, feet):
    """Cuts what is empty on all of them, makes them small enough, writes drawings and timing.txt."""
    boxes = [i.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox() or (0, 0, 1, 1) for i in imgs]
    box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    k = min(1.0, MOST / tall)
    os.makedirs(folder, exist_ok=True)
    for f in os.listdir(folder):
        if f[:2].isdigit() and f.endswith((".png", ".webp")):
            os.remove(os.path.join(folder, f))
    for n, i in enumerate(imgs):
        i = i.crop(box)
        if k < 1.0:
            i = i.resize((max(1, round(i.width * k)), max(1, round(i.height * k))), Image.LANCZOS)
        i.save(os.path.join(folder, "%02d.png" % (n + 1)), optimize=True)
    lines = ["// made by tools/pictures/pnt_blow.py", "tall %d" % round(tall * k), "feet %d %d" % (round((feet[0] - box[0]) * k), round((feet[1] - box[1]) * k))]
    n = 1
    for p in PHASES:
        lines.append(" ".join([p] + [str(n + j) for j in range(counts[p])]))
        n += counts[p]
    with open(os.path.join(folder, "timing.txt"), "w") as f:
        f.write("\n".join(lines) + "\n")


def read_timing(folder):
    out, told = {}, []
    path = os.path.join(folder, "timing.txt")
    if not os.path.exists(path):
        return out, ["timing.txt is missing"]
    with open(path, encoding="utf-8") as f:
        lines = f.readlines()
    for line in lines:
        w = line.split("//")[0].split()
        if not w:
            continue
        if w[0] not in PHASES + ("tall", "feet"):
            told.append('timing.txt does not know "%s"' % line.strip())
            continue
        try:
            out[w[0]] = [int(float(x)) for x in w[1:]]
        except ValueError:
            told.append('timing.txt: "%s" has a word where a number belongs' % line.strip())
    return out, told


def check(folder):
    """What is wrong with a finished folder, in plain words."""
    t, told = read_timing(folder)
    if not t:
        return told
    if len(t.get("tall", [])) != 1 or len(t.get("feet", [])) != 2:
        told.append("timing.txt must say  tall <px>  and  feet <x> <y>")
        return told
    if not t.get("active"):
        told.append("no contact picture: the line  active  must name at least one drawing")
    if not t.get("startup"):
        told.append("no wind-up: without a drawing in  startup  nobody sees the blow coming")
    imgs = {}
    for n in sorted({n for p in PHASES for n in t.get(p, [])}):
        p = os.path.join(folder, "%02d.png" % n)
        if not os.path.exists(p):
            told.append("there is no drawing %02d.png" % n)
        else:
            imgs[n] = p
    got, more = load(imgs.values())
    told += more
    tall = t["tall"][0]
    px = sum(i.width * i.height * 4 for i in got)
    if tall > MOST:
        told.append("too large: the figure is %d px tall in them, %d is enough" % (tall, MOST))
    if px > 12 * 2 ** 20:
        told.append("too large: together they take %.1f MB of picture memory, 12 is the most for one blow" % (px / 2 ** 20))
    masks = {}
    for n, i in zip(imgs, got):
        a = np.asarray(i)[..., 3] > 100
        ys = np.nonzero(a.any(1))[0]
        if len(ys):
            off = (ys.max() + 1 - t["feet"][1]) / tall
            if off > FLOOR:
                told.append("%02d.png: it goes %d px through the floor" % (n, ys.max() + 1 - t["feet"][1]))
        masks[n] = a
    a, b = t.get("startup", [])[-1:], t.get("active", [])[:1]
    if a and b and a[0] in masks and b[0] in masks and masks[a[0]].shape == masks[b[0]].shape:
        both = (masks[a[0]] & masks[b[0]]).sum() / max(1, (masks[a[0]] | masks[b[0]]).sum())
        if both > 0.85:
            told.append("the last drawing before the contact and the contact have nearly the same outline (%d %%): the blow can't be seen" % round(both * 100))
    return told


def main(argv=None):
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("drawings", nargs="*", help="a folder, or the files in their order")
    a.add_argument("--check", help="only look at a finished folder")
    a.add_argument("--figure")
    a.add_argument("--blow")
    a.add_argument("--startup", type=int, default=2)
    a.add_argument("--active", type=int, default=1)
    a.add_argument("--recovery", type=int, default=2)
    a.add_argument("--tall", type=float)
    a.add_argument("--feet")
    o = a.parse_args(argv)
    if o.check:
        told = check(o.check)
    else:
        if not (o.drawings and o.figure and o.blow and o.tall):
            a.error("say the drawings, --figure, --blow and --tall")
        files = o.drawings
        if len(files) == 1 and os.path.isdir(files[0]):
            files = [os.path.join(files[0], f) for f in sorted(os.listdir(files[0])) if f.lower().endswith((".png", ".webp"))]
        counts = {p: getattr(o, p) for p in PHASES}
        if sum(counts.values()) != len(files):
            print("told: there are %d drawings, but startup, active and recovery name %d" % (len(files), sum(counts.values())))
            return 1
        if counts["active"] < 1:
            print("told: no contact picture: --active must be at least 1")
            return 1
        imgs, told = load(files)
        if told:
            for t in told:
                print("told:", t)
            return 1
        feet = tuple(float(v) for v in o.feet.split(",")) if o.feet else feet_of(imgs[0])
        folder = os.path.join(o.figure, "blows", o.blow)
        write(imgs, counts, folder, o.tall, feet)
        told = check(folder)
        print("%s: %d drawings" % (folder, len(files)))
    for t in told:
        print("told:", t)
    if not told:
        print("nothing is wrong")
    return 1 if told else 0


if __name__ == "__main__":
    sys.exit(main())

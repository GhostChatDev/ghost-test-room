"""A raw picture as a picture maker delivers it -> a clean one in the size of the place, and what was wrong with it, in plain words.

    r = read(path, "far", order)       r.rgba (uint8, VIEW high, colour goes on under the clear edge), r.told [(how grave, words)], r.name, r.base
    files(folder)                      {"far": [path of far.*, far_2.*, ...], ...}: what lies in raw/

Mended here and only told: a frame round the picture, lines, letters, another size, a ground colour that is not even. Never mended: light from the wrong side,
things that are cut off. "grave" 2: make this picture again; 1: look at it; 0: for your information.
"""
import glob
import os
from types import SimpleNamespace

import numpy as np
from PIL import Image

import pic_key
import pic_litter
import plc_order
import plc_seam

ENDINGS = (".png", ".jpg", ".jpeg", ".webp")
FULL = ("sky",)                         # these have no ground colour


def files(folder):
    out = {}
    for name in plc_order.PICTURES:
        some = [p for p in glob.glob(os.path.join(glob.escape(folder), "raw", name + "*")) if os.path.splitext(p)[1].lower() in ENDINGS]
        number = lambda p: os.path.splitext(os.path.basename(p))[0][len(name):]
        some = {number(p): p for p in some if number(p) == "" or number(p)[:1] == "_" and number(p)[1:].isdigit()}
        if some:
            out[name] = [some[n] for n in sorted(some, key=lambda n: int(n[1:] or 1) if n else 1)]
    return out


def find_frame(rgb):
    """How many px on each side (left, top, right, bottom) are a frame or a plain border; zeros when there is none. Three sides at least must have one."""
    small = plc_seam.lab(np.uint8(rgb))
    out = []
    for turn in range(4):                                                # left, top, right, bottom: always looked at from the left
        a = [small, small.transpose(1, 0, 2), small[:, ::-1], small[::-1].transpose(1, 0, 2)][turn]
        most = max(4, int(a.shape[1] * 0.07))
        s = np.linalg.norm(np.diff(a[:, :most + 3], axis=1), axis=2)
        s = np.maximum(s[:, 1:], s[:, :-1])                               # a soft line takes two px
        line = np.nonzero((s > 0.05).mean(0) > 0.82)[0]
        out.append(int(line[-1]) + 3 if len(line) else 0)
    return out if sum(1 for v in out if v) >= 3 else [0, 0, 0, 0]


def words(boxes, some, least=3):
    """Of the parts that look like letters only those that stand beside each other like a word. A blade of grass alone is none."""
    out = set()
    row = sorted((boxes[i] + [i] for i in some if boxes[i][3] - boxes[i][1] > 5), key=lambda b: b[0])
    for b in row:
        word, end = [b], b[2]
        for c in row:
            tall = max(b[3] - b[1], 1)
            if c[0] >= end - tall * 0.3 and c[0] - end < 1.1 * tall and abs(c[1] + c[3] - b[1] - b[3]) < 1.1 * tall and c is not b:
                word.append(c)
                end = c[2]
        if len(word) >= least:
            out |= {c[5] for c in word}
    return out


def beside(boxes, some):
    """The rest of a word: dots, thin letters, whatever small thing stands in its row. Adds them to `some`."""
    some = set(some)
    while True:
        more = set()
        for i, b in enumerate(boxes):
            for j in some if i not in some else ():
                c = boxes[j]
                tall = max(c[3] - c[1], 1)
                if b[3] - b[1] < 1.7 * tall and b[2] - b[0] < 3 * tall and max(b[0] - c[2], c[0] - b[2]) < 2.6 * tall and b[1] > c[1] - 0.7 * tall and b[3] < c[3] + 0.7 * tall:
                    more.add(i)
                    break
        if not more:
            return some
        some |= more


def drop_lines(rgba):
    """Clears a frame or lines that run through nearly the whole picture; trunks and twigs stay. True when there were some."""
    solid, found = rgba[..., 3] > 40, False
    for a, solid_ in ((rgba, solid), (rgba.transpose(1, 0, 2), solid.T)):
        full = solid_.mean(0)
        most = max(4, solid_.shape[1] // 140)
        run = np.diff(np.pad(full > 0.86, 1).astype(np.int8))
        for x0, x1 in zip(np.nonzero(run == 1)[0], np.nonzero(run == -1)[0]):
            beside = max(full[max(x0 - 4, 0)] if x0 > 3 else 0, full[min(x1 + 3, len(full) - 1)] if x1 + 3 < len(full) else 0)
            if x1 - x0 <= most and beside < 0.5:
                a[:, max(x0 - 2, 0):x1 + 2, 3] = 0
                found = True
    return found


def painted_letters(rgb):
    """A mask of letters that stand on a full picture (a signature, a title); empty when there are none."""
    k = max(1, rgb.shape[0] // 700)
    light = plc_seam.lab(np.uint8(rgb[::k, ::k]))[..., 0]
    off = light - pic_key.blur(light, 14)
    for sign in (1, -1):
        mask = off * sign > 0.11
        if mask.mean() > 0.2 or not mask.any():
            continue
        labels, boxes = pic_key.parts(mask)
        fake = np.dstack([np.uint8(rgb[::k, ::k]), np.uint8(mask * 255)])
        some = words(boxes, pic_litter.letters(fake, labels, boxes), 4)
        if some:
            found = pic_key.grow(np.isin(labels, [i + 1 for i in beside(boxes, some)]), 3)
            return np.asarray(Image.fromarray(np.uint8(found) * 255).resize(rgb.shape[1::-1], Image.NEAREST)) > 0
    return np.zeros(rgb.shape[:2], bool)


def clean_rim(rgba, key):
    """Soft edges, thin leaves and small gaps carry some of the ground colour. It is taken out of each px that has more of it than the cleanest ones close by.
    What is no more pink than earth or bark stays as it is, and so does a large thing that is violet all over."""
    a, px = rgba[..., 3], rgba[..., :3].astype(np.float32)
    much = np.minimum(px[..., 0], px[..., 2]) - px[..., 1] if key == "pink" else px[..., 1] - np.maximum(px[..., 0], px[..., 2])
    n = np.exp(-np.clip(much, -40, 80) / 9) * (a > 200)
    here = pic_key.blur(much * n, 5) / np.maximum(pic_key.blur(n, 5), 1e-6)
    usual = 6 if key == "pink" else 24
    sure = np.clip((much - usual - 4) / 18, 0, 1)                                 # a little pink: down to what is usual; much of it: down to what is beside it
    goal = np.maximum(here, usual) * (1 - sure) + here * sure
    t = np.where(a > 0, np.clip((much - goal - 4 * (1 - sure)) / (255 - goal), 0, 0.9), 0)[..., None]
    out = (px - t * np.float32([255, 0, 255] if key == "pink" else [0, 255, 0])) / (1 - t)
    return np.dstack([np.uint8(np.clip(out + 0.5, 0, 255)), a])


def _scaled(rgba, size):
    im = Image.fromarray(rgba)
    if (np.asarray(rgba[..., 3]) == 255).all():
        return np.asarray(im.resize(size, Image.LANCZOS))
    return pic_key._moved(rgba, size, lambda i, s: i.resize(s, Image.LANCZOS))


def _whole_frame(im, name, told):
    rgb = np.asarray(im.convert("RGB"), np.float32)
    frame = find_frame(rgb)
    if any(frame) and name != "ground" or sum(1 for v in frame if v) == 4:
        l, t, r, b = frame
        im = im.crop((l, t, im.width - r, im.height - b))
        told.append((0, "there was a frame round the picture, I cut it off. Ask next time: \"no border, no frame\""))
    return im


def read(path, name, order, high=None):
    told, base, high = [], name.split("_")[0], high or plc_order.VIEW[1]
    im = _whole_frame(Image.open(path).convert("RGBA"), base, told)
    wide, tall = im.size
    if base != "props" and wide / tall < 1.45:
        told.append((1, "it is %d x %d, not wide enough: the same things come back soon. Ask for a picture of 16:9" % (wide, tall)))
    if tall < high * 0.62:
        told.append((1, "it came small (%d px high), I blew it up %.1f times, so it is soft. Ask for the largest size there is" % (tall, high / tall)))
    if base in FULL:
        rgba = np.asarray(im)
        written = painted_letters(rgba[..., :3].astype(np.float32))
        if written.any():
            rgba = np.dstack([np.uint8(pic_key.fill(rgba[..., :3].astype(np.float32), ~written)), rgba[..., 3]])
            told.append((1, "there were letters in it, I painted over them. LOOK at the place. Ask: \"no text, no signature\""))
    else:
        out = pic_key.clear_key(im)
        rgba = out.rgba.copy()
        if out.key == "other" or out.key != "clear" and out.notes["border"] < 0.03:
            told.append((2, "there is no flat ground colour round the things, so I can't cut them out. Ask again: \"the background is ONE flat solid %s, up to the upper border\"" % plc_order.KEYS[order.get("key", "pink")][0]))
        elif out.notes["uneven"] > 45 or out.notes["noise"] > 40:
            Image.fromarray(rgba).save(os.path.join(os.path.dirname(path), name + "_cut.png"), compress_level=1)
            told.append((0, "the ground colour is not even; I took it away as it is. LOOK at the edges in raw/%s_cut.png. Ask: \"one flat colour, no gradient\"" % name))
        if base != "ground" and drop_lines(rgba):
            told.append((0, "there were lines or a frame in it, I took them away. Ask: \"no lines, no frame\""))
        rgba = pic_key.bleed(clean_rim(_without_crumbs(rgba, told), order.get("key", "pink")))
    if tall != high:
        rgba = _scaled(rgba, (max(1, round(wide * high / tall)), high))
    return SimpleNamespace(rgba=rgba, told=told, name=name, base=base)


def _without_crumbs(rgba, told):
    """Letters and specks that hang in the air are no part of the picture."""
    labels, boxes = pic_key.parts(rgba[..., 3] > 40)
    if not boxes:
        return rgba
    signs = set(pic_litter.letters(rgba, labels, boxes))
    a_word = words(boxes, signs)
    if a_word:
        signs |= beside(boxes, a_word)
        told.append((0, "there were letters or numbers on it, I took them away. Ask: \"no text, no labels\""))
    tiny = 2.2e-6 * rgba.shape[0] * rgba.shape[1]
    gone = np.zeros(len(boxes) + 1, bool)
    gone[1:] = [i in signs or b[4] < tiny for i, b in enumerate(boxes)]
    out = rgba.copy()
    out[..., 3][gone[labels]] = 0
    return pic_key.bleed(out) if signs else out

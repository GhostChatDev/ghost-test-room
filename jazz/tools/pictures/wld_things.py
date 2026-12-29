"""The things a place text can ask for: what each is called, which words it takes, and how it is painted into a small picture of its own.

    paint("willow", {"high": "700"}, rng)  -> Thing(pic, foot, sway, glows, lamps, smoke, posts)      the picture is cut to what is painted
    WORDS                                  what each kind understands: {kind: {word: (usual, what it means)}}
"""
import math
from types import SimpleNamespace

import numpy as np

import wld_brush as b
import wld_built as w
import wld_grow as g
import wld_yard
import wld_stone
import wld_herb
import wld_stroke
import wld_more

LEAVES, BARKS, WOODS, STONES, ROOFS = (", ".join(d) for d in (g.LEAF, g.BARK, w.WOOD, w.STONE, w.THATCH))
WORDS = {
    "willow": {"high": (740, "px, with a hero of 240"), "wide": (760, "px"), "leaf": ("willow", LEAVES), "bark": ("brown", BARKS), "lean": (0.06, "-0.3 to 0.3")},
    "tree": {"high": (700, "px"), "wide": (680, "px"), "leaf": ("green", LEAVES), "bark": ("brown", BARKS), "lean": (0.03, "-0.3 to 0.3")},
    "birch": {"high": (720, "px"), "leaf": ("willow", LEAVES), "lean": (0.04, "-0.3 to 0.3")},
    "dead_tree": {"high": (560, "px"), "bark": ("gray", BARKS), "lean": (0.1, "-0.3 to 0.3")},
    "reeds": {"high": (330, "px"), "wide": (260, "px"), "tails": ("cat", "cat, plume or none"), "count": (46, "how many")},
    "bush": {"high": (130, "px"), "wide": (240, "px"), "leaf": ("green", LEAVES), "bloom": ("none", "none, or the colour of its flowers as six signs: e8b8c8")},
    "fern": {"high": (140, "px"), "leaf": ("green", LEAVES)},
    "flowers": {"high": (90, "px"), "wide": (200, "px"), "kind_of": ("marigold", "marigold, daisy, iris, bell, foxglove"), "count": (9, "how many"), "grass": ("green", ", ".join(g.GRASS))},
    "lily": {"wide": (300, "px"), "count": (9, "how many")},
    "roots": {"high": (200, "px"), "wide": (420, "px"), "bark": ("brown", BARKS)},
    "house": {"high": (720, "px"), "wide": (760, "px"), "roof": ("straw", ROOFS), "wood": ("brown", WOODS), "stilts": (0.24, "how much of its height the stilts are, 0.05 to 0.4")},
    "boat": {"wide": (480, "px"), "wood": ("brown", WOODS), "stripe": ("a8503c", "colour, six signs"), "mast": ("no", "yes: a lantern on a mast")},
    "lamp": {"high": (330, "px"), "wood": ("brown", WOODS)},
    "fence": {"high": (110, "px"), "wide": (320, "px"), "wood": ("gray", WOODS), "posts": (4, "how many")},
    "nets": {"high": (220, "px"), "wide": (280, "px")},
    "barrel": {"high": (104, "px"), "wood": ("brown", WOODS)},
    "crate": {"high": (92, "px"), "wood": ("gray", WOODS)},
    "sign": {"high": (230, "px"), "wood": ("brown", WOODS)},
    "rock": {"high": (150, "px"), "wide": (240, "px"), "stone": ("gray", STONES), "moss": (0.5, "0 to 1"), "leaf": ("green", "colour of the moss: " + LEAVES)},
    "tower": {"high": (980, "px"), "wide": (300, "px"), "stone": ("blue", STONES), "moss": (0.4, "0 to 1"), "broken": (0.55, "0 whole, 1 very"), "lean": (0.05, "-0.2 to 0.2"), "windows": (3, "how many"), "leaf": ("blue", "colour of moss and ivy: " + LEAVES)},
    "pillar": {"high": (520, "px; ledges of stone rest on it"), "wide": (84, "px"), "stone": ("blue", STONES), "moss": (0.4, "0 to 1"), "leaf": ("blue", LEAVES)},
    "arch": {"high": (460, "px"), "wide": (420, "px"), "stone": ("blue", STONES), "moss": (0.6, "0 to 1"), "leaf": ("blue", LEAVES)},
    **wld_more.WORDS,
}
SWAY = {**wld_more.SWAY, "willow": 0.8, "tree": 0.45, "birch": 0.6, "dead_tree": 0.08, "reeds": 1.0, "bush": 0.35, "fern": 0.7, "flowers": 0.9, "nets": 0.35, "lily": 0.0}     # how much wind moves it


GRAIN = ("house", "fence", "barrel", "crate", "sign", "lamp", "boat") + wld_more.GRAIN
TWICE = ("willow", "tree", "birch", "dead_tree", "reeds", "arch", "roots") + wld_more.TWICE                        # large and with a face of its own: painted twice when the level sets it twice
ROOTED = ("reeds", "bush", "fern", "flowers")                # their foot melts into the ground


def melt(pic, y, long_=22):
    """The lowest px of a plant go over into the ground, ragged, so that no straight cut is seen."""
    H, W = pic.shape[:2]
    rng = np.random.default_rng(5)
    down = y - np.arange(H, dtype=np.float32)[:, None] - (b.line_noise(W, 22, rng, 3)[None] - 0.2) * long_ * 1.1
    pic[..., 4] *= b.smooth(down, 0, long_)
    return pic


def words_of(kind, given):
    """All words of a kind, the given ones as numbers where the usual is a number."""
    out = {}
    for word, (usual, _) in WORDS[kind].items():
        v = given.get(word, usual)
        out[word] = type(usual)(float(v)) if isinstance(usual, (int, float)) else v
    return SimpleNamespace(**out)


def paint(kind, given, rng):
    v = words_of(kind, given)
    wide, high = getattr(v, "wide", 0), getattr(v, "high", 0)
    got, pic, sizes = {}, None, (6, 4, 2) if kind not in GRAIN else (5, 3)
    if kind == "rock":
        pic, sizes = wld_stone.rock(rng, wide, high, v.stone, v.moss, v.leaf), (8, 5, 3)
    elif kind == "tower":
        pic, got = wld_stone.tower(rng, wide, high, v.stone, v.broken, v.lean, v.windows, v.moss, v.leaf)
        sizes = (8, 5, 3)
    elif kind == "pillar":
        pic, _ = wld_stone.tower(rng, wide, high, v.stone, 0.0, 0.0, 0, v.moss, v.leaf)
    elif kind == "arch":
        pic, got = wld_stone.arch(rng, wide, high, v.stone, v.moss, v.leaf)
    elif kind in wld_more.WORDS:
        W, H, x, y = wld_more.size(kind, v)
        p = b.Pad(int(W), int(H))
        got = wld_more.paint(kind, p, rng, x, y, v)
        pic = p.get()
    else:
        W, H = {"willow": (wide * 1.7, high * 1.10), "tree": (wide * 1.75, high * 1.16), "birch": (high * 0.8, high * 1.06), "dead_tree": (high * 1.5, high * 1.25), "reeds": (wide * 1.8, high * 1.3), "bush": (wide * 1.5, high * 1.6),
                "fern": (high * 3.0, high * 1.4), "flowers": (wide * 1.4, high * 1.5), "lily": (wide * 1.3, 90), "roots": (wide * 1.3, high * 1.2), "house": (wide * 1.28, high * 1.10 + w.DEEP), "boat": (wide * 1.3, wide * (0.86 if getattr(v, "mast", "") == "yes" else 0.62)), "lamp": (high, high * 1.08),
                "fence": (wide * 1.3, high * 1.4), "nets": (wide * 1.2, high * 1.12), "barrel": (high * 1.1, high * 1.45), "crate": (high * 1.6, high * 1.2), "sign": (high * 1.6, high * 1.12)}[kind]
        p = b.Pad(int(W), int(H))
        x, y = int(W) / 2, int(H) - 14 - (w.DEEP if kind == "house" else 0)
        if kind == "willow":
            g.willow(p, rng, x - wide * 0.04, y, high, wide, v.leaf, v.bark, v.lean)
        elif kind == "tree":
            g.tree(p, rng, x, y, high, wide, v.leaf, v.bark, v.lean)
        elif kind == "birch":
            g.birch(p, rng, x, y, high, v.leaf, v.lean)
        elif kind == "dead_tree":
            g.dead_tree(p, rng, x, y, high, v.bark, v.lean)
        elif kind == "reeds":
            wld_herb.reeds(p, rng, x, y, wide / 2, high, v.count, v.tails if v.tails != "none" else False, 0.5, g.REED, 3.4)
        elif kind == "bush":
            wld_herb.bush(p, rng, x, y, wide / 2, high, v.leaf, None if v.bloom == "none" else v.bloom)
        elif kind == "fern":
            wld_herb.fern(p, rng, x, y, high, v.leaf)
        elif kind == "flowers":
            wld_herb.tuft(p, rng, x, y, wide * 0.4, high * 0.5, 40, v.grass, 3.6)
            for u in np.sort(np.clip(rng.normal(0, 0.45, v.count), -1, 1)):
                wld_herb.flower(p, rng, x + u * wide * 0.45, y + 2, high * rng.uniform(0.6, 1.1), v.kind_of, rng.normal(u * 10, 6))
        elif kind == "lily":
            wld_herb.lily(p, rng, x, 55, wide / 2, v.count)
        elif kind == "roots":
            g.stump(p, rng, x, y, high, wide, v.bark)
        elif kind == "house":
            got = w.house(p, rng, x, y, wide, high, v.roof, v.wood, v.stilts)
        elif kind == "boat":
            got = wld_yard.boat(p, rng, x, y - 8, wide, v.wood, v.stripe, v.mast == "yes")
        elif kind == "lamp":
            got = w.lamp_post(p, rng, x - high * 0.12, y, high, v.wood)
        elif kind == "fence":
            wld_yard.fence(p, rng, x, y, wide, high, v.wood, v.posts)
        elif kind == "nets":
            wld_yard.nets(p, rng, x, y, wide, high)
        elif kind == "barrel":
            wld_yard.barrel(p, rng, x, y, high, v.wood)
        elif kind == "crate":
            wld_yard.crate(p, rng, x, y, high, v.wood)
        elif kind == "sign":
            wld_yard.sign(p, rng, x, y, high, v.wood)
        pic = p.get()
    grain = kind in GRAIN                                          # along the boards and the straw, never across them
    drawn = pic
    pic = wld_stroke.finish(pic, rng, sizes, 0.028, math.pi / 2 if grain else 0.15, r=1.5 if grain else 4, turn_by=0.06 if grain else 0.16)
    if grain:                                                      # half of the drawing stays as it is: thin lines would fall into beads
        pic[..., :4] = pic[..., :4] * 0.42 + drawn[..., :4] * 0.58
    if kind in ROOTED:
        pic = melt(pic, pic.shape[0] - 10)
    H, W = pic.shape[:2]
    foot = [W * (0.46 if kind == "tower" else 0.5), H - (14 if kind not in ("rock", "tower", "arch", "pillar") else H * 0.08 if kind == "rock" else 6) - (w.DEEP if kind == "house" else 0)]
    if kind == "rock":
        foot[1] = np.nonzero((pic[..., 4] > 0.5).any(1))[0][-1] - high * 0.08
    if kind == "lily":
        foot[1] = 55
    if kind == "boat":
        foot[1] = H - 22
    foot = got.get("foot", foot)
    seen = pic[..., 4] > 0.03
    ys, xs = np.nonzero(seen.any(1))[0], np.nonzero(seen.any(0))[0]
    y0, y1, x0, x1 = max(0, ys[0] - 2), min(H, ys[-1] + 3), max(0, xs[0] - 2), min(W, xs[-1] + 3)
    low = []                                                       # its underside: how far over its foot the lowest px of nine columns are, so that the game can sink it into a slope
    for c in np.linspace(xs[0] + 6, xs[-1] - 6, 11).astype(int):
        col_ = np.nonzero(pic[:, max(0, c - 4):c + 5, 4].max(1) > 0.5)[0]
        if len(col_) and foot[1] - col_[-1] < 46:
            low.append([int(c - foot[0]), int(col_[-1] - foot[1])])
    move = lambda q, n: [[round(float(c[0] - x0), 1), round(float(c[1] - y0), 1)] + list(c[2:]) for c in q]
    cut = [side for side, much in (("above", seen[0].mean()), ("left", seen[:, 0].mean()), ("right", seen[:, -1].mean())) if much > 0.02]
    return SimpleNamespace(pic=pic[y0:y1, x0:x1], foot=[round(foot[0] - x0), round(foot[1] - y0)], sway=SWAY.get(kind, 0.0), glows=move(got.get("glows", []), 2), lamps=move(got.get("lamps", []), 2), smoke=move(got.get("smoke", []), 2), cut=cut, low=low,
                           posts=[[int(round(px - foot[0])), int(y1 - round(foot[1]))] for px in got.get("posts", [])])


def tufts(rng, kind, high=76, flowers=("daisy",)):
    """Eight tufts of grass for the game to plant along the ground: they bend, part and are cut. -> [pictures]"""
    out = []
    for i in range(8):
        p = b.Pad(150, 150)
        tall = high * (0.55, 0.8, 1.0, 1.25, 0.7, 0.95, 1.15, 0.6)[i]
        wld_herb.tuft(p, rng, 75, 138, 34 + 8 * (i % 3), tall, 30, kind, 4.2, 0.5, 0.06)
        if i in (2, 5) and flowers:
            for _ in range(3):
                wld_herb.flower(p, rng, 75 + rng.normal(0, 18), 138, tall * rng.uniform(0.8, 1.1), flowers[i % len(flowers)], rng.normal(0, 7))
        out.append(melt(p.get(), 138, 18))
    return out

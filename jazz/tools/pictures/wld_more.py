"""The table of the newer things a place text can ask for: trees with characters of their own (wld_trees), houses by what people do in them (wld_homes), small things (wld_field).
wld_things takes its words, its sizes and its painters from here, so a new thing is one line in WORDS and one in HOW.
"""
import wld_built as w
import wld_field as f
import wld_grow as g
import wld_home
import wld_homes
import wld_roof
import wld_trees as t

LEAVES, BARKS, WOODS = (", ".join(d) for d in (g.LEAF, g.BARK, w.WOOD))
ROOFS = ", ".join(list(w.THATCH) + list(wld_roof.SHINGLE))
WALLS = ", ".join(list(wld_home.PLASTER) + ["brown", "gray", "red", "tar"])
LEAN = "-0.4 to 0.4"


def _tree(high, wide, leaf, bark, lean, **more):
    return {"high": (high, "px, with a hero of 240"), "wide": (wide, "px"), "leaf": (leaf, LEAVES), "bark": (bark, BARKS), "lean": (lean, LEAN), **more}


def _home(kind, roof, wall, wood):
    _, wide, high = wld_homes.KINDS[kind]
    return {"high": (high, "px; doors fit a hero of 240"), "wide": (wide, "px"), "roof": (roof, ROOFS), "wall": (wall, WALLS), "wood": (wood, WOODS)}


WORDS = {
    "poplar": _tree(860, 230, "green", "gray", 0.02), "pine": _tree(780, 640, "blue", "brown", 0.12), "oak": _tree(720, 780, "green", "brown", 0.0), "pollard": _tree(470, 450, "willow", "brown", 0.05),
    "alder": _tree(700, 440, "dark", "gray", 0.02), "apple": _tree(500, 600, "green", "gray", 0.10, fruit=(14, "how many apples")), "thorn": _tree(420, 480, "dark", "gray", 0.35, bloom=("none", "none, or the colour of its flowers as six signs: f3dfe4")),
    "bakery": _home("bakery", "straw", "cream", "brown"), "smithy": _home("smithy", "rust", "stone", "tar"), "inn": _home("inn", "sea", "rose", "brown"), "maphouse": _home("maphouse", "plum", "blue", "gray"),
    "cottage": _home("cottage", "old", "ochre", "brown"), "beacon": _home("beacon", "rust", "cream", "brown"),
    "sheaf": {"high": (170, "px")}, "scythe": {"high": (230, "px")}, "cart": {"wide": (420, "px"), "wood": ("brown", WOODS)},
    "bough": {"high": (260, "px"), "wide": (620, "px; it comes in from the left"), "leaf": ("green", LEAVES), "fruit": (9, "how many apples")},
    "broken_lamp": {"high": (330, "px"), "wood": ("gray", WOODS)}, "reed_hut": {"high": (190, "px"), "wide": (180, "px")}, "bird_box": {"high": (330, "px")},
    "mushrooms": {"high": (70, "px"), "wide": (130, "px"), "cap": ("c8573c", "the colour of the caps as six signs"), "count": (6, "how many")},
    "stall": {"high": (290, "px"), "wide": (330, "px"), "stripe": ("d98a3a", "the colour of its cloth as six signs")}, "steps": {"high": (150, "px down to the water"), "wide": (260, "px"), "wood": ("gray", WOODS)},
    "bridge": {"high": (130, "px it climbs"), "wide": (430, "px; one walks on three quarters of it"), "wood": ("gray", WOODS)},
    "tub": {"high": (92, "px"), "bloom": ("e2637a", "the colour of its flowers as six signs")},
}
SWAY = {"poplar": 0.35, "pine": 0.22, "oak": 0.22, "pollard": 0.55, "alder": 0.40, "apple": 0.25, "thorn": 0.30, "bough": 0.0, "sheaf": 0.10}
GRAIN = tuple(wld_homes.KINDS) + ("sheaf", "scythe", "cart", "broken_lamp", "reed_hut", "bird_box", "stall", "steps", "bridge", "tub", "mushrooms")
TWICE = ("poplar", "pine", "oak", "pollard", "alder", "apple", "thorn", "cottage", "sheaf")


def size(kind, v):
    """How large the paper has to be, and where the foot stands on it: wide, high, x, y"""
    high, wide = getattr(v, "high", 0), getattr(v, "wide", 0)
    if kind in t.KINDS:
        W = max(wide, high * 0.4) * (2.4 if kind == "thorn" else 1.7)
        top = 1.30 if kind == "apple" else 1.16
        return W, high * top, W * ((0.30 if v.lean >= 0 else 0.70) if kind == "thorn" else 0.5), high * top - 14
    if kind in wld_homes.KINDS:
        return wide * 1.36, high * 1.26, wide * 0.70, high * 1.26 - 10
    return {"sheaf": (high * 1.7, high * 1.2, high * 0.85, high * 1.2 - 10), "scythe": (high * 1.5, high * 1.2, high * 0.9, high * 1.2 - 10), "cart": (wide * 1.6, wide * 0.95, wide * 0.68, wide * 0.95 - 10),
            "bough": (wide * 1.35, high * 2.4, wide * 0.06, high * 1.1), "broken_lamp": (high * 1.6, high * 1.15, high * 0.4, high * 1.15 - 12), "reed_hut": (wide * 1.5, high * 1.2, wide * 0.75, high * 1.2 - 10),
            "bird_box": (high * 0.5, high * 1.06, high * 0.24, high * 1.06 - 10), "mushrooms": (wide * 1.5, high * 1.5, wide * 0.75, high * 1.5 - 10), "stall": (wide * 1.4, high * 1.15, wide * 0.7, high * 1.15 - 10),
            "bridge": (wide * 1.35, high + 330, wide * 0.12, high + 160), "steps": (wide * 1.5, high * 2 + 210, wide * 0.7, 120), "tub": (high * 1.8, high * 1.7, high * 0.9, high * 1.7 - 10)}[kind]


def paint(kind, p, rng, x, y, v):
    """-> what the game lights, with "foot": where on the paper it stands"""
    high, wide = getattr(v, "high", 0), getattr(v, "wide", 0)
    if kind in t.KINDS:
        more = {"fruit": v.fruit} if kind == "apple" else {"bloom": None if v.bloom == "none" else v.bloom} if kind == "thorn" else {}
        getattr(t, kind)(p, rng, x, y, high, wide, v.leaf, v.lean, v.bark, **more)
        got = None
    elif kind in wld_homes.KINDS:
        got = wld_homes.KINDS[kind][0](p, rng, x, y, wide, high, v.roof, v.wall, v.wood)
    else:
        how = {"sheaf": lambda: f.sheaf(p, rng, x, y, high), "scythe": lambda: f.scythe(p, rng, x, y, high), "cart": lambda: f.cart(p, rng, x, y, wide, v.wood), "bough": lambda: f.bough(p, rng, x, y, wide, high, v.leaf, v.fruit),
               "broken_lamp": lambda: f.broken_lamp(p, rng, x, y, high, v.wood), "reed_hut": lambda: f.reed_hut(p, rng, x, y, wide, high), "bird_box": lambda: f.bird_box(p, rng, x, y, high),
               "mushrooms": lambda: f.mushrooms(p, rng, x, y, high, wide, v.cap, v.count), "stall": lambda: f.stall(p, rng, x, y, wide, high, (v.stripe, "f3e4c0")), "steps": lambda: f.steps(p, rng, x, y, wide, high, v.wood),
               "bridge": lambda: f.bridge(p, rng, x, y, wide, high, v.wood), "tub": lambda: f.tub(p, rng, x, y, high, v.bloom)}
        got = how[kind]()
    return {**(got or {}), "foot": [x, y]}

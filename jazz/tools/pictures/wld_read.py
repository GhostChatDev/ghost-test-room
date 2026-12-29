"""Reads the text of a place (place.txt). Slips of the pen never stop the painter: the usual value stands in, and `told` says so in a plain sentence with its line.

    text = read("art/meadow/place.txt")     .name .seed .hour .light .sun .sky .wind .weather .leaf_fall ... .layers [(id, words)] .ground [kinds] .things {id: (kind, words)} .told
"""
import difflib
import os
import re
from types import SimpleNamespace

import wld_built
import wld_deep
import wld_ground
import wld_grow
import wld_land
import wld_sky
import wld_things

HOURS = {"night": 0.0, "dawn": 5.6, "morning": 7.0, "day": 11.0, "noon": 12.0, "afternoon": 15.0, "evening": 18.6, "golden": 18.6, "dusk": 20.0}
WEATHER = ("clear", "haze", "rain", "storm", "snow", "leaves", "fireflies", "pollen", "fog")
HEAD = {
    "name": ("A place", "what the place is called"), "says": ("", "one line about it"), "seed": (7, "another number, another painting of the same words"),
    "art": ("", "the craft of kit art it is shown in: ink, paper, lantern, block, water, gouache, chalk; nothing: the usual look"),
    "hour": (12.0, "0 to 24, or a word: " + ", ".join(HOURS)), "light": ("left", "left or right: where sun and moon stand"), "sun": (0.30, "how far from that side the sun stands in the picture, 0 to 1"),
    "sky": ("heaps veil", "one or more of: " + ", ".join(wld_sky.KINDS)), "wind": (0.5, "0 still, 1 a storm"), "weather": ("clear", "one word: " + ", ".join(WEATHER)),
    "evening_sky": ("", "other clouds for evening, night and dawn, the same words as sky; they change over while the sun sinks. evening_sky willow_bank: ... gives that room a sky of its own"),
    "hangs": ("no", "yes: a small page with lampions, flags, flowers and washing for the strings of the level, and with cats, ducks, frogs, dragonflies, butterflies, a kite (2.5 MB)"),
    "mist": ("dark", "behind the people by night: dark, they are lighter than it; moonlit, they are dark before it with a rim of silver"),
    "veil": (1.0, "thin haze behind the figures, so that they stand out: 0 none, 1 usual, 2 much"),
    "ground": ("grass", "what the ground may wear: " + ", ".join(wld_ground.KINDS)), "earth": ("brown", "under the grass: brown, dark, clay, blue"), "stone": ("", "the stone of the ground: " + ", ".join(wld_built.STONE) + "; gray by day and blue at night when nothing is said"), "grass": ("green", "tufts along the way: green, dry, blue, lush or none"),
    "flowers": ("daisy marigold", "in the grass: marigold, daisy, iris, bell, foxglove, none"), "water": (0.0, "how deep under the horizon the water begins, px; set by the layers when 0"),
}
LAYERS = {"hills": {"depth": 0.10, "foot": 664, "haze": 0.46, "scale": 0.86}, "shore": {"depth": 0.28, "foot": 668, "haze": 0.24, "scale": 1.0}, "woods": {"depth": 0.45, "foot": 850, "haze": 0.12, "scale": 1.15},
          "isles": {"depth": 0.40, "foot": 800, "haze": 0.15, "scale": 1.0}, "fields": {"depth": 0.36, "foot": 1095, "haze": 0.16, "scale": 1.0}, "roofs": {"depth": 0.66, "foot": 900, "haze": 0.07, "scale": 1.0}, "grove": {"depth": 0.78, "foot": 912, "haze": 0.05, "scale": 1.0},
          "reeds": {"depth": 0.62, "foot": 960, "haze": 0.07, "scale": 1.0}, "near": {"depth": 1.32, "foot": 1130, "haze": 0.0, "scale": 1.0}}
LAYER_WORDS = {"hills": ("tone", "leaf", "cliff"), "shore": ("tone", "leaf", "trees", "tall", "things", "willow"), "woods": ("leaf", "bark"), "reeds": ("reed", "leaf", "beds"), "near": ("kind", "leaf", "reed"),
               "isles": ("leaf", "count", "things"), "fields": ("tone", "trees"), "roofs": ("count",), "grove": ("trees", "leaf", "grass")}


LAYER_KNOWS = {"tone": tuple(wld_land.HILL), "leaf": tuple(wld_grow.LEAF), "willow": tuple(wld_grow.LEAF), "bark": tuple(wld_grow.BARK), "reed": tuple(wld_land.REEDS), "kind": ("reeds", "fern"), "things": ("house", "tower", "hut", "boat"), "grass": tuple(wld_grow.GRASS)}


LAYER_OWN = {"fields": {"tone": ("dry", "green")}, "grove": {"trees": wld_deep.FAR_KINDS + ("apple",)}}      # where a layer means something else by a word
SEED = {"seed": (0, "another number, another painting of just this one")}                  # every layer and every thing takes it


def near_word(word, words):
    got = difflib.get_close_matches(word, list(words), 1, 0.6)
    return ' Did you mean "%s"?' % got[0] if got else ""


def _pairs(text, told, line):
    """key=value key=value; a value goes on until the next key="""
    out, last = {}, None
    for bit in text.split():
        if "=" in bit:
            last, v = bit.split("=", 1)
            out[last] = v
        elif last is not None:
            out[last] += " " + bit
        else:
            told.append('line %d: "%s" stands alone. Write word=value, for example high=700.' % (line, bit))
    return out


def read(path, text=None):
    told = []
    if text is None:
        with open(path, encoding="utf-8") as f:
            text = f.read()
    out = SimpleNamespace(folder=os.path.dirname(os.path.abspath(path)) if path else "", told=told, layers=[], things={}, room_skies={}, **{k: v for k, (v, _) in HEAD.items()})
    given = set()
    for n, raw in enumerate(text.splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        if ":" not in line:
            told.append('line %d: "%s" has no colon. Write  word: value.' % (n, line[:40]))
            continue
        key, value = (v.strip() for v in line.split(":", 1))
        first, _, rest = key.partition(" ")
        rest = rest.strip()
        if first == "layer":
            if rest not in LAYERS:
                told.append('line %d: there is no layer "%s".%s Layers: %s.' % (n, rest, near_word(rest, LAYERS), ", ".join(LAYERS)))
                continue
            words = _pairs(value, told, n)
            for w in list(words):
                if w not in LAYER_WORDS[rest] and w not in LAYERS[rest] and w not in SEED:
                    known = LAYER_WORDS[rest] + tuple(LAYERS[rest]) + tuple(SEED)
                    told.append('line %d: the layer %s knows no "%s".%s It knows: %s.' % (n, rest, w, near_word(w, known), ", ".join(known)))
                    del words[w]
            for w, known in {**LAYER_KNOWS, **LAYER_OWN.get(rest, {})}.items():
                bad = [v for v in words.get(w, "").split() if v not in known] if w in words else []
                if bad:
                    told.append('line %d: %s=%s is not known.%s Take: %s.' % (n, w, bad[0], near_word(bad[0], known), ", ".join(known)))
                    del words[w]
            for w in list(LAYERS[rest]) + ["cliff", "trees", "tall", "beds", "count", "seed"]:
                if w in words and w not in LAYER_OWN.get(rest, {}):
                    try:
                        words[w] = float(words[w])
                    except ValueError:
                        told.append('line %d: %s=%s is no number, %s is used.' % (n, w, words[w], LAYERS[rest].get(w, "the usual")))
                        del words[w]
            out.layers.append((rest, words))
        elif first == "thing":
            words = _pairs(value, told, n)
            kind = words.pop("kind", rest)
            if kind not in wld_things.WORDS:
                told.append('line %d: nobody can paint a "%s".%s Kinds: %s.' % (n, kind, near_word(kind, wld_things.WORDS), ", ".join(wld_things.WORDS)))
                continue
            known = {**wld_things.WORDS[kind], **SEED}
            for w in list(words):
                if w not in known:
                    told.append('line %d: a %s knows no "%s".%s It knows: %s.' % (n, kind, w, near_word(w, known), ", ".join(known)))
                    del words[w]
                elif isinstance(known[w][0], (int, float)):
                    try:
                        v = float(words[w])
                    except ValueError:
                        told.append('line %d: %s=%s is no number, %s is used.' % (n, w, words[w], known[w][0]))
                        del words[w]
                        continue
                    m = re.search(r"(-?[0-9.]*[0-9]) to (-?[0-9.]*[0-9])", known[w][1])
                    least, most = (float(m.group(1)), float(m.group(2))) if m else (30, 2000) if known[w][1].startswith("px") else (v, v)
                    if not least <= v <= most:
                        words[w] = min(max(v, least), most)
                        told.append('line %d: %s=%g does not go, it is from %g to %g. %g is used.' % (n, w, v, least, most, words[w]))
                elif w in ("leaf", "bark", "wood", "stone", "roof", "grass", "kind_of", "tails", "wall") and words[w] not in known[w][1].replace(" or ", ", ").split(", "):
                    told.append('line %d: %s=%s is not known.%s Take one of: %s.' % (n, w, words[w], near_word(words[w], known[w][1].split(", ")), known[w][1]))
                    del words[w]
                elif w in ("stripe", "bloom", "cap") and words[w] != "none" and (len(words[w].lstrip("#")) != 6 or any(c not in "0123456789abcdefABCDEF" for c in words[w].lstrip("#"))):
                    told.append('line %d: %s=%s is no colour. A colour is six signs, for example a8503c.' % (n, w, words[w]))
                    del words[w]
            if rest in out.things:
                told.append('line %d: there are two things called "%s", the second one counts.' % (n, rest))
            out.things[rest] = (kind, words)
        elif first == "evening_sky" and rest:                    # a room of the place with clouds of its own
            aside = SimpleNamespace(evening_sky="")
            _head(aside, "evening_sky", value, n, told)
            out.room_skies[rest] = aside.evening_sky
        elif key in HEAD:
            given.add(key)
            _head(out, key, value, n, told)
        else:
            told.append('line %d: nobody knows the word "%s".%s' % (n, key, near_word(key, list(HEAD) + ["layer", "thing"])))
    out.stone = out.stone or ("blue" if out.hour < 4.5 or out.hour > 21 else "gray")
    if not out.layers:
        told.append("the text names no layer, so there is only sky behind the play. For example:  layer hills: tone=blue")
    return out


def _head(out, key, value, n, told):
    usual = HEAD[key][0]
    if key == "hour" and value in HOURS:
        out.hour = HOURS[value]
    elif isinstance(usual, (int, float)):
        try:
            v = float(value)
        except ValueError:
            told.append('line %d: %s: "%s" is no number, %s is used.%s' % (n, key, value, usual, " Words: " + ", ".join(HOURS) if key == "hour" else ""))
            return
        least, most = {"hour": (0, 24), "wind": (0, 1), "sun": (0, 1), "veil": (0, 3)}.get(key, (-1e9, 1e9))
        if not least <= v <= most:
            told.append("line %d: %s goes from %g to %g, %g is too much; %g is used." % (n, key, least, most, v, min(max(v, least), most)))
            v = min(max(v, least), most)
        setattr(out, key, type(usual)(v))
    else:
        allowed = {"light": ("left", "right"), "weather": WEATHER, "sky": tuple(wld_sky.KINDS), "evening_sky": tuple(wld_sky.KINDS), "hangs": ("yes", "no"), "mist": ("dark", "moonlit"), "ground": tuple(wld_ground.KINDS), "earth": tuple(wld_ground.EARTH), "grass": ("green", "dry", "blue", "lush", "none"),
                   "stone": tuple(wld_built.STONE), "flowers": ("marigold", "daisy", "iris", "bell", "foxglove", "none")}.get(key)
        if allowed:
            fits = lambda w: w in allowed or "sky" in key and re.fullmatch(r"towers@(0(\.\d+)?|1(\.0+)?|\.\d+)", w)      # towers@0.7: the great one stands there
            good = [w for w in value.split() if fits(w)]
            for w in value.split():
                if not fits(w):
                    told.append('line %d: %s knows no "%s".%s It knows: %s.' % (n, key, w, near_word(w, allowed), ", ".join(allowed)))
            value = " ".join(good) or usual
        setattr(out, key, value)


def words():
    """Every word of the text, for people."""
    out = ["THE TEXT OF A PLACE, one thing in a line, # begins a remark", ""]
    out += ["  %-9s %s   (usual: %s)" % (k + ":", what, usual) for k, (usual, what) in HEAD.items()]
    out += ["", "LAYERS, from far to near:   layer <which>: word=value ...      all take  depth=  0 stands still .. 1 goes with the hero;  foot= px from above;  haze= 0..1;  scale=;  seed= another number, another painting of just this one"]
    out += ["  %-9s %s" % (k, wld_land.NAMES[k][1]) for k in LAYERS]
    out += ["", "THINGS for the level:   thing <your name for it>: kind=<which> word=value ...      all take  seed="]
    for kind, known in wld_things.WORDS.items():
        out.append("  %-10s %s" % (kind, ";  ".join("%s=%s %s" % (w, usual, what if len(what) < 90 else what[:87] + "...") for w, (usual, what) in known.items())))
    out += ["", "SKIES"] + ["  %-9s %s" % kv for kv in wld_sky.KINDS.items()] + ["", "GROUNDS"] + ["  %-9s %s" % kv for kv in wld_ground.KINDS.items()]
    return "\n".join(out)


def level_wants(folder):
    """What level.txt beside the text and those of its rooms (folders inside it) set down: {"wears": {kind: line}, "things": {id: how often in the room that has most of them}}. Their own slips are told by the game."""
    out = {"wears": {}, "things": {}}
    if not os.path.isdir(folder):
        return out
    for path in [os.path.join(folder, "level.txt")] + [os.path.join(folder, d, "level.txt") for d in sorted(os.listdir(folder))]:
        if not os.path.isfile(path):
            continue
        things = {}
        with open(path, encoding="utf-8") as f:
            for n, raw in enumerate(f, 1):
                word, _, rest = raw.split("#", 1)[0].strip().partition(":")
                bits = rest.replace(",", " ").split()
                if word in ("ground", "ledge"):
                    for bit in bits:
                        if bit in wld_ground.KINDS:
                            out["wears"].setdefault(bit, n)
                elif word == "thing" and bits:
                    things[bits[0]] = things.get(bits[0], 0) + 1
        for id_, many in things.items():
            out["things"][id_] = max(many, out["things"].get(id_, 0))
    return out

"""The orders for a place: exact words for the picture maker, seven pictures that belong together.

    o = order(what, light, style, key, props, colours)      the facts, kept in raw/order.json: check and cut read them
    more_things(o, props)   eight more things, on a picture of their own (props_2); things(o): all things of the place {name: words}
    text(o, "far")   text(o, "trees_2")   text(o, "far", why)      the words of one picture: a first one, a second one that goes on, one again

LAYERS says for each picture that becomes a layer: depth (0 stands still with the camera, 1 is the layer of the actors), top (where its body may begin,
in shares of the picture's height from above), wants (how it differs from the haze, see plc_match), blur (px, made soft by the tool).
"""
KEYS = {"pink": ("#ff00ff magenta", "pink, purple or magenta"), "green": ("#00ff00 green", "bright green")}
STYLES = {
    "painted": "Hand-painted game art: big clear shapes first, soft visible brush strokes, few small details, hard edges only where light meets shade, soft edges everywhere else. No outlines.",
    "pixel": "Big simple shapes, few flat colours, two or three hard steps of light, no fine texture: this will be shrunk to a small pixel picture. Do NOT draw pixels or a grid yourself."}
SIDES = {"left": ("LEFT", "right"), "right": ("RIGHT", "left")}
VIEW = (1920, 1080)
GROUND = 0.81                       # so far down stands who walks through this place
LONG_SKY = 0.05                     # the depth of a sky of several pictures: after a long way there are other clouds
LAYERS = {
    "sky": {"depth": 0.0, "top": (0.0, 0.0)},
    "far": {"depth": 0.15, "top": (0.24, 0.62), "wants": 0.10},
    "middle": {"depth": 0.35, "top": (0.42, 0.74), "wants": 0.17},
    "trees": {"depth": 0.6, "top": (0.0, 0.84), "wants": 0.26},
    "near": {"depth": 1.35, "top": (0.45, 0.97), "blur": 3}}
PICTURES = ["sky", "far", "middle", "trees", "props", "ground", "near"]
BANDS = ["top", "side", "fill", "steep"]
# What a thing is called -> how tall it stands beside a hero of 240 px (in his height), and how much it moves in the wind.
KINDS = {"willow": (2.7, 0.6), "tree": (2.7, 0.35), "sapling": (1.3, 0.6), "birch": (2.4, 0.45), "pine": (2.7, 0.25), "palm": (2.4, 0.6), "bush": (0.7, 0.4), "fern": (0.6, 0.6), "reeds": (1.15, 0.9), "reed": (1.15, 0.9),
         "grass": (0.5, 0.9), "flower": (0.5, 0.7), "mushroom": (0.35, 0.05), "vine": (1.2, 0.8), "boulder": (0.9, 0), "rocks": (0.5, 0), "rock": (0.8, 0), "stones": (0.45, 0), "stone": (1.3, 0),
         "log": (0.5, 0), "stump": (0.4, 0), "fence": (0.6, 0), "jetty": (0.8, 0), "post": (0.9, 0), "sign": (0.9, 0), "lantern": (1.0, 0.1), "lamp": (1.4, 0.05), "column": (1.8, 0), "statue": (1.6, 0),
         "arch": (2.2, 0), "wall": (1.2, 0), "crate": (0.45, 0), "barrel": (0.5, 0), "cart": (0.8, 0), "boat": (0.6, 0.05), "banner": (1.4, 0.8), "flag": (1.6, 0.8), "crystal": (0.9, 0), "bone": (0.6, 0)}
PROPS = "tall tree, large boulder, two small rocks, tall reeds, fallen log, standing stone, fern, broken fence"
MORE_PROPS = "blooming bush, mossy tree stump, broken cart, two small broken columns, tall flowers, old lantern on a post, some mushrooms, ruined arch"


def kind(words):
    """(height in heroes, sway) of a thing by the last word in its name that is known."""
    known = [KINDS[next(k for k in (w, w.rstrip("s")) if k in KINDS)] for w in words.lower().replace(",", " ").split() if w in KINDS or w.rstrip("s") in KINDS]
    return known[-1] if known else (0.8, 0.0)


def _named(words, taken=()):
    """({name: words} of up to eight things, what to tell about them)"""
    things = [p.strip() for p in words.split(",") if p.strip()]
    told = ["%s: only eight things fit on one picture. Order the rest after them: order --more props --props \"...\"" % p for p in things[8:]]
    names = []
    for p in things[:8]:
        n = next((w for w in reversed(p.lower().split()) if w in KINDS or w.rstrip("s") in KINDS), p.lower().split()[-1])
        n = "".join(c for c in n if c.isalnum()) or "thing"
        used = {*taken, *names}
        names.append(next(m for m in [n] + ["%s_%d" % (n, i) for i in range(2, 99)] if m not in used))
        if kind(p) == (0.8, 0.0) and not any(k in p.lower() for k in KINDS):
            told.append("%s: I don't know how tall this is. I take 0.8 of a hero, still in the wind. Other: place.py set <folder> %s.tall=1.5 %s.sway=0.4" % (p, n, n))
    return dict(zip(names, things)), told


def order(what, light="left", style="painted", key="pink", props="", colours=""):
    found, told = _named(props or PROPS)
    return {"what": what, "light": light, "style": style, "key": key, "colours": colours, "props": found, "told": told}


def things(o):
    return {n: w for k, some in o.items() if k.partition("_")[0] == "props" for n, w in some.items()}


def more_things(o, props=""):
    """Eight more for the same place. Answers the name of their picture."""
    name = next("props_%d" % i for i in range(2, 99) if "props_%d" % i not in o)
    o[name], o["told"] = _named(props or MORE_PROPS, things(o))
    return name


def _light(o):
    here, there = SIDES[o["light"]]
    return ("Light: ONE light, from the %s and a little from above, the same in all pictures of this place. Every form is bright and warm on its %s and upper side and lies in cool shade on its %s side."
            % (here, here.lower(), there))


def _ground(o):
    key, never = KEYS[o["key"]]
    return ("Background: one flat solid %s everywhere behind it, up to the upper border, also in every gap. No gradient, no glow, no shadow on it. No %s in the painting itself." % (key, never))


def _never(name):
    return "No people, no animals, no text, no letters, no signature, no border, no frame%s." % ("" if name == "props" else ", nothing that is cut off by the left or right border")


SCENE = {
    "sky": "ONLY THE SKY of this place: no land, no trees, no water. Few large clouds with a bright side and a shady side, one calm large area. The horizon lies a little below the middle; below it there is nothing but soft haze that gets even. "
           "The colours at the horizon are the colour of the air: all other pictures will fade into it.",
    "far": "ONLY THE FARTHEST LAND: one great shape that one wants to reach (a rock, a mountain, a tower, a town), %snot in the middle, and low quiet hills beside it. Pale, few contrasts, nearly the colour of the sky at the horizon, no detail. "
           "Its upper edge lies between a quarter and a half of the height; the land goes on down to the lower border and gets lost in mist there.",
    "middle": "ONLY THE MIDDLE DISTANCE: the land between the far hills and the path, with one thing that tells a story (a bridge, a mill, a ruin), some small groups of trees, water or a field. "
              "Its upper edge lies a little below the middle of the picture; the land goes on down to the lower border. Quieter and paler than what is near.",
    "trees": "ONLY THE TALL THINGS RIGHT BEHIND THE PATH: %strees, or what stands tall in such a place. Two or three, each of another kind, size and shape, with WIDE gaps between them for the view. "
             "They stand on a dark strip of ground whose upper edge runs from the left to the right border at four fifths of the height. Strong light and shade.",
    "ground": "FOUR BANDS OF GROUND, one under the other, each from the left border to the right border, straight and level, each about a sixth of the height, with a wide empty gap of the background colour above and below each. "
              "1 (on top): the ground one walks on, cut open and seen exactly from the side: its green or stony skin on top with a lively upper edge, below it earth with something to see: stones of two kinds, roots, a paler layer. "
              "2: the same earth with a bare broken upper edge, a few stones in it. 3: the plain inside of the ground, dark and calm, in two quiet tones, nothing that catches the eye. "
              "4: hard rock with a broken upper edge, for steep places. In all four the light falls on the upper edge, and they get darker downwards.",
    "near": "ONLY WHAT STANDS CLOSE BEFORE THE EYE: large dark leaves, stalks or stones that grow up from the lower border in two or three groups, the tallest a third of the height, with wide empty gaps. Nearly a silhouette, a thin rim of light on the lit side."}


def text(o, name, why=""):
    base, _, more = name.partition("_")
    if base == "props":
        mine = o.get(name) or o["props"]
        n = len(mine)
        across = 4 if n > 4 else n
        body = ("EXACTLY %d SEPARATE THINGS for this place, in an invisible grid, %d across and %d down, each in the middle of its own field, standing upright, whole, with a wide gap to all others:\n%s\n"
                "Seen exactly from the side, from the height of its middle. Each stands on its lowest line, with at most a tuft of its own grass, no piece of ground under it."
                % (n, across, (n + across - 1) // across, "\n".join("%d. row %d, column %d: %s" % (i + 1, i // across + 1, i % across + 1, p) for i, p in enumerate(mine.values()))))
    else:
        body = SCENE[base] % ("" if not more else "another one than in the first picture, ") if "%s" in SCENE[base] else SCENE[base]
    if more and base != "props":
        body = "This is number %s of the pictures of this layer; it goes on where the one before ends, at the same height, with OTHER things than there. " % more + body
    whole = "" if base in ("sky", "ground") else "\n" + _ground(o)
    if base == "ground":
        whole = "\n" + _ground(o).replace("up to the upper border, also in every gap", "above, below and between the bands")
    like = "" if name == "sky" else "Using the attached picture as the reference for light, colours and brush, paint for the SAME place: "
    ends = "" if base in ("props",) else " The left end and the right end lie at the same height, so that the picture can go on beside itself."
    return ("%s%s.\n%s%s%s\n%s%s %s%s\n%s%s" % (like, o["what"].rstrip("."), body, ends, " Important: %s." % why.rstrip(".") if why else "", STYLES[o["style"]],
                                                  " Colours: %s." % o["colours"] if o["colours"] else "", _light(o), whole, _never(base),
                                                  " A place of its own, not from a known game or film." if base == "sky" else "")).strip()


def call(o, folder, name, why=""):
    """How the picture is ordered: the arguments of make_image (Ghost Code); other agents give the same things to their own tool."""
    reference = "" if name == "sky" else ", reference \"%s/raw/sky.png\" (the light and the colours it must match)" % folder
    return "make_image: path \"%s/raw/%s.png\", aspect \"16:9\", the largest size there is%s, prompt:\n---\n%s\n---" % (folder, name, reference, text(o, name, why))

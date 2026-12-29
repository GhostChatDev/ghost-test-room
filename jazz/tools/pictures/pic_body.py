"""What a hero is made of: the pieces, their order on the sheet and the rules of the body. Everything else reads it here.

PIECES   name -> on (the bone), size (its bone as a share of the height), ends (width at both joints, share of the height), long (its length by its
         mean width, round ends and all),
         ask (how the picture maker is told)
sheet(order)   the 12 names in the order of the cells, 4 across and 3 down, from left to right and from top to bottom
shares(heads, build)   the size of each piece as a share of the height, for a body of so many heads: usual, stout or lanky
"""
import re

COLUMNS, ROWS = 4, 3

PIECES = {
    "head": {"on": "head", "size": 0.21, "long": 1.6, "ask": "the HEAD in profile, with face, hair on the skull and a whole neck; the neck ends round at the bottom"},
    "trunk": {"on": "trunk", "size": 0.266, "long": 2.5, "ask": "the TRUNK from the collar to the crotch, chest to the right, no arms, no legs, no head; round at the hips, the cloth goes on under where an arm would lie"},
    "upper": {"on": "upper", "size": 0.141, "ends": (0.085, 0.063), "long": 2.7, "ask": "one UPPER ARM, from the shoulder at the top to the elbow at the bottom, sleeve or armour on it"},
    "lower": {"on": "lower", "size": 0.134, "ends": (0.065, 0.049), "long": 2.9, "ask": "one FOREARM, from the elbow at the top to the wrist at the bottom, WITHOUT the hand"},
    "hand": {"on": "hand", "size": 0.10, "long": 1.7, "ask": "one HAND closed as if round a handle, wrist at the top, fingers down, thumb to the right, nothing in it"},
    "thigh": {"on": "thigh", "size": 0.228, "ends": (0.115, 0.083), "long": 2.8, "ask": "one THIGH, from the hip at the top to the knee at the bottom"},
    "shin": {"on": "shin", "size": 0.224, "ends": (0.083, 0.064), "long": 3.0, "ask": "one LOWER LEG, from the knee at the top to the ankle at the bottom, WITHOUT the foot"},
    "foot": {"on": "foot", "size": 0.17, "long": 2.3, "ask": "one FOOT or shoe flat on the ground, toes to the right, the ankle round at the top left"},
    "weapon": {"on": "weapon", "size": 0.50, "long": 9.0, "ask": "the WEAPON alone, upright: grip at the bottom, tip or head at the top"},
    "tail": {"on": "cloth", "hangs": "head", "size": 0.33, "long": 5.5, "ask": "the LONG HAIR behind the head (tail or braid) alone, hanging straight down, its root at the top"},
    "hair": {"on": "cloth", "hangs": "head", "size": 0.25, "long": 3.0, "ask": "the LOOSE HAIR alone, hanging straight down, its root at the top"},
    "coat": {"on": "cloth", "hangs": "trunk", "size": 0.32, "long": 1.9, "ask": "the SKIRT OF THE COAT alone, below the belt, hanging straight down, waist at the top"},
    "cape": {"on": "cloth", "hangs": "trunk", "size": 0.45, "long": 2.0, "ask": "the CAPE alone, hanging straight down, seen from the side, collar at the top"},
    "scarf": {"on": "cloth", "hangs": "trunk", "size": 0.38, "long": 6.5, "ask": "the loose END OF THE SCARF alone, hanging straight down, the knot at the top"},
    "sash": {"on": "cloth", "hangs": "trunk", "size": 0.30, "long": 6.0, "ask": "the loose END OF THE SASH alone, hanging straight down, the knot at the top"},
    "hat": {"on": "head", "hangs": "head", "size": 0.12, "long": 1.5, "ask": "the HAT or helmet alone in profile, front to the right"},
    "beard": {"on": "head", "hangs": "head", "size": 0.24, "long": 2.3, "ask": "the BEARD alone in profile, hanging straight down, the edge that grows on the chin at the top"},
    "plume": {"on": "head", "hangs": "head", "size": 0.20, "long": 2.6, "ask": "the PLUME of the head alone, standing upright, its root at the bottom"},
    "ears": {"on": "head", "hangs": "head", "size": 0.22, "long": 3.0, "ask": "the LONG EARS alone as one piece, standing upright, their root at the bottom"},
    "belt": {"on": "trunk", "hangs": "trunk", "size": 0.10, "long": 2.5, "ask": "the BELT with its pouches alone, seen from the side"},
    "shield": {"on": "trunk", "hangs": "trunk", "size": 0.30, "long": 1.2, "ask": "the SHIELD alone, seen from the front"},
    "hand_f": {"on": "hand", "size": 0.10, "long": 1.7, "ask": "the other HAND, open and relaxed, wrist at the top, fingers down, thumb to the right"},
}
BODY = ["head", "trunk", "upper", "lower", "hand", "thigh", "shin", "foot"]
HANGING = ["trunk", "upper", "lower", "thigh", "shin", "weapon", "tail", "hair", "coat", "cape", "scarf", "sash", "beard"]     # drawn upright, so a slant is a fault
LIMBS = ["upper", "lower", "thigh", "shin"]
JOINTS = {"knee": ("thigh", "shin"), "elbow": ("upper", "lower")}                                                  # these two ends must be about as wide
ALOFT = {"plume": (0.0, -0.93), "ears": (-0.08, -0.80), "hat": (0.02, -0.72)}         # where these sit: shares of the head's height, from the neck
WORDS = {"beard": ["beard", "goatee", "moustache"], "plume": ["plume", "feather", "crest", "horn", "antler"], "ears": ["ears", "ear"], "tail": ["tail", "braid", "pony", "plait"], "hair": ["hair", "mane"], "coat": ["coat", "skirt", "robe", "tunic", "kilt", "tabard"], "cape": ["cape", "cloak", "mantle"],
         "scarf": ["scarf", "shawl", "muffler"], "sash": ["sash", "ribbon", "rope", "banner"], "hat": ["hat", "helmet", "hood", "cap"], "belt": ["belt", "bag", "pouch"], "shield": ["shield", "buckler"]}
# No pieces: these are painted on others.
PAINTED = {"trousers": "thigh and shin", "pants": "thigh and shin", "leggings": "thigh and shin", "boot": "foot and shin", "shoe": "foot", "glove": "hand and lower", "sleeve": "upper and lower", "shirt": "trunk",
           "vest": "trunk", "armour": "each piece", "armor": "each piece", "mask": "head", "glasses": "head", "goggles": "head", "visor": "head", "collar": "trunk"}


def kind(name):
    """thigh_f -> the facts of thigh. A name nobody knows is a cloth that hangs on the trunk."""
    base = name if name in PIECES else name.split("_f")[0]
    return PIECES.get(base) or {"on": "cloth", "hangs": "trunk", "size": 0.3, "long": 3.0, "ask": "the %s alone, hanging straight down, the end where it is fastened at the top" % name.upper()}


def _said(words):
    return re.findall("[a-z]+", words.lower())


def painted_on(words):
    """ "wide trousers" -> "thigh and shin": no piece of its own. "" for a real cloth """
    return next((on for w, on in PAINTED.items() if any(s.startswith(w) for s in _said(words)) and cloth_name(words) not in WORDS), "")


def cloth_name(words):
    """ "a torn red cape" -> "cape" """
    said = _said(words)
    for name, all_ in WORDS.items():
        if any(w.startswith(one) for w in said for one in all_):
            return name
    return "_".join(said[-1:]) or "cloth"


def sheet(weapon=True, cloth=("tail", "coat", "scarf")):
    """The 12 names in the order of the cells; None = an empty cell."""
    more = (["weapon"] if weapon else []) + list(cloth) + ["hand_f"]
    more = list(dict.fromkeys(more))[:COLUMNS * ROWS - len(BODY)]
    return BODY + more + [None] * (COLUMNS * ROWS - len(BODY) - len(more))


# A build: how many heads tall if nobody says it, and how much longer than usual each piece is. WORDS_OF_BUILD: who sounds like that.
BUILDS = {"usual": {"heads": 6.0}, "stout": {"heads": 4.5, "trunk": 1.2, "upper": 1.15, "lower": 1.2, "thigh": 0.72, "shin": 0.78, "hand": 1.6, "foot": 1.7},
          "lanky": {"heads": 7.0, "trunk": 0.88, "upper": 1.12, "lower": 1.15, "thigh": 1.1, "shin": 1.12}}
WORDS_OF_BUILD = {"stout": "stout dwarf dwarven squat stocky burly bulky fat chubby plump gnome troll ogre", "lanky": "lanky gangly spindly thin skinny"}
ANKLE = 0.38                    # how high the ankle lies, as a share of the foot's length


def build_of(who):
    said = re.findall("[a-z]+", who.lower())
    return next((b for b, words in WORDS_OF_BUILD.items() if any(w in words.split() for w in said)), "usual")


def shares(heads=0, build="usual"):
    more = BUILDS[build]
    head = PIECES["head"]["size"] * 6.0 / (heads or more["heads"])
    size = {n: p["size"] * more.get(n, 1) for n, p in PIECES.items()}
    rest = (1 - head) / (size["trunk"] + size["thigh"] + size["shin"] + size["foot"] * ANKLE)
    return {n: head if n == "head" else v * rest for n, v in size.items()}


def whole_length(name, share):
    """The piece with its round ends, as a share of the height."""
    return share.get(name, 0.3) + sum(kind(name).get("ends", (0.07, 0.07) if name == "trunk" else ())) / 2

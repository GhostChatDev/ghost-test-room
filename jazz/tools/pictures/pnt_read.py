"""Reads the text file of a painted figure. One line, one thing:   coat: #a83a2e, lining #d99a4a, low 0.27

What is wrong is said in a plain sentence with its line, and something usual takes its place.
"""
import difflib
import re

COLOUR = re.compile(r"^#[0-9a-fA-F]{6}$")
# every line that may stand in a figure -> what may stand behind it
LINES = {
    "name": "its name", "body": "woman or man, then a build (usual slim thin strong lean stout heavy soft), or: moth, nibbler, flitter, frog",
    "age": "years, 10 to 85", "tall": "its height in body heights of the hero, for the check", "folk": "caucasian, african, asian, also more of them",
    "face": "what is special in the face, also with a number: large eyes 0.6", "head": "times the usual head", "hands": "times the usual hands",
    "skin": "a colour; lips #...; cheeks #...", "eyes": "a colour", "brows": "a colour", "hair": "a style, a colour, light #..., long 0.3, tie #...", "beard": "a colour, light #..., long 0.05",
    "shirt": "a colour; sleeve 0 none, 0.6 short, 1.3 rolled, 2 long; roll; loose 0.01; stripe #...", "trousers": "a colour, loose 0.012, end 1", "boots": "a colour, top #..., high 0.55, sole #...",
    "coat": "a colour, lining #..., edge #..., sleeve 0, low 0.27, gap 18, open 0.045, flare 0.07, front 1; how it hangs: strands 8 and links 3 (more: it folds finer), waves 7, deep 1 (its folds)", "skirt": "a colour, lining #..., edge #..., low 0.2, gap 0, flare 0.05, front 1",
    "belt": "a colour, buckle #..., high 0.03", "sash": "a colour, high 0.045, long 0.25", "strap": "a colour, side 1", "scarf": "a colour, long 0.3", "bracers": "a colour, edge #...", "gloves": "a colour", "wraps": "a colour",
    "hat": "reed, cap, pot or hood, a colour, band #...", "plates": "a colour, rim #..., second #...", "mask": "a colour, second #...", "cape": "a colour, lining #..., low 0.4", "bag": "a colour, side 1",
    "weapon": "oar, spear or maul (a frog: pencil), a colour, metal #..., wrap #..., tie #..., long 0.92", "glow": "a colour: what shines", "wings": "a colour, second #...", "shell": "a colour, second #...", "belly": "a colour", "picture": "px of its paint: 512, 768, 1024", "seed": "a number: other strokes",
}


class Told(list):
    """Plain sentences about what is wrong."""


def read(text, told=None):
    """-> {word: {"colour": first colour, "words": [...], name: colour or number}}"""
    told = Told() if told is None else told
    out = {}
    for no, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("//") or line.startswith("# "):
            continue
        if ":" not in line:
            told.append("line %d: \"%s\" needs a word and a colon, like  shirt: #d8c8a8" % (no, line))
            continue
        word, rest = (x.strip() for x in line.split(":", 1))
        word = word.lower()
        if word not in LINES:
            near = difflib.get_close_matches(word, LINES, 1)
            told.append("line %d: I don't know \"%s\"%s" % (no, word, ", do you mean \"%s\"?" % near[0] if near else ". Known: " + ", ".join(sorted(LINES))))
            continue
        d = {"words": [], "line": no}
        for part in rest.split(","):
            part = part.strip()
            if not part:
                continue
            bits = part.split()
            if COLOUR.match(bits[0]):
                d.setdefault("colour", bits[0].lower())
            elif bits[0].startswith("#"):
                told.append("line %d: %s is no colour. A colour has six signs after #, like #a83a2e" % (no, bits[0]))
            elif len(bits) > 1 and COLOUR.match(bits[-1]):
                d[" ".join(bits[:-1]).lower()] = bits[-1].lower()
            elif len(bits) > 1 and _number(bits[-1]) is not None:
                d[" ".join(bits[:-1]).lower()] = _number(bits[-1])
            elif _number(part) is not None:
                d["number"] = _number(part)
            else:
                d["words"].append(part if word == "name" else part.lower())
        out[word] = d
    return out


def _number(s):
    try:
        return float(s)
    except ValueError:
        return None


def number(d, word, usual, least, most, told, whose):
    v = d.get(word, usual)
    if not isinstance(v, (int, float)):
        told.append("line %d: %s of %s must be a number between %g and %g" % (d.get("line", 0), word, whose, least, most))
        return usual
    if not least <= v <= most:
        told.append("line %d: %s %g of %s is out of %g to %g, so %g is taken" % (d.get("line", 0), word, v, whose, least, most, min(max(v, least), most)))
        return min(max(v, least), most)
    return v

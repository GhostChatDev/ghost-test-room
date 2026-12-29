"""The orders: exact words for the picture maker. Three pictures at most: the hero whole (the reference), his 12 pieces, and one piece again if it failed.

    o = order(who, style, weapon, colours, cloth, key, heads, build)      the facts, kept in order.json: cut and check read them
    whole(o)  pieces(o)  again(o, name, why)  pose(o, text)        the texts
"""
import math

import pic_body

KEYS = {"pink": ("#ff00ff magenta", "pink, purple or magenta"), "green": ("#00ff00 green", "bright green")}
STYLES = {
    "painted": "Hand-painted game art: big clear shapes, soft visible brush strokes, few small details, strong light and dark. Clean closed outlines.",
    "pixel": "Big simple shapes, at most 12 flat colours, two or three hard steps of light, no fine texture: this will be shrunk to a small pixel hero. Do NOT draw pixels or a grid yourself."}
LIGHT = "The same soft light from the upper left on everything, no hard shadow side."


def order(who, style="painted", weapon="", colours="", cloth=(), key="pink", heads=0, build=""):
    told, things = [], {}
    for words in cloth:
        name, on = pic_body.cloth_name(words), pic_body.painted_on(words)
        if on:
            who += ", " + words
            told.append("%s: no piece of its own, it is painted on %s. I put it into the words for the hero." % (words, on))
        elif name in things:
            told.append("%s: a second %s, only one can be a piece. Say it in --who, then it is painted on him." % (words, name))
        else:
            things[name] = words
            if name not in pic_body.PIECES:
                told.append("%s: I don't know \"%s\". It becomes a cloth on the trunk, behind him. Elsewhere: after the cut hero.py joint <pack> %s.hangs=head %s.at=x,y" % (words, name, name, name))
    weapon = "" if weapon.strip().lower() in ("", "none", "no") else weapon
    build = build or pic_body.build_of(who)
    cells = pic_body.sheet(bool(weapon), list(things))
    told += ["%s: no place left for it among the 12. After the cut order it alone: hero.py order --again %s, then cut --only %s." % (words, n, n) for n, words in things.items() if n not in cells]
    return {"who": who, "style": style, "weapon": weapon, "colours": colours, "cloth": things, "key": key, "told": told, "build": build, "heads": heads or pic_body.BUILDS[build]["heads"],
            "cells": cells}


def _ground(o):
    key, never = KEYS[o["key"]]
    return ("Background: one flat solid %s everywhere, also in every gap. No floor, no shadow, no glow, no gradient, no text, no numbers, no border, no lines between things. "
            "No %s anywhere on the character." % (key, never))


def _hero(o):
    return "%s.%s%s" % (o["who"].rstrip("."), " Colours: %s." % o["colours"] if o["colours"] else "", " Weapon: %s." % o["weapon"] if o["weapon"] else "")


def _about(share):
    """0.23 -> "a quarter": a picture maker understands words better than numbers."""
    words = {0.5: "half", 0.4: "two fifths", 0.33: "a third", 0.25: "a quarter", 0.2: "a fifth", 0.165: "a sixth", 0.125: "an eighth", 0.1: "a tenth"}
    return words[min(words, key=lambda v: abs(math.log(v / share)))]


def _legs(o):
    s, build = pic_body.shares(o["heads"], o.get("build", "usual")), o.get("build", "usual")
    long_ = s["thigh"] + s["shin"] + s["foot"] * pic_body.ANKLE
    return {"stout": "a broad trunk, short sturdy legs (%s of the height), big hands and feet", "lanky": "long thin arms, very long thin legs (more than %s of the height)"}.get(
        build, "long legs (%s of the height)" if long_ > 0.45 else "short legs (%s of the height)") % _about(long_)


def whole(o):
    wears = " Wears: %s." % ", ".join(o["cloth"].values()) if o["cloth"] else ""
    return ("One original game character: %s%s\n%s %s\nFull body from the side, exact profile, facing RIGHT, standing upright, about %g heads tall, %s. "
            "Arms a little away from the body, one forward and one back, legs apart, so that no limb hides another. Both feet flat on one line. %s"
            "Nothing cut off, empty space all around.\n%s\nA design of its own: not a known character, no logo."
            % (_hero(o), wears, STYLES[o["style"]], LIGHT, o["heads"], _legs(o), "The weapon in the near hand, pointing forward and down, clear of the legs. " if o["weapon"] else "", _ground(o)))


def _ask(o, name):
    text = pic_body.kind(name)["ask"]
    more = o["cloth"].get(name) or (o["weapon"] if name == "weapon" else "")
    return text + (" (%s)" % more if more else "")


def pieces(o):
    lines = []
    for i, name in enumerate(o["cells"]):
        lines.append("%d. row %d, column %d: %s" % (i + 1, i // 4 + 1, i % 4 + 1, _ask(o, name) if name else "leave this place EMPTY, only the background"))
    count = sum(1 for n in o["cells"] if n)
    share = pic_body.shares(o["heads"], o.get("build", "usual"))
    return ("Using the attached picture as the character reference, draw the SAME character taken apart like a paper puppet: exactly %d separate pieces in an invisible grid, 4 across and 3 down, "
            "each piece in the middle of its own place, with a wide gap to all others.\n%s\n%s\n"
            "Rules for every piece: seen from the side, the character faces RIGHT. The same scale as in the whole figure, NOT all pieces as large as their place: "
            "a leg piece is about %s of his height, the hand only %s. "
            "Arms and legs hang STRAIGHT DOWN, not bent, not slanted. Each limb is drawn whole, also where another piece will cover it later, and ends ROUND at both joints like the end of a sausage. "
            "Only ONE arm and ONE leg. No piece touches another one or the border of the picture.\n%s %s\n%s"
            % (count, "\n".join(lines), "Same outfit, same colours, same line weight as the reference.", _about(share["thigh"]), _about(share["hand"]), STYLES[o["style"]], LIGHT, _ground(o)))


def again(o, name, why=""):
    return ("Using the attached picture as the character reference, draw ONE single piece of the SAME character, as for a paper puppet: %s.%s\n"
            "Seen from the side, the character faces right. Drawn whole, round ends at the joints, straight up and down%s, in the middle of the picture, filling about two thirds of its height, touching nothing. "
            "Same outfit, same colours, same line weight as the reference. %s %s\n%s"
            % (_ask(o, name), " Important: %s." % why.rstrip(".") if why else "", " (toes to the right)" if name.startswith("foot") else "", STYLES[o["style"]], LIGHT, _ground(o)))


def pose(o, text):
    return ("Using the attached picture as the character reference, draw the SAME character in a new pose: %s. Side view, facing right, full body, both feet visible, the character as large as in the reference, "
            "empty space around. One character only. Same outfit, same colours, same proportions and same line weight as the reference. %s\n%s" % (text.rstrip("."), LIGHT, _ground(o)))

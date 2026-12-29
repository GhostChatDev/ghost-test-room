#!/usr/bin/env python3
"""A painted place for a game with kit/world. Two ways, one door. Python 3.9 or newer with Pillow, numpy and scipy. No network.

PAINTED BY CODE, from a short text (place.txt):
    python3 tools/pictures/place.py new art/meadow                 a text to begin with (--like meadow, village or tower), and level.txt: where the ground goes
    python3 tools/pictures/place.py paint art/meadow               paints it, in about a minute; --only reeds paints just that anew
    python3 tools/pictures/place.py words                          every word the text knows
    python3 tools/pictures/place.py sheet art/meadow               sheet.jpg: everything on one picture; --hour 20
    python3 tools/pictures/place.py check art/meadow               what is wrong, in plain words
FROM OWN PICTURES (drawn, or made by a picture maker; they go into <folder>/raw):
    python3 tools/pictures/place.py order --what "a river ford between willows, late summer evening" --light left --out art/ford
    order -> sky.png, look at it, the six others with it as the reference -> check -> cut -> look at look.jpg
    order --more far: a second picture that goes on where the first one ends.   order --more props --props "tree stump, broken cart": up to eight more things
    set art/ford willow.tall=2.7      cut art/ford --pixel 270 --colours 48: as pixel art, with place.gd for kit/stage
Both end in the same folder: place.json, pictures, level.txt. In the game one line:  WldPlace.open(world, "res://art/meadow")
Every command ends with "next: ...", do what it says.
"""
import argparse
import json
import os
import shutil
import sys
import time

from PIL import Image

import plc_ground
import plc_look
import plc_match
import plc_order
import plc_pack
import plc_pixel
import plc_props
import plc_read
import wld_check
import wld_own
import wld_pack
import wld_read

ME = "python3 tools/pictures/place.py"
LONGER = ("sky", "far", "middle", "trees", "props", "near")


def say(text, next_):
    print(text)
    print("next: " + next_)
    return 0


def stop(text, next_):
    print("cannot do it: " + text)
    print("next: " + next_)
    raise SystemExit(1)


def the_order(folder):
    path = os.path.join(folder, "raw", "order.json")
    if not os.path.isfile(path):
        stop("%s is missing: I must know where the light comes from and which things are on props.png" % path, "%s order --what \"...\" --light left --out %s     (then put your pictures into %s/raw)" % (ME, folder, folder))
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def keep(o, folder):
    os.makedirs(os.path.join(folder, "raw"), exist_ok=True)
    with open(os.path.join(folder, "raw", ".gdignore"), "w"):
        pass
    with open(os.path.join(folder, "raw", "order.json"), "w", encoding="utf-8") as f:
        json.dump(o, f, indent=1, ensure_ascii=False)


def cmd_order(a):
    if a.again or a.more:
        o = the_order(a.out)
        base = (a.again or a.more).partition("_")[0]
        if base not in plc_order.PICTURES or a.more and base not in LONGER:
            stop("there is no picture called %s" % (a.again or a.more), "%s order %s --out %s" % (ME, "--again " + "|".join(plc_order.PICTURES) if a.again else "--more " + "|".join(LONGER), a.out))
        there = plc_read.files(a.out).get(base, [])
        name = a.again or "%s_%d" % (base, max(2, len(there) + 1))
        if a.again.startswith("props_") and a.again not in o:
            stop("nobody has ordered %s yet" % a.again, "%s order --more props --props \"tree stump, broken cart, tall flowers\" --out %s" % (ME, a.out))
        if base == "props" and a.more:
            waits = next((n for n in o if n.startswith("props_") and int(n[6:]) > len(there)), None)
            if waits:
                stop("%s is ordered and not there yet" % waits, "make it first. Its words: %s order --again %s --out %s" % (ME, waits, a.out))
            name = plc_order.more_things(o, a.props)
            keep(o, a.out)
            print("".join("  - %s\n" % t for t in o["told"]), end="")
        return say(plc_order.call(o, a.out, name, a.why), "make the picture with exactly these words, then: %s check %s" % (ME, a.out))
    if not a.what:
        stop("--what is missing: one line that says which place it is", ME + " order --what \"a river ford between willows, late summer evening\" --light left --out art/ford")
    o = plc_order.order(a.what, a.light, a.style, a.key, a.props, a.colours)
    if len(o["props"]) < 1:
        stop("--props names nothing", "leave --props away, or name up to eight things: --props \"old willow, mossy boulder, reeds\"")
    keep(o, a.out)
    print("".join("  - %s\n" % t for t in o["told"]) + "Seven pictures. First the sky alone; it goes along with every other picture as the reference. Give the texts word for word.\n")
    for i, name in enumerate(plc_order.PICTURES):
        print("=== PICTURE %d: %s ===\n%s\n" % (i + 1, name, plc_order.call(o, a.out, name)))
        if i == 0:
            print("Look at it. Go on only if its bright side is on the %s and its lower part is calm haze. Else make it again.\n" % plc_order.SIDES[o["light"]][0])
    return say("", "make %s/raw/sky.png, look at it, make the six others, then: %s check %s" % (a.out, ME, a.out))


def _report(told, folder):
    """What was wrong, the grave ones first; answers the picture that has to be made again, if there is one."""
    marks = {2: "MAKE AGAIN", 1: "look", 0: "to know"}
    for grave, name, text in told:
        print("  - %s: %s: %s" % (marks[grave], name, text))
    return next((name for grave, name, _ in told if grave == 2), None)


def _again(told, name, folder):
    if not os.path.exists(os.path.join(folder, "raw", name + ".png")) and not any(f == name for fs in plc_read.files(folder).values() for f in (os.path.splitext(os.path.basename(p))[0] for p in fs)):
        return "make %s/raw/%s.png. Its words: %s order --again %s --out %s" % (folder, name, ME, name, folder)
    ask = next((t.split("Ask: \"", 1)[1].rstrip("\"") for g, n, t in told if g == 2 and n == name and "Ask: \"" in t), "")
    return "%s order --again %s%s --out %s" % (ME, name, " --why \"%s\"" % ask.replace("\"", "'") if ask else "", folder)


EXAMPLES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "proof", "arcade", "kit", "world", "places")


def _text(place):
    """The place.txt of a folder, or the file itself; "" when the place is made of own pictures."""
    path = place if place.endswith(".txt") else os.path.join(place, "place.txt")
    return path if os.path.isfile(path) else ""


def cmd_new(a):
    if _text(a.place):
        stop("%s has a place.txt already, I don't write over it" % a.place, "%s paint %s" % (ME, a.place))
    known = sorted(os.listdir(EXAMPLES)) if os.path.isdir(EXAMPLES) else []
    if a.like not in known:
        stop("there is no example \"%s\"" % a.like, "%s new %s --like %s" % (ME, a.place, "|".join(known)))
    os.makedirs(a.place, exist_ok=True)
    for f in ("place.txt", "level.txt"):
        shutil.copyfile(os.path.join(EXAMPLES, a.like, f), os.path.join(a.place, f))
    return say("%s/place.txt says what is painted, %s/level.txt where the ground goes and what stands on it. Change a word or two." % (a.place, a.place), "%s paint %s" % (ME, a.place))


def cmd_paint(a):
    path = _text(a.place)
    if not path:
        stop("there is no place.txt in %s" % a.place, "%s new %s" % (ME, a.place))
    text = wld_read.read(path)
    parts = ["sky", "ground", "things", "hangs"] + [n for n, _ in text.layers]
    if a.only and a.only not in parts:
        stop("this place has no part \"%s\"" % a.only, "%s paint %s --only %s" % (ME, a.place, "|".join(parts)))
    start = time.time()
    got = wld_pack.make(path, a.only or None, lambda t: print("  " + t, flush=True))
    print("".join("  - %s\n" % t for t in got["told"]) + "%s: %.1f MB of files, %.0f MB on the graphics card, %d s" % (text.folder, got["bytes"] / 1e6, got["memory"], time.time() - start))
    return say("", "%s sheet %s     and LOOK at it. Then in the game: %s" % (ME, text.folder if a.place.endswith(".txt") else a.place, _open_it(text.folder)))


def cmd_words(a):
    return say(wld_read.words(), "%s new art/meadow" % ME)


def cmd_sheet(a):
    if not os.path.isfile(os.path.join(a.place, "place.json")):
        stop("%s is not painted yet" % a.place, "%s paint %s" % (ME, a.place))
    out = os.path.join(a.place, "sheet.jpg")
    wld_check.sheet(a.place, a.hour).save(out, quality=88)
    return say("", "LOOK at %s. Something is ugly? Another seed, or: %s paint %s --only things     Delete sheet.jpg before the game goes out" % (out, ME, a.place))


def cmd_look(a):
    wrong = wld_check.look(a.place)
    for t in wrong:
        print("  - " + t)
    root = os.path.abspath(a.place)
    while os.path.dirname(root) != root and not os.path.isfile(os.path.join(root, "project.godot")):
        root = os.path.dirname(root)
    print("Pictures: %s" % ("nothing wrong found" if not wrong else "%d to mend" % len(wrong)))
    in_game = os.path.isfile(os.path.join(root, "project.godot"))
    at = _inside(a.place) if in_game else "art/" + os.path.basename(os.path.abspath(a.place))
    say("", ("" if in_game else "copy the folder into your game, for example to %s, then there: " % at) + "the ground, the ledges and what floats: godot --headless -s res://kit/world/tools/check.gd -- place=res://%s" % at + ("     (in %s)" % root if in_game else ""))
    return 1 if wrong else 0


def cmd_check(a):
    if _text(a.place) or a.place.endswith(".txt"):
        a.place = os.path.dirname(a.place) if a.place.endswith(".txt") else a.place
        return cmd_look(a)
    o = the_order(a.place)
    there, told = plc_read.files(a.place), []
    if not there:
        stop("there is no picture in %s/raw yet" % a.place, "%s order --again sky --out %s     gives the words of the first one" % (ME, a.place))
    for base in plc_order.PICTURES:
        for path in there.get(base, []):
            name = os.path.splitext(os.path.basename(path))[0]
            r = _read(path, name, o)
            wrong = r.told + plc_match.lit(r, o["light"])
            wrong += plc_props.split(r.rgba, o.get(name) or o["props"])[1] if base == "props" else plc_ground.missing(plc_ground.bands(r.rgba)) if base == "ground" else []
            told += [(g, name, t) for g, t in wrong]
            print("%s: %s" % (name, "good" if not wrong else "%d %s" % (len(wrong), "thing to tell" if len(wrong) == 1 else "things to tell")))
        if base not in there:
            told.append((2, base, "is not there yet"))
    told.sort(key=lambda t: -t[0])
    name = _report(told, a.place)
    if name:
        return say("%d of %d pictures are there." % (sum(b in there for b in plc_order.PICTURES), len(plc_order.PICTURES)), _again(told, name, a.place))
    return say("Nothing has to be made again.", "%s cut %s" % (ME, a.place))


def _read(path, name, o):
    try:
        return plc_read.read(path, name, o)
    except (OSError, ValueError) as e:
        stop("%s can't be read (%s)" % (path, e), "%s order --again %s     and save the picture as PNG, JPEG or WebP" % (ME, name))


def cmd_cut(a):
    o, start = the_order(a.place), time.time()
    if a.pixel and not 90 <= a.pixel <= 540:
        stop("--pixel is the height of the game's picture in px, from 90 to 540", "%s cut %s --pixel 270 --colours 48" % (ME, a.place))
    if not 12 <= a.colours <= 128:
        stop("--colours goes from 12 to 128", "%s cut %s --pixel 270 --colours 48" % (ME, a.place))
    there = plc_read.files(a.place)
    if "sky" not in there or len(there) < 2:
        missing = next(n for n in plc_order.PICTURES if n not in there)
        stop("a place needs its sky and at least one more picture, %s/raw/%s.png is not there" % (a.place, missing), "%s order --again %s --out %s" % (ME, missing, a.place))
    for paths in there.values():                                               # a broken file is told before the long work begins
        for p in paths:
            try:
                with Image.open(p) as im:
                    im.verify()
            except (OSError, SyntaxError, ValueError) as e:
                stop("%s can't be read (%s)" % (p, e), "%s order --again %s --out %s     and save the picture as PNG, JPEG or WebP" % (ME, os.path.splitext(os.path.basename(p))[0], a.place))
    pack = plc_pack.make(a.place, o)
    if a.name:
        pack.json["name"] = a.name
    out = a.place
    if a.pixel:
        pack, out = plc_pixel.shrunk(pack, a.pixel, a.colours), os.path.join(a.place, "pixel_%d" % a.pixel)
        os.makedirs(out, exist_ok=True)
    size = plc_pack.write(pack, out)
    if a.pixel:
        with open(os.path.join(out, "place.gd"), "w", encoding="utf-8") as f:
            f.write(plc_pixel.script(pack, "res://" + _inside(out)))
        im = plc_look.look(pack, 1)
        im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(os.path.join(out, "look.png"))
    else:
        plc_look.look(pack).save(os.path.join(out, "look.jpg"), quality=90)
        wld_own.adopt(out, pack, o["light"])
    look = os.path.join(out, "look.png" if a.pixel else "look.jpg")
    js = pack.json
    print("%s: %d layers, %s, %d things, %.1f MB, %d s. It is three screens wide: %d x %d px" % (out, len(js["layers"]), "ground" if js["ground"] else "NO ground", len(js["props"]), size / 1e6, time.time() - start, *js["size"]))
    name = _report(pack.told, a.place)
    if name:
        return say("The place can be used, but it is not right yet.", "LOOK at %s, then: %s" % (look, _again(pack.told, name, a.place)))
    game = "Then bake it, see the first lines of %s/place.gd" % out if a.pixel else "Then in the game: %s, kit/world" % _open_it(out)
    return say("", "LOOK at %s: joins, light, sizes beside the body. Is it right? %s" % (look, game))


def _inside(folder):
    """The path as the game knows it: below the nearest folder with a project.godot."""
    here = os.path.abspath(folder)
    up = here
    while os.path.dirname(up) != up:
        up = os.path.dirname(up)
        if os.path.isfile(os.path.join(up, "project.godot")):
            return os.path.relpath(here, up).replace(os.sep, "/")
    return "art/" + os.path.basename(here)


def _open_it(folder):
    """The line for the game. A folder that lies in no project has no address there yet: then it says where to put it first."""
    up = os.path.abspath(folder)
    while os.path.dirname(up) != up:
        up = os.path.dirname(up)
        if os.path.isfile(os.path.join(up, "project.godot")):
            return "WldPlace.open(world, \"res://%s\")" % _inside(folder)
    at = "art/" + os.path.basename(os.path.abspath(folder))
    return "copy the folder into your game, for example to %s, then  WldPlace.open(world, \"res://%s\")" % (at, at)


def cmd_set(a):
    o = the_order(a.place)
    known = plc_order.things(o)
    if not a.words:
        return say("Things of this place: " + ", ".join("%s (%s)" % p for p in known.items()), "%s set %s %s.tall=1.5 %s.sway=0.4" % (ME, a.place, *[next(iter(known))] * 2))
    for w in a.words:
        key, _, value = w.partition("=")
        name, _, what = key.partition(".")
        try:
            number = float(value)
        except ValueError:
            number = -1.0
        if name not in known or what not in ("tall", "sway") or not 0 <= number <= 8 or what == "sway" and number > 1 or what == "tall" and number < 0.05:
            stop("I don't understand \"%s\"" % w, "write <thing>.tall=<heights of the hero, 0.05 to 8> or <thing>.sway=<0 to 1>. Things: %s" % ", ".join(known))
        o.setdefault("set", {})[key] = number
    keep(o, a.place)
    return say("Kept: " + ", ".join("%s=%g" % v for v in o["set"].items()), "%s cut %s" % (ME, a.place))


def main(args=None):
    p = argparse.ArgumentParser(prog="place.py", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="command")
    c = sub.add_parser("new", help="a text to begin with")
    c.add_argument("place")
    c.add_argument("--like", default="meadow", help="meadow, village or tower")
    c.set_defaults(go=cmd_new)
    c = sub.add_parser("paint", help="paints the place of a text")
    c.add_argument("place")
    c.add_argument("--only", default="", help="one part anew: sky, ground, things, hangs (what lives and what hangs on strings) or the name of a layer")
    c.set_defaults(go=cmd_paint)
    c = sub.add_parser("words", help="every word a text knows")
    c.set_defaults(go=cmd_words)
    c = sub.add_parser("sheet", help="everything that was painted on one picture")
    c.add_argument("place")
    c.add_argument("--hour", type=float, default=None)
    c.set_defaults(go=cmd_sheet)
    c = sub.add_parser("order", help="the exact words for the seven pictures")
    c.add_argument("--what", default="", help="the place in one line, with the time of day")
    c.add_argument("--light", default="left", choices=list(plc_order.SIDES), help="the side the light comes from")
    c.add_argument("--style", default="painted", choices=list(plc_order.STYLES))
    c.add_argument("--key", default="pink", choices=list(plc_order.KEYS), help="the ground colour; green when the place itself is pink or violet")
    c.add_argument("--props", default="", help="up to eight things, with commas: \"old willow, mossy boulder, reeds\"; also with --more props")
    c.add_argument("--colours", default="", help="the few colours of the place in words")
    c.add_argument("--again", default="", metavar="PICTURE", help="the words of one picture once more")
    c.add_argument("--more", default="", metavar="LAYER", help="the words of one more picture of a layer: %s" % ", ".join(LONGER))
    c.add_argument("--why", default="", help="with --again: what must be different this time")
    c.add_argument("--out", default="art/place")
    c.set_defaults(go=cmd_order)
    c = sub.add_parser("check", help="what is wrong with each picture, and what to order again")
    c.add_argument("place")
    c.set_defaults(go=cmd_check)
    c = sub.add_parser("cut", help="join, match, cut: place.json and look.jpg")
    c.add_argument("place")
    c.add_argument("--name", default="")
    c.add_argument("--pixel", type=int, default=0, metavar="270", help="as pixel art: the height of the game's picture in px")
    c.add_argument("--colours", type=int, default=48, help="with --pixel: how many colours the whole place has")
    c.set_defaults(go=cmd_cut)
    c = sub.add_parser("set", help="how tall a thing is and how much it sways: willow.tall=2.7 willow.sway=0.6")
    c.add_argument("place")
    c.add_argument("words", nargs="*")
    c.set_defaults(go=cmd_set)
    a = p.parse_args(args)
    if not a.command:
        p.print_help()
        return say("", ME + " new art/meadow     or, with own pictures: " + ME + " order --what \"...\" --light left --out art/place")
    return a.go(a)


if __name__ == "__main__":
    sys.exit(main())

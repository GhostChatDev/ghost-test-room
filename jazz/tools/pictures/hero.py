#!/usr/bin/env python3
"""A hero from pictures: a picture maker paints him, this tool cuts him out. Python 3.9 or newer with Pillow and numpy. No network.

START:  python3 tools/pictures/hero.py order --who "a young courier of the salt marsh, white swept hair" --weapon "broad short sword" --cloth "long tail of hair, coat skirt, ochre scarf" --out art/hero
Then do what the last line says ("next: ..."). Every command ends with such a line. Chapter 43 tells the same in more words.

Way A, the best:    order -> (make the pictures) -> cut -> look at raw/sheet.png -> check
             a picture of the whole hero is there already:  order --who "..." --have <picture>, then only his pieces must be made
Way B, no new picture at all, for the usual body with arms and legs apart, no cape or beard:   grid -> (read the points off) -> points -> split -> look -> check
Way C, one picture for each pose:    order --pose -> (make them) -> poses art/poses --pixel 72 -> look -> check
The pack is the folder: pack.json and one PNG for each piece. In raw/ (Godot leaves it alone): the orders, the pictures as they came, sheet.png to look at.
"""
import argparse
import json
import os
import sys

import numpy as np
from PIL import Image

import pic_body
import pic_check
import pic_cut
import pic_key
import pic_order
import pic_pack
import pic_poses
import pic_size
import pic_split
from pic_shape import Shape

ME = "python3 tools/pictures/hero.py"


def say(text, next_):
    print(text)
    print("next: " + next_)
    return 0


def stop(text, next_):
    print("cannot do it: " + text)
    print("next: " + next_)
    raise SystemExit(1)


def picture(path):
    if not path or not os.path.isfile(path):
        stop("there is no picture %s" % path, "give the path of a PNG, JPEG or WebP that is there")
    return Image.open(path)


def the_order(folder):
    """order.json of the hero, or {} when he was not ordered with this tool."""
    path = os.path.join(folder, "raw", "order.json")
    if os.path.isfile(path):
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    return {}


def the_pack(folder):
    if not os.path.isfile(os.path.join(folder, "pack.json")):
        stop("there is no pack.json in %s" % folder, "%s cut <picture with the pieces> --out %s" % (ME, folder))
    return pic_pack.load(folder)


def cmd_order(a):
    if a.again or a.pose:
        o = the_order(a.out)
        if not o:
            stop("%s/raw/order.json is missing" % a.out, "%s order --who \"...\" --out %s" % (ME, a.out))
        name = a.again or "pose"
        text = pic_order.again(o, a.again, a.why) if a.again else pic_order.pose(o, a.pose)
        file = "%s/raw/%s.png" % (a.out, name)
        go = "%s cut %s --only %s --out %s" % (ME, file, a.again, a.out) if a.again else "make one such picture for each pose, then: %s poses --help" % ME
        return say(_call(file, "1:1", text, a.out + "/raw/ref.png"), "make the picture with exactly these words, then: " + go)
    if not a.who:
        stop("--who is missing: one line that says who the hero is", ME + " order --who \"a small beekeeper knight in yellow wax armour\" --out art/hero")
    o = pic_order.order(a.who, a.style, a.weapon, a.colours, [c.strip() for c in a.cloth.split(",") if c.strip()], a.key, a.heads, a.build)
    if a.have:
        picture(a.have).save(os.path.join(pic_pack.raw_folder(a.out), "ref.png"))
    with open(os.path.join(pic_pack.raw_folder(a.out), "order.json"), "w", encoding="utf-8") as f:
        json.dump(o, f, indent=1, ensure_ascii=False)
    print("".join("  - %s\n" % t for t in o["told"]) + "His body: %s, %g heads tall (--build %s, --heads change it)." % (o["build"], o["heads"], "/".join(pic_body.BUILDS)))
    if a.have:
        print("The whole hero is there: %s/raw/ref.png. One picture is to be made, word for word like this.\n" % a.out)
    else:
        print("Two pictures, one after the other. Give the texts word for word. The reference goes along with every later picture.\n")
        print("=== PICTURE 1: the whole hero ===\n" + _call(a.out + "/raw/ref.png", "1:1", pic_order.whole(o)))
        print("Look at it. Goes on only if he is right: seen from the side, facing right, no limb hidden, flat ground. Else make it again.\n")
    print("=== PICTURE 2: his pieces ===\n" + _call(a.out + "/raw/pieces.png", "3:4", pic_order.pieces(o), a.out + "/raw/ref.png"))
    return say("", "make %s, then: %s cut %s/raw/pieces.png --out %s" % ("picture 2" if a.have else "picture 1, look at it, make picture 2", ME, a.out, a.out))


def _call(path, aspect, text, reference=""):
    """How the picture is ordered: the arguments of make_image (Ghost Code); other agents give the same three things to their own tool."""
    head = "make_image: path \"%s\", aspect \"%s\"%s, prompt:" % (path, aspect, ", reference \"%s\" (the picture it must match)" % reference if reference else "")
    return head + "\n---\n" + text + "\n---"


def cmd_cut(a):
    o = the_order(a.out)
    if a.only:
        return _cut_one(a, o)
    pack = pic_cut.cut(picture(a.picture), o, a.name, a.as_drawn)
    return finish(pack, a.out, pack["problems"])


def finish(pack, folder, told, accepted=None):
    """Looks at the pack once more, writes it and says what comes next. told: what was wrong on the picture itself."""
    ref = os.path.join(folder, "raw", "ref.png")
    ref = pic_key.clear_key(Image.open(ref)).rgba if os.path.isfile(ref) else None
    pack.update(from_picture=told, accepted=accepted or {})
    all_ = told + [p for p in pic_check.pack_problems(pack, ref) if not (p.endswith("--again " + p.split(":")[0]) and any(t.startswith(p.split(":")[0] + ":") and "--again" in t for t in told))]
    pack["problems"] = [p for p in all_ if p[:p.find(":") + 14] not in [q[:q.find(":") + 14] for qs in pack["accepted"].values() for q in qs]]
    pic_pack.save(pack, folder)
    return _report(pack, folder)


def _cut_one(a, o):
    """One piece again, into a pack that is there."""
    pack = the_pack(a.out)
    shape, problems = pic_cut.one(picture(a.picture), a.only, o)
    if shape is None:
        return say("\n".join(problems), "%s order --again %s --out %s" % (ME, a.only, a.out))
    shapes = shapes_of(pack)
    old = shapes.get(a.only)
    shapes[a.only] = shape
    pic_size.fit(shapes, a.only, pic_body.shares(pack.get("heads", 0), pack.get("build", "usual")), pack["height"], old)
    if old is not None and old.marks:                                  # the eye: as far from the joint as before
        shape.marks = {k: [p[i] - old.start[i] + shape.start[i] for i in (0, 1)] for k, p in old.marks.items()}
        problems.append("%s: I put its %s where it was on the old picture. Look, and set it: hero.py joint <pack> %s.%s=x,y; then --ok %s" % (a.only, ", ".join(old.marks), a.only, next(iter(old.marks)), a.only))
    keep = [p for p in pack.get("from_picture", []) if not p.startswith(a.only + ":")]
    accepted = {n: v for n, v in pack.get("accepted", {}).items() if n != a.only}
    return finish(made_again(pack, shapes), a.out, keep + problems, accepted)


def made_again(pack, shapes):
    """The pack from its pieces, after a change. Every word that was set by hand stays, also those only the game reads: hangs, at, stiff, weight, side ..."""
    new = pic_pack.make(shapes, pack["name"], pack["source"], pack.get("heads", 6.0))
    for word, value in pack.items():
        if word not in new or word == "ground":
            new[word] = value
    for n, e in new["pieces"].items():
        e.update({word: v for word, v in pack["pieces"].get(n, {}).items() if word not in ("file", "from", "to", "size", *shapes[n].marks)})
    return new


def shapes_of(pack):
    """The pieces of a finished pack as Shapes again, with the joints that stand in it."""
    out = {}
    for n, e in pack["pieces"].items():
        s = Shape(pack["_pictures"][n], n, upright=False)
        s.start, s.end = list(e["from"]), list(e["to"]) if "to" in e else None
        s.marks = {"eye": list(e["eye"])} if "eye" in e else {}
        out[n] = s
    return out


def _report(pack, folder):
    lines = ["%s: %d pieces, the hero stands %d px high" % (folder, len(pack["pieces"]), pack["height"])]
    lines += ["  (%s)" % n for n in pack.get("notes", [])]
    lines += ["  - " + p for p in pack["problems"]] or ["  no problem found by numbers"]
    first = pack["problems"][0].split(":")[0] if pack["problems"] else ""
    if not pack["problems"]:
        return say("\n".join(lines), "LOOK at %s/raw/sheet.png (red = from, blue = to, right: put together). A joint is wrong: %s joint %s <piece>.from=x,y (px of <piece>.png)" % (folder, ME, folder))
    if first in pack["pieces"] or first in pic_body.PIECES:
        return say("\n".join(lines), "LOOK at %s/raw/sheet.png, then mend the first one: %s order --again %s --why \"...\" --out %s" % (folder, ME, first, folder))
    if pack["source"] == "split" and first == "picture":
        return say("\n".join(lines), "LOOK at %s/raw/sheet.png. If he looks like that, take way A: %s order --who \"...\" --cloth \"...\" --have <this picture> --out %s" % (folder, ME, folder))
    return say("\n".join(lines), "LOOK at %s/raw/sheet.png, then make the picture again with the words above added to the order" % folder)


def _points(a):
    path = os.path.join(a.out, "raw", "joints.json")
    if not os.path.isfile(path):
        return path, None
    try:
        with open(path, encoding="utf-8") as f:
            return path, json.load(f)
    except ValueError as e:
        stop("%s is no good JSON: %s" % (path, e), "mend it; a point is \"knee_n\": [606, 1036]")


def cmd_grid(a):
    """A grid over the picture; the first time with points by the rules of the body, to be put right."""
    im = picture(a.picture)
    path, joints = _points(a)
    raw = pic_pack.raw_folder(a.out)
    if joints is None:
        joints = pic_split.guess(im)
        with open(path, "w", encoding="utf-8") as f:
            f.write("{\n " + ",\n ".join("%s: %s" % (json.dumps(k), json.dumps(v)) for k, v in joints.items()) + "}\n")
    zoom = [float(v) for v in a.zoom.split(",")] if a.zoom else None
    pic_split.grid(im, None if a.plain else joints, zoom).save(os.path.join(raw, "grid.png"))
    return say("%s/grid.png: numbers are px of the picture. The points are in %s; _n = near side (red), _f = far side (blue).\nNeeded: %s\nIf there: %s, and %s"
               % (raw, path, " ".join(pic_split.NEEDED), " ".join(pic_split.MORE), pic_split.CLOTH),
               "LOOK at %s/grid.png, write the right numbers into %s, run this command again (--zoom x,y shows one place large); all points in the middle of their joints: %s split %s --out %s" % (raw, path, ME, a.picture, a.out))


cmd_points = cmd_grid


def cmd_split(a):
    path, joints = _points(a)
    if joints is None:
        stop("there are no points yet (%s)" % path, "%s grid %s --out %s" % (ME, a.picture, a.out))
    try:
        pack = pic_split.split(picture(a.picture), joints, the_order(a.out), a.name, a.far)
    except ValueError as e:
        stop(str(e), "%s grid %s --out %s" % (ME, a.picture, a.out))
    return finish(pack, a.out, pack["problems"])


def cmd_poses(a):
    if not os.path.exists(a.poses):
        stop("there is no %s" % a.poses, "give the folder with one picture for each pose, or the atlas.json of the Ghost sprite kit")
    had = not os.path.isdir(a.poses) or any(os.path.isfile(os.path.join(a.poses, n)) for n in ("poses.json", "sprite.json", "atlas.json"))
    try:
        frames = pic_poses.read_list(a.poses)
        if not frames:
            raise ValueError("no pictures in %s" % a.poses)
        image, js, problems = pic_poses.make(frames, a.height, a.pixel)
    except (ValueError, KeyError, OSError) as e:
        stop("%s %s" % (type(e).__name__, e), "mend %s/poses.json: {\"frames\": [{\"file\": \"slash_2.png\", \"clip\": \"sword_1\", \"phase\": \"active\", \"steps\": 4}]}" % a.poses)
    raw, base = pic_pack.raw_folder(a.out), os.path.join(a.out, a.name)
    Image.fromarray(image).save(base + ".png")
    with open(base + ".json", "w", encoding="utf-8") as f:
        json.dump(js, f)
    pic_poses.look(image, js).save(os.path.join(raw, a.name + "_look.png"))
    lines = ["%s.png + .json: %d frames, he stands %d px high, %d colours" % (base, len(frames), js["height_px"], len(js["palette"]))]
    lines += ["  %s: %s" % (c, ", ".join("%s %d steps (%d pictures)" % (p, js["steps"][c][p], len(js["clips"][c][p])) for p in ps)) for c, ps in js["clips"].items()]
    lines += ["  - " + p for p in problems + pic_check.sheet_problems(image, js)]
    if not had:
        lines.append("  I guessed clips and steps from the file names and wrote them to %s/poses.json" % a.poses)
    return say("\n".join(lines), "LOOK at %s/%s_look.png; clip, phase, steps, \"height\" (crouch) or \"x\" (between the feet) wrong: mend poses.json and run this again; right: SprSheet.open(\"res://%s\")" % (raw, a.name, os.path.relpath(base) if not os.path.relpath(base).startswith("..") else "..."))


def cmd_joint(a):
    """piece.from, .to, .at, .eye = x,y in px of <piece>.png; piece.size = how many times as large as now; piece.hangs = the piece a cloth hangs on."""
    pack = the_pack(a.pack)
    shapes, entries = shapes_of(pack), pack["pieces"]
    for change in a.changes:
        try:
            where, value = change.split("=")
            piece, word = where.split(".")
            shape, spot = shapes[piece], [float(v) for v in value.split(",")] if word != "hangs" else [0, 0]
            if word == "size":
                shape.scale(spot[0])
                for e in entries.values():
                    if e.get("hangs") == piece:
                        e["at"] = [v * spot[0] for v in e["at"]]
            elif word == "hangs":
                shapes[value]                                       # there must be one
                entries[piece].update(hangs=value, at=[round(v, 1) for v in pic_pack.place(piece, shapes, value)])
            elif word == "at":
                entries[piece]["at"] = [spot[0], spot[1]]
            elif word == "eye":
                shape.marks["eye"] = [spot[0], spot[1]]
            else:
                setattr(shape, {"from": "start", "to": "end"}[word], [spot[0], spot[1]])
        except (ValueError, KeyError, IndexError):
            stop("I do not understand %r" % change, "%s joint %s thigh.from=61,40 foot.size=1.2 tail.at=-60,-110 tail.hangs=head head.eye=120,90 (pieces: %s)" % (ME, a.pack, " ".join(shapes)))
    return finish(made_again(pack, shapes), a.pack, pack.get("from_picture", []), pack.get("accepted", {}))


def cmd_check(a):
    """A pack folder, a sheet for SprSheet (path without ending, .json or .png) or a raw picture."""
    if os.path.isdir(a.what):
        pack = the_pack(a.what)
        accepted = pack.get("accepted", {})
        for n in a.ok:
            accepted[n] = [p for p in pack["problems"] if p.startswith(n + ":")] + accepted.get(n, [])
        return finish(pack, a.what, pack.get("from_picture", []), accepted)
    base = os.path.splitext(a.what)[0]
    if os.path.isfile(base + ".json") and os.path.isfile(base + ".png"):
        with open(base + ".json", encoding="utf-8") as f:
            sheet = json.load(f)
        found = pic_check.sheet_problems(np.array(Image.open(base + ".png").convert("RGBA")), sheet)
        return say("\n".join(["%s: %d clips" % (base, len(sheet.get("clips", {})))] + ["  - " + p for p in found] or []),
                   "make the first of these pictures again (order --pose), then poses" if found else "LOOK at %s.png; in the game: SprSheet.open(\"res://%s\")" % (base, base))
    found = pic_cut.cut(picture(a.what), {})["problems"]
    return say("\n".join(["  - " + p for p in found] or ["  no problem found by numbers"]), "%s cut %s --out art/hero" % (ME, a.what))


def parser():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="command", required=True)
    c = sub.add_parser("order", help="prints the exact words for the picture maker")
    c.add_argument("--who", default="", help="one line: who the hero is and what he looks like. Of your own, nobody known")
    c.add_argument("--style", choices=list(pic_order.STYLES), default="painted")
    c.add_argument("--weapon", default="", help="one weapon, or nothing")
    c.add_argument("--colours", default="", help="three to five colours")
    c.add_argument("--cloth", default="", help="up to 3 things that wave, with commas: long tail of hair, coat skirt, cape, scarf ...")
    c.add_argument("--key", choices=["pink", "green"], default="pink", help="green when the hero wears pink or purple")
    c.add_argument("--heads", type=float, default=0, help="how many heads tall: 3 is cute, 4.5 stout, 6 a hero (the usual)")
    c.add_argument("--build", choices=list(pic_body.BUILDS), default="", help="his body; without it I listen for words like stout, dwarf, lanky in --who")
    c.add_argument("--have", default="", metavar="PICTURE", help="the whole hero is painted already: this is the reference, only his pieces are ordered")
    c.add_argument("--again", default="", metavar="PIECE", help="the words for one piece alone")
    c.add_argument("--why", default="", help="with --again: what was wrong")
    c.add_argument("--pose", default="", help="the words for one pose (way C)")
    c.add_argument("--out", default="art/hero")
    c = sub.add_parser("cut", help="way A: the picture with the pieces -> a pack")
    c.add_argument("picture")
    c.add_argument("--only", default="", metavar="PIECE", help="the picture has only this piece; the others stay")
    c.add_argument("--as-drawn", action="store_true", help="change no size, also when one piece looks too big or too small")
    c.add_argument("--name", default="hero")
    c.add_argument("--out", default="art/hero")
    for word, what in (("grid", "way B: a numbered grid over the picture of the whole hero, with the points on it"), ("points", "the same: shows the points of joints.json on the picture"),
                       ("split", "way B: the picture and raw/joints.json -> a pack")):
        c = sub.add_parser(word, help=what)
        c.add_argument("picture")
        c.add_argument("--out", default="art/hero")
        if word == "split":
            c.add_argument("--name", default="hero")
            c.add_argument("--far", action="store_true", help="also cut out the far arm and leg (else the near ones are used twice, darker)")
        else:
            c.add_argument("--zoom", default="", metavar="X,Y", help="one place, large")
            c.add_argument("--plain", action="store_true", help="without the points")
    c = sub.add_parser("poses", help="way C: one picture for each pose, or the atlas.json of the Ghost sprite kit -> a sheet for SprSheet")
    c.add_argument("poses")
    c.add_argument("--pixel", type=int, default=0, metavar="PX", help="a real pixel hero, so many px high (48 to 110)")
    c.add_argument("--height", type=int, default=256, help="a painted hero: px high in the sheet")
    c.add_argument("--name", default="poses")
    c.add_argument("--out", default="art/hero")
    c = sub.add_parser("check", help="looks at a pack, a sheet or a picture with strict eyes")
    c.add_argument("what", help="folder of a pack, <name>.json of a sheet, or a raw picture")
    c.add_argument("--ok", action="append", default=[], metavar="PIECE", help="you LOOKED at this piece and it is right: its problems go to `accepted`")
    c = sub.add_parser("joint", help="sets a joint, a size, a place: joint art/hero thigh.from=61,40 thigh.to=58,212 foot.size=1.2 tail.at=-60,-110 tail.hangs=head head.eye=120,90")
    c.add_argument("pack")
    c.add_argument("changes", nargs="+")
    return p


def main(argv=None):
    a = parser().parse_args(argv)
    return globals()["cmd_" + a.command](a)


if __name__ == "__main__":
    sys.exit(main())

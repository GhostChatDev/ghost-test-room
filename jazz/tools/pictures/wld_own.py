"""Own pictures (raw/, cut by plc_pack) as a place of kit world: what kit world needs beside what plc_pack writes.

    adopt(folder, pack, light)      ground.webp (the strips of the own ground in the size of the kit, and our planks), brush.webp, .import files, world.json: place.json with these words in it, the kit reads it first
The own pictures keep their own light: there is no gray light picture for them, so the hours only tint them.
"""
import copy
import json
import os

import numpy as np
from PIL import Image

import wld_ground as g
import wld_pack
import wld_sky

STRIPS = {"grass": "top", "path": "side", "stone": "steep"}                      # word in level.txt -> strip of the own ground


def _strip(rgba, lip):
    """In the size of our strips, with the line at the same height."""
    out = np.zeros((g.HIGH, g.W, 5), np.float32)
    im = np.asarray(Image.fromarray(rgba).resize((g.W, rgba.shape[0]), Image.LANCZOS)) / 255.0
    y0 = g.LINE - lip
    rows = min(len(im), g.HIGH - y0)
    out[y0:y0 + rows, :, :3] = im[:rows, :, :3]
    out[y0:y0 + rows, :, 4] = im[:rows, :, 3]
    out[..., 3] = 0.62
    return out


def adopt(folder, pack, light="left"):
    js = copy.deepcopy(pack.json)
    js["light"]["from"] = [0.62 if light == "right" else -0.62, -0.66]
    three = wld_sky.sky(np.random.default_rng(3), ["veil"], 0.3)
    small = Image.fromarray((three * 255 + 0.5).astype(np.uint8)).resize((1024, 960), Image.LANCZOS)
    wld_pack._save(folder, "brush.webp", small, 90)
    for layer in js["layers"]:
        layer["wind"] = {"near": 0.6, "trees": 0.10}.get(layer["id"], 0.0)
        layer["y"] = layer.get("y", 0) - (3 if layer["id"] == "sky" else 0)
    if js["ground"].get("fill"):
        strips = [_strip(pack.pictures[js["ground"][own]], js["ground"]["lip_px"]) for own in STRIPS.values()]
        strips.append(g.edge("wood", np.random.default_rng(3)))
        wld_pack._write(folder, "ground_strips", np.concatenate(strips, 0))
        js["ground"].update({"file": "ground_strips.webp", "strips": list(STRIPS) + ["wood"], "wide": g.W, "high": g.HIGH, "line": g.LINE})
    for f in os.listdir(folder):
        if f.endswith(".png") and not os.path.exists(os.path.join(folder, f + ".import")):
            with open(os.path.join(folder, f + ".import"), "w", encoding="utf-8") as h:
                h.write('[remap]\n\nimporter="image"\ntype="Image"\n')
    level = os.path.join(folder, "level.txt")
    if not os.path.exists(level):
        with open(level, "w", encoding="utf-8") as h:
            h.write("# What each word means: kit/world/wld_level.gd. x to the right, heights up from the base line, in px; the hero is 240.\nwide: 5760\nstart: 400\n\nground: 0 0 grass, 1500 0, 1900 110, 2600 110 path, 3100 0 grass, 5760 0\nledge: 2100 420 2500 wood\n\n")
            for i, p in enumerate(js["props"]):
                h.write("thing: %s %d back\n" % (p["id"], 500 + i * (4900 // max(1, len(js["props"])))))
    with open(os.path.join(folder, "world.json"), "w", encoding="utf-8") as h:
        json.dump(js, h, ensure_ascii=False, indent=1)

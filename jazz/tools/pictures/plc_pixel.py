"""The same place small, in few colours: for a game of 480 x 270 px whose places are lit by kit/stage.

    small = shrunk(pack, high, colours)     the pack again, every layer in its own ramp from dark to light, hard edges, whole px
    script(small)                           place.gd for kit/stage: each layer is one picture whose colours say which step of the ramp they are

Colours are shared out by how much there is to see in a layer: a sky gets few, the trees many.
"""
import copy
from types import SimpleNamespace

import numpy as np
from PIL import Image

import plc_look
import plc_order
import plc_seam

SHARES = {"sky": 1.25, "far": 0.75, "middle": 1.15, "trees": 1.35, "ground": 1.2, "props": 1.1, "near": 0.4}
WEIGHT = np.array([1.0, 2.6, 2.6], np.float32)      # a hue that is off is seen sooner than a light that is off
ORDERED = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16 - 0.5


def ramp_of(px, n):
    """n colours from dark to light that say most about these (OKLab, k x 3)."""
    px = px[np.argsort(px[:, 0])]
    low, top = np.percentile(px[:, 0], (1, 99))
    mids = np.interp((np.arange(n) + 0.5) / n, np.linspace(0, 1, len(px)), px[:, 0]) * 0.45 + np.linspace(low, top, n) * 0.55       # neither only the many nor only the wide
    out = px[np.clip(np.searchsorted(px[:, 0], mids), 0, len(px) - 1)].copy()
    for _ in range(12):
        which = _nearest(px, out, (6, 1, 1))                                    # by light alone: one step brighter must stay the same thing
        for i in range(n):
            if (which == i).any():
                out[i] = out[i] * 0.3 + px[which == i].mean(0) * 0.7
        out = out[np.argsort(out[:, 0])]
    for i in range(1, n):                                                       # two steps that look the same are one step wasted
        out[i, 0] = max(out[i, 0], out[i - 1, 0] + 0.012)
    return out


def _nearest(px, table, weight=WEIGHT):
    return np.concatenate([((px[i:i + 60000, None] - table[None]) ** 2 * np.asarray(weight, np.float32)).sum(2).argmin(1) for i in range(0, len(px), 60000)])


def ramps_of(px, n):
    """One ramp, or two when things of the same light have another hue: leaves and bark, turf and earth."""
    def wrong(table):
        """The usual error, and that of the worst part: a trunk is a small part of a wood, but a green one is seen at once."""
        e = np.sort(np.sqrt(((px - table[_nearest(px, table)]) ** 2 * WEIGHT).sum(1)))
        return e.mean() + 0.7 * e[-len(e) // 12:].mean()

    one = ramp_of(px, n)
    off = (px - one[_nearest(px, one)])[:, 1:]
    if n < 6 or np.linalg.norm(off, axis=1).mean() < 0.007:
        return [one]
    along = off @ np.linalg.svd(np.cov(off.T))[0][:, 0]                         # the way in which the hues differ most
    best, least = [one], wrong(one) * 0.97
    for share in (15, 50, 85):
        second = along > np.percentile(along, share)
        for _ in range(8):
            if not 20 < second.sum() < len(px) - 20:
                break
            m = int(np.clip(round(n * second.mean()), 2, n - 2))
            two = [ramp_of(px[~second], n - m), ramp_of(px[second], m)]
            second = _nearest(px, np.concatenate(two)) >= n - m
            if wrong(np.concatenate(two)) < least:
                best, least = sorted(two, key=len, reverse=True), wrong(np.concatenate(two))
    return best


def _down(rgba, k, wide=None):
    w, h = wide or max(1, round(rgba.shape[1] * k)), max(1, round(rgba.shape[0] * k))
    pre = rgba.astype(np.float32)
    pre[..., :3] *= pre[..., 3:] / 255
    pre = np.dstack([np.asarray(Image.fromarray(pre[..., i]).resize((w, h), Image.BOX)) for i in range(4)])
    pre[..., :3] /= np.maximum(pre[..., 3:], 1e-3) / 255
    return pre


def _stepped(small, ramp, dither):
    """Every px the nearest step; between two steps an even pattern, only where the picture is flat."""
    h, w = small.shape[:2]
    px = plc_seam.lab(np.clip(small[..., :3], 0, 255).reshape(-1, 3).astype(np.float32))
    if dither:
        gap = np.median(np.diff(ramp[:, 0]))
        px[:, 0] += (np.tile(ORDERED, (h // 4 + 1, w // 4 + 1))[:h, :w].reshape(-1) * gap * dither)
    return _nearest(px, ramp).reshape(h, w)


def _calm(which, there):
    """A single px of another step than all its four neighbours is dirt, not drawing."""
    n = np.stack([np.roll(which, s, a) for s, a in ((1, 0), (-1, 0), (1, 1), (-1, 1))])
    alone = (n != which).all(0) & (n[0] == n[1]) & (n[2] == n[3]) & there
    return np.where(alone, n[2], which)


def shrunk(pack, high=270, colours=48):
    k = high / plc_order.VIEW[1]
    js = copy.deepcopy(pack.json)
    names = [l["id"] for l in js["layers"]] + (["ground"] if js["ground"] else []) + (["props"] if js["props"] else [])
    total = sum(SHARES.get(n, 1) for n in names)
    count = {n: max(3, int(round(colours * SHARES.get(n, 1) / total))) for n in names}
    while sum(count.values()) > colours:
        count[max(count, key=count.get)] -= 1
    pictures, steps, of, used = {}, {}, {}, set()
    haze = np.array([int(js["haze"][i:i + 2], 16) for i in (0, 2, 4)], np.float32)

    def work(files, name, some, crisp=True):
        """All pictures of one layer in the same one or two ramps."""
        px = np.concatenate([plc_seam.lab(np.clip(p[p[..., 3] > 128][:, :3], 0, 255).astype(np.float32)[::3]) for p in some])
        parts = ramps_of(px[:: max(1, len(px) // 12000)], count[name])
        whole = np.concatenate(parts).astype(np.float32)
        table = np.uint8(np.clip(np.rint(plc_seam.unlab(whole)), 0, 255))
        for c in table:                                                         # each step its own colour, or the kit can't tell them apart
            while tuple(c) in used:
                c[2] = (int(c[2]) + 1) % 256
            used.add(tuple(c))
        of[name], at = [name + (str(i + 1) if i else "") for i in range(len(parts))], 0
        for n, r in zip(of[name], parts):
            steps[n] = ["%02x%02x%02x" % tuple(int(v) for v in c) for c in table[at:at + len(r)]]
            at += len(r)
        for f, p in zip(files, some):
            there = p[..., 3] > (116 if crisp else 128)
            which = _calm(_stepped(p, whole, 0.55 if name == "sky" else 0.0), there)
            pictures[f] = np.dstack([table[which], np.uint8(there * 255)])

    for l in js["layers"]:
        some = []
        for f in l["files"]:
            p = pack.pictures[f]
            p = np.concatenate([np.zeros((l["y"],) + p.shape[1:], np.uint8), p])
            p = _down(p, k, int(round(p.shape[1] * k)))
            p[..., :3] += (haze - p[..., :3]) * l.get("haze", 0.0)               # few colours: the haze goes into the ramp
            some.append(p)
        work(l["files"], l["id"], some)
        first = min(int(np.argmax((pictures[f][..., 3] > 0).any(1))) for f in l["files"])
        for f in l["files"]:
            pictures[f] = pictures[f][first:]
        l["y"] = first
        l.pop("haze", None)
        l.pop("blur", None)
    if js["ground"]:
        bands = [n for n in plc_order.BANDS if n in js["ground"]]
        files = [js["ground"][n] for n in bands]
        work(files, "ground", [_down(pack.pictures[f], k) for f in files])
        fill = pictures[js["ground"]["fill"]]
        for n in bands:                                                         # a hard edge can't melt: the low end of a strip goes in a pattern
            if n != "fill":
                a = _down(pack.pictures[js["ground"][n]], k)[..., 3] / 255
                h, w = a.shape
                pictures[js["ground"][n]][..., 3] = np.uint8((a > np.tile(ORDERED + 0.5, (h // 4 + 1, w // 4 + 1))[:h, :w] * 0.9 + 0.05) * 255)
        fill[..., 3] = 255
        js["ground"]["lip_px"] = int(round(js["ground"]["lip_px"] * k))
    sheets = sorted({p["file"] for p in js["props"]})
    if sheets:
        work(sheets, "props", [_down(pack.pictures[f], k) for f in sheets])
        for p in js["props"]:
            x, y, w, h = p["box"]
            x0, y0, x1, y1 = int(x * k), int(y * k), int(np.ceil((x + w) * k)), int(np.ceil((y + h) * k))
            p["box"], p["foot"] = [x0, y0, x1 - x0, y1 - y0], [int(round((x + p["foot"][0]) * k)) - x0, int(round((y + p["foot"][1]) * k)) - y0]
    js.update(view=[int(round(plc_order.VIEW[0] * k)), high], size=[int(round(js["size"][0] * k)), high], horizon=int(round(js["horizon"] * k)))
    return SimpleNamespace(json=js, pictures=pictures, ramps=steps, of=of, told=pack.told)


HEAD = '''extends RefCounted
## A place from pictures, made by tools/pictures/place.py. The kit paints nothing here, it takes the pictures: each colour is a step of its layer's ramp, so the light of the place works on them.
##   see it:   godot --headless -s kit/stage/tools/stage.gd -- place=%(res)s/place.gd look=place.png x=0 big=3
##   bake it:  godot --headless -s kit/stage/tools/stage.gd -- place=%(res)s/place.gd out=%(res)s/room
## "takes": ["glow"] lets the light work on a layer. The ground here is flat, only to see the place; feet stand at GROUND.

const HERE: String = "%(res)s/"
const GROUND: int = %(ground)d
const RAMPS: Dictionary = {%(ramps)s}
# What stands on the ground: where, its box on props_0.png and so on, where its foot is in the box. Move them, take some away.
const THINGS: Array = [%(things)s]


static func place() -> Dictionary:
	return {
		"size": %(size)s, "picture": %(view)s, "ramps": RAMPS,
		"light": %(light)s,
		"layers": [
%(layers)s]}


## Pictures side by side until the layer is full: a strip that goes round comes again. `times`: so many rows below each other.
static func _row(files: Array, y: int, wide: int, ramps: Array, times: int = 1) -> Array:
	var out: Array = []
	var pictures: Array = files.map(_load)
	for row in times:
		var x := 0
		while x < wide:
			for im: Image in pictures:
				out.append({"picture": im, "at": [x, y + row * im.get_height()], "tones": _tones(ramps)})
				x += maxi(im.get_width(), 1)
	return out


static func _things() -> Array:
	var out: Array = []
	for t: Array in THINGS:
		var im := _load(t[1] as String).get_region(Rect2i(t[2][0], t[2][1], t[2][2], t[2][3]))
		out.append({"picture": im, "at": [t[0] - t[3][0], GROUND + 1 - t[3][1]], "tones": _tones(%(things_in)s)})
	return out


static func _tones(ramps: Array) -> Dictionary:
	var tones := {}
	for ramp: String in ramps:
		for i: int in RAMPS[ramp].size():
			tones[(RAMPS[ramp][i] as String).trim_prefix("#")] = "%%s %%d" %% [ramp, i]
	return tones


static func _load(file: String) -> Image:
	var im := Image.new()
	im.load_png_from_buffer(FileAccess.get_file_as_bytes(HERE + file))
	im.convert(Image.FORMAT_RGBA8)
	return im
'''


def script(small, res="res://art/place"):
    js = small.json
    high, wide = js["view"][1], js["size"][0]
    text = lambda some: "[" + ", ".join('"%s"' % s for s in some) + "]"
    ramps = ",".join('\n\t"%s": %s' % (n, text("#" + c for c in r)) for n, r in small.ramps.items())
    x = js["view"][0] // 3 if js["light"]["from"][0] < 0 else wide - js["view"][0] // 3
    light = '{"pivot": [%d, -1530], "long": 1590.0, "turn": 5.0, "depth": 0.0, "home": %d, "rings": [80, 140, 260, 420], "cell": [8, 8], "rays": [], "ray": [40, 300]}' % (x, x)
    line, rows = int(round(high * plc_order.GROUND)), []
    row = lambda name, depth, strokes: rows.append('\t\t\t{"name": "%s", "depth": %g, "takes": [], "low": 0, "strokes": %s},' % (name, depth, strokes))

    def stage():
        if js["props"]:
            row("things", 1, "_things()")
        if js["ground"]:
            g = js["ground"]
            deep = high - line
            row("ground", 1, '_row(["%s"], GROUND, %d, %s, %d) + _row(["%s"], GROUND - %d, %d, %s)' % (g["fill"], wide, text(small.of["ground"]), deep // small.pictures[g["fill"]].shape[0] + 1, g["top"], g["lip_px"], wide, text(small.of["ground"])))
        rows.append('\t\t\t{"name": "heroes", "actors": true},')

    for l in js["layers"]:
        if l["depth"] > 1 and not any('"actors"' in r for r in rows):
            stage()
        row(l["id"], l["depth"], '_row(%s, %d, %d, %s)' % (text(l["files"]), l["y"], js["view"][0] + (wide - js["view"][0]) * l["depth"], text(small.of[l["id"]])))
    if not any('"actors"' in r for r in rows):
        stage()
    things = ",".join('\n\t[%d, "%s", %s, %s]' % (int(x), p["file"], p["box"], p["foot"]) for x, p, _ in plc_look.seats(js["props"], wide, high / 1080))
    return HEAD % {"res": res, "size": "[%d, %d]" % (wide, high), "view": "[%d, %d]" % (js["view"][0], high), "ramps": ramps, "light": light, "ground": line, "things": things,
                   "things_in": text(small.of.get("props", [])), "layers": "\n".join(rows).rstrip(",")}

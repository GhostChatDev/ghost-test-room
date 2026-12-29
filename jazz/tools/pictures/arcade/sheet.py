"""Packs what bake.py painted into a sheet for SprSheet:  python3 sheet.py <folder of .pkl> <bones.json> <art/hero>
All numbers stay in px of the game, as the drawn sheet had them; the picture has GRAIN dots for each ("grain" in the JSON)."""
import glob, json, os, pathlib, pickle, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from move import thinned

GRAIN = 2
WIDE = 4096


def main(folder, book, to, *more):
    done = {}
    for f in sorted(glob.glob(os.path.join(folder, '*.pkl')), key=os.path.getmtime): done.update(pickle.loads(pathlib.Path(f).read_bytes()))
    said = json.loads(pathlib.Path(book).read_text()); have = {k[0] for k in done}; said['clips'] = {c: v for c, v in said['clips'].items() if c in have}; sheet = {k: {c: x for c, x in v.items() if c in have} if k in ('times', 'points', 'steps', 'strides', 'ways') else v for k, v in said['sheet'].items()}; cells = {}; keep = thinned(said)
    for (c, p), which in keep.items(): sheet['times'][c][p] = [sheet['times'][c][p][i] for i in which]; sheet['points'][c][p] = [sheet['points'][c][p][i] for i in which]
    for clip, phases in said['clips'].items():
        for phase, steps in phases.items():
            for n, i in enumerate(keep[clip, phase]):
                if (clip, phase, i) not in done: print('SHEET: no picture for', clip, phase, i); return 1
                im = Image.fromarray(done[clip, phase, i]['im']); FEET = done[clip, phase, i]['feet']; box = im.getbbox()
                if box[0] == 0 or box[1] == 0 or box[2] == im.width or box[3] == im.height: print('SHEET: cut off:', clip, phase, i)
                cut = im.crop(box); key = (cut.size, cut.tobytes()); cells.setdefault(key, [cut, []])[1].append((clip, phase, n, FEET[0] - box[0], FEET[1] - box[1]))
    clips = {c: {p: [None] * len(keep[c, p]) for p in ph} for c, ph in said['clips'].items()}; x = y = high = 0; laid = []
    for cut, where in sorted(cells.values(), key=lambda c: (-c[0].height, -c[0].width)):
        if x + cut.width + 1 > WIDE: x, y, high = 0, y + high + 1, 0
        laid.append((cut, x, y)); high = max(high, cut.height)
        for c, p, i, fx, fy in where: clips[c][p][i] = [x, y, cut.width, cut.height, fx, fy]
        x += cut.width + 1
    out = Image.new('RGBA', (WIDE, y + high))
    for cut, x, y in laid: out.paste(cut, (x, y))
    points = {}; px = lambda q, FEET: [round((q[0] - FEET[0]) / GRAIN, 1), round((q[1] - FEET[1]) / GRAIN, 1)]
    moved = {}                                               # how far the fist is from where the drawn one was
    for clip, phases in sheet['points'].items():
        for phase, all_ in phases.items():
            row = []
            for i, old in enumerate(all_):
                now = done[clip, phase, keep[clip, phase][i]]; new = dict(old); feet = now['feet']; hand = px(now['hand'], feet); d = [hand[0] - old['hand'][0], hand[1] - old['hand'][1]]; moved.setdefault(clip, []).append((sheet['times'][clip][phase][i], phase, d))
                for k in ('hand_l', 'head', 'neck', 'hip', 'foot_r', 'foot_l', 'sash', 'sash_end'):
                    if k in old: new[k] = px(now[k], feet)
                new['hand'] = hand
                for k in ('base', 'tip'): new[k] = [round(old[k][0] + d[0], 1), round(old[k][1] + d[1], 1)]      # the weapon keeps its length and its way, so the rules of the blow stay
                row.append(new)
            points.setdefault(clip, {})[phase] = row
    ways = {}
    for clip, way in sheet['ways'].items():
        start = [m for m in moved[clip] if m[1] == 'startup'] or moved[clip]; act = [m for m in moved[clip] if m[1] == 'active'] or moved[clip]; ways[clip] = []
        for u, tx, ty, hx, hy in way:
            part, t = (start, 1 + u) if u < 0 else (act, u); d = min(part, key=lambda m: abs(m[0] - t))[2]; ways[clip].append([u, round(tx + d[0], 1), round(ty + d[1], 1), round(hx + d[0], 1), round(hy + d[1], 1)])
    first = points.get('idle') or points[next(iter(points))]; tall = max(8 - q['head'][1] for p in first.values() for q in p)      # from the feet to the top of his head as he stands, without a blade that he holds up
    pathlib.Path(to + '.json').write_text(json.dumps({**{k: v for k, v in sheet.items() if k not in ('image', 'palette', 'clips', 'points', 'ways', 'over')}, 'height_px': round(tall), 'grain': GRAIN, 'clips': clips, 'points': points, 'ways': ways}, separators=(',', ':')) + '\n')
    out.quantize(255, Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(to + '.png', optimize=True)
    print(f'SHEET: {to}.png {out.width} x {out.height}, {len(cells)} pictures, {os.path.getsize(to + ".png") // 1024} KB; colours', len(set(map(tuple, np.array(out).reshape(-1, 4)[::3].tolist()))))
    if out.height > 4096: print('SHEET: higher than 4096, some phones cannot show it')
    return 0


if __name__ == '__main__': sys.exit(main(*sys.argv[1:]))

"""Moves that one sheet has and another lacks:  python3 join.py <sheet that gets them> <sheet that has them> clip,clip [mark of the body]
Both of the same person, packed by sheet.py (or made for the page by web/remi/tools/heroes.py), and both games with the same bones: so nobody is painted twice.
The names go without an ending. The new pictures lie below the old ones, which stay where they are. mark: what DrwBody.mark() says of the body that has the moves now."""
import json, pathlib, sys
import numpy as np
from PIL import Image

WIDE, HIGH = 4096, 4096


def join(to, of, clips, mark=''):
    a, b = (json.loads(pathlib.Path(p + '.json').read_text()) for p in (to, of)); one, two = (Image.open(p + '.png').convert('RGBA') for p in (to, of))
    if a['grain'] != b['grain'] or a['height_px'] != b['height_px']: return f"JOIN: not the same size: {a['height_px']} and {b['height_px']} px"
    lacks = [c for c in clips if c not in b['clips']]
    if lacks: return f'JOIN: {of} has no {", ".join(lacks)}'
    clips = [c for c in clips if c not in a['clips']]; place, cells = {}, []
    for c in clips:
        for frames in b['clips'][c].values():
            for f in frames:
                if tuple(f[:4]) not in place: place[tuple(f[:4])] = None; cells.append(tuple(f[:4]))
    x, y, high = 0, one.height + 1, 0
    for f in sorted(cells, key=lambda f: (-f[3], -f[2])):
        if x + f[2] + 1 > WIDE: x, y, high = 0, y + high + 1, 0
        place[f] = (x, y); x += f[2] + 1; high = max(high, f[3])
    if y + high > HIGH: return f'JOIN: {y + high} px high, some phones show no more than {HIGH}'
    out = Image.new('RGBA', (max(one.width, WIDE if cells else 0), max(y + high, one.height))); out.paste(one, (0, 0))
    for f, at in place.items(): out.paste(two.crop((f[0], f[1], f[0] + f[2], f[1] + f[3])), at)
    for c in clips:
        a['clips'][c] = {p: [[*place[tuple(f[:4])], *f[2:]] for f in frames] for p, frames in b['clips'][c].items()}
        for part, all_ in b.items():
            if part != 'clips' and isinstance(all_, dict) and c in all_ and isinstance(a.get(part), dict): a[part][c] = all_[c]
    if mark: a['body'] = mark
    pathlib.Path(to + '.json').write_text(json.dumps(a) + '\n')
    px = np.ascontiguousarray(np.array(out)).view(np.uint32)[..., 0]; pal, index = np.unique(px, return_inverse=True)
    if len(pal) > 256: out.save(to + '.png', optimize=True)          # never fewer colours than there were
    else:
        four = pal.view(np.uint8).reshape(-1, 4); p = Image.fromarray(index.reshape(px.shape).astype(np.uint8), 'P'); p.putpalette(four[:, :3].tobytes()); p.save(to + '.png', transparency=four[:, 3].tobytes(), optimize=True)
    print(f'JOIN: {to}: {len(clips)} moves, {len(cells)} pictures more, {out.width} x {out.height}'); return ''


if __name__ == '__main__':
    said = join(sys.argv[1], sys.argv[2], sys.argv[3].split(','), *sys.argv[4:5]); print(said, end='\n' if said else ''); sys.exit(1 if said else 0)

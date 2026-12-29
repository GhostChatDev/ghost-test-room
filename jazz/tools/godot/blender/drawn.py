# The job sheet: a model, or some of its moves, drawn as a sheet for a 2D game. A row for each move and direction, a cell for each moment.
# One camera for all of it: the feet stay on one line, and nothing grows or shrinks between two cells or two moves.
import bpy
import numpy as np

import desk as d

VIEWS = {"side": (-90, 0), "front": (0, 0), "quarter": (0, 35), "top": (0, 89.9)}          # side: it looks to the right, as heroes of 2D games do


def smaller(picture, by):
    """Every cell pixel is the middle of by x by points, weighed by how much is there."""
    high, wide = picture.shape[0] // by, picture.shape[1] // by
    blocks = picture.reshape(high, by, wide, by, 4)
    a = blocks[..., 3:]
    alpha = a.mean((1, 3))
    return np.concatenate([(blocks[..., :3] * a).sum((1, 3)) / np.maximum(a.sum((1, 3)), 1e-6), alpha], -1)


def few(cells, many, rounds=12):
    """The same few colours for all cells, found from what is drawn."""
    seen = cells[cells[..., 3] > 0][:, :3]
    if not len(seen):
        return cells
    some = seen[:: max(1, len(seen) // 20000)]
    order = np.argsort(some.sum(1))
    own = some[order[np.linspace(0, len(some) - 1, many).astype(int)]].copy()
    near = lambda p: np.concatenate([((part[:, None] - own[None]) ** 2).sum(2).argmin(1) for part in np.array_split(p, max(1, len(p) // 20000))])
    for _ in range(rounds):
        which = near(some)
        for i in range(many):
            if (which == i).any():
                own[i] = some[which == i].mean(0)
    cells[cells[..., 3] > 0, :3] = own[near(seen)]
    return cells


def run(job):
    notes = []
    d.open_model(job["path"], job["roots"], notes)
    objs, scene = d.solids(), bpy.context.scene
    wide, high = job["size"]
    rate, n, clips = scene.render.fps / scene.render.fps_base, job["frames"], []

    def go(clip, t):
        if clip:
            d.play(clip)
        scene.frame_set(int(t), subframe=t - int(t))

    def seen():
        return d.points(objs)
    for wanted in job["moves"]:
        name, first, last = d.play(wanted)
        go("", first)
        begin = seen()
        go("", last)
        size = max(np.ptp(begin, 0).max(), 1e-6)
        loop = bool(np.abs(begin - seen()).max() < size * 0.02)             # it ends as it began, so it goes round, and the last moment is the first one again
        step = (last - first) / (n if loop else max(1, n - 1))
        clips.append({"name": name, "seconds": round(float((last - first) / rate), 3), "loop": loop, "times": [first + i * step for i in range(n)]})
    if not clips:
        clips.append({"name": "", "seconds": 0, "loop": False, "times": [scene.frame_current]})
    turns = [i * 360 / job["sides"] for i in range(job["sides"])]
    by = 4 if job["pixels"] else 1

    spots = []
    for clip in clips:
        for t in clip["times"]:
            go(clip["name"], t)
            p = seen()
            spots.append(p[:: max(1, len(p) // 4000)])
            spots.append(p[np.concatenate([p.argmin(0), p.argmax(0)])])
    spots = np.concatenate(spots)
    eye = d.camera(wide * by, high * by, 8 if job["pixels"] else 64)
    d.shine()
    turn, tilt = VIEWS[job["view"]]
    around = len(turns) > 1                                           # turned round, it turns on its own foot
    middle = np.zeros(3) if around else np.append((spots[:, :2].min(0) + spots[:, :2].max(0)) / 2, 0)
    ways = [d.aim(eye, turn - a, tilt) for a in turns]
    half = max(float(np.abs(spots @ right - middle @ right).max()) for right, _, _ in ways)
    low, tall = min(float((spots @ up).min()) for _, up, _ in ways), max(float((spots @ up).max()) for _, up, _ in ways)
    air = 1 if job["pixels"] else 2                                   # px at every side; a soft edge needs one more
    per = min((wide - 2 * air) / 2 / half, (high - 2 * air) / (tall - low))        # px for one metre
    feet, cells = [], []
    reach = float(np.abs(spots).max()) * 4 + 1
    eye.data.ortho_scale, eye.data.clip_start, eye.data.clip_end = max(wide, high) / per, 0.01, reach * 2
    for clip, a in [(c, a) for c in clips for a in turns]:
        right, up, back = d.aim(eye, turn - a, tilt)
        across, bottom = float(middle @ right), low - air / per        # the lowest point stands just above the lower side
        eye.location = right * across + up * (bottom + high / 2 / per) + back * reach
        ground = np.array((middle[0], middle[1], spots[:, 2].min()))
        feet.append([round(wide / 2 + float(ground @ right - across) * per, 1), round(high - float(ground @ up - bottom) * per, 1)])
        for t in clip["times"]:
            go(clip["name"], t)
            cells.append(d.shot(job["desk"]))
    cells = np.stack(cells)
    if job["pixels"]:
        cells = np.stack([smaller(c, by) for c in cells])
        cells[..., 3] = cells[..., 3] >= 0.5
        cells[cells[..., 3] == 0] = 0
        cells = few(cells, job["colors"])
    n, rows = len(clips[0]["times"]), len(clips) * len(turns)
    sheet = np.concatenate([np.concatenate(list(cells[r * n:(r + 1) * n]), 1) for r in range(rows)], 0)
    d.write_png(job["to"], sheet)
    edge = np.concatenate([cells[:, 0, :, 3], cells[:, -1, :, 3], cells[:, :, 0, 3], cells[:, :, -1, 3]], 1).max(1) > 0.1
    look = d.on(sheet, (0.55, 0.57, 0.6))
    grow = max(1, min(6, 1000 // max(sheet.shape[:2])))
    d.write_png(job["picture"], look.repeat(grow, 0).repeat(grow, 1))
    for clip in clips:
        del clip["times"]
    return {"notes": notes, "grid": [n, rows], "clips": clips, "feet": feet, "per": round(float(per), 2), "touch": [int(i) for i in np.nonzero(edge)[0]], "moves": list(d.moves())}

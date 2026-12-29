"""A figure of cast.py in every move of a drawn body: python3.13 bake.py <who> <bones.json> <out folder> part=0/4 [clips=idle,run] [at=run:loop:3,idle:loop:0: only these] [armed=1: the weapon is in the picture, not laid in by the game]
bones.json: godot --headless -s kit/draw/tools/bones.gd -- body=res://game/hero_body.gd shown=1 out=bones.json"""
from cast import *
from move import HELD, HERE, Moved, thinned
import motion, pickle

LIFT = 0.11                                                  # brighter than on the sheet of the design: the halls of the games are dark
LOOK, GRAIN = (0.42, -0.90, 0.05), 2                         # seen from the side, a little from the front; two dots of ours in one px of the game
K = GRAIN / motion.M                                          # dots in a metre


def opened(who, coarse=1.5, bare=True):
    Figure.moving, Figure.coarse = True, coarse; f, colours, face, inks = CAST[who]()
    if bare: f.parts = [p for p in f.parts if not p[0].startswith(HELD)]
    return Moved(f), colours, face, inks


# set by hand, dot by dot: the near eye, the far eye, the mouth. * marks the dot that lies on its place on the head
EYES = {
    'stern': (['ll....', '.llll.', '.w*pl.', '..ss..'], ['..l', 'll.', '*..'], ['ddd*']),
    'bearded': (['ll....', '.llll.', '.w*pl.', '..ss..'], ['..l', 'll.', '*..'], None),
    'masked': (['ll....', '.llll.', '.w*pl.'], ['..l', 'll.', '*..'], None),
    'her': (['.ddd..', 'l.....', '.llll.', '.w*ip.', '..wi..'], ['dd.', 'll.', '*p.', 'i..'], ['rR*', '.r.']),
    'glow': (['gG*Gg', '..g..'], ['*G', 'g.'], None)}
PUT = {'eye': (0.031, 0.083, 0.000), 'mouth': (0.004, 0.090, -0.070)}


def marks(im, g, m, kind, inks):
    """Eyes, brows and mouth lie on the head and turn with it; drawn only where the face is really seen."""
    k = {**INKS, **inks}; out = lambda p: m.spot('head', (HERE(m.f.glob(p)) - m.j['head']) * m.big + m.j['head']); a, b = (V(project(g, out((0, 0, z)))) for z in (0.0, 0.1)); tilt = math.atan2(b[0] - a[0], a[1] - b[1]); tilt = 0.0 if abs(tilt) < 0.17 else tilt; c, s = math.cos(tilt), math.sin(tilt)
    ahead = m.mats['head'][:3, :3] @ [1.0, 0, 0]
    if kind == 'none' or ahead @ g['look'] < 0.10: return                      # he looks away
    near, far, mouth = EYES[kind]; x, y, z = PUT['eye']
    for rows, spot in ((near, (-x, y, z)), (far, (x, y, z)), (mouth, PUT['mouth'])):
        if rows is None: continue
        star = next((q.index('*'), i) for i, q in enumerate(rows) if '*' in q); px, py = project(g, out(spot)); px, py = int(px), int(py)
        for v, row in enumerate(rows):
            for u, ch in enumerate(row):
                if ch == '.': continue
                ch = {'*': 'i' if rows is not mouth else 'd' if kind != 'her' else 'r'}.get(ch, ch) if kind != 'glow' or ch != '*' else 'G'; dx, dy = u - star[0], v - star[1]; X, Y = px + round(dx * c - dy * s), py + round(dx * s + dy * c)
                if 0 <= Y < g['h'] and 0 <= X < g['w'] and (g['who'][Y, X] == m.face or g['who'][Y, X] in m.brow and ch == 'l'): im[Y, X, :3] = hexs(k[ch])


def aimed(step, phase, u):
    """Somebody with a gun, in the move in which he shoots: the arm comes up to his eye, the shot throws it back a little, and it goes down again. u: 0..1 in the phase."""
    up = min(u / 0.45, 1.0) if phase == 'startup' else 1.0 if phase == 'active' else max(1.0 - u * 1.3, 0.0); up = up * up * (3 - 2 * up); kick = max(1.0 - u * 5.0, 0.0) * 14 if phase == 'active' else 0.0; s = {k: list(v) for k, v in step.items()}
    for bone, deg in (('upper_n', -118 - kick), ('lower_n', -102 - kick * 1.6), ('weapon', -kick * 1.8), ('upper_f', 12), ('lower_f', -34)): s[bone][2] = s[bone][2] + (((deg - s[bone][2] + 180) % 360) - 180) * up
    return s


if __name__ == '__main__':
    who, book, out = sys.argv[1:4]; o = dict(a.split('=') for a in sys.argv[4:]); i, n = (int(q) for q in o.get('part', '0/1').split('/')); T = time.time()
    said = json.load(open(book)); jobs = [(c, p, k) for c in said['clips'] for p in said['clips'][c] for k in range(len(said['clips'][c][p]))]
    keep = thinned(said); jobs = [j for j in jobs if j[2] in keep[j[0], j[1]]]
    if 'at' in o: jobs = [(c, p, int(k)) for c, p, k in (q.split(':') for q in o['at'].split(','))]
    if 'clips' in o: jobs = [j for j in jobs if j[0] in o['clips'].split(',')]
    m, colours, face, inks = opened(who, bare='armed' not in o); W, H, UP = 440, 450, 305; stage = Stage([p[:4] for p in m.parts], LOOK, (0, 0, (UP - H / 2) / K), H / K, W, H, 3, key=(0.10, 0.80, 0.60), rim=(-0.9, 0.35, -0.55), threads=int(o.get('threads', 1))); done = {}; t = time.time(); names = [p[0] for p in m.parts]; m.face = names.index('mask' if 'mask' in names and False else 'face'); m.brow = {i for i, q in enumerate(names) if q.startswith('hair')}
    if i == 0: print(who, len(jobs), 'pictures', sum(len(p[1]) for p in m.parts), 'spots, clay', round(t - T, 1))
    ramps, gain = {**BASE, **{a: b for a, b in colours.items() if a != 'gain'}}, {**GAIN, **colours.get('gain', {})}; gain = {k: gain.get(k, 0) + (LIFT if k not in ('skin', 'gold', 'steel', 'hat', 'wrap') else 0.03) for k in ramps}
    for c, p, k in jobs[i::n]:
        step = said['clips'][c][p][k]; step = aimed(step, p, said['sheet']['times'][c][p][k]) if AIMS.get(who) == c else step
        stage.stand([q[1] for q in m.at(step)]); g = stage.take(True); g['calm'], g['edge'] = m.face, (0.35, 2); im = pixels(g, ramps, gain=gain); marks(im, g, m, face, inks)
        at = lambda bone, spot: [round(float(q), 1) for q in project(g, m.spot(bone, spot))]
        done[c, p, k] = dict(im=im, feet=(W // 2, UP), hand=at('weapon', m.b['weapon'][0]), hand_l=at('hand_f', m.j['fist_f']), head=at('head', m.j['head'] + [0, 0, 0.05]), neck=at('trunk', m.j['neck']), hip=at('trunk', m.j['pelvis']), foot_r=at('foot_n', m.j['ankle_n']), foot_l=at('foot_f', m.j['ankle_f']), sash=at('sash_0', m.b['sash_0'][0]), sash_end=at('sash_3', m.b['sash_3'][1]))
    pickle.dump(done, open(os.path.join(out, f'{who}_{i}.pkl'), 'wb')); print('part', i, len(done), 'in', round(time.time() - t, 1))

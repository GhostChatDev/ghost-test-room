"""A body that can stand in any pose, and everything it can wear. x: to the side (minus: his right), -y: ahead, z: up, metres.
All pieces are made round the joints J, so the same coat fits a stance of its own as well as the rest pose that moves are made from."""
from draw import *

V = A
STAND = dict(chest=[0.005, -0.005, 1.38], shR=[-0.205, -0.030, 1.488], elR=[-0.335, 0.010, 1.235], wrR=[-0.400, -0.125, 1.020], fiR=[-0.415, -0.170, 0.950],
             shL=[0.205, 0.050, 1.500], elL=[0.395, 0.085, 1.275], wrL=[0.345, -0.150, 1.205], fiL=[0.318, -0.225, 1.225],
             hiR=[-0.092, 0, 0.985], knR=[-0.235, -0.085, 0.530], anR=[-0.300, 0.035, 0.105], toR=[-0.375, -0.135, 0.045],
             hiL=[0.092, 0, 0.985], knL=[0.205, -0.110, 0.535], anL=[0.275, -0.005, 0.105], toL=[0.360, -0.165, 0.045])
TEETH = np.random.default_rng(11)
EDGES = np.cumsum(TEETH.uniform(0.07, 0.17, 60)); EDGES = EDGES / EDGES[-1] * 2 * math.pi - math.pi


def torn(low, high, seed):
    r = np.random.default_rng(seed); d = np.where(np.arange(60) % 2 == 0, r.uniform(*high, 60), r.uniform(*low, 60)); d[-1] = d[0]
    return lambda a: np.interp(a, EDGES, d)


# how he stands for the machine that moves him (move.py): upright, arms a little out, everything loose hangs straight down
REST = dict(chest=[0, 0, 1.38], neck=[0, 0.012, 1.57])
for _k, _x in (('R', -1), ('L', 1)):
    _d = V([_x * 0.42, 0, -0.9075]); _s = V([_x * 0.205, 0.004, 1.490])
    REST |= {'sh' + _k: _s, 'el' + _k: _s + _d * 0.285, 'wr' + _k: _s + _d * 0.535, 'fi' + _k: _s + _d * 0.620, 'hi' + _k: [_x * 0.092, 0, 0.985], 'kn' + _k: [_x * 0.105, -0.010, 0.535], 'an' + _k: [_x * 0.115, 0.012, 0.105], 'to' + _k: [_x * 0.122, -0.140, 0.045]}


class Figure(Model):
    moving, coarse = False, 1.0                              # set by bake.py: rest pose instead of the stance, and how much coarser the clay may be

    def __init__(s, joints=None, broad=1.0, her=False, arm=1.0, yaw=-30, pitch=8, gripR=(-0.50, -0.28, -0.82), gripL=(0.30, 0.15, 0.94)):
        super().__init__(); s.loose = {}
        if s.moving: joints, yaw, pitch, gripR, gripL = REST, 0, 2, (0, -1, 0), (0, -1, 0)
        s.b, s.her, s.thick = broad, her, arm
        s.J = {k: V(v, float) for k, v in {**STAND, **(joints or {})}.items()}
        for q in 'RL':                                       # shoulders as broad as he is, the arm comes along
            move = V([(-1 if q == 'R' else 1) * ((0.170 if her else 0.205) * broad - 0.205), 0, 0])
            for k in ('sh', 'el', 'wr', 'fi'): s.J[k + q] = s.J[k + q] + move
        s.grip = {'R': unit(gripR), 'L': unit(gripL)}
        s.HC = V([-0.004, -0.022, 1.742 + (0.012 if broad > 1.1 else 0)]); y, p = math.radians(yaw), math.radians(pitch)
        s.fw = V([math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), -math.sin(p)]); s.lt = unit(np.cross(s.fw, [0, 0, 1])) * -1; s.tp = np.cross(s.lt, s.fw) * -1
        if s.tp[2] < 0: s.tp = -s.tp
        s.n = 0
    def add(s, name, low, high, f, mat, step=0.0045, times=3): super().add(name, low, high, f, mat, step * s.coarse, max(times - (s.coarse > 1.2), 1))
    def loc(s, q): return np.stack([(q - s.HC) @ s.lt, (q - s.HC) @ s.fw, (q - s.HC) @ s.tp], -1)
    def glob(s, p): return s.HC + p[0] * s.lt + p[1] * s.fw + p[2] * s.tp
    def name(s, w): s.n += 1; return f'{w}{s.n}'
    # --- the body
    def torso(s, q, m=0.0):
        b = s.b
        if s.her:
            d = ball(q, [0, 0, 1.385], [0.138 * b + m, 0.098 + m, 0.148 + m]); d = melt(d, ball(q, [0, -0.004, 1.18], [0.094 * b + m, 0.074 + m, 0.145 + m]), 0.06); d = melt(d, ball(q, [0, 0.006, 0.995], [0.140 * b + m, 0.106 + m, 0.100 + m]), 0.06)
            for x in (-1, 1): d = melt(d, ball(q, [x * 0.056, -0.070, 1.375], [0.062 + m, 0.048 + m, 0.056 + m]), 0.045)
        else:
            d = ball(q, [0, 0, 1.385], [0.170 * b + m, 0.112 * b ** 0.7 + m, 0.150 + m]); d = melt(d, ball(q, [0, -0.005, 1.18], [0.128 * b + m, 0.090 * b + m, 0.150 + m]), 0.06); d = melt(d, ball(q, [0, 0.005, 1.00], [0.142 * b ** 0.6 + m, 0.104 * b ** 0.5 + m, 0.095 + m]), 0.05)
            for x in (-1, 1): d = melt(d, ball(q, [x * 0.072 * b, -0.075 * b ** 0.7, 1.405], [0.078 * b + m, 0.045 + m, 0.058 + m]), 0.03)
        w = 0.155 if s.her else 0.19
        for x in (-1, 1): d = melt(d, bone(q, [x * 0.03, 0.02, 1.550], [x * w * b, 0.012, 1.482], (0.038 if s.her else 0.046 * b) + m, (0.044 if s.her else 0.056 * b) + m), 0.05)
        return d
    def arm(s, q, k, m=0.0):
        t = s.thick * (0.72 if s.her else 1.0); J = s.J; d = way(q, [J['sh' + k], J['el' + k], J['wr' + k]], [0.066 * t + m, 0.050 * t + m, 0.034 * t ** 0.6 + m])
        if t > 1.1:                                          # the muscles of somebody who lifts hammers
            d = melt(d, ball(q, J['sh' + k] * 0.45 + J['el' + k] * 0.55, V([0.062, 0.062, 0.072]) * t ** 0.5 + m), 0.03); d = melt(d, ball(q, J['el' + k] * 0.68 + J['wr' + k] * 0.32, V([0.055, 0.055, 0.062]) * t ** 0.5 + m), 0.03)
        return d
    def leg(s, q, k, m=0.0):
        J = s.J; t = 0.88 if s.her else s.b ** 0.5; kn, an = J['kn' + k], J['an' + k]; d = way(q, [J['hi' + k], kn, an], [0.093 * t + m, 0.060 * t + m, 0.041 * t + m]); return melt(d, ball(q, kn * 0.62 + an * 0.38 + V([0, 0.030, 0]), V([0.056, 0.060, 0.105]) * t + m), 0.04)
    def lohi(s, *names, more=0.13): p = V([s.J[n] for n in names]); return p.min(0) - more, p.max(0) + more
    def fist(s, q, k, big=1.0):
        c = s.J['fi' + k]; g = s.grip[k]; d = unit(c - s.J['wr' + k]); d = unit(d - (d @ g) * g); x = np.cross(g, d); p = (q - c) / big
        e = box(np.stack([p @ g, p @ d, p @ x], -1) + [0, 0.012, 0], [0, 0, 0], [0.040, 0.036, 0.024], 0.016)
        for i in range(4):
            o = g * (0.031 - 0.0207 * i); r = 0.0128 - 0.0008 * abs(i - 1.2); e = melt(e, way(p, [o + d * 0.018 + x * 0.018, o + d * 0.040 + x * 0.006, o + d * 0.036 - x * 0.020, o + d * 0.012 - x * 0.030], [r, r * 1.05, r, r * 0.9]), 0.0035)
        return melt(e, way(p, [g * 0.040 - d * 0.030 - x * 0.010, g * 0.044 + d * 0.002 - x * 0.028, g * 0.016 + d * 0.018 - x * 0.040], [0.0150, 0.0135, 0.0115]), 0.004) * big
    def bare_arms(s, mat='skin', to=None):
        for k in 'RL':
            lo, hi = s.lohi('sh' + k, 'el' + k, 'wr' + k); s.add('arm' + k, lo, hi, lambda q: s.arm(q, k) - 0.002 * noise(q, 30, 4), mat, 0.005)
    def hand(s, k, mat, big):
        """A hand round a grip, each finger a piece of its own: the painter draws a fine shade between two of them, and none where hand and arm are one."""
        c = s.J['fi' + k]; g = s.grip[k]; a = unit(c - s.J['wr' + k]); d = unit(a - (a @ g) * g); x = np.cross(g, d); lo, hi = np.minimum(c, s.J['wr' + k]) - 0.09, np.maximum(c, s.J['wr' + k]) + 0.09; at = lambda q: (q - c) / big
        wrist = (s.J['wr' + k] - c) / big + a * 0.004
        def palm(q):
            p = at(q); e = box(np.stack([p @ g, p @ d, p @ x], -1) + [0, 0.014, 0], [0, 0, 0], [0.037, 0.027, 0.019], 0.017); return melt(e, bone(p, wrist, -d * 0.016, 0.0300 / big ** 0.5, 0.0290), 0.022) * big
        s.add('hand' + k, lo, hi, palm, mat, 0.0036, 2)
        for i in range(4):                                   # from the back of the hand over the knuckle round the grip
            o = g * (0.0325 - 0.0218 * i); long = (0.94, 1.03, 1.0, 0.88)[i]; r = (0.0122, 0.0126, 0.0122, 0.0112)[i]
            s.add(f'finger{k}{i}', c - 0.09, c + 0.09, lambda q: way(at(q), [o - d * 0.004 + x * 0.019, o + d * 0.029 * long + x * 0.0215, o + d * 0.045 * long + x * 0.004, o + d * 0.038 * long - x * 0.0200, o + d * 0.012 - x * 0.0290], [r * 0.92, r * 1.10, r * 1.04, r, r * 0.86]) * big, mat, 0.0030, 2)
        s.add(f'finger{k}t', c - 0.09, c + 0.09, lambda q: way(at(q), [g * 0.030 - d * 0.030 + x * 0.006, g * 0.047 - d * 0.008 - x * 0.016, g * 0.040 + d * 0.014 - x * 0.036, g * 0.014 + d * 0.024 - x * 0.042], [0.0150, 0.0145, 0.0125, 0.0100]) * big, mat, 0.0030, 2)
    def hands(s, mat='skin', big=1.08):
        for k in 'RL': s.hand(k, mat, big * (0.88 if s.her else 1.0))
    # --- legs
    def trousers(s, mat='trousers', loose=1.0, low=0.40):
        def f(q):
            d = np.maximum(s.torso(q, 0.012), q[..., 2] - 1.10)
            for k in 'RL':
                kn, an, hi = (s.J[n + k] for n in ('kn', 'an', 'hi')); m = 0.022 * loose
                e = s.leg(q, k, m) - min(loose, 1.6) * (ridges(q, kn + V([0, 0, 0.03]), an - hi, 0.10, 0.010, 2.2, 1.0) + ridges(q, kn * 0.55 + an * 0.45, an - kn, 0.10, 0.012, 2.6, 2.4) + ridges(q, hi * 0.65 + kn * 0.35, kn - hi, 0.13, 0.008, 2.0, 0.4)) - 0.0035 * min(loose, 1.3) * noise(q, 34, 3)
                if loose > 1.4: e = melt(e, ball(q, kn * 0.6 + an * 0.4, [0.100, 0.100, 0.115]), 0.05)
                d = melt(d, e, 0.035)
            return np.maximum(d, low - q[..., 2])
        lo, hi = s.lohi('knR', 'knL', 'hiR', 'hiL', more=0.17); lo[2] = low - 0.02; s.add('trousers', lo, hi, f, mat, 0.0060)
    def boots(s, mat='leather_dark', straps=3, cuff='leather', plates=True, buckle='steel', top=0.115, strap='leather'):
        t = 0.90 if s.her else 1.0
        for k in 'RL':
            kn, an, to = (s.J[n + k] for n in ('kn', 'an', 'to')); n = unit(an - kn); f = unit((to - an) * V([1, 1, 0])); heel = 0.022 if s.her else 0.0
            foot = lambda q, m=0.0: melt(bone(q, an - f * 0.045 + V([0, 0, -0.045 + heel]), an + f * 0.075 + V([0, 0, -0.055]), 0.050 * t + m, 0.052 * t + m), bone(q, an + f * 0.075 + V([0, 0, -0.055]), to + V([0, 0, 0.006]), 0.052 * t + m, 0.036 * t + m, [1, 1, 0.85]), 0.02)
            def boot(q):
                h = s.leg(q, k, 0.020) - ridges(q, an + V([0, 0, 0.055]), n, 0.055, 0.009, 1.8, 0.7) - 0.003 * noise(q, 40, 5); return np.maximum(melt(np.maximum(h, -((q - kn) @ n) + top), foot(q), 0.05), 0.022 - q[..., 2])
            lo, hi = s.lohi('kn' + k, 'an' + k, 'to' + k, more=0.12); lo[2] = 0
            s.add('boot' + k, lo, hi, boot, mat, 0.0055); s.add('sole' + k, lo - [0, 0, 0.01], V([hi[0], hi[1], 0.08]), lambda q: np.maximum(np.maximum(foot(q, 0.005), q[..., 2] - 0.030), 0.0 - q[..., 2]), 'black', 0.0050)
            if cuff: s.add('cuff' + k, kn + n * (top - 0.115) - 0.14, kn + n * (top - 0.115) + 0.14, lambda q: np.maximum(np.abs(s.leg(q, k, 0.031)) - 0.008, np.abs((q - kn) @ n - top - 0.003 - 0.02 * np.sin(np.arctan2(q[..., 1] - kn[1], q[..., 0] - kn[0]) * 2)) - 0.022), cuff, 0.0050)
            for j, z in enumerate((0.205, 0.275, 0.345)[:straps]):
                s.add(f'strap{k}{j}', an - [0.13, 0.13, 0], an + [0.13, 0.13, 0.42], lambda q: np.maximum(np.abs(s.leg(q, k, 0.029)) - 0.0055, np.abs((q - kn) @ n - z + 0.05 * ((q - kn) @ unit([1, 0.2, 0]))) - 0.0105), strap, 0.0046)
                b = kn + n * z + unit([-0.35, -1, 0]) * 0.098; s.add(f'hardbuckle{k}{j}', b - 0.045, b + 0.045, lambda q: np.maximum(box(q, b, [0.017, 0.024, 0.017], 0.004), -box(q, b, [0.0095, 0.06, 0.0095], 0.002)), buckle, 0.0032)
            if plates: s.knee(k)
    def knee(s, k, mat='steel', layers=3):
        kn = s.J['kn' + k]; c = kn + V([0, -0.052, 0.018])
        for j in range(layers): s.add(f'hardknee{k}{j}', c - 0.13, c + 0.13, lambda q: np.maximum(np.maximum(np.abs(ball(q, kn + V([0, 0.01, 0.03 - 0.052 * j]), [0.092 + 0.004 * j, 0.098 + 0.004 * j, 0.090])) - 0.0055, q[..., 1] - kn[1] + 0.022), np.maximum((q[..., 2] - (c[2] + 0.075 - 0.052 * j)) + np.abs(q[..., 0] - c[0]) * (1.5 if j == 0 else 0.25), (c[2] - 0.030 - 0.052 * j) - q[..., 2] + 0.75 * np.abs(q[..., 0] - c[0]))), mat, 0.0042)
    def greaves(s, mat='steel'):
        for k in 'RL':
            kn, an, to = (s.J[n + k] for n in ('kn', 'an', 'to')); n = unit(an - kn); f = unit((to - an) * V([1, 1, 0])); lo, hi = s.lohi('kn' + k, 'an' + k, more=0.13)
            for j in range(3): s.add(f'hardgreave{k}{j}', lo, hi, lambda q: np.maximum(np.maximum(np.abs(s.leg(q, k, 0.034 + 0.004 * j)) - 0.006, np.abs((q - kn) @ n - 0.155 - 0.10 * j) - 0.058), -((q - kn) @ f) - 0.035), mat, 0.0044)
            for j in range(3): s.add(f'hardsabaton{k}{j}', to - 0.17, to + 0.17, lambda q: np.maximum(np.maximum(np.abs(bone(q, an + f * 0.02 + V([0, 0, -0.045]), to + V([0, 0, 0.006]), 0.062, 0.046, [1, 1, 0.9])) - 0.006, np.abs((q - an) @ f - 0.045 - 0.050 * j) - 0.028), 0.035 - q[..., 2]), mat, 0.0044)
    # --- trunk
    def shirt(s, mat='shirt', high=1.60, low=1.04, sleeves=0.0):
        def f(q):
            d = np.maximum(s.torso(q, 0.012) - 0.004 * noise(q, 40, 8) - ridges(q, [0, 0, 1.16], [0.1, 0, 1], 0.10, 0.008, 2.6, 0.5), low - q[..., 2])
            for k in 'RL' if sleeves else '':
                n = unit(s.J['el' + k] - s.J['sh' + k]); d = melt(d, np.maximum(s.arm(q, k, 0.014) - ridges(q, s.J['sh' + k] * 0.5 + s.J['el' + k] * 0.5, n, 0.08, 0.007, 2.4, 1.0), (q - s.J['sh' + k]) @ n - sleeves), 0.03)
            return np.maximum(d, q[..., 2] - high)
        lo, hi = s.lohi('shR', 'shL', more=0.12); lo[2], hi[2] = low - 0.02, high + 0.02; lo[1], hi[1] = -0.22, 0.20
        if sleeves: lo2, hi2 = s.lohi('shR', 'shL', 'elR', 'elL', more=0.12); lo, hi = np.minimum(lo, lo2), np.maximum(hi, hi2)
        s.add('shirt', lo, hi, f, mat, 0.0055)
    def strap(s, a=(-0.17, -0.1, 1.50), b=(0.14, -0.1, 1.10), mat='leather', wide=0.021, plate='steel', off=0.026):
        a, b = V(a), V(b); n = unit(b - a); m = unit(np.cross(n, [0, 1, 0])); w = 0.27 * s.b
        s.add(s.name('strap'), [-w, -0.24, 1.0], [w, 0.0, 1.60], lambda q: np.maximum(np.abs(s.torso(q, off)) - 0.0065, np.abs((q - a) @ m) - wide), mat, 0.0046)
        if plate:
            c = a * 0.55 + b * 0.45; s.add(s.name('hardplate'), c - [0.08, 0.16, 0.08], c + [0.08, 0.06, 0.08], lambda q: np.maximum(np.maximum(np.abs(s.torso(q, off + 0.010)) - 0.005, np.abs((q - c) @ n) - 0.031), np.abs((q - c) @ m) - 0.028), plate, 0.0036)
    def belt(s, z=1.075, tilt=0.03, wide=0.026, off=0.030, mat='leather', buckle='gold'):
        w = 0.27 * s.b; s.add(s.name('belt'), [-w, -0.22, z - 0.12], [w, 0.22, z + 0.12], lambda q: np.maximum(np.abs(s.torso(q, off)) - 0.0085, np.abs(q[..., 2] - z - tilt * q[..., 0]) - wide), mat, 0.0046)
        if buckle:
            y = -0.100 * (s.b ** 0.8) - off * 1.0; y = y + (0.018 if s.her else 0)
            s.add(s.name('hardbuckle'), [-0.08, y - 0.06, z - 0.07], [0.08, y + 0.07, z + 0.07], lambda q: np.maximum(box(q, [0, y, z], [0.046, 0.020, 0.036], 0.008), -box(q, [0, y - 0.02, z], [0.029, 0.016, 0.020], 0.004)), buckle, 0.0034); s.add(s.name('hardpin'), [-0.05, y - 0.05, z - 0.03], [0.06, y + 0.04, z + 0.03], lambda q: box(q, [0.006, y - 0.013, z], [0.030, 0.007, 0.0055], 0.002), buckle, 0.0030)
    def pouch(s, x=0.158, z=0.985, mat='leather'):
        x = x * (0.9 if s.her else s.b ** 0.6); s.add(s.name('pouch'), [x - 0.08, -0.24, z - 0.10], [x + 0.10, -0.02, z + 0.11], lambda q: np.minimum(box(q, [x, -0.105, z], [0.048, 0.036, 0.052], 0.018), box(q, [x + 0.002, -0.120, z + 0.033], [0.053, 0.032, 0.026], 0.014)), mat, 0.0046); s.add(s.name('hardpouch'), [x - 0.04, -0.22, z - 0.03], [x + 0.04, -0.10, z + 0.05], lambda q: ball(q, [x + 0.004, -0.153, z + 0.011], [0.011, 0.009, 0.011]), 'gold', 0.0030)
    def breastplate(s, mat='steel', trim='gold'):
        w = 0.25 * s.b; front = lambda q, m: s.torso(q, m) - 0.020 * np.exp(-(q[..., 0] / 0.030) ** 2) * (q[..., 1] < 0)
        s.add('hardbreast', [-w, -0.24, 1.14], [w, 0.20, 1.58], lambda q: np.maximum(np.maximum(np.maximum(front(q, 0.040), -front(q, 0.026)), 1.175 - 0.22 * np.abs(q[..., 0]) - q[..., 2] + 0.0), np.maximum(q[..., 2] - 1.525 + 0.9 * np.clip(0.10 - np.abs(q[..., 0]), 0, 1) * (q[..., 1] < 0), np.abs(q[..., 0]) - 0.185 * s.b)), mat, 0.0050)
        s.add('hardbreast_trim', [-w, -0.25, 1.14], [w, 0.20, 1.58], lambda q: np.maximum(np.maximum(np.abs(front(q, 0.041)) - 0.007, np.abs(1.185 - 0.22 * np.abs(q[..., 0]) - q[..., 2]) - 0.010), np.abs(q[..., 0]) - 0.187 * s.b), trim, 0.0042)
        for j in range(2): s.add(f'hardfauld{j}', [-w, -0.24, 0.94], [w, 0.22, 1.20], lambda q: np.maximum(np.abs(s.torso(q, 0.040 + 0.008 * j)) - 0.0065, np.abs(q[..., 2] - 1.135 + 0.058 * j + 0.12 * np.abs(q[..., 0])) - 0.034), mat, 0.0048)
    # --- coats, capes, skirts
    def coat(s, mat='coat', open_=0.045, vee=0.13, low=1.03, sleeve=True, cuffs=None, buttons='gold'):
        def f(q):
            d = s.torso(q, 0.034) - ridges(q, [0, 0, 1.16], [0.2, 0, 1], 0.10, 0.010, 2.4, 1.5) - 0.004 * noise(q, 30, 2); J = s.J
            for k in 'RL':
                n = unit(J['wr' + k] - J['el' + k]); e = s.arm(q, k, 0.026) - ridges(q, J['el' + k], J['wr' + k] - J['sh' + k], 0.085, 0.014, 2.6, 0.8 if k == 'R' else 2.0) - ridges(q, J['el' + k] * 0.35 + J['wr' + k] * 0.65, n, 0.06, 0.010, 2.2, 1.4) - ridges(q, J['sh' + k] * 0.6 + J['el' + k] * 0.4, J['el' + k] - J['sh' + k], 0.09, 0.007, 2.0, 0.4)
                if sleeve: e = np.where((q - J['wr' + k]) @ n > -0.06, np.maximum(e, (q - J['wr' + k]) @ n + 0.050), e)
                else: m = unit(J['el' + k] - J['sh' + k]); e = np.maximum(e, (q - J['sh' + k]) @ m - 0.06)
                d = melt(d, e, 0.035)
            d = np.maximum(d, -(s.torso(q, 0.018))); o = open_ + np.clip(q[..., 2] - 1.10, 0, 1) * vee + np.clip(1.10 - q[..., 2], 0, 1) * 0.6
            return np.maximum(np.maximum(np.where(q[..., 1] < 0.01, np.maximum(d, o - np.abs(q[..., 0] - 0.004)), d), low - q[..., 2]), q[..., 2] - 1.60)
        lo, hi = s.lohi('shR', 'shL', 'elR', 'elL', 'wrR', 'wrL', more=0.13); lo[2], hi[2] = min(low - 0.03, lo[2]), 1.63; lo[1], hi[1] = min(lo[1], -0.27), max(hi[1], 0.24); s.add('coat', lo, hi, f, mat, 0.0060)
        for i, z in enumerate((1.345, 1.255, 1.165) if buttons else ()):
            for x in (-1, 1): b = V([0.004 + x * (0.055 + open_ + 0.13 * max(z - 1.10, 0)), -0.17, z]); s.add(f'hardbutton{i}{x}', b - [0.03, 0.09, 0.03], b + [0.03, 0.12, 0.03], lambda q: np.maximum(np.maximum(np.abs(s.torso(q, 0.050)) - 0.008, np.hypot(q[..., 0] - b[0], q[..., 2] - b[2]) - 0.0125), q[..., 1]), buttons, 0.0034)
        for k in 'RL' if cuffs else '': n = unit(s.J['wr' + k] - s.J['el' + k]); w = s.J['wr' + k]; s.add('cuff_' + k, w - 0.13, w + 0.13, lambda q: np.maximum(np.abs(s.arm(q, k, 0.029)) - 0.009, np.abs((q - w) @ n + 0.062) - 0.028), cuffs, 0.0046)
    def tails(s, mat='coat', lining='lining', low=0.235, spread=1.0, gap=0.38, more=0.62, rag=1.0, top=1.105, seed=12, cuts=True, waves=7, sway=0.0):
        if s.moving and gap is not None: gap, more, lining = max(gap, 1.35), more * 0.5, lining      # from the side the legs have to be seen
        hem = torn((-0.20 * rag, -0.05 * rag), (0.02 * rag, 0.10 * rag), seed); L = top - low + 0.05
        def f(q, thick, inner):
            z = q[..., 2]; t = np.clip((top - z) / L, 0, 1); wx, wy = 0.178 * s.b ** 0.8 * (0.86 if s.her else 1) + 0.225 * spread * t ** 1.15, 0.135 + 0.150 * spread * t ** 1.1; x = q[..., 0] - sway * t * t; y = q[..., 1] - 0.035 * t; a = np.arctan2(x / wx, y / wy); r = np.hypot(x / wx, y / wy)
            fold = 1 + (0.02 + 0.115 * t) * np.sin(a * waves + 1.0 + 1.2 * t) + (0.02 + 0.05 * t) * np.sin(a * (2 * waves - 1) + 2.0 - t) - inner; d = np.maximum((np.abs(r - fold) * np.minimum(wx, wy) - thick) * 0.62, z - top)
            if gap is not None: d = np.maximum(d, (np.abs(a) - math.pi + gap + more * t ** 0.8) * 0.10)
            d = np.maximum(d, (low + hem(a) + 0.05 * np.cos(a) - z) * 0.5)
            for c, up in ((-1.9, 0.62), (-0.7, 0.50), (0.55, 0.66), (1.75, 0.55)) if cuts else (): h = low + (up - 0.235) * 1.0; d = np.where(z < h, np.maximum(d, ((h - z) * 0.16 - np.abs(a - c - 0.12 * (h - z))) * 0.16), d)
            return d
        w = 0.30 + 0.27 * spread + abs(sway); lo, hi = [-w, -0.40, max(low - 0.23, 0.0)], [w, 0.40, top + 0.02]; s.add(s.name('tails'), lo, hi, lambda q: f(q, 0.0075, 0.0), mat, 0.0062, 2)
        if lining: s.add(s.name('tails_in'), lo, hi, lambda q: f(q, 0.0060, 0.055), lining, 0.0066, 2)
    def collar(s, mat='coat', high=1.685, wide=1.0):
        s.add(s.name('collar'), [-0.20, -0.20, 1.50], [0.20, 0.19, high + 0.07], lambda q: np.maximum(np.maximum((np.abs(np.hypot(q[..., 0] / 1.10, (q[..., 1] - 0.012) / 0.95) - (0.092 * (0.88 if s.her else 1) + 0.30 * wide * np.clip(q[..., 2] - 1.56, 0, 1))) - 0.0075) * 0.85, 1.525 - q[..., 2]), np.maximum(q[..., 2] - high - 0.05 * np.cos(np.arctan2(q[..., 0], q[..., 1])), np.where(q[..., 1] < 0, 0.052 + 0.35 * np.clip(q[..., 2] - 1.56, 0, 1) - np.abs(q[..., 0]), -1))), mat, 0.0048)
    def shoulders(s, q):
        d = s.torso(q, 0.0)
        for k in 'RL': d = melt(d, bone(q, s.J['sh' + k], s.J['sh' + k] * 0.45 + s.J['el' + k] * 0.55, 0.062 * (0.8 if s.her else s.thick ** 0.6), 0.066 * (0.8 if s.her else s.thick ** 0.6)), 0.07)
        return d
    def mantle(s, mat='mantle', low=1.345, off=0.044, rag=1.0, open_=0.020, seed=13, flare=0.10):
        hem = torn((-0.085 * rag, -0.03 * rag), (0.0, 0.03 * rag), seed)
        def f(q):
            a = np.arctan2(q[..., 0], q[..., 1]); d = np.abs(s.shoulders(q) - off - 0.012 * np.sin(a * 9 + 2) * np.clip((1.52 - q[..., 2]) * 7, 0, 1) - 0.007 * np.sin(a * 17 + q[..., 2] * 30) * np.clip((1.50 - q[..., 2]) * 8, 0, 1) - 0.006 * noise(q, 26, 9) - flare * np.clip(1.50 - q[..., 2], 0, 1)) - 0.0075
            return np.maximum(np.maximum(d * 0.8, low + hem(a) - 0.05 * np.cos(a) - q[..., 2]), np.maximum(q[..., 2] - 1.66, np.where(q[..., 1] < 0, open_ + 0.75 * np.clip(1.57 - q[..., 2], 0, 1) - np.abs(q[..., 0] + 0.02), -1)))
        lo, hi = s.lohi('shR', 'shL', 'elR', 'elL', more=0.12); lo[2], hi[2] = low - 0.15, 1.68; lo[1], hi[1] = min(lo[1], -0.30), max(hi[1], 0.30); s.add(s.name('mantle'), lo, hi, f, mat, 0.0058, 2)
    def cape(s, mat='cape', lining='lining', low=0.20, spread=1.0, rag=0.4, seed=21, sway=0.0, front=0.9):
        """Hangs from both shoulders, behind."""
        if s.moving: front, spread = max(front, 1.85), spread * 0.85
        hem = torn((-0.16 * rag, -0.04 * rag), (0.0, 0.07 * rag), seed); W = abs(s.J['shL'][0]) + 0.02
        def f(q, thick, inner):
            z = q[..., 2]; t = np.clip((1.53 - z) / (1.53 - low), 0, 1); x = q[..., 0] - sway * t ** 1.5; wx, wy = W + 0.06 * np.minimum(t * 6, 1) + 0.26 * spread * t ** 1.2, 0.130 + 0.215 * spread * t ** 1.05; a = np.arctan2(x / wx, (q[..., 1] - 0.03) / wy); r = np.hypot(x / wx, (q[..., 1] - 0.03) / wy)
            fold = 1 + (0.01 + 0.10 * t) * np.sin(a * 8 + 0.6 + t) + (0.01 + 0.045 * t) * np.sin(a * 17 + 1 - 2 * t) - inner; d = np.maximum((np.abs(r - fold) * np.minimum(wx, wy) - thick) * 0.62, z - 1.545)
            return np.maximum(np.maximum(d, (np.abs(a) - math.pi + front + 0.25 * t) * 0.12), (low + hem(a) + 0.03 * np.sin(a * 3) - z) * 0.5)
        w = W + 0.36 * spread + abs(sway) + 0.05; lo, hi = [-w, -0.34, max(low - 0.18, 0.0)], [w, 0.48, 1.58]; s.add(s.name('cape'), lo, hi, lambda q: f(q, 0.0075, 0.0), mat, 0.0064, 2)
        if lining: s.add(s.name('cape_in'), lo, hi, lambda q: f(q, 0.0060, 0.045), lining, 0.0068, 2)
    def tabard(s, mat='tabard', trim='gold', low=0.50, wide=0.075, front=-1, sign=True):
        def sheet(q, m=0.0):
            t = np.clip((1.06 - q[..., 2]) / 0.6, 0, 1); y0 = 0.150 * s.b ** 0.5 * (0.88 if s.her else 1) + 0.045 * t + 0.010 * t * np.sin(q[..., 0] * 60 + 1); return np.abs(q[..., 1] * front - y0 + 1.6 * q[..., 0] ** 2) * 0.9 - 0.0055 - m, wide + 0.020 * t
        w = wide + 0.06; lo, hi = [-w, -0.30 if front < 0 else 0.04, low - 0.09], [w, -0.04 if front < 0 else 0.30, 1.10]; point = lambda q: (low - 0.07 + 0.9 * np.abs(q[..., 0])) - q[..., 2]
        s.add(s.name('tabard'), lo, hi, lambda q: (lambda r: np.maximum(np.maximum(r[0], np.abs(q[..., 0]) - r[1]), np.maximum(point(q), q[..., 2] - 1.07)))(sheet(q)), mat, 0.0046)
        s.add(s.name('tabard_trim'), lo, hi, lambda q: (lambda r: np.maximum(np.maximum(np.maximum(r[0], np.abs(q[..., 0]) - r[1] - 0.001), np.maximum(point(q) - 0.001, q[..., 2] - 1.07)), np.minimum(r[1] - 0.012 - np.abs(q[..., 0]), -point(q) - 0.016)))(sheet(q, 0.002)), trim, 0.0040)
        if sign:                                             # a sign of our own: a lantern flame over two waves
            c = low + 0.17; s.add(s.name('tabard_sign'), lo, hi, lambda q: np.maximum(sheet(q, 0.002)[0], np.minimum(np.abs(np.hypot(q[..., 0] / 0.62, (q[..., 2] - c - 0.03) + 0.35 * np.abs(q[..., 0])) - 0.042) - 0.0062, np.minimum(np.hypot(q[..., 0], q[..., 2] - c - 0.02) - 0.011, np.maximum(np.abs(q[..., 2] - c + 0.052 + 0.009 * np.cos(q[..., 0] * 110)) - 0.0050, np.abs(q[..., 0]) - 0.046)))), trim, 0.0038)
    def sash(s, mat='scarf', z=1.055, tail=1, seed=3):
        w = 0.26 * s.b; s.add(s.name('sash'), [-w, -0.22, z - 0.09], [w, 0.22, z + 0.09], lambda q: np.maximum(np.maximum(s.torso(q, 0.036) - 0.005 * np.sin(q[..., 2] * 190 + 3 * q[..., 0] * 10), -s.torso(q, 0.015)), np.abs(q[..., 2] - z + 0.10 * q[..., 0]) - 0.046), mat, 0.0048)
        for i in range(tail): s.ribbon([[0.10 + 0.03 * i, -0.13, z], [0.13 + 0.05 * i, -0.17, z - 0.14], [0.12 + 0.07 * i, -0.17, z - 0.32], [0.17 + 0.09 * i, -0.15, z - 0.50 - 0.08 * i]], [0.05, 0.075, 0.085, 0.05], mat, out=(0.1, 3, 1), seed=seed + i)
    # --- round the neck
    def ribbon(s, path, wide, mat, out=(0.35, 4.0, 1.3), seed=1, deep=(0.020, 0.016, 0.014, 0.012, 0.004)):
        if s.moving:                                         # it hangs down behind him; the wind of the move lifts it
            a = V(path, float); far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(a, axis=0), axis=1))]); front = a[0][1] < -0.05; path = np.stack([a[0][0] * (1 if front else 0.6) + 0.02 * np.sin(far * 9 + seed), np.full(len(a), a[0][1] if front else 0.135 + 0.02 * seed) - (far * 0.05 if front else 0), a[0][2] - far], 1); out = (4.0, 0.35, 0.0) if not front else out; wide = [w * 1.25 for w in wide]
        p, f = lock(path, wide, deep, out, turns=40); p = p + 0.010 * np.sin(p[:, :1] * 38 + p[:, 2:] * 25 + seed) * V([0, 0.5, 1]); s.raw(s.name('waist' if V(path)[0][1] < -0.05 else 'ribbon'), p, f, mat)
    def scarf(s, mat='scarf', ends=2, big=1.0):
        def f(q):
            c = q - V([0, -0.004, 1.600]); a = np.arctan2(c[..., 1], c[..., 0]); r = np.hypot(c[..., 0] / 1.02, c[..., 1]); z = c[..., 2] - 0.027 * np.sin(a); w = np.arctan2(z, r - 0.090); return np.hypot(r - 0.090 * (0.9 if s.her else 1), z / 1.25) - 0.041 * big - 0.0065 * np.sin(3 * w + 2 * a) - 0.004 * np.sin(7 * w + 5 * a + 1)
        s.add(s.name('scarf'), [-0.20, -0.21, 1.48], [0.20, 0.19, 1.73], f, mat, 0.0046)
        if ends > 0: s.ribbon([[0.06, 0.09, 1.60], [0.18, 0.16, 1.640], [0.32, 0.19, 1.605], [0.46, 0.20, 1.655], [0.60, 0.20, 1.620], [0.74, 0.22, 1.690]], [0.05, 0.085, 0.115, 0.125, 0.105, 0.012], mat, seed=1)
        if ends > 1: s.ribbon([[0.05, 0.10, 1.58], [0.19, 0.19, 1.575], [0.33, 0.23, 1.500], [0.47, 0.24, 1.515], [0.60, 0.26, 1.440]], [0.05, 0.08, 0.10, 0.085, 0.004], mat, seed=2)
    def fleece(s, mat='fleece', big=1.0):
        """A thick soft collar along an open jacket: from the chest over both shoulders round the neck."""
        w = 0.88 if s.her else 1.0; p = [[-0.062, -0.128, 1.350], [-0.098, -0.108, 1.455], [-0.118, -0.040, 1.545], [-0.082, 0.052, 1.600], [0, 0.088, 1.618]]; path = [V(q) * [w, 1, 1] for q in p + [[-q[0], q[1], q[2]] for q in p[::-1][1:]]]
        s.add('scarf_fleece', [-0.24, -0.24, 1.26], [0.24, 0.20, 1.72], lambda q: way(q, path, [r * big for r in (0.018, 0.036, 0.044, 0.046, 0.046, 0.046, 0.044, 0.036, 0.018)]) - 0.0060 * noise(q, 105, 6) - 0.0035 * noise(q, 200, 7), mat, 0.0042, 1)
    def fur(s, mat='fur', rows=3, seed=5, long=0.10, low=1.47, lift=0.050, wide=1.0):
        """Fur or feathers over the shoulders: many short locks, row over row."""
        r = np.random.default_rng(seed)
        for row in range(rows - (s.moving and rows > 4)):
            many = int((26 + 4 * row) * wide)
            for i in range(many):
                a = (i + 0.5 * (row % 2)) / many * 2 * math.pi - math.pi
                if abs(a) > math.pi - 0.42: continue           # open at the throat
                rad = 0.115 + 0.052 * (rows - row) * (0.85 if s.her else s.b ** 0.8) * (3 / max(rows, 3)); c = V([math.sin(a) * rad * 1.38, 0.012 + math.cos(a) * rad * 0.80, low + 0.055 * row]); q = c[None]; d = 0.0
                for _ in range(8): d = float(s.shoulders(c[None, None, None])[0, 0, 0]) - lift; c = c + V([0, 0, -d * 0.7])      # lies on whatever is below
                o = unit([math.sin(a) * 1.0, math.cos(a) * 0.8, 0.10]); L = long * r.uniform(0.8, 1.3); w = long * r.uniform(0.34, 0.5)
                p, f = lock([c - o * 0.03 + V([0, 0, 0.012]), c + o * L * 0.35 + V([0, 0, 0.014]), c + o * L * 0.9 + V([0, 0, -L * 0.55])], [w * 0.7, w, 0.002], (0.012, 0.020, 0.002), c - V([0, 0, 1.0]), turns=9); s.raw(s.name('fur'), p, f, mat)
    # --- steel
    def pauldron(s, k='L', mat='steel', layers=3, spikes=1, big=1.0, trim=None):
        x = -1 if k == 'R' else 1; c = s.J['sh' + k] + V([x * 0.022, 0, 0.028])
        for j in range(layers):
            f = lambda q, j=j, m=0.0: np.maximum(np.maximum(np.abs(ball(q, c + V([x * 0.020 * j, 0, -0.042 * j * big]), V([0.112 + 0.004 * j, 0.116, 0.100]) * big)) - 0.0065 - m, (c[2] - (0.020 + 0.046 * j) * big) - q[..., 2] - 0.10 * (q[..., 0] - c[0]) * x), -(q[..., 0] - c[0]) * x - 0.075 * big)
            s.add(f'hardshoulder{k}{j}', c - 0.20 * big, c + 0.20 * big, f, mat, 0.0048)
            if trim: s.add(f'hardshoulder_t{k}{j}', c - 0.20 * big, c + 0.20 * big, lambda q, j=j: np.maximum(f(q, j, 0.002), q[..., 2] - (c[2] - (0.020 + 0.046 * j) * big) - 0.011 + 0.10 * (q[..., 0] - c[0]) * x), trim, 0.0042)
        for j in range(spikes): b = c + V([x * (0.045 + 0.035 * j), -0.02 + 0.04 * j, 0.075 * big]); t = b + V([x * (0.050 + 0.05 * j), 0, 0.130 - 0.03 * j]) * big; s.add(f'hardspike{k}{j}', np.minimum(b, t) - 0.05, np.maximum(b, t) + 0.05, lambda q: bone(q, b, t, 0.032 * big, 0.002, [1, 0.8, 1]), mat, 0.0044)
    def bracer(s, k, mat='steel', layers=2, off=0.034):
        e, w = s.J['el' + k], s.J['wr' + k]; n = unit(w - e); lo, hi = s.lohi('el' + k, 'wr' + k, more=0.12); side = unit(np.cross(n, np.cross(V([-0.34, -0.94, 0.05]), n)))
        for j in range(layers): s.add(f'hardarm{k}{j}', lo, hi, lambda q: np.maximum(np.maximum(np.abs(s.arm(q, k, off + 0.004 * j)) - 0.0060, np.abs((q - w) @ n + 0.075 + 0.066 * j) - 0.036), -((q - w) @ side) - 0.012), mat, 0.0042)
    def gloves(s, mat='glove', wrap='wrap', big=1.12):
        for k in 'RL':
            w = s.J['wr' + k]; n = unit(w - s.J['el' + k]); s.hand(k, mat, big * (0.86 if s.her else 1.0))
            if wrap: s.add('wrap' + k, w - 0.13, w + 0.13, lambda q: np.maximum(s.arm(q, k, 0.014) - 0.0035 * np.sin(((q - w) @ n) * 190 + 1.5 * np.sin(np.arctan2(q[..., 0] - w[0], q[..., 2] - w[2]))), np.maximum(-((q - w) @ n) - 0.085, ((q - w) @ n) - 0.045)), wrap, 0.0042)
    def bandage(s, k, mat='wrap', a=0.15, b=1.10):          # it runs on under the glove: a hand's breadth of skin flashes in motion
        e, w = s.J['el' + k], s.J['wr' + k]; n = unit(w - e); L = np.linalg.norm(w - e); lo, hi = s.lohi('el' + k, 'wr' + k, more=0.11); s.add('bandage' + k, lo, hi, lambda q: np.maximum(s.arm(q, k, 0.007) - 0.004 * np.sin(((q - e) @ n) * 170 + 2 * np.sin(np.arctan2((q - e) @ unit(np.cross(n, [0, 1, 0.1])), q[..., 1] - e[1]))), np.maximum(a * L - (q - e) @ n, (q - e) @ n - b * L)), mat, 0.0044)
    # --- head
    def face(s, mat='skin', jaw=1.0):
        her = s.her; j = 0.80 if her else jaw
        def f(q):
            p = s.loc(q); d = ball(p, [0, -0.014, 0.048], [0.074, 0.092, 0.080]); d = melt(d, ball(p, [0, 0.028, -0.008], [0.0575 * (0.95 if her else 1), 0.056, 0.078]), 0.03)
            for x in (-1, 1):
                d = melt(d, bone(p, [x * 0.056 * (0.92 if her else 1), -0.004, -0.040], [x * 0.019 * j, 0.060 - (0.004 if her else 0), -0.095], 0.0195 * j, 0.0150 * j), 0.022); d = melt(d, ball(p, [x * 0.043, 0.050, -0.016], [0.021, 0.020, 0.0135]), 0.014)
            d = melt(d, ball(p, [0, 0.066 - (0.004 if her else 0), -0.100], V([0.021, 0.017, 0.0155]) * j), 0.014); d = melt(d, bone(p, [-0.040, 0.066, 0.021], [0.040, 0.066, 0.021], 0.0115 * (0.7 if her else 1), 0.0115 * (0.7 if her else 1)), 0.012)
            for x in (-1, 1): d = carve(d, ball(p, [x * 0.030, 0.090, 0.003], [0.0185, 0.0165, 0.0100]), 0.008)
            k = 0.72 if her else 1.0; d = melt(d, bone(p, [0, 0.078, 0.012], [0, 0.078 + 0.022 * k, -0.031], 0.0060 * k, 0.0090 * k), 0.007); d = melt(d, bone(p, [-0.011 * k, 0.086, -0.035], [0.011 * k, 0.086, -0.035], 0.0062 * k, 0.0062 * k), 0.005)
            d = melt(d, ball(p, [0, 0.0800, -0.0600], [0.0205 * k, 0.0085, 0.0044]), 0.004); return melt(d, ball(p, [0, 0.0790, -0.0695], [0.0160 * k, 0.0085, 0.0050]), 0.004)
        s.add('face', s.HC - 0.15, s.HC + 0.15, f, mat, 0.0034, 2); s.face_f = f; r = 0.80 if her else s.b ** 0.8
        s.add('neck', [-0.12, -0.10, 1.50], [0.12, 0.13, 1.74], lambda q: bone(q, [0, 0.018, 1.52], s.HC + V([0, 0.030, -0.06]), 0.060 * r, 0.052 * r), mat, 0.0050)
        s.add('ears', s.HC - 0.15, s.HC + 0.15, lambda q: np.minimum(*(carve(ball(s.loc(q), [x * 0.075, -0.006, -0.004], [0.0105, 0.019, 0.029]), ball(s.loc(q), [x * 0.086, 0.0, -0.002], [0.010, 0.012, 0.019]), 0.003) for x in (-1, 1))), mat, 0.0034)
    def hlock(s, path, wide, deep=(0.010, 0.024, 0.018, 0.0015), lean=0.0, mat='hair', turns=20, world=False):
        p, f = lock([V(q) if world else s.glob(q) for q in path], wide, deep, s.glob([0, -0.01, 0.03]), turns=turns, lean=lean); s.raw(s.name('hair'), p, f, mat)
    def scalp(s, mat='hair', line=0.066): s.add('scalp', s.HC - 0.15, s.HC + 0.15, lambda q: (lambda p: np.maximum(ball(p, [0, -0.016, 0.050], [0.080, 0.098, 0.086]), np.maximum(-0.050 - p[..., 2], np.where(p[..., 1] > 0.02, line - p[..., 2] + 0.25 * np.abs(p[..., 0]), -1))))(s.loc(q)), mat, 0.0046)
    @staticmethod
    def sph(a, u, k=0.0): return V([math.sin(a) * math.cos(u) * (0.080 + k), -0.016 + math.cos(a) * math.cos(u) * (0.098 + k), 0.050 + math.sin(u) * (0.086 + k)])
    def hair_wind(s, mat='hair', long=1.0, wind=(0.95, -0.55, 0.12), seed=4, fringe=True, up=0.0):
        if s.moving: wind = (0.10, -0.95, wind[2] * 0.7)       # the wind of the move, not of the picture
        r = np.random.default_rng(seed); jj = lambda v, a: v + r.uniform(-a, a); s.scalp(mat)
        for row, (u, many, lon, rise) in enumerate(((0.50, 10, 0.125, -0.05), (0.92, 9, 0.130, 0.10), (1.25, 7, 0.125, 0.16), (0.12, 9, 0.110, -0.35), (-0.32, 8, 0.100, -0.75))):
            for i in range(many):
                a = (i + 0.5 * (row % 2)) / (many - 1) * 4.7 - 2.35 if row < 3 else math.pi + (i / (many - 1) - 0.5) * 3.5; b = s.sph(a, u, 0.004); o = unit(b - V([0, -0.016, 0.03])); go = unit(o * 0.42 + V(wind) + V([0, 0, rise + up])); L = jj(lon, 0.03) * long * (0.62 + 0.75 * max(0.0, (-math.cos(a) if s.moving else math.sin(a)) * 0.7 + 0.45))
                s.hlock([b - o * 0.010 - go * 0.020, b + o * 0.012, b + o * 0.018 + go * L * 0.5, b + o * 0.010 + go * L * 1.05 + V([0, 0, 0.018])], [0.024, 0.044, 0.036, 0.0012], lean=jj(0, 0.2), mat=mat)
        if fringe: s.fringe(mat)
    def fringe(s, mat='hair', rows=((-0.60, -0.058, 0.022, 0.018), (-0.35, -0.030, 0.012, 0.022), (-0.10, 0.004, 0.022, 0.018), (0.15, 0.034, 0.000, 0.022), (0.45, 0.064, -0.030, 0.022)), sides=-0.062):
        for a, x, z, w in rows: b, m = s.sph(a * 0.8, 0.98, 0.006), s.sph(a, 0.62, 0.022); s.hlock([b, m, V([x * 0.95, 0.094 - abs(x) * 0.35, (m[2] + z) / 2 + 0.004]), V([x, 0.092 - abs(x) * 0.45, z])], [0.014, w * 1.2, w, 0.0012], (0.006, 0.013, 0.010, 0.001), mat=mat)
        for x in (-1, 1) if sides is not None else (): s.hlock([s.sph(x * 1.25, 0.7, 0.004), s.sph(x * 1.30, 0.1, 0.010), V([x * 0.080, 0.018, -0.030]), V([x * 0.074, 0.026, sides])], [0.018, 0.026, 0.020, 0.0012], (0.006, 0.012, 0.010, 0.001), mat=mat)
    def hair_long(s, mat='hair', long=0.70, wind=0.45, seed=6, part=0.25, many=26, sides=-0.20):
        """Falls down the back and blows to one side."""
        if s.moving: wind, sides, many = 0.0, max(sides, -0.095), many - 4
        r = np.random.default_rng(seed); s.scalp(mat, 0.060)
        for i in range(many):
            a = (i / (many - 1) - 0.5) * (3.4 if s.moving else 4.3) + math.pi; b, m = s.sph(a, 1.15, 0.002), s.sph(a, 0.35, 0.012 + 0.006 * (i % 3)); k = s.glob(s.sph(a, -0.35, 0.012 + 0.006 * (i % 3))); L = long * r.uniform(0.7, 1.1); w = wind * r.uniform(0.6, 1.3)
            pts = [s.glob(b), s.glob(m), k, k + V([w * L * 0.22, 0.05, -L * 0.33]), k + V([w * L * 0.55, 0.07 + r.uniform(-0.02, 0.05), -L * 0.62 + 0.03]), k + V([w * L * 1.05, 0.06, -L * 0.88 + 0.10 * w])]; s.hlock(pts, [0.018, 0.040, 0.046, 0.046, 0.036, 0.0015], (0.006, 0.014, 0.018, 0.018, 0.014, 0.001), lean=r.uniform(-0.2, 0.2), mat=mat, turns=26, world=True)
        for i in range(9): t = -1.25 + i * 2.5 / 8; g = 1 if t > part else -1; s.hlock([s.sph(part + (t - part) * 0.25, 1.35, 0.004), s.sph(part + (t - part) * 0.9, 0.75, 0.014), s.sph(t + g * 0.25, 0.30, 0.013), s.sph(t + g * 0.42, -0.05 - 0.10 * abs(t), 0.010)], [0.016, 0.034, 0.032, 0.0015], (0.005, 0.014, 0.012, 0.001), mat=mat)
        for x in (-1, 1): s.hlock([s.sph(x * 1.15, 0.8, 0.006), s.sph(x * 1.20, 0.1, 0.014), V([x * 0.084, 0.030, -0.060]), V([x * 0.080, 0.036, -0.13]), V([x * 0.066, 0.040, sides])], [0.018, 0.034, 0.034, 0.028, 0.0012], (0.006, 0.014, 0.014, 0.010, 0.001), mat=mat)
    def ponytail(s, mat='hair', long=0.62, wind=0.75, seed=8, band='gold'):
        r = np.random.default_rng(seed); s.scalp(mat, 0.064)
        for i in range(16): a = i / 16 * 2 * math.pi; s.hlock([s.sph(a, 0.10 if abs(a - math.pi) < 2.0 else 0.55, 0.004), s.sph(a, 0.75, 0.008), V([0, -0.095, 0.105])], [0.022, 0.034, 0.016], (0.006, 0.014, 0.010), mat=mat)
        k = s.glob([0, -0.115, 0.110]); s.add('ponyband', k - 0.05, k + 0.05, lambda q: np.maximum(np.hypot(np.linalg.norm((q - k) - ((q - k) @ -s.fw)[..., None] * -s.fw, axis=-1) - 0.020, (q - k) @ -s.fw) - 0.011, -1), band, 0.0036)
        for i in range(13 if s.moving else 0):
            o = V([r.uniform(-0.035, 0.035), r.uniform(-0.01, 0.035), 0]); L = long * r.uniform(0.75, 1.1); s.hlock([k, k + V([0, 0.045, 0.02]) + o * 0.5, k + V([0, 0.055, -0.10]) + o, k + V([0, 0.055, -0.45 * L]) + o * 1.4, k + V([0, 0.050, -L]) + o * 1.2], [0.024, 0.046, 0.054, 0.046, 0.0015], (0.016, 0.024, 0.022, 0.016, 0.001), mat=mat, turns=26, world=True)
        for i in range(0 if s.moving else 13): w = wind * r.uniform(0.75, 1.2); L = long * r.uniform(0.75, 1.1); o = V([r.uniform(-0.02, 0.02), r.uniform(-0.01, 0.03), r.uniform(-0.02, 0.02)]); s.hlock([k, k + V([0.07 * w, 0.05, 0.06]) + o, k + V([0.24 * w * L * 1.4, 0.07, 0.00]) + o * 2, k + V([0.55 * w * L * 1.4, 0.07, -0.16 * L * 1.4]) + o * 3, k + V([0.92 * w * L * 1.2, 0.06, -0.26 * L]) + o * 4], [0.024, 0.046, 0.054, 0.042, 0.0015], (0.016, 0.024, 0.022, 0.016, 0.001), mat=mat, turns=26, world=True)
    def beard(s, mat='hair', long=0.10, seed=9):
        r = np.random.default_rng(seed)
        for row in range(3):
            for i in range(11 - row): a = (i / (10 - row) - 0.5) * 2.4; b = V([math.sin(a) * 0.058, 0.030 + math.cos(a) * 0.048, -0.058 - 0.022 * row]); s.hlock([b + V([0, -0.01, 0.012]), b + V([math.sin(a) * 0.010, 0.012, -0.02]), b + V([math.sin(a) * 0.004, 0.012, -long * r.uniform(0.7, 1.15)])], [0.016, 0.024, 0.0015], (0.008, 0.014, 0.001), mat=mat, turns=10)
        for x in (-1, 1): s.hlock([V([x * 0.004, 0.098, -0.046]), V([x * 0.022, 0.092, -0.056]), V([x * 0.044, 0.072, -0.088])], [0.010, 0.016, 0.0015], (0.006, 0.010, 0.001), mat=mat, turns=10)
    def mask(s, mat='scarf', up=-0.030): s.add('mask', s.HC - 0.16, s.HC + 0.15, lambda q: (lambda p: np.maximum(np.maximum(s.face_f(q) - 0.0075 - 0.0025 * np.sin(p[..., 2] * 230 + p[..., 0] * 30), p[..., 2] - up - 0.020 * np.exp(-(p[..., 0] / 0.02) ** 2)), -0.125 - p[..., 2]))(s.loc(q)), mat, 0.0038)
    def frog(s, mat='skin', belly='belly'):
        """A frog's head on grown shoulders: wide, flat, the eyes on top."""
        out = lambda p: melt(melt(ball(p, [0, -0.010, 0.005], [0.128, 0.122, 0.084]), ball(p, [0, 0.034, -0.040], [0.118, 0.104, 0.060]), 0.04), np.minimum(*(ball(p, [x * 0.070, 0.022, 0.078], [0.049, 0.050, 0.046]) for x in (-1, 1))), 0.022)
        s.face_f = lambda q: out(s.loc(q) / 1.14) * 1.14 - 0.0016 * noise(q, 60, 3); s.add('face', s.HC - 0.21, s.HC + 0.21, s.face_f, mat, 0.0040)
        s.add('face_belly', s.HC - 0.21, s.HC + 0.21, lambda q: (lambda p: np.maximum(np.maximum(out(p) - 0.0045, p[..., 2] + 0.052 - 0.10 * np.maximum(p[..., 1], 0)), -0.02 - p[..., 1]))(s.loc(q) / 1.14), belly, 0.0040)
        s.add('face_mouth', s.HC - 0.21, s.HC + 0.21, lambda q: (lambda p: np.maximum(np.maximum(np.abs(out(p)) - 0.0055, np.abs(p[..., 2] + 0.036 + 0.9 * p[..., 0] ** 2 - 0.05 * np.maximum(p[..., 1] - 0.05, 0)) - 0.0062), 0.030 - p[..., 1]))(s.loc(q) / 1.14), 'black', 0.0034)
        for x in (-1, 1):
            c = s.glob([x * 0.087, 0.050, 0.100]); s.add(f'face_eye{x}', c - 0.08, c + 0.08, lambda q: (lambda p: np.maximum(ball(p, [x * 0.076, 0.040, 0.086], [0.039, 0.040, 0.037]), p[..., 2] - 0.106 + 0.25 * np.abs(p[..., 0])))(s.loc(q) / 1.14), 'eye', 0.0032)
            s.add(f'face_pupil{x}', c - 0.08, c + 0.08, lambda q: ball(s.loc(q) / 1.14, [x * 0.082, 0.071, 0.084], [0.017, 0.014, 0.0085]), 'black', 0.0028)
        s.add('neck', [-0.13, -0.12, 1.50], [0.13, 0.14, 1.72], lambda q: bone(q, [0, 0.014, 1.52], s.HC + V([0, 0.020, -0.05]), 0.078, 0.080), mat, 0.0055)
    def hood(s, mat='mantle', deep=0.075, peak=0.035):
        def f(q):
            p = s.loc(q); out = melt(ball(p, [0, -0.028, 0.035], [0.118, 0.150, 0.145]), ball(p, [0, -0.115, 0.105 + peak], [0.050, 0.060, 0.050]), 0.06); inn = ball(p, [0, -0.010, 0.022], [0.099, 0.150, 0.126]); d = np.maximum(out - 0.005 * np.sin(p[..., 2] * 60 + p[..., 0] * 20), -inn)
            face = np.maximum(np.hypot(p[..., 0] / 0.080, (p[..., 2] + 0.010) / 0.112) - 1, -1) * 0.08; return np.maximum(np.maximum(np.maximum(d, -np.where(p[..., 1] > 0.02, face, 1.0)), p[..., 1] - deep - 0.035 * np.clip(p[..., 2] * 8, -0.5, 1)), -0.150 - p[..., 2])
        s.add('hood', s.HC - 0.24, s.HC + 0.24, f, mat, 0.0052)
    def hat(s, mat='hat', band='scarf', brim=0.235, rag=1.0, cone=False, bend=0.030):
        hem = torn((-0.030 * rag, -0.004), (0.0, 0.018 * rag), 31)
        def f(q):
            p = s.loc(q) @ V([[1, 0, 0], [0, math.cos(-0.10), -math.sin(-0.10)], [0, math.sin(-0.10), math.cos(-0.10)]]).T; r = np.hypot(p[..., 0], p[..., 1] + 0.012); a = np.arctan2(p[..., 0], p[..., 1]); z = p[..., 2] - 0.082
            if cone: return np.maximum(np.maximum((np.abs(z + r * 0.44 - 0.080 - 0.0035 * np.sin(r * 230)) - 0.0070) * 0.85, r - brim - hem(a)), -1.0)
            b = np.maximum((np.abs(z + 0.30 * np.maximum(r - 0.11, 0) - bend * np.cos(2 * a) * np.clip(r * 5 - 0.5, 0, 1)) - 0.0070) * 0.85, r - brim - hem(a)); c = np.maximum(ball(p, [0, -0.012, 0.115], [0.096, 0.112, 0.115]) - 0.006 * np.sin(p[..., 2] * 70 + a * 2), 0.078 - p[..., 2]); c = carve(c, ball(p, [0, -0.012, 0.245], [0.030, 0.085, 0.035]), 0.02); return melt(b, c, 0.012)
        s.add('hat', s.HC - [0.34, 0.34, 0.10], s.HC + [0.34, 0.34, 0.30], f, mat, 0.0054)
        if band and not cone: s.add('hatband', s.HC - [0.16, 0.18, 0.0], s.HC + [0.16, 0.18, 0.20], lambda q: (lambda p: np.maximum(np.abs(ball(p, [0, -0.012, 0.115], [0.099, 0.115, 0.118])) - 0.0065, np.abs(p[..., 2] - 0.108) - 0.013))(s.loc(q)), band, 0.0042)
    # --- weapons: along the grip of a hand
    def held(s, k='R', turn=0.0):
        h, d = s.J['fi' + k], s.grip[k]; u = unit(np.cross(d, [-0.28, -0.95, 0.06])); w = np.cross(d, u); c, e = math.cos(turn), math.sin(turn); return h, d, u * c + w * e, np.cross(d, u * c + w * e)
    def flat(s, name, pts, deep, mat, k='R', inner=0.72, turn=0.0, spine=None):
        h, d, u, w = s.held(k, turn); p = V(pts, float); n = len(p); mid = p.mean(0); i = np.stack([p[:, 0], spine(p[:, 0]) + (p[:, 1] - spine(p[:, 0])) * inner], 1) if spine else mid + (p - mid) * inner; rows = [(i, -deep), (p, -deep * 0.15), (p, deep * 0.15), (i, deep)]
        s.raw(name, np.concatenate([h + a[:, :1] * d + a[:, 1:] * u + w * z for a, z in rows]), [(r * n + j, r * n + (j + 1) % n, (r + 1) * n + (j + 1) % n, (r + 1) * n + j) for r in range(3) for j in range(n)] + [tuple(range(n))[::-1], tuple(3 * n + j for j in range(n))], mat)
    def stick(s, a, b, r=0.0165, mat='wood', k='R', rough=0.0):
        h, d, u, w = s.held(k); p, q_ = h + d * a, h + d * b; s.add(s.name('stick'), np.minimum(p, q_) - 0.05, np.maximum(p, q_) + 0.05, lambda q: bone(q, p, q_, r, r * 1.05) - rough * np.abs(np.sin(((q - h) @ d) * 95)), mat, 0.0046)
    def saber(s, k='R', long=0.945, bow=-0.105, wide=0.0225, mat='steel_blade', guard='gold', grip=0.20, back=False):
        x = np.linspace(0.075, 0.075 + long, 40); f = lambda x: bow * np.clip((np.abs(x) - 0.075) / long, 0, 1) ** 2; y = f(x); w = wide - 0.004 * (x - 0.075); w = np.where(x > 0.075 + long * 0.81, w * np.clip((0.075 + long - x) / (long * 0.19), 0.02, 1) ** 0.75, w); g = -1 if back else 1
        s.flat(s.name('hardblade'), np.concatenate([np.stack([x * g, y + w * 0.55], 1), np.stack([x * g, y - w], 1)[::-1]]), 0.0085, mat, k, 0.25, spine=f)
        h, d, u, z = s.held(k); s.stick(-grip * g, 0.055 * g, 0.0165, 'wrap', k, 0.0028); s.add(s.name('hardguard'), h + d * 0.066 * g - 0.08, h + d * 0.066 * g + 0.08, lambda q: np.maximum(np.linalg.norm(np.stack([(q - h) @ u, ((q - h) @ z) * 1.5], -1), axis=-1) - 0.058, np.abs((q - h) @ d - 0.066 * g) - 0.0085), guard, 0.0040); s.add(s.name('hardknob'), h - d * (grip + 0.01) * g - 0.05, h - d * (grip + 0.01) * g + 0.05, lambda q: ball(q, h - d * (grip + 0.01) * g, [0.024] * 3), guard, 0.0036)
    def greatsword(s, k='R', long=1.20, wide=0.070, mat='steel', edge='steel_blade'):
        a = 0.12; L = a + long; p = [[a, -wide * 0.55], [a + 0.10, -wide * 0.80], [a + long * 0.72, -wide], [L - 0.02, -wide * 0.35], [L + 0.05, 0.012], [L - 0.06, wide * 0.75], [a + long * 0.70, wide * 0.92], [a + 0.10, wide * 0.80], [a, wide * 0.55]]; s.flat('hardbig_edge', p, 0.009, edge, k, 0.80); s.flat('hardbig', [[a, -wide * 0.34], [a + long * 0.72, -wide * 0.55], [L - 0.12, 0.0], [a + long * 0.70, wide * 0.50], [a, wide * 0.34]], 0.017, mat, k, 0.62)
        h, d, u, z = s.held(k); s.stick(-0.28, 0.10, 0.018, 'wrap', k, 0.003); g = h + d * 0.105; s.add('hardcross', g - 0.17, g + 0.17, lambda q: np.maximum(np.minimum(bone(q, g - u * 0.135 + d * 0.030, g, 0.013, 0.024), bone(q, g + u * 0.135 + d * 0.030, g, 0.013, 0.024)), -1), 'gold', 0.0044); e = h - d * 0.295; s.add('hardpommel', e - 0.06, e + 0.06, lambda q: ball(q, e, [0.031] * 3), 'gold', 0.0040)
    def hammer(s, k='R', head=0.62, tail=0.42, big=1.0, mat='steel', trim='gold'):
        h, d, u, z = s.held(k); s.stick(-tail, head, 0.020, 'wood', k, 0.0015); c = h + d * head; loc = lambda q: np.stack([(q - c) @ u, (q - c) @ d, (q - c) @ z], -1); B = V([0.150, 0.078, 0.078]) * big
        s.add('hardhead', c - 0.26 * big, c + 0.26 * big, lambda q: box(loc(q), [0, 0, 0], B, 0.012), mat, 0.0054)
        for x in (-1, 1): s.add(f'hardface{x}', c - 0.28 * big, c + 0.28 * big, lambda q: box(loc(q), [x * 0.150 * big, 0, 0], V([0.026, 0.092, 0.092]) * big, 0.010), trim, 0.0054)
        s.add('hardring', c - 0.16 * big, c + 0.16 * big, lambda q: box(loc(q), [0, 0, 0], V([0.030, 0.086, 0.086]) * big, 0.006), trim, 0.0050); s.add('hardtip', c - 0.2, c + 0.22, lambda q: bone(q, c + d * 0.07 * big, c + d * 0.17 * big, 0.026 * big, 0.003), mat, 0.0048)
    def scythe(s, k='R', up=1.02, down=0.85, big=1.0, mat='steel_blade', side=1):
        s.stick(-down, up, 0.0165, 'wood', k, 0.002); t = np.linspace(0, 1, 30); out = np.stack([up - 0.02 + 0.16 * np.sin(t * 2.2) * big, (0.02 + 0.66 * t) * big], 1); out[:, 0] -= 0.30 * t ** 2 * big; inn = np.stack([up - 0.10 * (1 - t) ** 0.7 * big + (0.16 * np.sin(t * 2.2) - 0.30 * t ** 2) * big * 1.0 - 0.055 * (1 - t) * big, (0.02 + 0.66 * t) * big], 1); s.flat('hardscythe', np.concatenate([out, inn[::-1]]) * [1, side], 0.0085, mat, k, 0.92)
        h, d, u, z = s.held(k); c = h + d * up; s.add('hardsocket', c - 0.09, c + 0.09, lambda q: bone(q, c - d * 0.05, c + d * 0.03, 0.030, 0.026), 'gold', 0.0042)

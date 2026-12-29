"""The body "frog": Remi of Remi Studio, painted. A wide head with eyes on top, a mouth from cheek to cheek, padded fingers, webbed feet, dungarees, a scarf and a giant pencil.

He is modelled out of soft round shapes that flow into each other (pnt_mesh knows only tubes and balls, that would look like a toy), with bones of his own:
no knee, foot, finger or lid of his is one of a man. kit/paint/pnt_frog_solve.gd moves them. Length 1 is from his soles to the top of his eyes; x his left, y up, z where he looks.
"""
import numpy as np

from pnt_body import Body
import pnt_brush
from pnt_brush import bright, mix, noise, rgb, shadow, soft
from pnt_frog_form import END, EYE, eye_frame, EYE_R, LIP, LOW, mould, POINT, SHAPES, skeleton, UP
from pnt_frog_skin import around, eyes, feet, hands, head_pieces, lips, torso_and_limbs
from pnt_frog_wear import dungarees, pencil, scarf
import pnt_mesh as M
from pnt_mesh import Piece
from pnt_read import number
import pnt_wear as W

pnt_brush.KINDS.setdefault("frog", dict(long=0.022, wide=0.0085, differs=0.050, gloss=0.42))      # damp skin: a clear light on it, broad soft strokes

ROOM = {"lacquer": 0.62, "scarf": 0.62, "denim": 0.80, "cuff": 0.7, "maw": 0.6, "ink": 0.5, "tongue": 0.7, "web": 0.7, "rubber": 0.7, "ring": 0.8}      # stuffs that need less of the picture, so that his face gets more


# --- the whole of him --------------------------------------------------------------------------------------------------------------------------

def make(kind, d, told):
    c = lambda w, n=None, u=None: (d.get(w, {}).get(n) if n else d.get(w, {}).get("colour")) or u
    num = lambda w, n, u, lo, hi: number(d.get(w, {}), n, u, lo, hi, told, w)
    b, grips = skeleton()
    lump = torso_and_limbs(b)
    pos, tri = mould(lump, (-0.40, -0.03, -0.17), (0.40, 0.68, 0.27), 0.0148)
    w = lump.owners(pos, b)
    body = Body("frog", pos, tri, M.smooth(w, tri, 2))
    body.bones, body.mark = b, {"eye_%s.mid" % n: EYE * [s, 1, 1] - [0, 0.09, 0] for s, n in ((1, "l"), (-1, "r"))}
    f = W.Figure(body, int(number(d.get("seed", {}), "number", 1, 0, 9999, told, "seed")))
    f.faces, f.holds = SHAPES, "pencil"
    green = c("skin", u="#4fae72")
    f.stuffs = {
        "frog": {"kind": "frog", "colour": green, "second": c("skin", "second", "#2f8f6a")},
        "web": {"kind": "frog", "colour": c("skin", "web", "#86c98a")},
        "ink": {"kind": "flat", "colour": c("eyes", "line", "#16302c")}, "maw": {"kind": "flat", "colour": c("belly", "mouth", "#7c2834")}, "tongue": {"kind": "frog", "colour": c("belly", "tongue", "#f0797a"), "stroke": 1.0},
        "eye": {"kind": "eye", "colour": c("eyes", u="#ffc548")}, "pupil": {"kind": "flat", "colour": c("eyes", "dark", "#152522")}, "glint": {"kind": "glow", "colour": "#fffaf0"},
        "freckle": {"kind": "flat", "colour": c("skin", "freckles", "#ffc23e")}, "stitch": {"kind": "flat", "colour": c("trousers", "stitch", "#ffeec6")},
        "denim": {"kind": "cloth", "colour": c("trousers", u="#ee8433"), "second": c("trousers", "second", "#f7a050")}, "pocket": {"kind": "cloth", "colour": c("trousers", "pocket", "#d2682a")}, "cuff": {"kind": "cloth", "colour": c("trousers", "cuff", "#f6a25a")},
        "button": {"kind": "metal", "colour": c("trousers", "button", "#ffe0a0")},
        "scarf": {"kind": "wool", "colour": c("scarf", u="#e8562a"), "second": c("scarf", "second", "#f47a3a"), "mud": 0.0},
        "lacquer": {"kind": "wood", "colour": c("weapon", u="#f58a2e"), "second": c("weapon", "second", "#e06f22")}, "cedar": {"kind": "wood", "colour": c("weapon", "wood", "#e9b97c"), "second": "#c98e54"},
        "graphite": {"kind": "metal", "colour": c("weapon", "point", "#4a4a55")}, "ring": {"kind": "metal", "colour": c("weapon", "metal", "#d9d2b8"), "second": "#a08c5c"}, "rubber": {"kind": "shell", "colour": c("weapon", "eraser", "#f49a98")},
    }
    f.extra = {"paint": [], "over": []}
    dungarees(f, b, lump, num("trousers", "loose", 0.012, 0.004, 0.03))
    t = body.tri[~f.hidden[body.tri].all(1)]
    top = body.pos[:, 1] < 0.640                 # the neck ends in the head
    ids, t = M.cut(t, top)
    skin = Piece("frog", body.pos[ids], t, body.weight[ids], (0, -1, 0))
    skin.flow = _along(b, body.weight[ids])
    f.add(skin, "body")
    hands(f, b, "frog")
    feet(f, b, "frog")
    head = head_pieces(f, b, "frog")
    eyes(f, b, "frog")
    y0, y1 = pencil(f, "lacquer")
    scarf(f, b, num("scarf", "long", 0.62, 0.2, 1.0))
    for p in f.pieces:
        p.fine *= ROOM.get(p.stuff, 1.0)
        p.open = {"weapon": 0.94, "scarf": 0.72, "tails": 0.94, "lid": 0.96}.get(p.group, 0.0)        # the shade of what stands beside it at rest is not baked into what moves away
    f.extra["paint"].append(_paint(f, head, d, rgb(c("belly", u="#eaf2bd")), rgb(c("skin", "tips", "#ffd79c")), y0, y1))
    f.extra["over"].append(_crisp(f, head, d, rgb(c("belly", u="#eaf2bd")), rgb(c("skin", "tips", "#ffd79c")), y0, y1))
    r = lambda v: [round(float(x), 5) for x in v]
    f.marks = {"eye": r([0, EYE[1], EYE[2] + 0.05]), "mouth": r(head.onto(np.array([[0, LIP, 0.21]]))[0]), "crown": 0.985, "middle": 0.45, "holds": "pencil", "ends": [END, POINT],
               "blade": {"from": round(POINT - 0.42, 4), "to": POINT, "wide": 0.036, "colours": ["#3a3a44", c("weapon", u="#f58a2e"), "#f7c188"]},
               "lids": [round(float(np.degrees(UP)), 2), round(float(np.degrees(LOW)), 2)],
               "grip": {n: {"f": r(g["f"]), "a": r(g["a"]), "n": r(g["n"]), "palm": r(g["palm"]), "ways": [r(x) for x in g["ways"]]} for n, g in grips.items()}}
    return f


def _along(b, w):
    d = np.array(b.tip) - np.array(b.at)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    d[[b.names.index(n) for n in ("hips", "belly", "chest", "neck", "head")]] *= -1
    return w[:, :len(d)] @ d + [0, 1e-3, 0]


def _belly_of(P, low):
    """How cream a place of the head is: under his lips, as on the page, an arch that reaches from cheek to cheek."""
    phi = around(P)
    edge = np.minimum(lips(phi) - 0.010, LIP + 0.022) - 0.062 * soft(np.abs(phi), 0.60, 1.35)
    return soft(edge - P[:, 1], -0.005, 0.005) * soft(1.75 - np.abs(phi), 0, 0.12)


def _paint(f, head, d, cream, tips, y0, y1):
    second = rgb(f.stuffs["frog"]["second"])

    def go(piece, P, N, Q, c):
        s = piece.stuff
        if s == "frog":
            n = noise(P, 0.13, 21)
            c = mix(c, second, 0.42 * soft(n, 0.15, 0.8) + 0.30 * soft(-N[:, 2], 0.2, 0.9))              # his back is deeper
            c = mix(c, bright(c, 0.9), 0.30 * soft(N[:, 1], 0.45, 1.0))
            if piece.group == "body":
                c = mix(c, cream, 0.85 * soft(N[:, 2] - 0.55 * np.abs(P[:, 0]) / 0.1, 0.25, 0.45) * (P[:, 1] > 0.38) * (P[:, 1] < 0.57) * (np.abs(P[:, 0]) < 0.10))
        elif s == "web":
            c = mix(c, bright(c, 1.0), 0.5 * soft(Q[:, 0], 0.4, 0.8))
        elif s == "eye":
            eye = np.where(P[:, :1] > 0, EYE[None], EYE[None] * [-1, 1, 1])
            v = (P - eye) / EYE_R
            z = np.where(P[:, :1] > 0, eye_frame(1)[2][None], eye_frame(-1)[2][None])
            a = np.degrees(np.arccos(np.clip((v * z).sum(1), -1, 1)))
            c = mix(c, rgb("#e08a28"), soft(a, 56, 84))
            c = mix(c, rgb("#ffe08a"), 0.7 * soft(12 - np.abs(a - 56), 0, 10) * soft(v[:, 1], 0.6, -0.5))
            ray = np.sin(np.arctan2(v[:, 1], v[:, 0] - z[:, 0]) * 19 + 2 * np.sin(a * 0.2))
            c = mix(c, rgb("#c8701c"), 0.30 * soft(ray, 0.2, 1.0) * soft(a, 46, 60))
            c = mix(c, rgb("#5a3a1a"), soft(a, 88, 100))
        elif s == "pupil":
            v = P[:, 1] - EYE[1]
            c = mix(c, rgb("#2f5a52"), 0.55 * soft(-v, 0.015, 0.065))
        elif s == "maw":
            c = shadow(c, 0.75 * soft(Q[:, 0], 0.15, 0.9))
        elif s == "lacquer":
            side = np.floor((Q[:, 1] + np.pi / 6) / (np.pi / 3)).astype(int) % 6
            c = c * np.array([1.0, 0.86, 1.09, 0.93, 1.05, 0.82])[side][:, None]
            c = mix(c, rgb("#c4561a"), 0.45 * soft(np.abs(((Q[:, 1] + np.pi / 6) % (np.pi / 3)) - np.pi / 6), 0.40, 0.50))
            chip = soft(noise(P * [1, 0.45, 1], 0.045, 41), 1.05, 1.2)                                   # old: here and there the wood shows
            c = mix(c, rgb(f.stuffs["cedar"]["colour"]), 0.85 * chip)
            c = shadow(c, 0.25 * soft(noise(P * [1, 0.2, 1], 0.05, 44), 0.5, 1.1))
        elif s == "cuff":
            c = shadow(c, 0.18 * soft(np.sin(np.arctan2(P[:, 0], P[:, 2]) * 24), 0.5, 1))
        elif s == "scarf" and piece.group == "tails":
            k = Q[:, 0]
            for at in (0.80, 0.89):
                c = mix(c, rgb("#ffe3b0"), 0.95 * soft(0.024 - np.abs(k - at), 0, 0.006))
            c = shadow(c, 0.35 * soft(np.sin(Q[:, 1] * 6.28 * 2 + 3 * np.sin(k * 9)), 0.3, 1.0))
        elif s == "scarf":
            c = shadow(c, 0.26 * soft(np.sin(Q[:, 1] * 3 + Q[:, 0] * 2 + 0.7 * np.sin(Q[:, 0] * 5)), 0.35, 1.0))
        return _marks(piece, P, N, Q, c)
    marks = _crisp(f, head, d, cream, tips, y0, y1)

    def _marks(piece, P, N, Q, c):
        return marks(piece, P, c)
    return go


def _crisp(f, head, d, cream, tips, y0, y1):
    """Edges that stay clear, also after the brush went over them."""

    def go(piece, P, c):
        s = piece.stuff
        if s == "frog" and piece.group == "head":
            k = _belly_of(P, True)
            c = mix(c, mix(np.broadcast_to(cream, c.shape), rgb("#cfe39a"), 0.8 * soft(0.665 - P[:, 1], 0.0, 0.05)), k)
        elif s == "frog" and hasattr(piece, "pads"):
            r = 0.0215 if piece.group == "hand" else 0.0285
            for at in piece.pads:
                e = np.linalg.norm((P - at) * ([1, 1, 1] if piece.group == "hand" else [1, 0.7, 1]), axis=1)
                c = mix(c, tips, soft(r + 0.001 - e, -0.002, 0.002))
        elif s == "cedar":                          # the lacquer ends in bows on the cone
            a = np.arctan2(P[:, 0], P[:, 2])
            bow = y1 + 0.006 + 0.030 * np.abs(np.sin((a + np.pi / 6) * 3)) ** 1.4 * 0 + 0.030 * (1 - np.abs(np.cos((a) * 3))) ** 0.9
            k = soft(bow - P[:, 1], -0.0015, 0.0015)
            c = mix(c, rgb(f.stuffs["lacquer"]["colour"]) * 0.94, k)
            c = mix(c, rgb("#fbe3b4"), 0.8 * soft(0.0042 - np.abs(P[:, 1] - bow - 0.004), 0, 0.002))
        return c
    return go

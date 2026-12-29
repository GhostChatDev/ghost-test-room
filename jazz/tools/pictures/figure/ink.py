# The picture: Blender's Cycles says for every point what it is, how it lies and where the light comes; the drawing itself is made here: flat tones, one thin line, white touches.
import math
import os
import tempfile

import bpy
import numpy as np
from mathutils import Matrix, Vector

LIGHT = np.array([0.50, -0.62, 0.78])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
LINE = np.array([38, 22, 44]) / 255.0


def _read(path):
    image = bpy.data.images.load(path, check_existing=False)
    w, h = image.size
    out = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(out)
    bpy.data.images.remove(image)
    return out.reshape(h, w, 4)[::-1].copy()


def _glow(name, wire):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    e, o = t.nodes.new("ShaderNodeEmission"), t.nodes.new("ShaderNodeOutputMaterial")
    t.links.new(e.outputs[0], o.inputs["Surface"])
    wire(t, e)
    return m


def passes(objs, look, at, tall, wide, high, fine=2):
    """What each ray meets: which material, its normal, how far it is, how much light."""
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    c = s.cycles
    c.device, c.samples, c.use_denoising, c.max_bounces, c.use_adaptive_sampling = "CPU", 1, False, 0, False
    c.pixel_filter_type, c.filter_width = "BOX", 0.01
    s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = wide * fine, high * fine, 100
    s.render.film_transparent = True
    s.view_settings.view_transform = "Raw"
    s.render.image_settings.file_format, s.render.image_settings.color_mode, s.render.image_settings.color_depth = "OPEN_EXR", "RGBA", "32"
    eye = bpy.data.objects.get("eye") or bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    if eye.name not in s.collection.objects:
        s.collection.objects.link(eye)
    look, at = Vector(look).normalized(), Vector(at)
    eye.data.type, eye.data.ortho_scale, eye.data.sensor_fit = "ORTHO", tall * max(wide / high, 1.0), "AUTO"
    eye.matrix_world = Matrix.Translation(at + look * 6) @ look.to_track_quat("Z", "Y").to_matrix().to_4x4()
    s.camera = eye
    sun = bpy.data.objects.get("sun") or bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    if sun.name not in s.collection.objects:
        s.collection.objects.link(sun)
    sun.data.energy, sun.data.angle = math.pi, 0.0
    own = {o: list(o.data.materials) for o in objs}
    mats = sorted({m.name for o in objs for m in o.data.materials})
    ids = {}
    for i, name in enumerate(mats):
        ids[name] = _glow("id " + name, lambda t, e, i=i: setattr(e.inputs[0], "default_value", ((i + 1) / 64.0, 0, 0, 1)))

    def normal(t, e):
        g = t.nodes.new("ShaderNodeNewGeometry")
        t.links.new(g.outputs["Normal"], e.inputs[0])

    def place(t, e):
        g = t.nodes.new("ShaderNodeNewGeometry")
        t.links.new(g.outputs["Position"], e.inputs[0])
    white = bpy.data.materials.new("white")
    white.use_nodes = True
    n = white.node_tree
    n.nodes.clear()
    d, o = n.nodes.new("ShaderNodeBsdfDiffuse"), n.nodes.new("ShaderNodeOutputMaterial")
    d.inputs[0].default_value = (1, 1, 1, 1)
    n.links.new(d.outputs[0], o.inputs["Surface"])
    right, up = eye.matrix_world.to_3x3() @ Vector((1, 0, 0)), eye.matrix_world.to_3x3() @ Vector((0, 1, 0))
    lamp = Vector((-0.55 * right.x + 0.75 * up.x + 0.62 * look.x, -0.55 * right.y + 0.75 * up.y + 0.62 * look.y, -0.55 * right.z + 0.75 * up.z + 0.62 * look.z)).normalized()
    sun.matrix_world = lamp.to_track_quat("Z", "Y").to_matrix().to_4x4()
    out = {}
    with tempfile.TemporaryDirectory() as desk:
        for what, m in (("id", None), ("normal", _glow("normal", normal)), ("place", _glow("place", place)), ("light", white)):
            for ob, was in own.items():
                for k, w in enumerate(was):
                    ob.data.materials[k] = ids[w.name] if m is None else m
            s.render.filepath = os.path.join(desk, what + ".exr")
            bpy.ops.render.render(write_still=True)
            out[what] = _read(s.render.filepath)
    for ob, was in own.items():
        for k, w in enumerate(was):
            ob.data.materials[k] = w
    eyeway = np.array(look)
    return {"who": np.where(out["id"][..., 3] > 0.5, np.rint(out["id"][..., 0] * 64).astype(int) - 1, -1), "normal": out["normal"][..., :3], "far": -(out["place"][..., :3] @ eyeway), "light": out["light"][..., 0],
            "place": out["place"][..., :3], "names": mats, "right": np.array(right), "up": np.array(up), "look": eyeway, "lamp": np.array(lamp), "fine": fine, "scale": tall / high}


def _grow(a, r):
    out = a.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r + 0.5:
                out |= np.roll(np.roll(a, dy, 0), dx, 1)
    return out


def _soft(a, r):
    k = np.exp(-(np.arange(-r * 2, r * 2 + 1) / r) ** 2)
    k /= k.sum()
    for axis in (0, 1):
        a = sum(w * np.roll(a, i - 2 * r, axis) for i, w in enumerate(k))
    return a


def draw(g, tones, ground=None, line=1.0):
    """tones: name -> {"base", "shade", "deep", "light"} as 0..1 colours, and what it is: "hair", "skin", "eye", "metal" or cloth."""
    who, fine = g["who"], g["fine"]
    h, w = who.shape
    seen = who >= 0
    names = g["names"]
    n, far = g["normal"], np.where(seen, g["far"], 1e3)
    lit = g["light"]
    facing = (n * g["look"]).sum(-1)
    out = np.zeros((h, w, 3))
    flat = np.zeros((h, w), bool)
    noline = np.zeros((h, w), bool)
    skyward = (n * g["up"]).sum(-1)
    for i, name in enumerate(names):
        on = who == i
        if not on.any():
            continue
        t = tones[name.split(".")[0]]
        kind = t.get("kind", "cloth")
        base, shade, deep, light = (np.array(t[k]) for k in ("base", "shade", "deep", "light"))
        if kind == "face":                                  # a face is lit as if it were round, or the light makes blots on it
            q = g["place"] - np.asarray(t["round"])
            q = q / np.maximum(np.linalg.norm(q, axis=-1, keepdims=True), 1e-6)
            q = q * 0.8 + n * 0.2
            s = q @ g["lamp"]
            under = (q @ g["up"]) < -0.62
            out[on] = np.where(((s > -0.02) & ~under)[..., None], base, shade)[on]
            blush = np.zeros((h, w))
            for m in t["cheeks"]:
                blush = np.maximum(blush, np.exp(-(((g["place"] - np.asarray(m)) / np.array([0.05, 0.017, 0.0085])) ** 2).sum(-1)))
            out[on] = (out + (np.array(t["blush"]) - out) * (0.55 * blush)[..., None])[on]
            continue
        if kind == "eye":
            out[on] = base
            flat |= on
            continue
        edge = {"skin": 0.20, "hair": 0.30, "metal": 0.42}.get(kind, 0.30)
        c = np.where((lit > edge)[..., None], base, shade)
        c = np.where(((lit <= edge) & (skyward < -0.35))[..., None], deep, c)
        if kind != "skin":
            c = np.where((lit > (0.86 if kind != "hair" else 0.9))[..., None], base * 0.45 + light * 0.55, c)
        back = (1 - facing) ** 3 * (n @ g["right"] > 0.2) * (lit <= edge)        # a soft light from behind on the shaded side
        c = c + (light - c) * np.clip(back * 1.1, 0, 0.45)[..., None]
        if kind == "metal":
            band = np.sin((n @ g["up"]) * 9 + 1.0) > 0.72
            c = np.where((band & (lit > 0.1))[..., None], light, c)
        out[on] = c[on]
    # one thin line: where another thing begins, where it jumps back, where it folds sharply
    px = g["scale"] / fine
    edge = np.zeros((h, w), bool)
    crease = np.zeros((h, w), bool)
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        b_who, b_far, b_n = (np.roll(np.roll(a, -dy, 0), -dx, 1) for a in (who, far, n))
        b_flat = np.roll(np.roll(flat, -dy, 0), -dx, 1)
        lean = px / np.maximum(np.minimum(np.abs(facing), 1.0), 0.12)
        jump = np.abs(far - b_far) > 0.007 + 3.0 * lean
        other = (who != b_who) & ~flat & ~b_flat
        edge |= (jump | other) & (seen | (b_who >= 0)) & ~(flat & b_flat)
        crease |= (who == b_who) & seen & ~flat & ((n * b_n).sum(-1) < 0.62) & ~jump
    for a in (edge, crease):
        a[:2] = a[-2:] = False
        a[:, :2] = a[:, -2:] = False
    thick = max(line * fine * 0.5, 0.5)
    ink = _grow(edge | crease, max(int(round(thick)) - 1, 0)) if thick >= 1.5 else edge | crease
    # white touches: right beside the line, where the surface looks to the lamp, in broken strokes
    rim = _grow(edge, int(round(thick + 1.3 * fine))) & ~_grow(edge, int(round(thick)))
    to_lamp = (n @ g["lamp"])
    side = n @ (g["up"] * 0.8 - g["right"] * 0.6)
    p = g["place"]
    broken = np.sin(p @ np.array([31.0, 47.0, 23.0])) + 0.6 * np.sin(p @ np.array([-19.0, 11.0, 41.0]) + 1.7)
    kinds = np.array([{"skin": 0, "eye": 0, "face": 0}.get(tones[m.split(".")[0]].get("kind", "cloth"), 1) for m in names] + [0])
    white = rim & (side > 0.45) & (lit > 0.30) & (broken > 0.0) & (kinds[who] == 1) & seen
    out = np.where(white[..., None], 1.0, out)
    out = np.where((ink & (seen | _grow(seen, 1)))[..., None], LINE, out)
    cover = (seen | ink).astype(float)
    if ground is not None:
        out = np.where(cover[..., None] > 0, out, ground)
        cover = np.ones_like(cover)
    small = lambda a: a.reshape(h // fine, fine, w // fine, fine, -1).mean((1, 3))
    alpha = small(cover[..., None])
    rgb = small(out * cover[..., None]) / np.maximum(alpha, 1e-6)
    return np.concatenate([rgb, alpha], -1)

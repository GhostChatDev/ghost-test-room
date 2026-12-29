# The jobs look, convert and info: what a model is made of, a picture of it from three sides with its net, and any model as .glb.
import bpy
import numpy as np

import desk as d

GROUND = (0.55, 0.57, 0.6)


def pictures_of(material):
    if not material.node_tree:
        return []
    out = []
    for node in material.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image and node.image not in out:
            out.append(node.image)
    return out


def laid(obj):
    """Whether it has a layout for pictures. Some files bring one in which every corner lies on the same spot."""
    layer = obj.data.uv_layers.active
    if not layer:
        return False
    spots = np.empty(len(layer.uv) * 2, np.float32)
    layer.uv.foreach_get("vector", spots)
    return len(spots) > 0 and bool(np.ptp(spots.reshape(-1, 2), axis=0).max() > 1e-6)


def facts():
    objs, scene = d.solids(), bpy.context.scene
    low, high = d.box(d.points(objs))
    rate = scene.render.fps / scene.render.fps_base
    bare = [o.name for o in objs if not laid(o)]
    materials = {s.material for o in objs for s in o.material_slots if s.material}
    seen = {p for m in materials for p in pictures_of(m)}
    return {
        "bodies": sorted(({"name": o.name, "triangles": d.triangles(o), "keys": len(o.data.shape_keys.key_blocks) - 1 if o.data.shape_keys else 0} for o in objs), key=lambda b: -b["triangles"]),
        "materials": [{"name": m.name, "pictures": [f"{p.name} {p.size[0]}x{p.size[1]}" for p in pictures_of(m)]} for m in sorted(materials, key=lambda m: m.name)],
        "side": max([max(p.size) for p in seen], default=0), "picture_mb": round(sum(p.size[0] * p.size[1] * 4 * 4 / 3 for p in seen) / 1e6, 1),
        "draws": sum(max(1, len({p.material_index for p in o.data.polygons})) for o in objs),
        "size": [float(high[0] - low[0]), float(high[2] - low[2]), float(high[1] - low[1])], "ground": float(low[2]), "middle": [float((low[0] + high[0]) / 2), float(-(low[1] + high[1]) / 2)],
        "rigs": [{"name": r.name, "bones": [b.name for b in r.data.bones]} for r in d.rigs()],
        "moves": [{"name": a.name, "seconds": round(float(a.frame_range[1] - a.frame_range[0]) / rate, 2)} for a in d.moves().values()], "bare": bare,
    }


def net():
    """A material that draws the edges of the triangles."""
    m = bpy.data.materials.new("ours")
    if not m.node_tree:
        m.use_nodes = True
    tree = m.node_tree
    nodes, links = tree.nodes, tree.links
    nodes.clear()
    wire, mix, dark, light, out = (nodes.new(n) for n in ("ShaderNodeWireframe", "ShaderNodeMixShader", "ShaderNodeEmission", "ShaderNodeEmission", "ShaderNodeOutputMaterial"))
    wire.use_pixel_size = True
    wire.inputs[0].default_value = 1.1
    light.inputs[0].default_value, dark.inputs[0].default_value = (0.8, 0.82, 0.85, 1), (0.02, 0.05, 0.12, 1)
    links.new(wire.outputs[0], mix.inputs[0]); links.new(light.outputs[0], mix.inputs[1]); links.new(dark.outputs[0], mix.inputs[2]); links.new(mix.outputs[0], out.inputs[0])
    return m


def portrait(desk, cell=480, views=(("quarter", False), ("side", False), ("back", False), ("quarter", True)), across=2):
    spots = d.points(d.solids())
    eye = d.camera(cell, cell, 16)
    d.shine()
    layer, cells = bpy.context.view_layer, []
    for side, wire in views:
        layer.material_override = net() if wire else None
        d.aim(eye, *d.SIDES[side])
        d.frame(eye, spots, 1.12)
        cells.append(d.on(d.shot(desk), GROUND))
    layer.material_override = None
    return np.concatenate([np.concatenate(cells[i:i + across], 1) for i in range(0, len(cells), across)], 0)


def tall(height):
    """Makes the model so many metres high, with its feet where they were."""
    low, high = d.box(d.points(d.solids()))
    f = height / max(float(high[2] - low[2]), 1e-6)
    roots = [o for o in bpy.context.scene.objects if not o.parent]
    if d.rigs() or bpy.data.actions:                              # bones and moves keep their numbers; one node above them makes it large
        up = bpy.data.objects.new("Size", None)
        bpy.context.scene.collection.objects.link(up)
        for o in roots:
            o.parent = up
        up.scale = (f, f, f)
    else:
        for o in roots:
            o.location, o.scale = o.location * f, o.scale * f
    bpy.context.view_layer.update()
    return f


def run(job):
    if job["do"] == "info":
        return {"version": bpy.app.version_string}
    notes = []
    d.open_model(job["path"], job["roots"], notes)
    value = {"notes": notes}
    if job["do"] == "convert":
        if job.get("height"):
            value["grown"] = tall(job["height"])
        if job.get("texture"):
            d.shrink(job["texture"])                              # before the facts: they tell what is in the new file
        value |= facts()
        d.save(job["to"])
        return value
    value |= facts()
    if job.get("move"):
        name, first, last = d.play(job["move"])
        bpy.context.scene.frame_set(round((first + last) / 2))
        value["posed"] = name
    d.write_png(job["picture"], portrait(job["desk"]))
    return value

# The job lighten: the same model with fewer triangles, one to see from near and one from far, and how much of the outline that costs.
import math

import bmesh
import bpy
import numpy as np

import desk as d
import looks

LEAST = 12                    # triangles that a body keeps, however light the whole becomes
SEEN = 0.1                    # so much of its outline may be off in the one for far away


def join_seams(mesh, size):
    """A game model has every corner once for each face that is hard or cut there. Left so, it would tear open along these cuts."""
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.remove_doubles(work, verts=work.verts, dist=size * 1e-5)
    work.to_mesh(mesh)
    work.free()


def divide(groups, wanted):
    """How many triangles each body gets: a large plain one may keep more of its few than a chain of many small links."""
    many = [d.triangles(g[0]) for g in groups]
    weight = [math.sqrt(sum(p.area for p in g[0].data.polygons) * np.prod(np.abs(g[0].matrix_world.to_scale())) ** (2 / 3) * n) + 1e-9 for g, n in zip(groups, many)]
    out, left = {}, wanted
    while len(out) < len(groups):
        rest = [i for i in range(len(groups)) if i not in out]
        each = max(0, left) / sum(weight[i] * len(groups[i]) for i in rest)
        full = [i for i in rest if weight[i] * each >= many[i]] or rest
        for i in full:
            out[i] = min(many[i], max(LEAST, round(weight[i] * each)))
            left -= out[i] * len(groups[i])
    return [out[i] for i in range(len(groups))]


def lighter(group, wanted, roundness):
    """New mesh for all bodies that have this one."""
    obj = group[0]
    many = d.triangles(obj)
    if wanted >= many:
        return
    for one in group:
        kept = [m for m in one.modifiers if m.type == "ARMATURE"]
        for m in [m for m in one.modifiers if m not in kept]:
            one.modifiers.remove(m)
    shown = [(m, m.show_render, m.show_viewport) for m in obj.modifiers]
    for m, _, _ in shown:
        m.show_viewport = m.show_render = False                      # thin out the body as it was built, not as it stands
    cut = obj.modifiers.new("ours", "DECIMATE")
    cut.ratio, cut.use_collapse_triangulate = wanted / many, True
    graph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
    obj.modifiers.remove(cut)
    for m, a, b in shown:
        m.show_render, m.show_viewport = a, b
    mesh.validate()
    mesh.name = obj.data.name
    names = [g.name for g in obj.vertex_groups]
    for one in group:
        one.data = mesh
        if not one.vertex_groups:
            for name in names:
                one.vertex_groups.new(name=name)
    round_off(mesh, roundness)


def round_off(mesh, roundness):
    if hasattr(mesh, "attributes") and "custom_normal" in mesh.attributes:
        mesh.attributes.remove(mesh.attributes["custom_normal"])
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(roundness))


def apply_all(objs):
    """Subdivision, mirror and the like become real triangles; the bones stay."""
    graph = bpy.context.evaluated_depsgraph_get()
    for obj in objs:
        extra = [m for m in obj.modifiers if m.type != "ARMATURE"]
        if not extra or obj.data.shape_keys:
            continue
        rest = [m for m in obj.modifiers if m.type == "ARMATURE"]
        for m in rest:
            m.show_viewport = False
        graph.update()
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
        for m in extra:
            obj.modifiers.remove(m)
        for m in rest:
            m.show_viewport = True
        obj.data = mesh


def outlines(desk, spots):
    """The shape against the sky from the front and from the side: 1 where the body is."""
    eye = bpy.context.scene.camera
    out = []
    for side in ("front", "side"):
        d.aim(eye, *d.SIDES[side])
        d.frame(eye, spots, 1.05)
        out.append(d.shot(desk)[..., 3] > 0.5)
    return out


def missed(old, new):
    """Which part of the outline is another one now, from the side where it is worst."""
    return max(float(np.logical_xor(a, b).sum() / max(1, a.sum())) for a, b in zip(old, new))


def run(job):
    notes = []
    d.open_model(job["path"], job["roots"], notes, merge=True)
    objs = d.solids()
    apply_all(objs)
    groups = d.one_per_mesh(objs)
    spots = d.points(objs)
    size = float(np.linalg.norm(spots.max(0) - spots.min(0)))
    faces = [g for g in groups if g[0].data.shape_keys]
    if faces:
        notes.append(f"{', '.join(g[0].name for g in faces)} can change its face (shape keys): the near one keeps it as it was, the far one stands still")
    for g in groups:
        if g not in faces:
            join_seams(g[0].data, size)
    eye = d.camera(256, 256, 4)
    d.shine()
    before = sum(d.triangles(o) for o in objs)
    shape = outlines(job["desk"], spots)
    value = {"before": before, "made": [], "notes": notes}
    cells, views = [], (("quarter", False), ("quarter", True))

    def picture():
        cells.append(looks.portrait(job["desk"], 400, views, 1))
        bpy.context.scene.camera = eye
        r = bpy.context.scene.render
        r.resolution_x = r.resolution_y = 256
        bpy.context.scene.cycles.samples = 4
    picture()
    for wanted, to in job["steps"]:
        far = to == job["steps"][-1][1] and len(job["steps"]) > 1
        if far:
            for g in faces:
                for o in g:
                    o.shape_key_clear()
        still = sum(d.triangles(o) for g in faces for o in g) if not far else 0
        free = [g for g in d.one_per_mesh(objs) if not g[0].data.shape_keys]
        now, was = sum(d.triangles(o) for o in objs), [g[0].data for g in free]
        while True:
            for g, n in zip(free, divide(free, wanted - still) if free else []):
                lighter(g, n, job["round"])
            bpy.context.view_layer.update()
            if not (far and job["mend"]) or wanted * 1.5 >= now or missed(shape, outlines(job["desk"], spots)) <= SEEN:
                break
            wanted = round(wanted * 1.5)                             # nobody said how many: as few as its shape bears
            for g, mesh in zip(free, was):
                for o in g:
                    o.data = mesh
        off = missed(shape, outlines(job["desk"], spots))
        picture()
        made = {"to": to, "triangles": sum(d.triangles(o) for o in objs), "off": off, "draws": looks.facts()["draws"]}
        if job.get("texture"):
            d.shrink(job["texture"] // 4 if far else job["texture"])
        d.save(to)
        value["made"].append(made)
    d.write_png(job["picture"], np.concatenate(cells, 1))
    return value

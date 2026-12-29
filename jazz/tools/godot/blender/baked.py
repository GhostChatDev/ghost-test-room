# The job bake: shade in the corners of a model, as colours of its points or as a picture, and the relief of a fine model as a picture on a light one.
import bpy
import numpy as np

import desk as d
import looks

NAME = "Shade"


def body_of(material):
    """The node that says what the surface is like."""
    return next((n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if material.node_tree else None


def own_material(obj):
    if not any(s.material for s in obj.material_slots):
        m = bpy.data.materials.new(f"{obj.name}")
        if not m.node_tree:
            m.use_nodes = True
        obj.data.materials.clear()
        obj.data.materials.append(m)


def twice(obj, grid=256):
    """How much of its UV picture is used by more than one place: 0 is good. Also counts what lies outside of the picture."""
    layer = obj.data.uv_layers.active
    if not layer:
        return 1.0
    obj.data.calc_loop_triangles()
    uv = np.empty(len(layer.uv) * 2, np.float32)
    layer.uv.foreach_get("vector", uv)
    loops = np.empty(len(obj.data.loop_triangles) * 3, np.int32)
    obj.data.loop_triangles.foreach_get("loops", loops)
    corners = uv.reshape(-1, 2)[loops].reshape(-1, 3, 2)
    if corners.min() < -0.01 or corners.max() > 1.01:
        return 1.0
    many = np.zeros((grid, grid), np.int32)
    for a, b, c in corners * grid:
        low, high = np.floor(np.minimum(np.minimum(a, b), c)).astype(int), np.ceil(np.maximum(np.maximum(a, b), c)).astype(int)
        x, y = np.meshgrid(np.arange(low[0], min(high[0], grid)) + 0.5, np.arange(low[1], min(high[1], grid)) + 0.5)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if x.size == 0 or abs(area) < 1e-9:
            continue
        u = ((b[0] - x) * (c[1] - y) - (b[1] - y) * (c[0] - x)) / area
        v = ((c[0] - x) * (a[1] - y) - (c[1] - y) * (a[0] - x)) / area
        many[low[1]:low[1] + x.shape[0], low[0]:low[0] + x.shape[1]] += (u > 0.02) & (v > 0.02) & (1 - u - v > 0.02)
    return float((many > 1).sum() / (many > 0).sum()) if many.any() else 1.0


def lay_out(objs):
    """One picture for all these bodies: every face gets its own place in it."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")


def ready(objs, notes):
    for o in objs:
        own_material(o)
    bad = [o for o in objs if twice(o) > 0.03]
    if not bad:
        return
    painted = [o.name for o in objs if any(looks.pictures_of(s.material) for s in o.material_slots if s.material)]
    if painted:
        raise d.No(f"The pictures of {', '.join(o.name for o in bad[:4])} are used in more than one place of the body (tiles or a mirror), so a baked picture does not fit on it. what=corners works with every model.")
    lay_out(objs)
    notes.append("the model got a new layout for its picture (UV)")


def world(size):
    scene = bpy.context.scene
    d.camera(64, 64)                                                 # also: Cycles on the processor
    if not scene.world:
        scene.world = bpy.data.worlds.new("ours")
    scene.world.light_settings.distance = size * 0.2                 # a corner is dark from this far


def one(obj, others=()):
    bpy.ops.object.select_all(action="DESELECT")
    for o in (*others, obj):
        o.select_set(True)
    bpy.context.view_layer.objects.active = obj


def corners(objs, strength):
    """Every point of the model gets a grey: no picture and no layout is needed, and it costs the graphics card nothing."""
    bpy.context.scene.cycles.samples = 96
    for group in d.one_per_mesh(objs):
        obj, mesh = group[0], group[0].data
        old = mesh.color_attributes.active_color
        before = None
        if old:
            before = np.empty(len(old.data) * 4, np.float32)
            old.data.foreach_get("color", before)
        same = old and old.domain == "POINT"
        layer = mesh.color_attributes.new(name=NAME, type="BYTE_COLOR", domain="POINT")
        mesh.color_attributes.active_color = layer
        mesh.color_attributes.render_color_index = list(mesh.color_attributes).index(layer)
        one(obj)
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
        layer = mesh.color_attributes[NAME]
        shade = np.empty(len(layer.data) * 4, np.float32)
        layer.data.foreach_get("color", shade)
        shade = shade.reshape(-1, 4)
        shade[:, :3] = 1 - strength * (1 - np.clip(shade[:, :3], 0, 1))
        shade[:, 3] = 1
        if same:
            shade *= before.reshape(-1, 4)
        layer.data.foreach_set("color", shade.ravel())
        for other in [a.name for a in mesh.color_attributes if a.name != NAME]:
            mesh.color_attributes.remove(mesh.color_attributes[other])


def joined(objs):
    """A copy of all bodies as one, as they stand now."""
    graph, copies = bpy.context.evaluated_depsgraph_get(), []
    for o in objs:
        copy = bpy.data.objects.new("ours", bpy.data.meshes.new_from_object(o.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph))
        copy.matrix_world = o.matrix_world
        copy.data.uv_layers.active.name = "UVMap"
        bpy.context.scene.collection.objects.link(copy)
        copies.append(copy)
    one(copies[0], copies[1:])
    if len(copies) > 1:
        bpy.ops.object.join()
    return copies[0]


def soften(image):
    """Few rays leave grain; shade is soft anyway."""
    wide, high = image.size
    all_ = np.empty(wide * high * 4, np.float32)
    image.pixels.foreach_get(all_)
    p = all_.reshape(high, wide, 4)
    p[:, :, :3] = sum(np.roll(p[:, :, :3], (y, x), (0, 1)) for y in (-1, 0, 1) for x in (-1, 0, 1)) / 9
    image.pixels.foreach_set(all_)


def picture(kind, objs, fine, size, reach):
    """Bakes one picture for each material. Gives them by the name of the material."""
    base = (0.5, 0.5, 1, 1) if kind == "NORMAL" else (1, 1, 1, 1)
    made = {}
    for m in {s.material for o in objs for s in o.material_slots if s.material}:
        image = bpy.data.images.new(f"{m.name}_{'relief' if kind == 'NORMAL' else 'shade'}", size, size)
        image.colorspace_settings.name = "Non-Color"
        image.generated_color = base
        node = m.node_tree.nodes.new("ShaderNodeTexImage")
        node.image, node.location = image, (-700, -500)
        m.node_tree.nodes.active = node
        made[m] = node
    bpy.context.scene.cycles.samples = 4 if kind == "NORMAL" else 24
    whole = joined(objs)                                              # one bake for all bodies: each one more costs seconds
    for o in objs:
        o.hide_render = True
    one(whole, fine)
    bpy.ops.object.bake(type=kind, use_selected_to_active=bool(fine), cage_extrusion=reach, max_ray_distance=reach * 2.5 if fine else 0, margin=max(4, size // 128), use_clear=False, normal_space="TANGENT")
    bpy.data.objects.remove(whole)
    for o in objs:
        o.hide_render = False
    for node in made.values():
        if kind == "AO":
            soften(node.image)
        node.image.pack()
    return made


def wear(made, kind):
    """Puts the baked pictures on, where the exporter for games finds them."""
    for m, node in made.items():
        tree, body = m.node_tree, body_of(m)
        if not body:
            raise d.No(f"The material {m.name} is not of the plain kind (Principled BSDF).")
        if kind == "NORMAL":
            turn = tree.nodes.new("ShaderNodeNormalMap")
            tree.links.new(node.outputs[0], turn.inputs["Color"])
            tree.links.new(turn.outputs[0], body.inputs["Normal"])
            continue
        name = "glTF Material Output"
        kit = bpy.data.node_groups.get(name) or bpy.data.node_groups.new(name, "ShaderNodeTree")
        if "Occlusion" not in [i.name for i in kit.interface.items_tree]:
            kit.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        out = next((n for n in tree.nodes if n.type == "GROUP" and n.node_tree == kit), None) or tree.nodes.new("ShaderNodeGroup")
        out.node_tree = kit
        tree.links.new(node.outputs[0], out.inputs["Occlusion"])


def see_through(node):
    if node.type != "TEX_IMAGE" or not node.image or not node.outputs["Alpha"].links or node.image.channels < 4:
        return False
    all_ = np.empty(len(node.image.pixels), np.float32)
    node.image.pixels.foreach_get(all_)
    return bool(all_[3::4].min() < 0.98)


def run(job):
    notes = []
    d.open_model(job["path"], job["roots"], notes)
    objs, what = d.solids(), job["what"]
    spots = d.points(objs)
    size = float(np.linalg.norm(spots.max(0) - spots.min(0)))
    reach = job.get("reach") or size * 0.01
    fine = []
    if what == "corners":
        world(size)
        corners(objs, job["strength"])
    else:
        ready(objs, notes)
        if job.get("fine"):
            d.open_model(job["fine"], job["roots"], notes, beside=True)
            fine = [o for o in d.solids() if o not in objs]
            other = d.points(fine)
            off = float(np.abs(np.concatenate([other.min(0) - spots.min(0), other.max(0) - spots.max(0)])).max())
            if off > size * 0.1:
                raise d.No(f"The two models do not lie on each other: their borders are up to {off:.2f} m apart.")
        world(size)
        kinds = {"shade": ["AO"], "relief": ["NORMAL"], "both": ["NORMAL", "AO"]}[what]
        for kind in kinds:
            wear(picture(kind, objs, fine, job["texture"] // (1 if kind == "NORMAL" else 2), reach), kind)
        for f in fine:
            bpy.data.objects.remove(f)
        for o in [o for o in bpy.context.scene.objects if o.type == "ARMATURE" and fine and not any(c in objs for c in o.children_recursive)]:
            bpy.data.objects.remove(o)
    clear = any(see_through(n) for m in bpy.data.materials if m.node_tree for n in m.node_tree.nodes)
    if what == "corners":
        d.save(job["to"], 0, "ACTIVE")
    else:
        d.save(job["to"], 0, "MATERIAL", "AUTO" if clear else "JPEG")          # a third of the size of a PNG, but it can not be see-through
    d.open_model(job["path"], job["roots"], [])
    before = looks.portrait(job["desk"], 480, (("quarter", False),), 1)
    d.open_model(job["to"], job["roots"], [])
    d.write_png(job["picture"], np.concatenate([before, worn(job["desk"], what)], 1))
    return {"notes": notes} | looks.facts()


def worn(desk, what):
    """The new file as a game shows it: there, shade in the corners is a factor on the colour; Cycles leaves it out by itself."""
    for m in bpy.data.materials:
        body = body_of(m)
        if not body or what == "relief":
            continue
        tree, colour = m.node_tree, body.inputs["Base Color"]
        mix = tree.nodes.new("ShaderNodeVectorMath")
        mix.operation = "MULTIPLY"
        if colour.links:
            tree.links.new(colour.links[0].from_socket, mix.inputs[0])
        else:
            mix.inputs[0].default_value = colour.default_value[:3]
        if what == "corners":
            grey = tree.nodes.new("ShaderNodeVertexColor")
        else:
            out = next((n for n in tree.nodes if n.type == "GROUP" and "Occlusion" in n.inputs and n.inputs["Occlusion"].links), None)
            if not out:
                continue
            grey = out.inputs["Occlusion"].links[0].from_node
        tree.links.new(grey.outputs[0], mix.inputs[1])
        tree.links.new(mix.outputs[0], colour)
    return looks.portrait(desk, 480, (("quarter", False),), 1)

# What the Blender jobs share: open a model safely, measure it, set up a camera and light, take a picture, write a .glb and a .png.
# Pictures come from Cycles on the processor: the other two engines of Blender end the whole program where there is no graphics card.
import math
import os
import struct
import zlib

import bpy
import numpy as np
from mathutils import Matrix, Vector


class No(Exception):
    """The job can not be done; the text says why, in plain words."""


def within(path, roots):
    full = os.path.realpath(path)
    return any(full == r or full.startswith(r.rstrip(os.sep) + os.sep) for r in map(os.path.realpath, roots))


def open_model(path, roots, notes, merge=False, beside=False):
    """Empties Blender and opens one file. Scripts inside of a .blend are never run; files outside of `roots` are not taken in."""
    end = os.path.splitext(path)[1].lower()
    if beside and end == ".blend":
        raise No("A .blend can not be laid beside another model. Make a .glb of it first (op convert).")
    if not beside:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    try:
        if end == ".blend":
            bpy.ops.wm.open_mainfile(filepath=path, load_ui=False, use_scripts=False)
        elif end in (".glb", ".gltf"):
            bpy.ops.import_scene.gltf(filepath=path, merge_vertices=merge, disable_bone_shape=True, guess_original_bind_pose=False)
        elif end == ".fbx":
            (bpy.ops.wm.fbx_import if hasattr(bpy.types, "WM_OT_fbx_import") else bpy.ops.import_scene.fbx)(filepath=path)
        elif end in (".obj", ".stl", ".ply"):
            {".obj": bpy.ops.wm.obj_import, ".stl": bpy.ops.wm.stl_import, ".ply": bpy.ops.wm.ply_import}[end](filepath=path)
        else:
            raise No(f"{end} is no model that this job opens.")
    except RuntimeError as error:
        raise No(f"Blender can not open {os.path.basename(path)}: {str(error).strip().splitlines()[-1]}")
    far = [lib.filepath for lib in bpy.data.libraries if not within(bpy.path.abspath(lib.filepath), roots)]
    if far:
        raise No(f"It takes parts out of {', '.join(far)}, which is not in the project.")
    for image in list(bpy.data.images):
        if image.source != "FILE" or image.packed_file:
            continue
        at = bpy.path.abspath(image.filepath, library=image.library)
        if not within(at, roots):
            notes.append(f"the picture {image.filepath} lies outside of the project and was left out")
            bpy.data.images.remove(image)
        elif not os.path.exists(at):
            notes.append(f"the picture {os.path.basename(at)} is NOT THERE")
    if not solids():
        raise No("There is no body with faces in it.")


def solids():
    """The bodies that would be seen, without helpers."""
    scene = bpy.context.scene
    return [o for o in scene.objects if o.type == "MESH" and not o.hide_render and len(o.data.polygons) and not any(c.name.startswith("glTF_not_exported") for c in o.users_collection)]


def rigs():
    return [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]


def triangles(obj):
    solid = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = solid.to_mesh()
    mesh.calc_loop_triangles()
    many = len(mesh.loop_triangles)
    solid.to_mesh_clear()
    return many


def points(objs):
    """All corners as they stand now, in the world."""
    graph, out = bpy.context.evaluated_depsgraph_get(), []
    for obj in objs:
        solid = obj.evaluated_get(graph)
        mesh = solid.to_mesh()
        spot = np.empty(len(mesh.vertices) * 3, np.float32)
        mesh.vertices.foreach_get("co", spot)
        m = np.array(solid.matrix_world)
        out.append(spot.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3])
        solid.to_mesh_clear()
    return np.concatenate(out)


def box(spots):
    return spots.min(0), spots.max(0)


def moves():
    return {a.name: a for a in bpy.data.actions}


def play(name):
    """Puts one move on whatever it belongs to. Gives its first and last frame, or says which there are."""
    all_ = moves()
    if name not in all_:
        near = [n for n in all_ if name.lower() in n.lower()]
        if len(near) != 1:
            raise No(f'There is no move "{name}". There is: {", ".join(all_) or "none"}.')
        name = near[0]
    action = all_[name]
    for obj in bpy.context.scene.objects:
        if obj.animation_data is None and obj.type != "ARMATURE":
            continue
        data = obj.animation_data or obj.animation_data_create()
        for track in list(data.nla_tracks):
            data.nla_tracks.remove(track)
        data.action = action
        slots = [s for s in getattr(data, "action_suitable_slots", [])]
        if slots:
            data.action_slot = next((s for s in slots if s.name_display == obj.name), slots[0])
        elif obj.type != "ARMATURE":
            data.action = None
    first, last = action.frame_range
    return name, first, last


def one_per_mesh(objs):
    """Bodies that share a mesh are worked on once."""
    seen = {}
    for o in objs:
        seen.setdefault(o.data.name, []).append(o)
    return list(seen.values())


# --- pictures -----------------------------------------------------------------------------------------------------------------------

def shine(strength=1.0):
    """Light that goes with the camera: a warm one from the upper left, a weak cool one from the right, and a little from everywhere."""
    scene = bpy.context.scene
    for light in [o for o in scene.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(light)
    for turn, power, colour in (((-50, -35, 0), 3.0, (1, 0.96, 0.9)), ((-20, 60, 0), 0.8, (0.8, 0.88, 1))):
        light = bpy.data.lights.new("ours", "SUN")
        light.energy, light.color, light.angle = power * strength, colour, 0.15
        obj = bpy.data.objects.new("ours", light)
        obj.rotation_euler = [math.radians(a) for a in turn]
        scene.collection.objects.link(obj)
        obj.parent = scene.camera
    world = bpy.data.worlds.new("ours")
    scene.world = world
    if not world.node_tree:
        world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.8, 0.9, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.45 * strength


def camera(wide, high, samples=12):
    scene = bpy.context.scene
    eye = bpy.data.objects.new("ours", bpy.data.cameras.new("ours"))
    scene.collection.objects.link(eye)
    scene.camera = eye
    eye.data.type = "ORTHO"
    r = scene.render
    r.engine = "CYCLES"
    r.resolution_x, r.resolution_y, r.resolution_percentage = wide, high, 100
    r.film_transparent, r.use_persistent_data = True, True
    r.use_compositing = r.use_sequencer = False
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 3
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    return eye


SIDES = {"front": (0, 0), "side": (90, 0), "back": (180, 0), "quarter": (35, 20), "high": (0, 45), "top": (0, 89.9)}


def aim(eye, turn, tilt):
    """Looks at the middle from `turn` degrees round the body (0: into its face) and `tilt` degrees above. Gives the way of the picture: right, up, forward."""
    a, b = math.radians(turn), math.radians(tilt)
    back = Vector((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b)))         # a model of a game looks along -Y in Blender
    right = Vector((math.cos(a), math.sin(a), 0))
    up = back.cross(right)
    eye.matrix_world = Matrix((right, up, back)).transposed().to_4x4()
    return np.array(right), np.array(up), np.array(back)


def frame(eye, spots, air=1.06):
    """Moves the camera so that all these spots fit."""
    m = np.array(eye.matrix_world)[:3, :3]
    seen = spots @ m
    low, high = seen.min(0), seen.max(0)
    r = bpy.context.scene.render
    middle = (low + high) / 2
    deep = max(high[2] - low[2], 0.001)
    eye.location = Vector(m @ np.array((middle[0], middle[1], high[2] + deep + 1)))
    eye.data.clip_start, eye.data.clip_end = 0.01, deep * 3 + 5
    across, tall = high[0] - low[0], high[1] - low[1]
    eye.data.ortho_scale = max(across, tall * r.resolution_x / r.resolution_y, 1e-4) * air if r.resolution_x >= r.resolution_y else max(tall, across * r.resolution_y / r.resolution_x, 1e-4) * air


def shot(desk):
    """The picture as rows from the top, floats 0 to 1, with alpha."""
    scene = bpy.context.scene
    path = os.path.join(desk, "shot.png")
    s = scene.render.image_settings
    s.file_format, s.color_mode, s.color_depth = "PNG", "RGBA", "8"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return read_png(path)


def read_png(path):
    image = bpy.data.images.load(path, check_existing=False)
    image.colorspace_settings.name = "Non-Color"
    wide, high = image.size
    out = np.empty(wide * high * 4, np.float32)
    image.pixels.foreach_get(out)
    bpy.data.images.remove(image)
    return out.reshape(high, wide, 4)[::-1]


def on(picture, colour):
    """Laid over one colour."""
    a = picture[..., 3:]
    return np.concatenate([picture[..., :3] * a + np.array(colour, np.float32) * (1 - a), np.ones_like(a)], -1)


def write_png(path, picture):
    data = (np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8)
    high, wide = data.shape[:2]
    rows = np.zeros((high, wide * 4 + 1), np.uint8)
    rows[:, 1:] = data.reshape(high, -1)

    def part(name, body):
        return struct.pack(">I", len(body)) + name + body + struct.pack(">I", zlib.crc32(name + body))
    with open(path, "wb") as file:
        file.write(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", wide, high, 8, 6, 0, 0, 0)) + part(b"IDAT", zlib.compress(rows.tobytes(), 9)) + part(b"IEND", b""))


# --- files --------------------------------------------------------------------------------------------------------------------------

def shrink(most):
    """No picture of the model stays larger than this."""
    many = 0
    for image in bpy.data.images:
        wide, high = image.size
        if image.users and max(wide, high) > most:
            f = most / max(wide, high)
            image.scale(max(1, round(wide * f)), max(1, round(high * f)))
            image.pack()
            many += 1
    return many


def save(path, texture=0, colours="MATERIAL", pictures="AUTO"):
    """The whole scene as a .glb without lights and cameras of ours. Written beside its place first."""
    if texture:
        shrink(texture)
    scene = bpy.context.scene
    own = [o for o in scene.objects if o.type in ("LIGHT", "CAMERA") and o.name.startswith("ours")]
    for obj in own:
        scene.collection.objects.unlink(obj)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    beside = f"{path[:-4]}.new.glb"
    try:
        plain = not any(o.data.shape_keys for o in solids())
        bpy.ops.export_scene.gltf(filepath=beside, export_format="GLB", export_apply=plain, use_renderable=True, export_vertex_color=colours, export_image_format=pictures, export_jpeg_quality=90, export_image_quality=90, export_yup=True)
        os.replace(beside, path)
    finally:
        for obj in own:
            scene.collection.objects.link(obj)
        if os.path.exists(beside):
            os.remove(beside)

# A model from a recipe: round and moving things, which the sprite kit's straight recipes can not say. The words of a recipe: THINGS.md.
# x: ahead (to the right in the picture), y: away from us, z: up. 1 = one body height of the hero; it stands on z 0. The same recipe gives the same model.
import json
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import desk
import pixels
from desk import No

SHAPES = {
    "box": {"size"}, "ball": {"size"}, "tube": {"size", "top"}, "cone": {"size"}, "ring": {"size", "thick"},
    "turned": {"profile"}, "plate": {"outline", "deep"}, "pipe": {"path", "thick"},
}
PART = {"shape", "at", "turn", "colour", "round", "smooth", "bone", "cut", "mirror", "repeat", "name"}
MOST = {"parts": 160, "copies": 48, "points": 400, "bones": 40, "moves": 60, "colours": 32}
FPS = 30


def number(v, what, low=-20.0, high=20.0):
    if isinstance(v, bool) or not isinstance(v, (int, float)) or not low <= v <= high:
        raise No(f"{what} is a number from {low:g} to {high:g}, not {json.dumps(v)}.")
    return float(v)


def row(v, n, what, low=-20.0, high=20.0):
    if not isinstance(v, list) or len(v) != n:
        raise No(f"{what} is {n} numbers in [ ], not {json.dumps(v)}.")
    return [number(x, what, low, high) for x in v]


def read(recipe):
    """Says in plain words what is wrong, before anything is built."""
    if not isinstance(recipe, dict) or not isinstance(recipe.get("parts"), list) or not recipe["parts"]:
        raise No('A recipe is {"name": ..., "colours": {...}, "parts": [...]} with one part at least.')
    odd = set(recipe) - {"name", "says", "colours", "parts", "bones", "moves", "use", "metres", "view", "tilt", "px"}
    if odd:
        raise No(f"A recipe knows no {', '.join(sorted(odd))}.")
    for key in ("parts", "bones", "moves", "colours"):
        if len(recipe.get(key, [])) > MOST[key]:
            raise No(f"{len(recipe[key])} {key}; {MOST[key]} at most.")
    colours = recipe.get("colours", {})
    for name, c in colours.items():
        if not (isinstance(c, str) and len(c) == 7 and c[0] == "#" and all(x in "0123456789abcdefABCDEF" for x in c[1:])):
            raise No(f'The colour "{name}" is written like "#c8402f", not {json.dumps(c)}.')
    bones = recipe.get("bones", {})
    for name, b in bones.items():
        row(b.get("at"), 3, f'"at" of the bone "{name}"')
        if b.get("of") and b["of"] not in bones:
            raise No(f'The bone "{name}" hangs on "{b["of"]}", which is no bone.')
    for i, p in enumerate(recipe["parts"]):
        who = f'Part {i + 1}{" (" + str(p["name"]) + ")" if isinstance(p, dict) and p.get("name") else ""}'
        if not isinstance(p, dict) or p.get("shape") not in SHAPES:
            raise No(f"{who}: the shapes are {', '.join(SHAPES)}.")
        odd = set(p) - PART - SHAPES[p["shape"]]
        if odd:
            raise No(f"{who}: a {p['shape']} knows no {', '.join(sorted(odd))}. It knows {', '.join(sorted(PART | SHAPES[p['shape']]))}.")
        if not p.get("cut") and p.get("colour") not in colours:
            raise No(f'{who}: its colour {json.dumps(p.get("colour"))} is not among the colours: {", ".join(colours) or "none"}.')
        if p.get("bone") and p["bone"] not in bones:
            raise No(f'{who}: "{p["bone"]}" is no bone of this recipe.')
        row(p.get("at", [0, 0, 0]), 3, f"{who}: at")
        row(p.get("turn", [0, 0, 0]), 3, f"{who}: turn", -360, 360)
        if "size" in SHAPES[p["shape"]]:
            row(p.get("size"), 3, f"{who}: size", 0.004, 20)
        for key, least in (("profile", 2), ("outline", 3), ("path", 2)):
            if key in SHAPES[p["shape"]]:
                v = p.get(key)
                if not isinstance(v, list) or not least <= len(v) <= MOST["points"]:
                    raise No(f"{who}: {key} needs {least} to {MOST['points']} points.")
                for q in v:
                    row(q, 3 if key == "path" else 2, f"{who}: a point of {key}")
        for key in ("deep", "thick"):
            if key in SHAPES[p["shape"]]:
                number(p.get(key), f"{who}: {key}", 0.004, 10)
        if p.get("repeat"):
            number(p["repeat"].get("count"), f"{who}: count", 2, MOST["copies"])
    for name, m in recipe.get("moves", {}).items():
        number(m.get("seconds"), f'"seconds" of the move "{name}"', 0.1, 10)
        for bone, keys in m.get("keys", {}).items():
            if bone not in bones:
                raise No(f'The move "{name}" moves "{bone}", which is no bone.')
            for k in keys:
                number(k.get("at"), f'{name}, {bone}: "at" of a key', 0, 1)


def body_of(p):
    """One part round its own middle, as a mesh of its own."""
    m = bmesh.new()
    kind, size = p["shape"], p.get("size", [1, 1, 1])
    if kind == "box":
        bmesh.ops.create_cube(m, size=1.0)
    elif kind == "ball":
        bmesh.ops.create_uvsphere(m, u_segments=24, v_segments=14, radius=0.5)
    elif kind in ("tube", "cone"):
        bmesh.ops.create_cone(m, cap_ends=True, segments=24, radius1=0.5, radius2=0.0 if kind == "cone" else 0.5 * number(p.get("top", 1.0), "top", 0, 4), depth=1.0)
    elif kind == "ring":                                       # lies flat, like a wheel on the ground; turn [90, 0, 0] stands it up
        thick = number(p["thick"], "thick", 0.004, 10)
        big = [[m.verts.new(((0.5 * size[0] - thick / 2 + math.cos(b) * thick / 2) * math.cos(a), (0.5 * size[1] - thick / 2 + math.cos(b) * thick / 2) * math.sin(a), math.sin(b) * size[2] / 2))
                for b in (math.tau * j / 10 for j in range(10))] for a in (math.tau * i / 28 for i in range(28))]
        for i in range(28):
            for j in range(10):
                m.faces.new((big[i][j], big[(i + 1) % 28][j], big[(i + 1) % 28][(j + 1) % 10], big[i][(j + 1) % 10]))
    elif kind == "turned":                                     # [[how far from the middle, how high], ...] turned round z, as on a lathe
        rings = [[m.verts.new((max(r, 0.0005) * math.cos(a), max(r, 0.0005) * math.sin(a), z)) for a in (math.tau * i / 24 for i in range(24))] for r, z in p["profile"]]
        for one, two in zip(rings, rings[1:]):
            for i in range(24):
                m.faces.new((one[i], one[(i + 1) % 24], two[(i + 1) % 24], two[i]))
        m.faces.new(rings[0][::-1])
        m.faces.new(rings[-1])
    elif kind == "plate":                                      # an outline in x and z, so deep in y
        deep = p["deep"] / 2
        front = [m.verts.new((x, -deep, z)) for x, z in p["outline"]]
        back = [m.verts.new((x, deep, z)) for x, z in p["outline"]]
        m.faces.new(front)
        m.faces.new(back[::-1])
        for i in range(len(front)):
            m.faces.new((front[i], back[i], back[(i + 1) % len(back)], front[(i + 1) % len(front)]))
    elif kind == "pipe":
        way = [Vector(q) for q in p["path"]]
        r, rings, side = p["thick"] / 2, [], None
        for i, q in enumerate(way):
            ahead = (way[min(i + 1, len(way) - 1)] - way[max(i - 1, 0)]).normalized()
            side = (side - ahead * side.dot(ahead)).normalized() if side is not None else ahead.cross(Vector((0, 1, 0)) if abs(ahead.y) < 0.9 else Vector((1, 0, 0))).normalized()
            up = ahead.cross(side)
            rings.append([m.verts.new(q + (side * math.cos(a) + up * math.sin(a)) * r) for a in (math.tau * k / 10 for k in range(10))])
        for one, two in zip(rings, rings[1:]):
            for i in range(10):
                m.faces.new((one[i], one[(i + 1) % 10], two[(i + 1) % 10], two[i]))
        m.faces.new(rings[0][::-1])
        m.faces.new(rings[-1])
    if "size" in SHAPES[kind] and kind != "ring":
        bmesh.ops.scale(m, vec=size, verts=m.verts)
    bmesh.ops.recalc_face_normals(m, faces=m.faces)
    mesh = bpy.data.meshes.new(kind)
    m.to_mesh(mesh)
    m.free()
    obj = bpy.data.objects.new(p.get("name", kind), mesh)
    bpy.context.collection.objects.link(obj)
    if p.get("round"):
        b = obj.modifiers.new("round", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = number(p["round"], "round", 0, 2), 1 if p["round"] < 0.025 else 3, "ANGLE", math.radians(35)
    if p.get("smooth"):
        s = obj.modifiers.new("smooth", "SUBSURF")
        s.levels = s.render_levels = int(number(p["smooth"], "smooth", 1, 2))
    return obj


def place(p):
    """Every copy of a part, where it stands."""
    turn = Matrix.Rotation(math.radians(p.get("turn", [0, 0, 0])[2]), 4, "Z") @ Matrix.Rotation(math.radians(p.get("turn", [0, 0, 0])[1]), 4, "Y") @ Matrix.Rotation(math.radians(p.get("turn", [0, 0, 0])[0]), 4, "X")
    first = Matrix.Translation(p.get("at", [0, 0, 0])) @ turn
    again = p.get("repeat") or {}
    out = []
    for i in range(int(again.get("count", 1))):
        m = Matrix.Translation(Vector(again.get("step", [0, 0, 0])) * i) @ first
        if again.get("round_about"):                           # so many round an axis through "middle"
            middle = Matrix.Translation(again.get("middle", [0, 0, 0]))
            m = middle @ Matrix.Rotation(math.tau * i / int(again["count"]), 4, again["round_about"].upper()) @ middle.inverted() @ m
        out.append(m)
        for axis in p.get("mirror", ""):
            s = Matrix.Diagonal([-1 if axis == "x" else 1, -1 if axis == "y" else 1, 1, 1])
            out += [s @ m] if axis == p["mirror"][0] else [s @ m, s @ out[-1]]
    return out


def material(name, colour):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    shine = m.node_tree.nodes.get("Principled BSDF")
    linear = [((c / 255) / 12.92 if c / 255 <= 0.04045 else ((c / 255 + 0.055) / 1.055) ** 2.4) for c in bytes.fromhex(colour[1:])]
    shine.inputs["Base Color"].default_value = (*linear, 1)
    shine.inputs["Roughness"].default_value = 0.35 if "metal" in name or "glass" in name else 0.85
    shine.inputs["Metallic"].default_value = 0.8 if "metal" in name else 0.0
    if "glow" in name:
        shine.inputs["Emission Color"].default_value = (*linear, 1)
        shine.inputs["Emission Strength"].default_value = 2.0
    m.diffuse_color = (*linear, 1)
    return m


def fixed(obj):
    """The modifiers become the shape itself."""
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    obj.modifiers.clear()
    obj.data = mesh


def build(recipe, height):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    colours = {n: material(n, c) for n, c in recipe.get("colours", {}).items()}
    made = []                                                  # [object, bone]
    for p in recipe["parts"]:
        for m in place(p):
            obj = body_of(p)
            fixed(obj)
            obj.data.transform(m)
            if m.determinant() < 0:
                obj.data.flip_normals()
            if p.get("cut"):                                   # takes away from what stands there already, of the same bone
                for other, bone in made:
                    if bone == p.get("bone", ""):
                        obj.data.materials.clear()
                        obj.data.materials.append(other.data.materials[0])      # the wall of the hole has the colour of what it is in
                        c = other.modifiers.new("cut", "BOOLEAN")
                        c.operation, c.object, c.solver = "DIFFERENCE", obj, "EXACT"
                        bpy.context.view_layer.update()
                        fixed(other)
                bpy.data.objects.remove(obj)
                continue
            obj.data.materials.clear()
            obj.data.materials.append(colours[p["colour"]])
            made.append([obj, p.get("bone", "")])
    made = [[o, b] for o, b in made if len(o.data.polygons)]
    if not made:
        raise No("Everything is cut away: nothing is left.")
    for obj, bone in made:
        obj.vertex_groups.new(name=bone or "root").add(range(len(obj.data.vertices)), 1.0, "REPLACE")
        for f in obj.data.polygons:
            f.use_smooth = True
    with bpy.context.temp_override(active_object=made[0][0], selected_editable_objects=[o for o, _ in made], object=made[0][0], selected_objects=[o for o, _ in made]):
        if len(made) > 1:
            bpy.ops.object.join()
    whole = made[0][0]
    whole.name = whole.data.name = recipe.get("name", "thing")
    whole.data.set_sharp_from_angle(angle=math.radians(38))
    grow = height
    whole.data.transform(Matrix.Scale(grow, 4))
    rig = None
    if recipe.get("bones"):
        frame = bpy.data.armatures.new("bones")
        rig = bpy.data.objects.new("bones", frame)
        bpy.context.collection.objects.link(rig)
        bpy.context.view_layer.objects.active = rig
        bpy.ops.object.mode_set(mode="EDIT")
        for name, about in {"root": {"at": [0, 0, 0]}, **recipe["bones"]}.items():
            b = frame.edit_bones.new(name)                     # every bone points up and is as long as a hand: its own axes are then those of the recipe
            b.head = Vector(about["at"]) * grow
            b.tail = b.head + Vector((0, 0.1 * grow, 0))
            b.roll = 0
        for name, about in recipe["bones"].items():
            frame.edit_bones[name].parent = frame.edit_bones[about.get("of") or "root"]
        bpy.ops.object.mode_set(mode="OBJECT")
        whole.parent = rig
        whole.modifiers.new("bones", "ARMATURE").object = rig
        animate(rig, recipe.get("moves", {}), grow)
    return whole, rig


def animate(rig, moves, grow):
    bpy.context.scene.render.fps = FPS
    rig.animation_data_create()
    for name, m in moves.items():
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        long = max(round(m["seconds"] * FPS), 1)
        for bone in rig.pose.bones:
            bone.rotation_mode = "XYZ"
            bone.rotation_euler, bone.location, bone.scale = (0, 0, 0), (0, 0, 0), (1, 1, 1)
            for k in m.get("keys", {}).get(bone.name, [{"at": 0}, {"at": 1}]):
                bone.rotation_euler = [math.radians(x) for x in row(k.get("turn", [0, 0, 0]), 3, "turn", -3600, 3600)]
                bone.location = Vector(row(k.get("move", [0, 0, 0]), 3, "move")) * grow
                bone.scale = row(k.get("size", [1, 1, 1]), 3, "size", 0.001, 10)
                for what in ("rotation_euler", "location", "scale"):
                    bone.keyframe_insert(what, frame=k["at"] * long)
        action.use_frame_range, action.frame_start, action.frame_end, action.use_cyclic = True, 0, long, bool(m.get("loop"))
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.rotation_euler, bone.location, bone.scale = (0, 0, 0), (0, 0, 0), (1, 1, 1)


def soup(whole):
    """Its triangles as they stand now: corners, normals, which colour, which piece."""
    import numpy as np
    seen = whole.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = seen.to_mesh()
    mesh.calc_loop_triangles()
    spots = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", spots)
    normals = np.array([[tuple(mesh.corner_normals[c].vector) for c in t.loops] for t in mesh.loop_triangles])
    corners = np.array([tuple(t.vertices) for t in mesh.loop_triangles])
    colour = np.array([t.material_index for t in mesh.loop_triangles])
    seen.to_mesh_clear()
    return spots.reshape(-1, 3)[corners], normals, colour


def run(job):
    with open(job["recipe"], encoding="utf8") as file:
        try:
            recipe = json.load(file)
        except ValueError as error:
            raise No(f"That is no JSON: {error}")
    read(recipe)
    height = number(recipe.get("metres", job.get("metres", 1.8)), "metres", 0.1, 20)
    whole, rig = build(recipe, height)
    if rig and recipe.get("moves"):
        rig.animation_data.action = bpy.data.actions[next(iter(recipe["moves"]))]
        bpy.context.scene.frame_set(0)
    view, tilt = (math.radians(number(recipe.get(k, 0), k, -180, 180)) for k in ("view", "tilt"))
    names = [m.name for m in whole.data.materials]
    colours = [recipe["colours"][n.split(".")[0]] for n in names]
    glow = [("glow" in n) for n in names]
    still, normals, which = soup(whole)
    low, high = still.reshape(-1, 3).min(0) / height, still.reshape(-1, 3).max(0) / height
    facts = {"name": recipe.get("name", "thing"), "size": [round(float(x), 3) for x in high - low], "ground": round(float(low[2]), 3), "triangles": len(still), "colours": len(colours),
             "bones": list(recipe.get("bones", {})), "moves": {n: m["seconds"] for n, m in recipe.get("moves", {}).items()}, "use": recipe.get("use", "look"), "notes": []}
    if abs(low[2]) > 0.01:
        facts["notes"].append(f"Its lowest point is at {low[2]:.2f}, not at 0: it {'floats' if low[2] > 0 else 'sinks into the floor'}.")
    middle = (low[0] + high[0]) / 2
    if abs(middle) > 0.25 * (high[0] - low[0]):
        facts["notes"].append("Its middle is not at x 0: it will turn round a place beside it.")
    if len(still) > 12000:
        facts["notes"].append("That is heavy for one small thing: fewer round parts, or no smooth.")
    job["px"] = int(number(recipe.get("px", job.get("px", 62)), "px", 12, 256))
    if job.get("sprite"):
        stands = next(iter(recipe.get("moves", {})), None)      # still is how it begins its first move
        rows = [("still", stands, 1)] + [(n, n, max(round(m["seconds"] * int(job.get("fps", 12))), 2)) for n, m in recipe.get("moves", {}).items()]
        cells, book = [], {}
        for name, move, many in rows:
            for i in range(many):
                if move:
                    rig.animation_data.action = bpy.data.actions[move]
                    long, loop = recipe["moves"][move]["seconds"] * FPS, recipe["moves"][move].get("loop")
                    at = long * i / (many if loop else max(many - 1, 1))
                    bpy.context.scene.frame_set(int(at), subframe=at % 1.0)
                cells.append(seen_from(*soup(whole), view, tilt))
            moving = len(cells)
            book[name] = {"from": len(cells) - many, "frames": many, "seconds": recipe["moves"][move]["seconds"] if many > 1 else 0, "loop": bool(many > 1 and recipe["moves"][move].get("loop"))}
        for i in range(int(job.get("turns", 0))):              # the still one from all sides
            cells.append(seen_from(still, normals, which, view + math.tau * i / job["turns"], tilt))
        if job.get("turns"):
            book["turning"] = {"from": len(cells) - job["turns"], "frames": job["turns"], "seconds": job["turns"] / 8, "loop": True}
        sheet, about = pixels.sheet(cells, colours, glow, float(job.get("px", 62)) / height, moving)
        desk.write_png(job["sprite"], sheet / 255.0)
        with open(job["sprite"].rsplit(".", 1)[0] + ".json", "w", encoding="utf8") as file:
            json.dump({**about, "moves": book, "px": job.get("px", 62), "use": facts["use"]}, file, indent=1)
            file.write("\n")
        facts["sprite"] = about["cell"]
    if job.get("to"):
        if rig:
            rig.animation_data.action = None
            bpy.context.scene.frame_set(0)
        bpy.ops.export_scene.gltf(filepath=job["to"], export_format="GLB", export_yup=True, export_apply=False, export_animations=bool(recipe.get("moves")), export_animation_mode="ACTIONS",
                                  export_force_sampling=True, export_optimize_animation_size=True)
    return facts


def seen_from(spots, normals, which, a, tilt):
    """Turned towards us round z, then tilted, so that one sees a little of it from above."""
    import numpy as np
    m = np.array([[1, 0, 0], [0, math.cos(tilt), -math.sin(tilt)], [0, math.sin(tilt), math.cos(tilt)]]) @ np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
    return spots @ m.T, normals @ m.T, which

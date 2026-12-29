"""The same model with fewer triangles, for phones:  python3.13 lighten.py <in.glb> <out.glb> <triangles> [keep=face,mouth,hair]
Bones, moves, materials and their names stay. Pieces of `keep` are not touched: a face and its hair show every corner. Needs Blender as a module (tools/setup.mjs blender)."""
import sys
import bpy


def lighten(old, new, most, keep=('face', 'mouth', 'hair', 'hat', 'beard')):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=old)
    named = lambda o: o.material_slots[0].material.name.split('.')[0] if o.material_slots and o.material_slots[0].material else ''; count = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH' and named(o)]; before = sum(map(count, meshes)); held = sum(count(o) for o in meshes if named(o) in keep); ratio = min((most - held) / (before - held), 1.0)
    if ratio < 0.02: raise SystemExit(f'LIGHTER: {held} triangles are in {", ".join(keep)} alone')
    for o in meshes:
        if named(o) in keep or count(o) < 24: continue
        bpy.context.view_layer.objects.active = o; m = o.modifiers.new('few', 'DECIMATE'); m.ratio = ratio; m.use_collapse_triangulate = True; o.modifiers.move(len(o.modifiers) - 1, 0); bpy.ops.object.modifier_apply(modifier='few')
    for o in [o for o in bpy.context.scene.objects if o.type == 'MESH' and not named(o)]: bpy.data.objects.remove(o)      # what Blender draws bones with
    bpy.ops.export_scene.gltf(filepath=new, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS', export_yup=True)
    print(f'LIGHTER: {new}: {before} -> {sum(map(count, meshes))} triangles')


if __name__ == '__main__':
    more = dict(a.split('=', 1) for a in sys.argv[4:]); lighten(sys.argv[1], sys.argv[2], int(sys.argv[3]), *([tuple(more['keep'].split(','))] if 'keep' in more else []))

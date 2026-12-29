// Blender without its window: what is in a model, any model as .glb, lighter ones, shade and relief as pictures, a 3D model as a 2D sheet.
// The work is done by blender/*.py; lib/blender.mjs finds Blender and starts it. Blender is a tool on the machine: nothing of it goes into a game.
import { existsSync, readFileSync, statSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { store } from '../lib/files.mjs';
import { changed, read, write } from '../lib/imports.mjs';
import { NEEDS, VERSION, anyPython, find, job, way } from '../lib/blender.mjs';
import { pictureFile } from '../lib/live_start.mjs';
import { modelOf } from '../lib/model.mjs';
import { Misread, Refusal, count } from '../lib/words.mjs';

const OPENS = /\.(blend|glb|gltf|fbx|obj|stl|ply)$/i;
const some = (list, most = 12) => `${list.slice(0, most).join(', ')}${list.length > most ? ` ... ${list.length - most} more` : ''}`;
const bodies = (n) => `${n} ${n === 1 ? 'body' : 'bodies'}`;
const kb = (path) => { const n = statSync(path).size / 1024; return n > 1024 ? `${(n / 1024).toFixed(1)} MB` : `${n.toFixed(0)} KB`; };
const notes = (v) => (v.notes ?? []).map((n) => `Note: ${n}`);

function model(ctx, path) {
  if (!OPENS.test(path)) throw new Misread(`${path} is no model that Blender opens here: .blend, .glb, .gltf, .fbx, .obj, .stl, .ply.`);
  const full = ctx.toRead(path);
  if (/\.(gltf|glb)$/i.test(full)) for (const file of modelOf(readFileSync(full))?.beside ?? []) if (existsSync(join(dirname(full), file))) ctx.toRead(join(dirname(full), file));     // nothing from outside, also not by way of the model
  return full;
}

function goal(ctx, to, end, from) {
  if (!to.toLowerCase().endsWith(end)) throw new Misread(`"to" ends with ${end}, not ${to}.`);
  const full = ctx.toWrite(to);
  if (full === from) throw new Misread('"to" is the model itself. Give the new one another name; the old one is worth keeping.');
  return full;
}

function work(ctx, data, limit) {
  ctx.progress('Blender is at work');
  const roots = [ctx.project, ctx.maybeStudio].filter(Boolean);
  const maybe = ctx.maybeStudio;
  return job({ roots, ...data }, { limit, signal: ctx.signal, studio: maybe }).then((r) => r.value);
}

async function info(ctx) {
  const blender = find({ again: true });
  if (!blender) {
    const p = anyPython();
    return `There is no Blender here. ${way(ctx.maybeStudio)}\nThe module needs Python ${NEEDS}${p ? `; here is ${p}` : ''}. Everything else in this list works without Blender.`;
  }
  const { value } = await job({ do: 'info' }, { limit: 60_000, signal: ctx.signal });
  return [`Blender ${value.version}, ${blender.python ? `a module of Python ${blender.python}` : 'the whole program'} (${blender.where}): ${blender.file}`,
    ...(value.version.startsWith(VERSION) ? [] : [`The jobs were tried with ${VERSION}; another one may differ.`]),
    'Pictures are made by Cycles on the processor. The other two engines (EEVEE, Workbench) end Blender where there is no graphics card and no screen: do not use them in an own script.'].join('\n');
}

function facts(v) {
  const total = v.bodies.reduce((n, b) => n + b.triangles, 0), [w, h, d] = v.size, off = Math.max(...v.middle.map(Math.abs));
  const hints = [
    total > 20_000 && 'It is heavy for one thing in a game that also runs on a phone: op=lighten.',
    v.draws > 8 && `It costs ${v.draws} draw calls (a body with two materials counts twice). Fewer bodies and materials are quicker.`,
    v.picture_mb > 24 && `Its pictures take ${v.picture_mb} MB unpacked: texture=${v.side / 2} in op=convert or op=lighten makes them smaller.`,
    (h > 60 || h < 0.02) && 'That is an odd size for metres; many files count in cm. op=convert height=1.8 puts it right.',
    Math.abs(v.ground) > 0.05 * h && `It does not stand on the ground: its lowest point is at ${v.ground.toFixed(2)} m.`,
    off > 0.5 * Math.max(w, d) && `Its middle is ${off.toFixed(2)} m beside the zero point, so it will turn round a place in the air.`,
    v.bare.length && `No layout for pictures (UV): ${some(v.bare, 4)}.`,
  ].filter(Boolean);
  return [
    `${count(total, 'triangle')} in ${bodies(v.bodies.length)}, ${count(v.draws, 'draw call')}, ${w.toFixed(2)} wide x ${h.toFixed(2)} high x ${d.toFixed(2)} m deep`,
    `bodies: ${some(v.bodies.map((b) => `${b.name} ${b.triangles}${b.keys ? ` (${count(b.keys, 'face key')})` : ''}`))}`,
    `materials: ${some(v.materials.map((m) => `${m.name}${m.pictures.length ? ` [${some(m.pictures, 4)}]` : ''}`)) || 'none'}`,
    ...v.rigs.map((r) => `bones of ${r.name}, ${r.bones.length}: ${some(r.bones, 40)}`),
    `moves: ${some(v.moves.map((m) => `${m.name} ${m.seconds.toFixed(2)} s`), 40) || 'none'}`, ...hints, ...notes(v),
  ];
}

async function make(ctx, { path: recipe, to, sprite }) {
  if (!/\.json$/i.test(recipe)) throw new Misread(`A recipe is a .json, not ${recipe}.`);
  if (!to && !sprite) throw new Misread('Say where to: to="art/chest.glb" for a model, sprite="art/chest.png" for pixels, or both.');
  const v = await work(ctx, { do: 'make', recipe: ctx.toRead(recipe), to: to && goal(ctx, to, '.glb'), sprite: sprite && goal(ctx, sprite, '.png') });
  return { text: [`${v.name}: ${v.size.map((n) => n.toFixed(2)).join(' x ')} bodies (long, deep, high), ${count(v.triangles, 'triangle')}, ${count(v.colours, 'colour')}`,
    v.bones.length && `bones: ${v.bones.join(', ')}`, Object.keys(v.moves).length && `moves: ${Object.entries(v.moves).map(([n, s]) => `${n} ${s} s`).join(', ')}`,
    to && `model: ${to}, ${kb(ctx.toRead(to))}`, sprite && `sprite: ${sprite}, a cell is ${v.sprite.join(' x ')} px; where each move lies says ${sprite.replace(/\.png$/i, '.json')}`, ...notes(v)].filter(Boolean).join('\n'),
  pictures: sprite ? [ctx.toRead(sprite)] : [] };
}

async function look(ctx, { path, move }) {
  const picture = pictureFile(ctx, undefined, 'model');
  const v = await work(ctx, { do: 'look', path: model(ctx, path), move, picture });
  return { text: [`${path}${v.posed ? `, in the middle of ${v.posed}` : ''}`, ...facts(v), 'The picture: three sides, and its net of triangles. A game lights it in its own way.'].join('\n'), pictures: [picture] };
}

async function convert(ctx, { path, to, height, texture }) {
  const from = model(ctx, path), full = goal(ctx, to, '.glb', from);
  const v = await work(ctx, { do: 'convert', path: from, to: full, height, texture });
  return [`${to} is there, ${kb(full)}.${v.grown ? ` Made ${v.grown.toPrecision(3)} times as large.` : ''}`, ...facts(v), 'See it in the game: look op=scene.'].join('\n');
}

async function lighten(ctx, { path, triangles, far, texture }) {
  const from = model(ctx, path), base = path.replace(OPENS, '_light.glb'), near = goal(ctx, base, '.glb', from);
  const least = far ?? Math.max(60, Math.round(triangles / 5));
  if (least >= triangles) throw new Misread(`"far" is the one for far away, so it has fewer triangles than ${triangles}.`);
  const steps = [[triangles, near]], away = base.replace(/\.glb$/i, '_far.glb');
  if (least > 0) steps.push([least, goal(ctx, away, '.glb', from)]);
  const picture = pictureFile(ctx, undefined, 'lighter');
  const v = await work(ctx, { do: 'lighten', path: from, steps, mend: far === undefined, texture, round: 40, picture });
  const lines = v.made.map((m, i) => `${i ? away : base}: ${count(m.triangles, 'triangle')}, ${kb(m.to)}; its outline is off by ${(m.off * 100).toFixed(1)} %${m.off > (i ? 0.12 : 0.05) ? '. That is seen: allow it more triangles, or bake the relief of the old one onto it (op=bake)' : ''}`);
  if (v.made[0].triangles >= v.before) lines.push('It had no more than that before, so nothing was taken away.');
  if (steps.length > 1) lines.push('Near and far in one scene: both at one place; for each MeshInstance3D of the near one visibility_range_end = 25, of the far one visibility_range_begin = 25 (metres; 25 is a start, look at it). Godot also makes lighter copies of its own at the import.');
  return { text: [`${path} had ${count(v.before, 'triangle')}.`, ...lines, ...notes(v), 'The picture: before, near, far, each with its net. LOOK at the edges, faces and hands.'].join('\n'), pictures: [picture] };
}

const HELPER = 'tools/shade_import.gd';
const SHADE = `@tool
extends EditorScenePostImport
## Made by the tool blender (op bake). Shade in the colours of the points is only seen when the material asks for it, and Godot's import forgets that for most models.


func _post_import(scene: Node) -> Object:
	for node: Node in [scene] + scene.find_children("*"):
		if node is ImporterMeshInstance3D and (node as ImporterMeshInstance3D).mesh != null:
			var raw: ImporterMesh = (node as ImporterMeshInstance3D).mesh
			for i: int in raw.get_surface_count():
				_show(raw.get_surface_material(i))
		elif node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mesh: Mesh = (node as MeshInstance3D).mesh
			for i: int in mesh.get_surface_count():
				_show(mesh.surface_get_material(i))
	return scene


func _show(material: Material) -> void:
	if material is BaseMaterial3D:
		(material as BaseMaterial3D).vertex_color_use_as_albedo = true
`;

/** Tells Godot's import of this model to use that script. */
function shown(ctx, full) {
  const helper = ctx.toWrite(HELPER), old = read(full), way = `res://${HELPER}`;
  if (!existsSync(helper)) store(helper, SHADE);
  if (!old) store(`${full}.import`, `[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[params]\n\nimport_script/path="${way}"\n`);
  else if (old.params.get('import_script/path') === '""') write(full, changed(old, { 'import_script/path': way }).text);
}

async function bake(ctx, { path, what = 'corners', fine, texture = 1024 }) {
  const from = model(ctx, path), base = path.replace(OPENS, `_${what}.glb`), full = goal(ctx, base, '.glb', from);
  if (['relief', 'both'].includes(what) && !fine) throw new Misread(`what=${what} needs fine=, the model with all the small shapes. Shade alone: what=corners or what=shade.`);
  const picture = pictureFile(ctx, undefined, 'baked');
  const v = await work(ctx, { do: 'bake', path: from, fine: fine && what !== 'corners' ? model(ctx, fine) : undefined, what, texture, strength: 0.8, to: full, picture }, 600_000);
  if (what === 'corners') shown(ctx, full);
  const how = { corners: `Shade lies in the colours of its points: no picture, no cost. Few triangles give coarse shade. ${HELPER} lets the import switch it on in the materials; keep it.`, shade: 'Shade is a picture now (ambient occlusion). In Godot it darkens only the light that comes from everywhere, not the sun.', relief: 'The small shapes of the fine model are a picture now (normal map).', both: 'Shade and the small shapes of the fine model are pictures now.' }[what];
  return { text: [`${base} is there, ${kb(full)}. ${how}`, ...facts(v), 'The picture: before and after.'].join('\n'), pictures: [picture] };
}

const WAYS = { 1: [''], 4: ['down', 'right', 'up', 'left'], 8: ['down', 'down_right', 'right', 'up_right', 'up', 'up_left', 'left', 'down_left'] };

async function sheet(ctx, { path, to, size, move = '', frames = 8, view = 'side', colors = 24 }) {
  if (size.length !== 2 || size.some((n) => n < 8 || n > 1024)) throw new Misread('"size" is [width, height] of one cell in px, from 8 to 1024.');
  const sides = { four: 4, eight: 8 }[view] ?? 1;
  const moves = move.split(',').map((m) => m.trim()).filter(Boolean), n = moves.length ? frames : 1, rows = Math.max(1, moves.length) * sides;
  if (n * size[0] > 8192 || rows * size[1] > 8192) throw new Refusal('The sheet would be larger than 8192 px, and many phones can not show that. Fewer frames or moves, or smaller cells.');
  const from = model(ctx, path), full = goal(ctx, to, '.png', from), picture = pictureFile(ctx, undefined, 'sheet');
  const v = await work(ctx, { do: 'sheet', path: from, to: full, size, moves, frames: n, sides, view: sides > 1 ? 'quarter' : view, pixels: colors > 0, colors, picture }, 600_000);
  const list = {};
  let row = 0;
  for (const clip of v.clips) {
    const name = (clip.name || 'pose').toLowerCase().replace(/[^a-z0-9]+/g, '_'), cells = () => { const i = row++ * n; return n === 1 ? `${i}` : `${i}-${i + n - 1}`; };
    for (const turn of WAYS[sides]) list[turn ? `${name}_${turn}` : name] = { cells: cells(), fps: clip.seconds ? Math.max(1, Math.round(n / clip.seconds)) : 1, loop: clip.loop };
  }
  return {
    text: [
      `${to}: ${v.grid[0]} x ${v.grid[1]} cells of ${size.join(' x ')} px, ${v.per} px for one metre, view ${view}.`,
      ...(moves.length ? v.clips.map((c) => `${c.name}: ${c.seconds.toFixed(2)} s, ${c.loop ? 'goes round (it ends as it began)' : 'once'}`) : [`It stands still. Moves to draw: ${some(v.moves) || 'it has none'}.`]),
      ...(sides > 1 ? ['down looks to the viewer, up looks away.'] : []),
      `The ground under it is at ${v.feet[0].join(', ')} in every cell. Moves that belong together go into one call (move=walk,hit): then all are as large.`,
      ...(v.touch.length ? [`Look at cell ${some(v.touch)}: the drawing touches the side.`] : []), ...notes(v),
      `As SpriteFrames: resource op=frames ${JSON.stringify({ path: to.replace(/\.png$/i, '.tres'), sheet: to, size, moves: list })}`,
      ...(colors ? ['Pixel art: asset op=import_set preset=pixel.'] : []),
    ].join('\n'), pictures: [picture],
  };
}

async function own(ctx, { script }) {
  if (!/\.py$/i.test(script)) throw new Misread(`${script} is no Python script (.py).`);
  const { value, text } = await job({ do: 'own', script: ctx.toRead(script), words: [], home: ctx.project }, { limit: 900_000, signal: ctx.signal, studio: ctx.maybeStudio });
  return { text: [text, value.said, value.code ? `It ended with code ${value.code}.` : 'done'].filter(Boolean).join('\n'), red: value.code !== 0 };
}

const MODEL = { type: 'string', says: 'a model in the project: .blend, .glb, .gltf, .fbx, .obj, .stl, .ply', required: true };
const TO = { type: 'string', says: 'the new file; one of that name is replaced' };
const TEXTURE = { type: 'integer', says: 'most px that a side of its pictures may have', min: 16, max: 4096 };

export default {
  name: 'blender',
  says: '3D models: from a recipe, facts, picture, to .glb, lighter, shade, sheet.',
  more: 'Needs Blender on this machine; op=info says whether it is there and how to get it. A call takes 3 to 60 seconds, with large pictures more. No screen and no graphics card are needed.',
  ops: {
    info: { says: 'Which Blender is here, or how to get it.', args: {}, example: {}, reads: true, run: info },
    look: { says: 'What a model is made of, what is wrong with it for a game, and a picture from three sides with its net.', args: { path: MODEL, move: { type: 'string', says: 'one of its moves: the picture shows the middle of it' } }, example: { path: 'art/hydrant.glb' }, reads: true, run: look },
    make: {
      says: 'Builds a thing from a recipe: a model with moves (.glb), and as pixel sprites.',
      more: 'The words of a recipe: things/THINGS.md of the studio; eleven ready ones lie beside it. 1 = the height of the hero. sprite: the sheet; a .json beside it says where each move lies. A hero is 62 px high in it, or as "px" in the recipe says.',
      args: { path: { type: 'string', says: 'the recipe, .json', required: true }, to: { type: 'string', says: 'the .glb' }, sprite: { type: 'string', says: 'the sheet, .png' } },
      example: { path: 'things/chest.thing.json', to: 'art/chest.glb' }, breaks: true, run: make,
    },
    convert: {
      says: 'Any model as .glb, in metres, without scripts of the file being run.',
      args: { path: MODEL, to: { ...TO, required: true }, height: { type: 'number', says: 'how many metres high it should be', min: 0.001, max: 10000 }, texture: TEXTURE },
      example: { path: 'raw/chair.fbx', to: 'art/chair.glb', height: 0.9 }, breaks: true, run: convert,
    },
    lighten: {
      says: 'The same model with fewer triangles: one for near, one for far, and how much their outline is off.',
      more: 'They are written beside it: <name>_light.glb and <name>_light_far.glb. Bones, weights and moves stay. A body with face keys keeps all its triangles in the near one. A start: 300 to 1500 for a small thing, 3000 to 8000 for a person or a car. Then op=bake what=relief fine=<the old one> gives the lost shapes back as a picture.',
      args: { path: MODEL, triangles: { type: 'integer', says: 'of the near one', required: true, min: 20 }, far: { type: 'integer', says: 'triangles of the far one, 0 for none; if not said a fifth, or as many as its outline needs', min: 0 }, texture: TEXTURE },
      example: { path: 'art/hydrant.glb', triangles: 1500 }, breaks: true, run: lighten,
    },
    bake: {
      says: 'Shade where parts meet, or the small shapes of a fine model as a picture on a light one.',
      more: 'Written beside it as <name>_<what>.glb. corners: shade as colours of the points, works with every model, best with 2000 triangles and more. shade: as a picture. relief: a normal map out of fine=. both: shade and relief out of fine=. Pictures need a layout (UV) in which every place is used once; a model without pictures gets a new one.',
      args: { path: MODEL, what: { type: 'string', says: 'corners if not said', one_of: ['corners', 'shade', 'relief', 'both'] }, fine: { type: 'string', says: 'the model with many triangles, at the same place and size' }, texture: TEXTURE },
      example: { path: 'art/hydrant_light.glb', what: 'both', fine: 'art/hydrant.glb' }, breaks: true, run: bake,
    },
    sheet: {
      says: 'Draws a model, or some of its moves, as a sheet of sprites for a 2D game: a row for each move and direction, a cell for each moment.',
      more: 'The face of the model looks along +Z, as in Godot models. The feet stay on one line in all cells. The answer has the call that makes SpriteFrames of it.',
      args: {
        path: MODEL, to: { ...TO, required: true }, size: { type: 'array', items: 'integer', says: '[width, height] of a cell in px', required: true }, move: { type: 'string', says: 'one of its moves, or some: walk,hit; without it the model as it stands' },
        frames: { type: 'integer', says: 'cells for each move, 8 if not said', min: 2, max: 64 }, view: { type: 'string', says: 'side (it looks to the right), front, top, quarter (seen from above at an angle); four, eight: quarter in 4 or 8 directions', one_of: ['side', 'front', 'top', 'quarter', 'four', 'eight'] }, colors: { type: 'integer', says: 'clean pixels in so many colours, 24 if not said; 0: soft edges and all colours', min: 0, max: 256 },
      },
      example: { path: 'art/hero.glb', to: 'art/hero_walk.png', size: [48, 64], move: 'walk' }, breaks: true, run: sheet,
    },
    run: {
      says: 'Runs a script of the project in Blender (import bpy), in an empty scene.',
      more: 'It starts in the folder of the project, ends after 15 minutes at the latest, and may do what you may: read it before. A model at the end: bpy.ops.export_scene.gltf(filepath="art/x.glb", export_format="GLB"). Pictures only with scene.render.engine = "CYCLES".',
      args: { script: { type: 'string', says: 'a .py file', required: true } },
      example: { script: 'tools/make_crate.py' }, runs: true, breaks: true, run: own,
    },
  },
};

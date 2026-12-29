// Resources in files of their own: materials, themes, SpriteFrames, curves and whatever has a class, without the editor.
import { existsSync, readFileSync } from 'node:fs';
import { blank, file, look, rewrite } from '../lib/scenes.mjs';
import { FROM, Refusal, count } from '../lib/words.mjs';

const TRES = ['tres'];
const done = (first, got) => [first, ...got.notes.map((n) => `Note: ${n}`)].join('\n');

async function kinds(ctx, { type = '', match = '' }) {
  await ctx.imported();
  const { value } = await ctx.job('resource.gd', { do: 'kinds', type, match }, { inside: true });
  if (!value.length) throw new Refusal(match ? `Nothing has "${match}" in its name.` : `${type} has nothing to set.`);
  return type ? value.join('\n') : value.join(', ');
}

async function get(ctx, { path, prop = '' }) {
  const value = await look(ctx, 'scene_read.gd', { do: 'resource', path: file(ctx, path, TRES).res, prop });
  if (prop) return value.lines[0] ?? `${path} says nothing about "${prop}": it has the standard value.`;
  return [value.type, ...(value.lines.length ? value.lines.map((l) => `  ${l}`) : ['  all values are standard'])].join('\n');
}

/** A new file, or with over=true one in the place of another: whoever points to it by its uid finds the new one. */
const maker = (kind, ready = (args) => args) => async (ctx, { path, over = false, ...args }) => {
  const there = over && existsSync(ctx.toWrite(path));
  const it = there ? file(ctx, path, TRES) : blank(ctx, path, TRES);
  const uid = there ? /^\[gd_resource [^\n]*\buid="(uid:[^"]*)"/.exec(readFileSync(it.full, 'utf8'))?.[1] ?? '' : '';
  const got = await rewrite(ctx, it, 'resource.gd', { do: kind, uid, set: {}, ...ready(args) });
  return done(`${path} is ${there ? got.same ? 'as it was' : 'made anew, with its old uid' : 'new'}.`, got);
};

async function set(ctx, { path, set: values }) {
  const got = await rewrite(ctx, file(ctx, path, TRES), 'resource.gd', { do: 'set', set: values });
  return done(got.same ? `${path} was already so.` : `${path} is saved, ${count(Object.keys(values).length, 'value')}.`, got);
}

const two = (size) => { if (size && size.length !== 2) throw new Refusal('size is [width, height].'); return size ?? null; };

const PATH = { type: 'string', says: 'the .tres', required: true };
const SET = { type: 'object', says: 'values by name, like {"metallic": 0.5, "albedo_color": "#ff8800"}; the same words as in scene op=edit' };
const OVER = { type: 'boolean', says: 'take the place of the file that is there and keep its uid' };
const SIZE = { type: 'array', items: 'number', says: '[width, height] in pixels' };
const KIND = { type: 'string', says: 'gradient: "radial"; curve: "straight"; noise: "simplex", "perlin", "cellular", "value"' };
const more = { runs: true, breaks: true };

export default {
  name: 'resource',
  says: 'Resources (.tres): materials, themes, curves, your classes. One for a single scene is made there: {"new":"CircleShape2D","radius":6}.',
  ops: {
    kinds: {
      says: 'With type its properties and their types; without, the classes there are.',
      args: { type: { type: 'string', says: 'a class, of Godot or a class_name' }, match: { type: 'string', says: 'only names with this in them' }, from: FROM },
      example: { type: 'StyleBoxFlat', match: 'corner' }, reads: true, runs: true, run: kinds,
    },
    get: { says: 'What a resource says.', args: { path: PATH, prop: { type: 'string', says: 'only this one, in full' }, from: FROM }, example: { path: 'look/stone.tres' }, reads: true, run: get },
    new: {
      says: 'A new resource of any class.',
      args: { path: PATH, type: { type: 'string', says: 'a class, of Godot or a class_name', required: true }, set: SET, over: OVER },
      example: { path: 'art/sword.tres', type: 'AtlasTexture', set: { region: [0, 0, 16, 16] } }, ...more, run: maker('new'),
    },
    set: {
      says: 'Changes values; "shape:radius" is one of a resource inside, null goes back to the standard.',
      args: { path: PATH, set: { ...SET, required: true } }, example: { path: 'look/stone.tres', set: { roughness: 0.4 } }, runs: true, run: set,
    },
    frames: {
      says: 'SpriteFrames from a sheet, one move for each name.',
      more: 'moves: {"run": {"cells": "0-5", "fps": 12, "loop": true}, "hit": {"cells": [6, [7, 2]], "loop": false}}. Cells count from 0, along the rows; [7, 2] shows cell 7 twice as long. asset op=slice finds the size of the cells and which ones are empty.',
      args: { path: PATH, sheet: { type: 'string', says: 'the picture', required: true }, size: { ...SIZE, required: true }, moves: { type: 'object', says: 'name -> cells, fps, loop', required: true }, over: OVER },
      example: { path: 'art/hero.tres', sheet: 'art/hero.png', size: [16, 16], moves: { idle: '0-3', run: { cells: '4-9', fps: 12 } } }, ...more,
      run: maker('frames', (a) => ({ ...a, size: two(a.size) })),
    },
    theme: {
      says: 'A theme: looks by class, {"Button": {"font_color": "#fff"}}.',
      more: 'set: {"default_font_size": 8, "Label": {"font_color": "#ffeedd"}, "Button": {"normal": {"new": "StyleBoxFlat", "bg_color": "#223344"}}, "BigButton": {"base": "Button", "font_size": 16}}. A name with "base" is a look of its own for theme_type_variation.',
      args: { path: PATH, set: { ...SET, required: true }, over: OVER },
      example: { path: 'look/menu.tres', set: { default_font_size: 8, Label: { font_color: '#ffeedd' } } }, ...more, run: maker('theme'),
    },
    gradient: {
      says: 'A gradient; with size a picture of it.',
      args: { path: PATH, colors: { type: 'array', items: 'string', says: 'like ["#000", "#ff880000"]', required: true }, at: { type: 'array', items: 'number', says: 'where each stands, 0 to 1; evenly' }, size: SIZE, kind: KIND, over: OVER },
      example: { path: 'fx/glow.tres', colors: ['#ffffffff', '#ffffff00'], size: [64, 64], kind: 'radial' }, ...more,
      run: maker('gradient', (a) => ({ at: null, kind: '', ...a, size: two(a.size) })),
    },
    curve: {
      says: 'A curve through points.',
      args: { path: PATH, points: { type: 'array', items: 'array', says: '[[0, 0], [0.5, 1], [1, 0]]', required: true }, kind: KIND, over: OVER },
      example: { path: 'fx/fade.tres', points: [[0, 1], [1, 0]] }, ...more, run: maker('curve', (a) => ({ kind: '', ...a })),
    },
    noise: {
      says: 'Noise; with size a picture without seams.',
      args: { path: PATH, kind: KIND, seed: { type: 'integer', says: 'another number, another noise' }, size: SIZE, set: SET, over: OVER },
      example: { path: 'fx/fog.tres', kind: 'simplex', size: [128, 128], set: { frequency: 0.02 } }, ...more,
      run: maker('noise', (a) => ({ kind: '', seed: 0, set: {}, ...a, size: two(a.size) })),
    },
    material: {
      says: 'A StandardMaterial3D; what a value needs to be seen is switched on.',
      args: { path: PATH, set: SET, over: OVER }, example: { path: 'look/lamp.tres', set: { albedo_color: '#ffcc88', emission: '#ff8800' } }, ...more,
      run: maker('new', (a) => ({ ...a, type: 'StandardMaterial3D' })),
    },
    shader_material: {
      says: 'A ShaderMaterial; set has the uniforms by their own names.',
      args: { path: PATH, shader: { type: 'string', says: 'the .gdshader', required: true }, set: SET, over: OVER },
      example: { path: 'look/water.tres', shader: 'look/water.gdshader', set: { speed: 0.5 } }, ...more, run: maker('shader'),
    },
  },
};

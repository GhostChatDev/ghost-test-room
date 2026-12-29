// Animations: in the AnimationPlayer of a scene, or in a library (.tres) that many scenes share, without the editor.
import { existsSync } from 'node:fs';
import { file, look, rewrite } from '../lib/scenes.mjs';
import { glob, walk } from '../lib/files.mjs';
import { res } from '../lib/paths.mjs';
import { FROM, Misread, Refusal, count } from '../lib/words.mjs';

const BOTH = ['tscn', 'tres'];
const ask = (ctx, path, data) => look(ctx, 'animation_read.gd', { path: file(ctx, path, BOTH).res, ...data });

async function list(ctx, { path, player = '' }) {
  const all = await ask(ctx, path, { do: 'list', player });
  if (!all.length) return `${path} has no AnimationPlayer. op make puts one in.`;
  return all.flatMap((p) => [
    ...(p.player ? [`${p.player}${p.autoplay ? `  autoplay ${p.autoplay}` : ''}`] : []),
    ...(p.moves.length ? p.moves.map((m) => `  ${m.name}  ${m.tracks ? `${m.length} s${m.loop === 'no' ? '' : `  loop ${m.loop}`}  ${m.tracks.join(', ') || 'no tracks'}` : 'can not be read'}${m.file ? `   (in ${m.file.slice(6)})` : ''}`) : ['  no animations']),
    ...p.lost.map((l) => `  a library that is gone or no text: ${l}`),
  ]).join('\n');
}

async function get(ctx, { path, name, player = '' }) {
  const { tracks, file: from, ...head } = await ask(ctx, path, { do: 'get', name, player });
  const order = ({ node, prop, ...rest }) => ({ node, ...(prop ? { prop } : {}), ...rest });
  return [...(from ? [`In ${from.slice(6)}:`] : []), `{${Object.entries(head).map(([k, v]) => `${JSON.stringify(k)}: ${JSON.stringify(v)}`).join(', ')}, "tracks": [`, tracks.map((t) => `  ${JSON.stringify(order(t))}`).join(',\n'), ']}'].join('\n');
}

async function change(ctx, what, { path, ...args }) {
  if (!BOTH.some((e) => path.endsWith(`.${e}`))) throw new Misread(`${path} is no .tscn or .tres file.`);
  const full = ctx.toWrite(path);
  const fresh = what === 'make' && path.endsWith('.tres') && !existsSync(full);
  const it = fresh ? { full, res: res(ctx.project, full) } : file(ctx, path, BOTH);
  if (args.loop) args.loop = { true: 'yes', false: 'no' }[args.loop] ?? args.loop;               // resource frames says it so
  const got = await rewrite(ctx, it, 'animation.gd', { do: what, player: '', scene: '', length: 0, loop: '', tracks: [], over: false, to: '', track: '', ...args });
  const where = `${path}${got.player ? `, ${got.player}` : ''}`;
  const said = { make: `"${args.name}" is in ${where}.`, set: got.same ? `"${args.name}" was already so.` : `"${args.to || args.name}" in ${where} is saved.`, remove: `${args.track ? `The track ${args.track} of ` : ''}"${args.name}" is gone from ${where}.` }[what];
  return [said, ...got.notes.map((n) => `Note: ${n}`)].join('\n');
}

async function check(ctx, { path = '', match = '**' }) {
  const paths = path ? [file(ctx, path, ['tscn']).res] : walk(ctx.project).filter((f) => f.endsWith('.tscn')).filter(glob(match)).map((f) => `res://${f}`);
  if (!paths.length) throw new Refusal('There is no scene.');
  await ctx.imported();
  const { value } = await ctx.job('animation_check.gd', { root: ctx.project, paths }, { inside: true, limit: 300_000 });
  const red = value.reduce((n, s) => n + s.bad.length, 0);
  const lines = value.filter((s) => s.bad.length || s.notes.length).flatMap((s) => [s.path.slice(6), ...s.bad.map((b) => `  BROKEN ${b}`), ...s.notes.map((n) => `  look at: ${n}`)]);
  return { text: [`${count(value.reduce((n, s) => n + s.many, 0), 'animation')} in ${count(value.length, 'scene')}, ${red ? `${count(red, 'fault')}` : 'none broken'}`, ...lines].join('\n'), red: red > 0 };
}

const PATH = { type: 'string', says: 'a scene, or a .tres with an AnimationLibrary', required: true };
const PLAYER = { type: 'string', says: 'the AnimationPlayer, by its path from the root of the scene; needed when there are several' };
const NAME = { type: 'string', says: 'like "walk"; "lib/walk" in a library that has a name', required: true };
const SCENE = { type: 'string', says: 'for a .tres: a scene that plays it, so that nodes and types are checked' };
const LENGTH = { type: 'number', says: 'seconds; without it the last key is the end', min: 0 };
const LOOP = { type: 'string', says: 'from the end back to the start, or back and forth', one_of: ['no', 'yes', 'pingpong', 'true', 'false'] };
const TRACKS = { type: 'array', items: 'object', says: 'what moves; help tool=animation op=make has all forms' };

export default {
  name: 'animation',
  says: 'Animations of an AnimationPlayer or of a library (.tres). A track: {"node":"Hero/Body","prop":"position","keys":[[0,[0,0]],[0.2,[0,-4],"out"]]}.',
  ops: {
    list: { says: 'All animations with length, loop and what they move.', args: { path: PATH, player: PLAYER, from: FROM }, example: { path: 'game/hero.tscn' }, reads: true, run: list },
    get: { says: 'One animation, in the words that make takes.', args: { path: PATH, name: NAME, player: PLAYER, from: FROM }, example: { path: 'game/hero.tscn', name: 'walk' }, reads: true, run: get },
    make: {
      says: 'A new animation; every track is checked against the scene.',
      more: `Moves cut from a sheet are made with resource op=frames. Times are seconds, nodes are said from the root of the scene ("." is the root). A track is one of
  {"node": "Hero/Body", "prop": "position", "keys": [[0, [0, 0]], [0.2, [0, -4], "out"]]}      ease to the next key: "in", "out", "in_out", "out_in" or a number
      "step": true jumps from key to key (texts, whole numbers and files do so by themselves), "smooth": true rounds the way
      prop may go deeper: "modulate:a", "material:shader_parameter/glow"
  {"node": ".", "call": [[0.1, "hit", [1]]]}                 calls a method with these values
  {"node": "Step", "sound": [[0.1, "res://sound/step.wav"]]}     on an AudioStreamPlayer
  {"node": "Door/Moves", "play": [[0, "open"]]}              another AnimationPlayer
  {"node": "Body", "prop": "position:x", "bezier": [[0, 5, [-0.1, 0], [0.1, 0]]]}      with handles
  {"node": "Rig/Skeleton3D:Hip", "turn": [[0, [0, 0, 0, 1]]]}      also "place", "scale", and "blend" for a shape
An animation called RESET holds how all looks at rest. Start one by itself: scene op=edit, set autoplay on the player.`,
      args: { path: PATH, name: NAME, length: LENGTH, loop: LOOP, tracks: { ...TRACKS, required: true }, player: PLAYER, scene: SCENE, over: { type: 'boolean', says: 'take the place of one with this name' } },
      example: { path: 'game/door.tscn', name: 'open', tracks: [{ node: 'Body', prop: 'position', keys: [[0, [0, 0]], [0.4, [0, -32], 'out']] }] }, runs: true, breaks: true, run: (ctx, args) => change(ctx, 'make', args),
    },
    set: {
      says: 'Changes length, loop, name or some tracks; a track takes the place of the one for the same thing, the others stay.',
      args: { path: PATH, name: NAME, length: LENGTH, loop: LOOP, tracks: TRACKS, to: { type: 'string', says: 'its new name' }, player: PLAYER, scene: SCENE },
      example: { path: 'game/hero.tscn', name: 'walk', loop: 'yes' }, runs: true, breaks: true, run: (ctx, args) => change(ctx, 'set', args),
    },
    remove: {
      says: 'Takes out an animation, or one track of it.',
      args: { path: PATH, name: NAME, track: { type: 'string', says: 'like "Hero/Body:position", as op list says it' }, player: PLAYER, scene: SCENE },
      example: { path: 'game/hero.tscn', name: 'old' }, runs: true, breaks: true, run: (ctx, args) => change(ctx, 'remove', args),
    },
    check: {
      says: 'Tracks whose node, property, method or sound is gone, and names that scripts play but nobody has. Without path all scenes.',
      args: { path: { ...PATH, required: undefined }, match: { type: 'string', says: 'only scenes like this: level/*' }, from: FROM }, example: { path: 'game/hero.tscn' }, runs: true, run: check,
    },
  },
};

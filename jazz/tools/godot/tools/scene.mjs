// Scenes without the editor: what is in them, new ones, changes step by step, and what is broken.
import { file, blank, look, rewrite } from '../lib/scenes.mjs';
import { glob, walk } from '../lib/files.mjs';
import { FROM, Refusal, count } from '../lib/words.mjs';

const SCENE = ['tscn'];
const ask = (ctx, path, data) => look(ctx, 'scene_read.gd', { path: file(ctx, path, SCENE).res, ...data });

async function tree(ctx, { path, node = '.', depth = 8, match = '', inside = false }) {
  const got = await ask(ctx, path, { do: 'tree', node, depth, match, inside });
  if (match && !got.lines.length) return `No node of ${path} has "${match}" in its name, type, script or group.`;
  return [
    ...got.lines,
    ...(got.wires.length ? ['signals:', ...got.wires.map((w) => `  ${w}`)] : []),
    ...(got.troubles.length ? ['broken (op check says more):', ...got.troubles.map((t) => `  ${t}`)] : []),
    ...(got.hidden && !match ? [`[${count(got.hidden, 'node')} inside instances not shown: inside=true]`] : []),
  ].join('\n');
}

async function get(ctx, { path, node = '.', prop = '' }) {
  const got = await ask(ctx, path, { do: 'get', node, prop });
  if (prop) return got.lines[0] ?? `${got.path} says nothing about "${prop}": it has the standard value.`;
  return [
    `${got.path}  ${got.type}${got.scene ? `  instance of ${got.scene}` : ''}${got.script ? `  script ${got.script}` : ''}${got.groups.length ? `  groups ${got.groups.join(', ')}` : ''}`,
    ...(got.lines.length ? got.lines.map((l) => `  ${l}`) : ['  all values are standard']),
    ...(got.free.length ? ['not set here:', ...got.free.map((l) => `  ${l}`)] : []),
    ...(got.wires.length ? ['signals:', ...got.wires.map((w) => `  ${w}`)] : []),
  ].join('\n');
}

const done = (got, first) => [first, ...got.said, ...got.notes.map((n) => `Note: ${n}`)].join('\n');

async function make(ctx, { path, type = 'Node2D', name = '', inherits = '', steps = [] }) {
  const it = blank(ctx, path, SCENE);
  const got = await rewrite(ctx, it, 'scene.gd', { type, name, from: inherits, steps });
  return done(got, `${path} is new.`);
}

async function edit(ctx, { path, steps }) {
  const got = await rewrite(ctx, file(ctx, path, SCENE), 'scene.gd', { steps });
  return done(got, got.same ? `${path} was already so.` : `${path} is saved, ${count(steps.length, 'step')}.`);
}

async function check(ctx, { path = '', match = '**' }) {
  const paths = path ? [file(ctx, path, SCENE).res] : walk(ctx.project).filter((f) => f.endsWith('.tscn')).filter(glob(match)).map((f) => `res://${f}`);
  if (!paths.length) throw new Refusal(`There is no scene${match === '**' ? '' : ` like ${match}`}.`);
  await ctx.imported();
  const { value } = await ctx.job('check.gd', { root: ctx.project, paths }, { inside: true, limit: 300_000 });
  const red = value.filter((s) => s.bad.length);
  const lines = value.filter((s) => s.bad.length || s.notes.length).flatMap((s) => [s.path.slice(6), ...s.bad.map((b) => `  BROKEN ${b}`), ...s.notes.map((n) => `  look at: ${n}`)]);
  return { text: [`${count(value.length, 'scene')}, ${red.length ? `${red.length} broken` : 'none broken'}`, ...lines].join('\n'), red: red.length > 0 };
}

const PATH = { type: 'string', says: 'the .tscn', required: true };
const NODE = { type: 'string', says: 'path from the root of the scene, like Hero/Body; "." is the root itself' };
const STEPS = { type: 'array', items: 'object', says: 'what to do, one after the other; help tool=scene op=edit lists them' };

export default {
  name: 'scene',
  says: 'Scenes: look, build, change, check. Steps are like {"do":"add","type":"Sprite2D","name":"Body","in":"Hero","set":{"position":[0,-8]}}.',
  ops: {
    tree: {
      says: 'All nodes with type, script, groups and signals.',
      args: { path: PATH, node: NODE, depth: { type: 'integer', says: 'how deep', min: 0 }, match: { type: 'string', says: 'only nodes with this in name, type, script or group' }, inside: { type: 'boolean', says: 'also the nodes inside instances' }, from: FROM },
      example: { path: 'game/main.tscn' }, reads: true, run: tree,
    },
    get: { says: 'All values of one node, its script variables and signals.', args: { path: PATH, node: NODE, prop: { type: 'string', says: 'only this one, in full' }, from: FROM }, example: { path: 'game/main.tscn', node: 'Hero' }, reads: true, run: get },
    new: {
      says: 'A new scene, with steps to fill it at once.',
      args: { path: PATH, type: { type: 'string', says: 'class of the root, a class_name too; Node2D' }, name: { type: 'string', says: 'name of the root' }, inherits: { type: 'string', says: 'a scene that this one builds on' }, steps: STEPS },
      example: { path: 'game/door.tscn', type: 'Area2D', name: 'Door' }, runs: true, run: make,
    },
    edit: {
      says: 'Changes a scene by steps: all of them or none.',
      more: `A step is an object with "do". A node is said by its path from the root: "Hero/Body"; "." is the root.
  add        type (a class_name too), name, in (its parent), at (place among its brothers, from 0), set, groups, script
  instance   scene, name, in, at, set, groups
  set        node, set: {"position": [1, 2], "shape:radius": 5, "speed": null}; null goes back to the standard
  remove     node          rename  node, name          move  node, in, at          duplicate  node, name, in, set
  attach     node, script, set          detach  node          group, ungroup  node, groups
  connect    node, signal, to, method, binds: [1, "a"], unbinds: 1, deferred: true, once: true          disconnect  node, signal, to, method
Values: [1, 2] a vector, "#ff8800" a colour, "res://art/hero.png" a file, {"new": "CircleShape2D", "radius": 6} a new resource inside the scene, "nearest" a choice, ["world", 2] layers or flags, "Hero/Body" a node. Paths, animation tracks and signals follow a node that is moved or renamed.`,
      args: { path: PATH, steps: { ...STEPS, required: true } },
      example: { path: 'game/main.tscn', steps: [{ do: 'set', node: 'Hero', set: { position: [40, 80] } }] }, runs: true, breaks: true, run: edit,
    },
    check: {
      says: 'What is broken: files, scripts, signals, values and paths that are gone. Without path all scenes.',
      args: { path: { ...PATH, required: undefined }, match: { type: 'string', says: 'only scenes like this: level/*' }, from: FROM },
      example: { path: 'game/main.tscn' }, runs: true, run: check,
    },
  },
};

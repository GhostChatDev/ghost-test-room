// What the studio gives: a new game from a starter, the check of everything, its kits and the shelf with outside add-ons.
import { existsSync, readFileSync, readdirSync, realpathSync, rmSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { store } from '../lib/files.mjs';
import { blank, wasImported } from '../lib/godot.mjs';
import { copyIn, hash, kitsOf, KITS, withNeeds } from '../lib/kits.mjs';
import { Misread, Refusal, meant } from '../lib/words.mjs';

const json = (path) => JSON.parse(readFileSync(path, 'utf8'));
const facts = (project) => (existsSync(join(project, 'studio.json')) ? json(join(project, 'studio.json')) : { kits: {}, slow: [] });

function starters(studio) {
  const home = join(studio, 'starters');
  return Object.fromEntries(readdirSync(home).filter((k) => existsSync(join(home, k, 'starter.json'))).map((k) => [k, json(join(home, k, 'starter.json'))]));
}

const kinds = (ctx) => Object.entries(starters(ctx.studio)).map(([kind, s]) => `${kind}: ${s.says}`).join('\n');

/** tools/studio.gd does the work, here as in a shell; its lines are the answer. */
async function command(ctx, script, words, project, from = blank()) {
  const said = await ctx.godot(['-s', script, '--', ...words], {
    project: from, limit: 1_500_000,
    onText: (text) => { const last = /^(?:ok|RED) +(.*)$/m.exec(text); if (last) ctx.progress(last[1]); },
  });
  const text = said.out.split(/\r?\n/).filter((line) => !/^Godot Engine v/.test(line)).join('\n').trim();
  const own = said.errors.filter((e) => e.file.endsWith('studio.gd'));
  if (said.late) return { text: `${text}\nStopped: it took longer than 25 minutes.`, red: true };
  if (project && existsSync(join(project, '.godot'))) wasImported(realpathSync.native(project));
  return { text: [text, ...own.map((e) => `${e.file}:${e.line} ${e.text}`)].join('\n'), red: said.code !== 0 || own.length > 0 };
}

async function make(ctx, { kind, folder, title = '', kits: more = [] }) {
  const all = Object.keys(starters(ctx.studio));
  if (!all.includes(kind)) throw new Misread(`There is no kind "${kind}".${meant(kind, all)} There is: ${all.join(', ')}.`);
  ctx.progress('making the game');
  const home = resolve(ctx.cwd, folder);
  return command(ctx, join(ctx.studio, 'tools', 'studio.gd'), ['new', kind, home, title, ...(more.length ? [`kits=${more.join(',')}`] : [])], home);
}

function check(ctx, { words = '' }) {
  const own = join(ctx.project, 'tools', 'studio.gd');
  return command(ctx, existsSync(own) ? own : join(ctx.studio, 'tools', 'studio.gd'), ['check', ctx.project, ...words.split(/[\s,]+/).filter(Boolean)], ctx.project);
}

/** `foe` and `hero` of tools/studio.gd work on the game they run in. */
function add(ctx, { what, name, like }) {
  const own = join(ctx.project, 'tools', 'studio.gd');
  if (!existsSync(join(ctx.project, 'game', 'cast.gd'))) throw new Refusal('This game has no game/cast.gd. It works in a new side-action game.');
  return command(ctx, own, [what, name, ...(like ? [like] : [])], ctx.project, ctx.project);
}

function kits(ctx) {
  const there = ctx.maybe ? facts(ctx.maybe).kits : {};
  return Object.entries(kitsOf(ctx.studio)).map(([name, k]) => {
    const mine = there[name] ? `  [in this game${there[name].version === k.version ? '' : `: ${there[name].version}`}]` : '';
    return `${name} ${k.version}: ${k.says}${k.needs?.length ? ` Needs ${k.needs.join(', ')}.` : ''}${mine}`;
  }).join('\n');
}

function kitAdd(ctx, { kit }) {
  const all = kitsOf(ctx.studio), about = facts(ctx.project);
  if (!all[kit]) throw new Misread(`There is no kit "${kit}".${meant(kit, Object.keys(all))} There is: ${Object.keys(all).join(', ')}.`);
  const wanted = withNeeds(all, [kit]);
  const fresh = wanted.filter((k) => !about.kits?.[k]);
  const other = wanted.filter((k) => about.kits?.[k] && about.kits[k].version !== all[k].version).map((k) => `${k} stays at ${about.kits[k].version}; the studio has ${all[k].version}.`);
  if (!fresh.length) return [`${kit} is in this game already.`, ...other].join('\n');
  const homes = fresh.map((k) => ctx.toWrite(`kit/${k}`));
  const taken = homes.findIndex((home) => existsSync(home));
  if (taken >= 0) throw new Refusal(`kit/${fresh[taken]} is there, but studio.json does not know it. Take the folder away first, or keep it as your own.`);
  const done = [];
  try {
    about.kits ??= {};
    for (const [i, k] of fresh.entries()) {
      copyIn(join(ctx.studio, KITS, k), homes[i]);
      done.push(homes[i]);
      about.kits[k] = { version: all[k].version, sha256: hash(homes[i]) };
      about.slow = [...new Set([...(about.slow ?? []), ...(all[k].slow ?? [])])];
    }
    store(join(ctx.project, 'studio.json'), `${JSON.stringify(about, null, '\t')}\n`);
  } catch (error) {
    for (const home of done) rmSync(home, { recursive: true, force: true });
    throw error;
  }
  return [`In kit/ now: ${fresh.map((k) => `${k} ${all[k].version}`).join(', ')}. They stay unchanged; your own rules go into game/.`, ...other, `Not tried yet in this game: studio op=check words=kit/${kit}`].join('\n');
}

/** The shelf is tools/shelf.gd: the same words, the same licences, the same sums as in a shell. */
const shelf = (ctx, words, project = '') => command(ctx, join(ctx.studio, 'tools', 'studio.gd'), words, project);

const shelfList = (ctx, { words = '' }) => shelf(ctx, ['shelf', ...words.split(/[\s,]+/).filter(Boolean)]);

function shelfAdd(ctx, { item }) {
  ctx.progress(`adding ${item}`);
  return shelf(ctx, ['add', item, ctx.project], ctx.project);
}

const WHICH = { type: 'string', says: 'its name', required: true };

export default {
  name: 'studio',
  says: 'Makes a new game that plays, checks it, adds kits and foes.',
  ops: {
    kinds: { says: 'Kinds of game that `new` can start.', args: {}, example: {}, reads: true, run: kinds },
    new: {
      says: 'Makes a new game that can be played, in an empty folder or a repository with only README, licence, .gitignore. About 15 seconds; then op check.',
      args: { kind: { type: 'string', says: 'one of kinds', required: true }, folder: { type: 'string', says: 'a new folder, seen from where you are', required: true }, title: { type: 'string', says: 'name of the game' }, kits: { type: 'array', items: 'string', says: 'more kits than this kind has: pic,rig' } },
      example: { kind: 'side-action', folder: '../my-game', title: 'My Game' }, runs: true, run: make,
    },
    check: {
      says: 'Imports, reads all code and scenes, runs all tests, compares the kits. Before every pull request.',
      args: { words: { type: 'string', says: 'only tests with one of these words in their path' } },
      example: { words: 'rules' }, runs: true, narrow: 'Say words= for fewer tests.', run: check,
    },
    add: {
      says: 'One more foe or hero.',
      args: { what: { type: 'string', says: 'foe or hero', one_of: ['foe', 'hero'], required: true }, name: { type: 'string', says: 'the new one', required: true }, like: { type: 'string', says: 'foe: flyer, shooter; hero: a weapon' } },
      example: { what: 'foe', name: 'bat', like: 'flyer' }, runs: true, run: add,
    },
    kits: { says: 'Our tested building blocks, what they need, and which ones this game has.', args: {}, example: {}, reads: true, run: kits },
    kit_add: { says: 'Copies a kit into kit/, with the ones it needs.', args: { kit: WHICH }, example: { kit: 'look' }, run: kitAdd },
    shelf: {
      says: 'Tried things of other people: bodies, moves, shaders, pictures, add-ons. All their words must fit; one name shows how it is used.',
      args: { words: { type: 'string', says: 'water, or: body, or a name' } }, example: { words: 'behaviour trees' }, reads: true, narrow: 'Say words.', run: shelfList,
    },
    shelf_add: {
      says: 'Puts one into the game, with its licence, its thanks and its lines in project.godot. Some add-ons are fetched from their maker first.',
      args: { item: { type: 'string', says: 'its name on the shelf', required: true } }, example: { item: 'knight' }, runs: true, net: true, run: shelfAdd,
    },
  },
};

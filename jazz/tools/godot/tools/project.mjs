// The project itself: its settings, inputs, autoloads, files, the import and the export.
import { existsSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { BROKEN } from '../lib/broken.mjs';
import * as exports from '../lib/exports.mjs';
import { glob, walk } from '../lib/files.mjs';
import { shown } from '../lib/log.mjs';
import { ask, change } from '../lib/settings.mjs';
import { fileOf } from '../lib/uids.mjs';
import { FROM, Misread, Refusal, count, meant } from '../lib/words.mjs';

const plain = (text) => (/^"[^"\\]*"$/.test(text) ? text.slice(1, -1) || '(empty)' : text);
const kitsOf = (project) => { try { return JSON.parse(readFileSync(join(project, 'studio.json'), 'utf8')).kits ?? {}; } catch { return {}; } };

async function info(ctx) {
  const about = await ask(ctx, 'info');
  const files = walk(ctx.project);
  const ends = Object.entries(files.reduce((all, f) => { const e = f.split('.').at(-1); all[e] = (all[e] ?? 0) + 1; return all; }, {})).filter(([e]) => !['uid', 'import'].includes(e)).sort((a, b) => b[1] - a[1]);
  const main = about['application/run/main_scene'];
  const kits = Object.entries(kitsOf(ctx.project)).map(([name, k]) => `${name} ${k.version}`);
  const get = (name) => about[name];
  return [
    `${get('application/config/name') || 'no name'}${get('application/config/version') ? ` ${get('application/config/version')}` : ''}  (${ctx.project})`,
    `main scene: ${main ? fileOf(ctx.project, main) || `${main} IS MISSING` : 'none'}`,
    `picture: ${get('display/window/size/viewport_width')} x ${get('display/window/size/viewport_height')}, stretch ${get('display/window/stretch/mode')}, ${get('display/window/stretch/aspect')}; ${get('physics/common/physics_ticks_per_second')} steps a second`,
    `renderer: ${get('rendering/renderer/rendering_method')}${get('rendering/renderer/rendering_method.mobile') ? `, on phones ${get('rendering/renderer/rendering_method.mobile')}` : ''}; textures ${['nearest (pixels stay sharp)', 'linear', 'linear mipmap', 'nearest mipmap'][get('rendering/textures/canvas_textures/default_texture_filter')]}`,
    `autoloads: ${Object.entries(about.loads).map(([n, p]) => `${n} = ${String(p).replace(/^\*/, '')}`).join(', ') || 'none'}`,
    `inputs: ${about.inputs.map((i) => i.name).join(', ') || 'none of its own'}`,
    `kits: ${kits.join(', ') || 'none in studio.json'}`,
    `tests: ${files.filter((f) => /(^|\/)test_[^/]*\.gd$/.test(f)).length} files (tool test, op list)`,
    `files: ${ends.map(([e, n]) => `${n} ${e}`).slice(0, 12).join(', ')}`,
    `Godot here: ${about.version}; export presets: ${existsSync(join(ctx.project, 'export_presets.cfg')) ? 'yes' : 'none'}; import: ${existsSync(join(ctx.project, '.godot')) ? 'was done' : 'never done'}`,
  ].join('\n');
}

async function get(ctx, { name = '' }) {
  const names = name.split(',').map((n) => n.trim());
  const all = await ask(ctx, 'read', { names });
  if (!all.length) return `The file sets nothing below "${name}"; every setting there has its standard value.`;
  return all.map((s) => `${s.name} = ${plain(s.text)}${s.set ? (s.standard && s.standard !== s.text ? `   (standard ${plain(s.standard)})` : '') : '   (standard, not in the file)'}${s.choices && !name.endsWith('/') ? `\n    ${s.type}, one of: ${s.choices}` : ''}`).join('\n');
}

async function set(ctx, { name, value, values, reset, fresh = false }) {
  if (values && (name || value !== undefined)) throw new Misread('Either name and value, or values.');
  const all = values ?? (name && value !== undefined ? { [name]: value } : {});
  if (reset ? !name || value !== undefined || values : !Object.keys(all).length) throw new Misread(reset ? 'reset=true goes with a name alone.' : 'Say name and value, or values.');
  if (reset) await ask(ctx, 'read', { names: [name] });                    // a name that is wrong is said
  const changes = reset ? { [name]: null } : await ask(ctx, 'text', { values: all, fresh });
  if (Object.keys(changes).some((n) => n.startsWith('input/') || n.startsWith('autoload/'))) throw new Misread('For these there are ops of their own: input_set, input_remove, autoload_set, autoload_remove.');
  const did = await change(ctx, changes);
  return `${did ? 'project.godot now has' : 'It was already so'}:\n${Object.entries(changes).map(([n, t]) => `${n}${t === null ? ' back to its standard value' : ` = ${plain(t)}`}`).join('\n')}`;
}

async function inputs(ctx, { all = false }) {
  const about = await ask(ctx, 'info');
  const list = about[all ? 'all_inputs' : 'inputs'];
  if (!list.length) return 'No actions of its own yet. Make one: op input_set. The ones built into Godot (ui_accept ...): all=true.';
  return list.map((i) => `${i.name}: ${i.keys.join(', ') || 'no keys'}${i.dead !== 0.2 ? `   (dead zone ${i.dead})` : ''}${all && !i.own ? '   (built in)' : ''}`).join('\n');
}

async function inputSet(ctx, { action, keys, dead, add = false }) {
  const said = await ask(ctx, 'input', { action, keys, dead: dead ?? null, add, take: false });
  await change(ctx, { [`input/${action}`]: said.text });
  return `${action}: ${said.names.join(', ') || 'no keys'}\nIn code: Input.is_action_pressed("${action}")`;
}

async function inputRemove(ctx, { action, keys }) {
  const own = (await ask(ctx, 'info')).inputs.map((i) => i.name);
  if (!own.includes(action)) throw new Refusal(`The project has no action "${action}".${meant(action, own)} It has: ${own.join(', ') || 'none'}.`);
  if (!keys?.length) { await change(ctx, { [`input/${action}`]: null }); return `${action} is gone.`; }
  const said = await ask(ctx, 'input', { action, keys, dead: null, add: false, take: true });
  await change(ctx, { [`input/${action}`]: said.text });
  return `${action}: ${said.names.join(', ') || 'no keys left'}`;
}

async function autoloadSet(ctx, { name, path }) {
  if (!/^[A-Za-z_]\w*$/.test(name)) throw new Misread(`"${name}" can not be a name in code. Letters, digits and _, for example Game.`);
  const file = fileOf(ctx.project, path);
  if (!file || !/\.(gd|tscn|scn)$/.test(file)) throw new Refusal(file ? `${file} is no script and no scene.` : `There is no file ${path}.`);
  ctx.toWrite(file);
  const base = file.endsWith('.gd') && (/^extends\s+(\w+)/m.exec(readFileSync(join(ctx.project, file), 'utf8'))?.[1] ?? 'RefCounted');
  if (['RefCounted', 'Resource', 'Object'].includes(base)) throw new Refusal(`${file} is a ${base}; an autoload must be a Node. Write "extends Node" in it, or use it by class_name without an autoload.`);
  const twin = walk(ctx.project).find((f) => f.endsWith('.gd') && new RegExp(`^class_name\\s+${name}\\b`, 'm').test(readFileSync(join(ctx.project, f), 'utf8')));
  if (twin) throw new Refusal(`${twin} already has class_name ${name}, and Godot allows a name only once. Take another name for the autoload.`);
  await change(ctx, { [`autoload/${name}`]: `"*res://${file}"` });
  return `${name} = res://${file}. Everywhere in code: ${name}.something`;
}

async function autoloadRemove(ctx, { name }) {
  const own = Object.keys((await ask(ctx, 'info')).loads);
  if (!own.includes(name)) throw new Refusal(`There is no autoload "${name}".${meant(name, own)} There is: ${own.join(', ') || 'none'}.`);
  await change(ctx, { [`autoload/${name}`]: null });
  const users = walk(ctx.project).filter((f) => f.endsWith('.gd') && new RegExp(`\\b${name}\\.`).test(readFileSync(join(ctx.project, f), 'utf8')));
  return `${name} is no autoload any more; the file is still there.${users.length ? ` Still used in: ${users.slice(0, 10).join(', ')}` : ''}`;
}

function files(ctx, { match = '**' }) {
  const list = walk(ctx.project).filter(glob(match)).filter((f) => match !== '**' || !/\.(uid|import)$/.test(f));
  if (!list.length) return `No file is like ${match}.`;
  return `${list.map((f) => `${f}  ${statSync(join(ctx.project, f)).size}`).join('\n')}\n${count(list.length, 'file')}; the number is the size in bytes`;
}

const TEXTS = /\.(gd|tscn|tres|godot|cfg|md|json|txt|csv|gdshader|gdshaderinc|import|svg|po|cs|xml|html)$/;

function search(ctx, { text, match = '**', pattern = false }) {
  let shape;
  try { shape = new RegExp(pattern ? text : text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i'); } catch (error) { throw new Misread(`That is no right pattern: ${error.message}`); }
  const out = [];
  for (const file of walk(ctx.project).filter((f) => TEXTS.test(f) && (match !== '**' || !f.endsWith('.import'))).filter(glob(match))) {
    readFileSync(join(ctx.project, file), 'utf8').split(/\r?\n/).forEach((line, i) => { if (shape.test(line)) out.push(`${file}:${i + 1}: ${line.trim().slice(0, 200)}`); });
  }
  return out.length ? `${out.join('\n')}\n${count(out.length, 'line')}` : `Nothing has "${text}"${match === '**' ? '' : ` in ${match}`}.`;
}

async function doImport(ctx, { again = false }) {
  const errors = await ctx.imported({ force: again });
  if (errors === null) return 'Nothing new since the last import. All again: again=true';
  return errors.length ? { text: `Imported, with ${count(errors.length, 'error')}:\n${shown(errors, 20)}`, red: true } : 'Imported, no errors. Code is not read by an import; studio op=check does that.';
}

const ACTION = { type: 'string', says: 'name of the action', required: true };
const NAME = { type: 'string', says: 'the name in code', required: true };

export default {
  name: 'project',
  says: 'Settings, keys, autoloads, files, text search, import, export.',
  ops: {
    info: { says: 'Name, main scene, picture, renderer, autoloads, inputs, kits, tests, files.', args: {}, example: {}, reads: true, run: info },
    get: {
      says: 'One setting with its choices, or all the file sets below a word that ends with /.',
      args: { name: { type: 'string', says: 'whole name; several with a comma; "display/" for all below; nothing for all' }, from: FROM },
      example: { name: 'display/window/stretch/mode' }, reads: true, run: get,
    },
    set: {
      says: 'Changes settings; all of them or none. The rest of project.godot stays as it is.',
      more: 'The value gets the type of the setting: numbers, true, texts, "#1b1c2e" for a colour, [0, 1] for a vector, the name of a choice ("Nearest"). A name that Godot does not know is refused, with names like it.',
      args: {
        name: { type: 'string', says: 'whole name of the setting' }, value: { type: 'any', says: 'its new value' }, values: { type: 'object', says: 'several: {"name": value}' },
        reset: { type: 'boolean', says: 'takes the line out: back to the standard value' }, fresh: { type: 'boolean', says: 'allows a new setting of your own' },
      },
      example: { name: 'display/window/size/viewport_width', value: 640 }, breaks: true, run: set,
    },
    inputs: { says: 'Actions with their keys and buttons.', args: { all: { type: 'boolean', says: 'the ones built into Godot too' }, from: FROM }, example: {}, reads: true, run: inputs },
    input_set: {
      says: 'Makes an action or gives it other keys and buttons.',
      more: 'Names: space, a, left, enter, f1, ctrl+s; mouse_left, mouse_wheel_up; pad_a, pad_b, pad_x, pad_y, pad_start, pad_left_shoulder, pad_up; a stick in one direction pad_left_x-, pad_left_y+; pad_right_trigger. Letters mean the place on the keyboard, so WASD is right on every layout.',
      args: { action: ACTION, keys: { type: 'array', items: 'string', says: 'plain names, see above', required: true }, dead: { type: 'number', says: 'dead zone of a stick', min: 0, max: 1 }, add: { type: 'boolean', says: 'keeps the keys it has' } },
      example: { action: 'jump', keys: ['space', 'pad_a'] }, breaks: true, run: inputSet,
    },
    input_remove: { says: 'Removes an action, or only some of its keys.', args: { action: ACTION, keys: { type: 'array', items: 'string', says: 'only these' } }, example: { action: 'jump' }, breaks: true, run: inputRemove },
    autoload_set: { says: 'Makes a script or scene an autoload: there from the start, reachable everywhere by its name.', args: { name: NAME, path: { type: 'string', says: 'the .gd or .tscn', required: true } }, example: { name: 'Game', path: 'game/game.gd' }, breaks: true, run: autoloadSet },
    autoload_remove: { says: 'Takes an autoload out; the file stays.', args: { name: NAME }, example: { name: 'Game' }, breaks: true, run: autoloadRemove },
    files: { says: 'Files with sizes.', args: { match: { type: 'string', says: 'only like this: *.tscn, game/**, **/*.{gd,tscn}' }, from: FROM }, example: { match: 'game/**' }, reads: true, run: files },
    search: { says: 'Lines that have a text, big or small letters alike.', args: { text: { type: 'string', says: 'what to look for', required: true }, match: { type: 'string', says: 'only in files like this' }, pattern: { type: 'boolean', says: 'text is a regular expression' }, from: FROM }, example: { text: 'move_and_slide', match: '*.gd' }, reads: true, run: search },
    import: { says: 'Lets Godot import pictures, sounds and class names, when something is new. Other tools do it by themselves.', args: { again: { type: 'boolean', says: 'also when nothing is new' } }, example: {}, runs: true, run: doImport },
    broken: BROKEN,
    exports: { says: 'Export presets, where they go, and whether their templates are there.', args: {}, example: {}, reads: true, run: exports.list },
    export: {
      says: 'Exports the game and looks whether it is really there.',
      args: { preset: { type: 'string', says: 'name of the preset', required: true }, to: { type: 'string', says: 'file inside the project' }, debug: { type: 'boolean', says: 'with debug template' }, pack: { type: 'boolean', says: 'only the data (.pck or .zip); needs no template' } },
      example: { preset: 'Web', to: 'build/index.html' }, runs: true, breaks: true, run: exports.make,
    },
  },
};

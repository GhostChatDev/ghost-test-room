// The editor that a person has open: what they see and have selected, and changes they can take back with Ctrl+Z.
import { existsSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { ask, editors } from '../lib/editor.mjs';
import { cache, mark } from '../lib/files.mjs';
import { res } from '../lib/paths.mjs';
import { ask as setting, change } from '../lib/settings.mjs';
import { Misread, Refusal, count } from '../lib/words.mjs';

const LINK = fileURLToPath(new URL('../editor-link/plugin.cfg', import.meta.url));
const KEY = 'editor_plugins/enabled';

const plain = (path) => path.replace(/^res:\/\//, '');
const list = (paths) => paths.map((p) => plain(p) || 'a new scene without a file').join(', ');

async function enabled(ctx) {
  const { text } = (await setting(ctx, 'read', { names: ['editor_plugins/'] })).find((s) => s.name === KEY) ?? {};
  return [...(text ?? '').matchAll(/"((?:[^"\\]|\\.)*)"/g)].map((m) => JSON.parse(m[0]));
}

const written = (plugins) => (plugins.length ? `PackedStringArray(${plugins.map((p) => JSON.stringify(p)).join(', ')})` : null);

async function on(ctx) {
  const there = relative(ctx.project, LINK);
  if (there.startsWith('..')) throw new Refusal('This game has no copy of tools/godot in it, and the editor can only load a plugin from inside. studio op=new puts it into a new game; into an old one copy the folder tools/godot.');
  const link = res(ctx.project, LINK), plugins = await enabled(ctx);
  if (!plugins.includes(link)) await change(ctx, { [KEY]: written([...plugins, link]) });
  if (editors(ctx.project).length) return 'The link is on, and an editor with it is open.';
  return 'The link is on in project.godot. Now the person opens the game in Godot; an editor that is open already needs Project > Reload Current Project.';
}

async function off(ctx) {
  const plugins = await enabled(ctx), rest = plugins.filter((p) => !p.endsWith('/editor-link/plugin.cfg'));
  if (rest.length === plugins.length) return 'The link was not on.';
  await change(ctx, { [KEY]: written(rest) });
  return `The link is out of project.godot.${editors(ctx.project).length ? ' The editor that is open keeps it until it is closed.' : ''}`;
}

async function state(ctx) {
  const s = (await ask(ctx, { op: 'state' })).ok;
  const out = [`Godot ${s.godot}, ${s.scene ? `in front: ${plain(s.scene)} (root ${s.root})` : s.root ? `in front: a new scene without a file (root ${s.root})` : 'no scene open'}, ${count(s.selected, 'node')} selected`];
  if (s.open.length > 1) out.push(`Open: ${list(s.open)}`);
  if (s.script) out.push(`Script: ${plain(s.script)}`);
  out.push(s.unsaved.length + s.scripts.length ? `Not saved: ${list([...s.unsaved, ...s.scripts])}` : 'All is saved.');
  if (s.newer.length) out.push(`Newer on disk than in the editor: ${list(s.newer)}. editor op=reload`);
  if (s.playing) out.push(`Playing: ${plain(s.playing)}`);
  return out.join('\n');
}

async function selection(ctx) {
  const s = (await ask(ctx, { op: 'selection' })).ok;
  const out = s.nodes.flatMap((n) => [
    `${n.path === '.' ? `. (the root, ${n.name})` : n.path}   ${n.type}${n.script ? `, ${plain(n.script)}` : ''}${n.scene ? `, is the scene ${plain(n.scene)}` : ''}`,
    ...Object.entries(n.values).map(([name, value]) => `    ${name} = ${plain(value)}`),
  ]);
  if (out.length) out.unshift(`In ${plain(s.scene) || 'a new scene without a file'}:`); else out.push('No node is selected.');
  if (s.files.length) out.push(`Files: ${list(s.files)}`);
  if (s.code) out.push(`Script: ${plain(s.code.file)}:${s.code.line}`, ...(s.code.text ? ['Selected text:', s.code.text] : []));
  return out.join('\n');
}

/** The scene as the editor names it. */
function scene(ctx, path) {
  const file = ctx.toWrite(path);
  if (!/\.(tscn|scn)$/.test(file)) throw new Misread(`${path} is no scene.`);
  if (!existsSync(file)) throw new Refusal(`There is no scene ${path}.`);
  return res(ctx.project, file);
}

async function open(ctx, { path, node = '' }) {
  await ask(ctx, { op: 'open_scene', path: scene(ctx, path), node });
  return `${plain(path)} is in front${node ? `, ${node} is selected` : ''}.`;
}

async function reload(ctx) {
  const { scenes, kept, gone, scripts } = (await ask(ctx, { op: 'reload' })).ok;
  const out = [scenes.length ? `Read again: ${list(scenes)}. Their undo lists begin anew.` : 'No open scene was older than its file.'];
  if (kept.length) out.push(`Left alone, for they have changes that are not saved: ${list(kept)}. The person must save or close them.`);
  if (gone.length) out.push(`Open, but the file is gone: ${list(gone)}`);
  if (scripts.length) out.push(`Scripts were not read again, for these are not saved: ${list(scripts)}`);
  return { text: out.join('\n'), red: kept.length + scripts.length > 0 };
}

async function edit(ctx, { path, steps }) {
  const { said, notes } = (await ask(ctx, { op: 'edit', path: scene(ctx, path), steps })).ok;
  return [...said, ...notes.map((n) => `Note: ${n}`), 'Not saved yet. The person takes it back with one Ctrl+Z, you with editor op=undo.'].join('\n');
}

const undo = async (ctx) => `Taken back: ${(await ask(ctx, { op: 'undo' })).ok.replace(/^AI: /, '')}`;
const save = async (ctx, { path }) => { await ask(ctx, { op: 'save', path: scene(ctx, path) }); return `${plain(path)} is saved, with all that the person changed in it.`; };

async function shot(ctx) {
  const { ok, size } = await ask(ctx, { op: 'shot' });
  const folder = join(cache('pictures'), mark(ctx.project)), name = `editor-${Date.now()}.png`;
  writeFileSync(join(cache(join('pictures', mark(ctx.project))), name), Buffer.from(ok, 'base64'));
  for (const old of readdirSync(folder).filter((f) => f.startsWith('editor-')).sort().slice(0, -5)) rmSync(join(folder, old), { force: true });
  return { text: `The editor, ${size.join(' x ')}. Dialogs in windows of their own are not in it.`, pictures: [join(folder, name)] };
}

const PATH = { type: 'string', says: 'the scene, game/room.tscn', required: true };

export default {
  name: 'editor',
  says: 'The Godot editor a person has open, only when they ask: see, change with undo.',
  ops: {
    on: { says: 'Switches our small plugin on in project.godot. Only when the person asks for it.', more: 'It listens on this computer only, for whoever can read the files of this user. It does nothing in an import or an export.', args: {}, example: {}, breaks: true, run: on },
    off: { says: 'Takes the plugin out of project.godot.', args: {}, example: {}, breaks: true, run: off },
    state: { says: 'Which scenes and scripts are open, what is not saved, what is newer on disk.', args: {}, example: {}, reads: true, run: state },
    selection: { says: 'What the person points at: nodes with their changed values, files, the line and the selected text in a script.', args: {}, example: {}, reads: true, run: selection },
    open_scene: { says: 'Brings a scene to the front, and selects a node in it for the person to see.', args: { path: PATH, node: { type: 'string', says: 'a node, Hero/Sprite' } }, example: { path: 'game/main.tscn', node: 'Hero' }, runs: true, run: open },
    reload: { says: 'After you changed files: the editor imports and reads what is newer on disk.', more: 'A scene or script with changes that are not saved is left alone, and told.', args: {}, example: {}, runs: true, run: reload },
    edit: {
      says: 'Changes the scene in front by steps, all or none; one Ctrl+Z takes them back. It is not saved.',
      more: `Steps, with the words of scene op=edit:
  {"do": "add", "type": "Sprite2D", "name": "Coin", "in": "Hero", "at": 0, "set": {...}, "script": "game/coin.gd"}
  {"do": "instance", "scene": "game/foe.tscn", "name": "Foe2", "in": ".", "set": {"position": [80, 40]}}
  {"do": "set", "node": "Hero", "set": {"modulate": "#ff8800", "texture": "res://art/hero.png"}}
  {"do": "remove" | "rename" | "move", "node": "Hero/Coin", "name": "Gem", "in": "Foe2", "at": 1}
  {"do": "attach", "node": "Hero", "script": "game/hero.gd", "set": {"speed": 90}}
A resource inside the scene: {"new": "CircleShape2D", "radius": 6}. Signals and groups: scene op=edit on the saved file, then reload.`,
      args: { path: PATH, steps: { type: 'array', items: 'object', says: 'the steps, see above', required: true } },
      example: { path: 'game/main.tscn', steps: [{ do: 'set', node: 'Hero', set: { position: [40, 80] } }] }, runs: true, run: edit,
    },
    undo: { says: 'Takes back your last edit, if nothing was changed after it.', args: {}, example: {}, runs: true, run: undo },
    save: { says: 'Saves the scene in front, also what the person changed in it.', args: { path: PATH }, example: { path: 'game/main.tscn' }, breaks: true, runs: true, run: save },
    shot: { says: 'A picture of the whole editor window.', args: {}, example: {}, reads: true, run: shot },
  },
};

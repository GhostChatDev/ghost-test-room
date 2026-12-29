// project broken: what files say about each other, and what is not there. The texts are read here; Godot then loads what is there.
//   links(project)     [{ from: 'game/main.tscn', line, to: 'res://hero.tscn', uid, sure, looks, asked }]
//     sure: Godot needs it, no text that only looks so      looks: this place asks first whether it is there, or makes it      asked: the line of the
//     same script that asks, when it is in another function
//   unused(project, links)      files that nothing leads to, from the main scene, the autoloads and the tests on
//   BROKEN             the op, for tools/project.mjs
import { existsSync, readFileSync } from 'node:fs';
import { dirname, join, posix } from 'node:path';
import { walk } from './files.mjs';
import { modelOf } from './model.mjs';
import { uids } from './uids.mjs';
import { FROM, count } from './words.mjs';

const TEXT = /\.(gd|tscn|tres|gdshader|gdshaderinc|godot|cfg|json|import)$/;
const NEEDS = /(?:\b(?:pre)?load\w*\(\s*|\bextends\s+|\bchange_scene_to_file\(\s*|#include\s+|\[ext_resource\b.*\bpath=)&?$/;
const AT_ONCE = /(?:\bpreload\(\s*|\bextends\s+)&?$/;                                                                    // read with the script, so no question before it helps
const ASKS = /\b(?:file_|dir_)?exists(?:_absolute)?\(\s*&?"((?:res|uid):\/\/[^"]*)"/g;
const LOOKS = /\b((?:file_|dir_)?exists\w*|open|save\w*|remove\w*|rename\w*|copy\w*|make_dir\w*)\s*\(/;             // the code itself looks whether it is there, or makes it

/** The code of a line without its comment; a # inside of a text stays. */
const code = (line) => /^(?:[^"'#]|"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')*/.exec(line)[0];

export function links(project) {
  const out = [];
  for (const from of walk(project).filter((f) => TEXT.test(f))) {
    const script = from.endsWith('.gd');
    const lines = readFileSync(join(project, from), 'utf8').split(/\r?\n/);
    let at = 0;
    const part = lines.map((l) => (/^\s*(?:static\s+)?func\s+\w/.test(l) ? ++at : at));                               // which function a line belongs to
    const asks = script ? lines.flatMap((l, i) => [...code(l).matchAll(ASKS)].map((hit) => ({ path: hit[1], line: i + 1, part: part[i] }))) : [];
    const quoted = /&?"\*?((?:res|uid):\/\/[^"\n]*)"/g;
    lines.forEach((whole, i) => {
      if (from.endsWith('.import') && !/^source_file=/.test(whole)) return;
      const line = script ? code(whole) : whole;
      const ext = line.startsWith('[ext_resource');
      const uid = ext ? /\buid="(uid:[^"]*)"/.exec(line)?.[1] ?? '' : '';
      for (const hit of line.matchAll(quoted)) {
        if (ext && hit[1] === uid) continue;
        const before = line.slice(0, hit.index);
        const setting = from === 'project.godot' && /^(run\/main_scene|config\/icon|\w+)=/.test(line);
        const asked = AT_ONCE.test(before) ? [] : asks.filter((a) => a.path === hit[1]);
        const looks = script && !AT_ONCE.test(before) && (LOOKS.test(line) || asked.some((a) => a.part === part[i]));
        out.push({ from, line: i + 1, to: hit[1], uid, sure: !/%|\{/.test(hit[1]) && (ext || NEEDS.test(before) || setting), looks, asked: asked[0]?.line });
      }
      if (script) for (const hit of line.matchAll(/(?:\bpreload\(\s*|\bload\(\s*|^extends\s+)"(?!\w+:\/\/)([^"%{]+)"/g)) out.push({ from, line: i + 1, to: `res://${posix.join(dirname(from), hit[1])}`, uid: '', sure: true });
    });
  }
  for (const from of walk(project).filter((f) => /\.(glb|gltf)$/.test(f))) {
    for (const file of modelOf(readFileSync(join(project, from)))?.beside ?? []) out.push({ from, line: 0, to: `res://${posix.join(dirname(from), file)}`, uid: '', sure: true });
  }
  return out;
}

const at = (link) => (link.line ? `${link.from}:${link.line}` : link.from);

/** The file a link means, or ''. A path with %s or a folder in it means all that fit. */
function goals(project, known, files, link) {
  if (link.to.startsWith('uid://')) return known.has(link.to) ? [known.get(link.to)] : [];
  const path = link.to.replace(/^res:\/+/, '').split('::')[0];
  if (files.has(path)) return [path];
  if (/%|\{|\/$/.test(path) || !/\.\w+$/.test(path)) {
    const shape = new RegExp(`^${path.replace(/[.*+?^$()|[\]\\]/g, '\\$&').replace(/%0?\d*[sdif]|\{[^}]*\}/g, '.*')}${/\.\w+$/.test(path) ? '$' : ''}`);
    return path.length > 2 ? [...files].filter((f) => shape.test(f)) : [];
  }
  return link.uid && known.has(link.uid) ? [known.get(link.uid)] : [];
}

/** A kit comes from the studio, is tested there and stays as it is, so nothing in it is spare. */
const inKit = (files) => (path) => { const home = /^kit\/[^/]+\//.exec(path)?.[0]; return !!home && files.has(`${home}kit.json`); };

const DATA = /\.(gd|tscn|tres|res|scn|gdshader|gdshaderinc|png|jpe?g|webp|svg|wav|ogg|mp3|glb|gltf|obj|ttf|otf|woff2?|fnt)$/;

export function unused(project, all) {
  const list = walk(project), files = new Set(list), known = uids(project), kit = inKit(files);
  const names = new Map();                                          // class_name -> file
  const texts = new Map();
  for (const f of list.filter((f) => f.endsWith('.gd'))) {
    const text = readFileSync(join(project, f), 'utf8').split('\n').map(code).join('\n');
    texts.set(f, new Set(text.match(/\b[A-Z]\w*/g)));
    const name = /^(?:@\w+(?:\([^)]*\))?\s*)*class_name\s+(\w+)/m.exec(text)?.[1];
    if (name) names.set(name, f);
  }
  const next = new Map();
  for (const link of all) if (!link.from.endsWith('.import')) next.set(link.from, [...(next.get(link.from) ?? []), ...goals(project, known, files, link)]);
  const seen = new Set();
  const open = list.filter((f) => f === 'project.godot' || /^(tests?|addons|tools)\//.test(f) || /(^|\/)test_[^/]*\.gd$/.test(f) || /\.(cfg|json)$/.test(f) || kit(f));
  while (open.length) {
    const f = open.pop();
    if (seen.has(f)) continue;
    seen.add(f);
    open.push(...(next.get(f) ?? []), ...[...(texts.get(f) ?? [])].map((n) => names.get(n)).filter(Boolean));
  }
  return list.filter((f) => DATA.test(f) && !seen.has(f));
}

async function run(ctx, { unused: more = true }) {
  const project = ctx.project;
  const files = new Set(walk(project)), known = uids(project), kit = inKit(files);
  const all = links(project);
  const bad = [], look = [];
  for (const link of all) {
    if (goals(project, known, files, link).length) {
      if (link.uid && !known.has(link.uid)) look.push(`${link.from}:${link.line}  nobody has ${link.uid} (${link.to}); Godot takes the path and warns. Saving the scene again mends it`);
      else if (link.uid && !files.has(link.to.slice(6))) look.push(`${link.from}:${link.line}  ${link.to} is now ${known.get(link.uid)}; Godot still finds it by its uid`);
      continue;
    }
    if (link.from.endsWith('.import')) look.push(`${link.from}  is left over; its file is gone`);
    else if (existsSync(join(project, link.to.replace(/^res:\/+/, '')))) continue;                                                   // a folder, or a file in an ignored one
    else if (link.looks) continue;
    else if (link.sure && link.asked) look.push(`${link.from}:${link.line}  loads ${link.to}, and that is not there; line ${link.asked} asks whether it is`);
    else if (link.sure) bad.push(`${at(link)}  ${link.to} is gone`);
    else if (!/%|\{/.test(link.to) && !kit(link.from)) look.push(`${link.from}:${link.line}  names ${link.to}, and that is not there`);
  }
  for (const f of files) if (f.endsWith('.uid') && !files.has(f.slice(0, -4))) look.push(`${f}  is left over; its file is gone`);
  await ctx.imported();
  const there = [...new Set(all.filter((l) => l.sure).flatMap((l) => goals(project, known, files, l)))].filter((f) => DATA.test(f) && !f.startsWith('addons/'));
  const { value } = await ctx.job('broken.gd', { paths: there.map((f) => `res://${f}`) }, { inside: true, limit: 300_000 });
  for (const [path, why] of value) bad.push(`${path.slice(6)}  can not be loaded: ${why}`);
  const spare = more ? unused(project, all) : [];
  const text = [
    `${count(files.size, 'file')}, ${count(all.length, 'link')}, ${count(there.length, 'file')} loaded: ${bad.length ? `${bad.length} broken` : 'none broken'}`,
    ...bad.map((b) => `  BROKEN ${b}`), ...look.map((l) => `  look at: ${l}`),
    ...(spare.length ? [`nothing leads to these ${spare.length}, as far as the texts say (a name put together in code is not seen):`, ...spare.map((f) => `  ${f}`)] : []),
  ].join('\n');
  return { text, red: bad.length > 0 };
}

export const BROKEN = {
  says: 'What is gone or does not load: files, uids, resources; and files nobody uses.',
  args: { unused: { type: 'boolean', says: 'also the files that nothing leads to; true' }, from: FROM },
  example: {}, runs: true, run,
};

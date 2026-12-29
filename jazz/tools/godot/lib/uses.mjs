// Where a name is used: in scripts, in scenes and resources, and in texts between quotes.
//   const all = uses(code, 'speed')
//   all.things     [{ key, title, file, line, local?, cls?, kin?, member?, places }]     one for each thing that has this name
//   all.unsure     places where the type is not known; all.texts: a "name" in quotes, which a call may mean or not; all.notes: lines of comments
// A place: { file, line, at, text }     at: where the name begins in the file
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { hits } from './manual.mjs';

const lineAt = (text, at) => { const from = text.lastIndexOf('\n', at - 1) + 1; const end = text.indexOf('\n', at); return text.slice(from, end < 0 ? undefined : end).trim().slice(0, 140); };
const escape = (word) => word.replace(/[$]/g, '\\$&');

/** The parts of a scene or resource: { head, from, text, cls } ; cls: the class of the script on it, null when it has none, undefined when it can not be known. */
export function sections(code, file, text) {
  const out = [], paths = new Map(), nodes = new Map();
  for (const m of text.matchAll(/^\[(\w+)[^\n]*\](?:\r?\n(?!\[(?:node|sub_resource|ext_resource|resource|connection|editable|gd_\w+)\b)[^\n]*)*/gm)) {
    const [part] = m, head = part.split('\n', 1)[0], one = { kind: m[1], head, from: m.index, text: part, cls: null };
    const word = (key) => new RegExp(` ${key}="([^"]*)"`).exec(head)?.[1];
    if (m[1] === 'ext_resource') paths.set(word('id'), word('path'));
    const script = /^script = ExtResource\("([^"]+)"\)/m.exec(part)?.[1], scene = / instance=ExtResource\("([^"]+)"\)/.exec(head)?.[1];
    if (script) one.cls = code.fileClass(paths.get(script) ?? '');
    else if (scene) one.cls = code.fileClass(paths.get(scene) ?? '');
    else if (m[1] === 'node' && !word('type')) one.cls = undefined;           // a node inside a scene that is used here
    one.type = word('type') ?? '';
    if (m[1] === 'node') nodes.set(word('parent') === undefined ? '.' : word('parent') === '.' ? word('name') : `${word('parent')}/${word('name')}`, one);
    one.word = word;
    out.push(one);
  }
  for (const one of out) if (one.kind === 'connection') Object.assign(one, { source: nodes.get(one.word('from')), target: nodes.get(one.word('to')) });
  return out;
}

function inScenes(code, name, put) {
  const quoted = new RegExp(`["/:]${escape(name)}["/:]`, 'g');
  for (const file of code.files.filter((f) => /\.(tscn|tres)$/.test(f))) {
    const text = readFileSync(join(code.project, file), 'utf8');
    if (!text.includes(name)) continue;
    const took = new Set();
    const place = (at) => { took.add(at); return { file, line: text.slice(0, at).split('\n').length, at, text: lineAt(text, at) }; };
    const owner = (cls, native) => {
      if (cls === undefined) return null;
      if (cls) return code.member({ cls }, name);
      return code.member({ native }, name) ?? { key: true };
    };
    for (const s of sections(code, file, text)) {
      if (['node', 'resource', 'sub_resource'].includes(s.kind)) {
        const own = new RegExp(`^${escape(name)}(?= = )`, 'gm');
        for (const m of s.text.matchAll(own)) put(owner(s.cls, s.type), place(s.from + m.index));
      } else if (s.kind === 'connection') {
        for (const [key, end] of [['signal', s.source], ['method', s.target]]) if (s.word(key) === name) put(end ? owner(end.cls, end.type) : null, place(s.from + s.head.indexOf(` ${key}="`) + key.length + 3));
      } else if (s.word('script_class') === name) put(code.named(name, null), place(s.from + s.head.indexOf('script_class="') + 14));
    }
    for (const m of text.matchAll(quoted)) if (!took.has(m.index + 1) && !/ (?:name|parent|type|path|id|uid|from|to|groups|index|node_paths|instance_placeholder)=[^=]*$/.test(text.slice(text.lastIndexOf('\n', m.index) + 1, m.index))) put('text', place(m.index + 1));
  }
}

export function uses(code, name) {
  const things = new Map(), unsure = [], texts = [], notes = [];
  const thing = (own) => {
    if (own.local) return { id: own.local, make: () => ({ title: 'a local name', local: own.local, file: own.file, line: code.scripts.get(own.file).tokens[own.local.tok].line }) };
    if (own.member?.kind === 'enum' && own.member.name !== name) {
      const file = code.homes.get(own.cls);
      return { id: own.member, make: () => ({ title: `${own.cls.name || file}: ${own.member.sig}`, cls: own.cls, kin: [own.cls], member: own.member, file, line: own.member.line }) };
    }
    if (own.member) {
      const kin = code.kin(own.cls, name);
      const first = kin.find((c) => code.line(own.cls).all.filter((o) => kin.includes(o)).at(-1) === c) ?? own.cls;
      const member = code.own(first, name), file = code.homes.get(first);
      return { id: member, make: () => ({ title: `${first.name || file}: ${member.sig}`, cls: first, kin, member, file, line: member.line }) };
    }
    if (own.cls) return { id: own.cls, make: () => ({ title: `class ${own.cls.name} extends ${own.cls.up || 'RefCounted'}`, cls: own.cls, whole: true, file: code.homes.get(own.cls), line: own.cls.line }) };
    if (own.load) return { id: `load ${own.load}`, make: () => ({ title: `the autoload ${own.load} (project.godot)`, load: own.load, file: 'project.godot', line: 0 }) };
    return { id: `Godot ${own.native}`, make: () => ({ title: `Godot's own ${own.native}.${name}`, native: own.native, file: '', line: 0 }) };
  };
  const put = (own, place) => {
    if (own === 'text') texts.push(place);
    else if (!own) unsure.push(place);
    else if (!own.key) {
      const { id, make } = thing(own);
      if (!things.has(id)) things.set(id, { ...make(), places: [] });
      things.get(id).places.push({ ...place, bare: own.bare });
    }
  };
  const text = new RegExp(`^${escape(name)}$|:${escape(name)}(?=$|:)|^${escape(name)}(?=:)`), word = new RegExp(`(?<![\\p{L}\\p{N}_])${escape(name)}(?![\\p{L}\\p{N}_])`, 'u');
  for (const [file, script] of code.scripts) {
    if (!script.text.includes(name)) continue;
    script.tokens.forEach((t, i) => {
      if (t.t === 'id' && t.v === name && script.tokens[i - 1]?.v !== '@') {
        const own = code.whose(file, i);
        put(own && { ...own, bare: script.tokens[i - 1]?.v !== '.' && i }, { file, line: t.line, at: t.at, text: lineAt(script.text, t.at) });
      } else if (t.t === 'str' && t.s) {
        const m = text.exec(t.s);
        if (m) { const at = t.at + t.v.indexOf(t.s) + m.index + (m[0][0] === ':' ? 1 : 0); texts.push({ file, line: t.line, at, text: lineAt(script.text, at) }); }
      }
    });
    script.text.split('\n').forEach((line, i) => { const note = /(?:^|\s)#(.*)$/.exec(line); if (note && word.test(note[1]) && !/["']/.test(line.slice(0, note.index))) notes.push(`${file}:${i + 1}`); });
  }
  inScenes(code, name, put);
  return { things: [...things.values()].sort((a, b) => b.places.length - a.places.length), unsure, texts, notes };
}

/** Every name that a script declares, for the nearest right one. */
export const names = (code) => [...new Set([...code.homes.keys()].flatMap((c) => [c.name, ...c.members.flatMap((m) => [m.name, ...m.values])]).filter(Boolean))];

/** Does Godot itself have that name above this class? */
export const native = (code, cls, name) => { const up = code.line(cls).native; return up && code.book ? hits(code.book, up, name) : null; };

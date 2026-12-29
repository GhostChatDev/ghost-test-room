// Godot's own manual of all classes, as plain text, right for the installed version.
//   const book = await manual({ signal, progress })      { version, classes: { Sprite2D: { name, up, brief, text, was, words, members } } }
//   a member: { kind, name, sig, text, type?, set?, get?, group?, value?, was?, words? }     kind: one of KINDS; group: the enum of a constant
//   chain(book, 'Sprite2D')                              ['Sprite2D', 'Node2D', ... 'Object']
//   hits(book, 'Sprite2D', 'position')                   { from: 'Node2D', all: [members] } through all it inherits, or null
//   plain('[member x] is [code]3[/code]')                'x is 3'
// The first question costs two starts of Godot (some seconds), the others read our copy in the cache folder of the user.
import { existsSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { lasting, locked, mark, store } from './files.mjs';
import { blank, godot, job, program } from './godot.mjs';

const FORM = 1;                              // of our copy; a higher number makes it anew
export const KINDS = { property: 'Properties', method: 'Methods', signal: 'Signals', constant: 'Constants', annotation: 'Annotations', constructor: 'Constructors', operator: 'Operators', theme: 'Theme' };

/** Takes away the indentation that the lines have in common. */
function dedent(text) {
  const lines = text.split('\n');
  const least = Math.min(...lines.filter((l) => l.trim()).map((l) => /^\t*/.exec(l)[0].length));
  return Number.isFinite(least) ? lines.map((l) => l.slice(least)).join('\n').trim() : '';
}

const LINKS = { method: (n) => `${n}()`, constructor: (n) => `${n}()`, operator: (n) => n, annotation: (n) => (n.startsWith('@') ? n : `@${n}`) };

function words(text) {
  return text
    .replace(/\[(method|member|signal|constant|enum|param|annotation|constructor|operator|theme_item) ([^\]]+)\]/g, (_, kind, name) => LINKS[kind]?.(name) ?? name)
    .replace(/\[url=([^\]]*)\]([\s\S]*?)\[\/url\]/g, (_, url, name) => (/^\$DOCS_URL|^#/.test(url) ? name : `${name} (${url})`))
    .replace(/\[\/?(?:b|i|u|s|code|kbd|center|color|font|url)(?:[ =][^\]]*)?\]/g, '')
    .replace(/\[br\]/g, '\n')
    .replace(/\[(@?[A-Z][\w@.]*|int|float|bool)\]/g, '$1')
    .replaceAll('[lb]', '[').replaceAll('[rb]', ']');
}

export function plain(text) {
  if (!text) return '';
  const clean = dedent(text.replace(/\[csharp\][\s\S]*?\[\/csharp\]\n?/g, '').replace(/[\t ]*\[\/?(?:codeblocks)\]\n?/g, ''));
  return clean.split(/(\[(?:gdscript|codeblock)[^\]]*\][\s\S]*?\[\/(?:gdscript|codeblock)\])/).map((part, i) => {
    if (i % 2 === 0) return words(part);
    return dedent(part.replace(/^\[[^\]]*\]\n?|\s*\[\/\w+\]$/g, '')).split('\n').map((l) => (l ? `    ${l}` : l)).join('\n');
  }).join('');
}

const was = (one) => (one.deprecated !== undefined ? `DEPRECATED: ${plain(one.deprecated) || 'do not use it in new code'}` : one.experimental !== undefined ? `EXPERIMENTAL: ${plain(one.experimental) || 'it may change'}` : undefined);
const typed = (one) => (one.enumeration && one.type === 'int' ? one.enumeration : one.type);
const given = (a) => `${a.name}${a.type ? `: ${typed(a)}` : ''}${a.default_value !== undefined ? ` = ${a.default_value}` : ''}`;

function call(m) {
  const args = (m.arguments ?? []).map(given);
  if (/vararg/.test(m.qualifiers ?? '')) args.push('...');
  const kind = /virtual|static/.exec(m.qualifiers ?? '')?.[0];                 // "const" says nothing to someone who calls it
  return `${m.name}(${args.join(', ')})${m.return_type ? ` -> ${m.return_enum || m.return_type}` : ''}${kind ? ` ${kind}` : ''}`;
}

function member(kind, m) {
  const one = { kind, name: m.name, sig: '', text: plain(m.description), was: was(m), words: m.keywords };
  if (kind === 'property') Object.assign(one, { sig: given(m), type: m.type, set: m.setter || undefined, get: m.getter || undefined });
  else if (kind === 'constant') Object.assign(one, { sig: `${m.name} = ${m.value}`, group: m.enumeration || undefined, value: m.value });
  else if (kind === 'theme') Object.assign(one, { sig: given(m) });
  else if (kind === 'signal') Object.assign(one, { sig: call(m) });
  else Object.assign(one, { sig: call(m), type: m.return_type });
  return one;
}

const FROM = { property: 'properties', method: 'methods', signal: 'signals', constant: 'constants', annotation: 'annotations', constructor: 'constructors', operator: 'operators', theme: 'theme_properties' };

function understood({ version, classes }) {
  const book = { form: FORM, version, classes: {} };
  for (const c of classes) {
    book.classes[c.name] = {
      name: c.name, up: c.inherits || undefined, brief: plain(c.brief_description), text: plain(c.description), was: was(c), words: c.keywords,
      members: Object.entries(FROM).flatMap(([kind, key]) => (c[key] ?? []).filter((m) => !m.overridden).map((m) => member(kind, m))),
    };
  }
  return book;
}

let open = null;                             // { key, book }: a running server reads the file once

export async function manual({ signal, progress } = {}) {
  const file = program(), about = statSync(file);
  const key = mark(`${FORM} ${file} ${about.size} ${about.mtimeMs}`);
  if (open?.key === key) return open.book;
  const path = join(lasting('manual'), `${key}.json`);
  const read = () => { try { const book = JSON.parse(readFileSync(path, 'utf8')); return book.form === FORM ? book : null; } catch { return null; } };
  const book = (existsSync(path) && read()) || await locked(`manual-${key}`, async () => {
    const other = existsSync(path) && read();
    if (other) return other;
    progress?.('making a copy of the manual of this Godot, only once');
    await godot(['--import'], { project: blank(), limit: 180_000, signal });
    const { value } = await job('manual.gd', {}, { signal, limit: 120_000 });
    const fresh = understood(value);
    store(path, JSON.stringify(fresh));
    return fresh;
  }, signal);
  open = { key, book };
  return book;
}

export function chain(book, name) {
  const out = [];
  for (let c = book.classes[name]; c && !out.includes(c.name); c = book.classes[c.up]) out.push(c.name);
  return out;
}

/** All members of that name: a constructor has several forms. A setter or getter leads to its property. */
export function hits(book, name, member) {
  for (const from of chain(book, name)) {
    const all = book.classes[from].members;
    const own = all.filter((m) => m.name === member);
    if (own.length) return { from, all: own };
    const group = all.filter((m) => m.group === member);
    if (group.length) return { from, all: group, group: member };
    const by = all.filter((m) => m.set === member || m.get === member);
    if (by.length) return { from, all: by, by: member };
  }
  return null;
}

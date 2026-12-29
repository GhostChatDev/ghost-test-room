// project.godot: one line changes, all others stay as they are, and nothing is written that Godot can not read.
//   ask(ctx, 'read', { names: ['display/'] })         a question to gd/settings.gd
//   change(ctx, { 'input/jump': 'text' or null })     puts these lines in (null takes one out), all of them or none
//   edit(text, changes)                               the same for a text alone
import { randomBytes } from 'node:crypto';
import { readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { cache, locked, mark, store } from './files.mjs';

export const ask = async (ctx, what, more = {}) => (await ctx.job('settings.gd', { do: what, file: join(ctx.project, 'project.godot'), ...more })).value;

/** Where a value ends: it may go over many lines, with brackets and texts inside. */
function endOf(text, from) {
  let deep = 0, quoted = false;
  for (let i = from; i < text.length; i++) {
    const c = text[i];
    if (quoted) { if (c === '\\') i++; else if (c === '"') quoted = false; }
    else if (c === '"') quoted = true;
    else if ('([{'.includes(c)) deep++;
    else if (')]}'.includes(c)) deep--;
    else if (c === '\n' && deep <= 0) return i;
  }
  return text.length;
}

/** { sections: [{ name, from, last }], keys: Map 'section/key' -> { from, to } } with places in the text. */
function mapOf(text) {
  const sections = [], keys = new Map();
  for (let at = 0; at < text.length;) {
    let end = text.indexOf('\n', at);
    if (end < 0) end = text.length;
    const line = text.slice(at, end);
    const head = /^\[(.*)\]\s*$/.exec(line);
    const entry = /^("(?:[^"\\]|\\.)*"|[^=;\s"][^=]*?)\s*=/.exec(line);
    if (head) sections.push({ name: head[1], from: at, last: end });
    else if (entry) {
      end = endOf(text, at + entry[0].length);
      const key = entry[1].startsWith('"') ? JSON.parse(entry[1]) : entry[1];
      if (sections.length) { sections.at(-1).last = end; keys.set(`${sections.at(-1).name}/${key}`, { from: at, to: end }); }
    }
    at = end + 1;
  }
  return { sections, keys };
}

export function edit(text, changes) {
  const nl = text.includes('\r\n') ? '\r\n' : '\n';
  let out = text.replaceAll('\r\n', '\n');
  if (!out.endsWith('\n')) out += '\n';
  for (const [name, value] of Object.entries(changes)) {
    const { sections, keys } = mapOf(out);
    const cut = name.indexOf('/');
    const section = name.slice(0, cut), key = name.slice(cut + 1);
    const line = `${/[=";[\]\s]|[^\x21-\x7e]/.test(key) ? JSON.stringify(key) : key}=${value}`;
    const there = keys.get(name);
    const home = sections.find((s) => s.name === section);
    if (there) out = out.slice(0, there.from) + (value === null ? out.slice(there.to + 1) : line + out.slice(there.to));
    else if (value === null) continue;
    else if (home) out = `${out.slice(0, home.last)}${home.last === home.from + section.length + 2 ? '\n' : ''}\n${line}${out.slice(home.last)}`;
    else {
      const after = sections.find((s) => s.name > section);                    // Godot keeps the sections in the order of the alphabet
      const block = `[${section}]\n\n${line}\n`;
      out = after ? `${out.slice(0, after.from)}${block}\n${out.slice(after.from)}` : `${out.trimEnd()}\n\n${block}`;
    }
  }
  const gone = Object.entries(changes).filter(([, value]) => value === null).map(([name]) => name.slice(0, name.indexOf('/')));
  for (const s of mapOf(out).sections.reverse()) {                            // a section without a line is not left behind
    if (gone.includes(s.name) && s.last === s.from + s.name.length + 2) out = `${out.slice(0, s.from)}${out.slice(s.last).replace(/^\n+/, '')}`;
  }
  out = out.replace(/\n+$/, '\n');
  return nl === '\n' ? out : out.replaceAll('\n', nl);
}

export async function change(ctx, changes) {
  const file = ctx.toWrite('project.godot');
  return locked(`settings-${mark(file)}`, async () => {
    const before = readFileSync(file, 'utf8');
    const after = edit(before, changes);
    if (after === before) return false;
    const [a, b] = ['a', 'b'].map((x) => join(cache('jobs'), `${x}-${randomBytes(6).toString('hex')}.cfg`));
    try {
      writeFileSync(a, before);
      writeFileSync(b, after);
      await ctx.job('settings.gd', { do: 'same', before: a, after: b, changed: Object.keys(changes) });      // throws, and the old file stays
    } finally { for (const f of [a, b]) rmSync(f, { force: true }); }
    store(file, after);
    return true;
  }, ctx.signal);
}

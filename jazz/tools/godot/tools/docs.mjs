// The manual of the installed Godot: one class, one member, or a search.
import { KINDS, chain, hits, manual } from '../lib/manual.mjs';
import { FROM, Misread, like, meant, nearest } from '../lib/words.mjs';

const GLOBAL = ['@GDScript', '@GlobalScope'];
const first = (text) => { const line = text.split('\n')[0]; const end = /^.{20,}?[.!](?= [A-Z]|$)/.exec(line); return (end ? end[0] : line).slice(0, 160); };
const row = (m) => `  ${m.sig}${m.was ? `   [${m.was.split(':')[0].toLowerCase()}]` : ''}${m.text ? `   ${first(m.text)}` : ''}`;

function find(book, name) {
  const own = book.classes[name] ?? Object.values(book.classes).find((c) => c.name.toLowerCase() === name.toLowerCase());
  if (own) return own;
  throw new Misread(`Godot ${book.version.split('.stable')[0]} has no class "${name}".${meant(name, Object.keys(book.classes))} Words instead of a name: op search. A class of your game: script op=outline.`);
}

/** The members of one kind; constants of one enum share a line. */
function part(kind, members) {
  const out = [];
  for (const m of members) {
    if (!m.group) { out.push(row(m)); continue; }
    if (out.some((l) => l.startsWith(`  enum ${m.group}:`))) continue;
    out.push(`  enum ${m.group}: ${members.filter((o) => o.group === m.group).map((o) => o.sig).join(', ')}`);
  }
  return out.length ? [`${KINDS[kind]}`, ...out] : [];
}

async function klass(ctx, { name, match = '' }) {
  const book = await manual(ctx);
  const c = find(book, name.trim());
  const need = match.toLowerCase();
  const fits = (m) => !need || `${m.name} ${m.group ?? ''}`.toLowerCase().includes(need);
  const line = chain(book, c.name);
  const out = [line.join(' < ')];
  if (c.was) out.push(c.was);
  if (!need) out.push(...[c.brief, c.text].filter((t, i, all) => t && all.indexOf(t) === i));
  for (const kind of Object.keys(KINDS)) if (kind !== 'operator' || need) out.push(...part(kind, c.members.filter((m) => m.kind === kind && fits(m))));
  const more = line.slice(1).map((up, i) => {                                  // the next one above by name, the far ones only counted
    const names = [...new Set(book.classes[up].members.filter((m) => fits(m) && m.kind !== 'constant').map((m) => m.name))];
    return !names.length ? '' : need || i === 0 ? `  ${up}: ${names.join(', ')}` : `  ${up}: ${names.length} more`;
  }).filter(Boolean);
  if (more.length) out.push('Inherited, names only', ...more);
  if (need && out.length === 1) out.push(`Nothing in it or above it has "${match}" in its name.`);
  return out.join('\n');
}

const full = (book, from, m) => [`${from.startsWith('@') ? (m.kind === 'annotation' ? '' : `${from}.`) : `${from}.`}${m.sig}`, m.was, m.set && `set: ${m.set}(value)  get: ${m.get ?? ''}()`, m.group && `in the enum ${m.group}`, m.text || 'The manual has no text for it.'].filter(Boolean).join('\n');

function told(book, asked, name, got) {
  const { from, all, group, by } = got;
  const out = group ? [`${from}.${group}`, ...all.map((m) => `  ${m.sig}   ${m.text.replaceAll('\n', ' ')}`)] : [all.map((m) => full(book, from, m)).join('\n\n')];
  if (by) out.push(`You asked for ${by}: in code write the property, ${all[0].name}.`);
  if (asked && asked !== from) out.push(`${asked} has it from ${from}.`);
  return out.join('\n');
}

/** What a wrong name may have meant: the nearest member with its form, and some more. A setter stands for its property. */
function guess(word, members) {
  const names = members.flatMap((m) => [m.name, m.set, m.get]).filter(Boolean);
  const some = like(word, names, 6), near = nearest(word, names);
  const first = some.length && !some.includes(near) ? some[0] : near;
  const of = (n) => members.find((m) => m.name === n) ?? members.find((m) => m.set === n || m.get === n);
  const right = of(first);
  const rest = [...new Set(some.map((n) => of(n).name))].filter((n) => n !== right?.name).slice(0, 4);
  return `${right ? ` Did you mean ${right.name}? ${right.sig}.` : ''}${rest.length ? ` ${right ? 'Also like' : 'Like'} it: ${rest.join(', ')}.` : ''}`;
}

async function member(ctx, { name }) {
  const book = await manual(ctx);
  const text = name.trim().replace(/\(.*\)$/, '');
  if (/^[a-z_\d]+\//.test(text)) { const got = hits(book, 'ProjectSettings', text); if (got) return told(book, '', text, got); }
  const dot = /^(@?\w+)\.(@?\w+)$/.exec(text);
  if (dot) {
    const c = find(book, dot[1]);
    const got = hits(book, c.name, dot[2]);
    if (got) return told(book, c.name, dot[2], got);
    const all = chain(book, c.name).flatMap((n) => book.classes[n].members);
    const where = Object.values(book.classes).filter((o) => o.members.some((m) => m.name === dot[2])).map((o) => o.name).slice(0, 6);
    throw new Misread(`There is no ${c.name}.${dot[2]}.${guess(dot[2], all)}${where.length ? ` Others have it: ${where.join(', ')}.` : ''} All names: docs op=class name=${c.name}. Words instead of a name: op search.`);
  }
  if (book.classes[text]) return klass(ctx, { name: text });
  for (const from of GLOBAL) { const got = hits(book, from, text) ?? hits(book, from, `@${text}`); if (got) return told(book, '', text, got); }
  const all = Object.values(book.classes).map((c) => ({ c, m: c.members.find((m) => m.name === text) ?? c.members.find((m) => m.group === text) })).filter((h) => h.m);
  if (all.length === 1) return told(book, '', text, hits(book, all[0].c.name, text));
  if (all.length) return `${all.length} classes have it; ask for one of them:\n${all.map(({ c, m }) => `  ${c.name}.${m.group === text ? text : m.sig}`).join('\n')}`;
  const everything = [...GLOBAL.map((g) => book.classes[g]), ...Object.values(book.classes)].flatMap((c) => c.members);
  const near = nearest(text, Object.keys(book.classes));
  throw new Misread(`Nothing in Godot ${book.version.split('.stable')[0]} is named "${text}".${near ? ` Did you mean the class ${near}?` : guess(text, everything)} Words instead of a name: op search.`);
}

async function search(ctx, { words }) {
  const book = await manual(ctx);
  const need = words.toLowerCase().split(/[^a-z\d_@/]+/).filter(Boolean);
  if (!need.length) throw new Misread('Say one or more words.');
  const found = [];
  const look = (label, name, also, text, line, bonus) => {
    const n = name.toLowerCase(), k = (also ?? '').toLowerCase(), t = text.toLowerCase();
    let sum = bonus, met = 0;
    for (const w of need) {
      const here = n === w ? 12 : n.includes(w) ? 6 : k.includes(w) ? 5 : t.includes(w) ? 1 + (t.indexOf(w) < 120 ? 1 : 0) : 0;
      if (here) met++;
      sum += here;
    }
    if (met) found.push({ met, sum, line: `${label}${line ? `   ${line}` : ''}`, size: name.length });
  };
  for (const c of Object.values(book.classes)) {
    const old = c.was || /^Editor/.test(c.name) ? -3 : 0;
    look(c.name, c.name, c.words, `${c.brief} ${c.text}`, c.brief, old + 1);
    for (const m of c.members) if (m.kind !== 'operator') look(`${c.name}.${m.sig}`, `${m.name}${m.group ? ` ${m.group}` : ''}`, m.words, m.text, first(m.text), old + (m.was ? -3 : 0));
  }
  const asked = need.map((w) => `"${w}"`).join(' and ');
  if (!found.length) return `Nothing in the manual has ${asked}. Try other words, or the handbook.`;
  found.sort((a, b) => b.met - a.met || b.sum - a.sum || a.size - b.size);
  const all = found.filter((f) => f.met === need.length);
  if (!all.length) return `Nothing has ${asked} together. With ${found[0].met === 1 ? 'one' : 'some'} of the words:\n${found.slice(0, 10).map((f) => f.line).join('\n')}`;
  return `${all.slice(0, 25).map((f) => f.line).join('\n')}${all.length > 25 ? `\nand ${all.length - 25} more; say more words` : ''}`;
}

export default {
  name: 'docs',
  says: 'The manual of the installed Godot. Look here when you are not sure of a name.',
  anywhere: true,
  ops: {
    class: {
      says: 'What a class is and all its members, one line each.',
      args: { name: { type: 'string', says: 'a class of Godot; @GDScript and @GlobalScope have the functions without a class', required: true }, match: { type: 'string', says: 'only members with this in their name' }, from: FROM },
      example: { name: 'CharacterBody2D' }, reads: true, run: klass,
    },
    member: {
      says: 'The full text of one method, property, signal, constant, enum, function or annotation.',
      args: { name: { type: 'string', says: 'Class.member, or a name alone', required: true }, from: FROM },
      example: { name: 'CharacterBody2D.move_and_slide' }, reads: true, run: member,
    },
    search: { says: 'Finds classes and members by words.', args: { words: { type: 'string', says: 'English words; all must be there', required: true } }, example: { words: 'one way collision' }, reads: true, run: search },
  },
};

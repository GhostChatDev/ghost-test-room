// Gives a thing in the scripts a new name, everywhere: scripts, scenes, resources.
//   const plan = planOf(code, name, to, { of, also })       { thing, sure, left, texts, notes }, or a Refusal that says why not
//   change(project, plan.sure, name, to)                    Map file -> [old text, new text]
// Sure is a place whose type is written down or plain to see. All else is only listed; `also` takes it in.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { hits } from './manual.mjs';
import { native, names, uses } from './uses.mjs';
import { Misread, Refusal, count, meant } from './words.mjs';

const WORDS = 'if elif else for while match when break continue pass return class class_name extends is in as self super signal func static const enum var await and or not true false null void preload assert breakpoint yield namespace trait PI TAU INF NAN'.split(' ');

export const placed = (p) => `${p.file}:${p.line}`;
const list = (things) => things.map((t) => `  ${t.file ? `${placed(t)}  ` : ''}${t.title}  (${count(t.places.length, 'place')})`).join('\n');

/** The one thing that is meant. `of`: a class, a file, or file:line of the declaration. */
export function choose(code, found, name, of = '') {
  const { things } = found;
  if (!things.length) throw new Misread(`No script has anything named "${name}".${meant(name, names(code))}`);
  const word = of.replace(/^res:\/+/, '');
  const own = (t) => t.file === word || placed(t) === word || (t.cls && (t.kin ?? [t.cls]).some((c) => c.name === word || code.homes.get(c) === word || `${code.homes.get(c)}:${code.own(c, name)?.line}` === word));
  const some = word ? things.filter(own) : things.filter((t) => !t.native && !t.local);
  if (some.length === 1) return some[0];
  if (!word && !some.length && things.length === 1) return things[0];
  if (word && some.length > 1) { const member = some.filter((t) => !t.local); if (member.length === 1 && placed(member[0]) !== word) return member[0]; }
  throw new Misread(`${some.length || !word ? 'Which one? Say' : `Nothing in ${of} is named "${name}". Say`} of=<class>, a file, or file:line:\n${list(some.length ? some : things)}`);
}

/** Why the new name can not be. */
function taken(code, thing, name, to, sure) {
  if (!/^[\p{L}_][\p{L}\p{N}_]*$/u.test(to)) return `"${to}" can not be a name: letters, digits and _ only.`;
  if (WORDS.includes(to)) return `"${to}" is a word of GDScript.`;
  if (to === name) return 'That is its name already.';
  const same = code.classes.get(to);
  if (same && !thing.local) return `${code.homes.get(same)} is the class ${to} already.`;
  if (code.loads.has(to)) return `${to} is an autoload of the project.`;
  if (thing.whole && code.book?.classes[to]) return `Godot has a class ${to}.`;
  if (thing.member?.values.includes(to)) return `The enum has ${to} already.`;
  const family = thing.kin ? [...code.homes.keys()].filter((c) => { const { all } = code.line(c); return thing.kin.some((k) => all.includes(k)); }) : [];
  for (const cls of new Set([...family, ...(thing.kin ?? []).flatMap((k) => code.line(k).all)])) {
    const own = code.own(cls, to) ?? cls.inner.find((c) => c.name === to);
    if (own) return `${code.homes.get(cls)}:${own.line} has ${to} already.`;
    const theirs = native(code, cls, to);
    if (theirs) return `Godot's ${theirs.from} has ${to} already.`;
  }
  if (code.book && !thing.whole && ['@GDScript', '@GlobalScope'].some((g) => hits(code.book, g, to))) return `${to} is a function or constant of GDScript itself.`;
  for (const p of sure.filter((s) => s.bare)) {                       // speed -> pace, where the function has a pace of its own
    const where = code.where(p.file, p.bare);
    const near = where.member && code.localsOf(p.file, where.member).find((l) => l.name === to && (thing.local ? l.from < thing.local.to && thing.local.from < l.to : l.from <= p.bare && p.bare < l.to));
    if (near) return `${placed(p)}: the function has a local name ${to} there.`;
    if (thing.local && code.member({ cls: where.cls }, to)) return `${placed(p)}: the class has a ${to}, it would be hidden.`;
  }
  return '';
}

export function planOf(code, name, to, { of, also = [] } = {}) {
  const found = uses(code, name), thing = choose(code, found, name, of);
  if (thing.native) throw new Refusal(`${thing.title.replace("Godot's own ", '')} belongs to Godot.`);
  if (thing.load) throw new Refusal(`${name} is an autoload. project op=autoload_set gives it a second name, script op=uses shows where it is used, project op=autoload_remove takes the first one out.`);
  const over = thing.kin?.map((c) => native(code, c, name)).find(Boolean);
  if (over) throw new Refusal(`${name} is there for Godot (${over.from}.${name}); with another name it would not be called any more.`);
  const all = also.includes('all'), wanted = (p) => all || also.includes(placed(p));
  const more = [...found.unsure, ...found.texts].filter(wanted);
  const strange = also.filter((w) => w !== 'all' && !more.some((p) => placed(p) === w));
  if (strange.length) throw new Misread(`also: ${strange.join(', ')} is none of the open places.`);
  const sure = [...thing.places, ...more];
  const why = taken(code, thing, name, to, thing.places);
  if (why) throw new Refusal(why);
  const kit = sure.find((p) => p.file.startsWith('kit/') && code.files.includes('studio.json'));
  if (kit) throw new Refusal(`${placed(kit)} is in a kit, and kits stay as they are.`);
  return { thing, sure, left: found.unsure.filter((p) => !wanted(p)), texts: found.texts.filter((p) => !wanted(p)), notes: found.notes };
}

export function change(project, places, name, to) {
  const out = new Map();
  for (const file of new Set(places.map((p) => p.file))) {
    const before = readFileSync(join(project, file), 'utf8');
    let after = before;
    for (const at of [...new Set(places.filter((p) => p.file === file).map((p) => p.at))].sort((a, b) => b - a)) {
      if (after.slice(at, at + name.length) !== name) throw new Refusal(`${file} has changed in between. Try again.`);
      after = after.slice(0, at) + to + after.slice(at + name.length);
    }
    out.set(file, [before, after]);
  }
  return out;
}

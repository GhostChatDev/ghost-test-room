// The ops uses and rename of the tool script.
import { store } from './files.mjs';
import { Code } from './gdtypes.mjs';
import { manual } from './manual.mjs';
import { change, choose, placed, planOf } from './rename.mjs';
import { names, uses as find } from './uses.mjs';
import { Misread, Refusal, count, meant } from './words.mjs';

const row = (p) => `    ${placed(p)}  ${p.text}`;
const code = async (ctx) => new Code(ctx.project, await manual(ctx));
const right = (name) => { const word = name.trim().replace(/^.*\./, ''); if (!word) throw new Misread('Say a name.'); return word; };

const UNSURE = 'Not sure whose (the type is not written down):';
const TEXTS = 'In quotes; a call by name, a scene or only a word:';

export async function uses(ctx, { name, of }) {
  const all = await code(ctx), word = right(name), found = find(all, word);
  if (!found.things.length && !found.unsure.length && !found.texts.length) throw new Misread(`Nothing in the scripts and scenes is named "${word}".${meant(word, names(all))}`);
  const things = of ? [choose(all, found, word, of)] : found.things;
  const out = things.flatMap((t) => [`${t.title}${t.file && t.line ? `   ${placed(t)}` : ''}   ${count(t.places.length, 'place')}`, ...(t.native && !of ? [] : t.places.map(row))]);
  if (found.unsure.length) out.push(UNSURE, ...found.unsure.map(row));
  if (found.texts.length) out.push(TEXTS, ...found.texts.map(row));
  if (found.notes.length) out.push(`Also in ${count(found.notes.length, 'comment')}: ${found.notes.slice(0, 8).join(', ')}`);
  return out.join('\n');
}

/** Writes all files or none: when Godot finds a new error afterwards, everything is put back. */
async function write(ctx, changes, read, newer) {
  const put = (i) => { for (const [file, texts] of changes) store(ctx.toWrite(file), texts[i]); };
  const files = [...(await code(ctx)).scripts.keys()];
  const said = (errors) => errors.map((e) => `${e.file}:${e.line}  ${e.text}`);
  put(1);
  let kept = false;
  try {
    const after = await read(ctx, files, true);
    if (after.errors.length) {
      put(0);
      const before = new Set(said((await read(ctx, files, true)).errors).map((l) => newer(l.replace(/^\S+/, ''))));       // an old error may speak of the old name
      const fresh = said(after.errors).filter((l) => !before.has(l.replace(/^\S+/, '')));
      if (fresh.length) throw new Refusal(`Nothing was changed: with the new name Godot finds ${count(fresh.length, 'new error')}.\n${fresh.slice(0, 10).join('\n')}`);
      put(1);
    }
    kept = true;
    return after.errors.length;
  } finally { if (!kept) put(0); }
}

export async function rename(ctx, { name, to, of, also = [], write: really = false }, read) {
  const all = await code(ctx), word = right(name);
  const plan = planOf(all, word, to.trim(), { of, also });
  const files = new Set(plan.sure.map((p) => p.file)).size;
  const out = [`${plan.thing.title}   ${placed(plan.thing)}`];
  const rest = [];
  if (plan.left.length) rest.push(`${UNSURE} not changed. Take one in: also=["${placed(plan.left[0])}"], or also=["all"]`, ...plan.left.map(row));
  if (plan.texts.length) rest.push(`${TEXTS} not changed; also= takes them in`, ...plan.texts.map(row));
  if (plan.notes.length) rest.push(`Comments with the old name: ${plan.notes.slice(0, 8).join(', ')}`);
  if (!really) return [...out, `Would become ${to}: ${count(plan.sure.length, 'place')} in ${count(files, 'file')}. Nothing is written yet; the same with write=true does it.`, ...plan.sure.map(row), ...rest].join('\n');
  const changes = change(ctx.project, plan.sure, word, to.trim());
  const old = await write(ctx, changes, read, (line) => line.replaceAll(word, to.trim()));
  if (plan.thing.whole) rest.push(`The file keeps its name, ${plan.thing.file}.`);
  return [`${plan.thing.title} is ${to} now: ${count(plan.sure.length, 'place')} in ${[...changes.keys()].join(', ')}. Godot read all scripts again${old ? `; the ${count(old, 'error')} from before ${old === 1 ? 'is' : 'are'} still there` : ', no errors'}.`, ...rest].join('\n');
}

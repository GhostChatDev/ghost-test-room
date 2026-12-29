// Scenes and resources as files of the project: found by name, changed by a Godot job, written whole or not at all.
//   file(ctx, 'game/hero.tscn', ['tscn'])        { full, res }, or a Refusal with names like it
//   blank(ctx, 'game/new.tscn', ['tscn'])        the same for a file that must not be there yet
//   look(ctx, 'scene_read.gd', data)             what a job reads out of the text of files
//   rewrite(ctx, it, 'scene.gd', { do: 'edit', steps })      the job gives { text }; the file has it, or stays as it was
import { existsSync, readFileSync } from 'node:fs';
import { locked, mark, store, walk } from './files.mjs';
import { quietly } from './godot.mjs';
import { res } from './paths.mjs';
import { uids } from './uids.mjs';
import { Misread, Refusal, distance } from './words.mjs';

const end = (path) => String(path).split('.').at(-1).toLowerCase();

function right(ctx, path, kinds) {
  if (!kinds.includes(end(path))) throw new Misread(`${path} is no .${kinds.join(' or .')} file.`);
  const full = ctx.toWrite(path);
  return { full, res: res(ctx.project, full) };
}

export function file(ctx, path, kinds) {
  const it = right(ctx, path, kinds);
  if (existsSync(it.full)) return it;
  const name = String(path).split('/').at(-1).toLowerCase();
  const near = walk(ctx.project).filter((f) => kinds.includes(end(f))).map((f) => [distance(f.split('/').at(-1).toLowerCase(), name), f]).sort((a, b) => a[0] - b[0]);
  throw new Refusal(`There is no file ${path}.${near.length ? ` There is: ${near.slice(0, 5).map(([, f]) => f).join(', ')}.` : ''}`);
}

export function blank(ctx, path, kinds) {
  const it = right(ctx, path, kinds);
  if (existsSync(it.full)) throw new Refusal(`${path} is already there. Change it (op edit or set), or take another name.`);
  return it;
}

/** Looking needs no import and no code of the game, for scenes are text. A model (.glb) is none: only then Godot must load the project. */
export async function look(ctx, job, data) {
  const all = { root: ctx.project, uids: Object.fromEntries(uids(ctx.project)), ...data };
  const { value } = await ctx.job(job, all);
  if (!value.unread) return value;
  await ctx.imported();
  return (await ctx.job(job, { ...all, loads: true }, { inside: true, limit: 120_000 })).value;
}

/** One at a time for each file. `after(value)` makes the answer from what the job said. */
export async function rewrite(ctx, it, job, data) {
  await ctx.imported();
  return locked(`file-${mark(it.full)}`, async () => {
    const { value } = await ctx.job(job, { root: ctx.project, path: it.res, ...data }, { inside: true, limit: 120_000 });
    const old = existsSync(it.full) ? readFileSync(it.full, 'utf8') : '';
    const text = /^[^\n]*\r\n/.test(old) ? value.text.replaceAll('\n', '\r\n') : value.text;
    if (text !== old) quietly(ctx.project, () => store(it.full, text));
    return { ...value, same: text === old };
  }, ctx.signal);
}

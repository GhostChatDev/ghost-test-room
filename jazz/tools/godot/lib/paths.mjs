// The fence: where a tool may read and write.
//   inside(root, 'res://game/a.gd')      the whole real path, or a Refusal when it lies outside of root (also through a link)
//   toWrite(root, path)                  the same, and never .git or .godot
//   toRead([project, studio], path)      reading may go to the studio too
//   res(root, full)                      back to "res://game/a.gd"
// A path without a beginning is seen from the project, never from the folder where the command runs.
import { lstatSync, realpathSync } from 'node:fs';
import { basename, dirname, isAbsolute, join, relative, resolve, sep } from 'node:path';
import { Refusal } from './words.mjs';

const real = realpathSync.native;

/** The real place of a path of which the end may not exist yet. */
function settle(path) {
  try { return real(path); } catch { /* not there, or a link to nowhere */ }
  let link = false;
  try { link = lstatSync(path).isSymbolicLink(); } catch { /* not there */ }
  if (link) throw new Refusal(`${path} is a link to nowhere.`);
  const up = dirname(path);
  return up === path ? path : join(settle(up), basename(path));
}

export function under(root, full) {
  const way = relative(root, full);
  return way === '' || !(way === '..' || way.startsWith(`..${sep}`) || isAbsolute(way));
}

export function inside(root, path) {
  const text = String(path).replaceAll('\\', '/');
  const no = () => new Refusal(`${path} is not inside the project ${root}. Say it from there, for example "game/hero.gd".`);
  if (text.includes('\0') || /^(user|uid|https?|file):/i.test(text)) throw no();
  if (process.platform !== 'win32' && /^[a-z]:/i.test(text)) throw no();
  const home = real(root);
  const full = settle(resolve(home, text.replace(/^res:\/+/, '')));
  if (!under(home, full)) throw no();
  return full;
}

export function toWrite(root, path) {
  const full = inside(root, path);
  const first = relative(real(root), full).split(sep)[0].toLowerCase();
  if (first === '') throw new Refusal(`"${path}" is the project itself, not a file in it.`);
  if (['.git', '.godot'].includes(first)) throw new Refusal(`${first} belongs to ${first === '.git' ? 'git' : 'Godot'}; the tools do not write there.`);
  return full;
}

export function toRead(roots, path) {
  let refused;
  for (const root of roots.filter(Boolean)) {
    try {
      const full = inside(root, path);
      lstatSync(full);
      return full;
    } catch (error) { refused ??= error; }
  }
  if (refused instanceof Refusal) throw refused;
  throw new Refusal(`There is no file ${path}.`);
}

export const res = (root, full) => `res://${relative(real(root), full).split(sep).join('/')}`;

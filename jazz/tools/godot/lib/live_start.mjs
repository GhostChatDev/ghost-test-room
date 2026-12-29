// What is known before a game starts: its scene, its window, and where pictures of it go.
import { randomBytes } from 'node:crypto';
import { mkdirSync, readFileSync, readdirSync, rmSync, statSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { cache, mark } from './files.mjs';
import { res } from './paths.mjs';
import { Misread, Refusal } from './words.mjs';

const DAY = 86_400_000;

/** Something of project.godot as it is written there; the game itself reads the rest. */
export function setting(project, name) {
  const [section, key] = [name.slice(0, name.indexOf('/')), name.slice(name.indexOf('/') + 1)];
  const text = readFileSync(join(project, 'project.godot'), 'utf8').split(/\r?\n(?=\[)/).find((part) => part.startsWith(`[${section}]`)) ?? '';
  return new RegExp(`^${key.replaceAll('/', '\\/')}="?([^"\\n]*)"?$`, 'm').exec(text)?.[1];
}

export function sceneOf(ctx, said) {
  const path = said ?? setting(ctx.project, 'application/run/main_scene');
  if (!path) throw new Refusal('The project has no main scene. Say one: scene=game/main.tscn, or set application/run/main_scene.');
  if (path.startsWith('uid://')) return path;
  return res(ctx.project, ctx.toRead(path));
}

export function windowOf(ctx, said) {
  const m = /^(\d+)x(\d+)$/.exec(said ?? '');
  if (said && !m) throw new Misread(`size is written as 1280x720, not ${said}.`);
  const wide = (name, other) => Number(setting(ctx.project, `display/window/size/window_${name}_override`)) || Number(setting(ctx.project, `display/window/size/viewport_${name}`)) || other;
  return m ? [Number(m[1]), Number(m[2])] : [wide('width', 1152), wide('height', 648)];
}

/** Where a picture goes: the place that was said, or our own notes, where one of yesterday is thrown away. */
export function pictureFile(ctx, to, kind, end = '.png') {
  if (to) {
    if (!to.endsWith(end)) throw new Misread(`Such a file ends with ${end}, not ${to}.`);
    const full = ctx.toWrite(to);
    mkdirSync(dirname(full), { recursive: true });
    return full;
  }
  const folder = join(cache('pictures'), mark(ctx.project));
  mkdirSync(folder, { recursive: true });
  for (const old of readdirSync(folder)) if (Date.now() - statSync(join(folder, old)).mtimeMs > DAY) rmSync(join(folder, old), { force: true });
  return join(folder, `${kind}-${Date.now().toString(36)}-${randomBytes(3).toString('hex')}${end}`);
}

// Which project, and where the studio is.
//   findProject(said, cwd)      `project=` or --project, then env GODOT_PROJECT, then the folder upwards, then the game these tools lie in
//   projectsBelow(folder)       the Godot projects in a folder, for a helpful refusal
//   findStudio(project)         env STUDIO, then the studio these tools lie in, then the way in the game's AGENTS.md; '' when there is none
import { existsSync, readFileSync, readdirSync, realpathSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Refusal } from './words.mjs';

export const HOME = fileURLToPath(new URL('../../../', import.meta.url)).replace(/[\\/]$/, '');
const has = (folder) => existsSync(join(folder, 'project.godot'));
const isStudio = (folder) => existsSync(join(folder, 'CONTENTS.md')) && existsSync(join(folder, 'tools', 'studio.gd'));

export function projectsBelow(folder, deep = 3) {
  if (has(folder)) return ['.'];
  if (deep === 0) return [];
  let names = [];
  try { names = readdirSync(folder, { withFileTypes: true }).filter((e) => e.isDirectory() && !e.name.startsWith('.') && !['node_modules', 'starters'].includes(e.name)).map((e) => e.name).sort(); } catch { /* closed */ }
  return names.flatMap((name) => projectsBelow(join(folder, name), deep - 1).map((p) => (p === '.' ? name : `${name}/${p}`))).slice(0, 12);
}

export function findProject(said, cwd = process.cwd()) {
  const named = said || process.env.GODOT_PROJECT;
  if (named) {
    const folder = resolve(cwd, String(named).replace(/[\\/]project\.godot$/, ''));
    if (has(folder)) return realpathSync.native(folder);
    throw new Refusal(`${folder} has no project.godot.${among(folder)}`);
  }
  for (let folder = resolve(cwd); ; folder = dirname(folder)) {
    if (has(folder)) return realpathSync.native(folder);
    if (dirname(folder) === folder) break;
  }
  if (has(HOME)) return realpathSync.native(HOME);
  throw new Refusal(`${cwd} is no Godot project. Say which one: project=...${among(cwd)}`);
}

function among(folder) {
  const all = projectsBelow(folder);
  return all.length ? ` There is: ${all.join(', ')}.` : ' A new game: the tool studio, op new.';
}

export function findStudio(project) {
  const said = process.env.STUDIO;
  if (said) {
    if (isStudio(resolve(said))) return resolve(said);
    throw new Refusal(`STUDIO is set to ${said}, but there is no studio (no CONTENTS.md).`);
  }
  if (isStudio(HOME)) return HOME;
  const page = project && join(project, 'AGENTS.md');
  if (!page || !existsSync(page)) return '';
  for (const [, way] of readFileSync(page, 'utf8').matchAll(/`([^`\n]+)`/g)) if (/[\\/]|\.\./.test(way) && isStudio(resolve(project, way))) return resolve(project, way);
  return '';
}

export const wayTo = (from, to) => relative(from, to).replaceAll('\\', '/') || '.';

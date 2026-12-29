// Godot itself.
//   program()                                       where it is: env GODOT, or on the PATH
//   command(args, { screen })                       { file, args } for start(): with pictures it adds the driver, and xvfb-run where there is no screen
//   await godot(args, { project, screen, limit, signal, onText, env })      what run() gives, and errors: from log.mjs
//   await job('settings.gd', data, { project, limit, signal })              { value, errors, early }: gd/settings.gd gets data and gives a value; early: errors from the start of the game
//   await imported(project, { signal, progress })   the import, only when something new needs it; gives its errors or null
//   quietly(project, write)                         our own change of a .tscn or .tres; it does not start an import
//   blank()                                         our empty project, for a script that needs none
// A job without a project runs in it: quick, and no code of the game runs.
import { accessSync, constants, existsSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { delimiter, dirname, isAbsolute, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { cache, locked, mark, store, walk } from './files.mjs';
import { redIn, shown } from './log.mjs';
import { res, under } from './paths.mjs';
import { run } from './run.mjs';
import { Refusal } from './words.mjs';

const GD = fileURLToPath(new URL('../gd/', import.meta.url));
const MAC = '/Applications/Godot.app/Contents/MacOS/Godot';

const runs = (path) => { try { accessSync(path, constants.X_OK); return statSync(path).isFile(); } catch { return false; } };

export function onPath(name) {
  for (const folder of (process.env.PATH ?? '').split(delimiter).filter(Boolean)) {
    for (const end of process.platform === 'win32' ? ['.exe'] : ['']) if (runs(join(folder, name + end))) return join(folder, name + end);
  }
  return '';
}

export function program() {
  const said = process.env.GODOT;
  if (said) {
    const file = runs(said) ? said : onPath(said);
    if (!file) throw new Refusal(`GODOT is set to ${said}, but there is no program.`);
    return file;
  }
  const file = onPath('godot') || onPath('godot4') || (runs(MAC) ? MAC : '');
  if (!file) throw new Refusal('Godot 4.7 is not on the PATH. Install it from godotengine.org, or set GODOT to the whole path of the program.');
  return file;
}

export const hasScreen = () => process.platform !== 'linux' || Boolean(process.env.DISPLAY || process.env.WAYLAND_DISPLAY);

export function command(args, { screen = false } = {}) {
  if (!screen) return { file: program(), args: ['--headless', ...args] };
  const all = ['--rendering-driver', 'opengl3', '--audio-driver', 'Dummy', ...args];
  if (hasScreen()) return { file: program(), args: all };
  const xvfb = onPath('xvfb-run');
  if (!xvfb) throw new Refusal('There is no screen here, and xvfb-run is not installed, so Godot can not draw (Debian, Ubuntu: apt install xvfb).');
  return { file: xvfb, args: ['-a', program(), ...all] };
}

export async function godot(args, { project, screen, ...how } = {}) {
  const c = command(project ? ['--path', project, ...args] : args, { screen });
  const said = await run(c.file, c.args, { cwd: project, ...how });
  return { ...said, errors: redIn(said.text) };
}

export function blank() {
  const folder = cache('blank');
  if (!existsSync(join(folder, 'project.godot'))) store(join(folder, 'project.godot'), 'config_version=5\n');
  return folder;
}

export async function job(script, data, { project, limit = 60_000, signal, screen } = {}) {
  const desk = mkdtempSync(join(cache('jobs'), 'job-'));
  try {
    writeFileSync(join(desk, 'in.json'), JSON.stringify(data));
    const file = isAbsolute(script) ? script : join(GD, script);        // never seen from the folder we stand in: that is the game
    const said = await godot(['-s', join(GD, 'start.gd')], { project: project ?? blank(), env: { STUDIO_JOB: desk, STUDIO_JOB_FILE: file.replaceAll('\\', '/') }, limit, signal, screen });
    const answer = existsSync(join(desk, 'out.json')) ? JSON.parse(readFileSync(join(desk, 'out.json'), 'utf8')) : null;
    if (answer?.no) throw new Refusal(answer.no);
    if (said.late) throw new Refusal(`Godot did not finish in ${limit / 1000} s and was stopped.`);
    // An error of the game is told, one of the job is a no. In a game the job itself lies in the project, and Godot says res:// for it.
    const ours = [GD, dirname(file)].flatMap((f) => [f.replaceAll('\\', '/'), ...(project && under(project, f) ? [res(project, f)] : [])]);
    const own = said.errors.filter((e) => ours.some((f) => e.file.startsWith(f)) && (!e.file.startsWith('res://') || said.text.includes(`SCRIPT ERROR: ${e.text}`)));
    if (!answer || own.length) throw new Refusal(`Godot could not do it.\n${shown(own.length ? own : said.errors) || `It ended with code ${said.code} and said nothing.`}`);
    const start = said.text.indexOf('STUDIO: now the job');             // printed by gd/job.gd; with a pretended screen all is in `out`
    return { value: answer.value, errors: said.errors, early: redIn(said.text.slice(0, Math.max(0, start))) };
  } finally { rmSync(desk, { recursive: true, force: true }); }
}

/** What an import depends on. Of code only the names of its classes count, so a changed line does not start one. */
function print(project) {
  const parts = [];
  for (const path of walk(project)) {
    const end = path.slice(path.lastIndexOf('.') + 1).toLowerCase();
    if (['uid', 'tmp', 'md', 'txt', 'json'].includes(end)) continue;
    if (end === 'gd') parts.push(path, ...(readFileSync(join(project, path), 'utf8').match(/^(?:@tool|@icon.*|@abstract|class_name .*|extends .*)$/gm) ?? []));
    else if (['tscn', 'tres', 'gdshader', 'godot'].includes(end)) parts.push(path);
    else { const about = statSync(join(project, path)); parts.push(path, about.size, Math.round(about.mtimeMs)); }
  }
  return mark(parts.join('\n'));
}

const noteOf = (project) => join(cache('imports'), mark(project));
/** Someone else imported the project just now (tools/studio.gd does). */
export const wasImported = (project) => store(noteOf(project), print(project));

/** We write a scene or a resource as text ourselves: that alone is no reason for a new import, which takes seconds. */
export function quietly(project, write) {
  const note = noteOf(project);
  const clean = existsSync(note) && readFileSync(note, 'utf8') === print(project);
  write();
  if (clean) wasImported(project);
}

export async function imported(project, { signal, progress, force = false } = {}) {
  return locked(`import-${mark(project)}`, async () => {
    const note = noteOf(project);
    const last = existsSync(note) && existsSync(join(project, '.godot', 'global_script_class_cache.cfg')) ? readFileSync(note, 'utf8') : '';
    if (!force && last === print(project)) return null;
    progress?.('importing the project');
    const said = await godot(['--import'], { project, limit: 300_000, signal });
    if (said.late) throw new Refusal('The import did not finish in 300 s and was stopped.');
    wasImported(project);                   // looked at again: the import writes .import files itself
    return said.errors;
  }, signal);
}

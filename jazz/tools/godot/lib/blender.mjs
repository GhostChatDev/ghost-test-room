// Blender: where it is on this machine, and a job for it. Nobody needs it to make a game; the tool `blender` says how to get it.
//   find()                          { file, lead, env, python, version, where } or null: a whole Blender, or a Python that has it as a module (bpy)
//   python()                        a Python 3.13, which the module needs; '' when there is none
//   way(studio)                     the words that say how to get it
//   await job({ do: 'look', ... }, { limit, signal })      { value, text }: blender/job.py gets the data and gives a value, or it is a Refusal
// Taken is, in this order: BLENDER (a program), the module that tools/setup.mjs put into OURS, the module of the Python here, that of a `blender-python`
// (Ghost Code's machines call it so: their python3 is another one), a Blender on the PATH or in its usual place.
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { delimiter, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { cache } from './files.mjs';
import { onPath } from './godot.mjs';
import { run } from './run.mjs';
import { Refusal } from './words.mjs';

export const VERSION = '5.3.1';                                     // of the module; tools/blender/requirements.txt has its sums
export const NEEDS = '3.13';                                        // the one Python that this module fits
const JOB = fileURLToPath(new URL('../blender/job.py', import.meta.url));
const WINDOWS = process.platform === 'win32';
const data = () => (WINDOWS ? process.env.LOCALAPPDATA || homedir() : process.env.XDG_DATA_HOME || join(homedir(), '.local', 'share'));
/** Where tools/setup.mjs puts the module. */
export const ours = () => join(data(), 'remi-tools', `blender-${VERSION}`);

const LOOK = `import sys, json, importlib.util as u
v = ''
try:
    s = u.find_spec('bpy')
    if s and str(s.origin).endswith(('.so', '.pyd')):
        import importlib.metadata as m
        try: v = m.version('bpy')
        except Exception: v = 'unknown'
except Exception: pass
print(json.dumps(['%d.%d' % sys.version_info[:2], sys.executable, v]))`;

/** What a Python says of itself: [its version, its place, the version of its bpy]. No Blender starts for that.
 *  It starts in a folder of ours: Python looks for modules where it starts, and a json.py of the game would be run otherwise. */
function ask(file, lead = [], env = {}) {
  const said = spawnSync(file, [...lead, '-c', LOOK], { cwd: dirname(JOB), encoding: 'utf8', timeout: 15_000, windowsHide: true, env: { ...process.env, ...env } });
  try { return JSON.parse(said.stdout); } catch { return null; }
}

function pythons() {
  const uv = onPath('uv') && spawnSync('uv', ['python', 'find', NEEDS], { encoding: 'utf8', timeout: 15_000 }).stdout?.trim();
  const homes = process.platform === 'darwin' ? [`/opt/homebrew/bin/python${NEEDS}`, `/usr/local/bin/python${NEEDS}`, `/Library/Frameworks/Python.framework/Versions/${NEEDS}/bin/python${NEEDS}`] : [];
  return [[`python${NEEDS}`], ['python3'], ['python'], ...(WINDOWS ? [['py', `-${NEEDS}`]] : []), ...homes.filter(existsSync).map((h) => [h]), ...(uv ? [[uv]] : [])];
}

export function python() {
  for (const [file, ...lead] of pythons()) { const got = ask(file, lead); if (got?.[0] === NEEDS) return got[1]; }
  return '';
}

/** Any Python here, for the words. */
export const anyPython = () => ['python3', 'python'].map((p) => ask(p)?.[0]).find(Boolean) ?? '';

function programs() {
  const homes = process.platform === 'darwin' ? ['/Applications/Blender.app/Contents/MacOS/Blender'] : [];
  if (WINDOWS) {
    const base = join(process.env.ProgramFiles || 'C:\\Program Files', 'Blender Foundation');
    try { homes.push(...readdirSync(base).sort().reverse().map((d) => join(base, d, 'blender.exe'))); } catch { /* not there */ }
  }
  return [onPath('blender'), ...homes].filter((p) => p && existsSync(p));
}

function whole(file, where) {
  const version = /^Blender (\d+\.\d+(?:\.\d+)?)/m.exec(spawnSync(file, ['--version'], { encoding: 'utf8', timeout: 30_000, windowsHide: true }).stdout ?? '')?.[1];
  return version ? { file, lead: ['-b', '--factory-startup', '-P'], end: ['--'], env: {}, python: false, version, where } : null;
}

function module(file, lead, env, where) {
  const got = ask(file, lead, env);
  return got?.[2] ? { file: got[1], lead: ['-B'], end: [], env, python: got[0], version: got[2], where } : null;
}

let known;
export function find({ again = false } = {}) {
  if (known && !again) return known;
  const said = process.env.BLENDER;
  if (said) {
    known = whole(onPath(said) || said, 'BLENDER') ?? module(onPath(said) || said, [], {}, 'BLENDER');
    if (!known) throw new Refusal(`BLENDER is set to ${said}, but that is no Blender, and no Python that has it (bpy).`);
    return known;
  }
  if (existsSync(join(ours(), 'bpy'))) {
    const env = { PYTHONPATH: [ours(), process.env.PYTHONPATH].filter(Boolean).join(delimiter) };
    for (const [file, ...lead] of pythons()) if (ask(file, lead)?.[0] === NEEDS && (known = module(file, lead, env, 'tools/setup.mjs'))) return known;
  }
  for (const p of ['python3', 'python', 'blender-python']) if ((known = module(p, [], {}, 'the Python here'))) return known;
  for (const p of programs()) if ((known = whole(p, 'installed'))) return known;
  return null;                                                      // not kept: it may be there at the next call
}

export function way(studio) {
  return `Get it (free, about 430 MB, only on this machine, never in a game): ${studio ? `node ${join(studio, 'tools', 'setup.mjs')} blender` : 'in the studio, node tools/setup.mjs blender'}. A Blender 4.2 or newer from blender.org is taken too; if it is not found, put its whole path into BLENDER.`;
}

const NOISE = /^(?:\d\d:\d\d(?:\.\d+|:\d\d) *\| *(?:INFO|WARNING)|\d\d:\d\d\.\d{3} +\S+ +\||(?:Info|Warning): |ERROR (?:Draco|MeshOptimizer) is not|Blender \d|Blender quit|Fra:|Saved: |OBJ (?:ex|im)port|(?:Ex|Im)port|\s*$)/;

export async function job(about, { limit = 240_000, signal, studio } = {}) {
  const blender = find();
  if (!blender) throw new Refusal(`There is no Blender here. ${way(studio)}`);
  const desk = mkdtempSync(join(cache('jobs'), 'blender-'));
  try {
    writeFileSync(join(desk, 'in.json'), JSON.stringify({ ...about, desk }));
    const said = await run(blender.file, [...blender.lead, JOB, ...blender.end, desk], { cwd: desk, env: { PYTHONDONTWRITEBYTECODE: '1', ...blender.env }, limit, signal });
    const text = said.text.split(/\r?\n/).filter((line) => !NOISE.test(line)).join('\n').trim();
    const out = join(desk, 'out.json'), answer = existsSync(out) ? JSON.parse(readFileSync(out, 'utf8')) : null;
    if (answer?.no) throw new Refusal(answer.no);
    if (said.late) throw new Refusal(`Blender did not finish in ${limit / 1000} s and was stopped.`);
    if (!answer) throw new Refusal(`Blender ended with code ${said.code} and gave no answer.${text ? `\n${text.split('\n').slice(-12).join('\n')}` : ''}`);
    return { value: answer.value, text };
  } finally { rmSync(desk, { recursive: true, force: true }); }
}

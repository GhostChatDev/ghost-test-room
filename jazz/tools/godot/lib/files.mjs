// Files, without half-written ones.
//   store(path, text)               writes beside it and then renames: a crash leaves the old file
//   walk(root, { skip })            every file below a folder, sorted, "game/hero.gd"; without .git, .godot and ignored folders
//   glob('game/**/*.{gd,tscn}')     a test for such paths
//   cache('blank')                  a folder of this user for our own notes, mode 700
//   lasting('manual')               the same for what should stay after a restart
//   locked('import-ab12', work)     one at a time, also between two commands
//   mark(text)                      a short name for a long path
import { createHash, randomBytes } from 'node:crypto';
import { chmodSync, existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir, userInfo } from 'node:os';
import { basename, dirname, join } from 'node:path';
import { Refusal } from './words.mjs';

export const mark = (text) => createHash('sha256').update(text).digest('hex').slice(0, 16);
export const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

export function store(path, data) {
  mkdirSync(dirname(path), { recursive: true });
  const beside = join(dirname(path), `.${basename(path)}.${randomBytes(4).toString('hex')}.tmp`);
  try {
    writeFileSync(beside, data);
    if (existsSync(path)) chmodSync(beside, statSync(path).mode);
    renameSync(beside, path);
  } catch (error) {
    rmSync(beside, { force: true });
    throw new Refusal(`Can not write ${path}: ${error.code ?? error.message}`);
  }
}

export function walk(root, { ignored = false } = {}) {
  const out = [];
  const look = (below) => {
    let entries;
    try { entries = readdirSync(join(root, below), { withFileTypes: true }); } catch { return; }
    if (below && !ignored && entries.some((e) => e.name === '.gdignore')) return;     // Godot does not look there either
    for (const e of entries) {
      const path = below ? `${below}/${e.name}` : e.name;
      if (e.isDirectory()) { if (!['.git', '.godot', 'node_modules'].includes(e.name)) look(path); }
      else if (e.isFile()) out.push(path);
    }
  };
  look('');
  return out.sort();
}

/** ** any folders, * and ? within one name, {a,b} one of these. Without a / it looks at the name alone. */
export function glob(pattern) {
  const text = pattern.replaceAll('\\', '/').replace(/^res:\/+/, '');
  let out = '', deep = 0;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (text.startsWith('**/', i)) { out += '(?:.*/)?'; i += 2; }
    else if (text.startsWith('**', i)) { out += '.*'; i++; }
    else if (c === '*') out += '[^/]*';
    else if (c === '?') out += '[^/]';
    else if (c === '{') { out += '(?:'; deep++; }
    else if (c === '}' && deep) { out += ')'; deep--; }
    else if (c === ',' && deep) out += '|';
    else out += c.replace(/[.+^$()|[\]\\{}]/g, '\\$&');
  }
  const shape = new RegExp(`^${out}${')'.repeat(deep)}$`);
  return (path) => shape.test(text.includes('/') ? path : path.split('/').at(-1));
}

/** The runtime folder of the user if there is one: gone after a restart, closed for others. */
export function cache(name) {
  const base = process.env.STUDIO_CACHE || (process.env.XDG_RUNTIME_DIR && existsSync(process.env.XDG_RUNTIME_DIR)
    ? join(process.env.XDG_RUNTIME_DIR, 'godot-studio')
    : process.platform === 'win32' ? join(process.env.LOCALAPPDATA || homedir(), 'godot-studio') : join(tmpdir(), `godot-studio-${userInfo().uid}`));
  mkdirSync(base, { recursive: true, mode: 0o700 });
  const about = statSync(base);
  if (process.platform !== 'win32' && about.uid !== process.getuid()) throw new Refusal(`${base} belongs to someone else. Set STUDIO_CACHE to a folder of yours.`);
  if (process.platform !== 'win32' && about.mode & 0o077) chmodSync(base, 0o700);
  const folder = join(base, name);
  mkdirSync(folder, { recursive: true });
  return folder;
}

/** The other folder of this user: it stays after a restart, for what costs time or a network to get. */
export function lasting(name) {
  const base = process.env.STUDIO_CACHE || join(process.platform === 'win32' ? process.env.LOCALAPPDATA || homedir()
    : process.platform === 'darwin' ? join(homedir(), 'Library', 'Caches') : process.env.XDG_CACHE_HOME || join(homedir(), '.cache'), 'godot-studio');
  const folder = join(base, name);
  mkdirSync(folder, { recursive: true });
  return folder;
}

export function alive(pid) {
  try { process.kill(pid, 0); return true; } catch (error) { return error.code === 'EPERM'; }
}

const lines = new Map();                    // name -> the last one who waits, inside this program

/** Work that must not happen twice at the same time. A lock whose program is gone is taken over. */
export async function locked(name, work, signal) {
  const before = lines.get(name) ?? Promise.resolve();
  const mine = before.catch(() => {}).then(async () => {
    const lock = join(cache('locks'), name);
    for (;;) {
      signal?.throwIfAborted();
      try { mkdirSync(lock); break; } catch (error) { if (error.code !== 'EEXIST') throw error; }
      let pid = 0, old = 0;
      try { old = Date.now() - statSync(lock).mtimeMs; pid = Number(readFileSync(join(lock, 'pid'), 'utf8')); } catch { /* just made or just gone */ }
      if (pid ? !alive(pid) : old > 2000) { rmSync(lock, { recursive: true, force: true }); continue; }
      await sleep(50);
    }
    writeFileSync(join(lock, 'pid'), String(process.pid));
    try { return await work(); } finally { rmSync(lock, { recursive: true, force: true }); }
  });
  lines.set(name, mine);
  try { return await mine; } finally { if (lines.get(name) === mine) lines.delete(name); }
}

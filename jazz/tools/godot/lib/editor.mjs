// The way to an open Godot editor in which a person has switched on our link (editor-link/link.gd, the other end).
//   await ask(ctx, { op: 'state' })        its answer, or a Refusal
// The editor leaves port and secret word in a file of the user (mode 600). Whoever reads that file may speak to it, nobody else.
import { readFileSync, readdirSync, realpathSync, rmSync } from 'node:fs';
import { connect } from 'node:net';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { listen } from './door.mjs';
import { alive } from './files.mjs';
import { Refusal } from './words.mjs';

const PATIENCE = 100_000;                    // ms; the link itself gives up after 90 s

/** The same place as _folder() in link.gd: the editor knows nothing of our process, so it must be a place that both can work out. */
export function folder(env = process.env, system = process.platform) {
  const base = system === 'win32' ? env.LOCALAPPDATA : system === 'darwin' ? join(homedir(), 'Library', 'Caches') : env.XDG_CACHE_HOME || join(homedir(), '.cache');
  return join(env.STUDIO_CACHE || join(base ?? homedir(), 'godot-studio'), 'editors');
}

const real = (path) => { try { return realpathSync(path); } catch { return ''; } };

/** The editors that are open on this project, the newest first. Notes of editors that have crashed are cleaned away. */
export function editors(project) {
  let names;
  try { names = readdirSync(folder()).filter((n) => /^\d+\.json$/.test(n)); } catch { return []; }
  const out = [];
  for (const name of names) {
    try {
      const it = JSON.parse(readFileSync(join(folder(), name), 'utf8'));
      if (!alive(it.pid)) rmSync(join(folder(), name), { force: true });
      else if (real(it.project) === real(project)) out.push(it);
    } catch { /* just written or just gone */ }
  }
  return out.sort((a, b) => b.pid - a.pid);
}

const NOBODY = 'No editor with the link is open on this game. The person switches it on once: editor op=on, then opens the game in Godot (or Project > Reload Current Project).';

export function ask(ctx, order) {
  const [it] = editors(ctx.project);
  if (!it) throw new Refusal(NOBODY);
  ctx.signal?.throwIfAborted();
  return new Promise((done, stop) => {
    const socket = connect(it.port, '127.0.0.1');
    const end = (error) => { clearTimeout(clock); ctx.signal?.removeEventListener('abort', gone); socket.destroy(); if (error) stop(error); };
    const gone = () => end(ctx.signal.reason);
    const clock = setTimeout(() => end(new Refusal('The editor does not answer. Perhaps it is importing, or shows a dialog that waits for the person.')), PATIENCE);
    ctx.signal?.addEventListener('abort', gone, { once: true });
    socket.on('error', (error) => end(new Refusal(error.code === 'ECONNREFUSED' ? NOBODY : `The line to the editor broke: ${error.code ?? error.message}`)));
    socket.on('close', () => end(new Refusal('The editor closed the line without an answer. Was it just closed?')));
    socket.on('connect', () => socket.write(`${JSON.stringify({ ...order, word: it.word })}\n`));
    listen(socket, (line) => {
      let said;
      try { said = JSON.parse(line); } catch { return end(new Refusal('The editor said something that is no answer.')); }
      if (said.no !== undefined) return end(new Refusal(said.no));
      end();
      done(said);
    });
  });
}

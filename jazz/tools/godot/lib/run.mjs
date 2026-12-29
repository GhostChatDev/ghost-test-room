// Other programs: started without a shell, with a time limit, ended as a whole tree.
//   const r = await run(file, args, { cwd, env, limit, signal, onText })     { code, out, err, text, ms, late }; text is out and then err
//   const child = start(file, args, { cwd, env, stdio })                     for one that stays; end it with killTree(child.pid)
// At most two of run() work at once (env JOBS says another number), the others wait. None outlives this program.
import { spawn, spawnSync } from 'node:child_process';
import { readFileSync, readdirSync } from 'node:fs';
import { Refusal } from './words.mjs';

const MOST = 4 * 1024 * 1024;               // characters kept of one output
const ours = new Set();                     // the pids of running children
const waiting = [];
let busy = 0;

/** [pid, parent] of every program of this machine. */
function everyone() {
  try {
    return readdirSync('/proc').filter((n) => /^\d+$/.test(n)).map((pid) => {
      try {
        const stat = readFileSync(`/proc/${pid}/stat`, 'utf8');
        return [Number(pid), Number(stat.slice(stat.lastIndexOf(')') + 2).split(' ')[1])];
      } catch { return [0, 0]; }
    });
  } catch {
    const ps = spawnSync('ps', ['-A', '-o', 'pid=,ppid='], { encoding: 'utf8' });
    return (ps.stdout ?? '').trim().split('\n').map((line) => line.trim().split(/\s+/).map(Number));
  }
}

/** A child of Godot may have left our group, so the tree is looked up, not guessed. Works in an exit handler too. */
export function killTree(pid) {
  if (!pid) return;
  if (process.platform === 'win32') {
    spawnSync('taskkill', ['/pid', String(pid), '/T', '/F'], { windowsHide: true });
    return;
  }
  const all = everyone();
  const tree = [pid];
  for (let i = 0; i < tree.length; i++) for (const [child, parent] of all) if (parent === tree[i] && !tree.includes(child)) tree.push(child);
  for (const one of [-pid, ...tree]) try { process.kill(one, 'SIGKILL'); } catch { /* gone already */ }
}

export function killAll() {
  for (const pid of ours) killTree(pid);
  ours.clear();
}
process.on('exit', killAll);

export function start(file, args, { cwd, env, stdio = ['ignore', 'pipe', 'pipe'] } = {}) {
  const child = spawn(file, args, { cwd, env: { ...process.env, ...env }, stdio, shell: false, windowsHide: true, detached: process.platform !== 'win32' });
  if (child.pid) ours.add(child.pid);
  child.on('exit', () => ours.delete(child.pid));
  return child;
}

async function turn(signal) {
  if (busy < Math.max(1, Number(process.env.JOBS) || 2)) { busy++; return; }
  await new Promise((go, stop) => {
    waiting.push(go);
    signal?.addEventListener('abort', () => {
      const i = waiting.indexOf(go);
      if (i >= 0) { waiting.splice(i, 1); stop(signal.reason); }
    }, { once: true });
  });                                       // whoever goes hands over its place: busy stays the same
}

const leave = () => { const next = waiting.shift(); if (next) next(); else busy--; };

export async function run(file, args, { cwd, env, limit = 60_000, signal, onText } = {}) {
  signal?.throwIfAborted();
  await turn(signal);
  try {
    signal?.throwIfAborted();
    const began = Date.now();
    const child = start(file, args, { cwd, env });
    return await new Promise((done, stop) => {
      const said = ['', ''];
      let late = false;
      const kill = () => killTree(child.pid);
      const clock = setTimeout(() => { late = true; kill(); }, limit);
      const end = () => { clearTimeout(clock); signal?.removeEventListener('abort', kill); };
      signal?.addEventListener('abort', kill, { once: true });
      for (const [i, pipe] of [child.stdout, child.stderr].entries()) {
        pipe.setEncoding('utf8');
        pipe.on('data', (part) => { if (said[i].length < MOST) said[i] += part; onText?.(part); });
      }
      child.on('error', (error) => { end(); stop(new Refusal(`Can not start ${file}: ${error.code ?? error.message}`)); });
      child.on('close', (code) => {
        end();
        if (signal?.aborted) stop(signal.reason);
        else done({ code: code ?? -1, out: said[0], err: said[1], text: said.join('\n'), ms: Date.now() - began, late });
      });
    });
  } finally { leave(); }
}

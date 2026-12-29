// The way from a shell command to the keeper, the small background process that keeps a started game alive between two commands.
//   const answer = await ask(project, { tool, given }, { signal, progress })     what call() gives; starts the keeper when there is none
// One JSON line there, JSON lines back: { progress } any number of times, then { answer }; the first is { heard }. The line opens only for the token,
// which lies with the port in a file of the user (mode 600), never in the project.
import { spawn } from 'node:child_process';
import { createHash, timingSafeEqual } from 'node:crypto';
import { readFileSync, rmSync } from 'node:fs';
import { connect } from 'node:net';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { alive, cache, locked, mark, sleep } from './files.mjs';
import { Refusal } from './words.mjs';

const KEEPER = fileURLToPath(new URL('../keeper.mjs', import.meta.url));

export const addressOf = (project) => join(cache('keepers'), `${mark(project)}.json`);

const print = (word) => createHash('sha256').update(word).digest();

/** Is it the secret word? Compared by their prints, which are always equally long, so no word can break it or learn from the time it takes. */
export const sameWord = (said, word) => typeof said === 'string' && timingSafeEqual(print(said), print(word));

export function readAddress(project) {
  try { return JSON.parse(readFileSync(addressOf(project), 'utf8')); } catch { return null; }
}

/** Splits what comes over a socket into JSON messages. */
export function listen(socket, take) {
  let rest = '';
  socket.setEncoding('utf8');
  socket.on('data', (part) => {
    const lines = (rest + part).split('\n');
    rest = lines.pop();
    for (const line of lines) if (line) take(line);
  });
}

function dial(address) {
  return new Promise((done) => {
    if (!address || !alive(address.pid)) return done(null);      // its port may belong to another program by now
    const socket = connect(address.port, '127.0.0.1', () => done(socket));
    socket.on('error', () => done(null));
  });
}

async function reach(project, signal) {
  const there = readAddress(project);
  const socket = await dial(there);
  if (socket) return [socket, there];
  return locked(`keeper-${mark(project)}`, async () => {          // two commands at once start only one
    const other = readAddress(project);
    const again = await dial(other);
    if (again) return [again, other];
    rmSync(addressOf(project), { force: true });
    spawn(process.execPath, [KEEPER, project], { detached: true, stdio: 'ignore', windowsHide: true, cwd: cache('keepers') }).unref();
    for (let i = 0; i < 200; i++) {
      signal?.throwIfAborted();
      await sleep(25);
      const address = readAddress(project);
      const line = await dial(address);
      if (line) return [line, address];
    }
    throw new Refusal('The background process for the running game did not start. Try: node tools/godot/keeper.mjs <project>');
  }, signal);
}

export async function ask(project, message, how = {}, again = true) {
  const { signal, progress } = how;
  const [socket, address] = await reach(project, signal);
  let heard = false;
  return new Promise((done, stop) => {
    signal?.addEventListener('abort', () => { socket.destroy(); stop(signal.reason); }, { once: true });     // the keeper sees it and stops the work
    listen(socket, (line) => {
      const said = JSON.parse(line);
      heard = true;
      if (said.progress) progress?.(said.progress);
      if (said.answer) { socket.end(); done(said.answer); }
    });
    socket.on('error', () => {});
    socket.on('close', () => (!heard && again ? done(sleep(100).then(() => ask(project, message, how, false))) : stop(new Refusal('The background process ended before it answered. The game is gone; start it again.'))));    // not heard: it was just going
    socket.write(`${JSON.stringify({ token: address.token, ...message })}\n`);
  });
}

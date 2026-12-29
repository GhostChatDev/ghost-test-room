// Keeps a started game alive between two shell commands. One for each project, started by cli.mjs when an op needs it (lib/door.mjs).
//   node tools/godot/keeper.mjs <project>
// It ends by itself: at once when nothing is kept any more (the game stopped), after 10 minutes without a command (env KEEPER_IDLE, ms),
// or when its address file is no longer its own. What it kept ends with it.
import { randomBytes } from 'node:crypto';
import { rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:net';
import { call } from './lib/call.mjs';
import { addressOf, listen, readAddress, sameWord } from './lib/door.mjs';
import { Kept } from './lib/kept.mjs';
import { load } from './lib/registry.mjs';
import { killAll } from './lib/run.mjs';

const project = process.argv[2];
if (!project) { console.error('node tools/godot/keeper.mjs <project>'); process.exit(2); }
const IDLE = Number(process.env.KEEPER_IDLE) || 600_000;
const token = randomBytes(24).toString('hex');
const tools = await load();
const kept = new Kept();
let working = 0, clock, ending = false;

const mine = () => readAddress(project)?.token === token;

async function end() {
  if (ending) return;
  ending = true;
  if (mine()) rmSync(addressOf(project), { force: true });       // first, so that the next command starts a new one
  server.close();
  setTimeout(() => process.exit(0), 3000).unref();
  await kept.endAll();
  killAll();
  process.exit(0);
}

function rest() {
  clearTimeout(clock);
  if (working) return;
  if (kept.size === 0) end();
  else clock = setTimeout(end, IDLE);
}
kept.onEmpty = () => { if (!working) rest(); };

const server = createServer((socket) => {
  const stop = new AbortController();
  socket.on('error', () => {});
  socket.on('close', () => stop.abort(new Error('the command was stopped')));
  const say = (message) => { if (socket.writable) socket.write(`${JSON.stringify(message)}\n`); };
  let asked = false;
  listen(socket, async (line) => {
    let message;
    try { message = JSON.parse(line); } catch { return socket.destroy(); }
    if (asked || !sameWord(message?.token, token)) return socket.destroy();       // someone else on this machine
    asked = true;
    say({ heard: true });
    working++;
    clearTimeout(clock);
    try {
      const answer = await call(tools, message.tool, { ...message.given, project }, { door: 'shell', cwd: project, signal: stop.signal, progress: (progress) => say({ progress }), kept });
      say({ answer });
    } catch { /* the command is gone */ } finally {
      working--;
      socket.end(() => rest());
    }
  });
});

server.listen(0, '127.0.0.1', () => {
  writeFileSync(addressOf(project), JSON.stringify({ port: server.address().port, pid: process.pid, token }), { mode: 0o600 });
  clock = setTimeout(rest, 5000);                                    // nobody asked: go again
  setInterval(() => { if (!mine() && !working) end(); }, 3000).unref();
  for (const fault of ['uncaughtException', 'unhandledRejection']) process.on(fault, (error) => console.error(error));      // from now on one mistake of a tool must not take the game along
});
for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(signal, end);

// A running game that waits between two orders. gd/bridge.gd is the other end of the line; how it works stands there.
//   const game = await startGame(ctx, { scene, seed, pictures, watch, saves, args, window, ticks, patience })
//   const said = await game.ask({ op: 'step', n: 60 }, { signal, progress })      its answer as an object, or a Refusal
//   await game.stop()          game.over      '' while it lives, then in plain words how it ended
// The line: we listen on 127.0.0.1 at a port of the system for one game only, and it must say the secret word that only its environment had.
import { randomBytes } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:net';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { listen, sameWord } from './door.mjs';
import { alive, cache, locked, mark, sleep } from './files.mjs';
import { command, hasScreen, program } from './godot.mjs';
import { redIn, shown } from './log.mjs';
import { killTree, start } from './run.mjs';
import { Refusal } from './words.mjs';

const BRIDGE = fileURLToPath(new URL('../gd/bridge.gd', import.meta.url));
const TAIL = 60_000;                         // characters of the output that are kept, for the end of a game

/** Where the game writes user://. Not the real place: a tool that plays must not play over the saves of a person, nor over those of another app
 *  that plays the same project. So each program has a folder of its own as long as it lives; the next one goes on with that of one that has ended. */
async function savesFor(project, door, saves) {
  if (saves === 'real') return {};
  if (saves === 'once') return { folder: mkdtempSync(join(cache('saves'), 'once-')) };
  const name = join(cache('saves'), `${mark(project)}-${door}`);
  return locked(`saves-${mark(name)}`, () => {
    for (let i = 1; ; i++) {
      const folder = i === 1 ? name : `${name}-${i}`;
      const owner = existsSync(`${folder}.pid`) ? Number(readFileSync(`${folder}.pid`, 'utf8')) : 0;
      if (owner && owner !== process.pid && door !== 'shell' && alive(owner)) continue;       // the shell has one keeper; the last one may just be going
      writeFileSync(`${folder}.pid`, String(process.pid));
      if (saves !== 'keep') rmSync(folder, { recursive: true, force: true });
      mkdirSync(folder, { recursive: true });
      return { folder, others: i > 1 };
    }
  });
}

export class Live {
  over = '';
  #waiting = new Map();                      // id -> { done, stop, signs }
  #last = 0;
  #step = 0;
  #said = '';
  #socket;
  #bye = false;
  #stopping = false;
  #hung = false;

  how = {};                                  // what it was started with
  played = [];                               // every order that changed something, for record: { ...order, mark, step }

  /** Starts Godot and waits until the scene stands. */
  static async open(ctx, how) {
    const game = new Live();
    game.how = how;
    game.patience = how.patience * 1000;
    const word = randomBytes(24).toString('hex');
    const first = game.#wait(0, Math.max(game.patience, 60_000));       // the game speaks first
    first.catch(() => {});
    ({ folder: game.saves, others: game.others } = await savesFor(ctx.project, ctx.door, how.saves));
    const server = createServer((socket) => game.#knock(socket, word, server));
    await new Promise((done) => { server.listen(0, '127.0.0.1', done); });
    game.port = server.address().port;
    how.onPort?.(game.port);
    const own = how.watch && hasScreen();                                  // a person looks on: his own window, driver and loudspeakers
    const { file, args } = own ? { file: program(), args: argsOf(ctx.project, how) } : command(argsOf(ctx.project, how), { screen: how.pictures !== 'none' });
    const env = { ...(game.saves ? { XDG_DATA_HOME: game.saves, APPDATA: game.saves } : {}), STUDIO_GAME: JSON.stringify({ port: game.port, word, scene: how.scene, seed: how.seed, watch: how.watch ?? false, size: how.window, draw: how.pictures === 'all' ? 'all' : 'few' }) };
    game.child = start(file, args, { cwd: ctx.project, env });
    game.ended = new Promise((done) => {
      game.child.on('error', (error) => { server.close(); game.#end(`Can not start ${file}: ${error.code ?? error.message}`); done(); });
      game.child.on('close', (code, signal) => { server.close(); game.#end(game.#fate(code, signal)); done(); });
    });
    for (const pipe of [game.child.stdout, game.child.stderr]) {
      pipe.setEncoding('utf8');
      pipe.on('data', (part) => { game.#said = (game.#said + part).slice(-TAIL); });
    }
    const gone = () => killTree(game.child.pid);
    ctx.signal?.addEventListener('abort', gone, { once: true });
    try { game.hello = await first; } catch (error) {
      gone();
      throw ctx.signal?.aborted ? ctx.signal.reason : error;
    } finally { ctx.signal?.removeEventListener('abort', gone); }
    return game;
  }

  /** Somebody opened the line. The first message must be the word; every other caller is thrown out. */
  #knock(socket, word, server) {
    let known = false;
    socket.on('error', () => {});
    socket.setNoDelay(true);
    setTimeout(() => { if (!known) socket.destroy(); }, 5000).unref();
    listen(socket, (line) => {
      let message;
      try { message = JSON.parse(line); } catch { return socket.destroy(); }
      if (known) return this.#hear(message);
      if (!sameWord(message?.hello, word)) return socket.destroy();
      known = true;
      this.#socket = socket;
      this.pid = message.pid;
      server.close();                        // one game, one line
    });
  }

  #hear(message) {
    if (message.step !== undefined) this.#step = message.step;
    if (message.bye !== undefined) { this.#bye = true; this.#step = message.bye; this.#socket.end(); return; }
    const one = this.#waiting.get(message.id);
    if (!one) return;
    if (message.at !== undefined) return one.sign(message);
    this.#waiting.delete(message.id);
    clearTimeout(one.clock);
    if (message.no !== undefined) one.stop(new Refusal(message.no)); else one.done(message);
  }

  #wait(id, patience, progress) {
    return new Promise((done, stop) => {
      const one = { done, stop };
      const wind = () => { clearTimeout(one.clock); one.clock = setTimeout(() => this.#hang(), patience); };
      let told = 0;
      one.sign = (sign) => {
        wind();
        if (Date.now() - told < 4000) return;
        told = Date.now();
        progress?.(`step ${sign.at} of ${sign.of}`);
      };
      wind();
      this.#waiting.set(id, one);
    });
  }

  ask(order, { signal, progress } = {}) {
    if (this.over) throw new Refusal(this.over);
    signal?.throwIfAborted();
    const id = ++this.#last;
    const answer = this.#wait(id, this.patience, progress);
    this.#socket.write(`${JSON.stringify({ id, ...order })}\n`);
    if (!signal) return answer;
    const halt = () => this.#socket.write('{"op":"halt"}\n');            // the game stops walking and stays
    signal.addEventListener('abort', halt, { once: true });
    return answer.finally(() => signal.removeEventListener('abort', halt));
  }

  /** Like ask, for an order that moves or changes something: it is written down, with the places of all things after it. */
  async play(order, how) {
    const said = await this.ask({ ...order, mark: true }, how);
    const { to, around, show, ...rest } = order;                          // what only looks is left out
    if (order.op === 'strip') Object.assign(rest, { op: 'step', n: (order.count - 1) * order.every });
    if (order.op === 'perf') rest.op = 'step';
    if (said.walked !== undefined && rest.n) rest.n = said.walked || 1;    // a walk that was stopped by hand
    if (rest.op !== 'until' || said.walked) this.played.push({ ...rest, ...(rest.op === 'until' ? { op: 'step', code: undefined } : {}), mark: said.mark, step: said.step });
    return said;
  }

  /** No sign of life. A signal that Godot takes for a crash makes it print where the script was, and then it is ended.
   *  About one time in ten the signal lands while the engine holds one of its own locks; then its report waits for ever, and we go without the line. */
  async #hang() {
    this.#hung = true;
    if (this.pid && process.platform !== 'win32') {
      try { process.kill(this.pid, 'SIGSEGV'); } catch { /* gone */ }
      await Promise.race([this.ended, sleep(4000)]);
    }
    killTree(this.child.pid);
  }

  #fate(code, signal) {
    const errors = redIn(this.#said);
    const back = /GDScript backtrace[^\n]*\n((?:\s+\[\d+\][^\n]*\n)+)/.exec(this.#said.slice(Math.max(0, this.#said.lastIndexOf('Program crashed'))))?.[1] ?? '';
    const way = [...back.matchAll(/\[\d+\] (.*) \((?:res:\/\/)?(.*)\)/g)].filter((m) => !m[2].includes('/gd/bridge')).slice(0, 6).map((m) => `\n  ${m[2]} in ${m[1]}`).join('');
    const where = way ? ` It was here:${way}` : '';
    const at = `in step ${this.#step + 1}`;
    if (this.#hung) return `The game hung ${at}: no sign of life for ${this.patience / 1000} s, so it was stopped. An endless loop?${where || (process.platform === 'win32' ? '' : ' Godot could not say this time where it was. Start again with the same seed and do the same: it hangs in the same step, and nearly always the line is told.')}`;
    if (this.#stopping) return 'The game was stopped.';
    if (this.#bye && code === 0) return `The game quit by itself in step ${this.#step}.`;
    if (this.#bye) return `The game quit by itself in step ${this.#step}, with exit code ${code}.`;
    if (!this.#socket) return `The game did not start.\n${shown(errors, 6) || this.#said.trim().split('\n').slice(-6).join('\n') || `Godot ended with code ${code ?? signal}.`}`;
    return `The game crashed ${at} (${signal ?? `exit code ${code}`}).${where}${errors.length ? `\nThe last errors:\n${shown(errors.slice(-4))}` : ''}`;
  }

  #end(fate) {
    this.over ||= fate;
    for (const one of this.#waiting.values()) { clearTimeout(one.clock); one.stop(new Refusal(this.over)); }
    this.#waiting.clear();
    if (this.how.saves === 'once') rmSync(this.saves, { recursive: true, force: true });
    this.onOver?.();
  }

  async stop() {
    if (this.over) return;
    this.#stopping = true;
    try { this.#socket.write('{"id":-2,"op":"stop"}\n'); } catch { /* the line is closed */ }
    await Promise.race([this.ended, sleep(4000)]);
    if (!this.over) { killTree(this.child.pid); await Promise.race([this.ended, sleep(2000)]); }
  }
}

function argsOf(project, { watch, window, args, ticks, movie }) {
  return [
    ...(watch ? [] : ['--fixed-fps', String(ticks ?? 60), '--disable-vsync']),
    ...(movie ? ['--write-movie', movie] : []),
    '--resolution', window.join('x'),
    '--path', project, '-s', BRIDGE, ...(args?.length ? ['--', ...args] : []),
  ];
}

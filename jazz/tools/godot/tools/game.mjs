// The running game. It waits between two orders, so a reader may think as long as he likes and not one step passes.
import { readFileSync } from 'node:fs';
import { store } from '../lib/files.mjs';
import { Live } from '../lib/live.mjs';
import { pictureFile, sceneOf, setting, windowOf } from '../lib/live_start.mjs';
import { errorLines, told } from '../lib/live_words.mjs';
import { shown } from '../lib/log.mjs';
import { EXAMPLES, lengthOf, moves } from '../lib/moves.mjs';
import { told as story } from '../lib/played.mjs';
import { FROM, Misread, Refusal, count } from '../lib/words.mjs';

const NONE = 'No game is running. Start it: game op=start.';

const running = (ctx) => ctx.kept.get('game') ?? (() => { throw new Refusal(NONE); })();
const ask = (ctx, order) => running(ctx).ask(order, { signal: ctx.signal, progress: ctx.progress });

/** Starts a game in the place of the one before. Gives it, and the red lines of the import. */
async function open(ctx, how) {
  const red = await ctx.imported();
  await ctx.kept.end('game');
  ctx.progress('the game starts');
  const ticks = Number(setting(ctx.project, 'physics/common/physics_ticks_per_second')) || 60;
  const game = await Live.open(ctx, { ...how, ticks });
  await ctx.kept.set('game', game, () => game.stop());
  game.onOver = () => ctx.kept.gone('game', game);
  if (game.over) { ctx.kept.gone('game', game); throw new Refusal(game.over); }
  return { game, red };
}

async function start(ctx, { scene, seed = 1, pictures = 'few', saves = 'new', args = [], size, patience = 20, watch = false }) {
  const { game, red } = await open(ctx, { scene: sceneOf(ctx, scene), seed, pictures, saves, args, patience, watch, window: windowOf(ctx, size) });
  const lines = [`${watch ? 'The game runs in real time for people who watch; step n waits until n steps are over.' : 'The game stands after its first step and waits; it moves only when you say so (step, input, until).'} Seed ${seed}${saves === 'new' ? ', empty user://' : ''}.${saves === 'keep' && game.others ? ' Another app has this project open too; each has its own user://.' : ''}`];
  if (red?.length) lines.push(`The import said:\n${shown(red, 5)}`);
  return told(game.hello, lines.join('\n'));
}

const play = (ctx, order) => running(ctx).play(order, { signal: ctx.signal, progress: ctx.progress });

async function stop(ctx) {
  const game = running(ctx);
  await ctx.kept.end('game');
  return game.over;
}

async function record(ctx, { file }) {
  const game = running(ctx);
  if (!file.endsWith('.json')) throw new Misread(`A recording ends with .json, not ${file}.`);
  const full = ctx.toWrite(file);
  const { scene, seed, args, window } = game.how;
  if (!game.played.length) throw new Refusal('Nothing was played yet.');
  store(full, `{"scene": ${JSON.stringify(scene)}, "seed": ${seed}, "window": ${JSON.stringify(window)}, "args": ${JSON.stringify(args)}, "orders": [\n${game.played.map((o) => JSON.stringify(o)).join(',\n')}\n]}\n`);
  return `${file}: ${count(game.played.length, 'order')}, up to step ${game.played.at(-1).step}. Play it again: game op=replay file=${file}`;
}

async function replay(ctx, { file, pictures = 'few' }) {
  let was;
  try { was = JSON.parse(readFileSync(ctx.toRead(file), 'utf8')); } catch (error) { throw error instanceof Refusal ? error : new Refusal(`${file} is no recording: ${error.message}`); }
  if (!Array.isArray(was.orders)) throw new Refusal(`${file} is no recording of game op=record.`);
  const { game } = await open(ctx, { scene: was.scene, seed: was.seed, window: was.window, args: was.args, pictures, saves: 'new', patience: 20 });
  let other = 0, said = game.hello;
  const errors = [...said.news.errors];
  for (const [i, { mark: there, step, ...order }] of was.orders.entries()) {
    said = await play(ctx, order);
    errors.push(...said.news.errors);
    if (!other && (said.mark !== there || said.step !== step)) other = i + 1;
  }
  const first = other && was.orders[other - 1];
  const text = other ? `It went another way: after order ${other} of ${was.orders.length} (${first.op}, until step ${first.step}) something stands elsewhere than in the recording. That is right when you changed the game, else something is left to chance (randomize(), clocks, saves).`
    : `The same: after each of ${count(was.orders.length, 'order')} everything stood where it stood in the recording.`;
  const out = told({ ...said, walked: undefined, news: { errors, again: 0 } }, `${text} The game stands here now; go on from here.`);
  return { ...out, red: out.red || other > 0 };
}

const walked = (said, text = '') => told(said, [text, said.text].filter(Boolean).join('\n'));

async function shot(ctx, { around, to }) {
  const file = pictureFile(ctx, to, 'shot');
  const said = await ask(ctx, { op: 'shot', around, to: file });
  const [w, h] = said.size;
  const scale = w / said.drawn[0];
  return { ...told(said, around ? `${around}, ${w} x ${h}. For mouse places take a picture without around.` : `${w} x ${h}${scale === 1 ? '' : `; the game draws ${said.drawn.join(' x ')}`}. Mouse and touch count in pixels of this picture.`), pictures: [file] };
}

async function strip(ctx, { count: n = 6, every = 6, do: hands, show, around, to }) {
  const file = pictureFile(ctx, to, 'strip');
  const said = await play(ctx, { op: 'strip', count: n, every, do: moves(hands), show, around, to: file });
  return { ...walked(said, `Steps ${said.taken.join(', ')}.`), pictures: [file] };
}

async function perf(ctx, { n = 120, do: hands }) {
  const said = await play(ctx, { op: 'perf', n, do: moves(hands) });
  const ms = ([mean, most, worst]) => `${mean.toFixed(2)} ms on average, 95 of 100 below ${most.toFixed(2)}, worst ${worst.toFixed(2)}`;
  const slow = /llvmpipe|softpipe|swiftshader/i.test(said.device) ? ' (drawn without a graphics card: do not judge this)' : '';
  return told(said, [`A step may take 16.7 ms in all.`, `_physics_process and physics: ${ms(said.rules)}`, `_process: ${ms(said.process)}`, `picture: ${ms(said.picture)}${slow}`,
    `${said.OBJECT_NODE_COUNT} nodes, ${said.OBJECT_ORPHAN_NODE_COUNT} without a parent, ${said.OBJECT_COUNT} objects, ${(said.MEMORY_STATIC / 1048576).toFixed(0)} MB`,
    `${said.RENDER_TOTAL_DRAW_CALLS_IN_FRAME} draw calls, ${said.RENDER_TOTAL_PRIMITIVES_IN_FRAME} primitives, ${(said.RENDER_VIDEO_MEM_USED / 1048576).toFixed(0)} MB of pictures`].join('\n'));
}

async function until(ctx, { code, n = 600, do: hands, show }) {
  const said = await play(ctx, { op: 'until', code, n, do: moves(hands), show });
  const out = walked(said, said.true ? (said.stale ? `True all the time, ${count(said.walked, 'step')}.` : `True after ${count(said.walked, 'step')}.`) : said.walked < n ? 'The code broke.' : `Not true in ${count(n, 'step')}.`);
  return { ...out, red: out.red || !said.true };
}

/** The game forgets what it has told; the last list stays here, so that from= can read on in it. */
async function errors(ctx, { from }) {
  const game = running(ctx);
  if (from && game.report) return game.report;
  const said = await ask(ctx, { op: 'errors' });
  const all = ['error', 'warning'].map((kind) => [said.errors.filter((e) => e.kind === kind).length, kind]).filter(([n]) => n).map(([n, kind]) => count(n, kind)).join(' and ');
  const lines = all ? [`${all} since last asked${said.others ? `; ${said.others} others came after them and were not kept` : ''}:`, ...errorLines(said.errors)] : ['No errors since last asked.'];
  const last = said.prints.slice(-40);
  if (last.length) lines.push(said.printed > last.length ? `Printed, the last ${last.length} of ${count(said.printed, 'line')}:` : 'Printed:', ...last.map((l) => `  ${l}`));
  return (game.report = { text: lines.join('\n'), red: said.errors.some((e) => e.kind === 'error') });
}

const STEPS = { type: 'integer', says: 'how many steps, 60 are a second', min: 1, max: 36000 };
const DO = { type: 'array', items: 'string', says: 'what the hands do meanwhile, for example "hold right for 60", "tap jump at 20"; all forms: help tool=game op=input' };
const SCENE = { type: 'string', says: 'a scene file; without it the main scene' };
const AROUND = { type: 'string', says: 'only the part around this node, larger' };
const TO = { type: 'string', says: 'a .png in the project; without it one of our own notes' };
const PICTURES = { type: 'string', says: 'few (if not said): draws only when somebody looks; all: every step, slow without a graphics card; none: no screen at all, no shot', one_of: ['few', 'all', 'none'] };
const FILE = { type: 'string', says: 'a .json in the project', required: true };
const SHOW = { type: 'array', items: 'string', says: 'values to see afterwards, as in get: hero.position' };
const CODE = { type: 'string', says: 'GDScript; $hero finds a node as in get' };
const LIST = { type: 'array', items: 'string', says: 'hero, hero.position, foe#2.hp ...' };
const WHAT = 'Nodes are found by name, script or class: hero, foe#2, Room/Hero, an autoload; then a dot and a property: hero.velocity.x';
const live = { keeps: true, runs: true };

export default {
  name: 'game',
  says: 'Plays the game as a player does. It waits between two calls: press, look, measure.',
  more: () => `What to know
  The game waits between two calls. In between nothing moves, however long you think. 60 steps are a second (physics/common/physics_ticks_per_second).
  The same start and the same moves give the same game, to the last digit. Not fixed by the seed: what a game reads from the clock, its own randomize() and RandomNumberGenerator.
  do= begins with the next step (at 0). "hold" without "for" stays down over calls until "release"; the last line of every answer says what is held.
  set and eval change values at once; places that physics works out follow with the next step.
  user:// is an empty folder of our own, so no save of a person is touched (saves=keep or real changes that). Nothing is written into the project but what you name.
  On a machine with a screen the mouse of the game is the real one; leave it alone meanwhile, or start with pictures=none.

A game played to its goal, as it was typed (sent: op, and the same keys). Under each call: what the answer said, and the thought.
${story()}`,
  ops: {
    start: {
      says: 'Starts the game and stops after its first step. An older one ends.',
      args: {
        scene: SCENE,
        pictures: PICTURES,
        seed: { type: 'integer', says: 'for randi() and the like, 1 if not said' },
        saves: { type: 'string', says: 'user:// of the game. new: empty; keep: as the last game of this app left it; real: the one of the person', one_of: ['new', 'keep', 'real'] },
        size: { type: 'string', says: 'of the window, "1280x720"' },
        args: { type: 'array', items: 'string', says: 'words for OS.get_cmdline_user_args()' },
        watch: { type: 'boolean', says: 'true: in real time, in a window with sound, for a person who looks on; nothing waits then' },
        patience: { type: 'integer', says: 'seconds without a sign of life before it counts as hung, 20 if not said', min: 2, max: 600 },
      },
      example: { scene: 'game/main.tscn' }, ...live, run: start,
    },
    stop: { says: 'Ends the game.', args: {}, example: {}, keeps: true, run: stop },
    state: { says: 'Where the game is: scene, picture, buttons it knows, groups, autoloads, last prints.', args: {}, example: {}, keeps: true, run: async (ctx) => told(await ask(ctx, { op: 'state' })) },
    step: { says: 'Lets the game run for n steps, 1 if not said.', args: { n: STEPS, do: DO, show: SHOW }, example: { n: 90, do: 'hold right for 60, tap jump at 20', show: 'hero.position' }, ...live, run: async (ctx, { n = 1, do: hands, show }) => walked(await play(ctx, { op: 'step', n, do: moves(hands), show })) },
    input: {
      says: 'Presses, clicks, touches and types, and lets the game run until that is over.',
      more: `Forms, one line each (separate them by commas in the shell):\n  ${EXAMPLES.join('\n  ')}\nNames are the actions of the game or plain ones: space, a, left, enter, mouse_left, pad_a, pad_left_x+ (key:left when an action has the same name). "at 20" is 20 steps from now, "for 8" lasts 8 steps, without it a thing stays down until you release it. A tap lasts 3 steps. An action is pressed by its first key, so everything else on that key happens too, as in life. Places are pixels of the picture that shot gives, from the top left.`,
      args: { do: { ...DO, required: true }, show: SHOW }, example: { do: 'hold right for 60, hold jump at 20 for 12' }, ...live,
      run: async (ctx, { do: hands, show }) => { const list = moves(hands); return walked(await play(ctx, { op: 'step', n: lengthOf(list), do: list, show })); },
    },
    until: {
      says: 'Lets the game run until a piece of GDScript is true, or n steps are over (600 if not said; then the answer is red).',
      more: 'With moves, what is true already must become false and true again: "hero.on_floor" with do="tap jump" ends when it has landed.',
      args: { code: { ...CODE, required: true }, n: STEPS, do: DO, show: SHOW }, example: { code: '$hero.position.x > 300 or $hero.hp < 1', do: 'hold right', show: 'hero.position' }, ...live, run: until,
    },
    tree: {
      says: 'The nodes with class, script, place and groups.',
      args: { node: { type: 'string', says: 'from here; without it the scene; root: everything' }, depth: { type: 'integer', says: 'how deep, 3 if not said', min: 0 }, match: { type: 'string', says: 'only what has this in name, class or script, or is in this group; any depth' }, from: FROM },
      example: { match: 'foe' }, ...live, run: async (ctx, { depth = 3, ...rest }) => told(await ask(ctx, { op: 'tree', depth, ...rest })),
    },
    get: {
      says: 'Reads values; a node alone gives an overview with all variables of its script.', more: WHAT + '. A piece of GDScript works too.',
      args: { what: { ...LIST, required: true }, from: FROM }, example: { what: 'hero.position, hero.hp' }, ...live, run: async (ctx, { what }) => told(await ask(ctx, { op: 'get', what: what })),
    },
    set: {
      says: 'Changes a value while the game runs, to try something out. The project stays as it is.', more: `${WHAT}. A list fits a Vector2, a Color or a Rect2: [120, 40]. The picture shows it after the next step.`,
      args: { name: { type: 'string', says: 'what to change: hero.position', required: true }, value: { type: 'any', says: 'number, text, true, [x, y], "res://..." or GDScript text like Vector2(1, 2)', required: true } },
      example: { name: 'hero.position', value: [120, 40] }, ...live, run: async (ctx, { name, value }) => told(await play(ctx, { op: 'set', what: name, value })),
    },
    call: {
      says: 'Calls a function of a node and gives back what it returns.',
      args: { name: { type: 'string', says: 'node and function: hero.take_hit', required: true }, with: { type: 'array', items: 'any', says: 'its arguments; a node as "$foe#2"' } },
      example: { name: 'hero.take_hit', with: [2] }, ...live, run: async (ctx, { name, with: given = [] }) => told(await play(ctx, { op: 'call', what: name, with: given })),
    },
    eval: {
      says: 'Runs GDScript in the game: one line gives its value, of several the last one.', more: 'There is `scene`, `root`, `tree`, `$hero` (found as in get), `node("foe#2")`, and the classes and autoloads of the game. No await: use step.',
      args: { code: { ...CODE, required: true } }, example: { code: '$hero.position.distance_to($foe#1.position)' }, ...live, run: async (ctx, { code }) => told(await play(ctx, { op: 'eval', code })),
    },
    shot: { says: 'A picture of the game as it stands.', args: { around: AROUND, to: TO }, example: { around: 'hero' }, ...live, run: shot },
    strip: {
      says: 'Several pictures across a time, side by side, each with its step: the way to see a movement.',
      args: { count: { type: 'integer', says: 'how many, 6 if not said', min: 2, max: 24 }, every: { type: 'integer', says: 'steps between two, 6 if not said', min: 1, max: 600 }, do: DO, show: SHOW, around: AROUND, to: TO },
      example: { do: 'tap jump', count: 8, every: 5, around: 'hero' }, ...live, run: strip,
    },
    ui: { says: 'Buttons, fields and labels in the picture, with words and places.', args: { from: FROM }, example: {}, ...live, run: async (ctx) => told(await ask(ctx, { op: 'ui' })) },
    click: { says: 'Clicks a button by its word, when nothing covers it.', args: { text: { type: 'string', says: 'on the button, or its name; Buy#2 is the second', required: true }, show: SHOW }, example: { text: 'Start' }, ...live, run: async (ctx, { text, show }) => told(await play(ctx, { op: 'click', text, show })) },
    scene: { says: 'Changes to another scene.', args: { scene: SCENE }, example: { scene: 'game/main.tscn' }, ...live, run: async (ctx, { scene }) => told(await play(ctx, { op: 'scene', scene: sceneOf(ctx, scene) })) },
    perf: { says: 'Lets the game run n steps (120 if not said) and says how long they take.', args: { n: STEPS, do: DO }, example: { n: 120, do: 'hold right' }, ...live, run: perf },
    record: { says: 'Writes down all that was done since the start, as a file in the project.', args: { file: FILE }, example: { file: 'tests/played/first_room.json' }, keeps: true, run: record },
    replay: {
      says: 'Starts the game anew and does all of a recording again. Tells whether everything stands in the same places; the game then waits there.', args: { file: FILE, pictures: PICTURES },
      example: { file: 'tests/played/first_room.json' }, ...live, run: replay,
    },
    errors: { says: 'Errors, warnings and prints since last asked, each once, with file, line and the way there.', more: 'With from= it is the last list once more, from that line; without it a new one.', args: { from: FROM }, example: {}, keeps: true, run: errors },
  },
};

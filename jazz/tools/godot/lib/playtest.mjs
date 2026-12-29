// Lets the game's own test player play many rounds with worse and better hands, and says in plain words what came of it. gd/playtest.gd plays, this counts.
import { availableParallelism } from 'node:os';
import { existsSync, rmSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { cache } from './files.mjs';
import { ffmpeg, mp4 } from './film.mjs';
import { pictureFile } from './live_start.mjs';
import { run } from './run.mjs';
import { Misread, Refusal } from './words.mjs';

const SCRIPT = fileURLToPath(new URL('../gd/playtest.gd', import.meta.url));
export const SKILLS = ['new', 'usual', 'good'];
const PLAYER = { new: 'a new player', usual: 'a usual player', good: 'a good player' };
/** How often the usual player shall win, in rounds of 100. These are our own aims, not measured on people: change them here. */
export const FAIR = { road: [60, 95], boss: [30, 70] };
const LUCK = 10;                             // a masher may win by luck: not more often than so many times of 100
const DULL = 8;                              // seconds in which nobody is hit and nobody gets on: longer is dull
const EACH = 5;                              // rounds that one Godot plays before the next one takes over: so no core stands idle at the end

const share = (some, all) => Math.round(100 * some.length / Math.max(all.length, 1));
const middle = (list) => [...list].sort((a, b) => a - b)[Math.floor(list.length / 2)] ?? 0;
const most = (list, key, n = 3) => { const by = new Map(); for (const x of list) by.set(key(x), (by.get(key(x)) ?? 0) + 1); return [...by].sort((a, b) => b[1] - a[1]).slice(0, n); };
const place = ([x, y]) => `sign ${x}, row ${y}`;
const near = (at) => [Math.round(at[0] / 4) * 4, Math.round(at[1] / 4) * 4].join();          // places closer than a few signs are one place
const times = (n) => (n === 1 ? 'once' : `${n} times`);

/** What all rounds say together. -> { text, red } */
export function report(rounds, aim) {
  const of = (who) => rounds.filter((r) => r.who === who), won = (list) => list.filter((r) => r.end === 'won'), duel = rounds.some((r) => r.duel), kind = aim ?? (duel ? 'boss' : 'road'), [low, high] = FAIR[kind];
  const endless = rounds.some((r) => r.far !== undefined), far = (list) => middle(list.map((r) => r.far)), on = (list) => list.filter((r) => r.end === 'time');       // no end: nobody wins, one says how far
  const out = [], red = [], judge = ['usual', 'good', 'new'].find((s) => of(s).length), judged = of(judge), wins = share(won(judged), judged);
  if (judge === 'usual' && endless) out.push(`NO END: a runner is never won. A usual player gets ${far(judged)} m and is still running after the time in ${share(on(judged), judged)} of 100.`, `  We have no aim yet for how far is fair (${judged.length} rounds played).`);
  else if (judge === 'usual') out.push(wins > high ? `TOO EASY: a usual player wins ${wins} of 100.` : wins < low ? `TOO HARD: a usual player wins ${wins} of 100.` : `FAIR: a usual player wins ${wins} of 100.`, `  Fair for a ${kind} is ${low} to ${high} of 100 (${judged.length} rounds played).`);
  for (const skill of SKILLS) {
    const all = of(skill); if (!all.length) continue;
    const good = won(all), lost = all.filter((r) => r.end === 'lost'), late = all.filter((r) => r.end === 'time'), rows = [`${PLAYER[skill]}: won ${good.length} of ${all.length}`];
    if (endless) rows[0] = `${PLAYER[skill]}: ${far(all)} m (${Math.min(...all.map((r) => r.far))} to ${Math.max(...all.map((r) => r.far))}), still running ${late.length} of ${all.length}`;
    if (good.length) rows[0] += `, in ${Math.round(middle(good.map((r) => r.s)))} s (${Math.round(Math.min(...good.map((r) => r.s)))} to ${Math.round(Math.max(...good.map((r) => r.s)))})${all[0].full ? `, with ${share(Array(Math.round(middle(good.map((r) => r.hp)) * 10)), Array(Math.round(all[0].full * 10)))} of 100 health left` : ''}`;
    const ends = most(lost, (r) => { const h = r.hurt.at(-1); return h ? `by ${h.by}${duel || endless ? '' : ` near ${place(near(h.at).split(',').map(Number))}`}` : `near ${place(near(r.at).split(',').map(Number))}`; }), rest = lost.length - ends.reduce((n, e) => n + e[1], 0);
    for (const [what, n] of ends) rows.push(`died ${times(n)}, ${what}`); if (rest) rows.push(`died ${times(rest)} elsewhere`);
    if (late.length && !endless) rows.push(`${times(late.length)} the time was over: ${most(late, (r) => place(r.at)).map(([p, n]) => `${p} (${n})`).join(', ')}`);
    const hits = all.flatMap((r) => r.hurt); if (hits.length) rows.push(`hurt ${(hits.length / all.length).toFixed(1)} times a round: ${most(hits, (h) => h.by, 4).map(([by, n]) => `${by} ${n}`).join(', ')}`);
    const where = duel || endless ? [] : most(hits, (h) => near(h.at), 1); if (where.length && where[0][1] > hits.length * 0.4 && hits.length >= 5) rows.push(`${share(Array(where[0][1]), hits)} of 100 hits fall near ${place(where[0][0].split(',').map(Number))}`);
    const held = endless ? [] : all.flatMap((r) => r.stuck.map((s) => near(s))); for (const [at, n] of most(held, (x) => x)) rows.push(`does not get on near ${place(at.split(',').map(Number))}: ${times(n)}`);
    const dull = [...all].sort((a, b) => (b.dull ?? 0) - (a.dull ?? 0))[0]; if (dull.dull > DULL) rows.push(`longest time in which nothing happens: ${Math.round(dull.dull)} s near ${place(dull.dull_at)} (seed ${dull.seed})`);
    const blows = good.flatMap((r) => ['attack', 'shoot', 'special', 'dash'].map((b) => [b, r.pressed[b] ?? 0])), sum = blows.reduce((n, b) => n + b[1], 0), top = most(blows.flatMap(([b, n]) => Array(n).fill(b)), (b) => b, 1)[0];
    if (sum && top[1] / sum > 0.9) rows.push(`${Math.round(100 * top[1] / sum)} of 100 presses in the rounds he won are ${top[0]}: one button is enough`);
    const watched = endless ? lost : [...lost, ...late]; if (watched.length) rows.push(`to watch: seed ${watched.slice(0, 3).map((r) => r.seed).join(', ')}`);
    out.push('', ...rows.map((r, i) => (i ? `  ${r}` : r)));
  }
  const played = rounds.filter((r) => SKILLS.includes(r.who)), used = new Set(played.flatMap((r) => Object.keys(r.pressed))), idle = ['jump', 'attack', 'shoot', 'dash', 'special', 'up', 'down'].filter((b) => !used.has(b));
  if (played.length && idle.length) out.push('', `never pressed by the test player: ${idle.join(', ')}. It does not know them, or nothing in the game asks for them.`);
  const still = of('still'), mash = of('masher'); if (still.length || mash.length) out.push('');
  if (endless) for (const [list, name, most_] of [[still, 'only stands there', 0], [mash, 'presses anything without looking', LUCK]]) {
    if (!list.length) continue; const bad = share(on(list), list) > most_; out.push(`${bad ? 'RED: ' : ''}who ${name} gets ${far(list)} m, still running ${on(list).length} of ${list.length}.`); if (bad) red.push(name);
  }
  else if (still.length) { const n = won(still).length; out.push(n ? `RED: who only stands there wins ${n} of ${still.length}.` : `who only stands there does not win (${still.length} tried).`); if (n) red.push('still'); }
  if (mash.length && !endless) { const n = share(won(mash), mash); out.push(n > LUCK ? `RED: who presses anything without looking wins ${won(mash).length} of ${mash.length}.` : `who presses anything without looking wins ${won(mash).length} of ${mash.length}.`); if (n > LUCK) red.push('masher'); }
  out.push('', 'How late and how often wrong each player is, is our own guess, not measured on people (HANDS in gd/playtest.gd).');
  if (judge === 'usual' && !endless) out.push('', wins > high ? 'To make it harder: a shorter `warn`, more `hp` for the foes, one more foe. One thing at a time, then the same seed again.' : wins < low ? 'To make it easier: a longer `warn`, less `damage`, more `max_hp`, more room where he dies most. One thing at a time, then the same seed again.' : 'The test player is no person: let somebody play it too.');
  return { text: out.join('\n'), red: red.length > 0 };
}

/** One round alone is there to be watched: a movie, and its last four seconds as one picture for whoever can not see a movie. */
async function watch(ctx, job) {
  const avi = join(cache('pictures'), `round-${process.pid}-${Date.now().toString(36)}.avi`), film = pictureFile(ctx, '', 'round', '.mp4'), end = pictureFile(ctx, '', 'round');
  try {
    const said = await ctx.godot(['--fixed-fps', '60', '--write-movie', avi, '-s', SCRIPT, '--', JSON.stringify(job)], { screen: true, limit: job.limit * 6000 + 60_000 });
    const round = said.out.split(/\r?\n/).find((l) => l.startsWith('ROUND ')); if (!round) return { text: `The round did not come to an end.\n${said.errors.slice(0, 5).map((e) => `${e.file}:${e.line} ${e.text}`).join('\n')}`, red: true };
    const r = JSON.parse(round.slice(6)), last = r.hurt.at(-1), words = `${PLAYER[r.who]}, seed ${r.seed}: ${r.end === 'time' ? 'the time was over' : r.end} after ${r.s} s at ${place(r.at)}${r.end === 'lost' && last ? `, by ${last.by}` : ''}. Hurt ${times(r.hurt.length)}.`;
    if (!(await mp4(ctx, ['-i', avi], film))) return { text: `${words}\nThere is no ffmpeg here, so it stays a large movie: ${avi}` };
    const strip = await run(ffmpeg(), ['-v', 'error', '-y', '-sseof', '-4', '-i', film, '-vf', 'fps=3,scale=480:-2,tile=3x4', '-frames:v', '1', end], { signal: ctx.signal, limit: 60_000 });
    if (strip.code !== 0) return { text: `${words}\nThe whole round: ${film}` };
    return { text: `${words}\nThe whole round: ${film}\nIts last four seconds, three pictures each: ${end}`, pictures: [end] };
  } finally { if (ffmpeg()) rmSync(avi, { force: true }); }
}

async function play(ctx, { times: many = 100, skill = 'usual', seed = 1, limit = 180 }) {
  if (![...SKILLS, 'all'].includes(skill)) throw new Misread(`There is no player "${skill}". There is: ${SKILLS.join(', ')}, all.`);
  const needs = ['game/main.tscn', 'game/main.gd', 'tests/bot.gd', 'kit/action/act_input.gd'].filter((f) => !existsSync(join(ctx.project, f)));
  if (needs.length) throw new Refusal(`This plays the 2D games that \`studio new\` makes, with their own test player. Here is no ${needs.join(', no ')}.`);
  await ctx.imported();
  if (many === 1 && skill !== 'all') return watch(ctx, { who: [skill], from: seed, times: 1, limit });
  const work = [], add = (who, n, most) => { for (let i = 0; i < n; i += EACH) work.push({ who: [who], from: seed + i, times: Math.min(EACH, n - i), limit: most }); };
  for (const s of skill === 'all' ? SKILLS : [skill]) add(s, many, limit);
  add('masher', Math.min(Math.ceil(many / 5), 20), Math.min(limit, 60)); add('still', 1, Math.min(limit, 60));
  const all = work.reduce((n, w) => n + w.times, 0), rounds = [], began = Date.now(); let next = 0, broken = '';
  await Promise.all(Array.from({ length: Math.min(availableParallelism(), 8, work.length) }, async () => {
    while (next < work.length && !broken) {
      const w = work[next++], said = await ctx.godot(['--fixed-fps', '60', '-s', SCRIPT, '--', JSON.stringify(w)], { limit: w.times * w.limit * 1000 + 60_000 });
      const got = said.out.split(/\r?\n/).filter((l) => l.startsWith('ROUND ')).map((l) => JSON.parse(l.slice(6))); rounds.push(...got); ctx.progress(`${rounds.length} of ${all} rounds`);
      if (got.length < w.times) broken = `Only ${got.length} of ${w.times} rounds came to an end (${w.who[0]}, seed ${w.from}).\n${said.errors.slice(0, 5).map((e) => `${e.file}:${e.line} ${e.text}`).join('\n')}`;
    }
  }));
  if (broken) return { text: broken, red: true };
  rounds.sort((a, b) => a.seed - b.seed); const { text, red } = report(rounds);
  return { text: `${text}\n\n${rounds.length} rounds, seeds ${seed} to ${seed + many - 1}, in ${Math.round((Date.now() - began) / 1000)} s. The same seeds play the same rounds. To watch one: skill=... seed=... times=1.`, red };
}

/** The op `playtest` of the tool `test`. */
export const playtest = {
  says: 'Many rounds by a test player: too hard, too easy, where it dies or is stuck.',
  more: 'For the 2D games of `studio new`, without a screen. Standing still or mashing buttons must not win: that is red. The game\'s own tests/bot.gd plays; `skill` says how good its hands are: how late it understands a warning, how often it dozes, how often it presses the wrong button (HANDS in gd/playtest.gd). Fair: a road is won 60 to 95 times of 100, a duel 30 to 70 (FAIR in lib/playtest.mjs). The same seed plays the same rounds; times=1 films that one round. It is no person: it tells whether a change made the game harder, not whether it is fun.',
  args: {
    times: { type: 'integer', says: 'rounds; 100', min: 1, max: 1000 }, skill: { type: 'string', says: `one of ${SKILLS.join(', ')}, all; usual if not said` },
    seed: { type: 'integer', says: 'the first round', min: 1, max: 1_000_000 }, limit: { type: 'integer', says: 'seconds of the game for one round; 180', min: 5, max: 1800 },
  },
  example: { times: 20, skill: 'all' }, runs: true, run: play,
};

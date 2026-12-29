// Pictures of things that are not the running game: one scene, one move, two pictures side by side, a movie.
import { existsSync, rmSync } from 'node:fs';
import { join } from 'node:path';
import { film, ffmpeg, mp4 } from '../lib/film.mjs';
import { cache } from '../lib/files.mjs';
import { toRead } from '../lib/paths.mjs';
import { Live } from '../lib/live.mjs';
import { pictureFile, sceneOf, windowOf } from '../lib/live_start.mjs';
import { told } from '../lib/live_words.mjs';
import { moves as hands } from '../lib/moves.mjs';
import { count } from '../lib/words.mjs';

/** A game of its own for one picture or movie; a game that runs in `game` is not touched. */
async function live(ctx, how, work) {
  await ctx.imported();
  const game = await Live.open(ctx, { seed: 1, saves: 'once', args: [], ticks: 60, patience: 60, pictures: 'few', ...how });
  try { return await work(game); } finally { await game.stop(); }
}

async function scene(ctx, { scene: path, view, size, steps = 2, to }) {
  const file = pictureFile(ctx, to, 'scene');
  return live(ctx, { scene: sceneOf(ctx, path), window: windowOf(ctx, size) }, async (game) => {
    const first = [...game.hello.news.errors];
    first.push(...(await game.ask({ op: 'step', n: steps }, ctx)).news.errors);
    const { text } = await game.ask({ op: 'frame', view }, ctx);
    const said = await game.ask({ op: 'shot', to: file }, ctx);
    said.news.errors.unshift(...first);
    return { ...told(said, text), pictures: [file] };
  });
}

const press = (list) => hands(list).map((m) => {
  if (m.do !== 'press' || !m.len) throw new TypeError(m.what);
  return `${m.what}:${m.at}-${m.len}`;
}).join(',');

async function move(ctx, { move: names, stage, sheet, rig, do: list, clip = false }) {
  const { text, red, folders } = await film(ctx, sheet || rig ? [] : names, { stage, sheet, rig, ...(sheet || rig ? { clip: names.join(',') } : {}), press: list?.length ? press(list) : '' }, { movie: clip });
  const pictures = folders.map((f) => join(f, 'film.png')).filter(existsSync);
  const more = folders.length ? `\nBeside film.png: shape.png (outline), path.png (ways of hand and blade), facts.json${clip ? ', clip.mp4' : ''}${folders.some((f) => existsSync(join(f, 'pair.png'))) ? ', pair.png (before and after)' : ''}. LOOK at film.png; no complaint does not mean beautiful.` : '';
  return { text: text + more, red, pictures };
}

async function compare(ctx, { a, b, to }) {
  const [one, two] = [a, b].map((path) => toRead([ctx.project, ctx.maybeStudio, cache('pictures')], path));
  const file = pictureFile(ctx, to, 'compare');
  const { value: v } = await ctx.job('compare.gd', { a: one, b: two, to: file });
  const sizes = String(v.sizes[0]) === String(v.sizes[1]) ? '' : ` The second is ${v.sizes[1].join(' x ')}, the first ${v.sizes[0].join(' x ')}; it was scaled to fit.`;
  const [x, y, w, h] = v.box;
  return { text: (v.part === 0 ? 'No difference that an eye can see.' : `${(v.part * 100).toFixed(2)} % of the picture differs, all within ${w} x ${h} px from ${x}, ${y}; the strongest by ${Math.round(v.worst * 100)} % of a colour.`) + `${sizes}\nLeft a, middle b, right the difference in red to yellow.`, pictures: [file] };
}

async function movie(ctx, { scene: path, seconds = 5, do: list, size, to }) {
  const file = pictureFile(ctx, to, 'movie', '.mp4');
  const avi = join(cache('pictures'), `movie-${process.pid}-${Date.now().toString(36)}.avi`);
  try {
    const said = await live(ctx, { scene: sceneOf(ctx, path), window: windowOf(ctx, size), movie: avi, pictures: 'all' }, (game) => game.ask({ op: 'step', n: Math.round(seconds * 60), do: hands(list) }, ctx));
    const made = await mp4(ctx, ['-i', avi], file);
    const text = made ? `${count(seconds, 'second')} with sound: ${file}` : `There is no ffmpeg here, so it stays a large movie: ${avi}`;
    return told(said, `${text}\nYou can't see a movie? The same moment in pictures: game op=strip.`);
  } finally { if (ffmpeg()) rmSync(avi, { force: true }); }
}

const TO = { type: 'string', says: 'a file in the project; without it one of our own notes' };
const STAGE = { type: 'string', says: 'where the actor stands: a .tscn, a .gd or a folder with tools/look_stage.gd; without it tools/look_stage.gd' };
const SCENE = { type: 'string', says: 'a scene file; without it the main scene' };
const SIZE = { type: 'string', says: 'of the window, "1280x720"' };
const DO = { type: 'array', items: 'string', says: 'what the hands do, as in game op=input: "hold right for 60"' };

export default {
  name: 'look',
  says: 'Pictures of one scene, one move with measured faults, before and after, a movie. After every visible change.',
  ops: {
    scene: {
      says: 'A picture of any scene, with a camera and a light of ours when it has none.',
      args: { scene: SCENE, view: { type: 'string', says: '3D, from where', one_of: ['quarter', 'front', 'side', 'back', 'top'] }, size: SIZE, steps: { type: 'integer', says: 'that run first, 2 if not said', min: 1, max: 6000 }, to: TO },
      example: { scene: 'game/foe.tscn' }, runs: true, run: scene,
    },
    move: {
      says: 'Films a move step by step and measures it: startup, contact, freeze, sliding feet, jumps in the outline. Needs the kit look.',
      more: 'Every step is one cell of film.png. Filming the same move again lays before and after side by side (pair.png). A clip of a sheet or a rig body alone: sheet= or rig=, and move= is the clip. Files go to look_film/ in the project, which git and Godot leave out.',
      args: { move: { type: 'array', items: 'string', says: 'one or more; the names: op=moves', required: true }, stage: STAGE, sheet: { type: 'string', says: 'a baked sheet, art/hero' }, rig: { type: 'string', says: 'a body of kit/rig' }, do: DO, clip: { type: 'boolean', says: 'also clip.mp4 with sound, for people (slower, needs ffmpeg)' } },
      example: { move: 'combo' }, runs: true, run: move,
    },
    moves: { says: 'Which moves can be filmed.', args: { stage: STAGE }, example: {}, runs: true, run: async (ctx, { stage }) => { const { text, red } = await film(ctx, ['moves'], { stage }); return { text, red }; } },
    compare: {
      says: 'Two pictures and their difference side by side, with numbers.', args: { a: { type: 'string', says: 'a picture', required: true }, b: { type: 'string', says: 'another one', required: true }, to: TO },
      example: { a: 'shots/before.png', b: 'shots/after.png' }, breaks: true, run: compare,
    },
    movie: {
      says: 'An mp4 of the game with sound, for people; 5 seconds if not said. Needs ffmpeg.',
      args: { scene: SCENE, seconds: { type: 'number', says: 'how long', min: 0.1, max: 120 }, do: DO, size: SIZE, to: TO }, example: { seconds: 8, do: 'tap jump at 30, hold right at 60 for 200' }, runs: true, run: movie,
    },
  },
};

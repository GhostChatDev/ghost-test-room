// Pictures, sounds and models: what they are like, how Godot imports them, their colours and the cells of a sheet.
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, rmSync, statSync } from 'node:fs';
import { basename, dirname, join } from 'node:path';
import { cache } from '../lib/files.mjs';
import { PRESETS, changed, made, read, write } from '../lib/imports.mjs';
import { modelOf } from '../lib/model.mjs';
import { ask } from '../lib/settings.mjs';
import { floatsOf, measure, wavOf } from '../lib/sound.mjs';
import { FROM, Misread, Refusal, count } from '../lib/words.mjs';

const KINDS = { picture: /\.(png|jpe?g|webp|bmp|tga|svg)$/i, sound: /\.(wav|ogg|mp3)$/i, model: /\.(glb|gltf)$/i };
const kindOf = (path) => Object.keys(KINDS).find((k) => KINDS[k].test(path));
const HOW = { 'empty lines': 'found by the empty lines between them', smallest: 'a guess: the smallest cells that cut nothing, look at it', colours: 'a guess by the colours, look at it' };
const near = (x, digits = 1) => (Number.isFinite(x) ? x.toFixed(digits) : 'silent');
const share = (x) => (x > 0 && x < 0.001 ? '<0.1%' : `${(x * 100).toFixed(1)}%`);

function there(ctx, path, kind) {
  const full = ctx.toRead(path);
  if (kind && kindOf(full) !== kind) throw new Misread(`${path} is no ${kind}.`);
  return full;
}

const looks = (ctx, path, data) => ctx.job('picture.gd', { path: there(ctx, path, 'picture'), ...data }).then((r) => r.value);

async function picture(ctx, path) {
  const p = await looks(ctx, path, { do: 'info' });
  const [left, top, right, bottom] = p.border ?? [];
  return [
    `picture ${p.size.join(' x ')}, ${count(p.many, 'colour')}${p.part > 1 ? ` (every ${p.part}th pixel looked at)` : ''}: ${p.colors.map(([c, s]) => `${c} ${share(s)}`).join(', ')}${p.many > p.colors.length ? ' ...' : ''}`,
    p.border ? `see-through ${share(p.clear)}; empty border: left ${left}, top ${top}, right ${right}, bottom ${bottom}` : 'it is empty',
    p.soft ? `${share(p.soft)} of the drawing is half see-through${p.many <= 64 ? '; in pixel art that is a mistake' : ''}` : 'no half see-through pixels',
    ...(p.zoom > 1 ? [`it was made larger: every pixel of the drawing is ${p.zoom} x ${p.zoom} px here`] : []),
    ...(p.cells ? [`looks like a sheet of cells ${p.cells.size.join(' x ')} (${HOW[p.cells.how]}); op=slice shows them`] : []),
  ];
}

async function samples(ctx, full) {
  if (/\.wav$/i.test(full)) {
    const sound = wavOf(readFileSync(full));
    if (!sound) throw new Refusal(`${basename(full)} is no WAV with plain numbers in it.`);
    return sound;
  }
  const to = join(cache('sounds'), randomBytes(8).toString('hex'));
  try {
    const { value } = await ctx.job('sound.gd', { path: full, to }, { limit: 120_000 });
    return floatsOf(readFileSync(to), value.rate);
  } finally { rmSync(to, { force: true }); }
}

async function sound(ctx, path, full) {
  const s = await samples(ctx, full);
  const m = measure(s), it = read(full);
  const loops = it && (it.importer === 'wav' ? { 0: s.loop ? 'as the file says: yes' : 'no', 1: 'no', 2: 'yes', 3: 'yes, there and back', 4: 'yes, backwards' }[it.params.get('edit/loop_mode')] : it.params.get('loop') === 'true' ? 'yes' : 'no');
  return [
    `sound ${near(m.seconds, 2)} s, ${s.rate} Hz, ${['', 'mono', 'stereo'][s.channels.length] ?? `${s.channels.length} channels`}${s.bits ? `, ${s.bits} bit` : ''}`,
    `peak ${near(m.peak)} dB, loudness ${near(m.loudness)} LUFS${m.seconds < 0.4 ? ' (short, so only a hint)' : ''}`,
    m.clipped ? `CLIPPED in ${count(m.clipped, 'place')}: the top of the wave is cut off` : 'nothing clipped',
    `silent: ${near(m.quiet[0], 3)} s before, ${near(m.quiet[1], 3)} s after${m.quiet[0] > 0.03 ? '; it will feel late, cut the start' : ''}`,
    `loops in the game: ${loops || 'not imported yet'}${loops?.startsWith('yes') && m.seam > 0.1 ? `; it will click, the end and the start are ${m.seam.toFixed(2)} apart` : ''}`,
  ];
}

function model(full) {
  const m = modelOf(readFileSync(full));
  if (!m) throw new Refusal(`${basename(full)} can not be read as a model.`);
  const some = (list) => (list.length ? `${list.slice(0, 40).join(', ')}${list.length > 40 ? ` ... ${list.length - 40} more` : ''}` : 'none');
  return [
    `model: ${count(m.triangles, 'triangle')}, ${count(m.meshes, 'mesh').replace('meshs', 'meshes')}, ${count(m.pictures, 'picture')}${m.size ? `, size ${m.size.map((x) => x.toFixed(2)).join(' x ')} m` : ''}`,
    `nodes ${m.nodes.length}: ${some(m.nodes)}`, `bones ${m.bones.length}: ${some(m.bones)}`, `materials ${m.materials.length}: ${some(m.materials)}`,
    `animations ${m.moves.length}: ${some(m.moves.map((a) => `${a.name} ${a.seconds.toFixed(2)} s`))}`, ...(m.needs.length ? [`it needs ${m.needs.join(', ')}`] : []),
    ...(m.beside.length ? [`needs these files beside it: ${m.beside.map((f) => (existsSync(join(dirname(full), f)) ? f : `${f} (NOT THERE)`)).join(', ')}`] : []),
  ];
}

async function info(ctx, { path }) {
  const full = there(ctx, path), kind = kindOf(full);
  if (!kind) throw new Misread(`${path} is no picture, sound or model that this tool reads (${Object.values(KINDS).map((k) => k.source.replace(/\\.\((.*)\)\$/, '$1')).join('|')}).`);
  const lines = kind === 'picture' ? await picture(ctx, path) : kind === 'sound' ? await sound(ctx, path, full) : model(full);
  return [`${path}, ${(statSync(full).size / 1024).toFixed(1)} KB`, ...lines].join('\n');
}

async function palette(ctx, { path, most = 32 }) {
  const p = await looks(ctx, path, { do: 'palette', most });
  return [`${count(p.many, 'colour')}${p.many > most ? `, the first ${most}` : ''}; the part of the drawing each covers`, ...p.colors.map(([c, s]) => `${c} ${share(s)}`)].join('\n');
}

const span = (cells) => cells.reduce((all, c) => { const last = all.at(-1); if (last && last[1] === c - 1) last[1] = c; else all.push([c, c]); return all; }, []).map(([a, b]) => (a === b ? `${a}` : `${a}-${b}`)).join(',');

async function slice(ctx, { path, size, gap = 0 }) {
  const s = await looks(ctx, path, { do: 'slice', size: size ?? null, gap });
  return [
    `cells ${s.size.join(' x ')}${s.how === 'said' ? '' : ` (${HOW[s.how]})`}, ${s.grid[0]} in a row, ${count(s.grid[1], 'row')}; cells count from 0 along the rows`,
    ...s.rows.map((r) => `  ${span(r.cells)}  (${r.cells.length})  drawn in [${r.box.join(', ')}]${r.feet.length > 1 ? `, feet between ${Math.min(...r.feet)} and ${Math.max(...r.feet)}` : `, feet at ${r.feet[0]}`}`),
    ...(s.cut.length ? [`look at: in cell ${span(s.cut)} the drawing touches the side; it may be cut off, or the size is wrong`] : []),
    'SpriteFrames of it: resource op=frames; a TileSet: tiles op=set_make',
  ].join('\n');
}

async function taken(ctx, path) {
  const full = ctx.toWrite(path);
  if (!existsSync(full)) throw new Refusal(`There is no file ${path}.`);
  if (!read(full)) await ctx.imported({ force: true });
  const it = read(full);
  if (!it) throw new Refusal(`Godot does not import ${path}.`);
  return { full, it };
}

async function importGet(ctx, { path }) {
  const { it } = await taken(ctx, path);
  return [`${path}, importer ${it.importer}`, ...[...it.params].map(([k, v]) => `${k}=${v}`)].join('\n');
}

const SHARP = ['0', '2'];           // Nearest, Nearest Mipmap

async function importSet(ctx, { path, preset, set = {} }) {
  const { full, it } = await taken(ctx, path);
  if (preset && !PRESETS[preset][it.importer]) throw new Refusal(`"${preset}" is not for the importer "${it.importer}".`);
  const values = { ...(preset ? PRESETS[preset][it.importer] : {}), ...set };
  if (!Object.keys(values).length) throw new Misread('Say a preset or set.');
  const { text, lines } = changed(it, values);
  const filter = preset === 'pixel' && !SHARP.includes((await ask(ctx, 'read', { names: ['rendering/textures/canvas_textures/default_texture_filter'] }))[0]?.text) ? ['Note: textures of this project are drawn smooth. For pixel art: project op=set name=rendering/textures/canvas_textures/default_texture_filter value=Nearest'] : [];
  if (text === it.text) return [`${path} was already so.`, ...filter].join('\n');
  const last = made(ctx.project, full);
  write(full, text);
  const errors = await ctx.imported({ force: true });
  const now = read(full), lost = Object.keys(lines).filter((k) => now?.params.get(k) !== lines[k]), faults = (errors ?? []).filter((e) => e.text.includes(basename(path)));
  if (lost.length || faults.length || made(ctx.project, full) === last) {
    write(full, it.text);
    await ctx.imported({ force: true });
    throw new Refusal(`Godot did not take it, so all is as before: ${faults.map((e) => e.text).slice(0, 3).join('; ') || lost.join(', ') || 'it did not import the file again'}`);
  }
  return [`${path} is imported anew: ${Object.entries(lines).map(([k, v]) => `${k}=${v}`).join(', ')}`, ...filter].join('\n');
}

const PATH = { type: 'string', says: 'the picture, sound or model', required: true };

export default {
  name: 'asset',
  says: 'Pictures, sounds, models: measured facts, import settings, colours, the cells of a sheet.',
  ops: {
    info: { says: 'Size, colours, border; or length, loudness, clipping, loop; or nodes, bones, animations, triangles.', args: { path: PATH }, example: { path: 'art/hero.png' }, reads: true, run: info },
    slice: {
      says: 'The cells of a sheet, which are empty, and where the feet stand. Without a size it is found.',
      args: { path: PATH, size: { type: 'array', items: 'integer', says: '[width, height] of a cell' }, gap: { type: 'integer', says: 'px between the cells', min: 0 }, from: FROM }, example: { path: 'art/hero.png', size: [16, 24] }, reads: true, run: slice,
    },
    palette: { says: 'The colours of a picture by how much they cover.', args: { path: PATH, most: { type: 'integer', says: 'how many; 32', min: 1 }, from: FROM }, example: { path: 'art/hero.png' }, reads: true, run: palette },
    import_get: { says: 'The import settings of a file.', args: { path: PATH, from: FROM }, example: { path: 'art/hero.png' }, runs: true, run: importGet },
    import_set: {
      says: 'Changes import settings and imports again.',
      more: 'preset: pixel (no loss, no smaller copies), 3d (packed for the graphics card), loop and once (sounds). set: names as op import_get says them, {"edit/normalize": true}.',
      args: { path: PATH, preset: { type: 'string', says: 'a good set of values', one_of: Object.keys(PRESETS) }, set: { type: 'object', says: 'name -> value' } },
      example: { path: 'sound/wind.wav', preset: 'loop' }, runs: true, breaks: true, run: importSet,
    },
  },
};

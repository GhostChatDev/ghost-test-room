// The library of Poly Haven (polyhaven.com): photographed surfaces, skies and models, all of them CC0, free also in games that are sold.
//   await index(ctx)                    { name: { title, kind, tags, by, size, triangles, liked } }: the list, renewed once a week
//   search(all, 'wet brick', 'surface') the names that fit, the best first; { names, whole: false } when none has all the words
//   await parts(ctx, name)              which files there are, by picture and size
//   await take(ctx, { url, md5, size }) the path of that file in our own notes; fetched only when it is not there yet
// Everything that came once stays in a folder of this user, so it works again without a network. This is the only file here that uses the internet.
// Their rules (github.com/Poly-Haven/Public-API, ToS.md): free for everyone, a name for the asking program, and it is said where things come from.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, renameSync, rmSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { lasting, store } from './files.mjs';
import { onPath } from './godot.mjs';
import { run } from './run.mjs';
import { Misread, Refusal, nearest } from './words.mjs';

const API = 'https://api.polyhaven.com/', HOSTS = ['api.polyhaven.com', 'dl.polyhaven.org'];
const AGENT = 'godot-studio-tools/1.0';                             // the same for everybody: nothing about the person or the game
const WEEK = 7 * 86_400_000;
export const KINDS = ['sky', 'surface', 'model'];                   // in the order of their numbers there
const home = (...way) => join(lasting('library'), ...way);

async function fetch(ctx, url, to) {
  if (new URL(url).protocol !== 'https:' || !HOSTS.includes(new URL(url).hostname)) throw new Refusal(`${url} is not from Poly Haven, so it is not fetched.`);
  if (!onPath('curl')) throw new Refusal('curl is not here; it fetches the files.');
  const beside = `${to}.${process.pid}.part`;
  try {
    const got = await run('curl', ['-fsS', '--proto', '=https', '--retry', '2', '--connect-timeout', '15', '--speed-limit', '1000', '--speed-time', '30', '-A', AGENT, '-o', beside, url], { limit: 600_000, signal: ctx.signal });
    if (got.late || got.code !== 0) throw new Refusal(`Poly Haven could not be reached (${got.err.trim().split('\n')[0].slice(0, 160) || `curl ${got.code}`}). What was fetched before still works. In a closed workshop these addresses must be allowed: ${HOSTS.join(', ')}.`);
    return readFileSync(beside);
  } finally { rmSync(beside, { force: true }); }
}

const list = (words) => [...new Set((words ?? []).map(String))];
const slim = (a) => ({
  title: a.name, kind: KINDS[a.type], tags: list([...(a.categories ?? []), ...(a.tags ?? [])]), by: Object.keys(a.authors ?? {}), says: a.description ?? '',
  size: a.dimensions?.map((mm) => Math.round(mm) / 1000), triangles: a.polycount, liked: a.download_count ?? 0,
});

export async function index(ctx) {
  const file = home('assets.json'), there = existsSync(file);
  if (!there || Date.now() - statSync(file).mtimeMs > WEEK) {
    try {
      ctx.progress('asking Poly Haven for its list');
      const all = JSON.parse(await fetch(ctx, `${API}assets`, file));
      store(file, JSON.stringify(Object.fromEntries(Object.entries(all).filter(([name, a]) => /^[\w-]+$/.test(name) && KINDS[a.type]).map(([name, a]) => [name, slim(a)]))));
    } catch (error) { if (!there || ctx.signal?.aborted) throw error; }                          // an old list is better than none
  }
  return JSON.parse(readFileSync(file, 'utf8'));
}

const stem = (word) => (word.length > 3 ? word.replace(/(?:es|s)$/, '') : word);

export function search(all, words, kind) {
  const wanted = String(words).toLowerCase().split(/[^a-z0-9]+/).filter(Boolean).map(stem);
  const rated = [];
  for (const [name, a] of Object.entries(all)) {
    if (kind && a.kind !== kind) continue;
    const own = `${name} ${a.title}`.toLowerCase().split(/[^a-z0-9]+/), tags = a.tags.join(' ').toLowerCase(), says = a.says.toLowerCase();
    let sum = 0, hits = 0;
    for (const w of wanted) {
      const worth = own.some((o) => stem(o) === w) ? 6 : own.some((o) => o.startsWith(w)) ? 4 : new RegExp(`\\b${w}`).test(tags) ? 3 : new RegExp(`\\b${w}`).test(says) ? 1 : 0;
      if (worth) hits++;
      sum += worth;
    }
    if (hits || !wanted.length) rated.push({ name, hits, sum, liked: a.liked });
  }
  const most = Math.max(0, ...rated.map((r) => r.hits)), whole = most === wanted.length;
  return { whole, names: rated.filter((r) => r.hits === most).sort((a, b) => b.sum - a.sum || b.liked - a.liked).map((r) => r.name) };
}

export async function about(ctx, name) {
  const all = await index(ctx);
  if (!Object.hasOwn(all, name)) {
    const near = nearest(name, Object.keys(all)), also = search(all, name).names.slice(0, 4);
    throw new Misread(`The library has no "${name}".${near ? ` Did you mean "${near}"?` : also.length ? ` Perhaps ${also.join(', ')}.` : ''} op=find looks for words.`);
  }
  return all[name];
}

export async function parts(ctx, name) {
  const file = home('files', `${name}.json`);
  if (!existsSync(file)) store(file, JSON.stringify(JSON.parse(await fetch(ctx, `${API}files/${name}`, home('files.new')))));
  return JSON.parse(readFileSync(file, 'utf8'));
}

const sum = (bytes) => createHash('md5').update(bytes).digest('hex');

export async function take(ctx, { url, md5 }) {
  if (!/^[0-9a-f]{32}$/.test(md5 ?? '')) throw new Refusal('Poly Haven gave no sum for this file, so it is not taken.');
  const file = home('blobs', md5);
  if (existsSync(file)) {
    if (sum(readFileSync(file)) === md5) return file;
    rmSync(file);
  }
  const bytes = await fetch(ctx, url, home(`${md5}.new`));
  if (sum(bytes) !== md5) throw new Refusal(`${url.split('/').at(-1)} did not arrive whole (its sum is another). Try again.`);
  store(`${file}.new`, bytes);
  renameSync(`${file}.new`, file);
  return file;
}

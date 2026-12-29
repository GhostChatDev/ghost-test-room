// The handbook of the studio: find a section, read only that section, or ask which ones a game or a job needs.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { chapters, lineOf, lines, nameOf, tables, wanted } from '../lib/handbook.mjs';
import { FROM, Misread, count, distance } from '../lib/words.mjs';

const MOST = 20;

/** Every section that has all these words, the ones with a word in the heading first: [{ title, text }]. */
function hitsOf(ctx, need) {
  const all = chapters(ctx.studio);
  const places = [];
  for (const chapter of all) {
    const text = readFileSync(join(ctx.studio, chapter.file), 'utf8').split(/\r?\n/);
    chapter.sections.forEach((section, i) => {
      const next = chapter.sections[i + 1];
      if (next && !section.deep && next.deep && next.from <= section.to) return;             // its parts are listed by themselves
      const own = text.slice(section.from - 1, section.to);
      places.push({ chapter, section, own, low: `${section.title}\n${own.join('\n')}`.toLowerCase() });
    });
  }
  // A rare word says more than a common one: "coyote time" is about the coyote.
  const worth = Object.fromEntries(need.map((w) => [w, 1 / (1 + places.filter((p) => p.low.includes(w)).length)]));
  const sum = (words) => words.reduce((all, w) => all + worth[w], 0);
  const hits = places.filter((p) => need.every((w) => p.low.includes(w))).map(({ chapter, section, own, low }) => {
    const points = own.map((line, n) => (n === 0 ? 0 : sum(need.filter((w) => line.toLowerCase().includes(w)))));
    const at = points.indexOf(Math.max(...points));
    const score = sum(need.filter((w) => section.title.toLowerCase().includes(w))) * 20 + need.reduce((s, w) => s + worth[w] * Math.min(9, low.split(w).length - 1), 0);
    return { score, title: lineOf(chapter, section), text: `${lineOf(chapter, section)}\n    ${section.from + at}: ${own[at].trim().slice(0, 160)}` };
  });
  return hits.sort((a, b) => b.score - a.score);
}

const readOne = (hit) => `Read one: op read, what="${/^\d\d [^|]+/.exec(hit.title)[0].trim()}"`;

function find(ctx, { words }) {
  const need = words.toLowerCase().split(/[\s,]+/).filter(Boolean);
  if (!need.length) throw new Misread('Say at least one word.');
  const hits = hitsOf(ctx, need);
  if (!hits.length) return `Nothing has all of: ${need.join(', ')}. Try fewer or other words.`;
  const more = hits.length > MOST ? `\nand ${count(hits.length - MOST, 'more section')}; one more word makes it fewer.` : '';
  return `${hits.slice(0, MOST).map((h) => h.text).join('\n')}${more}\n${readOne(hits[0])}`;
}

function read(ctx, { what }) {
  const { found, lists, problems } = wanted(chapters(ctx.studio), what);
  if (!found.length && !lists.length) throw new Misread(problems.join('\n') || 'Say which section, for example "36 §2".');
  const parts = found.map(({ chapter, section }) => {
    const s = section ?? { from: 1, to: lines(ctx.studio, chapter, 1, Infinity).split('\n').length, title: chapter.title, label: 'all' };
    return `[${nameOf(chapter, s)}: ${chapter.file} lines ${s.from}-${s.to}]\n${lines(ctx.studio, chapter, s.from, s.to).replaceAll('\r', '').trimEnd()}`;
  });
  return { text: [...parts, ...lists, ...problems].join('\n\n'), red: problems.length > 0 };
}

const row = (r) => Object.entries(r).map(([k, v], i) => (i === 0 ? v : v && `  ${k}: ${v.replaceAll('`', '')}`)).filter(Boolean).join('\n');

/** The same word, a slip of the fingers away, or of the same family: fighting, fighter. */
function alike(a, b) {
  let same = 0;
  while (same < a.length && a[same] === b[same]) same++;
  return a === b || same >= 5 || (a.length > 3 && b.length > 3 && distance(a, b) <= Math.floor(a.length / 4));
}

function routes(ctx, { game, job }) {
  const { games, jobs } = tables(ctx.studio);
  const wordsOf = (text) => text.toLowerCase().split(/[^\p{L}\d'-]+/u).filter((w) => w && !['a', 'an', 'the', 'and', 'or', 'of', 'with', 'game', 'games'].includes(w));
  const pick = (rows, column, word) => {
    const need = wordsOf(word);
    const having = (fits) => rows.filter((r) => need.length && need.every((w) => fits(r[column], w)));
    const all = having((name, w) => new RegExp(`(^|[^\\p{L}\\d])${w}`, 'u').test(name.toLowerCase()));
    return all.length ? all : having((name, w) => wordsOf(name).some((n) => alike(w, n)));
  };
  /** Most kinds of game have no row, but a section: say where, and which rows are for all the others. */
  const elsewhere = (rows, column, word) => {
    const need = wordsOf(word);
    const heads = (w) => hitsOf(ctx, [w]).filter((h) => h.title.toLowerCase().includes(w));
    const hits = need.length ? hitsOf(ctx, need) : [];
    const some = (hits.length ? hits : need.filter((w) => w.length > 3).flatMap(heads)).slice(0, 6);
    if (!some.length) throw new Misread(`Nothing fits "${word}". There is: ${rows.map((r) => r[column]).join('; ')}.`);
    return [`No row of its own for "${word}". Sections about it, the best first:`, ...some.map((h) => h.title), readOne(some[0]), ...rows.filter((r) => r[column].startsWith('Other ')).map(row)];
  };
  const out = [];
  for (const [rows, column, word] of [[games, 'Game', game], [jobs, 'Job', job]]) {
    if (!word) continue;
    const found = pick(rows, column, word).map(row);
    out.push(...(found.length ? [...found, 'Read them with op read; what= takes the list as it stands here.'] : elsewhere(rows, column, word)));
  }
  if (out.length) return out.join('\n');
  return `Kinds of game (game=...): ${games.map((r) => r.Game).join('; ')}\nJobs (job=...): ${jobs.map((r) => r.Job).join('; ')}`;
}

export default {
  name: 'handbook',
  says: 'How to make a good game. Ask routes for your job; read only those.',
  anywhere: true,
  ops: {
    find: {
      says: 'Looks for sections that have all the words; gives chapter, section, lines, size and the first line that fits.',
      args: { words: { type: 'string', says: 'one or a few words', required: true } },
      example: { words: 'coyote time' },
      reads: true,
      run: find,
    },
    read: {
      says: 'Gives the exact text of one or a few sections.',
      more: 'A section is written like in the tables: "36 §2", "36 §1-3; 42 A5", "07 step 1", "37 part B", "03 style 5", "18 recipe 3", or words of its heading: "36 not proven". A number alone lists the parts of that chapter. A whole chapter is long and seldom needed: "36 all".',
      args: { what: { type: 'string', says: 'the sections, like "36 §2"', required: true }, from: FROM },
      example: { what: '36 §2' },
      reads: true,
      run: read,
    },
    routes: {
      says: 'Which sections, kits and example a kind of game or a job needs (tables A and B of AGENTS.md). Without words: all kinds and jobs.',
      args: { game: { type: 'string', says: 'kind of game, like "roguelite"' }, job: { type: 'string', says: 'job, like "camera" or "sound"' } },
      example: { game: 'metroidvania' },
      reads: true,
      run: routes,
    },
  },
};

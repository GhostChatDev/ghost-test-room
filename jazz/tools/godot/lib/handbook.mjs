// The handbook by its table of contents (CONTENTS.md) and the two tables of AGENTS.md.
//   chapters(studio)              [{ no: '36', file, title, tokens, sections: [{ label: '§2', from, to, tokens, title, deep }] }]
//   wanted(chapters, '36 §1-3; 42 A5, 07 step 1')     { found: [{ chapter, section }], lists: [text], problems: [text] }
//   lines(studio, chapter, from, to)                  exactly these lines
//   tables(studio)                { games: [row], jobs: [row] }, a row is { column: cell }
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

export function chapters(studio) {
  const out = [];
  for (const line of readFileSync(join(studio, 'CONTENTS.md'), 'utf8').split(/\r?\n/)) {
    const head = /^(\d\d) = (\S+) \| whole file (\d+) tokens \| (.*)$/.exec(line);
    if (head) { out.push({ no: head[1], file: head[2], tokens: Number(head[3]), title: head[4], sections: [] }); continue; }
    const row = /^(\d\d)( +)(\S.*?) \| lines (\d+)-(\d+) \| (\d+) tokens \| (.*)$/.exec(line);
    if (row && out.at(-1)?.no === row[1]) out.at(-1).sections.push({ label: row[3], from: Number(row[4]), to: Number(row[5]), tokens: Number(row[6]), title: row[7], deep: row[2].length > 1 });
  }
  return out;
}

export const nameOf = (chapter, section) => (section.label === '-' ? `${chapter.no} "${section.title.replaceAll('"', "'")}"` : `${chapter.no} ${section.label}`);
export const lineOf = (chapter, s) => `${nameOf(chapter, s)} | lines ${s.from}-${s.to} | ${s.tokens} tokens${s.label === '-' ? '' : ` | ${s.title}`}`;

const page = (studio, chapter) => readFileSync(join(studio, chapter.file), 'utf8').split('\n');
export const lines = (studio, chapter, from, to) => page(studio, chapter).slice(from - 1, to).join('\n');

/** The sections of a chapter that a word names: §2, §1-3, A5, step 1, part B, genre 2, or words of its heading. */
function sectionsFor(chapter, word) {
  const plain = (text) => text.toLowerCase().replace(/["']/g, '');
  const w = word.trim().replace(/^section\s+/i, '§').replace(/^§\s+/, '§').replace(/\s*[-–]\s*§?(?=\w+$)/, '-').replaceAll('"', '');
  const same = (label) => chapter.sections.filter((s) => s.label.toLowerCase() === label.toLowerCase());
  if (same(w).length) return same(w);
  if (/^\d+[a-z]?$/.test(w) && same(`§${w}`).length) return same(`§${w}`);
  const span = /^(§|step |part |style |genre |recipe |idea |A)?(\d+|[A-Z])-(\d+|[A-Z])$/i.exec(w);
  if (span) {
    const kind = (span[1] ?? '§').toLowerCase();
    const at = (x) => (/\d/.test(x) ? Number(x) : x.toUpperCase().charCodeAt(0));
    return chapter.sections.filter((s) => {
      const own = /^(§|[a-z]+ |A)(\d+|[A-Z])[a-z]?$/.exec(s.label);
      return own && own[1].toLowerCase() === kind && at(own[2]) >= at(span[2]) && at(own[2]) <= at(span[3]);
    });
  }
  const whole = chapter.sections.filter((s) => plain(s.title) === plain(w));
  return whole.length || w.length < 3 ? whole : chapter.sections.filter((s) => plain(s.title).includes(plain(w)));
}

/** What stands in "quotes" is a heading. Notes of the tables like (one style) are dropped. A part without a chapter belongs to the one before it. */
export function wanted(all, text) {
  const found = [], lists = [], problems = [];
  const bare = text.replace(/("[^"]*")|\([^)]*\)/g, '$1').replace(/\band(?=\s+(?:\d\d|§))/g, ',');
  let chapter = null;
  for (const raw of bare.match(/(?:"[^"]*"|[^,;\n+"])+/g) ?? []) {
    const part = raw.trim();
    if (!part) continue;
    const head = /^(\d\d)(?:-[A-Z0-9-]+\.md)?(?=\s|$|§)\s*(.*)$/i.exec(part);
    const word = head ? head[2] : part;
    if (head) {
      chapter = all.find((c) => c.no === head[1]);
      if (!chapter) { problems.push(`There is no chapter ${head[1]}; they go from ${all[0]?.no} to ${all.at(-1)?.no}.`); continue; }
    }
    if (!chapter) { problems.push(`"${part}" names no chapter. Write it like "36 §2".`); continue; }
    if (/^(all|whole( file| chapter)?)$/i.test(word) || (!word && part === chapter.file)) { found.push({ chapter, section: null }); continue; }
    const sections = word ? sectionsFor(chapter, word) : [];
    if (!sections.length) {
      const parts = `Its parts:\n${chapter.sections.map((s) => `  ${lineOf(chapter, s)}`).join('\n')}`;
      if (word) problems.push(`Chapter ${chapter.no} has no "${word}". ${parts}`);
      else lists.push(`Which part of chapter ${chapter.no}, "${chapter.title}"? As a whole it is ${chapter.tokens} tokens ("${chapter.no} all"). ${parts}`);
    }
    for (const section of sections) if (!found.some((f) => f.chapter === chapter && f.section === section)) found.push({ chapter, section });
  }
  return { found, lists, problems };
}

export function tables(studio) {
  const all = [];
  let head = null;
  for (const line of readFileSync(join(studio, 'AGENTS.md'), 'utf8').split(/\r?\n/)) {
    if (!line.startsWith('|')) { head = null; continue; }
    const cells = line.replace(/^\||\|\s*$/g, '').split('|').map((c) => c.trim());
    if (cells.every((c) => /^:?-+:?$/.test(c))) continue;
    if (!head) { head = cells; all.push({ head, rows: [] }); } else all.at(-1).rows.push(Object.fromEntries(head.map((h, i) => [h, cells[i] ?? ''])));
  }
  const rows = (first) => all.find((t) => t.head[0] === first)?.rows ?? [];
  return { games: rows('Game'), jobs: rows('Job') };
}

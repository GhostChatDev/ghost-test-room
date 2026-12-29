// Words for the reader: refusals, the nearest right name, cutting a long answer.
//   throw new Refusal('kit/ stays as it is')   the tool says no: red, exit code 1
//   throw new Misread('no such op')            the call was not understood: exit code 2
//   nearest('finf', ['find', 'read'])          'find', or '' when nothing is close; like() gives a few that are further away
//   cut(text, { from, more })                  whole lines, at most MAX characters, and a line that says how to go on
// An op with a long answer lists `from: FROM` among its args; call.mjs then does the cutting.

export const MAX = 6000;
export const FROM = { type: 'integer', says: 'go on at this line of the answer', min: 1 };

export class Refusal extends Error {
  constructor(text, code = 1) { super(text); this.code = code; }
}

export class Misread extends Refusal {
  constructor(text) { super(text, 2); }
}

/** How many letters to add, drop, swap or turn round to get from a to b. */
export function distance(a, b) {
  const rows = [Array.from({ length: b.length + 1 }, (_, i) => i)];
  for (let i = 1; i <= a.length; i++) {
    rows[i] = [i];
    for (let j = 1; j <= b.length; j++) {
      const same = a[i - 1] === b[j - 1] ? 0 : 1;
      rows[i][j] = Math.min(rows[i - 1][j] + 1, rows[i][j - 1] + 1, rows[i - 1][j - 1] + same);
      if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) rows[i][j] = Math.min(rows[i][j], rows[i - 2][j - 2] + 1);
    }
  }
  return rows[a.length][b.length];
}

/** The name most like `word`: a spelling mistake away, the same words in it (move_slide: move_and_slide), or one inside the other. */
export function nearest(word, names) {
  const w = String(word).toLowerCase();
  const parts = w.split('_').filter(Boolean);
  let best = '', least = Infinity;
  for (const name of names) {
    const n = name.toLowerCase();
    let d = distance(w, n);
    if (w.length > 2 && n.length > 2 && (n.includes(w) || w.includes(n))) d = Math.min(d, 1.5);
    if (parts.length > 1 && d > 1) { const own = n.split('_').filter(Boolean); if (parts.every((p) => own.includes(p))) d = Math.min(d, 1 + 0.1 * (own.length - parts.length)); }
    if (d < least) [best, least] = [name, d];
  }
  return least <= Math.max(1, Math.floor(w.length / 3)) + 0.5 ? best : '';
}

const pairs = (text) => new Set(Array.from({ length: Math.max(0, text.length - 1) }, (_, i) => text.slice(i, i + 2)));

/** When nothing is near: the few names that share most of their letters in the same order. is_on_ground: is_on_floor, is_on_wall ... */
export function like(word, names, most = 4) {
  const own = pairs(String(word).toLowerCase());
  const all = [...new Set(names)].map((name) => { const other = pairs(name.toLowerCase()); return [name, 2 * [...own].filter((p) => other.has(p)).length / (own.size + other.size || 1)]; });
  return all.filter(([, same]) => same >= 0.45).sort((a, b) => b[1] - a[1]).slice(0, most).map(([name]) => name);
}

export const meant = (word, names) => {
  const name = nearest(word, names);
  return name ? ` Did you mean "${name}"?` : '';
};

/** `more`: what to say after the cut; without it the reader is told to use from=. */
export function cut(text, { from = 1, max = MAX, more = '' } = {}) {
  const lines = text.split('\n');
  const first = Math.max(1, from);
  if (first > lines.length) return `[There are only ${lines.length} lines.]`;
  let size = 0, last = first - 1;
  while (last < lines.length && (size + lines[last].length + 1 <= max || last === first - 1)) size += lines[last++].length + 1;
  let part = lines.slice(first - 1, last).join('\n');
  if (part.length > max) part = part.slice(0, max) + ' [this line is longer]';
  if (last >= lines.length) return part;
  return `${part}\n[Lines ${first} to ${last} of ${lines.length}. ${more || `The rest: from=${last + 1}`}]`;
}

/** "3 tests", "1 test". */
export const count = (n, word) => `${n} ${word}${n === 1 ? '' : 's'}`;

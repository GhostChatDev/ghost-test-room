// What a player's hands do, as short English lines, turned into a list for gd/bridge_hand.gd.
//   moves(['hold right for 60', 'tap jump at 20'])     [{ do, what, at, len, ... }]
// `at 20`: 20 steps from now; without it at once. `for 8`: that many steps; without it the thing stays pressed until `release`.
import { Misread, meant } from './words.mjs';

const TAP = 3;                                // steps; one alone is shorter than any finger
const N = '(-?\\d+(?:\\.\\d+)?)';
const BUTTON = '(?: (left|right|middle))?';
const pair = ([, x, y]) => ({ x: Number(x), y: Number(y) });

/** [verb, the rest as it must look, what it becomes, how it is told]. All words are lower case and have one space between them. */
const FORMS = [
  ['press', '(\\S+)', (m) => ({ do: 'press', what: m[1] }), 'press right'],
  ['hold', '(\\S+)', (m) => ({ do: 'press', what: m[1] }), 'hold right for 60'],
  ['tap', '(\\S+)', (m, len) => ({ do: 'press', what: m[1], len: len || TAP }), 'tap jump at 20'],
  ['release', '(\\S+)', (m) => ({ do: 'release', what: m[1] }), 'release right  (release all)'],
  ['stick', `(left|right) ${N} ${N}`, (m) => ({ do: 'stick', what: m[1], x: Number(m[2]), y: Number(m[3]) }), 'stick left 0.7 -1 for 30'],
  ['mouse', `(?:to )?${N} ${N}`, (m) => ({ do: 'mouse', ...pair(m) }), 'mouse 640 360  (for 20: glides there)'],
  ['mouse', `by ${N} ${N}`, (m) => ({ do: 'mouse_by', ...pair(m) }), 'mouse by 40 0 for 10  (a turn of the head)'],
  ['click', `${N} ${N}${BUTTON}`, (m) => ({ do: 'click', ...pair(m), what: `mouse_${m[3] ?? 'left'}` }), 'click 640 360 right'],
  ['drag', `${N} ${N} to ${N} ${N}${BUTTON}`, (m, len) => ({ do: 'drag', ...pair(m), x2: Number(m[3]), y2: Number(m[4]), what: `mouse_${m[5] ?? 'left'}`, len: len || 20 }), 'drag 100 100 to 300 100 for 20'],
  ['touch', `${N} ${N}(?: to ${N} ${N})?(?: finger (\\d))?`, (m, len) => ({ do: 'touch', ...pair(m), x2: Number(m[3] ?? m[1]), y2: Number(m[4] ?? m[2]), finger: Number(m[5] ?? 0), len: len || TAP }), 'touch 200 500 to 400 500 for 15 finger 1'],
  ['wheel', '(up|down)(?: (\\d+))?', (m) => ({ do: 'wheel', what: `mouse_wheel_${m[1]}`, times: Number(m[2] ?? 1) }), 'wheel down 3'],
];
const VERBS = [...new Set(FORMS.map(([verb]) => verb)), 'text'];
export const EXAMPLES = [...FORMS.map((f) => f[3]), 'text Anna'];

function one(line) {
  const text = /^\s*text (.+?)(?: at (\d+))?$/s.exec(line);          // the only one where capitals and spaces count
  if (text) return { do: 'text', text: text[1], at: Number(text[2] ?? 0), len: 0 };
  let words = ` ${line.trim().replace(/\s+/g, ' ')}`;
  const number = (name) => {
    const m = new RegExp(` ${name} (\\d+)(?: steps?)?(?= |$)`, 'i').exec(words);
    if (m) words = words.replace(m[0], '');
    return m ? Number(m[1]) : 0;
  };
  const at = number('at'), len = number('for');
  const [verb, ...rest] = words.trim().split(' ');
  const forms = FORMS.filter((f) => f[0] === verb.toLowerCase());
  if (!forms.length) throw new Misread(`"${line}" does not begin with a known word.${meant(verb, VERBS)} It is one of: ${VERBS.join(', ')}. For example: ${EXAMPLES.slice(0, 3).join(', ')}.`);
  for (const [, shape, make] of forms) {
    const m = new RegExp(`^${shape}$`, 'i').exec(rest.join(' '));
    if (m) return { at, len, ...make(m, len) };
  }
  throw new Misread(`"${line}" is not whole. Write: ${forms.map((f) => f[3]).join('   or   ')}.`);
}

export const moves = (lines = []) => lines.filter((l) => l.trim()).map(one);

const lasts = (m) => ({ click: 2, drag: m.len + 2, wheel: m.times, mouse: m.len, mouse_by: m.len })[m.do] ?? (m.len ? m.len + 1 : 1);

/** Steps until the last of them is over, the step in which it is let go too. */
export const lengthOf = (list) => list.reduce((most, m) => Math.max(most, m.at + lasts(m)), 1);

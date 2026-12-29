// What a running game answered, in short lines for the reader.
//   told(said, 'text')     { text, red }: the text and then where the game is and which errors are new; new errors make it red
//   errorLines(errors)     each error once: place, text, how often, and the way that led there
import { count } from './words.mjs';

const plain = (path) => String(path).replace(/^res:\/\//, '');
const place = (e) => (e.file ? `${plain(e.file)}${e.line ? `:${e.line}` : ''}  ` : '');

export function errorLines(errors, { way = true } = {}) {
  return errors.map((e) => {
    const more = e.times > 1 ? `  (${e.times} times, first in step ${e.step})` : `  (step ${e.step})`;
    const back = way ? e.back.slice(0, 8).filter((l, i) => i > 0 || e.back.length > 1).map((l) => `\n    ${plain(l)}`).join('') : '';
    return `${e.kind === 'warning' ? 'warning: ' : ''}${place(e)}${e.text}${more}${back}`;
  });
}

export function told(said, text = said.text) {
  const lines = text ? [text] : [];
  const walked = said.walked === undefined ? '' : `, ${count(said.walked, 'step')} later`;
  lines.push(`[step ${said.step}${walked}; ${plain(said.scene)}${said.paused ? '; the tree is paused' : ''}${said.held.length ? `; held: ${said.held.join(', ')}` : ''}]`);
  if (said.scene_was) lines.push(`The scene changed: ${plain(said.scene_was)} -> ${plain(said.scene)}`);
  const { errors, again } = said.news;
  const red = errors.some((e) => e.kind === 'error');
  if (errors.length) lines.push(`${count(errors.length, 'new error')}. The first: ${errorLines([errors.find((e) => e.kind === 'error') ?? errors[0]], { way: false })[0]}${errors.length > 1 || errors[0].back.length > 1 ? '\nAll, with the way there: game op=errors' : ''}`);
  if (again) lines.push(`Errors that were told before came ${count(again, 'time')} again.`);
  return { text: lines.join('\n'), red };
}

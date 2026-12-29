// What Godot printed, as facts.
//   errorsIn(text)      [{ kind: 'error' | 'warning', file, line, text }], each once; file is "res://..." when Godot says one
//   shown(errors, most) short lines for an answer: "res://game/hero.gd:12  Parse Error: ..."
// Godot often ends with exit code 0 after a script error, so only this list says whether a run was good.

const HEAD = /^(SCRIPT ERROR|USER SCRIPT ERROR|USER ERROR|USER WARNING|SHADER ERROR|ERROR|WARNING): (.*)$/;
const AT = /^\s+at: (?:.*? )?\(?((?:res|user|gdscript|core|modules|scene|servers|main|editor|drivers|platform|[A-Za-z]:|\/)[^()]*?):(\d+)\)?\s*$/;
const BACK = /\[\d+\] \S.* \((res:\/\/[^():]+):(\d+)\)/;                    // a line of the GDScript backtrace
const OWN = /res:\/\/[^\s"':]+\.(?:gd|tscn|tres|gdshader|png|wav|ogg|glb|cfg)/;

export function errorsIn(text) {
  const out = [];
  const lines = text.split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i].replace(/\x1b\[[\d;]*m/g, '');
    const head = HEAD.exec(line);
    if (!head) continue;
    const one = { kind: head[1].includes('WARNING') ? 'warning' : 'error', file: '', line: 0, text: head[2].trim() };
    for (let j = i + 1; j < Math.min(lines.length, i + 12); j++) {
      const next = lines[j].replace(/\x1b\[[\d;]*m/g, '');
      if (HEAD.test(next) || !/^\s/.test(next)) break;
      const at = AT.exec(next) ?? BACK.exec(next);
      if (at && !one.file.startsWith('res://') && (at[1].startsWith('res://') || !one.file)) [one.file, one.line] = [at[1], Number(at[2])];
    }
    if (!one.file.startsWith('res://')) { const own = OWN.exec(one.text); if (own) [one.file, one.line] = [own[0], 0]; }
    if (!out.some((o) => o.file === one.file && o.line === one.line && o.text === one.text)) out.push(one);
  }
  return out;
}

export const redIn = (text) => errorsIn(text).filter((e) => e.kind === 'error');

export function shown(errors, most = 10) {
  const lines = errors.slice(0, most).map((e) => `${e.file ? `${e.file}${e.line ? `:${e.line}` : ''}  ` : ''}${e.text}`);
  if (errors.length > most) lines.push(`and ${errors.length - most} more`);
  return lines.join('\n');
}

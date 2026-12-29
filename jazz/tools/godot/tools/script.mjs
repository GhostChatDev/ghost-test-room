// The scripts of the game: what is wrong in them, what is in them, where a name is used, giving a name a new one.
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { glob, walk } from '../lib/files.mjs';
import { read as readScript } from '../lib/gdscript.mjs';
import { rename, uses } from '../lib/scripts.mjs';
import { FROM, Misread, count, meant } from '../lib/words.mjs';

const HINTS = [
  [/Unexpected "Indent" in class body/, 'Often the line above misses its ":" at the end.'],
  [/Could not find (base class|type) "/, 'A new class_name is known after an import: project op=import again=true.'],
  [/^Identifier "\w+" not declared in the current scope/, 'A class of Godot or of a kit? docs op=search, or project op=search.'],
];

/** The lines of a file, read once. */
function reader(project) {
  const all = new Map();
  return (file, line) => {
    if (!all.has(file)) { try { all.set(file, readFileSync(join(project, file), 'utf8').split(/\r?\n/)); } catch { all.set(file, []); } }
    return (all.get(file)[line - 1] ?? '').trim().slice(0, 120);
  };
}

/** What is wrong with the autoloads and the scripts they need. Godot has read these before our job begins and does not say it again. */
function atStart(early) {
  const out = early.filter((e) => e.file.startsWith('res://') && /^(Parse|Compile) Error: /.test(e.text)).map((e) => ({ ...e, text: e.text.replace('Parse Error: ', ''), start: true }));
  for (const e of early) if (/ an autoload, /.test(e.text) && e.file.startsWith('res://') && !out.some((o) => o.file === e.file)) out.push({ ...e, start: true });
  return out;
}

/** Lets Godot read these files. An error with `start` breaks the game at its start, also when nobody asked for that file. */
async function read(ctx, files, warnings) {
  await ctx.imported();
  const { value, early } = await ctx.job('check_code.gd', { files, warnings }, { inside: true, limit: 300_000 });
  const own = ({ file, line, text, start = false }) => ({ file: file.replace(/^res:\/\//, ''), line, text, start });
  const order = (a, b) => (a.file === b.file ? a.line - b.line : a.file < b.file ? -1 : 1);
  const errors = [];
  for (const e of [...atStart(early), ...value.errors].map(own)) if (!errors.some((o) => o.file === e.file && o.line === e.line && o.text === e.text)) errors.push(e);
  return { errors: errors.sort(order), warnings: value.warnings.map(own).sort(order) };
}

async function check(ctx, { match = '**', warnings = true }) {
  const began = Date.now();
  const files = walk(ctx.project).filter((f) => /\.(gd|gdshader)$/.test(f)).filter(glob(match));
  if (!files.length) {
    if (match !== '**') throw new Misread(`No script and no shader is like ${match}. project op=files lists them.`);
    return 'This project has no scripts yet.';
  }
  ctx.progress(`reading ${files.length} files`);
  const got = await read(ctx, files, warnings);
  const fixed = existsSync(join(ctx.project, 'studio.json')) && !match.startsWith('kit/');              // a kit stays as it is, so its warnings help nobody
  const shown = got.warnings.filter((w) => !(fixed && w.file.startsWith('kit/')));
  const line = reader(ctx.project);
  const put = (e, word) => `${e.file}${e.line ? `:${e.line}` : ''}  ${word}${e.text}${e.line ? `\n    |  ${line(e.file, e.line)}` : ''}`;
  const shaders = files.filter((f) => f.endsWith('.gdshader')).length;
  const what = [[files.length - shaders, 'script'], [shaders, 'shader']].filter(([n]) => n).map(([n, word]) => count(n, word)).join(' and ');
  const besides = [...new Set(got.errors.filter((e) => e.start && !files.includes(e.file)).map((e) => e.file))];
  const out = [`${got.errors.length ? count(got.errors.length, 'error') : 'No errors'}${shown.length ? `, ${count(shown.length, 'warning')}` : ''} in ${what}, ${((Date.now() - began) / 1000).toFixed(1)} s`];
  out.push(...got.errors.map((e) => put(e, '')));
  for (const [shape, hint] of HINTS) if (got.errors.some((e) => shape.test(e.text))) out.push(`(${hint})`);
  if (besides.length) out.push(`(${besides.join(', ')}: you did not ask for ${besides.length === 1 ? 'it' : 'them'}, but the autoloads of the game need ${besides.length === 1 ? 'it' : 'them'}, so no start is right before this is mended.)`);
  out.push(...shown.map((w) => put(w, 'warning: ')));
  const left = got.warnings.length - shown.length;
  if (left) out.push(`${count(left, 'warning')} in kit/ not shown: a kit stays as it is.`);
  return { text: out.join('\n'), red: got.errors.length > 0 };
}

/** The scripts that are like `match`; a wrong name gets the nearest right one. */
function some(ctx, match) {
  const all = walk(ctx.project).filter((f) => f.endsWith('.gd'));
  const files = all.filter(glob(match));
  if (!files.length) throw new Misread(`No script is like ${match}.${meant(match.replace(/^res:\/+/, ''), all)}`);
  return files;
}

function outline(ctx, { match }) {
  const pad = (line) => String(line).padStart(6);
  const rows = (cls, deep) => {
    const own = [...cls.members.map((m) => ({ line: m.line, text: [`${pad(m.line)}  ${deep}${m.sig}${m.says ? `   ## ${m.says.slice(0, 110)}` : ''}`] })),
      ...cls.inner.map((c) => ({ line: c.line, text: [`${pad(c.line)}  ${deep}class ${c.name}${c.up ? ` extends ${c.up}` : ''}${c.says ? `   ## ${c.says.slice(0, 110)}` : ''}`, ...rows(c, `${deep}  `)] }))];
    return own.sort((a, b) => a.line - b.line).flatMap((o) => o.text);
  };
  return some(ctx, match).map((file) => {
    const { text, top } = readScript(readFileSync(join(ctx.project, file), 'utf8'));
    return [`${file}  ${top.name ? `class ${top.name} ` : ''}extends ${top.up || 'RefCounted'}  (${count(text.split('\n').length, 'line')})`, top.says, ...rows(top, '')].filter(Boolean).join('\n');
  }).join('\n\n');
}

const NAME = { type: 'string', says: 'the name in code', required: true };
const OF = { type: 'string', says: 'when several have it: the class, the file, or file:line where it is declared' };

export default {
  name: 'script',
  says: 'GDScript and shaders. check after every change: all errors and warnings in seconds, also a method that no class has. outline before you read a file.',
  ops: {
    check: {
      says: 'Lets Godot read all scripts and shaders in one start: every error and warning with file, line and text.',
      more: 'It also finds a call or property on a typed variable that nothing in Godot or in the project has; the game would stop there. In a file with a syntax error only the first one is known. A warning you meant to have: @warning_ignore("integer_division") above the line; the names are those of project op=get name=debug/gdscript/warnings/. Shader code inside a script or scene is not read.',
      args: { match: { type: 'string', says: 'only files like this: game/hero.gd, game/**' }, warnings: { type: 'boolean', says: 'false: only errors' }, from: FROM },
      example: { match: 'game/**' }, runs: true, run: check,
    },
    outline: {
      says: 'What is in a script: classes, functions with types, signals, exports, each with its line. Read this before the whole file.',
      args: { match: { type: 'string', says: 'a script, or several: game/hero.gd, kit/action/*.gd', required: true }, from: FROM },
      example: { match: 'game/hero.gd' }, reads: true, run: outline,
    },
    uses: {
      says: 'Where a name is used: each class, function, variable or signal of that name with its places in scripts and scenes.',
      more: 'It follows types, so Hero.speed and Foe.speed are two things. Places it can not be sure of, and the name in quotes, are listed for themselves. Json files are not looked at: project op=search.',
      args: { name: NAME, of: OF, from: FROM },
      example: { name: 'speed', of: 'Hero' }, reads: true, run: uses,
    },
    rename: {
      says: 'Gives a class, function, variable, signal, constant or local name a new one, in all scripts and scenes. First it only shows; write=true does it.',
      more: 'Strings and comments stay, and so do places whose type is not known: they are listed, and also= takes them in. After writing Godot reads all scripts; with a new error everything is put back. Names of Godot, names in kit/ and new names that are taken already are refused.',
      args: {
        name: NAME, to: { type: 'string', says: 'the new name', required: true }, of: OF,
        also: { type: 'array', items: 'string', says: 'open places to change too, as they are listed: "game/room.gd:12"; "all" for all' },
        write: { type: 'boolean', says: 'true: really do it' },
      },
      example: { name: 'speed', of: 'Hero', to: 'pace' }, breaks: true, runs: true, run: (ctx, args) => rename(ctx, args, read),
    },
  },
};

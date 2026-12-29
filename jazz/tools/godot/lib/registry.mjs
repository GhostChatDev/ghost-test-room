// Every tool is one file, tools/<name>.mjs. Drop a file in and it is in tools/list, in help, in the shell and in the README table.
//
//   export default {
//     name: 'project',                                 the name of the file
//     says: 'Settings, inputs and files of a game.',   what for and when; one or two lines
//     ops: { get: {
//       says: 'Reads settings.',                       one line; `more:` may add a longer text for help
//       args: { name: { type: 'string', says: 'the setting', required: true } },    see args.mjs
//       example: { name: 'application/config/name' },
//       reads: true,       changes nothing            runs: true,     runs code of the project
//       breaks: true,      can remove or replace      keeps: true,    something stays alive for the next call (ctx.kept)
//       net: true,         takes something from the internet
//       run: async (ctx, args) => 'text',              or { text, red, pictures: [paths] }; ctx: context.mjs
//     } },
//   }
// `anywhere: true` on a tool: it needs no project, so it takes no `project`. Only `help` has `args` and `run` instead of ops.
import { readdirSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { TYPES, schemaOf, understand } from './args.mjs';

export const TOOLS = fileURLToPath(new URL('../tools/', import.meta.url));
const ORDER = ['help', 'handbook', 'studio', 'project', 'script', 'docs', 'scene', 'resource', 'animation', 'tiles', 'asset', 'library', 'blender', 'game', 'look', 'test', 'editor'];
const place = (name) => (ORDER.indexOf(name) + 1 || ORDER.length + 1);

/** All tools as a Map, in a fixed order, so that a client can keep the list. */
export async function load(folder = TOOLS) {
  const files = readdirSync(folder).filter((f) => f.endsWith('.mjs')).map((f) => f.slice(0, -4));
  files.sort((a, b) => place(a) - place(b) || (a < b ? -1 : 1));
  const tools = new Map();
  for (const name of files) tools.set(name, (await import(pathToFileURL(join(folder, `${name}.mjs`)).href)).default);
  return tools;
}

/** "read(what, from?)" */
export const signature = (name, op) => `${name}(${Object.entries(op.args ?? {}).map(([k, a]) => (a.required ? k : `${k}?`)).join(', ')})`;

export const opsOf = (tool) => Object.entries(tool.ops ?? {});

/** The same as short as it can be. `from` is left out: a long answer says itself how to go on. */
const brief = (name, op) => signature(name, { args: Object.fromEntries(Object.entries(op.args ?? {}).filter(([k]) => k !== 'from')) }).replace('()', '');

/** What the protocol takes for true when a hint is not said. So only the others are: the list has to stay small. */
export const HINTS = { readOnlyHint: false, destructiveHint: true, openWorldHint: true };

/** One entry of tools/list. The keys have no words of their own here: `help` has them, and this list is read in every talk. */
export function entry(tool) {
  const properties = {};
  if (tool.ops) properties.op = { type: 'string', enum: Object.keys(tool.ops) };
  for (const args of tool.ops ? Object.values(tool.ops).map((op) => op.args ?? {}) : [tool.args ?? {}]) {
    for (const [key, rule] of Object.entries(args)) properties[key] ??= schemaOf(rule);
  }
  if (!tool.anywhere) properties.project = { type: 'string' };
  const ops = Object.values(tool.ops ?? { only: { reads: true } });
  const said = {                                                     // for the client that asks its user before a call
    readOnlyHint: ops.every((op) => op.reads === true && !op.runs),
    destructiveHint: ops.some((op) => op.breaks || op.runs),
    openWorldHint: ops.some((op) => op.runs || op.net),               // code of the project may do what it likes
  };
  const annotations = Object.fromEntries(Object.entries(said).filter(([hint, yes]) => yes !== HINTS[hint]));
  const list = opsOf(tool).map(([name, op]) => brief(name, op)).join(', ');
  return {
    name: tool.name,
    description: tool.says + (list ? ` Ops: ${list}` : ''),
    inputSchema: { type: 'object', properties, ...(tool.ops ? { required: ['op'] } : {}) },
    ...(Object.keys(annotations).length ? { annotations } : {}),
  };
}

/** What is wrong with a tool's own description; the tests want an empty list for every file. */
export function faults(name, tool) {
  const out = [];
  const no = (text) => out.push(`${name}: ${text}`);
  if (tool?.name !== name) return [`${name}: its name must be the name of its file`];
  if (!/^[a-z][a-z_]*$/.test(name)) no('a name has only a-z and _');
  if (typeof tool.says !== 'string' || tool.says.length > 240) no('`says` must be a text of at most 240 characters');
  const seen = {};
  for (const [op, about] of tool.ops ? opsOf(tool) : [['', tool]]) {
    if (typeof about.run !== 'function') no(`${op} has no run`);
    if (!about.says) no(`${op} has no says`);
    for (const [key, rule] of Object.entries(about.args ?? {})) {
      if (!TYPES.includes(rule.type)) no(`${op}.${key}: unknown type ${rule.type}`);
      if (rule.type === 'array' && !TYPES.includes(rule.items)) no(`${op}.${key}: a list says what is in it (items)`);
      if (!rule.says) no(`${op}.${key} has no says`);
      if (['op', 'project'].includes(key) && tool.ops) no(`${op}: "${key}" is taken`);
      const form = JSON.stringify(schemaOf(rule));
      if ((seen[key] ??= form) !== form) no(`"${key}" means two different things in two ops`);
    }
    try { understand(about.args ?? {}, about.example ?? {}); } catch (error) { no(`the example of ${op}: ${error.message}`); }
  }
  return out;
}

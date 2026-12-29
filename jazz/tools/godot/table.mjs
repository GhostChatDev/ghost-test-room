// Writes the table of tools in README.md anew, from the same descriptions that the apps get:  node tools/godot/table.mjs
// Run it after a tool was added or changed; tests/readme.test.mjs is red until then.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { store } from './lib/files.mjs';
import { load, opsOf } from './lib/registry.mjs';

const README = fileURLToPath(new URL('./README.md', import.meta.url));
const [BEGIN, END] = ['<!-- tools: made by table.mjs -->', '<!-- end of tools -->'];

const mark = (op) => (op.runs ? ' (r)' : '');
const row = (tool) => `| \`${tool.name}\` | ${tool.says} | ${tool.ops ? opsOf(tool).map(([name, op]) => `${name}${mark(op)}`).join(', ') : Object.keys(tool.args).join(', ')} |`;

export async function page(text = readFileSync(README, 'utf8')) {
  const rows = [...(await load()).values()].map(row);
  const table = [BEGIN, '| Tool | For what | Ops; (r) runs code of the game |', '|---|---|---|', ...rows, END].join('\n');
  return text.replace(new RegExp(`${BEGIN}[\\s\\S]*${END}`), () => table);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) { store(README, await page()); console.log('README.md is new.'); }

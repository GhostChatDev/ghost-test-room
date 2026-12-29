// One call, the same for both doors.
//   const answer = await call(tools, 'handbook', { op: 'find', words: 'dash' }, { door, cwd, signal, progress, kept })
//   { text, red, code, pictures }      code: 0 good, 1 something is red or refused, 2 not understood
// An op may throw a Refusal at any time; its text is the answer. A mistake of our own is one line too, the rest goes to stderr.
import { understand } from './args.mjs';
import { context } from './context.mjs';
import { signature } from './registry.mjs';
import { FROM, Misread, Refusal, cut, meant } from './words.mjs';

/** One word for a shell. In "..." a shell would put its own value for $hero, so such a text stands in '...', where nothing is changed. */
const single = (word) => `'${word.replaceAll("'", "'\\''")}'`;
const quote = (word) => (/^[\w./:§-]+$/.test(word) ? word : /["$`\\!]/.test(word) ? single(word) : `"${word}"`);

/** The example of an op, as it is typed or sent. */
export function exampleOf(tool, name, door = 'shell') {
  const about = tool.ops ? tool.ops[name] : tool;
  const args = about.example ?? {};
  if (door !== 'shell') return `${tool.name} ${JSON.stringify(tool.ops ? { op: name, ...args } : args)}`;
  const flat = Object.values(args).every((v) => typeof v !== 'object');
  const words = flat ? Object.entries(args).map(([k, v]) => `${k}=${quote(String(v))}`).join(' ') : `--json ${single(JSON.stringify(args))}`;
  return `node tools/godot/cli.mjs ${tool.name}${tool.ops ? ` ${name}` : ''} ${words}`.trim();
}

function pick(tool, op) {
  if (!tool.ops) return tool;
  const names = Object.keys(tool.ops);
  if (!op) throw new Misread(`${tool.name} needs an op: ${names.join(', ')}.`);
  if (!Object.hasOwn(tool.ops, op)) throw new Misread(`${tool.name} has no op "${op}".${meant(op, names)} Ops: ${names.join(', ')}.`);
  return tool.ops[op];
}

function readArgs(tool, name, about, args, door) {
  try { return understand(about.args ?? {}, args); } catch (error) {
    if (!(error instanceof Misread)) throw error;
    throw new Misread(`${tool.name}${name ? ` ${name}` : ''}: ${error.message}\nIt is ${signature(name || tool.name, about)}. For example: ${exampleOf(tool, name, door)}`);
  }
}

export async function call(tools, toolName, given = {}, { door = 'mcp', cwd, signal, progress, kept } = {}) {
  try {
    const tool = tools.get(toolName);
    if (!tool) throw new Misread(`There is no tool "${toolName}".${meant(toolName, tools.keys())} Tools: ${[...tools.keys()].join(', ')}.`);
    const { project: said, ...rest } = given;
    const { op, ...bare } = rest;
    const args = tool.ops ? bare : rest;                             // `help` has an argument named op
    const about = pick(tool, op);
    const good = readArgs(tool, tool.ops ? op : '', about, args, door);
    const ctx = context({ said, cwd, signal, progress, tools, door });
    if (about.keeps) ctx.kept = kept.for(ctx.project);
    const got = await about.run(ctx, good);
    const { text, red = false, pictures = [] } = typeof got === 'string' ? { text: got } : got;
    const long = about.args?.from === FROM ? { from: good.from } : { more: about.narrow ?? 'Ask for less.' };
    const shown = [cut(text.trimEnd(), long), ...pictures.map((p) => `picture: ${p}`)].join('\n');
    return { text: shown, red, code: red ? 1 : 0, pictures };
  } catch (error) {
    if (signal?.aborted) throw signal.reason;
    if (error instanceof Refusal) return { text: cut(error.message), red: true, code: error.code, pictures: [] };
    console.error(error);
    return { text: `The tool itself broke, this is not your mistake: ${error?.message ?? error}`, red: true, code: 1, pictures: [] };
  }
}

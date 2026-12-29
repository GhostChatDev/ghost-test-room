// The long text for every tool and op. All other places are short on purpose and send the reader here.
import { exampleOf } from '../lib/call.mjs';
import { opsOf, signature } from '../lib/registry.mjs';
import { told } from '../lib/story.mjs';
import { Misread, meant } from '../lib/words.mjs';

const flags = (op) => [op.reads && 'changes nothing', op.runs && 'runs code of the project', op.breaks && 'can remove or replace something'].filter(Boolean).join(', ');

function rule(key, r) {
  const type = r.type === 'array' ? `list of ${r.items}` : r.type;
  const limits = [r.one_of && `one of ${r.one_of.join(', ')}`, r.min !== undefined && `from ${r.min}`, r.max !== undefined && `up to ${r.max}`].filter(Boolean).join(', ');
  return `  ${key} (${type}${r.required ? ', needed' : ''}): ${r.says}${limits ? `; ${limits}` : ''}`;
}

const both = (tool, name) => `  sent:  ${exampleOf(tool, name, 'mcp')}\n  typed: ${exampleOf(tool, name, 'shell')}`;

function all(tools) {
  const lines = [...tools.values()].map((t) => `${t.name}: ${t.says}${t.ops ? `\n  ops: ${Object.keys(t.ops).join(', ')}` : ''}`);
  return `${lines.join('\n')}\n\nOne tool with its keys: help tool=project. One op with an example: help tool=project op=set. A small room that plays, call by call: help tool=story.\nPaths are seen from the project (res:// is fine too). The project is found from the folder upwards; another one: project=<folder>.`;
}

function run(ctx, { tool: name, op }) {
  const { tools } = ctx;
  if (!name) {
    if (op) throw new Misread(`Say the tool too: ${[...tools.values()].filter((t) => t.ops?.[op]).map((t) => t.name).join(' or ') || 'help without words lists them'}.`);
    return all(tools);
  }
  if (name === 'story') return told();
  const tool = tools.get(name);
  if (!tool) throw new Misread(`There is no tool "${name}".${meant(name, tools.keys())} Tools: ${[...tools.keys()].join(', ')}.`);
  if (!tool.ops) return `${tool.says}\n${Object.entries(tool.args).map(([k, r]) => rule(k, r)).join('\n')}\n${both(tool)}`;
  if (op) {
    const about = tool.ops[op];
    if (!about) throw new Misread(`${name} has no op "${op}".${meant(op, Object.keys(tool.ops))} Ops: ${Object.keys(tool.ops).join(', ')}.`);
    const keys = Object.entries(about.args ?? {}).map(([k, r]) => rule(k, r));
    return [`${name} ${signature(op, about)}${flags(about) ? `  [${flags(about)}]` : ''}`, about.says, about.more, ...keys, 'Example', both(tool, op)].filter(Boolean).join('\n');
  }
  const ops = opsOf(tool).map(([k, o]) => `${signature(k, o)}${flags(o) ? `  [${flags(o)}]` : ''}\n  ${o.says}`);
  const more = tool.more ? `\n\n${typeof tool.more === 'function' ? tool.more() : tool.more}` : '';
  return `${tool.says}\n${ops.join('\n')}\nMore about one: help tool=${name} op=${Object.keys(tool.ops)[0]}${more}`;
}

export default {
  name: 'help',
  says: 'The full text for a tool or one op, with keys and an example. Ask it before you guess.',
  anywhere: true,
  args: { tool: { type: 'string', says: 'name of a tool, or story: a whole small room made with them' }, op: { type: 'string', says: 'one of its ops' } },
  example: { tool: 'handbook', op: 'read' },
  run,
};

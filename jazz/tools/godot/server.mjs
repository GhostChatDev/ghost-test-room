#!/usr/bin/env node
// The tools for an app that speaks MCP:  node tools/godot/server.mjs     (stdin and stdout; how to switch it on: README.md)
// It speaks both eras of the protocol at once: the `initialize` handshake (2024-11-05 to 2025-11-25) and the one without a
// session (2026-07-28), where every request brings its version in _meta. What the tools do is not here but in lib/call.mjs.
import { mkdirSync, readFileSync, statSync } from 'node:fs';
import { call } from './lib/call.mjs';
import { Kept } from './lib/kept.mjs';
import { entry, load } from './lib/registry.mjs';
import { readPage, PAGES, TEMPLATES } from './lib/resources.mjs';
import { killAll } from './lib/run.mjs';

console.log = console.info = console.debug = console.error;                // stdout belongs to the protocol

// An app without a folder of its own (Claude Desktop) starts us anywhere: new games go here then (tools/connect.js sets it).
if (process.env.REMI_GAMES) { mkdirSync(process.env.REMI_GAMES, { recursive: true }); process.chdir(process.env.REMI_GAMES); }

const OLD = ['2024-11-05', '2025-03-26', '2025-06-18', '2025-11-25'];
const NEW = ['2026-07-28'];
const META = 'io.modelcontextprotocol/';
const INFO = { name: 'godot-studio', title: 'Godot studio tools', version: '1.0.0' };
const CAN = { tools: {}, resources: {} };
const HINT = 'Tools to make and check a Godot 4 game without the editor. Start: help (what is there), handbook op=routes (what to read for a kind of game or a job), studio op=new (a small whole game). Each tool has ops; help tool=<name> op=<op> shows the keys and an example. In a red answer the text says what to do.';
const FRESH = { ttlMs: 3_600_000, cacheScope: 'public' };
const FIRST = 2000;                          // ms before the first word about progress
const BIG = 8 * 1024 * 1024;                 // bytes of a picture that is still sent along

const tools = await load();
const kept = new Kept();
const open = new Map();                      // id of a request -> its AbortController
let greeted = false;                         // the handshake of the old era was done

class Fault extends Error {
  constructor(code, text, data) { super(text); Object.assign(this, { code, data }); }
}

const send = (message) => process.stdout.write(`${JSON.stringify({ jsonrpc: '2.0', ...message })}\n`);

function picture(path) {
  try {
    if (statSync(path).size > BIG) return [];
    return [{ type: 'image', data: readFileSync(path).toString('base64'), mimeType: path.endsWith('.png') ? 'image/png' : path.endsWith('.webp') ? 'image/webp' : 'image/jpeg' }];
  } catch { return []; }
}

/** Says every two seconds that the work goes on; the app then waits longer. */
function reporter(token) {
  if (typeof token !== 'string' && !Number.isInteger(token)) return { say: () => {}, end: () => {} };
  const began = Date.now();
  let text = '';
  const clock = setInterval(() => {
    const progress = Math.round((Date.now() - began) / 100) / 10;
    send({ method: 'notifications/progress', params: { progressToken: token, progress, ...(text ? { message: text } : {}) } });
  }, FIRST);
  return { say: (what) => { text = what; }, end: () => clearInterval(clock) };
}

async function callTool(params, signal) {
  const args = params.arguments ?? {};
  if (typeof params.name !== 'string' || typeof args !== 'object' || Array.isArray(args)) throw new Fault(-32602, 'tools/call needs a name and an object of arguments');
  if (!tools.has(params.name)) throw new Fault(-32602, `Unknown tool: ${params.name}. There is: ${[...tools.keys()].join(', ')}`);
  const report = reporter(params._meta?.progressToken);
  try {
    const got = await call(tools, params.name, args, { door: 'mcp', signal, progress: report.say, kept });
    return { content: [{ type: 'text', text: got.text }, ...got.pictures.flatMap(picture)], isError: got.red };
  } finally { report.end(); }
}

/** The era of one request: the version in its _meta, or else the handshake. */
function isNew(message) {
  const meta = message.params?._meta;
  const version = meta?.[`${META}protocolVersion`];
  if (version === undefined) {
    if (message.method === 'server/discover' || (!greeted && !['initialize', 'ping'].includes(message.method))) {
      throw new Fault(-32602, `Say hello first (initialize, for ${OLD.join(', ')}) or send ${META}protocolVersion in _meta (${NEW.join(', ')})`);
    }
    return false;
  }
  if (!NEW.includes(version)) throw new Fault(-32022, 'Unsupported protocol version', { supported: NEW, requested: version });
  if (typeof meta[`${META}clientCapabilities`] !== 'object' || meta[`${META}clientCapabilities`] === null) throw new Fault(-32602, `${META}clientCapabilities is missing in _meta`);
  return true;
}

async function answer(message, signal) {
  const fresh = isNew(message);
  const params = message.params ?? {};
  const done = (result, cache) => (fresh ? { resultType: 'complete', ...result, ...(cache ? FRESH : {}), _meta: { [`${META}serverInfo`]: INFO } } : result);
  switch (message.method) {
    case 'initialize':
      if (fresh) break;
      greeted = true;
      return { protocolVersion: OLD.includes(params.protocolVersion) ? params.protocolVersion : OLD.at(-1), capabilities: CAN, serverInfo: INFO, instructions: HINT };
    case 'ping':
      if (fresh) break;
      return {};
    case 'server/discover': return done({ supportedVersions: NEW, capabilities: CAN, instructions: HINT }, true);
    case 'tools/list': return done({ tools: [...tools.values()].map(entry) }, true);
    case 'tools/call': return done(await callTool(params, signal));
    case 'resources/list': return done({ resources: PAGES }, true);
    case 'resources/templates/list': return done({ resourceTemplates: TEMPLATES }, true);
    case 'resources/read': {
      const text = readPage(params.uri);
      if (text === null) throw new Fault(fresh ? -32602 : -32002, `There is no resource ${params.uri}`);
      return done({ contents: [{ uri: params.uri, mimeType: 'text/markdown', text }] }, true);
    }
  }
  throw new Fault(-32601, `Method not found: ${message.method}`);
}

async function handle(message) {
  if (typeof message !== 'object' || message === null || Array.isArray(message)) return { error: { code: -32600, message: 'Invalid request' } };
  if (message.method === undefined && ('result' in message || 'error' in message)) return null;    // an answer; we asked nothing
  const { id, method } = message;
  if (id === undefined) {
    if (method === 'notifications/cancelled') open.get(message.params?.requestId)?.abort(new Error('cancelled'));
    return null;
  }
  if (typeof method !== 'string' || !['string', 'number'].includes(typeof id)) return { ...(id === null ? {} : { id }), error: { code: -32600, message: 'Invalid request' } };
  const stop = new AbortController();
  open.set(id, stop);
  try {
    const result = await answer(message, stop.signal);
    return stop.signal.aborted ? null : { id, result };
  } catch (error) {
    if (stop.signal.aborted) return null;                                  // nobody waits for it any more
    if (!(error instanceof Fault)) console.error(error);
    return { id, error: { code: error.code && error instanceof Fault ? error.code : -32603, message: error.message, ...(error.data ? { data: error.data } : {}) } };
  } finally { if (open.get(id) === stop) open.delete(id); }
}

async function take(line) {
  let message;
  try { message = JSON.parse(line); } catch { return send({ error: { code: -32700, message: 'Parse error' } }); }
  if (!Array.isArray(message) || message.length === 0) { const out = await handle(message); if (out) send(out); return; }
  const all = (await Promise.all(message.map(handle))).filter(Boolean);     // a batch: 2025-03-26 and older
  if (all.length) process.stdout.write(`${JSON.stringify(all.map((one) => ({ jsonrpc: '2.0', ...one })))}\n`);
}

let ending = false;
/** The app is gone: stop all work, end what was kept, leave no Godot behind. */
async function end() {
  if (ending) return;
  ending = true;
  setTimeout(() => process.exit(0), 1500).unref();
  for (const stop of open.values()) stop.abort(new Error('the app is gone'));
  await kept.endAll();
  killAll();
  process.stdout.write('', () => process.exit(0));
}

let rest = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (part) => {
  const lines = (rest + part).split('\n');
  rest = lines.pop();
  for (const line of lines) if (line.trim()) take(line);
});
process.stdin.on('end', end);
process.stdin.on('error', end);
process.stdout.on('error', end);
for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(signal, end);
process.on('uncaughtException', (error) => console.error(error));
process.on('unhandledRejection', (error) => console.error(error));

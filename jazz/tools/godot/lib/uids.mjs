// Godot 4 names files by uid, "uid://b3x...". The files say it themselves, so no import and no engine is needed.
//   uids(project)              Map uid -> "game/main.tscn"
//   fileOf(project, 'uid://x' or 'res://a.tscn')      "game/main.tscn", or '' when there is none
import { closeSync, existsSync, openSync, readFileSync, readSync } from 'node:fs';
import { join } from 'node:path';
import { walk } from './files.mjs';

function head(path) {
  const file = openSync(path, 'r');
  try { const bytes = Buffer.alloc(400); return bytes.toString('utf8', 0, readSync(file, bytes, 0, 400, 0)); } finally { closeSync(file); }
}

export function uids(project) {
  const out = new Map();
  for (const path of walk(project)) {
    const full = join(project, path);
    if (path.endsWith('.uid')) out.set(readFileSync(full, 'utf8').trim(), path.slice(0, -4));
    else if (/\.(tscn|tres|import)$/.test(path)) {
      const uid = /uid="(uid:\/\/\w+)"/.exec(head(full))?.[1];
      if (uid) out.set(uid, path.replace(/\.import$/, ''));
    }
  }
  return out;
}

export function fileOf(project, name) {
  const path = String(name ?? '').replace(/^\*/, '');
  if (path.startsWith('uid://')) return uids(project).get(path) ?? '';
  const own = path.replace(/^res:\/+/, '');
  return own && existsSync(join(project, own)) ? own : '';
}

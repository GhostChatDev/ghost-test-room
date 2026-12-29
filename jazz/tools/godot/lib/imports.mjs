// The .import file that lies beside a picture, a sound or a model: how Godot takes it in.
//   read(full)                    { importer, params: Map name -> text } or null when it was never imported
//   changed(text, { name: value })      { text, lines: { name: text } }: the file with other values, or a Refusal; all else stays to the letter
//   write(full, text)             the new .import, written so that Godot notices it
//   made(project, full)           the times of the files that Godot made of it: they change when it was really imported again
//   PRESETS                       { pixel: { texture: {...} }, ... }: what a word means for each importer
import { existsSync, readFileSync, statSync, utimesSync } from 'node:fs';
import { join } from 'node:path';
import { store } from './files.mjs';
import { Refusal, meant } from './words.mjs';

export const PRESETS = {
  pixel: { texture: { 'compress/mode': 0, 'mipmaps/generate': false, 'detect_3d/compress_to': 0 } },
  '3d': { texture: { 'compress/mode': 2, 'mipmaps/generate': true } },
  loop: { wav: { 'edit/loop_mode': 2 }, oggvorbisstr: { loop: true }, mp3: { loop: true } },
  once: { wav: { 'edit/loop_mode': 1 }, oggvorbisstr: { loop: false }, mp3: { loop: false } },
};

const LINE = /^([\w/.]+)=(.*)$/;

export function read(full) {
  if (!existsSync(`${full}.import`)) return null;
  const text = readFileSync(`${full}.import`, 'utf8');
  const at = text.indexOf('\n[params]');
  const params = new Map((at < 0 ? '' : text.slice(at)).split(/\r?\n/).map((l) => LINE.exec(l)).filter(Boolean).map((m) => [m[1], m[2]]));
  return { importer: /^importer="([^"]*)"/m.exec(text)?.[1] ?? '', params, text };
}

/** Godot remembers only the second in which a .import was written. A new one in the same second would never be looked at. */
export function write(full, text) {
  const file = `${full}.import`, old = Math.floor(statSync(file).mtimeMs / 1000);
  store(file, text);
  if (Math.floor(statSync(file).mtimeMs / 1000) === old) utimesSync(file, old + 1, old + 1);
}

export function made(project, full) {
  const files = /^dest_files=\[(.*)\]/m.exec(read(full)?.text ?? '')?.[1].match(/(?<="res:\/\/)[^"]+/g) ?? [];
  return files.map((f) => { const at = join(project, f); return existsSync(at) ? statSync(at).mtimeMs : 0; }).join();
}

/** The value as the file writes it, of the kind that stands there now. */
function written(name, value, old) {
  const no = () => new Refusal(`${name} is ${old} now; ${JSON.stringify(value)} does not fit.`);
  if (/^(true|false)$/.test(old)) { if (typeof value !== 'boolean') throw no(); return String(value); }
  if (/^-?\d+$/.test(old)) { if (!Number.isInteger(value)) throw no(); return String(value); }
  if (/^-?\d*\.\d+(e-?\d+)?$/.test(old)) { if (typeof value !== 'number') throw no(); return Number.isInteger(value) ? value.toFixed(1) : String(value); }
  if (/^"/.test(old)) { if (typeof value !== 'string') throw no(); return JSON.stringify(value); }
  throw new Refusal(`${name} is ${old.slice(0, 40)}; that is set in the import dock of the editor.`);
}

export function changed({ text, params, importer }, values) {
  let out = text;
  const lines = {};
  for (const [name, value] of Object.entries(values)) {
    if (!params.has(name)) throw new Refusal(`The importer "${importer}" has no "${name}".${meant(name, [...params.keys()])} op=import_get shows all.`);
    lines[name] = written(name, value, params.get(name));
    out = out.split('\n').map((line) => (line.replace(/\r$/, '') === `${name}=${params.get(name)}` ? `${name}=${lines[name]}` : line)).join('\n');
  }
  return { text: out, lines };
}

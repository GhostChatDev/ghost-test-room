// The ops `exports` and `export` of the tool project.
import { existsSync, mkdirSync, readdirSync, statSync } from 'node:fs';
import { basename, dirname, join } from 'node:path';
import { shown } from './log.mjs';
import { res } from './paths.mjs';
import { ask } from './settings.mjs';
import { Misread, Refusal, meant } from './words.mjs';

const NEEDS = { Web: /^web_/, Linux: /^linux_/, 'Windows Desktop': /^windows_/, macOS: /^macos\./, Android: /^android_/, iOS: /^ios\./ };
const ENDS = { Web: 'index.html', 'Windows Desktop': 'game.exe', Linux: 'game.x86_64', macOS: 'game.zip', Android: 'game.apk', iOS: 'game.ipa' };

async function known(ctx) {
  const presets = join(ctx.project, 'export_presets.cfg');
  if (!existsSync(presets)) throw new Refusal('There is no export_presets.cfg. Copy the one of a starter (starters/side-action in the studio) or make presets in the Godot editor (Project > Export).');
  return ask(ctx, 'presets', { presets });
}

/** Without templates only the data of the game can be packed. `own`: a template the preset itself names and that is there. */
const ready = (preset, templates, debug = false) => preset.own.includes(debug ? 'debug' : 'release') || templates.files.some((f) => NEEDS[preset.platform]?.test(f) && (!/release|debug/.test(f) || f.includes(debug ? 'debug' : 'release')));

export async function list(ctx) {
  const { presets, templates } = await known(ctx);
  const lines = presets.map((p) => `${p.name} (${p.platform})  to ${p.path || `build/${ENDS[p.platform] ?? 'game'} when you say no other`}${ready(p, templates) ? '' : '  [template missing]'}`);
  if (!presets.every((p) => ready(p, templates))) lines.push(`Templates belong in ${templates.folder}. The Godot editor gets them: Editor > Manage Export Templates. pack=true works without.`);
  return lines.join('\n') || 'No presets.';
}

const size = (bytes) => (bytes > 1e6 ? `${(bytes / 1e6).toFixed(1)} MB` : `${Math.ceil(bytes / 1000)} KB`);

export async function make(ctx, { preset: name, to, debug = false, pack = false }) {
  const { presets, templates } = await known(ctx);
  const names = presets.map((p) => p.name);
  const preset = presets.find((p) => p.name.toLowerCase() === name.toLowerCase());
  if (!preset) throw new Misread(`There is no preset "${name}".${meant(name, names)} There is: ${names.join(', ')}.`);
  if (!pack && !ready(preset, templates, debug)) throw new Refusal(`The ${debug ? 'debug' : 'release'} template for ${preset.platform} is not in ${templates.folder}. The Godot editor gets it: Editor > Manage Export Templates. pack=true makes the data file (.pck) without.`);
  const path = to || (pack ? `build/${name.toLowerCase().replace(/\W+/g, '-')}.pck` : preset.path || `build/${ENDS[preset.platform] ?? 'game'}`);
  if (pack && !/\.(pck|zip)$/.test(path)) throw new Misread('With pack=true the file must end with .pck or .zip.');
  const full = ctx.toWrite(path);
  await ctx.imported();
  mkdirSync(dirname(full), { recursive: true });
  ctx.progress(`exporting ${preset.name}`);
  const began = Date.now() - 1000;                                      // some disks count in whole seconds
  const said = await ctx.godot([pack ? '--export-pack' : debug ? '--export-debug' : '--export-release', preset.name, full], { limit: 600_000 });
  const made = existsSync(full) && statSync(full).size > 0 && statSync(full).mtimeMs >= began;
  const stem = basename(full).replace(/\.[^.]*$/, '');
  const files = made ? readdirSync(dirname(full)).filter((f) => f.startsWith(stem) && statSync(join(dirname(full), f)).mtimeMs >= began && statSync(join(dirname(full), f)).isFile()) : [];
  const text = [made ? `${res(ctx.project, full)} is there: ${files.map((f) => `${f} ${size(statSync(join(dirname(full), f)).size)}`).join(', ')}` : `Nothing was made at ${res(ctx.project, full)}.`];
  if (said.late) text.push('Godot was stopped after 600 s.');
  if (said.errors.length) text.push('Godot said:', shown(said.errors));
  if (made && !said.errors.length) text.push(`${Math.round(said.ms / 1000)} s. It was not played: run it once before you give it to anybody.`);
  return { text: text.join('\n'), red: !made || said.late || said.errors.length > 0 };
}

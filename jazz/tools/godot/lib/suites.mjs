// The tests of a project, three kinds, and how one is run and judged.
//   suites(project)                  [{ file, kind: 'own' | 'gut' | 'gdunit', slow }]
//   await runOwn(ctx, file, limit)   { file, red, checks, seconds, lines }
//   await runAddon(ctx, kind, files, limit)      the same shape, for a whole run of GUT or gdUnit4
// Our own tests are plain scripts, tests/test_*.gd: they print "PASS: ..." or "FAIL: ..." and at last "RESULT: PASS".
import { existsSync, readFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import { cache, walk } from './files.mjs';
import { shown } from './log.mjs';
import { count } from './words.mjs';

const GUT = 'addons/gut/gut_cmdln.gd';
const GDUNIT = 'addons/gdUnit4/bin/GdUnitCmdTool.gd';

function slowOnes(project) {
  try { return JSON.parse(readFileSync(join(project, 'studio.json'), 'utf8')).slow ?? []; } catch { return []; }
}

export function suites(project) {
  const slow = slowOnes(project), out = [];
  for (const file of walk(project)) {
    if (!file.endsWith('.gd') || file.startsWith('addons/')) continue;
    const own = /^test_.*\.gd$/.test(basename(file)) && basename(file) !== 'test_kit.gd';
    if (!own && !/test/i.test(basename(file))) continue;
    const text = readFileSync(join(project, file), 'utf8');
    const kind = /^extends\s+(GutTest\b|"res:\/\/addons\/gut\/test\.gd")/m.test(text) ? 'gut' : /^extends\s+GdUnitTestSuite\b/m.test(text) ? 'gdunit' : own ? 'own' : '';
    if (kind) out.push({ file, kind, slow: slow.includes(basename(file, '.gd')) });
  }
  return out;
}

export const missing = (project, kind) => (kind === 'gut' && !existsSync(join(project, GUT)) ? 'addons/gut' : kind === 'gdunit' && !existsSync(join(project, GDUNIT)) ? 'addons/gdUnit4' : '');

export async function runOwn(ctx, file, limit) {
  const said = await ctx.godot(['--fixed-fps', '60', '-s', file], { limit: limit * 1000 });
  const lines = said.out.split(/\r?\n/).filter((l) => /^(FAIL:|NOT CHECKED)/.test(l));
  let red = said.out.split(/\r?\n/).some((l) => l.startsWith('FAIL:'));
  const no = (text) => { red = true; lines.push(text); };
  if (said.errors.length) no(shown(said.errors, 8));
  if (said.late) no(`stopped after ${limit} s`);
  else if (said.code !== 0 && !red) no(`ended with exit code ${said.code}`);
  if (!/^RESULT: PASS/m.test(said.out) && !red) no('never said RESULT: PASS');
  return { file, red, checks: (said.out.match(/^PASS:/gm) ?? []).length, seconds: said.ms / 1000, lines };
}

/** The total that an add-on prints; without one nothing was proved, whatever the exit code says. */
function total(kind, text) {
  if (kind === 'gut') return Number(/^\s*Tests\s+(\d+)/m.exec(text)?.[1] ?? 0);
  return Number(/(\d+) test cases?\b/i.exec(text)?.[1] ?? 0);
}

export async function runAddon(ctx, kind, files, limit) {
  const list = files.map((f) => `res://${f}`);
  const args = kind === 'gut'
    ? ['-s', GUT, `-gtest=${list.join(',')}`, '-gexit', '-gdisable_colors']
    : ['-s', GDUNIT, '--ignoreHeadlessMode', '-c', '-rd', cache('reports'), ...list.flatMap((f) => ['-a', f])];
  const said = await ctx.godot(args, { limit: limit * 1000 * files.length });
  const text = said.text.replace(/\x1b\[[\d;]*m/g, '');
  const all = text.split(/\r?\n/);
  const lines = all.flatMap((l, i) => (/\[Failed\]|\bFAILED\b/.test(l) ? [[l.trim(), /^\s+(at line|line)\b/i.test(all[i + 1] ?? '') ? all[i + 1].trim() : ''].filter(Boolean).join('  ')] : [])).slice(0, 20);
  const checks = total(kind, text);
  let red = lines.length > 0 || said.code !== 0;
  if (said.errors.length) { red = true; lines.push(shown(said.errors, 8)); }
  if (said.late) { red = true; lines.push('stopped, it took too long'); }
  if (!checks) { red = true; lines.push('it printed no total, so nothing was proved'); }
  if (red && !lines.length) lines.push(`ended with exit code ${said.code}`);
  return { file: `${kind === 'gut' ? 'GUT' : 'gdUnit4'}, ${count(files.length, 'file')}`, red, checks, seconds: said.ms / 1000, lines };
}

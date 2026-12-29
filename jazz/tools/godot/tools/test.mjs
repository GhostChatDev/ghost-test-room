// Runs the tests of the game and says what is red, and why.
import { playtest } from '../lib/playtest.mjs';
import { missing, runAddon, runOwn, suites } from '../lib/suites.mjs';
import { Misread, count } from '../lib/words.mjs';

const NAMES = { own: 'plain tests (tests/test_*.gd)', gut: 'GUT', gdunit: 'gdUnit4' };

function list(ctx) {
  const all = suites(ctx.project);
  if (!all.length) return 'There are no tests. Write tests/test_<what>.gd: "extends SceneTree", print "PASS: ..." or "FAIL: ..." for each check and "RESULT: PASS" at the end, then quit. In a studio game "extends TestKit" does that (kit/test).';
  return Object.keys(NAMES).flatMap((kind) => {
    const some = all.filter((s) => s.kind === kind);
    return some.length ? [`${NAMES[kind]}:`, ...some.map((s) => `  ${s.file}${s.slow ? '  (slow: runs only when a word names it)' : ''}`)] : [];
  }).join('\n');
}

function pick(all, words) {
  const need = words.split(/[\s,]+/).filter(Boolean);
  if (!need.length) return all.filter((s) => !s.slow);
  const some = all.filter((s) => need.some((w) => s.file.includes(w)));
  if (!some.length) throw new Misread(`No test has ${need.join(' or ')} in its path. There is: ${all.map((s) => s.file).join(', ') || 'no test at all'}.`);
  return some;
}

const line = (r) => `${r.red ? 'RED ' : 'ok  '} ${r.file}  ${count(r.checks, 'check')}, ${r.seconds.toFixed(1)} s`;

async function run(ctx, { words = '', limit = 120 }) {
  const all = suites(ctx.project);
  const some = pick(all, words);
  if (!some.length) return { text: all.length ? 'All tests here are slow ones; name one with words=.' : list(ctx), red: true };
  await ctx.imported();
  const began = Date.now();
  let done = 0;
  const told = async (work) => { const r = await work; ctx.progress(`${++done} of ${some.length}: ${r.file}`); return r; };
  const work = some.filter((s) => s.kind === 'own').map((s) => told(runOwn(ctx, s.file, limit)));
  for (const kind of ['gut', 'gdunit']) {
    const files = some.filter((s) => s.kind === kind).map((s) => s.file);
    const gone = files.length && missing(ctx.project, kind);
    if (gone) work.push({ file: `${NAMES[kind]}, ${count(files.length, 'file')}`, red: true, checks: 0, seconds: 0, lines: [`${gone} is missing, so these tests can not run`] });
    else if (files.length) work.push(told(runAddon(ctx, kind, files, limit)));
  }
  const results = await Promise.all(work);
  const red = results.filter((r) => r.red), good = results.filter((r) => !r.red);
  const out = [`${red.length ? `RED: ${red.length} of ${results.length}` : `All green: ${results.length}`}, ${count(results.reduce((n, r) => n + r.checks, 0), 'check')}, ${Math.round((Date.now() - began) / 1000)} s`];
  for (const r of red) out.push(line(r), ...r.lines.map((l) => `     ${l.replaceAll('\n', '\n     ')}`));
  if (good.length <= 40) for (const r of good) out.push(line(r), ...r.lines.map((l) => `     ${l}`));
  else out.push(`ok   ${good.length} others; the slowest: ${good.sort((a, b) => b.seconds - a.seconds).slice(0, 5).map((r) => `${r.file} ${r.seconds.toFixed(1)} s`).join(', ')}`);
  const left = words ? [] : all.filter((s) => s.slow);
  if (left.length) out.push(`Not run, they are slow: ${left.map((s) => s.file).join(', ')}. Name one with words=.`);
  return { text: out.join('\n'), red: red.length > 0 };
}

export default {
  name: 'test',
  says: 'Runs the tests: what is red and why. After every change. playtest: is it too hard, and where?',
  ops: {
    list: { says: 'The tests there are.', args: {}, example: {}, reads: true, run: list },
    run: {
      says: 'Runs all tests, or those with one of the words in their path.',
      more: 'Our plain tests print "PASS: ...", "FAIL: ..." and at last "RESULT: PASS"; an engine error is red even when they do. Tests of GUT and gdUnit4 run with their add-on when the project has it.',
      args: { words: { type: 'string', says: 'one or more words' }, limit: { type: 'integer', says: 'seconds one test may take', min: 1, max: 3600 } },
      example: { words: 'rules' }, runs: true, narrow: 'Say words= for fewer tests.', run,
    },
    playtest,
  },
};

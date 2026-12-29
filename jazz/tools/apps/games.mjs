#!/usr/bin/env node
// Makes apps of a game of this studio, on Linux, Mac or Windows. Needs node and Godot, and nothing of Google's or Apple's.
//   node tools/apps/games.mjs android            an APK for phones and tablets: copy it onto the phone and open it
//   node tools/apps/games.mjs mac windows        a zip for each: unpack, double click
//   node tools/apps/games.mjs linux web          a zip for each; that of the web is for itch.io and other game sites
//   node tools/apps/games.mjs ios                a project for Xcode; the app itself can only be made on a Mac
//   node tools/apps/games.mjs all                all six
//   node tools/apps/games.mjs key my-key.pem     a key of your own (it asks for a password). Then: ... android --key my-key.pem
// In a game: that game. Elsewhere: --game ../my-game. The apps go to build/apps of the game, or --out <folder>.
// Name, icon, version and the id come from the game: project.godot (config/name, config/icon, config/version) and export_presets.cfg. The game itself is never changed:
// all of it happens in a copy. A missing template is fetched from Godot's own release and checked (tools/apps/games/fetch.mjs).
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import readline from 'node:readline';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { APPS, VERSION, godot, rows, template, templateOf } from './games/fetch.mjs';
import { key as newKey, read as readKey, sign } from './games/sign.mjs';
import { zip } from './games/zip.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
export const TEST_KEY = path.join(HERE, 'games/test-key.pem');
const KINDS = ['android', 'mac', 'windows', 'linux', 'web', 'ios'];
const PLATFORM = { android: 'Android', mac: 'macOS', windows: 'Windows Desktop', linux: 'Linux', web: 'Web', ios: 'iOS' };
const NOT_IN_IT = ['.git', 'build', 'shots', 'look_film', 'node_modules'];
const told = new Set();                    // what was said once is enough
class Refused extends Error {}
const quoted = (s) => `"${String(s).replace(/\\/g, '\\\\').replace(/"/g, '\\"')}"`;

/** export_presets.cfg as [{name, lines: Map(key -> value as written)}], one for each [section]. */
export function sections(text) {
  const out = [];
  let last = '';
  for (const line of text.replace(/\r\n/g, '\n').split('\n')) {
    const head = /^\[(.+)\]\s*$/.exec(line), row = /^([\w./-]+)=(.*)$/.exec(line);
    if (head) out.push({ name: head[1], lines: new Map() });
    else if (out.length && row) out.at(-1).lines.set(last = row[1], row[2]);
    else if (out.length && last && line !== '') out.at(-1).lines.set(last, out.at(-1).lines.get(last) + '\n' + line);
  }
  return out;
}
const written = (list) => list.map((s) => `[${s.name}]\n\n${[...s.lines].map(([k, v]) => `${k}=${v}`).join('\n')}\n`).join('\n');
const plain = (v) => (v ?? '').replace(/^"([\s\S]*)"$/, '$1').replace(/\\(.)/g, '$1');

/** An id that all systems take: words of letters and digits with dots between, each beginning with a letter. */
export const idFrom = (id, name) => (id || `com.example.${name}`).toLowerCase().split('.').map((w) => w.replace(/[^a-z0-9]/g, '')).filter(Boolean).map((w) => (/^[a-z]/.test(w) ? w : 'g' + w)).join('.') || 'com.example.game';
/** 1.2.3 -> 10203. A phone takes an update only when this number is higher. */
export const codeFrom = (version) => { const [a = 0, b = 0, c = 0] = String(version).split(/[^0-9]+/).filter(Boolean).map(Number); return Math.min(a * 10000 + Math.min(b, 99) * 100 + Math.min(c, 99), 2e9) || 1; };

/** The one preset for this kind of app: what the game's own says, and what has to be so. facts: name, version, id, icon, wide. pictures: the folder of facts.gd. */
export function preset(kind, text, facts, pictures, kept) {
  const all = sections(text), of = (platform) => { const at = all.find((s) => /^preset\.\d+$/.test(s.name) && plain(s.lines.get('platform')) === platform); return at && [at, all.find((s) => s.name === at.name + '.options')]; };
  const own = of(PLATFORM[kind]), any = own || of('Linux') || of('Web') || [{ lines: new Map() }, null];
  const head = new Map([['export_filter', '"all_resources"'], ['include_filter', '"*.json,*.txt"'], ['exclude_filter', '"*/tests/*,tests/*,*/tools/*,tools/*,shots/*,build/*,*.md"'], ...any[0].lines,
    ['name', quoted(PLATFORM[kind])], ['platform', quoted(PLATFORM[kind])], ['runnable', 'true'], ['export_path', '""']]);
  const o = new Map(own?.[1]?.lines ?? []), must = (k, v) => o.set(k, v), lack = (k, v) => { if (['', '""', undefined].includes(o.get(k))) o.set(k, v); };
  if (plain(o.get('custom_template/release')) === '') must('custom_template/release', quoted(templateOf(kind).replace(/\\/g, '/')));
  must('custom_template/debug', '""');
  const icon = (k, f) => facts.icon && lack(k, quoted(`res://${pictures}/${f}.png`));
  if (kind === 'android') {
    must('gradle_build/use_gradle_build', 'false'); must('package/signed', 'false');            // signed by us afterwards (games/sign.mjs)
    lack('architectures/arm64-v8a', 'true'); lack('architectures/armeabi-v7a', 'true'); lack('architectures/x86', 'false'); lack('architectures/x86_64', 'false');
    must('package/unique_name', quoted(facts.id)); must('package/name', quoted(facts.name));
    must('version/name', quoted(facts.version)); must('version/code', String(Math.max(codeFrom(facts.version), +(o.get('version/code') ?? 0))));
    lack('screen/immersive_mode', 'true'); lack('user_data_backup/allow', 'true');
    icon('launcher_icons/main_192x192', 'main'); icon('launcher_icons/adaptive_foreground_432x432', 'front'); icon('launcher_icons/adaptive_background_432x432', 'back'); icon('launcher_icons/adaptive_monochrome_432x432', 'one');
  } else if (kind === 'mac') {
    must('export/distribution_type', '1'); lack('binary_format/architecture', '"universal"'); must('application/bundle_identifier', quoted(facts.id));
    if (!/^[23]$/.test(o.get('codesign/codesign') ?? '')) { must('codesign/codesign', '1'); must('notarization/notarization', '0'); }      // 1: Godot's own, without a name behind it
    must('application/short_version', quoted(facts.version)); must('application/version', quoted(facts.version)); lack('display/high_res', 'true');
  } else if (kind === 'windows') {
    must('binary_format/embed_pck', 'true'); lack('binary_format/architecture', '"x86_64"'); must('debug/export_console_wrapper', '0');
    must('application/modify_resources', 'true'); lack('application/product_name', quoted(facts.name)); lack('application/file_description', quoted(facts.name));
  } else if (kind === 'linux') {
    must('binary_format/embed_pck', 'true'); lack('binary_format/architecture', '"x86_64"'); must('debug/export_console_wrapper', '0');
  } else if (kind === 'ios') {
    kept.team = plain(o.get('application/app_store_team_id'));
    lack('application/app_store_team_id', '"AAAAAAAAAA"');                                       // Godot wants one; without a real one it goes out again below
    must('application/export_project_only', 'true'); must('application/bundle_identifier', quoted(facts.id));
    must('application/short_version', quoted(facts.version)); must('application/version', quoted(facts.version)); lack('application/code_sign_identity_release', '"Apple Development"');
  }
  return written([{ name: 'preset.0', lines: head }, { name: 'preset.0.options', lines: o }]);
}

/** Sets one line in project.godot, or adds it (and its section). Only when `over` it takes the place of one that is there. */
export function setting(text, section, name, value, over = false) {
  const lines = text.replace(/\r\n/g, '\n').split('\n'), at = lines.indexOf(`[${section}]`);
  if (at < 0) return `${text.trimEnd()}\n\n[${section}]\n\n${name}=${value}\n`;
  let end = lines.findIndex((l, i) => i > at && /^\[.+\]$/.test(l)); if (end < 0) end = lines.length;
  const there = lines.findIndex((l, i) => i > at && i < end && l.startsWith(name + '='));
  if (there >= 0) { if (over) lines[there] = `${name}=${value}`; } else lines.splice(at + 1, 0, `${name}=${value}`);
  return lines.join('\n');
}

/** Godot asks where Google's tools are before it makes an APK, but uses them only to sign. We sign ourselves, so it gets a folder that only looks like them,
    and settings of its own to read that in: those of the person's editor stay as they are, and nothing of Google's has to be fetched or agreed to. */
function standIn(box) {
  const exe = process.platform === 'win32' ? '.exe' : '', bat = process.platform === 'win32' ? '.bat' : '';
  for (const f of [`sdk/platform-tools/adb${exe}`, `sdk/build-tools/36.0.0/apksigner${bat}`, `java/bin/java${exe}`]) { fs.mkdirSync(path.dirname(path.join(box, f)), { recursive: true }); fs.writeFileSync(path.join(box, f), '#!/bin/sh\nexit 1\n', { mode: 0o755 }); }
  const home = path.join(box, 'home'), folder = { win32: path.join(home, 'Godot'), darwin: path.join(home, 'Library/Application Support/Godot') }[process.platform] || path.join(home, 'godot');
  fs.mkdirSync(folder, { recursive: true });
  const at = (f) => quoted(path.join(box, f).replace(/\\/g, '/'));
  fs.writeFileSync(path.join(folder, `editor_settings-${VERSION.split('.').slice(0, 2).join('.')}.tres`), `[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/java_sdk_path = ${at('java')}\nexport/android/android_sdk_path = ${at('sdk')}\n`);
  return { win32: { APPDATA: home }, darwin: { HOME: home } }[process.platform] || { XDG_CONFIG_HOME: home };
}

function run(program, args, env = {}) {
  const r = spawnSync(program, ['--headless', ...args], { encoding: 'utf8', maxBuffer: 1 << 28, env: { ...process.env, ...env } });
  const said = (r.stdout || '') + (r.stderr || ''), bad = said.match(/^.*(SCRIPT ERROR|Parse Error).*(\n +at: .*)?/gm);
  if (r.status !== 0 || bad) throw new Refused(`Godot could not do it:\n${(bad || (said.match(/^ERROR.*(\n +at: .*)?/gm) ?? said.trim().split('\n').slice(-12))).slice(0, 12).join('\n')}`);
  return said;
}

const every = (folder, below = '') => fs.readdirSync(path.join(folder, below), { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? every(folder, path.join(below, e.name)) : [path.join(below, e.name)])).map((f) => f.split(path.sep).join('/')).sort();

/** Makes one app, says where it lies and how large it is. */
export function make(kind, game, out, { key, say = console.log } = {}) {
  const program = godot();
  if (!program) throw new Refused(`Godot ${VERSION} is not here. In the studio: node tools/setup.mjs godot. Or from godotengine.org, then put its path into the word GODOT`);
  if (!fs.existsSync(templateOf(kind))) { say(`fetching what ${PLATFORM[kind]} apps are made with, ${APPS[kind].mb} MB, once`); template(kind); }
  const box = fs.mkdtempSync(path.join(os.tmpdir(), 'app-')), copy = path.join(box, 'game'), pictures = 'app-pictures';
  try {
    fs.cpSync(game, copy, { recursive: true, filter: (f) => !NOT_IN_IT.includes(path.relative(game, f)) });
    fs.mkdirSync(path.join(copy, pictures)); fs.writeFileSync(path.join(copy, pictures, '.gdignore'), '');
    if (!fs.existsSync(path.join(copy, '.godot/global_script_class_cache.cfg'))) run(program, ['--path', copy, '--import']);
    run(program, ['--path', copy, '-s', path.join(HERE, 'games/facts.gd'), '--', path.join(copy, pictures)]);
    const facts = JSON.parse(fs.readFileSync(path.join(copy, pictures, 'facts.json'), 'utf8')), presets = path.join(copy, 'export_presets.cfg');
    const mine = fs.existsSync(presets) ? fs.readFileSync(presets, 'utf8') : '', known = sections(mine).map((s) => plain(s.lines.get('package/unique_name')) || plain(s.lines.get('application/bundle_identifier'))).find((id) => id && !id.includes('$'));
    facts.name ||= path.basename(game); facts.version ||= '1.0'; facts.id = idFrom(known, facts.name.replace(/[^A-Za-z0-9]/g, ''));
    const kept = {}, file = facts.name.replace(/[^\p{L}\p{N} _-]/gu, '').trim() || 'game', project = path.join(copy, 'project.godot');
    let text = fs.readFileSync(project, 'utf8'); const before = text;
    if (kind === 'android' || kind === 'ios') text = setting(text, 'display', 'window/handheld/orientation', facts.wide ? 4 : 5);      // both ways round, but never upright for a wide picture
    if (['android', 'ios', 'mac'].includes(kind)) text = setting(text, 'rendering', 'textures/vram_compression/import_etc2_astc', 'true', true);
    if (kind === 'windows' || kind === 'linux') text = setting(text, 'rendering', 'textures/vram_compression/import_s3tc_bptc', 'true');
    fs.writeFileSync(project, text); fs.writeFileSync(presets, preset(kind, mine, facts, pictures, kept));
    if (text !== before) run(program, ['--path', copy, '--import']);
    const made = path.join(box, 'made'), at = { android: 'game.apk', mac: 'game.zip', windows: `${file}.exe`, linux: file.replace(/ /g, '-') + '.x86_64', web: 'index.html', ios: `${file.replace(/[^A-Za-z0-9_-]/g, '-').replace(/^-+|-+$/g, '') || 'game'}.ipa` }[kind];
    fs.mkdirSync(made); fs.mkdirSync(out, { recursive: true });
    const said = run(program, ['--path', copy, '--export-release', PLATFORM[kind], path.join(made, at)], kind === 'android' ? standIn(box) : {}), from = path.join(made, at);
    const missing = kind === 'ios' ? !fs.existsSync(from.replace(/\.ipa$/, '.xcodeproj/project.pbxproj')) : !fs.existsSync(from);
    if (missing) throw new Refused(`Godot made nothing:\n${(said.match(/^(ERROR|WARNING).*(\n +at: .*)?/gm) ?? [said.slice(-1500)]).join('\n')}`);
    let to = path.join(out, `${file}-${kind}.zip`), more = '';
    if (kind === 'android') {
      const k = key ?? readKey(fs.readFileSync(TEST_KEY, 'utf8')), apk = sign(fs.readFileSync(from), k);
      to = path.join(out, `${file}.apk`); fs.writeFileSync(to, apk);
      const kinds = new Set(rows((a, b) => apk.subarray(a, b), apk.length).map((r) => /^lib\/([^/]+)\//.exec(r.name)?.[1]).filter(Boolean));
      more = `, ${[...kinds].join(' and ')}, ${facts.id} ${codeFrom(facts.version)}${k.test ? ', signed with the test key that everybody knows: for trying, not for a store' : ''}`;
      if (!thumbs(copy)) say('NOTE  nothing in this game reads fingers. On a phone it needs buttons: the kit `touch` has them (its first lines say how)');
    } else if (kind === 'mac') fs.copyFileSync(from, to);
    else if (kind === 'ios') {
      to = path.join(out, `${file}-xcode`); fs.rmSync(to, { recursive: true, force: true }); fs.cpSync(made, to, { recursive: true });
      if (!kept.team) for (const f of every(to).filter((f) => /\.pbxproj$|export_options\.plist$/.test(f))) fs.writeFileSync(path.join(to, f), fs.readFileSync(path.join(to, f), 'utf8').replace(/DEVELOPMENT_TEAM = AAAAAAAAAA;/g, 'DEVELOPMENT_TEAM = "";').replace('AAAAAAAAAA', ''));
      more = `. On the Mac open ${at.replace('.ipa', '.xcodeproj')} with Xcode, choose your team under Signing, press Run`;
    } else fs.writeFileSync(to, zip(every(made).map((name) => ({ name, bytes: fs.readFileSync(path.join(made, name)), mode: kind === 'linux' ? 0o755 : 0o644 }))));
    const size = fs.statSync(to).isDirectory() ? every(to).reduce((n, f) => n + fs.statSync(path.join(to, f)).size, 0) : fs.statSync(to).size;
    say(`made  ${to}, ${(size / 1e6).toFixed(0)} MB${more}`);
    if (/^com\.example\./.test(facts.id) && ['android', 'mac', 'ios'].includes(kind) && !told.has(facts.id) && told.add(facts.id)) say(`NOTE  its id is ${facts.id}. No store takes com.example: write your own into export_presets.cfg before the first person has it. A new id is a new app, with new saves`);
    return to;
  } finally { fs.rmSync(box, { recursive: true, force: true, maxRetries: 3 }); }
}
const thumbs = (game) => every(game).some((f) => f.endsWith('.gd') && !/^(kit|addons|tests|tools|\.godot)\//.test(f) && /TchPad|ScreenTouch|TouchScreenButton/.test(fs.readFileSync(path.join(game, f), 'utf8')));

/** Asks for a password without showing it; APP_KEY_PASSWORD answers for scripts. */
async function password(question) {
  if (process.env.APP_KEY_PASSWORD !== undefined) return process.env.APP_KEY_PASSWORD;
  if (!process.stdin.isTTY) throw new Refused('there is nobody to ask for the password. Put it into the word APP_KEY_PASSWORD');
  const io = readline.createInterface({ input: process.stdin, output: process.stdout, terminal: true });
  process.stdout.write(question); io._writeToOutput = () => {};
  const said = await new Promise((done) => io.question('', done)); io.close(); process.stdout.write('\n');
  return said;
}

const HELP = `node tools/apps/games.mjs <${KINDS.join('|')}|all> ... [--game folder] [--out folder] [--key my-key.pem]\nnode tools/apps/games.mjs key my-key.pem`;
async function main(words) {
  const option = (name) => { const i = words.indexOf('--' + name); return i < 0 ? '' : words.splice(i, 2)[1] || ''; };
  const game = path.resolve(option('game') || (fs.existsSync('project.godot') ? '.' : path.join(HERE, '../..'))), out = path.resolve(option('out') || path.join(game, 'build/apps')), keyFile = option('key');
  if (words[0] === 'key' && words.length === 2) {
    if (fs.existsSync(words[1])) throw new Refused(`${words[1]} is there already. A key is never written over: without it an app can not be updated any more`);
    const secret = await password('A password for the new key (at least 6 signs): ');
    if (secret.length < 6) throw new Refused('at least 6 signs');
    fs.writeFileSync(words[1], newKey(secret, 'My games'), { mode: 0o600, flag: 'wx' });
    console.log(`made  ${path.resolve(words[1])}\nKeep it and its password in two safe places, never in a repository. Whoever loses it can not update the app any more; whoever finds both can.\nGoogle Play wants it once as a keystore: openssl pkcs12 -export -in ${words[1]} -out my-key.p12 -name game`);
    return 0;
  }
  const kinds = words.includes('all') ? KINDS : words;
  if (!kinds.length || words.some((w) => w !== 'all' && !KINDS.includes(w))) { console.log(HELP); return 2; }
  if (!fs.existsSync(path.join(game, 'project.godot'))) throw new Refused(`${game} is no Godot game. Say which: --game ../my-game`);
  let key;
  if (keyFile) { const text = fs.readFileSync(keyFile, 'utf8'); try { key = readKey(text, text.includes('ENCRYPTED') ? await password(`The password of ${path.basename(keyFile)}: `) : ''); } catch (e) { throw e instanceof Refused ? e : new Refused(`${keyFile} does not open: a wrong password, or no key`); } }
  let red = 0;
  for (const kind of kinds) try { make(kind, game, out, { key }); } catch (e) { if (!(e instanceof Refused) && kinds.length === 1) throw e; red++; console.log(`RED   ${kind}: ${e.message}`); }
  if (kinds.some((k) => k === 'mac' || k === 'windows')) console.log('NOTE  nobody has vouched for these apps yet. Windows: "More info", then "Run anyway". Mac: open it once, then System Settings, Privacy & Security, "Open Anyway"');
  console.log('NOTE  made, not played: try each one on its own device before you give it to anybody');
  return red ? 1 : 0;
}
if (process.argv[1] && import.meta.url === pathToFileURL(fs.realpathSync(process.argv[1])).href) main(process.argv.slice(2)).then((c) => { process.exitCode = c; }, (e) => { console.log(e instanceof Refused ? `REFUSED: ${e.message}` : e); process.exitCode = 1; });

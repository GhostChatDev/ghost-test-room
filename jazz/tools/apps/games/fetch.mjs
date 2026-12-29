// Files from official places, kept only when their SHA-512 is the one that stands in this repository. Needs only node and curl. Used by tools/setup.mjs and tools/apps.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';

export const VERSION = '4.7.2';
export const FROM = `https://github.com/godotengine/godot/releases/download/${VERSION}-stable/Godot_v${VERSION}-stable_`;
export const PACK = FROM + 'export_templates.tpz';
const MAC = { url: FROM + 'macos.universal.zip', sha512: '38aa16e5bba2083941fc5b3e54be0089bd4cc35e32415f5b9fd9a8a6a7b9818255d44532ea8ef94b5aef56c4b407c2d634fa4f657e4ebe681ebbf59b7bac69ca', run: 'Godot.app/Contents/MacOS/Godot' };
export const GODOT = {
  'linux-x64': { url: FROM + 'linux.x86_64.zip', sha512: '9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65', run: `Godot_v${VERSION}-stable_linux.x86_64` },
  'linux-arm64': { url: FROM + 'linux.arm64.zip', sha512: 'dd59918da086bd49bde2f5450b5e567ff8650cbde9abbd7b8f4ca1197ff8c609baa38834666d032deafb47099078d7822279e2a0e06e5665745468f26533e7e2', run: `Godot_v${VERSION}-stable_linux.arm64` },
  'darwin-arm64': MAC, 'darwin-x64': MAC,
  'win32-x64': { url: FROM + 'win64.exe.zip', sha512: '83decd58fdf67b9d657958a1ae6bf1929c20785315a81effe245874cdc57acb709bf868e00778a96984338c1b29dafdb453c6847747694621c6ecf5da2259993', run: `Godot_v${VERSION}-stable_win64_console.exe` },
};
const HOME = os.homedir(), DATA = process.env.XDG_DATA_HOME || path.join(HOME, '.local/share');
export const TOOLS = path.join(process.platform === 'win32' ? process.env.LOCALAPPDATA || HOME : DATA, 'remi-tools');
export const TEMPLATES = path.join({ win32: path.join(process.env.APPDATA || HOME, 'Godot'), darwin: path.join(HOME, 'Library/Application Support/Godot') }[process.platform] || path.join(DATA, 'godot'), 'export_templates', `${VERSION}.stable`);

/** The pack of all templates is 1.3 GB. Only the file that a kind of app needs is taken out of it, so each sum is the file's own. mb: what comes over the line. */
export const APPS = {
  android: { name: 'android_release.apk', mb: 105, sha512: 'b432b836832e4383b7270b81f1191c302a3fb3920ed8dbe1635e2f222615c778a11b23eff396d4b6828b4a5084576f5bac79b17c1de9f9d6d7c72e485a2fac1a' },
  mac: { name: 'macos.zip', mb: 124, sha512: '0310a772b1acf3a63acc74a2a44352bb3a20cb3bee4a8112cc124e6f078dbef2109629f07b87e561a0a87966ee15d595fbc9dc9d2a6b49bd38aa7f9278f62c27' },
  windows: { name: 'windows_release_x86_64.exe', mb: 40, sha512: '5b3d39315848983e45400a64662dad4a782636015cf6f659956194e3f196d72e7117a5ad9c94528361f6e1f229ed20c09a1dc740506eb1bcba2fba6bbb727981' },
  linux: { name: 'linux_release.x86_64', mb: 30, sha512: '08be8a6ab54c9dbadad046ab526f22e351bed43a92b3ad19436f53a9dd44267a8a96338252ebc28f31047dd23d3e27a89a9dd0a7aefede0b3a61fb2ac66fb08c' },
  ios: { name: 'ios.zip', mb: 203, sha512: '3c51009a12173c1050050f169ea6e9b58737500ed38bfa947b36af015cf96e35adc9b140378f01702e8268fca5bf0d25f98b26d36c3a0f12872878c01eb8a661' },
  web: { name: 'web_nothreads_release.zip', mb: 10, sha512: '33a52b6d9b1ce32d3683caaa3ea4b997a3f84c76a92a2e4a98a115b46da55d887854c9ef49bbf3b45b9629938110837978132c3a8cda26d278eb020bd6a9b8ea' },
};

export function checked(bytes, sha512, name) {
  if (createHash('sha512').update(bytes).digest('hex') !== sha512) throw new Error(`${name} is not the file we know (its sum is another). Nothing was kept. Try again; if it stays so, tell us`);
  return bytes;
}

/** The rows of a zip's list. part(from, to) gives bytes of it. */
export function rows(part, size) {
  const tail = part(Math.max(0, size - 66000), size), end = tail.lastIndexOf(Buffer.from([0x50, 0x4b, 5, 6]));
  if (end < 0) throw new Error('that is no zip');
  const from = tail.readUInt32LE(end + 16), list = part(from, from + tail.readUInt32LE(end + 12)), out = [];
  for (let i = 0; i < list.length;) {
    const n = list.readUInt16LE(i + 28);
    out.push({ name: list.toString('utf8', i + 46, i + 46 + n), way: list.readUInt16LE(i + 10), packed: list.readUInt32LE(i + 20), size: list.readUInt32LE(i + 24), at: list.readUInt32LE(i + 42) });
    i += 46 + n + list.readUInt16LE(i + 30) + list.readUInt16LE(i + 32);
  }
  return out;
}

/** One file out of a zip, and only its own bytes are asked for. */
export function pick(part, size, name) {
  const row = rows(part, size).find((r) => r.name === name);
  if (!row) throw new Error(`${name} is not in it`);
  const head = part(row.at, row.at + 30), from = row.at + 30 + head.readUInt16LE(26) + head.readUInt16LE(28), body = part(from, from + row.packed);
  return row.way === 0 ? body : zlib.inflateRawSync(body);
}

export function curl(...args) {
  const run = spawnSync('curl', ['-fsSL', '--retry', '3', ...args], { maxBuffer: 1 << 30 });
  if (run.error || run.status !== 0) throw new Error(run.error ? 'curl is missing' : `the download failed: ${String(run.stderr).trim()}`);
  return run.stdout;
}

const right = (godot) => (spawnSync(godot, ['--version'], { encoding: 'utf8' }).stdout || '').startsWith(`${VERSION}.stable`);
/** The Godot on this computer that fits our templates: the word GODOT of the system, `godot`, or the one that tools/setup.mjs fetched. '' for none. */
export function godot() {
  const want = GODOT[`${process.platform}-${process.arch}`];
  return [process.env.GODOT, 'godot', want && path.join(TOOLS, `godot-${VERSION}`, want.run)].find((g) => g && right(g)) || '';
}

export const templateOf = (kind) => path.join(TEMPLATES, APPS[kind].name);

/** The template of one kind of app, out of Godot's own pack, laid where the Godot editor looks for it too. */
export function template(kind) {
  const { name, sha512 } = APPS[kind];
  const size = +(String(curl('-I', PACK)).match(/content-length: *(\d+)/gi) || ['0']).pop().replace(/\D/g, '');
  const bytes = checked(pick((a, b) => curl('-r', `${a}-${b - 1}`, PACK), size, 'templates/' + name), sha512, `The template ${name}`);
  fs.mkdirSync(TEMPLATES, { recursive: true });
  fs.writeFileSync(path.join(TEMPLATES, 'version.txt'), `${VERSION}.stable\n`);
  fs.writeFileSync(templateOf(kind) + '.new', bytes, { mode: kind === 'linux' ? 0o755 : 0o644 });      // whole or not at all
  fs.renameSync(templateOf(kind) + '.new', templateOf(kind));
}

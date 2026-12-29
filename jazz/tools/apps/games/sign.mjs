// Signs an APK so that a phone takes it, with nothing but node: signature schemes v2 and v3 as source.android.com/docs/security/features/apksigning describes them.
// v1 is only for Android 6 and older; our apps begin at Android 7, and Google's own tool leaves v1 out there too. tools/apps/android checks the result with Google's apksig.
//   key(password, name)   a new key with its certificate, as the text of one file
import { constants, createHash, createPrivateKey, createPublicKey, generateKeyPairSync, randomBytes, sign as rsa, X509Certificate } from 'node:crypto';

const MB = 1 << 20, RSA_SHA256 = 0x0103, V2 = 0x7109871a, V3 = 0xf05368c0, STRIPPED = 0xbeeff00d, NEWEST = 0x7fffffff;
const MAGIC = Buffer.from('APK Sig Block 42');
const u32 = (n) => { const b = Buffer.alloc(4); b.writeUInt32LE(n >>> 0); return b; };
const u64 = (n) => { const b = Buffer.alloc(8); b.writeBigUInt64LE(BigInt(n)); return b; };
const long = (...parts) => { const all = Buffer.concat(parts); return Buffer.concat([u32(all.length), all]); };      // its length first
const sha = (...parts) => { const h = createHash('sha256'); for (const p of parts) h.update(p); return h.digest(); };

/** text: what key() wrote. password: '' for a key without one. */
export function read(text, password = '') {
  const cert = new X509Certificate(text.match(/-----BEGIN CERTIFICATE-----[\s\S]+?-----END CERTIFICATE-----/)?.[0] ?? 'none');
  const secret = createPrivateKey({ key: text.match(/-----BEGIN ((?:ENCRYPTED |RSA )?PRIVATE KEY)-----[\s\S]+?-----END \1-----/)?.[0] ?? 'none', ...(password ? { passphrase: password } : {}) });
  if (secret.asymmetricKeyType !== 'rsa' || !cert.checkPrivateKey(secret)) throw new Error('this file has no RSA key with its own certificate');
  return { secret, cert: cert.raw, pub: createPublicKey(secret).export({ type: 'spki', format: 'der' }), test: cert.subject.includes('TEST KEY') };
}

function parts(apk) {
  const end = apk.lastIndexOf(Buffer.from([0x50, 0x4b, 5, 6]));
  if (end < 0) throw new Error('that is no APK');
  const dir = apk.readUInt32LE(end + 16);
  let stop = dir;
  if (apk.subarray(dir - 16, dir).equals(MAGIC)) stop = dir - Number(apk.readBigUInt64LE(dir - 24)) - 8;      // signed before: that goes
  const tail = Buffer.from(apk.subarray(end));
  tail.writeUInt32LE(stop, 16);                                                                               // the sum is taken as if the list came right after the files
  return [apk.subarray(0, stop), apk.subarray(dir, end), tail];
}

/** The bytes of an APK, signed. least: the oldest Android it is for (its API level). */
export function sign(apk, { secret, cert, pub }, least = 24) {
  const [files, list, end] = parts(apk), chunks = [];
  for (const part of [files, list, end]) for (let i = 0; i < part.length; i += MB) { const c = part.subarray(i, i + MB); chunks.push(sha(Buffer.from([0xa5]), u32(c.length), c)); }
  const sum = sha(Buffer.from([0x5a]), u32(chunks.length), ...chunks);
  const digests = long(long(u32(RSA_SHA256), long(sum))), certs = long(long(cert));
  const signer = (extra, data) => long(long(data), ...extra, long(long(u32(RSA_SHA256), long(rsa('sha256', data, { key: secret, padding: constants.RSA_PKCS1_PADDING })))), long(pub));
  const v2 = long(signer([], Buffer.concat([digests, certs, long(long(u32(STRIPPED), u32(3)))])));            // says that a v3 belongs to it, so nobody can cut that off
  const from = Math.max(least, 28), v3 = long(signer([u32(from), u32(NEWEST)], Buffer.concat([digests, certs, u32(from), u32(NEWEST), long()])));
  const pairs = Buffer.concat([[V2, v2], [V3, v3]].map(([id, b]) => Buffer.concat([u64(b.length + 4), u32(id), b])));
  const size = u64(pairs.length + 24), block = Buffer.concat([size, pairs, size, MAGIC]), tail = Buffer.from(end);
  tail.writeUInt32LE(files.length + block.length, 16);
  return Buffer.concat([files, block, list, tail]);
}

const der = (tag, ...inner) => {
  const body = Buffer.concat(inner), n = body.length;
  return Buffer.concat([Buffer.from(n < 128 ? [tag, n] : n < 256 ? [tag, 0x81, n] : [tag, 0x82, n >> 8, n & 255]), body]);
};

/** A new RSA key and a certificate of its own for 40 years. password: '' leaves it open, only for a key that everybody may know. */
export function key(password, name) {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 3072 });
  const alg = der(0x30, Buffer.from('06092a864886f70d01010b0500', 'hex')), who = der(0x30, der(0x31, der(0x30, Buffer.from('0603550403', 'hex'), der(0x0c, Buffer.from(name)))));
  const number = randomBytes(16); number[0] = (number[0] & 0x7f) | 0x40;
  const now = new Date(), year = now.getUTCFullYear(), day = (y) => y < 2050 ? der(0x17, Buffer.from(`${y % 100}0101000000Z`)) : der(0x18, Buffer.from(`${y}0101000000Z`));
  const body = der(0x30, der(0xa0, Buffer.from([2, 1, 2])), der(0x02, number), alg, who, der(0x30, day(year), day(year + 40)), who, publicKey.export({ type: 'spki', format: 'der' }));
  const cert = der(0x30, body, alg, der(0x03, Buffer.from([0]), rsa('sha256', body, privateKey)));
  return privateKey.export({ type: 'pkcs8', format: 'pem', ...(password ? { cipher: 'aes-256-cbc', passphrase: password } : {}) })
    + `-----BEGIN CERTIFICATE-----\n${cert.toString('base64').match(/.{1,64}/g).join('\n')}\n-----END CERTIFICATE-----\n`;
}

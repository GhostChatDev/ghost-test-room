// Writes zips and APKs: the list of what is in it, rights of Unix (a program stays a program), and files that start on whole blocks, as Android wants it.
import zlib from 'node:zlib';

/** files: [{name, bytes, store, mode}]. store: not packed. align: bytes, where the content of a stored file starts on a multiple. The same input gives the same zip. */
export function zip(files, { align = 1 } = {}) {
  const parts = [], list = [];
  let at = 0;
  for (const { name, bytes, store = false, mode = 0o644 } of files) {
    const label = Buffer.from(name), body = store ? bytes : zlib.deflateRawSync(bytes, { level: 9 }), way = store ? 0 : 8, sum = zlib.crc32(bytes);
    const extra = Buffer.alloc(store ? (align - ((at + 30 + label.length) % align)) % align : 0);
    const head = Buffer.alloc(30), row = Buffer.alloc(46);
    for (const [b, o] of [[head, 0], [row, 2]]) {
      b.writeUInt16LE(20, 4 + o); b.writeUInt16LE(0x800, 6 + o); b.writeUInt16LE(way, 8 + o); b.writeUInt16LE(0, 10 + o); b.writeUInt16LE(0x5c21, 12 + o);      // 1 January 2026
      b.writeUInt32LE(sum, 14 + o); b.writeUInt32LE(body.length, 18 + o); b.writeUInt32LE(bytes.length, 22 + o); b.writeUInt16LE(label.length, 26 + o);
    }
    head.writeUInt32LE(0x04034b50, 0); head.writeUInt16LE(extra.length, 28);
    row.writeUInt32LE(0x02014b50, 0); row.writeUInt16LE(0x0314, 4); row.writeUInt32LE(((0o100000 | mode) << 16) >>> 0, 38); row.writeUInt32LE(at, 42);
    parts.push(head, label, extra, body); list.push(row, label);
    at += 30 + label.length + extra.length + body.length;
  }
  const dir = Buffer.concat(list), end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0); end.writeUInt16LE(files.length, 8); end.writeUInt16LE(files.length, 10); end.writeUInt32LE(dir.length, 12); end.writeUInt32LE(at, 16);
  return Buffer.concat([...parts, dir, end]);
}

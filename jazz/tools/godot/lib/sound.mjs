// What a sound is like, measured from its samples: nobody here can hear it.
//   wavOf(bytes)                        { rate, bits, channels: [Float32Array], loop: [from, to] or null }, or null when it is no plain WAV
//   floatsOf(bytes, rate)               the same from left, right, left, right as 32-bit numbers (gd/sound.gd writes them for ogg and mp3)
//   measure({ rate, channels })         { seconds, peak, clipped, loudness, quiet: [before, after], seam }     dB, LUFS, seconds
// The loudness is that of ITU-R BS.1770-4: two filters like the ear, blocks of 0.4 s, and the silent ones do not count.

export function wavOf(bytes) {
  if (bytes.length < 44 || bytes.toString('latin1', 0, 4) !== 'RIFF' || bytes.toString('latin1', 8, 12) !== 'WAVE') return null;
  let about, data, loop = null;
  for (let at = 12; at + 8 <= bytes.length;) {
    const name = bytes.toString('latin1', at, at + 4), size = bytes.readUInt32LE(at + 4), from = at + 8;
    if (name === 'fmt ') about = { kind: bytes.readUInt16LE(from), many: bytes.readUInt16LE(from + 2), rate: bytes.readUInt32LE(from + 4), bits: bytes.readUInt16LE(from + 14), more: size >= 40 ? bytes.readUInt16LE(from + 24) : 0 };
    if (name === 'data') data = bytes.subarray(from, Math.min(from + size, bytes.length));
    if (name === 'smpl' && size >= 60 && bytes.readUInt32LE(from + 28)) loop = [bytes.readUInt32LE(from + 44), bytes.readUInt32LE(from + 48)];
    at = from + size + (size & 1);
  }
  const kind = about?.kind === 0xfffe ? about.more : about?.kind;
  if (!about || !data || !about.many || ![1, 3].includes(kind)) return null;
  const wide = about.bits / 8, n = Math.floor(data.length / wide / about.many);
  const take = { '1/8': (i) => (data[i] - 128) / 128, '1/16': (i) => data.readInt16LE(i) / 32768, '1/24': (i) => data.readIntLE(i, 3) / 8388608, '1/32': (i) => data.readInt32LE(i) / 2147483648, '3/32': (i) => data.readFloatLE(i) }[`${kind}/${about.bits}`];
  if (!take) return null;
  const channels = Array.from({ length: about.many }, (_, c) => Float32Array.from({ length: n }, (_, i) => take((i * about.many + c) * wide)));
  return { rate: about.rate, bits: about.bits, channels, loop };
}

export function floatsOf(bytes, rate) {
  const all = new Float32Array(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.length - (bytes.length % 8)));
  const side = (c) => Float32Array.from({ length: all.length / 2 }, (_, i) => all[i * 2 + c]);
  const [left, right] = [side(0), side(1)];
  return { rate, channels: left.every((x, i) => x === right[i]) ? [left] : [left, right] };
}

/** The two filters of BS.1770: a lift of the heights by the head, and a cut of the depths. The numbers are made for the rate. */
function ear(samples, rate) {
  const filter = (input, [b0, b1, b2, a1, a2]) => {
    const out = new Float64Array(input.length);
    let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
    for (let i = 0; i < input.length; i++) {
      const x = input[i], y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
      [x2, x1, y2, y1] = [x1, x, y1, y];
      out[i] = y;
    }
    return out;
  };
  const tilt = Math.tan((Math.PI * 1681.974450955533) / rate), q = 0.7071752369554196, high = 10 ** (3.999843853973347 / 20), mid = high ** 0.4996667741545416;
  const a = 1 + tilt / q + tilt * tilt;
  const shelf = [(high + (mid * tilt) / q + tilt * tilt) / a, (2 * (tilt * tilt - high)) / a, (high - (mid * tilt) / q + tilt * tilt) / a, (2 * (tilt * tilt - 1)) / a, (1 - tilt / q + tilt * tilt) / a];
  const low = Math.tan((Math.PI * 38.13547087602444) / rate), q2 = 0.5003270373238773, a0 = 1 + low / q2 + low * low;
  return filter(filter(samples, shelf), [1, -2, 1, (2 * (low * low - 1)) / a0, (1 - low / q2 + low * low) / a0]);
}

function loudness({ rate, channels }) {
  const heard = channels.slice(0, 2).map((c) => ear(c, rate));
  const n = heard[0].length, wide = Math.min(n, Math.round(rate * 0.4)), step = Math.max(1, Math.round(wide / 4));      // a short sound is one block
  const blocks = [];
  for (let at = 0; at + wide <= n; at += step) {
    let sum = 0;
    for (const c of heard) { let s = 0; for (let i = at; i < at + wide; i++) s += c[i] * c[i]; sum += s / wide; }
    blocks.push(sum);
  }
  const lufs = (list) => -0.691 + 10 * Math.log10(list.reduce((s, x) => s + x, 0) / list.length);
  const loud = blocks.filter((x) => lufs([x]) > -70);
  if (!loud.length) return -Infinity;
  return lufs(loud.filter((x) => lufs([x]) > lufs(loud) - 10));
}

export function measure(sound) {
  const { rate, channels } = sound;
  const n = channels[0].length;
  let peak = 0, clipped = 0, first = n, last = -1;
  for (const c of channels) {
    let run = 0;
    for (let i = 0; i < n; i++) {
      const x = Math.abs(c[i]);
      if (x > peak) peak = x;
      run = x >= 0.9999 ? run + 1 : 0;
      if (run === 3) clipped++;                      // three samples in a row at the edge: the top of the wave is cut off
      if (x > 0.001) { if (i < first) first = i; if (i > last) last = i; }
    }
  }
  const db = (x) => (x > 0 ? 20 * Math.log10(x) : -Infinity);
  return {
    seconds: n / rate, peak: db(peak), clipped, loudness: n ? loudness(sound) : -Infinity, quiet: last < 0 ? [n / rate, 0] : [first / rate, (n - 1 - last) / rate],
    seam: n ? Math.max(...channels.map((c) => Math.abs(c[0] - c[n - 1]))) : 0,             // the jump from the end back to the start: a click in a loop
  };
}

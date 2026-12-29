// Where the sun stands in a photographed sky (.hdr, all round), so that the light of the game comes from there and its shadows fit.
//   sunOf(bytes)     { to: [x, y, z], turn: [x, y] degrees for a DirectionalLight3D, colour: [r, g, b] as Godot writes a Color (sRGB), strong } or null when the file can not be read
//   strong: how many times brighter the sun is than the middle of the sky; under about 100 there is no real sun, only clouds or haze

/** The rows of a Radiance picture: { wide, high, rgbe }. */
export function rows(bytes) {
  const head = bytes.toString('latin1', 0, 4096), m = /\n\n-Y (\d+) \+X (\d+)\n/.exec(head);
  if (!head.startsWith('#?') || !m) return null;
  const [high, wide] = [Number(m[1]), Number(m[2])], out = new Uint8Array(wide * high * 4);
  let at = m.index + m[0].length;
  for (let y = 0; y < high; y++) {
    if (bytes[at] !== 2 || bytes[at + 1] !== 2 || (bytes[at + 2] << 8 | bytes[at + 3]) !== wide) return null;
    at += 4;
    for (let part = 0; part < 4; part++) {
      for (let x = 0; x < wide;) {
        const n = bytes[at++];
        if (n === undefined) return null;
        const run = n > 128 ? n - 128 : n;
        for (let i = 0; i < run; i++) out[(y * wide + x + i) * 4 + part] = n > 128 ? bytes[at] : bytes[at + i];
        at += n > 128 ? 1 : run;
        x += run;
      }
    }
  }
  return { wide, high, rgbe: out };
}

export function sunOf(bytes) {
  const picture = rows(bytes);
  if (!picture) return null;
  const { wide, high, rgbe } = picture;
  const light = (i) => { const f = rgbe[i + 3] ? 2 ** (rgbe[i + 3] - 136) : 0; return [rgbe[i] * f, rgbe[i + 1] * f, rgbe[i + 2] * f]; };
  const up = high >> 1, all = new Float32Array(wide * up);              // the sun is never below the ground
  let most = 0;
  for (let i = 0; i < all.length; i++) { const [r, g, b] = light(i * 4); all[i] = 0.2126 * r + 0.7152 * g + 0.0722 * b; most = Math.max(most, all[i]); }
  const middle = Float32Array.from(all).sort()[all.length >> 1] || 1e-6;
  const to = [0, 0, 0], colour = [0, 0, 0];
  for (let y = 0; y < up; y++) for (let x = 0; x < wide; x++) {
    const i = y * wide + x;
    if (all[i] < most / 2) continue;
    const u = ((x + 0.5) / wide) * 2 * Math.PI, v = ((y + 0.5) / high) * Math.PI, w = all[i] * Math.sin(v);
    [Math.sin(u) * Math.sin(v), Math.cos(v), -Math.cos(u) * Math.sin(v)].forEach((c, k) => { to[k] += c * w; });       // as Godot lays such a picture round the world
    light(i * 4).forEach((c, k) => { colour[k] += c; });
  }
  const long = Math.hypot(...to) || 1, top = Math.max(colour[0], colour[2]) || 1, warm = [colour[0] / top, 0, Math.max(colour[2] / top, 0.2)];       // no sun is without any blue: at its edge the photo of a low one is, and all walls would be orange
  warm[1] = (warm[0] + warm[2]) / 2;                                    // a photo of the sun has a tint of green from the lens
  const [x, y, z] = to.map((c) => c / long), deg = 180 / Math.PI;
  return { to: [x, y, z], turn: [-Math.asin(y) * deg, Math.atan2(x, z) * deg], colour: warm.map((c) => (c <= 0.0031308 ? c * 12.92 : 1.055 * c ** (1 / 2.4) - 0.055)), strong: most / middle };
}

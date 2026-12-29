// What is in a 3D model (.glb, .gltf), read from its own list: no import and no engine is needed.
//   modelOf(bytes)      { nodes, meshes, triangles, points, materials, pictures, bones: [names], moves: [{ name, seconds }], size: [x, y, z], beside: [files] }, or null
//   beside: files that must lie where the model says; without its picture a model is white

function listOf(bytes) {
  if (bytes.toString('latin1', 0, 4) !== 'glTF') return JSON.parse(bytes.toString('utf8'));
  const size = bytes.readUInt32LE(12);
  return bytes.toString('latin1', 16, 20) === 'JSON' ? JSON.parse(bytes.toString('utf8', 20, 20 + size)) : null;
}

const turned = (q, v) => {                                          // a vector turned by a quaternion [x, y, z, w]
  const [x, y, z, w] = q, [a, b, c] = v;
  const t = [2 * (y * c - z * b), 2 * (z * a - x * c), 2 * (x * b - y * a)];
  return [a + w * t[0] + y * t[2] - z * t[1], b + w * t[1] + z * t[0] - x * t[2], c + w * t[2] + x * t[1] - y * t[0]];
};
const moved = (node, v) => {
  if (node.matrix) { const m = node.matrix; return [0, 1, 2].map((i) => m[i] * v[0] + m[4 + i] * v[1] + m[8 + i] * v[2] + m[12 + i]); }
  return turned(node.rotation ?? [0, 0, 0, 1], v.map((x, i) => x * (node.scale?.[i] ?? 1))).map((x, i) => x + (node.translation?.[i] ?? 0));
};

const plain = (uri) => { try { return decodeURIComponent(uri); } catch { return uri; } };         // "50%.png" is no code

export function modelOf(bytes) {
  let g;
  try { g = listOf(bytes); } catch { return null; }
  if (!g?.asset) return null;
  const nodes = g.nodes ?? [], points = g.accessors ?? [], meshes = g.meshes ?? [];
  const used = (part) => (part.indices !== undefined ? points[part.indices]?.count : points[part.attributes?.POSITION]?.count) ?? 0;
  const each = meshes.map((m) => m.primitives.reduce((sum, p) => sum + ({ 4: used(p) / 3, 5: used(p) - 2, 6: used(p) - 2 }[p.mode ?? 4] ?? 0), 0));
  const low = [Infinity, Infinity, Infinity], high = [-Infinity, -Infinity, -Infinity];
  let triangles = 0;
  const up = new Map(nodes.flatMap((n, i) => (n.children ?? []).map((c) => [c, i])));
  nodes.forEach((node, i) => {
    if (node.mesh === undefined) return;
    triangles += each[node.mesh];
    for (const part of meshes[node.mesh].primitives) {
      const { min, max } = points[part.attributes?.POSITION] ?? {};
      if (!min) continue;
      for (let corner = 0; corner < 8; corner++) {
        let v = [0, 1, 2].map((k) => (corner & (1 << k) ? max : min)[k]);
        if (node.skin === undefined) for (let at = i, deep = 0; at !== undefined && deep < 100; at = up.get(at), deep++) v = moved(nodes[at], v);       // a skin stands where its bones are
        v.forEach((x, k) => { low[k] = Math.min(low[k], x); high[k] = Math.max(high[k], x); });
      }
    }
  });
  const bones = [...new Set((g.skins ?? []).flatMap((s) => s.joints))].map((j) => nodes[j]?.name ?? `node ${j}`);
  return {
    nodes: nodes.map((n, i) => n.name ?? `node ${i}`), meshes: meshes.length, triangles: Math.round(triangles), materials: (g.materials ?? []).map((m, i) => m.name ?? `material ${i}`), pictures: (g.images ?? []).length, bones,
    moves: (g.animations ?? []).map((a, i) => ({ name: a.name ?? `animation ${i}`, seconds: Math.max(0, ...a.samplers.map((s) => points[s.input]?.max?.[0] ?? 0)) })),
    size: low[0] < Infinity ? high.map((x, k) => x - low[k]) : null, needs: g.extensionsRequired ?? [],
    beside: [...(g.images ?? []), ...(g.buffers ?? [])].map((i) => i.uri).filter((uri) => uri && !uri.startsWith('data:')).map(plain),
  };
}

// Free surfaces, skies and models of Poly Haven: find one, and put it into the game as a material, a light or a model that is ready to use.
// All of it is CC0. Its source goes into CREDITS.md all the same, so that everybody can see later where a file came from.
import { copyFileSync, existsSync, mkdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { store } from '../lib/files.mjs';
import { quietly } from '../lib/godot.mjs';
import { about, index, parts, search, take } from '../lib/haven.mjs';
import { sunOf } from '../lib/sky.mjs';
import { FROM, Misread, Refusal, count } from '../lib/words.mjs';

const HOUSE = 'art/library';
const metres = (size) => (size?.length ? `${size.map((m) => m.toFixed(m < 10 ? 2 : 0)).join(' x ')} m` : '');
const line = (name, a) => `${name}  ${a.kind}${a.kind === 'sky' ? '' : `, ${metres(a.size)}`}${a.triangles ? `, ${count(a.triangles, 'triangle')}` : ''}: ${a.tags.slice(0, 9).join(', ')}`;

async function find(ctx, { words, kind }) {
  const all = await index(ctx), { names, whole } = search(all, words, kind);
  if (!names.length) return `Nothing in the library fits "${words}". Try one plain English word: brick, asphalt, fabric, lamp, sunset.`;
  return [`${names.length} from Poly Haven (polyhaven.com), all CC0${whole ? '' : '; NONE has all these words, these have the most of them'}:`, ...names.slice(0, 60).map((n) => line(n, all[n])), ...(names.length > 60 ? [`and ${names.length - 60} more: say more words`] : [])].join('\n');
}

/** How Godot is to take a picture in. It fills in all that is not said here. */
const IMPORT = {
  colour: ['compress/mode=2', 'mipmaps/generate=true', 'detect_3d/compress_to=0'],
  relief: ['compress/mode=2', 'compress/normal_map=1', 'mipmaps/generate=true', 'detect_3d/compress_to=0'],
};

/** Puts files into the game, all or none: [[path, from our notes, kind of import]]. */
function lay(ctx, files, texts) {
  const goals = [...files.map(([path]) => path), ...Object.keys(texts)].map((path) => [path, ctx.toWrite(path)]);
  const full = Object.fromEntries(goals);
  for (const [path, from, how] of files) {
    mkdirSync(dirname(full[path]), { recursive: true });
    copyFileSync(from, full[path]);
    if (how && !existsSync(`${full[path]}.import`)) store(`${full[path]}.import`, `[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n${IMPORT[how].join('\n')}\n`);
  }
  for (const [path, text] of Object.entries(texts)) store(full[path], text);
}

const pick = (set, size, ends) => { const at = set?.[size]; return ends.map((end) => at?.[end]).find(Boolean); };
const sizes = (set) => Object.keys(set ?? {}).sort((a, b) => parseInt(a, 10) - parseInt(b, 10)).join(', ') || 'none';

async function surface(ctx, name, a, files, size, wrap) {
  const key = (...names) => Object.keys(files).find((k) => names.some((n) => n.test(k)));
  const want = { colour: key(/^diffuse$/i, /^(col|color|diff)/i), relief: key(/^nor_gl$/i), rough: key(/^arm$/i) ?? key(/^rough$/i) };
  if (!want.colour) throw new Refusal(`${name} has no picture for the colour.`);
  const at = `${HOUSE}/${name}`, took = [];
  for (const [part, k] of Object.entries(want)) {
    if (!k) continue;
    const one = pick(files[k], size, ['jpg', 'png']);
    if (!one) throw new Refusal(`${name} is not there in ${size}; there is: ${sizes(files[k])}.`);
    took.push([part, `${at}/${name}_${part}.${one.url.split('.').at(-1)}`, await take(ctx, one)]);
  }
  const has = Object.fromEntries(took.map(([part, path]) => [part, path])), ids = Object.keys(has), orm = /^arm$/i.test(want.rough ?? '');
  const id = (part) => `ExtResource("${ids.indexOf(part) + 1}")`, wide = a.size?.[0] || 1, high = a.size?.[1] || wide;
  const text = [
    `[gd_resource type="${orm ? 'ORMMaterial3D' : 'StandardMaterial3D'}" format=3]`, '', ...ids.map((part, i) => `[ext_resource type="Texture2D" path="res://${has[part]}" id="${i + 1}"]`), '', '[resource]', `resource_name = ${JSON.stringify(a.title)}`,
    `albedo_texture = ${id('colour')}`, ...(orm ? [`orm_texture = ${id('rough')}`] : has.rough ? [`roughness_texture = ${id('rough')}`] : []), ...(has.relief ? ['normal_enabled = true', `normal_texture = ${id('relief')}`] : []),
    'texture_filter = 5', ...(wrap ? [`uv1_scale = Vector3(${[1 / wide, 1 / high, 1 / wide].map((v) => +v.toFixed(5)).join(', ')})`, 'uv1_triplanar = true', 'uv1_world_triplanar = true'] : []), '',
  ].join('\n');
  lay(ctx, took.map(([part, path, from]) => [path, from, part === 'relief' ? 'relief' : 'colour']), { [`${at}/${name}.tres`]: text });
  const way = wrap
    ? `It lies on any shape in its true size (${metres(a.size)}), also on plain boxes; that costs three looks into each picture. For a phone: a model with a layout and wrap=false.`
    : `One picture covers ${metres(a.size)}. On a flat QuadMesh or PlaneMesh of 6 x 3 m: uv1_scale = Vector3(${+(6 / wide).toFixed(2)}, ${+(3 / high).toFixed(2)}, 1). On boxes without that trouble: wrap=true.`;
  return [`${at}/${name}.tres is a material with colour${has.relief ? ', relief' : ''}${orm ? ', shade, roughness and metal' : has.rough ? ' and roughness' : ''}, ${size}.`, way];
}

async function sky(ctx, name, a, files, size) {
  const one = pick(files.hdri, size, ['hdr']);
  if (!one) throw new Refusal(`${name} is not there in ${size}; there is: ${sizes(files.hdri)}.`);
  const at = `${HOUSE}/${name}`, from = await take(ctx, one), sun = sunOf(readFileSync(from)), real = sun?.strong > 100, n = (v) => +v.toFixed(3);
  const world = ['[gd_resource type="Environment" format=3]', '', `[ext_resource type="Texture2D" path="res://${at}/${name}.hdr" id="1"]`, '', '[sub_resource type="PanoramaSkyMaterial" id="photo"]', 'panorama = ExtResource("1")', '',
    '[sub_resource type="Sky" id="sky"]', 'sky_material = SubResource("photo")', '', '[resource]', 'background_mode = 2', 'sky = SubResource("sky")', 'ambient_light_source = 3', 'reflected_light_source = 2', 'tonemap_mode = 4', ''].join('\n');
  const [x, y] = sun?.turn ?? [-45, 0];                               // a sun near the ground is weaker: from 15 degrees on it is whole
  const light = ['[gd_scene format=3]', '', `[ext_resource type="Environment" path="res://${at}/${name}.tres" id="1"]`, '', '[node name="Light" type="Node3D"]', '', '[node name="World" type="WorldEnvironment" parent="."]', 'environment = ExtResource("1")', '',
    '[node name="Sun" type="DirectionalLight3D" parent="."]', `rotation_degrees = Vector3(${n(x)}, ${n(y)}, 0)`, `light_color = Color(${(sun?.colour ?? [1, 1, 1]).map(n).join(', ')}, 1)`, `light_energy = ${real ? n(1.5 * Math.min(1, 0.4 - x / 25)) : 0.4}`, 'shadow_enabled = true', ''].join('\n');
  lay(ctx, [[`${at}/${name}.hdr`, from]], { [`${at}/${name}.tres`]: world, [`${at}/${name}_light.tscn`]: light });
  return [`${at}/${name}.tres is an Environment with this sky, ${size}. ${at}/${name}_light.tscn has it with a sun: put that scene into your level.`,
    real ? `The sun stands ${Math.round(-x)} degrees high; the light and its shadows come from there.` : 'This sky has no clear sun, so the light in the scene is weak. Turn it as you like.'];
}

async function solid(ctx, name, a, files, size) {
  const one = pick(files.gltf, size, ['gltf']);
  if (!one) throw new Refusal(`${name} is not there as a model in ${size}; there is: ${sizes(files.gltf)}.`);
  const at = `${HOUSE}/${name}`, main = await take(ctx, one), g = JSON.parse(readFileSync(main, 'utf8')), uri = (t) => g.images?.[g.textures?.[t]?.source]?.uri;
  const reliefs = new Set((g.materials ?? []).map((m) => uri(m.normalTexture?.index)).filter(Boolean));
  const all = [[`${at}/${name}.gltf`, main]];
  for (const [way, file] of Object.entries(one.include ?? {})) {
    if (!/^[\w./-]+$/.test(way) || way.split('/').includes('..')) throw new Refusal(`${name} wants a file at ${way}, and that is no place for it.`);
    all.push([`${at}/${way}`, await take(ctx, file), /\.(jpe?g|png)$/i.test(way) ? (reliefs.has(way) ? 'relief' : 'colour') : undefined]);
  }
  lay(ctx, all, {});
  return [`${at}/${name}.gltf is the model, ${metres(a.size)}, ${count(a.triangles ?? 0, 'triangle')}, pictures in ${size}.`, ...(a.triangles > 8000 ? [`That is a lot for one thing. Lighter: blender op=lighten path=${at}/${name}.gltf triangles=3000`] : [])];
}

/** One line in CREDITS.md, once. CC0 asks for none. */
function credit(ctx, name, a) {
  const file = ctx.toWrite('CREDITS.md'), old = existsSync(file) ? readFileSync(file, 'utf8') : '# Credits\n\n', where = `https://polyhaven.com/a/${name}`;
  if (new RegExp(`${where}(?![\\w-])`).test(old)) return;
  store(file, `${old.replace(/\n*$/, '\n')}${/\n- [^\n]*\n*$/.test(old) || old.endsWith('\n\n') ? '' : '\n'}- ${a.title} (${a.kind}) by ${a.by.join(', ') || 'Poly Haven'}. From ${where}, licence CC0 1.0: free for everything, no thanks needed\n`);
}

async function get(ctx, { name, size, wrap = false }) {
  const project = ctx.project, a = await about(ctx, name);
  if (wrap && a.kind !== 'surface') throw new Misread(`wrap is for surfaces; ${name} is a ${a.kind}.`);
  ctx.progress(`fetching ${name}`);
  const files = await parts(ctx, name);
  let said;
  const work = { surface, sky, model: solid }[a.kind];
  said = await work(ctx, name, a, files, size ?? (a.kind === 'sky' ? '2k' : '1k'), wrap);
  quietly(project, () => credit(ctx, name, a));
  let errors = [];
  try { errors = (await ctx.imported())?.filter((e) => e.text.includes(name)) ?? []; } catch (error) {
    if (!(error instanceof Refusal)) throw error;
    said.push(`Not imported yet: ${error.message}`);
  }
  return { text: [...said, `By ${a.by.join(', ')}, from Poly Haven, CC0. That stands in CREDITS.md now.`, ...errors.map((e) => `Godot says: ${e.text}`)].join('\n'), red: errors.length > 0 };
}

const NAME = { type: 'string', says: 'as op=find says it', required: true };

export default {
  name: 'library',
  says: 'Free photographed surfaces, skies, models (CC0), ready to use in the game.',
  more: 'All from Poly Haven; the source is noted in CREDITS.md. It uses the internet: api.polyhaven.com and dl.polyhaven.org. What came once is kept and works without it. The look of the game stays yours: change colours and mix, a photo alone is no style.',
  ops: {
    find: {
      says: 'What there is for some English words, the best first.', args: { words: { type: 'string', says: 'wet asphalt, red brick, street lamp, overcast', required: true }, kind: { type: 'string', says: 'only these', one_of: ['surface', 'sky', 'model'] }, from: FROM },
      example: { words: 'red brick', kind: 'surface' }, reads: true, net: true, run: find,
    },
    get: {
      says: 'Puts one into art/library/<name>/: a material, a sky with its sun, or a model.',
      args: { name: NAME, size: { type: 'string', says: 'of its pictures: 1k if not said, for a sky 2k. 4k only for what fills the screen', one_of: ['1k', '2k', '4k'] }, wrap: { type: 'boolean', says: 'surfaces: lies on any shape in its true size, also on plain boxes' } },
      example: { name: 'red_brick', wrap: true }, net: true, breaks: true, runs: true, run: get,
    },
  },
};

// Rooms of tiles as rows of signs: a TileSet from a sheet, a room painted and read back, without the editor.
import { existsSync, readFileSync } from 'node:fs';
import { blank, file, rewrite } from '../lib/scenes.mjs';
import { FROM, Refusal, count } from '../lib/words.mjs';

const two = (list, name, usual) => { if (list && list.length !== 2) throw new Refusal(`${name} is a list of two numbers.`); return list ?? usual; };
const notes = (got) => got.notes.map((n) => `Note: ${n}`);

async function setMake(ctx, { path, sheet, size = [16, 16], signs, gap = 0, layer = 1, over = false }) {
  const there = over && existsSync(ctx.toWrite(path));
  const it = there ? file(ctx, path, ['tres']) : blank(ctx, path, ['tres']);
  const uid = there ? /^\[gd_resource [^\n]*\buid="(uid:[^"]*)"/.exec(readFileSync(it.full, 'utf8'))?.[1] ?? '' : '';
  const got = await rewrite(ctx, it, 'tiles.gd', { do: 'set', sheet, size: two(size, 'size'), signs, gap, layer: Number(layer) || [layer], uid });
  return [`${path} is ${there ? 'made anew, with its old uid' : 'new'}: ${count(got.tiles, 'tile')}, signs ${Object.keys(signs).join(' ')}`, ...notes(got)].join('\n');
}

const where = (got) => `${got.node}: ${count(got.many, 'tile')}, ${got.size.join(' x ')} cells from [${got.from}]`;

async function paint(ctx, { path, node = '', rows, at, tileset = '', legend = {}, marks = '', joined = false, clear = false }) {
  const it = file(ctx, path, ['tscn']);
  const got = await rewrite(ctx, it, 'tiles.gd', { do: 'paint', node, rows: rows.flatMap((r) => r.split('\n')), at: two(at, 'at', [0, 0]), tileset, legend, marks, joined, clear });
  const places = [...marks].flatMap((sign) => (got.marks[sign] ?? []).slice(0, 40).map((m) => `  ${sign}  cell [${m.cell}]  middle [${m.middle}]  feet [${m.feet}]`));
  return [`${path} is saved. ${where(got)}`, ...(places.length ? ['The marks stand here, in the layer:', ...places] : []), ...[...marks].filter((s) => !got.marks[s]).map((s) => `Note: there is no "${s}" in the rows`), ...notes(got)].join('\n');
}

async function autotile(ctx, { path, node = '' }) {
  const got = await rewrite(ctx, file(ctx, path, ['tscn']), 'tiles.gd', { do: 'autotile', node, tileset: '' });
  return [got.same ? 'Every tile was right already.' : `${path} is saved. ${where(got)}`, ...notes(got)].join('\n');
}

async function read(ctx, { path, node = '', legend = {} }) {
  const it = file(ctx, path, ['tscn']);
  await ctx.imported();
  const { value: got } = await ctx.job('tiles.gd', { do: 'read', root: ctx.project, path: it.res, node, tileset: '', legend }, { inside: true });
  const own = Object.keys(got.legend).length ? [`legend for tiles without a sign ([column, row, source, alternative]): ${JSON.stringify(got.legend)}`] : [];
  return [`${where(got)}, ${got.tile.join(' x ')} px each${got.tileset ? `, ${got.tileset.slice(6)}` : ''}`, ...own, ...got.rows].join('\n');
}

const SCENE = { type: 'string', says: 'the .tscn', required: true };
const NODE = { type: 'string', says: 'the TileMapLayer, by its path from the root of the scene; needed when there are several' };
const LEGEND = { type: 'object', says: 'signs for tiles that say none themselves: {"#": 0, "-": [4, 0]}, a number along the rows or [column, row, source, alternative]' };

export default {
  name: 'tiles',
  says: 'Rooms as rows of signs: ["#....#", "######"], "." is empty. set_make makes a TileSet from a sheet.',
  ops: {
    set_make: {
      says: 'A TileSet from a sheet: signs, solid tiles, one-way tiles, ground that joins.',
      more: `signs: {"#": {"cells": "0-15", "terrain": "ground", "solid": true}, "-": {"cells": 16, "oneway": true}, "^": {"cells": [3, 2], "data": {"hurts": 1}}, "g": 20}
  cells     a number along the rows from 0, or [column, row]; "0-15" gives all of them this sign
  solid     true, or a shape in px from the upper left corner of the tile: [[0, 16], [16, 0], [16, 16]] is a slope
  oneway    true: one stands on it and jumps through from below
  terrain   paint picks the tile by its neighbours. 16 cells: the number is up 1 + right 2 + down 4 + left 8, where the ground goes on; 9 cells: a block of 3 x 3 with its edges
  data      values the game reads: layer.get_cell_tile_data(cell).get_custom_data("hurts")
Tiles without a sign are in the set too, for painting by hand.`,
      args: {
        path: { type: 'string', says: 'the new .tres', required: true }, sheet: { type: 'string', says: 'the picture', required: true }, size: { type: 'array', items: 'integer', says: 'of a tile in px; [16, 16]' },
        signs: { type: 'object', says: 'sign -> tile; see above', required: true }, gap: { type: 'integer', says: 'px between the tiles of the sheet', min: 0 },
        layer: { type: 'string', says: 'physics layer of the solid tiles, by number or name; 1' }, over: { type: 'boolean', says: 'take the place of the file that is there and keep its uid' },
      },
      example: { path: 'art/tiles.tres', sheet: 'art/tiles.png', signs: { '#': { cells: 0, solid: true }, '-': { cells: 1, oneway: true } } }, runs: true, breaks: true, run: setMake,
    },
    paint: {
      says: 'Paints rows of signs; the rest of the layer stays. Without a layer it makes one from tileset.',
      args: {
        path: SCENE, rows: { type: 'array', items: 'string', says: 'one text for each row, from above', required: true }, at: { type: 'array', items: 'integer', says: 'cell of the first sign; [0, 0]' }, node: NODE,
        tileset: { type: 'string', says: 'the .tres, for a new layer or another set' }, legend: LEGEND, marks: { type: 'string', says: 'signs that are no tiles, like "HD"; the answer says where they stand, for scene op=edit' },
        joined: { type: 'boolean', says: 'ground goes on outside of the rows, so the walls of a room have no outer edge' }, clear: { type: 'boolean', says: 'empty the layer first' },
      },
      example: { path: 'level/one.tscn', tileset: 'art/tiles.tres', marks: 'H', rows: ['#......#', '#.H..--#', '########'] }, runs: true, breaks: true, run: paint,
    },
    read: { says: 'The layer as rows, as paint takes them.', args: { path: SCENE, node: NODE, legend: LEGEND, from: FROM }, example: { path: 'level/one.tscn' }, reads: true, runs: true, run: read },
    autotile: { says: 'Picks every tile of a terrain anew by its neighbours, after changes by hand.', args: { path: SCENE, node: NODE }, example: { path: 'level/one.tscn' }, runs: true, breaks: true, run: autotile },
  },
};

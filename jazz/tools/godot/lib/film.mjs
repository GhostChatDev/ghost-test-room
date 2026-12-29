// Filming with the kit look of the project (kit/look/film.gd), without a shell script, so it works on Windows too; and movies through ffmpeg.
//   await film(ctx, ['slash_1'], { stage, sheet, rig, press }, { movie })     { text, red, folders }
//   mp4(ctx, from, to, filter)                                                 false when there is no ffmpeg
import { existsSync, mkdirSync, readFileSync, rmSync } from 'node:fs';
import { join } from 'node:path';
import { onPath } from './godot.mjs';
import { shown } from './log.mjs';
import { run } from './run.mjs';
import { Refusal } from './words.mjs';

export const ffmpeg = () => (process.env.FFMPEG ? onPath(process.env.FFMPEG) || process.env.FFMPEG : onPath('ffmpeg'));

export async function mp4(ctx, input, to, filter = ['-vf', 'crop=trunc(iw/2)*2:trunc(ih/2)*2']) {
  const program = ffmpeg();
  if (!program) return false;
  const said = await run(program, ['-v', 'error', '-y', ...input, ...filter, '-r', '60', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-movflags', '+faststart', to], { signal: ctx.signal, limit: 300_000 });
  if (said.code !== 0) throw new Refusal(`ffmpeg could not make ${to}: ${said.text.trim().split('\n').slice(-3).join(' ')}`);
  return true;
}

/** Real time twice, then a quarter of the speed, with sound; only the part round the actor. As kit/look/film.sh does it. */
async function clip(ctx, line, movie) {
  const [folder, from, to, close] = line.split('\t');
  const cut = ['-ss', String(from / 60), '-t', String((to - from) / 60), '-i', movie];
  const filter = `[0:v]setpts=PTS-STARTPTS,crop=${close},scale=1280:-2:flags=neighbor,split=3[a][b][c];[c]setpts=4*PTS[c4];[0:a]asetpts=PTS-STARTPTS,asplit=3[x][y][z];[z]atempo=0.5,atempo=0.5[z4];[a][x][b][y][c4][z4]concat=n=3:v=1:a=1[v][s]`;
  return mp4(ctx, cut, join(folder, 'clip.mp4'), ['-filter_complex', filter, '-map', '[v]', '-map', '[s]']);
}

export async function film(ctx, words, options = {}, { movie = false } = {}) {
  if (!existsSync(join(ctx.project, 'kit/look/film.gd'))) throw new Refusal('This project has no kit/look, the camera for moves. Add it: studio op=kit_add kit=look. Without it: game op=strip do="tap jump" around=hero.');
  if (movie && !ffmpeg()) throw new Refusal('A clip needs ffmpeg, and it is not here. The pictures work without: leave out clip.');
  await ctx.imported();
  const out = join(ctx.project, 'look_film');
  mkdirSync(out, { recursive: true });
  const cuts = join(out, 'cuts.txt'), avi = join(out, 'movie.avi');
  rmSync(cuts, { force: true });
  const said = await ctx.godot(['--fixed-fps', '60', '--disable-vsync', ...(movie ? ['--write-movie', avi] : []), '-s', 'res://kit/look/film.gd', '--', ...words, ...Object.entries(options).filter(([, v]) => v).map(([k, v]) => `${k}=${v}`), `out=${out}`], { screen: true, limit: 300_000 });
  try {
    if (said.late) throw new Refusal('The film was not ready after 300 s and was stopped.');
    const cut = existsSync(cuts) ? readFileSync(cuts, 'utf8').split('\n').filter(Boolean) : [];
    if (movie) for (const line of cut) await clip(ctx, line, avi);
    const lines = said.text.split(/\r?\n/).filter((l) => /^(LOOK:|moves:| {2}[a-z])/.test(l)).map((l) => l.replace(/^LOOK: /, ''));
    const errors = said.errors.filter((e) => !/\bat exit\b|leaked/.test(e.text));      // the kit ends while its sounds still play
    if (errors.length) lines.push(shown(errors, 8));
    return { text: lines.join('\n') || `Godot ended with code ${said.code} and said nothing.`, red: errors.length > 0 || said.code !== 0, folders: cut.map((l) => l.split('\t')[0]) };
  } finally { rmSync(cuts, { force: true }); rmSync(avi, { force: true }); }
}

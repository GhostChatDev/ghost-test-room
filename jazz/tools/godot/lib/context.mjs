// What every op gets as `ctx`. Nothing is looked for before it is used, so an op that needs no project never asks for one.
//   ctx.project   ctx.studio            whole paths, or a Refusal that says what to do
//   ctx.toWrite(path)  ctx.toRead(path) the fence (paths.mjs)
//   ctx.godot(args, how)                run Godot in this project       how: { screen, limit, env, project: other or null }
//   ctx.job('file.gd', data, how)       a job in the empty project; { inside: true } runs it in this one, with its autoloads
//   ctx.imported()                      import once when needed; call it before anything that loads the project
//   ctx.progress('test 3 of 9')         said to the one who waits, after 2 s
//   ctx.signal                          aborted when nobody waits any more; give it to everything that takes long
//   ctx.kept                            what stays alive between two calls (kept.mjs)
//   ctx.cwd                             the folder of the caller: only for paths that lie outside of a project
import { findProject, findStudio } from './find.mjs';
import { godot, imported, job } from './godot.mjs';
import { toRead, toWrite } from './paths.mjs';
import { Refusal } from './words.mjs';

export function context({ said, cwd = process.cwd(), signal, progress = () => {}, kept, tools, door }) {
  let project;
  return {
    cwd, signal, progress, kept, tools, door,
    get project() { return (project ??= findProject(said, cwd)); },
    /** The project if there is one: for ops that work without, too. */
    get maybe() { try { return this.project; } catch (error) { if (said) throw error; return ''; } },
    get studio() {
      const folder = findStudio(this.maybe);
      if (!folder) throw new Refusal('This needs the studio (the handbook repo), and it is not here. Set STUDIO to its folder, or write its path into the AGENTS.md of the game.');
      return folder;
    },
    get maybeStudio() { try { return findStudio(this.maybe); } catch { return ''; } },
    toWrite(path) { return toWrite(this.project, path); },
    toRead(path) { return toRead([this.project, this.maybeStudio], path); },
    godot(args, how = {}) { return godot(args, { signal, project: how.project === undefined ? this.project : how.project, ...how }); },
    job(file, data, { inside = false, ...how } = {}) { return job(file, data, { signal, project: inside ? this.project : undefined, ...how }); },
    imported(how = {}) { return imported(this.project, { signal, progress, ...how }); },
  };
}

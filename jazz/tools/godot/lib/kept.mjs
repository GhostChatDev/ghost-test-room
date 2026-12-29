// Things that stay alive between two calls: a running game, a link to the editor. Both doors have one Kept: server.mjs its own,
// the shell the one of the small background process (keeper.mjs). An op that uses it has `keeps: true`.
//   ctx.kept.set('game', thing, () => thing.stop())     the last one ends it when the door closes; a second set ends the first
//   ctx.kept.get('game')    await ctx.kept.end('game')
//   ctx.kept.gone('game', thing)                        it ended by itself (and not a newer one of that name)
// Names belong to one project: call.mjs hands every op its own view, for(project).
export class Kept {
  #all = new Map();
  /** Called whenever nothing is left. */
  onEmpty = () => {};

  get size() { return this.#all.size; }

  for(project) {
    const key = (name) => `${project}\n${name}`;
    return {
      get: (name) => this.#all.get(key(name))?.thing,
      set: async (name, thing, end) => {                 // the new one is in its place at once: two starts together leave one
        const before = this.#all.get(key(name));
        this.#all.set(key(name), { thing, end });
        await before?.end?.();
      },
      end: (name) => this.#end(key(name)),
      gone: (name, thing) => { if (this.#all.get(key(name))?.thing === thing) this.#drop(key(name)); },
    };
  }

  #drop(key) {
    if (this.#all.delete(key) && this.#all.size === 0) this.onEmpty();
  }

  async #end(key) {
    const one = this.#all.get(key);
    if (!one) return;
    this.#all.delete(key);
    try { await one.end?.(); } finally { if (this.#all.size === 0) this.onEmpty(); }
  }

  async endAll() {
    await Promise.allSettled([...this.#all.keys()].map((key) => this.#end(key)));
  }
}

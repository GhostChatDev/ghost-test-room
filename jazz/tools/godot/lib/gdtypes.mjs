// All scripts of a project together: which class a name belongs to. For uses and rename.
//   const code = new Code(project, book)        book: lib/manual.mjs, for what Godot itself has
//   code.scripts                                Map 'game/hero.gd' -> what lib/gdscript.mjs read
//   code.whose('game/hero.gd', 12)              whose name token 12 is: one of
//     { cls, member }   { cls }   { local, file }   { load: 'Game' }   { native: 'Node2D' }   { key: true }   null: can not be known
//   code.kin(cls, name)                         the classes that share this member by inheritance (the one that has it first, and all that override it)
// Types are { cls }, { native }, { list: type of what is in it }, { values: an enum } or null. It follows types that are written down or
// plain to see (:= Hero.new()); it never guesses. In proof/arcade it knows 98 of 100 names behind a dot or without one.
import { readFileSync } from 'node:fs';
import { join, posix } from 'node:path';
import { walk } from './files.mjs';
import { locals, read } from './gdscript.mjs';
import { hits } from './manual.mjs';

const BINARY = ['+', '-', '*', '/', '%', '**', '==', '!=', '<', '>', '<=', '>=', 'and', 'or', 'not', 'in', 'is', '&', '|', '^', '<<', '>>', '&&', '||'];

export class Code {
  constructor(project, book) {
    Object.assign(this, { project, book, scripts: new Map(), classes: new Map(), loads: new Map(), homes: new Map(), known: new Map() });
    this.files = walk(project);
    for (const file of this.files.filter((f) => f.endsWith('.gd'))) {
      const script = read(readFileSync(join(project, file), 'utf8'));
      this.scripts.set(file, script);
      this.#home(script.top, file);
      if (script.top.name) this.classes.set(script.top.name, script.top);
    }
    const part = /^\[autoload\]\s*$([\s\S]*?)(?=^\[|(?![\s\S]))/m.exec(readFileSync(join(project, 'project.godot'), 'utf8'))?.[1] ?? '';
    for (const [, name, path] of part.matchAll(/^(\w+)="\*?res:\/\/(.*)"$/gm)) this.loads.set(name, path);
  }

  #home(cls, file) { this.homes.set(cls, file); for (const c of cls.inner) this.#home(c, file); }

  /** The class of a script file, or of the script on the first node of a scene. */
  fileClass(path, from = '') {
    let file = path.replace(/^res:\/+/, '');
    if (!path.startsWith('res://') && from) file = posix.join(posix.dirname(from), path);
    if (this.scripts.has(file)) return this.scripts.get(file).top;
    if (!file.endsWith('.tscn') || !this.files.includes(file)) return null;
    const text = readFileSync(join(this.project, file), 'utf8');
    const root = /^\[node [^\]]*?\](?:\n(?!\[).*)*/m.exec(text)?.[0] ?? '';
    const id = /^script = ExtResource\("([^"]+)"\)/m.exec(root)?.[1] ?? /instance=ExtResource\("([^"]+)"\)/.exec(root)?.[1];
    const own = id && [...text.matchAll(/^\[ext_resource [^\n]*\]/gm)].map((m) => m[0]).find((l) => l.includes(` id="${id}"`));
    const next = own && /path="([^"]+)"/.exec(own)?.[1];
    return next && next !== path ? this.fileClass(next) : null;
  }

  /** What a class extends: { cls } or { native } or null. */
  up(cls) {
    if (this.known.has(cls)) return this.known.get(cls);
    this.known.set(cls, null);                                       // a circle ends here
    const [, path, rest] = /^(?:["'](.*?)["'])?\.?([\w.]*)$/.exec(cls.up) ?? [];
    let got = path ? { cls: this.fileClass(path, this.homes.get(cls)) } : null;
    if (got && !got.cls) got = null;
    for (const name of (rest || (path ? '' : 'RefCounted')).split('.').filter(Boolean)) got = got?.cls ? this.#named(got.cls.inner.find((c) => c.name === name)) : got ? null : this.named(name, cls.outer ?? cls);
    this.known.set(cls, got);
    return got;
  }

  #named(cls) { return cls ? { cls } : null; }

  /** The class and all above it, and the class of Godot at the end. */
  line(cls) {
    const all = [];
    let native = '';
    for (let c = cls; c && !all.includes(c);) {
      all.push(c);
      const up = this.up(c);
      native = up?.native ?? '';
      c = up?.cls;
    }
    return { all, native };
  }

  own(cls, name) { return cls.members.find((m) => m.name === name || (m.kind === 'enum' && !m.name && m.values.includes(name))); }

  /** A member by its name, through what a class inherits. */
  member(type, name) {
    if (!type) return null;
    if (type.values) return type.values.values.includes(name) ? { cls: type.of, member: type.values } : { native: 'Dictionary' };
    if (type.cls) {
      const { all, native } = this.line(type.cls);
      for (const cls of all) {
        const member = this.own(cls, name);
        if (member) return { cls, member };
        const inner = cls.inner.find((c) => c.name === name);
        if (inner) return { cls: inner };
      }
      return native ? this.member({ native }, name) : null;
    }
    if (!type.native || !this.book) return null;
    const got = hits(this.book, type.native, name);
    return got ? { native: got.from, about: got.all[0] } : null;
  }

  /** A class by its name, seen from inside a class. */
  named(name, cls) {
    for (let c = cls; c; c = c.outer) {
      const inner = c.name === name && c.outer ? c : c.inner.find((o) => o.name === name);
      if (inner) return { cls: inner };
    }
    if (this.classes.has(name)) return { cls: this.classes.get(name) };
    return this.book?.classes[name] || /^(int|float|bool|void)$/.test(name) ? { native: name } : null;
  }

  /** A written type as a type. */
  typed(script, range, cls) {
    if (!range) return null;
    const words = script.tokens.slice(...range).map((t) => t.v);
    if (['Array', 'Dictionary'].includes(words[0]) && words[1] === '[') {
      const from = words[0] === 'Array' ? 2 : words.indexOf(',') + 1;
      return { list: this.typed(script, [range[0] + from, range[1] - 1], cls), native: words[0] };
    }
    let got = null;
    for (const name of words.filter((w) => w !== '.')) got = got ? (got.cls ? this.member(got, name) : null) : this.member({ cls }, name)?.member ? this.#constant(cls, name) : this.named(name, cls);
    return got?.member?.kind === 'enum' ? { native: 'int' } : got?.cls && !got.member ? { cls: got.cls } : got?.native && !got.about ? got : null;
  }

  /** const Hero = preload("hero.gd") used as a type. */
  #constant(cls, name) {
    const got = this.member({ cls }, name);
    return got.member.kind === 'const' ? this.#value(got) : got;
  }

  /** The type of a member when it is read. */
  #value({ cls, member, native, about }) {
    if (native !== undefined) return about?.type ? this.named(about.type.split('.')[0].replace(/\[\]$/, ''), null) ?? null : null;
    if (!member) return { cls };
    if (member.kind === 'enum') return member.name ? { values: member, of: cls } : { native: 'int' };
    if (member.kind === 'func') return { native: 'Callable' };
    if (member.kind === 'signal') return { native: 'Signal' };
    const script = this.scripts.get(this.homes.get(cls));
    if (member.type) return this.typed(script, member.type, cls);
    return member.init ? this.#guarded(member, () => this.worth(script, member.init, { file: this.homes.get(cls), cls, member })) : null;
  }

  #guarded(key, work) {
    if (this.busy?.has(key)) return null;                            // var a := b, var b := a
    (this.busy ??= new Set()).add(key);
    try { return work(); } finally { this.busy.delete(key); }
  }

  /** The type of an expression, [from, to]. */
  worth(script, [from, to], where) {
    const all = script.tokens;
    if (all[from]?.v === 'await') from++;
    if (from >= to) return null;
    const deep = all[from].deep;
    let end = to;
    for (let i = from; i < to; i++) {
      if (all[i].deep !== deep) continue;
      if (all[i].v === 'as') return this.typed(script, [i + 1, to], where.cls);
      if (all[i].v === 'if' && i > from) { end = i; break; }
      if (all[i].t === 'op' ? BINARY.includes(all[i].v) : BINARY.includes(all[i].v)) return null;
    }
    return this.before(script, end, where);
  }

  /** The type of the expression that ends just before token i. */
  before(script, i, where) {
    const all = script.tokens, t = all[i - 1];
    if (!t) return null;
    if (t.t === 'node') return { native: 'Node' };
    if (t.t === 'str') return { native: t.v[0] === '&' ? 'StringName' : t.v[0] === '^' ? 'NodePath' : 'String' };
    if (t.t === 'id') return this.#read(all[i - 2]?.v === '.' ? this.member(this.before(script, i - 2, where), t.v) : this.#seen(script, i - 1, where));
    if (t.v === '}') return { native: 'Dictionary' };
    if (t.v !== ')' && t.v !== ']') return null;
    let open = i - 2;
    while (open >= 0 && !(all[open].deep === t.deep && '(['.includes(all[open].v))) open--;
    const name = all[open - 1];
    const operand = name && (name.t === 'id' || name.v === ')' || name.v === ']') && name.line === all[open].line && !BINARY.includes(name.v) && !['return', 'if', 'elif', 'while', 'await', 'match', 'else'].includes(name.v);
    if (t.v === ']') return operand ? this.before(script, open, where)?.list ?? null : { native: 'Array' };
    if (!operand) return this.worth(script, [open + 1, i - 1], where);
    if (name.t !== 'id') return null;
    const dot = all[open - 2]?.v === '.';
    if (name.v === 'new' && !dot) return { cls: where.cls };
    if (name.v === 'new') return this.before(script, open - 2, where);
    if (!dot && ['preload', 'load'].includes(name.v) && all[open + 1].s) return this.#named(this.fileClass(all[open + 1].s, where.file));
    const got = dot ? this.member(this.before(script, open - 2, where), name.v) : this.#seen(script, open - 1, where);
    if (got?.member?.kind === 'func') return this.typed(this.scripts.get(this.homes.get(got.cls)), got.member.type, got.cls);
    if (got?.about?.type) return this.named(got.about.type, null);
    return got?.native && !got.about ? got : null;                    // Vector2(1, 2)
  }

  #read(got) {
    if (!got) return null;
    if (got.local) {
      const { local, script, where } = got;
      if (local.type) return this.typed(script, local.type, where.cls);
      if (local.init) return this.#guarded(local, () => this.worth(script, local.init, where));
      return local.each ? this.#guarded(local, () => this.worth(script, local.each, where))?.list ?? null : null;
    }
    if (got.load) return this.#named(this.fileClass(`res://${this.loads.get(got.load)}`));
    return got.about || got.member ? this.#value(got) : got.cls ? { cls: got.cls } : got.native && !got.about ? got : null;
  }

  /** Whose a name without a dot before it is, seen from its place. */
  #seen(script, i, where) {
    const name = script.tokens[i].v;
    if (name === 'self') return { cls: where.cls };
    if (name === 'super') return this.up(where.cls);
    const local = where.member && this.#locals(script, where.member).filter((l) => l.name === name && l.from <= i && i < l.to).at(-1);
    if (local) return { local, script, where, file: where.file };
    for (let c = where.cls; c; c = c.outer) { const got = this.member({ cls: c }, name); if (got) return got; }
    if (this.loads.has(name)) return { load: name };
    return this.named(name, where.cls) ?? (this.book && ['@GDScript', '@GlobalScope'].map((g) => hits(this.book, g, name)).filter(Boolean).map((h) => ({ native: h.from, about: h.all[0] }))[0]) ?? null;
  }

  #locals(script, member) { return (member.locals ??= locals(script, member)); }
  localsOf(file, member) { return this.#locals(this.scripts.get(file), member); }

  /** In which class and member token i lies. */
  where(file, i) {
    let cls = this.scripts.get(file).top;
    for (let next = cls; next; next = cls.inner.find((c) => c.from <= i && i < c.to)) cls = next;
    return { file, cls, member: cls.members.find((m) => m.from <= i && i < m.to) };
  }

  whose(file, i) {
    const script = this.scripts.get(file), all = script.tokens, where = this.where(file, i);
    const { cls, member } = where;
    if (cls.tok === i) return { cls };
    if (member?.tok === i) return { cls, member };
    if (member?.kind === 'enum') return all[i - 1].v === ',' || all[i - 1].v === '{' ? { cls, member } : this.#seen(script, i, where);
    if (all[i - 1]?.v === '.') {
      const type = this.before(script, i - 1, where);
      return this.member(type, all[i].v) ?? (type?.native === 'Dictionary' ? { key: true } : null);
    }
    if (all[i].v === '_') return { key: true };
    if (all[i + 1]?.v === '=' && ['{', ','].includes(all[i - 1]?.v) && !(member?.params ?? []).some((p) => p.tok === i)) return { key: true };      // {speed = 3}
    return this.#seen(script, i, where);
  }

  kin(cls, name) {
    const has = (c) => this.own(c, name);
    const first = (c) => this.line(c).all.filter(has).at(-1);
    const root = first(cls);
    return [...this.homes.keys()].filter((c) => has(c) && first(c) === root);
  }
}

// A small reader of GDScript, for outline, uses and rename. Godot's own language server would need the whole editor; this reads 80,000 lines in about two seconds.
//   tokens(text)       [{ t, v, at, line, ind, deep, first, s? }]    t: id num str node note op; s: what is in a string;
//                      first: begins a line of code; ind: how far that line is indented; deep: how many brackets are open
//   read(text)         { text, tokens, top }                         tokens without comments
//     a class:         { name, up, says, line, tok, members, inner, outer, from, to }        up: 'Node2D', '"res://a.gd"' or ''
//     a member:        { kind, name, line, tok, sig, says, type, init, params, values, static, from, to }     from, to: its tokens
//   locals(script, member)   [{ name, tok, from, to, type, init }]    parameters, var, for, lambda: from the declaration to the end of the block
// Types are lists of tokens as [from, to]; what is not said is null.

const OPS = ['>>=', '<<=', '**=', '...', '->', ':=', '==', '!=', '<=', '>=', '&&', '||', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=', '**', '<<', '>>', '..'];
const STRING = /[rR&^]?("""|'''|"|')/y;
const NODE = /(?:\$(?:"[^"\n]*"|'[^'\n]*'|%?[\p{L}_][\p{L}\p{N}_]*|\.\.?)|%(?:"[^"\n]*"|[\p{L}_][\p{L}\p{N}_]*))(?:\/(?:"[^"\n]*"|%?[\p{L}_][\p{L}\p{N}_]*|\.\.))*/uy;
const ID = /[\p{L}_][\p{L}\p{N}_]*/uy;
const NUM = /0[xX][\da-fA-F_]+|0[bB][01_]+|(?:\d[\d_]*(?:\.(?!\.)[\d_]*)?|\.\d[\d_]*)(?:[eE][+-]?\d+)?/y;
const SPACE = /[ \t]*/y;
const NOTE = /[^\r\n]*/y;
const OPERATORS = ['if', 'elif', 'else', 'and', 'or', 'not', 'in', 'is', 'as', 'return', 'while', 'match', 'await', 'when'];

const at = (shape, text, i) => { shape.lastIndex = i; return shape.exec(text)?.[0] ?? ''; };

export function tokens(text) {
  const out = [];
  let i = 0, line = 1, deep = 0, ind = 0, fresh = true, goesOn = false;
  const push = (t, v, more) => {
    out.push({ t, v, at: i, line, ind, deep, first: fresh, ...more });
    fresh = false;
    for (let n = 0; n < v.length; n++) if (v[n] === '\n') line++;
    i += v.length;
  };
  while (i < text.length) {
    const c = text[i];
    if (c === '\n') {
      i++; line++;
      const space = at(SPACE, text, i);
      if (!goesOn) { ind = [...space].reduce((n, s) => (s === '\t' ? n + 4 : n + 1), 0); fresh = true; }
      goesOn = false;
      i += space.length;
    } else if (c === '\\') { goesOn = true; i++; } else if (/\s/.test(c)) i++;
    else if (c === '#') { const before = fresh; push('note', at(NOTE, text, i)); fresh = before; }
    else if (at(STRING, text, i)) {
      const mark = at(STRING, text, i).replace(/^[rR&^]/, ''), start = i + at(STRING, text, i).length;
      let end = start;
      while (end < text.length && !text.startsWith(mark, end)) end += text[end] === '\\' ? 2 : 1;
      push('str', text.slice(i, end + mark.length), { s: text.slice(start, end) });
    } else {
      const last = out.at(-1);
      const value = last && (last.t === 'num' || last.t === 'str' || last.t === 'node' || (last.t === 'id' && !OPERATORS.includes(last.v)) || [')', ']', '}'].includes(last.v));
      const node = c === '$' || (c === '%' && !value) ? at(NODE, text, i) : '';
      const number = !(last?.v === '.' && last.at === i - 1) && !(c === '.' && value) ? at(NUM, text, i) : '';
      if (node) push('node', node);
      else if (number) push('num', number);
      else if (at(ID, text, i)) push('id', at(ID, text, i));
      else {
        const op = OPS.find((o) => text.startsWith(o, i)) ?? c;
        if (')]}'.includes(op)) deep = Math.max(0, deep - 1);
        push('op', op);
        if ('([{'.includes(op)) deep++;
      }
    }
  }
  return out;
}

/** The first token after i that begins a line of code which is not deeper than `ind`, in the same bracket or further out. */
function blockEnd(all, i, ind, deep = 0) {
  let n = i + 1;
  while (n < all.length && !(all[n].first && (all[n].deep < deep || (all[n].deep === deep && all[n].ind <= ind))) && all[n].deep >= deep) n++;           // a closing bracket is as deep as its opening one
  return n;
}

const lineEnd = (all, i, deep = 0) => { let n = i + 1; while (n < all.length && !(all[n].first && all[n].deep <= deep)) n++; return n; };
const closing = (all, open) => { let n = open + 1; while (n < all.length && !(all[n].deep === all[open].deep && ')]}'.includes(all[n].v))) n++; return n; };

/** The type after a ":" and the value after a "=", from token n on; both as ranges. */
function typeAndValue(all, n, end) {
  const out = { type: null, init: null };
  const deep = all[n]?.deep ?? 0;
  const stop = (i) => i >= end || (all[i].deep === deep && [',', '=', ':', 'in'].includes(all[i].v)) || all[i].deep < deep;
  if (n < end && all[n].v === ':') { let i = n + 1; while (!stop(i)) i++; if (i > n + 1) out.type = [n + 1, i]; n = i; }
  if (n < end && ['=', ':='].includes(all[n].v)) {
    let i = n + 1;
    while (i < end && all[i].deep >= deep && !(all[i].deep === deep && all[i].v === ',')) i++;
    out.init = [n + 1, i];
    n = i;
  }
  return { ...out, next: n };
}

function params(all, open) {
  const close = closing(all, open), out = [];
  for (let i = open + 1; i < close;) {
    if (all[i].v === '...' || all[i].v === ',') { i++; continue; }
    const { type, init, next } = typeAndValue(all, i + 1, close);
    if (all[i].t === 'id') out.push({ name: all[i].v, tok: i, type, init });
    i = Math.max(next, i + 1);
  }
  return { list: out, close };
}

const HEADS = ['class_name', 'extends', 'signal', 'enum', 'const', 'var', 'func', 'class', 'static'];

/** The words of a declaration as one line; a long value is cut. */
function said(text, all, from, to) {
  const raw = text.slice(all[from].at, all[to - 1].at + all[to - 1].v.length).replace(/\s*\n\s*/g, ' ');
  return raw.length <= 160 && !raw.includes('#') ? raw : `${raw.slice(0, 120)}...`;
}

export function read(text) {
  const every = tokens(text);
  const all = every.filter((t) => t.t !== 'note');
  const notes = (fits) => new Map(every.filter((t) => t.t === 'note' && fits(t)).map((t) => [t.line, t.v.replace(/^#+ ?/, '').trim()]));
  const docs = notes((t) => t.first && t.v.startsWith('##')), beside = notes((t) => !t.first);
  const says = (line) => { let first = ''; for (let l = line - 1; docs.has(l); l--) first = docs.get(l) || first; return first || (beside.get(line) ?? ''); };
  const top = { name: '', up: '', says: '', line: 1, tok: -1, members: [], inner: [], outer: null, from: 0, to: all.length };

  function klass(cls, from, to, ind) {
    for (let i = from; i < to;) {
      if (!(all[i].first || i === from) || (ind !== null && all[i].ind < ind)) { i++; continue; }
      let n = i, fixed = false;
      while (n < to && all[n].v === '@') { n += 2; if (all[n]?.v === '(' && all[n].line === all[n - 1].line) n = closing(all, n) + 1; }
      if (all[n]?.v === 'static') { fixed = true; n++; }
      const head = all[n]?.v, name = all[n + 1];
      if (n >= to || !HEADS.includes(head)) { i = Math.max(lineEnd(all, i), i + 1); continue; }
      if (head === 'class_name') {
        Object.assign(cls, { name: name.v, line: name.line, tok: n + 1, says: docs.get(name.line + 1) ?? says(all[i].line) });
        i = n + 2;
        if (all[i]?.v === 'extends') from = i;                       // both on one line
        continue;
      }
      if (head === 'extends') {
        const end = lineEnd(all, n);
        cls.up = all.slice(n + 1, end).map((t) => t.v).join('');
        cls.says = docs.get(all[n].line + 1) ?? cls.says;
        i = end;
        continue;
      }
      const end = blockEnd(all, n, all[i].ind);
      if (head === 'class') {
        const one = { name: name.v, up: '', says: says(all[i].line), line: name.line, tok: n + 1, members: [], inner: [], outer: cls, from: n, to: end };
        let b = n + 2;
        if (all[b]?.v === 'extends') { const f = b + 1; while (all[b] && all[b].v !== ':') b++; one.up = all.slice(f, b).map((t) => t.v).join(''); }
        cls.inner.push(one);
        klass(one, b + 1, end, null);
        i = end;
        continue;
      }
      const one = { kind: head, name: name?.t === 'id' ? name.v : '', line: (name ?? all[n]).line, tok: n + 1, says: says(all[i].line), static: fixed, type: null, init: null, params: [], values: [], from: i, to: end };
      let stop = n + 2;                                              // where its own words end; what follows is the body
      if (head === 'func' || head === 'signal') {
        if (all[stop]?.v === '(' && stop < end) { const p = params(all, stop); one.params = p.list; stop = p.close + 1; }
        if (all[stop]?.v === '->') { const f = stop + 1; stop = f; while (stop < end && all[stop].v !== ':' && !all[stop].first) stop++; one.type = [f, stop]; }
      } else if (head === 'enum') {
        const open = one.name ? n + 2 : n + 1, close = closing(all, open);
        one.values = all.slice(open + 1, close).filter((t, k, some) => t.t === 'id' && (k === 0 || some[k - 1].v === ',')).map((t) => t.v);
        one.sig = `enum ${one.name ? `${one.name} ` : ''}{${all.slice(open + 1, close).map((t) => (t.v === ',' ? ', ' : t.v === '=' ? ' = ' : t.v)).join('').replace(/, $/, '')}}`;
      } else {
        const { type, init, next } = typeAndValue(all, stop, end);
        Object.assign(one, { type, init });
        stop = init ? Math.min(init[1], next) : next;
        if (init) { let e = init[0]; while (e < end && !(all[e].first && all[e].deep === 0) && !(all[e].deep === 0 && all[e].v === ':')) e++; one.init = [init[0], e]; stop = e; }
      }
      one.body = stop;
      const value = one.init && all[one.init[0]], block = value && '[{'.includes(value.v) && all[one.init[1] - 1].line > value.line;       // a table over many lines
      one.sig ??= block ? `${said(text, all, i, one.init[0])} ${value.v}...${value.v === '[' ? ']' : '}'}` : said(text, all, i, stop);
      cls.members.push(one);
      i = end;
    }
  }
  klass(top, 0, all.length, 0);
  return { text, tokens: all, top };
}

export function locals(script, member) {
  const all = script.tokens, out = [];
  for (const p of member.params) out.push({ ...p, from: p.tok, to: member.to });
  for (let i = member.body ?? member.from; i < member.to; i++) {
    const t = all[i], before = all[i - 1]?.v;
    if (t.t !== 'id' || before === '.') continue;
    const line = (() => { let n = i; while (n > member.from && !(all[n].first && all[n].deep <= t.deep)) n--; return n; })();     // where its line of code begins
    if ((t.v === 'var' || t.v === 'const') && all[i + 1]?.t === 'id') {
      const { type, init } = typeAndValue(all, i + 2, lineEnd(all, i, t.deep));
      const bound = (all[i + 2]?.v === ':' && all[i + 3]?.first) || !(line === i || [':', ';'].includes(before));       // in a pattern of match
      out.push({ name: all[i + 1].v, tok: i + 1, from: i + 1, to: Math.min(member.to, blockEnd(all, i, all[line].ind - (bound || line === i && isPattern(all, i) ? 0 : 1), all[line].deep)), type, init });
    } else if (t.v === 'for' && all[i + 1]?.t === 'id') {
      let n = i + 2;
      const { type } = typeAndValue(all, n, member.to);
      while (n < member.to && all[n].v !== 'in') n++;
      const f = ++n;
      while (n < member.to && !(all[n].v === ':' && all[n].deep === t.deep)) n++;
      out.push({ name: all[i + 1].v, tok: i + 1, from: i + 1, to: Math.min(member.to, blockEnd(all, i, all[line].ind, all[line].deep)), type, init: null, each: [f, n] });
    } else if ((t.v === 'func' || (t.v === 'set' && t.first && member.kind === 'var')) && i > member.from) {
      let n = i + 1;
      if (all[n]?.t === 'id') n++;
      if (all[n]?.v !== '(') continue;
      const p = params(all, n);
      let end = blockEnd(all, p.close, all[line].ind, Math.max(t.deep, all[line].deep));
      if (!all[p.close + 1]?.first && t.deep > 0) for (let e = p.close + 1; e < end; e++) if (all[e].deep === t.deep && all[e].v === ',' && all[e].line === all[p.close].line) { end = e; break; }
      for (const one of p.list) out.push({ ...one, from: one.tok, to: Math.min(member.to, end) });
    }
  }
  return out.sort((a, b) => a.tok - b.tok);
}

/** `var x: do_it()` is a pattern of match; `var x: int` is not. */
function isPattern(all, i) {
  if (all[i + 2]?.v !== ':' || all[i].v !== 'var') return false;
  let n = i - 1;
  while (n > 0 && !(all[n].first && all[n].ind < all[i].ind)) n--;
  return all[n]?.v === 'match';
}

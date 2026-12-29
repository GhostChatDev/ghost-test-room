// The arguments of an op: written once as {key: {type, says, required?, one_of?, items?, min?, max?}}, used three ways.
//   understand(spec, given)   checks and returns the arguments, or throws a Misread with the nearest right name
//   fromWord(rule, word)      a word typed in a shell, turned into the right type
//   schemaOf(rule)            the JSON Schema for tools/list
// Types: string, integer, number, boolean, array (say what is in it: items), object, any.
import { Misread, meant } from './words.mjs';

export const TYPES = ['string', 'integer', 'number', 'boolean', 'array', 'object', 'any'];
const YES = ['true', 'yes', 'on', '1'];
const NO = ['false', 'no', 'off', '0'];

const typeOf = (v) => (v === null ? 'null' : Array.isArray(v) ? 'array' : Number.isInteger(v) ? 'integer' : typeof v);
const fits = (type, v) => type === 'any' || typeOf(v) === type || (type === 'number' && typeOf(v) === 'integer');
const short = (v) => { const s = JSON.stringify(v) ?? String(v); return s.length > 60 ? s.slice(0, 57) + '...' : s; };

function json(word) {
  try { return JSON.parse(word); } catch { return undefined; }
}

/** Gives back undefined when the word can not be that type. */
export function fromWord(rule, word) {
  switch (rule.type) {
    case 'string': return word;
    case 'integer': return /^\s*[+-]?\d+\s*$/.test(word) ? Number(word) : undefined;
    case 'number': return word.trim() !== '' && Number.isFinite(Number(word)) ? Number(word) : undefined;
    case 'boolean': return YES.includes(word.toLowerCase()) ? true : NO.includes(word.toLowerCase()) ? false : undefined;
    case 'array': {
      const list = word.trim().startsWith('[') ? json(word) : word.split(',').map((w) => fromWord({ type: rule.items ?? 'string' }, w.trim()));
      return Array.isArray(list) && !list.includes(undefined) ? list : undefined;
    }
    case 'object': { const v = json(word); return typeOf(v) === 'object' ? v : undefined; }
    default: { const v = json(word); return v === undefined || (typeof v === 'number' && String(v) !== word) ? word : v; }      // 1.0 may be a version
  }
}

function one(key, rule, value) {
  let v = value;
  if (!fits(rule.type, v)) {
    if (typeof v === 'string') v = fromWord(rule, v);                       // many clients send everything as text
    else if (rule.type === 'string' && ['number', 'boolean'].includes(typeof v)) v = String(v);
    else if (rule.type === 'array' && fits(rule.items ?? 'string', v)) v = [v];
    else v = undefined;
  }
  if (v === undefined) throw new Misread(`"${key}" must be ${rule.type === 'any' ? 'a value' : `of type ${rule.type}`}, not ${short(value)}.`);
  if (rule.type === 'array' && rule.items) {
    const bad = v.findIndex((item) => !fits(rule.items, item));
    if (bad >= 0) throw new Misread(`"${key}" is a list of type ${rule.items}; number ${bad + 1} is ${short(v[bad])}.`);
  }
  if (rule.one_of && !rule.one_of.includes(v)) throw new Misread(`"${key}" can not be ${short(v)}.${meant(String(v), rule.one_of.map(String))} It is one of: ${rule.one_of.join(', ')}.`);
  if (rule.min !== undefined && v < rule.min) throw new Misread(`"${key}" must be at least ${rule.min}, not ${v}.`);
  if (rule.max !== undefined && v > rule.max) throw new Misread(`"${key}" must be at most ${rule.max}, not ${v}.`);
  return v;
}

export function understand(spec, given) {
  const out = {};
  for (const [key, value] of Object.entries(given)) {
    if (value === undefined || value === null) continue;
    if (!Object.hasOwn(spec, key)) {
      const keys = Object.keys(spec);
      throw new Misread(`there is no key "${key}".${meant(key, keys)} ${keys.length ? `Keys: ${keys.join(', ')}.` : 'It takes none.'}`);
    }
    out[key] = one(key, spec[key], value);
  }
  const missing = Object.keys(spec).filter((key) => spec[key].required && out[key] === undefined);
  if (missing.length) throw new Misread(`${missing.map((k) => `"${k}" (${spec[k].says})`).join(' and ')} is missing.`);
  return out;
}

export function schemaOf(rule) {
  if (rule.type === 'any') return { description: 'any JSON value' };
  const out = { type: rule.type };
  if (rule.type === 'array') out.items = rule.items === 'any' ? {} : { type: rule.items };
  if (rule.one_of) out.enum = rule.one_of;
  return out;
}

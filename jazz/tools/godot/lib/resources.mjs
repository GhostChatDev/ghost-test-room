// The few pages that an app can show or load by itself: the chapters of the handbook, and the parts of one chapter.
//   PAGES, TEMPLATES     for resources/list and resources/templates/list
//   readPage(uri)        the text, or null when there is no such page
import { chapters, lineOf } from './handbook.mjs';
import { findProject, findStudio } from './find.mjs';

const ROOT = 'studio://handbook';
export const PAGES = [{ uri: ROOT, name: 'handbook', title: 'Handbook: the chapters', description: 'Every chapter of the handbook with its size. Its parts: studio://handbook/36', mimeType: 'text/markdown' }];
export const TEMPLATES = [{ uriTemplate: `${ROOT}/{chapter}`, name: 'chapter', title: 'Handbook: the parts of a chapter', description: 'Sections of one chapter with lines and sizes; chapter is a number from 00 on', mimeType: 'text/markdown' }];

export function readPage(uri) {
  const m = /^studio:\/\/handbook(?:\/(\d\d))?$/.exec(uri ?? '');
  if (!m) return null;
  let project = '';
  try { project = findProject(); } catch { /* the studio itself is no game */ }
  const studio = findStudio(project);
  if (!studio) return null;
  const all = chapters(studio);
  if (!m[1]) return `${all.map((c) => `${c.no} | ${c.title} | ${c.tokens} tokens`).join('\n')}\n\nRead only sections: tool handbook, op read, what="36 §2".`;
  const chapter = all.find((c) => c.no === m[1]);
  return chapter ? `${chapter.no} ${chapter.title} (${chapter.file})\n${chapter.sections.map((s) => lineOf(chapter, s)).join('\n')}` : null;
}

// What the web page shows, as HTML text, from what ocnus prints with --json:
// the questions that wait on the human in every space, from
// `ocnus task asks --all --json`, and the cards' titles, from
// `ocnus task ls --all --json`. app.js reads them from the server and puts
// this text in the page. It imports nothing, so node runs it in the tests
// (test/web.sh), as a browser does.
//
// Like the Needs you mod, it holds no rules about questions: which questions
// wait, their kinds and their options come from ocnus. The one thing it
// orders is the merges, which come after the rest, and it lists every
// space's questions in one list, oldest first, each with its space.

// How often app.js reads the questions again, so that one asked or answered
// anywhere shows within 10 seconds, and the cards' titles.
export const ASKS_MS = 5000;
export const CARDS_MS = 60000;

// The word each kind of question shows with, as in the Needs you mod.
const WORDS = new Map([["permission", "Permission"], ["approval", "Approve?"], ["choice", "Asking"], ["merge", "Merge?"]]);

// Text made safe to put in HTML, as text or in an attribute's quotes.
export function escape(value) {
  return String(value ?? "").replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}

// How long a question has waited, from its seconds: in whole minutes, then
// whole hours, then whole days, as the Needs you mod says it.
export function waited(seconds) {
  const s = Math.max(0, Math.floor(Number(seconds) || 0));
  if (s < 60) return "<1m";
  if (s < 3600) return `${Math.floor(s / 60)}m`;
  if (s < 86400) return `${Math.floor(s / 3600)}h`;
  return `${Math.floor(s / 86400)}d`;
}

// The spaces `task asks --all --json` or `task ls --all --json` gives, or none.
const spacesOf = (all) => (Array.isArray(all?.spaces) ? all.spaces.filter((p) => p && typeof p === "object") : []);

// Every space's questions, in one list, each with its space.
export function questionsOf(asks) {
  return spacesOf(asks).flatMap((p) =>
    (Array.isArray(p.questions) ? p.questions : [])
      .filter((q) => q && typeof q === "object")
      .map((q) => ({ ...q, space: String(q.space ?? p.space ?? "") })));
}

// The spaces whose questions could not be listed, each {space, error}.
export function failedOf(asks) {
  return spacesOf(asks).filter((p) => p.error).map((p) => ({ space: String(p.space ?? ""), error: String(p.error) }));
}

// Most urgent first: every question but the merges, then the merges, each
// group oldest first, and questions that waited as long in the order ocnus
// gives them.
export function ordered(questions) {
  const oldest = (list) => list
    .map((q, i) => [q, i])
    .sort(([a, i], [b, j]) => (Number(b.seconds) || 0) - (Number(a.seconds) || 0) || i - j)
    .map(([q]) => q);
  return [...oldest(questions.filter((q) => q.kind !== "merge")), ...oldest(questions.filter((q) => q.kind === "merge"))];
}

// Each card's title, by "<space>/<card ID>", the ID in capitals, from what
// `task ls --all --json` gives.
export function titlesOf(cards) {
  const titles = new Map();
  for (const p of spacesOf(cards)) {
    for (const status of Array.isArray(p.statuses) ? p.statuses : []) {
      for (const c of Array.isArray(status?.cards) ? status.cards : []) {
        if (c?.id && typeof c.title === "string") titles.set(`${c.space ?? p.space}/${String(c.id).toUpperCase()}`, c.title);
      }
    }
  }
  return titles;
}

const titleOf = (titles, q) => titles?.get(`${q.space}/${String(q.card ?? "").toUpperCase()}`) ?? null;

// The heading: how many questions wait, in every space.
export function heading(asks) {
  const n = questionsOf(asks).length;
  if (!n) return "Nothing needs you";
  return n === 1 ? "1 question waits on you" : `${n} questions wait on you`;
}

// One question: its space, its card's ID and title, its kind, its step, how
// long it has waited, its text, its summary when it has one, and its options,
// as text: this page answers nothing.
export function entry(q, title) {
  const kind = WORDS.has(q.kind) ? q.kind : "other";
  const options = (Array.isArray(q.options) ? q.options : []).filter((o) => typeof o === "string");
  return [
    `<article class="ask ${kind}">`,
    `<p class="where"><span class="space">${escape(q.space)}</span> <span class="card">${escape(q.card)}</span>`,
    title ? ` <span class="title">${escape(title)}</span>` : "",
    "</p>",
    `<p class="meta"><span class="kind">${escape(WORDS.get(q.kind) ?? q.kind)}</span>`,
    q.step ? ` <span class="step">${escape(q.step)}</span>` : "",
    ` <span class="waited">waited ${escape(waited(q.seconds))}</span></p>`,
    `<p class="text">${escape(q.text)}</p>`,
    q.summary ? `<p class="summary">${escape(q.summary)}</p>` : "",
    options.length ? `<ul class="options">${options.map((o) => `<li>${escape(o)}</li>`).join("")}</ul>` : "",
    "</article>",
  ].join("");
}

// The whole list: each space that could not be listed, with what ocnus said
// for it, then every question, most urgent first, or one line when nothing
// waits.
export function list(asks, titles) {
  const failed = failedOf(asks).map((p) =>
    `<p class="error"><span class="space">${escape(p.space)}</span> ${escape(p.error)}</p>`);
  const entries = ordered(questionsOf(asks)).map((q) => entry(q, titleOf(titles, q)));
  if (!failed.length && !entries.length) return '<p class="nothing">Nothing needs you.</p>';
  return [...failed, ...entries].join("\n");
}

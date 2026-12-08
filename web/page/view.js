// What the web page shows, as HTML text, from what ocnus prints with --json:
// the questions that wait on the human in every space, from
// `ocnus task asks --all --json`, and the cards' titles, from
// `ocnus task ls --all --json`, with what answers each question. app.js reads
// them from the server, puts this text in the page and sends the answers. It
// imports nothing, so node runs it in the tests (test/web.sh), as a browser
// does.
//
// Like the Needs you mod, it holds no rules about questions: which questions
// wait, their kinds, their options and whether they take the human's own
// words come from ocnus. The one thing it orders is the merges, which come
// after the rest, and it lists every space's questions in one list, oldest
// first, each with its space.

// How often app.js reads the questions again, so that one asked or answered
// anywhere shows within 10 seconds, and the cards' titles.
export const ASKS_MS = 5000;
export const CARDS_MS = 60000;

// The word each kind of question shows with, as in the Needs you mod.
const WORDS = new Map([["permission", "Permission"], ["approval", "Approve?"], ["choice", "Asking"], ["merge", "Merge?"]]);
// The answers the page sends only once the human has confirmed what each
// covers, as the server takes them only with "confirmed": true (server.mjs),
// with what their buttons read: a merge, which merges each of the card's
// open pull requests, and a permission prompt's allow from now on, which adds
// the rules its suggestions name. Both are hard to take back.
export const CONFIRM = new Map([["merge", "Merge"], ["allow from now on", "Allow from now on"]]);
// What a permission prompt's options read on their buttons, as in the Needs
// you mod. Any other option of its has no button.
const PERMISSION = new Map([["allow", "Yes"], ["refuse", "No"]]);
// An agent's own last option that only asks for the human's own words, as
// the Needs you mod has it: the box for them takes its place.
const SOMETHING_ELSE = "something else";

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

// A question's key, "<space>/<card>/<question's id>", by which app.js keeps
// what became of its answer.
export const keyOf = (q) => `${q.space}/${q.card}/${q.id}`;

// The keys, of those given, whose question ocnus no longer lists: each of a
// space whose questions it read, and not among them. A space it could not
// list this time keeps its keys, since its questions may still wait, as the
// Needs you mod keeps them. A key's space is what comes before its first
// slash, which no space's name has.
export function gone(asks, keys) {
  const listed = new Set(questionsOf(asks).map(keyOf));
  const unread = new Set(failedOf(asks).map((p) => p.space));
  return [...keys].filter((k) => !listed.has(k) && !unread.has(k.slice(0, k.indexOf("/"))));
}

// The strings of a list ocnus gives, or none.
const stringsOf = (list) => (Array.isArray(list) ? list.filter((o) => typeof o === "string") : []);

// A question's options, as ocnus gives them.
const optionsOf = (q) => stringsOf(q.options);

// What an answer of CONFIRM covers, which its confirm names, as ocnus gives
// it: a merge's open pull requests, from its pulls, and the rules allowing a
// permission prompt from now on would add, from its rules. Empty when ocnus
// gave none, and for any other answer.
export function covers(q, option) {
  if (option === "merge" && q.kind === "merge") return stringsOf(q.pulls);
  if (option === "allow from now on" && q.kind === "permission") return stringsOf(q.rules);
  return [];
}

// A pull request by its repo and number, as acme/api#7, as the Needs you mod
// names it, or its link as it is.
export function pullName(url) {
  const m = String(url).match(/^https?:\/\/[^/]+\/(.+?)\/pull\/(\d+)/);
  return m ? `${m[1]}#${m[2]}` : String(url);
}

// How a question is answered on the page, as the Needs you mod answers it:
// {buttons, confirms, rows, words}. An approval's options and a permission
// prompt's allow and refuse are buttons, each [label, option], in ocnus's
// order; a merge's merge and a permission prompt's allow from now on are
// confirms, each [label, option], buttons that open a confirm in place of
// sending, and only when ocnus says what they cover, so that the confirm can
// name it; an agent's own options, and those of any other kind but a merge,
// are rows, without an own last option that reads Something else; and words
// is whether the question takes the human's own words in place of an
// option, as ocnus says in its words. No option of CONFIRM is a button or a
// row.
export function controls(q) {
  const options = optionsOf(q).filter((o) => !CONFIRM.has(o));
  let buttons = [];
  let rows = [];
  if (q.kind === "approval") buttons = options.map((o) => [o.charAt(0).toUpperCase() + o.slice(1), o]);
  else if (q.kind === "permission") buttons = options.filter((o) => PERMISSION.has(o)).map((o) => [PERMISSION.get(o), o]);
  else if (q.kind !== "merge") {
    const last = options[options.length - 1];
    rows = last?.trim().toLowerCase() === SOMETHING_ELSE ? options.slice(0, -1) : options;
  }
  const confirms = optionsOf(q).filter((o) => CONFIRM.has(o) && covers(q, o).length).map((o) => [CONFIRM.get(o), o]);
  return { buttons, confirms, rows, words: q.words === true };
}

// A button that answers a question, or with data-confirm in place of
// data-answer, one that opens the confirm of its option.
const button = (cls, data, option, label, inner) =>
  `<button type="button" class="${cls}" ${data}="${escape(option)}" data-label="${escape(label)}">${inner}</button>`;

// What answers a question: its buttons, then its confirms, the first
// standing out, or its numbered rows, then the box for the human's own words
// where it takes them. A merge shows the options it has no button for as
// text, and an option of CONFIRM that ocnus says nothing about, so that its
// confirm could name nothing, says to answer it at the Mac.
function answers(q) {
  const { buttons, confirms, rows, words } = controls(q);
  const shown = new Set(confirms.map(([, o]) => o));
  const unnamed = optionsOf(q).filter((o) => CONFIRM.has(o) && !shown.has(o));
  const text = q.kind === "merge" ? optionsOf(q).filter((o) => !shown.has(o)) : [];
  const all = [...buttons.map(([label, option]) => ["data-answer", label, option]),
    ...confirms.map(([label, option]) => ["data-confirm", label, option])];
  return [
    all.length ? `<div class="buttons">${all.map(([data, label, option], i) =>
      button(i === 0 ? "answer primary" : "answer", data, option, label, escape(label))).join("")}</div>` : "",
    text.length ? `<ul class="options">${text.map((o) => `<li>${escape(o)}</li>`).join("")}</ul>` : "",
    rows.length ? `<ol class="rows">${rows.map((o, i) =>
      `<li>${button("row", "data-answer", o, o, `<span class="n">${i + 1}</span><span class="option">${escape(o)}</span>`)}</li>`).join("")}</ol>` : "",
    words ? '<form class="words"><textarea name="words" rows="2" aria-label="Your own words" placeholder="Or in your own words"></textarea>' +
      '<button type="submit" class="answer">Send</button></form>' : "",
    ...unnamed.map((o) => `<p class="later">Answer “${escape(o)}” at the Mac, in Herdr or with ocnus task answer: ocnus did not say what it covers, so the page cannot confirm it.</p>`),
  ].join("");
}

// One thing an answer of CONFIRM covers, as its confirm lists it: a pull
// request by its repo and number, linking to it when it is a web address,
// or a rule as ocnus gives it.
function covered(option, item) {
  if (option !== "merge") return `<li><code>${escape(item)}</code></li>`;
  return /^https?:\/\//.test(item)
    ? `<li><a href="${escape(item)}" target="_blank" rel="noopener noreferrer">${escape(pullName(item))}</a></li>`
    : `<li>${escape(pullName(item))}</li>`;
}

// The confirm of an answer of CONFIRM, in place of what answers the
// question: what it would do, and each thing it covers, then Confirm, which
// sends it, with data-confirmed for app.js to send it confirmed, and Cancel,
// which puts the question's buttons back and sends nothing.
function confirmOf(q, option) {
  const items = covers(q, option);
  const n = items.length;
  const what = option === "merge"
    ? `Merge ${n === 1 ? "this pull request" : `these ${n} pull requests`}?`
    : `Allow it from now on, adding ${n === 1 ? "this rule" : `these ${n} rules`}?`;
  return [
    '<div class="confirm">',
    `<p class="confirming">${escape(what)}</p>`,
    `<ul class="covers">${items.map((item) => covered(option, item)).join("")}</ul>`,
    '<div class="buttons">',
    `<button type="button" class="answer primary" data-answer="${escape(option)}" data-label="${escape(CONFIRM.get(option))}" data-confirmed="true">Confirm</button>`,
    `<button type="button" class="answer" data-cancel="${escape(option)}">Cancel</button>`,
    "</div></div>",
  ].join("");
}

// What became of an answer once it was given: the choice while it is sent,
// then ✓ Sent and the choice once ocnus says it was taken.
function status(st) {
  return st.state === "sending"
    ? `<p class="status sending">Sending: ${escape(st.label)}</p>`
    : `<p class="status sent">✓ Sent: ${escape(st.label)}</p>`;
}

// The heading: how many questions wait, in every space.
export function heading(asks) {
  const n = questionsOf(asks).length;
  if (!n) return "Nothing needs you";
  return n === 1 ? "1 question waits on you" : `${n} questions wait on you`;
}

// One question: its space, its card's ID and title, its kind, its step, how
// long it has waited, its text, its summary when it has one, then what
// answers it. Its article carries its space, card and id, for app.js to send
// an answer with. `st` is what became of its answer, as app.js keeps it, or
// null: while one is sent, and once ocnus has taken it, that shows in place
// of what answers it, which takes no second answer; when ocnus refused it,
// or it could not be sent, what was said shows above what answers it, so
// that it can be answered again. `confirming` is the option of CONFIRM whose
// confirm is open, as app.js keeps it, or null: while it is, and the
// question has that confirm, the confirm shows in place of what answers it.
export function entry(q, title, st = null, confirming = null) {
  const kind = WORDS.has(q.kind) ? q.kind : "other";
  const taken = st?.state === "sending" || st?.state === "sent";
  const open = !taken && controls(q).confirms.some(([, o]) => o === confirming);
  return [
    `<article class="ask ${kind}" data-space="${escape(q.space)}" data-card="${escape(q.card)}" data-question="${escape(q.id)}">`,
    `<p class="where"><span class="space">${escape(q.space)}</span> <span class="card">${escape(q.card)}</span>`,
    title ? ` <span class="title">${escape(title)}</span>` : "",
    "</p>",
    `<p class="meta"><span class="kind">${escape(WORDS.get(q.kind) ?? q.kind)}</span>`,
    q.step ? ` <span class="step">${escape(q.step)}</span>` : "",
    ` <span class="waited">waited ${escape(waited(q.seconds))}</span></p>`,
    `<p class="text">${escape(q.text)}</p>`,
    q.summary ? `<p class="summary">${escape(q.summary)}</p>` : "",
    taken ? status(st) : "",
    !taken && st?.state === "failed" ? `<p class="said">${escape(st.said)}</p>` : "",
    taken ? "" : open ? confirmOf(q, confirming) : answers(q),
    "</article>",
  ].join("");
}

// The whole list: each space that could not be listed, with what ocnus said
// for it, then every question, most urgent first, each with what became of
// its answer in `given`, and the confirm open for it in `confirming`, each by
// keyOf, or one line when nothing waits.
export function list(asks, titles, given = new Map(), confirming = new Map()) {
  const failed = failedOf(asks).map((p) =>
    `<p class="error"><span class="space">${escape(p.space)}</span> ${escape(p.error)}</p>`);
  const entries = ordered(questionsOf(asks)).map((q) =>
    entry(q, titleOf(titles, q), given?.get(keyOf(q)) ?? null, confirming?.get(keyOf(q)) ?? null));
  if (!failed.length && !entries.length) return '<p class="nothing">Nothing needs you.</p>';
  return [...failed, ...entries].join("\n");
}

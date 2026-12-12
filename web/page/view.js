// What the web page shows, as HTML text, from what ocnus prints with --json:
// the page's title, with the name of the machine that serves it; the
// questions that wait on the human in every space, from
// `ocnus task asks --all --json`, and the cards' titles, from
// `ocnus task ls --all --json`, with what answers each question; every
// space's open cards, from that and `ocnus task log --all --json`, as a list
// or as a board, with a column for each part of ocnus's flow, under the
// toggle between them and, on the board, a pill for each space; and a
// card's view, from `task log`, `task events` and `linear read` for the card
// and its `task brief` and what its agent's terminal shows, from `task
// screen`; beside a card's row, what starts, resumes or closes
// it; the sidebar's entries, which open each view in the main pane, and
// its sessions, the cards with an agent running or parked, by machine; this
// machine's strip, its CPU and memory, as the server reads them, and its test runs from `ocnus tests ls --json`; and the
// buttons beside the name that go to the other machines' pages, from
// `ocnus web machines --json`. app.js reads them from the server, puts this
// text in the page and sends the answers, the starts, the resumes and the
// closes.
// It imports nothing, so node runs it in the tests (test/web.sh), as a
// browser does: the card list's order.js, which orders the cards, and the
// CPU and Memory mods' reading.js, which write the figures, are given to it
// by app.js.
//
// Like the Needs you mod, it holds no rules about questions: which questions
// wait, their kinds, their options and whether they take the human's own
// words come from ocnus. The one thing it orders is the merges, which come
// after the rest, and it lists every space's questions in one list, oldest
// first, each with its space. Like the card list, it holds no rules about
// where a card stands: its step, its status and its colour come from the
// log. It offers a start, a resume or a close where the card list does, by
// the card list's own rules (actsOf). Where the agent of a card that waits
// on the human is, parked, in its tab or not running, comes from its
// question's parked and running, as a question's own does, and from the
// log's only for a card with no question that says; how many of a parent's
// slices are done comes from the parent `task ls` gives each of its open
// slices, with its subIssues and done.
//
// Its questions are every machine's: the page's own machine's, and those of
// each other machine whose page serves on the tailnet and shares its work
// as this page reads it (readable), which the page's server relays from
// that machine's own server (server.mjs), merged into one list (merged),
// each naming its machine once there is more than one. Each machine's
// questions of a card that another machine holds are left out, by that
// machine's own cards (awayOf). Another machine's question is answered here
// as the page's own are, carrying its machine, which app.js sends with the
// answer, so that the page's server passes it on to that machine's own
// server, which runs it there. A machine found that is not read, or whose read failed,
// has a line at the top of the list (offLines): out of reach, or which
// machine's ocnus to update.
//
// Its cards are every machine's too, from the same machines (merged): under
// each space's name, the rows of the page's own machine's store and of each
// other machine's, each naming the machine that holds the card once there
// is more than one. Each machine's cards leave out those of a card that
// another machine holds in Linear, or has released there, as `task ls` gives
// each card's holder (awayOf), which ocnus on that machine leaves alone
// (holder_check, in cli/lib/linear-holder.sh), so a card that a machine read
// holds comes from that machine alone, and one that a machine not read
// holds is not listed. An open card no machine holds, such as one in
// Backlog, is listed once, named by no machine, with a Start that asks
// which of the machines that list it to start it on, each with the space it
// lists it under, the page's own first, and Cancel, which starts nothing
// (pickOf); with the page's own machine alone, Start starts it there at
// once. Another machine's row offers what the card list would offer it, each button carrying the machine it runs on, which
// app.js sends, so that the page's server passes it on to that machine's
// own server, which runs it there (actsOf). A tap on it opens the
// card's view as that machine has it, read from there through the page's
// server, at an address that names the machine, whose terminal's part says
// that the card's terminal, the box that messages its agent and Retry show
// on that machine's own page (cardParts). A card's view of another machine's
// card opened without its machine, as at an address from before, says only
// which machine holds it, and so does the view of a card at an address that
// names a machine the page does not read. The lines of the machines not
// read show at the top of the cards too.

// How often app.js reads the questions again, so that one asked or answered
// anywhere shows within 10 seconds, and the cards' titles and the open cards;
// and the log, so that a card's move to another step shows within 10 seconds.
export const ASKS_MS = 5000;
export const CARDS_MS = 60000;
export const LOG_MS = 5000;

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

// The page's title: the name `ocnus install` gave the machine that serves
// it, as /api/machine gives it, first, so that pages from two machines show
// different names in a browser's tabs, however narrow they are; or the
// page's own title, as index.html has it, until the name is read.
export function pageTitle(machine) {
  return typeof machine === "string" && machine.trim() !== "" ? `${machine} · ocnus` : "ocnus: Needs you";
}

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

// The cards another machine holds in Linear, or has released there, from
// what `task ls --all --json` gives, `cards`: each card whose holder names
// a machine other than `machine`, this page's, as /api/machine gives it, or
// until that is read, the one `task ls` names for the space. As
// {machine, released}, by "<space>/<card ID>", the ID in capitals. A card
// with no holder, as one no machine has written in Linear, or whose run has
// ended, is no other machine's, and on a machine with no name nothing is,
// as ocnus there asks Linear nothing of who holds a card.
export function awayOf(cards, machine) {
  const away = new Map();
  for (const p of spacesOf(cards)) {
    const me = has(machine) ? machine : has(p.machine) ? p.machine : null;
    if (!me) continue;
    for (const status of Array.isArray(p.statuses) ? p.statuses : []) {
      for (const c of Array.isArray(status?.cards) ? status.cards : []) {
        const h = c?.holder;
        if (c?.id && isObject(h) && has(h.machine) && h.machine !== me) {
          away.set(`${c.space ?? p.space}/${up(c.id)}`, { machine: h.machine, released: h.released === true });
        }
      }
    }
  }
  return away;
}

// Whether the page's own cards, `cards`, as `task ls --all --json` gives
// them, say that this machine, `machine`, or until that is read, the one
// `task ls` names for the space, holds the card at `at` {space, card} in
// Linear, as awayOf reads a holder: no other machine then holds it, so its
// view is this machine's to read (app.js's viewWaits).
export function holdsHere(cards, machine, at) {
  const id = up(at?.card);
  return spacesOf(cards).some((p) => {
    const me = has(machine) ? machine : has(p.machine) ? p.machine : null;
    return me !== null && (Array.isArray(p.statuses) ? p.statuses : []).some((status) =>
      (Array.isArray(status?.cards) ? status.cards : []).some((c) => String(c?.space ?? p.space) === at?.space && up(c?.id) === id &&
        isObject(c.holder) && c.holder.machine === me));
  });
}

// Whether the card of a key, "<space>/<card>" or "<space>/<card>/<question's
// id>", as keyOf and actKey give them, is one awayOf gives, `away`.
export function isAway(key, away) {
  const [space, card] = String(key).split("/");
  return Boolean(away?.has(`${space}/${up(card)}`));
}

// Whether what ocnus said of a failed answer, start, resume or close, `st`,
// of the card of `key`, as app.js keeps it, with elsewhere, the machine it
// was sent to when that is not the page's own, stands for a card that a
// machine other than that one holds (awayOf), `away`, as when that machine
// took the card after the page last read it: then what was said shows in
// the card's place, and is kept while that machine holds it. What was said
// of one sent to the machine that holds the card stays with its question or
// its row, as for a card of the page's own.
export function heldAway(key, st, away) {
  if (st?.state !== "failed" || !isAway(key, away)) return false;
  const [space, card] = String(key).split("/");
  return away.get(`${space}/${up(card)}`)?.machine !== (has(st.elsewhere) ? st.elsewhere : null);
}

// Every card a machine holds, by "<space>/<card ID>", the ID in capitals,
// {machine, released}, as each machine the page reads says, for heldAway:
// those the page's own cards give (awayOf), `away`, and those merged, `m`,
// gives, a card a machine not read holds (its away) and one another machine
// read holds (its held), but for a card no machine holds. So a card of a
// space only another machine has, which the page's own cards never list, is
// known by the holder that machine's cards give.
export function holdersOf(away, m) {
  const all = new Map(away ?? []);
  for (const from of [m?.away, m?.held]) for (const [key, v] of from ?? []) if (has(v?.machine)) all.set(key, v);
  return all;
}

// Every space's questions, in one list, each with its space.
export function questionsOf(asks) {
  return spacesOf(asks).flatMap((p) =>
    (Array.isArray(p.questions) ? p.questions : [])
      .filter((q) => q && typeof q === "object")
      .map((q) => ({ ...q, space: String(q.space ?? p.space ?? "") })));
}

// The spaces whose questions could not be listed, each {space, error}, and
// its machine, when merged gave it one.
export function failedOf(asks) {
  return spacesOf(asks).filter((p) => p.error)
    .map((p) => ({ space: String(p.space ?? ""), error: String(p.error), ...(has(p.machine) ? { machine: p.machine } : {}) }));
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

// Whether a question shows in the list: another machine's (merged), whose
// machine's cards merged left out those of, or one of the page's own that is
// not of a card another machine holds (awayOf), `away`.
const inList = (q, away) => q.elsewhere === true || !isAway(keyOf(q), away);

// How many questions wait, in every space and on every machine read, but
// those of a card another machine holds (inList).
export function waiting(asks, away = new Map()) {
  return questionsOf(asks).filter((q) => inList(q, away)).length;
}

// The heading: how many questions wait (waiting).
export function heading(asks, away = new Map()) {
  const n = waiting(asks, away);
  if (!n) return "Nothing needs you";
  return n === 1 ? "1 question waits on you" : `${n} questions wait on you`;
}

// Where a question's card's agent is, as `task asks` says it: parked, so
// that an answer resumes it, in its tab to take the answer, or not running,
// from the question's parked and running. Nothing for a question that does
// not say whether its agent runs, nor for the question ocnus's watch asks,
// which no agent takes: a hand-off's question at the step start, as
// asks_collect in cli/lib/asks.sh tells it.
function askAgent(q) {
  if (q.step === "start" && q.kind !== "permission") return "";
  if (q.parked === true) return "parked: an answer resumes it";
  if (q.running === true) return "agent in its tab";
  if (q.running === false) return "agent not running";
  return "";
}

// One question: its machine, when merged named one, its space, its card's ID
// and title, its kind, its step, how long it has waited, where its card's
// agent is, its text, its summary when it has one, then what answers it.
// Its article carries its space, card and id, for app.js to send an answer
// with, and its machine, when it has one, which app.js sends too, so that
// another machine's question is answered on that machine. `st` is what became of its answer,
// as app.js keeps it, or null: while one is sent, and once ocnus has taken
// it, that shows in place of what answers it, which takes no second answer;
// when ocnus refused it, or it could not be sent, what was said shows above
// what answers it, so that it can be answered again. `confirming` is the
// option of CONFIRM whose confirm is open, as app.js keeps it, or null:
// while it is, and the question has that confirm, the confirm shows in place
// of what answers it. Another machine's question (merged's elsewhere) is
// answered as the page's own are.
export function entry(q, title, st = null, confirming = null) {
  const kind = WORDS.has(q.kind) ? q.kind : "other";
  const taken = st?.state === "sending" || st?.state === "sent";
  const open = !taken && controls(q).confirms.some(([, o]) => o === confirming);
  const agent = askAgent(q);
  const machine = has(q.machine) ? q.machine : null;
  const answering = taken ? "" : open ? confirmOf(q, confirming) : answers(q);
  return [
    `<article class="ask ${kind}" data-space="${escape(q.space)}" data-card="${escape(q.card)}" data-question="${escape(q.id)}"` +
      `${machine ? ` data-machine="${escape(machine)}"` : ""}>`,
    `<p class="where">${machine ? `<span class="machine">${escape(machine)}</span> ` : ""}` +
      `<span class="space">${escape(q.space)}</span> <span class="card">${escape(q.card)}</span>`,
    title ? ` <span class="title">${escape(title)}</span>` : "",
    "</p>",
    `<p class="meta"><span class="kind">${escape(WORDS.get(q.kind) ?? q.kind)}</span>`,
    q.step ? ` <span class="step">${escape(q.step)}</span>` : "",
    ` <span class="waited">waited ${escape(waited(q.seconds))}</span>`,
    agent ? ` <span class="agent">${escape(agent)}</span>` : "",
    "</p>",
    `<p class="text">${escape(q.text)}</p>`,
    q.summary ? `<p class="summary">${escape(q.summary)}</p>` : "",
    taken ? status(st) : "",
    !taken && st?.state === "failed" ? `<p class="said">${escape(st.said)}</p>` : "",
    answering,
    "</article>",
  ].join("");
}

// The whole list: a line for each machine the page does not read, or whose
// read failed, `off` (offLines), each space that could not be listed, with
// its machine when it has one and what ocnus said for it, then every
// question, most urgent first, each with what became of its answer in
// `given`, and the confirm open for it in `confirming`, each by keyOf, or
// one line when nothing waits. The page's own questions of a card another
// machine holds (awayOf), `away`, are left out; but where ocnus refused an
// answer to one, as when that machine took the card after the page last
// read it, what it said shows in their place, with the card, so that it
// says which machine holds the card (heldAway), by `held`, every card a
// machine holds as every machine read says (holdersOf), or `away` when none
// is given. Another machine's questions (merged's elsewhere) are left as
// merged gave them, and take what became of their answers as the page's own
// do, but for what heldAway shows in the card's place.
export function list(asks, titles, given = new Map(), confirming = new Map(), away = new Map(), off = [], held = away) {
  const offs = offLines(off);
  const failed = failedOf(asks).map((p) =>
    `<p class="error">${p.machine ? `<span class="machine">${escape(p.machine)}</span> ` : ""}` +
    `<span class="space">${escape(p.space)}</span> ${escape(p.error)}</p>`);
  const refused = [...(given ?? [])].filter(([key, st]) => heldAway(key, st, held)).map(([key, st]) => {
    const [space, card] = key.split("/");
    return `<p class="said away"><span class="space">${escape(space)}</span> <span class="card">${escape(card)}</span> ${escape(st.said)}</p>`;
  });
  const entries = ordered(questionsOf(asks).filter((q) => inList(q, away))).map((q) => {
    const st = given?.get(keyOf(q)) ?? null;
    return entry(q, titleOf(titles, q), heldAway(keyOf(q), st, held) ? null : st, confirming?.get(keyOf(q)) ?? null);
  });
  if (!offs.length && !failed.length && !refused.length && !entries.length) return '<p class="nothing">Nothing needs you.</p>';
  return [...offs, ...failed, ...refused, ...entries].join("\n");
}

// --- every machine's questions -------------------------------------------------

// How a machine's page's server shares its work with another machine's page,
// as its /api/machine gives it and `ocnus web machines` passes it on
// (server.mjs's SHARES): 2, its questions, its cards and its log, which the
// page's own server relays, where 1 was its questions and its cards alone.
// The page reads only another machine that gives the same.
export const SHARES = 2;

const byName = (a, b) => (a.machine < b.machine ? -1 : a.machine > b.machine ? 1 : 0);

// The other machines the page reads, from what /api/machines gives,
// `machines` {machines: [{machine, url, serving, shares}]}, by name, but the
// page's own, `me`, whose own server's /api/machine gave `own` as its shares:
// {read, off}. read is the name of each machine whose page serves and shares
// its work as this page reads it (SHARES), so long as the page's own server
// relays as this page reads, giving SHARES too. off is each other machine
// found, {machine, reach, error}, error what its line at the top of the list
// says (offLines): one whose page does not serve, which is out of reach, with
// reach false; while the page's own server does not relay as this page
// reads, each other one, saying to restart ocnus web on the page's own
// machine, as a server started before ocnus update gives no shares and
// passes on no read, or, when the server is the newer, to reload the page,
// as one left open while its server was updated and restarted needs, or to
// restart ocnus web when that does not do, as when ocnus was updated to an
// older one under a server still running;
// and one whose ocnus shares its work another way, which says which
// machine's ocnus to update and its ocnus web to restart, since ocnus update
// leaves a server running as it was: its own, when it gives no shares or
// fewer, as an ocnus from before does, or this page's, when it gives more.
// Neither when /api/machines has not been read, or its read failed.
export function readable(machines, me, own = SHARES) {
  const all = isObject(machines) && Array.isArray(machines.machines) ? machines.machines : [];
  const here = has(me) ? me : "this machine";
  const read = [];
  const off = [];
  for (const m of all.filter((m) => isObject(m) && has(m.machine) && m.machine !== me).sort(byName)) {
    if (m.serving !== true) {
      off.push({ machine: m.machine, reach: false, error: `${m.machine} is out of reach: its page is not serving.` });
    } else if (own !== SHARES) {
      off.push({ machine: m.machine, reach: true, error: Number.isFinite(own) && own > SHARES
        ? `Could not read ${m.machine}'s questions and cards: this page's server is newer than the page, so reload the page to see them here, or restart ocnus web on ${here} if it is still so.`
        : `Could not read ${m.machine}'s questions and cards: this page's server was started before ocnus update, so restart ocnus web on ${here} to see them here.` });
    } else if (m.shares === SHARES) {
      read.push(m.machine);
    } else if (Number.isFinite(m.shares) && m.shares > SHARES) {
      off.push({ machine: m.machine, reach: true,
        error: `${m.machine}'s ocnus shares its questions and cards in a newer way than this page reads: update ocnus on ${here} and restart its ocnus web to see them here.` });
    } else {
      off.push({ machine: m.machine, reach: true,
        error: `${m.machine}'s ocnus is too old to share its questions and cards with this page: update ocnus on ${m.machine} and restart its ocnus web to see them here.` });
    }
  }
  return { read, off };
}

// Every machine's questions in one list, and every machine's cards, from
// what each machine's reads gave, `parts`, each {machine, asks, cards, log,
// error, reach}: the page's own machine's, `me`, and each other's that the
// page reads (readable), taken by name. asks, cards and log are what its
// /api/asks, /api/cards and /api/log gave last, or null before they are
// read, and error what its last read that failed met, or none, with reach
// false when the machine was out of reach. {asks, titles, off, log, cards,
// away, held}:
// - asks, in the shape `task asks --all --json` gives, every machine's
//   spaces, the page's own first, without each machine's questions of a card
//   that another machine holds, by that machine's own cards (awayOf);
// - titles, each card's title from every machine's cards (titlesOf), the
//   page's own first, so that list and heading go on working as they are;
// - off, each other machine whose read failed, {machine, reach, error}, for
//   its line (offLines): one out of reach, which has no questions or cards,
//   and one whose read failed otherwise, which keeps those read last;
// - log and cards, in the shapes `task log --all --json` and `task ls --all
//   --json` give, every machine's cards, each from the machine that holds it
//   (cardsOf), for cardsBySpace, with away, the cards it leaves out, as
//   awayOf gives them, and held, the cards another machine read holds,
//   {machine, released}, and the open cards no machine holds that only
//   other machines list, {machine: null, listed}, each machine that lists
//   it, by "<space>/<card ID>", the ID in capitals, whose view says which
//   machine holds it, or lists it, as cardParts takes them, and which
//   app.js reads nothing of from this machine's server.
// With more than one machine, each question, each card, and each space that
// could not be listed or read, carries its machine, and another machine's
// question is marked elsewhere, so that the list leaves it as its machine
// gave it (inList), and each question carries its machine, which its answer
// is sent with (entry). With the page's own machine alone, the list is as
// before, and so are the cards: log and cards are its own, and away is
// awayOf its cards. The page's own reads that failed are the page's to say,
// not off's.
export function merged(parts, me) {
  const all = (Array.isArray(parts) ? parts : []).filter(isObject);
  const isElsewhere = (part) => has(part.machine) && part.machine !== me;
  const several = all.length > 1;
  const spaces = [];
  const titles = new Map();
  const off = [];
  const read = [];
  for (const part of [...all.filter((p) => !isElsewhere(p)), ...all.filter(isElsewhere).sort(byName)]) {
    const elsewhere = isElsewhere(part);
    if (elsewhere && has(part.error)) {
      off.push({ machine: part.machine, reach: part.reach !== false,
        error: part.reach === false ? part.error : `Could not read ${part.machine}'s questions and cards: ${part.error}` });
    }
    if (elsewhere && part.reach === false) continue;
    read.push(part);
    for (const [key, title] of titlesOf(part.cards)) if (!titles.has(key)) titles.set(key, title);
    const away = awayOf(part.cards, part.machine);
    const named = several && has(part.machine) ? { machine: part.machine } : {};
    for (const p of spacesOf(part.asks)) {
      const questions = (Array.isArray(p.questions) ? p.questions : [])
        .filter((q) => q && typeof q === "object")
        .map((q) => ({ ...q, space: String(q.space ?? p.space ?? ""), ...named, ...(elsewhere ? { elsewhere: true } : {}) }))
        .filter((q) => !isAway(keyOf(q), away));
      spaces.push({ ...p, ...named, questions });
    }
  }
  const asks = { spaces };
  if (several) return { asks, titles, off, ...cardsOf(read, me) };
  const own = read[0] ?? {};
  return { asks, titles, off, log: own.log ?? null, cards: own.cards ?? null, away: awayOf(own.cards, own.machine), held: new Map() };
}

// Every machine's cards, for merged, from the machines it read, `read`, the
// page's own, `me`, first, then by name: {log, cards, away, held}, as merged
// gives them. A card a machine read holds is that machine's: the first whose
// cards say it holds it, or, failing that, whose log has it running or
// parked, as a card is held from its first hand-off, which the log shows
// before the cards are read again. Its card and its log row come from that
// machine alone, or its card, when that machine does not list it, from the
// first machine that does, each with that machine as its machine, and
// elsewhere when that is not the page's own, so that its row's buttons
// run there (actsOf); and it is held, for its view, when it is another machine's. Each
// machine's cards that another machine holds, by its own cards (awayOf), are
// left to that machine; one that a machine not read holds is kept once, for
// its parent's count of its slices, and is away, so that it has no row. An
// open card no machine holds is listed once, under the space of the first
// machine that lists it, with machine null and listed, each machine that
// lists it, {machine, space}, in the same order, and elsewhere when the
// page's own machine is not among them, so that its view says which
// machines list it (held), and its Start asks which of them to start it on
// (pickOf); its log
// row is that of the first of them whose log has it, with that machine, so
// that its row's Resume and Close run there. The spaces
// of one name are one, the page's own first, and each that could not be
// listed or read has errors, each {machine, error}, in place of error.
function cardsOf(read, me) {
  const aways = new Map(read.map((part) => [part, awayOf(part.cards, part.machine)]));
  const holds = (part, k) => isObject(k.holder) && has(k.holder.machine) && k.holder.machine === part.machine;
  // Each card each machine lists, or logs, with its space, its ID in
  // capitals and its key, as awayOf gives it, the page's own first.
  const listed = read.flatMap((part) => spacesOf(part.cards).flatMap((p) => (Array.isArray(p.statuses) ? p.statuses : [])
    .flatMap((status) => (Array.isArray(status?.cards) ? status.cards : []).filter((k) => isObject(k) && k.id).map((k) => ({
      part, k, status, space: String(p.space ?? ""), id: up(k.id), key: `${k.space ?? p.space}/${up(k.id)}`,
    })))));
  const logged = read.flatMap((part) => spacesOf(part.log).flatMap((p) => (Array.isArray(p.cards) ? p.cards : [])
    .filter((c) => isObject(c) && typeof c.card === "string")
    .map((c) => ({ part, c, space: String(p.space ?? ""), id: up(c.card), key: `${p.space}/${up(c.card)}` }))));
  const owner = new Map();
  for (const e of listed) if (!owner.has(e.id) && !aways.get(e.part).has(e.key) && holds(e.part, e.k)) owner.set(e.id, e.part);
  for (const e of logged) {
    if (!owner.has(e.id) && !aways.get(e.part).has(e.key) && (e.c.running === true || e.c.parked === true)) owner.set(e.id, e.part);
  }
  // The spaces, the page's own first, each with what could not be read.
  const logSpaces = new Map();
  const cardSpaces = new Map();
  const spaceIn = (into, space) => {
    if (!into.has(space)) into.set(space, { space, cards: [], statuses: new Map(), errors: [] });
    return into.get(space);
  };
  for (const part of read) {
    for (const [into, from] of [[logSpaces, part.log], [cardSpaces, part.cards]]) {
      for (const p of spacesOf(from)) {
        const s = spaceIn(into, String(p.space ?? ""));
        if (p.error) s.errors.push({ machine: part.machine, error: String(p.error) });
      }
    }
  }
  const put = (e, k) => {
    const s = spaceIn(cardSpaces, e.space);
    const name = typeof e.status?.name === "string" ? e.status.name : "";
    if (!s.statuses.has(name)) s.statuses.set(name, { name, type: e.status?.type, cards: [] });
    s.statuses.get(name).cards.push(k);
  };
  const away = new Map();
  const held = new Map();
  const hold = (key, machine, k) => {
    if (machine === me || held.has(key)) return;
    held.set(key, { machine, released: isObject(k?.holder) && k.holder.machine === machine && k.holder.released === true });
  };
  // A card a machine read holds, from that machine, or else from the first
  // that lists it.
  const place = (e) => {
    const by = owner.get(e.id);
    put(e, { ...e.k, machine: by.machine, elsewhere: by.machine !== me });
    hold(`${e.space}/${e.id}`, by.machine, e.k);
  };
  const placed = new Set();
  for (const e of listed.filter((e) => owner.get(e.id) === e.part)) {
    place(e);
    placed.add(e.id);
  }
  for (const e of listed) {
    if (!owner.has(e.id) || placed.has(e.id)) continue;
    place(e);
    placed.add(e.id);
  }
  // A card a machine not read holds, kept once and away, and an open card
  // no machine holds, listed once.
  const unheld = new Map();
  for (const e of listed.filter((e) => !owner.has(e.id))) {
    const heldBy = aways.get(e.part).get(e.key);
    if (heldBy) {
      if (!away.has(e.key)) put(e, e.k);
      away.set(e.key, heldBy);
    } else if (unheld.has(e.id)) {
      const { listed: on } = unheld.get(e.id).k;
      if (!on.some((l) => l.machine === e.part.machine && l.space === e.space)) on.push({ machine: e.part.machine, space: e.space });
    } else {
      const k = { ...e.k, machine: null, listed: [{ machine: e.part.machine, space: e.space }] };
      unheld.set(e.id, { k, space: e.space });
      put(e, k);
    }
  }
  for (const [id, { k, space }] of unheld) {
    k.elsewhere = !k.listed.some((l) => l.machine === me);
    if (k.elsewhere) held.set(`${space}/${id}`, { machine: null, released: false, listed: [...new Set(k.listed.map((l) => l.machine))] });
  }
  // Each card's log row: its holder's, or for one no machine holds, that of
  // the first machine that lists it whose log has it, under its space.
  const rowed = new Set();
  for (const e of logged) {
    if (aways.get(e.part).has(e.key)) continue;
    const by = owner.get(e.id);
    const u = unheld.get(e.id);
    const at = by ? (by === e.part ? e.space : null)
      : u && !rowed.has(e.id) && u.k.listed.some((l) => l.machine === e.part.machine) ? u.space : null;
    if (at === null) continue;
    spaceIn(logSpaces, at).cards.push({ ...e.c, machine: e.part.machine, elsewhere: e.part.machine !== me });
    rowed.add(e.id);
    if (by) hold(`${at}/${e.id}`, by.machine, null);
  }
  const errors = (s) => (s.errors.length ? { errors: s.errors } : {});
  return {
    log: { spaces: [...logSpaces.values()].map((s) => ({ space: s.space, cards: s.cards, ...errors(s) })) },
    cards: { spaces: [...cardSpaces.values()].map((s) => ({ space: s.space, statuses: [...s.statuses.values()], ...errors(s) })) },
    away,
    held,
  };
}

// A line for each machine the page does not read, or whose read failed, as
// readable and merged give them, `off` {machine, reach, error}: what error
// says, which names the machine, marked away for one out of reach.
export function offLines(off) {
  return (Array.isArray(off) ? off : []).filter((o) => isObject(o) && has(o.error)).map((o) =>
    `<p class="unread${o.reach === false ? " away" : ""}"${has(o.machine) ? ` data-machine="${escape(o.machine)}"` : ""}>${escape(o.error)}</p>`);
}

// --- the cards ---------------------------------------------------------------

// The marks the log gives a card's status, which colour it as the card list
// does. Any other is no class.
const MARKS = new Set(["stuck", "needs-human", "ready", "working"]);

const up = (id) => String(id ?? "").toUpperCase();

// What a card's row says of its agent for what a question of it says
// (askAgent).
const ROW_AGENT = new Map([
  ["parked: an answer resumes it", "parked"], ["agent in its tab", "agent in its tab"], ["agent not running", "no agent"],
]);

// Where the agent of a card that waits on the human is, `c` the card as the
// log gives it and `qs` its questions as `task asks` gives them: parked,
// with no agent until the human answers, in its tab to take the answer, or
// no agent running. A card waits on the human when its hand-off asks a
// question, or its status's mark says it waits, as on a permission prompt or
// a merge. Its questions say where its agent is, as they say it in the list
// of questions (askAgent), since the log's running says only that its tab
// is open, as it is when the tab holds its own shell alone (cards_sql, in
// cli/lib/handoff.sh). With no question that says, as before the questions
// are read, the log tells a parked card, one whose tab is closed, which has
// no agent, and one whose agent is blocked in its tab, as on a permission
// prompt. Null for a card that does not wait, for one neither says of, and
// for one that waits on the question ocnus's watch asks at the step start,
// which no agent takes (card_agent, in cli/lib/agents.sh).
function agentOf(c, qs) {
  if (!c || !(c.status === "needs-human" || c.mark === "needs-human" || c.mark === "ready")) return null;
  if (c.step === "start" && c.status === "needs-human") return null;
  const said = new Set(qs.map((q) => ROW_AGENT.get(askAgent(q))).filter(Boolean));
  for (const word of ["parked", "agent in its tab", "no agent"]) if (said.has(word)) return word;
  if (c.parked === true) return "parked";
  if (c.running === false) return "no agent";
  if (c.agent?.state === "blocked") return "agent in its tab";
  return null;
}

// A parent's count of its slices, {done, of}, from the parent `p` that
// `task ls` gives one of its open slices, or null when its counts are not
// whole numbers.
function slicesOf(p) {
  if (!p || typeof p !== "object" || !p.id) return null;
  if (!Number.isInteger(p.subIssues) || p.subIssues < 1 || !Number.isInteger(p.done) || p.done < 0) return null;
  return { done: p.done, of: p.subIssues };
}

// A card's row: `k` the card as `task ls` lists it, with its status's name
// and type, or null, `c` the card as the log gives it, or null, `slices` its
// count of its slices when it is a parent, or null, and `qs` its questions,
// as `task asks` gives them. Its step, status and mark are the log's, and
// its status the one in Linear when the log has no word for it, but for a
// parent, whose count takes its place; its agent is where the agent of a
// card that waits on the human is (agentOf); its time is how long it has
// been so, its agent's first, as the card list says it, and none when the
// log has no row for it. It carries what the card list's Start, resume
// and Close are offered by (actsOf): whether the log says the card is
// running or parked, can be closed and has a close waiting for it, and its
// status's type in Linear, and whether `task ls` says it is approved (waits)
// or held. With more than one machine (merged), it carries too the machine
// that holds the card, or null for a card no machine holds, with listed, the
// machines that list it, each {machine, space}, which a Start asks which
// to run on (pickOf); whether it is elsewhere, another machine's, or listed
// by none but others; and logMachine, the machine its log row is from, which a Resume and a
// Close run on. need is its place in the log's order of need, from 0, the
// most urgent, or null for a card the log gives none, which the sidebar's
// sessions are ordered by (sessions).
function rowOf(space, id, k, c, depth, on, slices, qs) {
  const card = k?.card ?? c;
  return {
    space, id, title: typeof k?.card?.title === "string" ? k.card.title : "",
    stand: c?.stand ?? null, word: c?.word ?? (slices ? "" : k?.status ?? ""), mark: c?.word ? c.mark ?? null : null,
    agent: agentOf(c, qs), slices,
    time: c ? c.agent?.for ?? c.for ?? null : null, depth, on,
    running: c?.running === true, parked: c?.parked === true, close: c?.close === true, closing: c?.closing === true,
    type: k?.type ?? "", waits: k?.card?.waits === true, held: k?.card?.held === true,
    machine: has(card?.machine) ? card.machine : null, listed: Array.isArray(card?.listed) ? card.listed : null,
    elsewhere: card?.elsewhere === true,
    logMachine: has(c?.machine) ? c.machine : null,
    need: Number.isInteger(c?.need) ? c.need : null,
  };
}

// Every space's open cards, from what `task log --all --json` gives, `log`,
// and `task ls --all --json` gives, `cards`, either of them null before it
// is read, or every machine's, as merged gives them, ordered by `order`, the
// card list's order.js: each space, as the log lists them, then any only
// `task ls` has, as {space, errors, rows}. errors is what ocnus said of each
// that could not be read, or for every machine's, each {machine, error}
// that merged gave. rows are the
// cards that are running or parked, in agentOrder's order, as the card
// list's Agents has them, each with its depth and the card it is on when that
// card has no row; then every other open card, highest ID first. A card the
// log has that `task ls` does not, and that is neither running nor parked, as
// one that has merged, has no row, and nor has a card another machine holds
// (awayOf), `away`, whether the log has it or not. A card `task ls` names as
// the parent of one of its open slices has its count of its slices, from the
// first such slice. `asks` is what `task asks --all --json` gives, or null
// before it is read, whose questions say where the agent of a card that
// waits is.
export function cardsBySpace(log, cards, order, away = new Map(), asks = null) {
  const logged = new Map(spacesOf(log).map((p) => [String(p.space ?? ""), p]));
  const listed = new Map(spacesOf(cards).map((p) => [String(p.space ?? ""), p]));
  const asked = new Map();
  for (const q of questionsOf(asks)) {
    const key = `${q.space}/${up(q.card)}`;
    asked.set(key, [...(asked.get(key) ?? []), q]);
  }
  return [...new Set([...logged.keys(), ...listed.keys()])].map((space) => {
    const lp = logged.get(space);
    const kp = listed.get(space);
    const errors = [...errorsOf(lp), ...errorsOf(kp)];
    const here = (id) => !away?.has(`${space}/${up(id)}`);
    const all = (Array.isArray(lp?.cards) ? lp.cards : [])
      .filter((c) => c && typeof c === "object" && typeof c.card === "string" && here(c.card));
    const byId = new Map(all.map((c) => [up(c.card), c]));
    const open = new Map();
    const parents = new Map();
    for (const status of Array.isArray(kp?.statuses) ? kp.statuses : []) {
      for (const k of Array.isArray(status?.cards) ? status.cards : []) {
        if (k?.id && here(k.id)) {
          open.set(up(k.id), { card: k, status: typeof status.name === "string" ? status.name : "",
            type: typeof status.type === "string" ? status.type : "" });
        }
        const slices = slicesOf(k?.parent);
        if (slices && !parents.has(up(k.parent.id))) parents.set(up(k.parent.id), slices);
      }
    }
    const slicesOfId = (id) => parents.get(up(id)) ?? null;
    const askedOf = (id) => asked.get(`${space}/${up(id)}`) ?? [];
    const live = order.agentOrder(all).map(({ c, depth, on }) =>
      rowOf(space, c.card, open.get(up(c.card)) ?? null, c, depth, on, slicesOfId(c.card), askedOf(c.card)));
    const shown = new Set(live.map((r) => up(r.id)));
    const rest = [...open.values()].filter((k) => !shown.has(up(k.card.id)))
      .sort((a, b) => order.idOrder(b.card.id, a.card.id))
      .map((k) => rowOf(space, String(k.card.id), k, byId.get(up(k.card.id)) ?? null, 0, null, slicesOfId(k.card.id),
        askedOf(k.card.id)));
    return { space, errors, rows: [...live, ...rest] };
  });
}

// What ocnus said of a space that could not be read, as `task log` or `task
// ls` gives it, `p`, or each {machine, error} merged gave it, in a list.
function errorsOf(p) {
  if (!Array.isArray(p?.errors)) return p?.error ? [String(p.error)] : [];
  return p.errors.filter(isObject).map((e) => ({ machine: String(e.machine ?? ""), error: String(e.error ?? "") }));
}

// Where a card stands, as its row and its view say it: its step, its status
// in the colour of its mark, where its agent is when it waits on the human,
// how long it has been so, its count of its slices when it is a parent, and
// the card it is built on when that card has no row.
function lineOf(r) {
  return [
    r.stand ? `<span class="stand">${escape(r.stand)}</span>` : "",
    r.word ? `<span class="word${MARKS.has(r.mark) ? ` ${r.mark}` : ""}">${escape(r.word)}</span>` : "",
    r.agent ? `<span class="agent">${escape(r.agent)}</span>` : "",
    r.time ? `<span class="for">${escape(r.time)}</span>` : "",
    r.slices ? `<span class="slices">parent · ${escape(r.slices.done)} of ${escape(r.slices.of)} done</span>` : "",
    r.on ? `<span class="on">on ${escape(r.on)}</span>` : "",
  ].filter(Boolean).join(" ");
}

// The statuses of a card not started yet, whose type in Linear is one of
// these, as the card list has them (NOT_STARTED in
// herdr/mods/card-list/main.js).
const NOT_STARTED = new Set(["triage", "backlog"]);

// What the page does to a card, each by the route it posts to on the server
// (server.mjs), with what its button reads, and what it reads while it is
// under way, as the card list's Start and Close read.
export const ACTS = new Map([["start", ["Start", "Starting…"]], ["resume", ["Resume", "Resuming…"]], ["close", ["Close", "Closing…"]]]);

// What the card list offers a card's row, by its rules
// (herdr/mods/card-list/main.js), in order: start, for a card neither
// running nor parked that nothing holds, whose status in Linear is not
// started yet and that its waits does not say is approved, since Start
// would write an approved card up again; resume, for a parked card, which a
// click on its row resumes in the card list; and close, where the log says
// the card can be closed. Another machine's row is offered the same, each
// run on that machine (machineOf). A row of a card no machine holds is
// offered Start whichever machines list it, which asks which of them to
// start it on (picksOf); only one that names no machine to start it on, as
// none does, has no Start, since which machine starts it is not known.
export function actsOf(r) {
  const nowhere = r.elsewhere && !has(r.machine) && !picksOf(r).length;
  return [
    !r.running && !r.parked && !r.held && NOT_STARTED.has(r.type) && !r.waits && !nowhere ? "start" : null,
    r.parked ? "resume" : null,
    r.close ? "close" : null,
  ].filter(Boolean);
}

// The machine a row's act, `act`, runs on, as its button carries it for
// app.js to send: for a start, the machine that holds the card; for a
// resume or a close, the machine its log row is from, which has its session,
// or the one that holds it when there is no log row; or null with one
// machine alone, where it runs on the page's own, and for the start of a
// card no machine holds, whose machine is picked (pickOf).
export function machineOf(r, act) {
  const m = act === "start" ? r.machine : r.logMachine ?? r.machine;
  return has(m) ? m : null;
}

// The key by which app.js keeps what became of a start, a resume or a close
// of a card: "<space>/<card ID>", the ID in capitals.
export const actKey = (space, id) => `${space}/${up(id)}`;

// The machines a row of a card no machine holds may be started on, with
// more than one machine read (merged): each that lists it, {machine,
// space}, with the space it lists it under, the page's own first, then by
// name, as merged gives them; none for any other row, whose Start starts at
// once.
export function picksOf(r) {
  if (has(r?.machine) || !Array.isArray(r?.listed)) return [];
  return r.listed.filter((l) => has(l?.machine) && has(l?.space));
}

// Whether a row's Start asks which machine to start its card on (pickOf),
// as one of a card no machine holds does with more than one machine read.
export const pickable = (r) => actsOf(r).includes("start") && picksOf(r).length > 0;

// The pick of the machine to start a row's card on, `r`, in place of its
// buttons while it is open, laid out as the confirm of a merge is
// (confirmOf): "Start <ID> on:", then a button for each machine that lists
// it (picksOf), carrying the start, the space that machine lists it under,
// the card's ID and the machine, for app.js to post, with the row's key
// (actKey), which app.js keeps the start by, then Cancel, which closes the
// pick and starts nothing. `acting` is what app.js keeps of each card's last
// start, resume or close (actsHtml): while one runs, every button takes no
// tap, and the machine's button of this card's start reads Starting…, and
// pulses.
export function pickOf(r, acting = new Map()) {
  const key = actKey(r.space, r.id);
  const mine = acting?.get(key) ?? null;
  const busy = [...(acting ?? [])].some(([, a]) => a?.state === "running");
  const off = busy ? " disabled" : "";
  const [, going] = ACTS.get("start");
  const buttons = picksOf(r).map((l) => {
    const under = mine?.state === "running" && mine.act === "start" && mine.machine === l.machine;
    return `<button type="button" class="answer${under ? " going" : ""}" data-act="start" data-space="${escape(l.space)}"` +
      ` data-card="${escape(r.id)}" data-machine="${escape(l.machine)}" data-key="${escape(key)}"${off}>` +
      `${under ? going : escape(l.machine)}</button>`;
  }).join("");
  return [
    '<div class="pick">',
    `<p class="picking">Start ${escape(r.id)} on:</p>`,
    `<div class="buttons">${buttons}<button type="button" class="answer" data-unpick=""${off}>Cancel</button></div>`,
    "</div>",
  ].join("");
}

// The keys, of those `acting` has, whose start, resume or close failed and
// whose card's row no longer offers it, so that what ocnus said is let go
// once it no longer stands beside its button. What was said of a card
// another machine holds (heldAway), by `away`, every card a machine holds as
// every machine read says (holdersOf), which has no row, is kept, since it
// says which machine holds the card (cardList).
export function goneActs(spaces, acting, away = new Map()) {
  const offered = new Set(spaces.flatMap((s) => s.rows.flatMap((r) => actsOf(r).map((a) => `${actKey(r.space, r.id)} ${a}`))));
  return [...acting].filter(([key, a]) => a?.state === "failed" && !offered.has(`${key} ${a.act}`) && !heldAway(key, a, away))
    .map(([key]) => key);
}

// The buttons beside a card's row, a button each for what the card list
// offers it, carrying the act, the card's space and its ID for app.js, and
// the machine it runs on, when there is more than one (machineOf), with
// what ocnus said above them when the last of them tapped failed. `acting`
// is what app.js keeps of each card's last start, resume or close, by its
// key (actKey): {act, state: "running" | "failed", said}. One runs at a
// time: while one is under way, its button reads what it is doing, and pulses,
// and every button takes no tap. A Close reads Closing… too, with no tap, while the
// log says a close waits for its card. The Start of a card no machine holds,
// with more than one machine read (pickable), carries data-pick and no
// machine, so that app.js opens its pick in place of starting it; while
// its pick is open, `picking` being the row's key (actKey), as app.js keeps
// it, the pick shows in place of the buttons (pickOf).
function actsHtml(r, acting, picking = null) {
  const acts = actsOf(r);
  if (!acts.length) return "";
  const key = actKey(r.space, r.id);
  const mine = acting.get(key) ?? null;
  const busy = [...acting.values()].some((a) => a?.state === "running");
  const said = mine?.state === "failed" && acts.includes(mine.act) ? `<p class="said">${escape(mine.said)}</p>` : "";
  const pick = pickable(r);
  if (pick && picking === key) return `<div class="acts${r.depth > 0 ? " under" : ""}">${said}${pickOf(r, acting)}</div>`;
  const buttons = acts.map((act) => {
    const [label, going] = ACTS.get(act);
    const under = (mine?.state === "running" && mine.act === act) || (act === "close" && r.closing);
    const on = machineOf(r, act);
    return `<button type="button" class="answer${under ? " going" : ""}" data-act="${act}" data-space="${escape(r.space)}" data-card="${escape(r.id)}"` +
      `${on ? ` data-machine="${escape(on)}"` : ""}${pick && act === "start" ? ' data-pick=""' : ""}` +
      `${busy || under ? " disabled" : ""}>${under ? going : label}</button>`;
  }).join("");
  return `<div class="acts${r.depth > 0 ? " under" : ""}">${said}<div class="buttons">${buttons}</div></div>`;
}

// A card's row, a button that opens its view, carrying its space and ID for
// app.js, and its machine, when merged gave it one, which it names before
// its ID, and beside it, under it, the buttons that start, resume or close
// its card (actsHtml), since a button cannot hold another. A card built on
// another's row is further in. The row of the card whose view is open,
// `open` {space, card}, is marked. `picking` is the key of the row whose pick of
// the machine to start its card on is open, or null (actsHtml).
function cardRow(r, acting, open = null, picking = null) {
  const opened = isOpenRow(r, open);
  return `<li><button type="button" class="card-row${r.depth > 0 ? " under" : ""}${opened ? " open" : ""}"` +
    `${opened ? ' aria-current="true"' : ""}${cardData(r)}>${cardName(r)}` +
    `<span class="line">${lineOf(r)}</span></button>${actsHtml(r, acting, picking)}</li>`;
}

// Whether a card's row, `r`, is of the card whose view is open, `open`
// {space, card}, or none.
const isOpenRow = (r, open) => Boolean(open) && open.space === r.space && up(open.card) === up(r.id);

// What a card's button carries for app.js: its space and ID, and its
// machine, when merged gave it one.
const cardData = (r) => ` data-space="${escape(r.space)}" data-card="${escape(r.id)}"` +
  `${has(r.machine) ? ` data-machine="${escape(r.machine)}"` : ""}`;

// A card's name on its row or on the board: its machine, when merged gave it
// one, then its ID and its title.
const cardName = (r) => `<span class="card-name">${has(r.machine) ? `<span class="machine">${escape(r.machine)}</span> ` : ""}` +
  `<span class="id">${escape(r.id)}</span>${r.title ? ` <span class="title">${escape(r.title)}</span>` : ""}</span>`;

// What is said under a space's name, as cardsBySpace gives the space, `s`:
// what ocnus said of each part of it that could not be read, with its
// machine when merged gave it one, and what ocnus said of a start, a resume
// or a close it refused of a card another machine holds, by `away`, every
// card a machine holds as every machine read says (holdersOf), which has no
// row of the page's own, so that it says which machine holds the card
// (heldAway).
function spaceSaid(s, acting, away) {
  return [
    ...s.errors.map((e) => (isObject(e)
      ? `<p class="error"><span class="machine">${escape(e.machine)}</span> ${escape(e.error)}</p>`
      : `<p class="error">${escape(e)}</p>`)),
    ...[...acting].filter(([key, a]) => heldAway(key, a, away) && key.startsWith(`${s.space}/`))
      .map(([key, a]) => `<p class="said away"><span class="id">${escape(key.slice(s.space.length + 1))}</span> ${escape(a.said)}</p>`),
  ];
}

// Every space's cards, each space under its name, with what ocnus said of
// each part of it that could not be read, as cardsBySpace gives them, with
// its machine when merged gave it one: a line each, or one line when there
// is no card anywhere. Above them, a line for each machine the page does not
// read, or whose read failed, `off` (offLines). `acting` is what
// app.js keeps of each card's last start, resume or close (actsHtml). A
// card another machine holds, by `away`, every card a machine holds as every
// machine read says (holdersOf), has no row of the page's own; but where ocnus
// refused a start, a resume or a close of one, as when that machine took
// the card after the page last read it, what it said shows under the
// space's name, with the card, so that it says which machine holds it
// (heldAway). The
// row of the card whose view is open, `open` {space, card}, or none, is
// marked (cardRow), and the row whose pick of the machine to start its
// card on is open, by its key, `picking`, or none, shows the pick in place
// of its buttons (pickOf).
export function cardList(spaces, acting = new Map(), away = new Map(), open = null, off = [], picking = null) {
  const offs = offLines(off);
  if (!spaces.length) return [...offs, '<p class="nothing">No open cards.</p>'].join("\n");
  return [...offs, ...spaces.map((s) => [
    `<section class="space-cards"><h3 class="space-name">${escape(s.space)}</h3>`,
    ...spaceSaid(s, acting, away),
    s.rows.length ? `<ul class="cards">${s.rows.map((r) => cardRow(r, acting, open, picking)).join("")}</ul>` : s.errors.length ? "" : '<p class="nothing">No open cards.</p>',
    "</section>",
  ].join(""))].join("\n");
}

// --- the board -----------------------------------------------------------------

// The board's columns, in order, one for each part of ocnus's flow, with the
// steps a card stands on in it, and whether a card in it shows its own step,
// as it does where a column holds more than one step that tells it apart. A
// card on no step of any of them, as one with no hand-off yet, such as one
// in Backlog, is in Not started (columnOf).
export const COLUMNS = [
  { name: "Not started", steps: [], showsStep: false },
  { name: "Write-up", steps: ["research", "define", "plan", "breakdown", "quick"], showsStep: true },
  { name: "Approved, waiting", steps: ["start"], showsStep: false },
  { name: "Build", steps: ["refresh", "build"], showsStep: true },
  { name: "Review", steps: ["review"], showsStep: false },
  { name: "Pull request", steps: ["pr"], showsStep: false },
];

// The column of a card on the step `stand`, as its row gives it, or Not
// started for a step in no column.
export function columnOf(stand) {
  return COLUMNS.find((c) => c.steps.includes(stand)) ?? COLUMNS[0];
}

// The buttons that show the cards as a list or as a board, the one shown
// pressed, each carrying its view for app.js.
export function cardsToggle(board) {
  const button = (view, label, on) => `<button type="button" class="toggle" data-view="${view}" aria-pressed="${on}">${label}</button>`;
  return `<div class="view-toggle" role="group" aria-label="Show the cards as">${button("list", "List", !board)}` +
    `${button("board", "Board", board)}</div>`;
}

// A pill for each space, as cardsBySpace gives them, `spaces`, in their
// order, each carrying its space for app.js, those in `picked` pressed.
export function spacePills(spaces, picked = new Set()) {
  if (!spaces.length) return "";
  return `<div class="pills" role="group" aria-label="Spaces">${spaces.map((s) =>
    `<button type="button" class="pill" data-pill="${escape(s.space)}" aria-pressed="${picked.has(s.space)}">${escape(s.space)}</button>`)
    .join("")}</div>`;
}

// A card on the board, in the column `column`: a button that opens its view,
// as its row in the list does, with its name (cardName), its space, and
// where it stands (lineOf), its step left out in a column that does not show
// it, and under it the buttons that start, resume or close it, or the pick
// of the machine to start it on while `picking` is its key, as under its row
// (actsHtml). The card whose view is open, `open` {space, card}, is marked
// as its row is.
function boardCard(r, column, acting, open, picking = null) {
  const opened = isOpenRow(r, open);
  return `<li><button type="button" class="board-card${opened ? " open" : ""}"${opened ? ' aria-current="true"' : ""}${cardData(r)}>` +
    `${cardName(r)}<span class="board-space">${escape(r.space)}</span>` +
    `<span class="line">${lineOf(column.showsStep ? r : { ...r, stand: null })}</span></button>${actsHtml({ ...r, depth: 0 }, acting, picking)}</li>`;
}

// Every space's cards as a board, from the same spaces, `spaces`, as
// cardsBySpace gives them, and the same `acting`, `away`, `open`, `off` and
// `picking` as cardList takes: above it, the line of each machine the page does not
// read (offLines), and under the name of each space that has any, what is
// said of it (spaceSaid); then a column for each of COLUMNS, with its name
// and how many cards it holds, which shows even with none. Each card is in
// the column of the step it stands on (columnOf), each space's in the list's
// order, the spaces in theirs. Only the spaces in `picked` show, or every
// space while none is picked. A picked space that is not among `spaces`, as
// one only a machine out of reach has, counts for nothing, as it has no
// pill to show it picked or to unpick it, so that the board never filters
// by a space no pill shows: with none of the picked spaces among them, every
// space shows. It moves no card: nothing on it can be dragged.
export function cardBoard(spaces, acting = new Map(), away = new Map(), picked = new Set(), open = null, off = [], picking = null) {
  const offs = offLines(off);
  if (!spaces.length) return [...offs, '<p class="nothing">No open cards.</p>'].join("\n");
  const chosen = spaces.filter((s) => picked.has(s.space));
  const shown = chosen.length ? chosen : spaces;
  const said = shown.map((s) => [s, spaceSaid(s, acting, away)]).filter(([, lines]) => lines.length)
    .map(([s, lines]) => `<section class="space-cards"><h3 class="space-name">${escape(s.space)}</h3>${lines.join("")}</section>`);
  const columns = COLUMNS.map((column) => {
    const rows = shown.flatMap((s) => s.rows.filter((r) => columnOf(r.stand) === column));
    return `<section class="board-column"><h3 class="board-heading">${escape(column.name)} <span class="count">${rows.length}</span></h3>` +
      `${rows.length ? `<ul class="cards">${rows.map((r) => boardCard(r, column, acting, open, picking)).join("")}</ul>` : ""}</section>`;
  });
  return [...offs, ...said, `<div class="board">${columns.join("")}</div>`].join("\n");
}

// --- the sidebar ----------------------------------------------------------------

// The window the sidebar always shows in, beside the main pane, from 1024
// pixels wide, as on a laptop, each scrolling on its own. style.css's @media
// block lays them out with this query, and app.js reads it with matchMedia,
// to close the drawer as the window crosses it, and to show the cards as a
// board until List or Board is tapped. Below it, as on a phone, the sidebar
// is a drawer, hidden until the menu button at the top of the page opens it.
export const WIDE = "(min-width: 1024px)";

// The swipes that open and close the drawer in a narrow window, in pixels:
// one that opens it starts `from` to `to` in from the left edge, leaving the
// strip at the very edge to the browser, whose swipe from there is back, as
// in Safari on an iPhone, or the system's, as on Android with gesture
// navigation; and either moves at least `far` across. The numbers are a
// starting point, to be checked by hand on a real phone.
export const SWIPE = { from: 24, to: 80, far: 60 };

// What a touch does to the drawer, from where it started, `start` {x, y},
// and where it is now, `now` {x, y}, in the window's pixels, and whether the
// drawer is open, `open`: "open" for a closed drawer, when it started SWIPE's
// from to to pixels in from the left edge and moved at least SWIPE's far
// right; "close" for an open drawer, when it moved at least far left; null
// for any other touch. Either moves more across than down, so that a scroll
// down the page opens and closes nothing.
export function swipeOf(start, now, open) {
  const across = now.x - start.x;
  if (Math.abs(across) <= Math.abs(now.y - start.y)) return null;
  if (!open && start.x >= SWIPE.from && start.x <= SWIPE.to && across >= SWIPE.far) return "open";
  if (open && across <= -SWIPE.far) return "close";
  return null;
}

// The views the main pane shows one at a time, other than the questions at
// the page's bare address and a card's view at its own: the cards, and this
// machine's strip, each at #<view>.
export const VIEWS = new Set(["cards", "machine"]);

// The states a session's icon tells apart (stateOf), each [its name in
// words, its glyph], which style.css colours by its class.
const STATES = new Map([
  ["stuck", ["Stuck", "!"]], ["parked", ["Parked", "‖"]], ["waiting", ["Waiting on you", "?"]], ["working", ["Working", "●"]],
]);

// The state of a session, a card's row with its agent running or parked, as
// cardsBySpace gives it, `r`, for its icon, by the log's mark first, as the
// card list colours the row: "stuck", for a row the log marks stuck, as one
// whose step failed; "working" for one it marks working, parked or not, as
// a card whose pr step waits on its checks or on the slice below is parked,
// which waits on nothing of the human's; "parked", with no agent until the
// human answers; "waiting", on the human, with its agent in its tab, for a
// row the log marks needs-human or ready; and "working" for any other.
export function stateOf(r) {
  if (r?.mark === "stuck") return "stuck";
  if (r?.mark === "working") return "working";
  if (r?.parked === true) return "parked";
  if (r?.mark === "needs-human" || r?.mark === "ready") return "waiting";
  return "working";
}

// The sessions, every card with an agent running or parked, from the spaces
// cardsBySpace gives, `spaces`, by machine, each {machine, rows}: the
// machine its log row is from, the machine that holds it, or the page's own,
// `me`, or null until its name is read, as with one machine merged names
// none. The page's own come first, then the others by name, and each
// machine's rows in the log's order of need, then by ID (`order`'s idOrder,
// the card list's order.js), across its spaces.
export function sessions(spaces, order, me = null) {
  const by = new Map();
  for (const s of Array.isArray(spaces) ? spaces : []) {
    for (const r of Array.isArray(s?.rows) ? s.rows : []) {
      if (!r.running && !r.parked) continue;
      const machine = r.logMachine ?? r.machine ?? (has(me) ? me : null);
      if (!by.has(machine)) by.set(machine, []);
      by.get(machine).push(r);
    }
  }
  const mine = (m) => (m === null || m === me ? 0 : 1);
  return [...by].map(([machine, rows]) => ({
    machine, rows: rows.sort((a, b) => (a.need ?? 9) - (b.need ?? 9) || order.idOrder(a.id, b.id)),
  })).sort((a, b) => mine(a.machine) - mine(b.machine) || byName(a, b));
}

// A session's button, `r` a row of sessions, carrying its card for app.js
// as a card's row does, and marked when its card's view is open, `open`
// {space, card}: the icon for its state (stateOf), with the state's name
// and the row's word, as "Waiting on you: Merge?", on hover and for a
// screen reader, then its ID, its title and, in small type, its space.
function sessionHtml(r, open) {
  const [name, glyph] = STATES.get(stateOf(r));
  const said = escape(has(r.word) && r.word !== name ? `${name}: ${r.word}` : name);
  return `<li><button type="button" class="session"${isOpenRow(r, open) ? ' aria-current="true"' : ""}${cardData(r)}>` +
    `<span class="state ${stateOf(r)}" role="img" title="${said}" aria-label="${said}">${glyph}</span> ` +
    `<span class="id">${escape(r.id)}</span>${r.title ? ` <span class="title">${escape(r.title)}</span>` : ""} ` +
    `<span class="space">${escape(r.space)}</span></button></li>`;
}

// The sidebar's entries, each a button carrying the view it opens for
// app.js, the one the main pane shows, `view`, marked as the current page:
// Needs you, with how many questions wait (waiting), `count`, or none until
// they are read, null; the sessions, as sessions gives them, `groups`, under
// a heading for each machine, named, or This machine until the page's own
// name is read, with the open card's session marked, `open` {space, card},
// or a line that says there are none, or nothing until the log is read,
// null; Cards; and one named for the page's machine, `machine`, or This
// machine until its name is read, which opens its strip. While a card's
// view shows, no entry is marked.
export function sideHtml(view, count = null, machine = null, groups = null, open = null) {
  const entry = (go, label) => `<li><button type="button" class="side-entry" data-go="${go}"` +
    `${view === go ? ' aria-current="page"' : ""}>${label}</button></li>`;
  const n = Number.isInteger(count) ? ` <span class="count">${count}</span>` : "";
  const named = (m) => (has(m) ? `<span class="machine">${escape(m)}</span>` : "This machine");
  const listed = !Array.isArray(groups) ? ""
    : `<li class="sessions"><section aria-label="Sessions">${groups.length
      ? groups.map((g) => `<h2 class="side-heading">${named(g.machine)}</h2>` +
        `<ul class="session-list">${g.rows.map((r) => sessionHtml(r, open)).join("")}</ul>`).join("")
      : '<p class="note">No sessions running or parked.</p>'}</section></li>`;
  return `<ul class="side-list">${entry("asks", `Needs you${n}`)}${listed}${entry("cards", "Cards")}` +
    `${entry("machine", named(machine))}</ul>`;
}

// --- a card's view --------------------------------------------------------------

// The address in the page of what the main pane shows, which the browser's
// back and forward go through: #cards or #machine for a view of VIEWS,
// {view}, and for a card's view #card/<space>/<card> for the page's own
// machine's card, or #card/<machine>/<space>/<card> for one another machine
// has, whose view is read from that machine. And what an address names:
// {view} for a view of VIEWS, the card, {space, card}, with its machine,
// {machine, space, card}, when it names one, or null for the questions, as
// at the bare address, or for an address that names nothing.
export const hashOf = (at) => (VIEWS.has(at?.view) ? `#${at.view}`
  : `#card/${has(at.machine) ? `${encodeURIComponent(at.machine)}/` : ""}${encodeURIComponent(at.space)}/${encodeURIComponent(at.card)}`);
export function targetOf(hash) {
  const said = String(hash ?? "");
  if (VIEWS.has(said.slice(1)) && said.startsWith("#")) return { view: said.slice(1) };
  const m = /^#card\/(?:([^/]+)\/)?([^/]+)\/([^/]+)$/.exec(said);
  if (!m) return null;
  try {
    const at = { space: decodeURIComponent(m[2]), card: decodeURIComponent(m[3]) };
    if (m[1] === undefined) return at;
    const machine = decodeURIComponent(m[1]);
    return has(machine) ? { machine, ...at } : null;
  } catch {
    return null;
  }
}

const has = (v) => typeof v === "string" && v.trim() !== "";
const isObject = (v) => Boolean(v) && typeof v === "object" && !Array.isArray(v);

// How long ago a time ocnus gives in UTC was, at `now`, as the opened agent
// says it: just now, then in whole minutes, hours or days.
function ago(at, now) {
  const ms = Date.parse(String(at ?? ""));
  if (!Number.isFinite(ms)) return "";
  const s = Math.max(0, Math.floor((now - ms) / 1000));
  if (s < 60) return "just now";
  if (s < 3600) return `${Math.floor(s / 60)}m ago`;
  if (s < 86400) return `${Math.floor(s / 3600)}h ago`;
  return `${Math.floor(s / 86400)}d ago`;
}

// A time ocnus gives in UTC, to the minute, as 2026-12-08 09:00 UTC.
function utc(at) {
  const m = /^(\d{4}-\d{2}-\d{2})T(\d{2}:\d{2})/.exec(String(at ?? ""));
  return m ? `${m[1]} ${m[2]} UTC` : String(at ?? "");
}

// What was read of one part of a card's view, `name`, from `detail`, as
// app.js keeps it, {state, data, error}: the part's JSON, or a line that says
// what ocnus said of it, or that it is being read.
function partOf(detail, name) {
  const v = detail?.data?.[name];
  if (isObject(v) && has(v.error)) return { said: v.error };
  if (isObject(v)) return { data: v };
  if (detail?.state === "failed") return { said: detail.error };
  return { reading: true };
}

const said = (text) => `<p class="said">${escape(text)}</p>`;
const READING = '<p class="note">Reading…</p>';

// The brief: Task, So far and Now, with how long ago it was made, and
// Refresh, which reads the card again and makes a new brief, and takes no tap
// while a brief is read or made. While one is made it says so, in place of
// the last; while the first is read it says that; and when none could be
// given, what ocnus said.
function briefOf(brief, now) {
  const busy = !brief || brief.state === "reading";
  const b = isObject(brief?.data) ? brief.data : null;
  let body = "";
  if (busy) body = `<p class="note">${brief?.refresh ? "Making a brief…" : "Reading the brief…"}</p>`;
  else {
    if (brief.state === "failed") body += said(brief.error);
    if (b && has(b.task)) {
      body += (b.at ? `<p class="note">made ${escape(ago(b.at, now))}</p>` : "") +
        [["Task", b.task], ["So far", b.so_far], ["Now", b.now]].filter(([, v]) => has(v))
          .map(([label, v]) => `<p><span class="label">${label}:</span> ${escape(v)}</p>`).join("");
    } else if (b && has(b.why)) body += said(b.why);
  }
  return '<section class="box brief"><div class="box-head"><h3>Brief</h3>' +
    `<button type="button" class="answer" data-refresh=""${busy ? " disabled" : ""}>Refresh</button></div>${body}</section>`;
}

// What a hand-off says: its question, its answer or why it failed, as its
// status has one, else its summary.
function handoffText(h) {
  if (h.status === "needs-human" && has(h.question)) return h.question;
  if (h.status === "answered" && has(h.answer)) return h.answer;
  if (h.status === "failed" && has(h.reason)) return h.reason;
  return has(h.summary) ? h.summary : "";
}

const item = (cls, clock, kind, what) =>
  `<li${cls ? ` class="${cls}"` : ""}><span class="clock">${escape(clock)}</span> <span class="kind">${escape(kind)}</span>` +
  `${what ? ` <span class="what">${escape(what)}</span>` : ""}</li>`;

// One time the card was in a step, as `task events` gives it: its name, and
// that it is under way, then its events and the hand-offs recorded in it, in
// the order they came, the hand-offs from the card's log. A step whose events
// were not recorded says so.
function stepOf(g, handoffs) {
  const rows = [
    ...(Array.isArray(g.events) ? g.events : []).filter(isObject)
      .map((e) => ({ at: String(e.at ?? ""), html: item("", e.clock ?? "", e.kind ?? "", e.text ?? "") })),
    ...handoffs.filter((h) => h.step === g.step && h.run === g.run && String(h.at) > String(g.start) && String(h.at) <= String(g.end))
      .map((h) => ({ at: String(h.at), html: item("handoff", h.clock ?? "", h.label ?? h.step, handoffText(h)) })),
  ].sort((a, b) => (a.at < b.at ? -1 : a.at > b.at ? 1 : 0));
  const head = `<h4>${escape(g.step)}${Number(g.run) > 1 ? ` · run ${escape(g.run)}` : ""}` +
    `${g.open === true ? ' <span class="under-way">under way</span>' : ""}</h4>`;
  return `<section class="step-group">${head}` +
    `${g.recorded === false ? '<p class="nothing">Not recorded.</p>' : ""}` +
    `${rows.length ? `<ol class="events">${rows.map((r) => r.html).join("")}</ol>` : g.recorded === false ? "" : '<p class="nothing">Nothing yet.</p>'}` +
    "</section>";
}

// What the card's agent did, step by step, oldest first, from its events and
// its log.
function didOf(detail) {
  const events = partOf(detail, "events");
  const log = partOf(detail, "log");
  let body;
  if (events.reading) body = READING;
  else if (events.said !== undefined) body = said(events.said);
  else {
    const steps = (Array.isArray(events.data.steps) ? events.data.steps : []).filter(isObject);
    const handoffs = (Array.isArray(log.data?.steps) ? log.data.steps : []).filter(isObject);
    body = steps.length ? steps.map((g) => stepOf(g, handoffs)).join("") : '<p class="nothing">No step has started.</p>';
  }
  return `<section class="box did"><h3>What its agent did</h3>${body}</section>`;
}

// The card's text from Linear: its status, type and parent, a link to it,
// its description and its comments, oldest first, each as text.
function linearOf(detail) {
  const part = partOf(detail, "linear");
  let link = "";
  let body;
  if (part.reading) body = READING;
  else if (part.said !== undefined) body = said(part.said);
  else {
    const k = part.data;
    if (/^https?:\/\//.test(String(k.url ?? ""))) {
      link = `<a class="answer" href="${escape(k.url)}" target="_blank" rel="noopener noreferrer">Open</a>`;
    }
    const line = [k.status?.name, k.type, k.parent?.id ? `sub-issue of ${k.parent.id} ${k.parent.title ?? ""}`.trim() : ""]
      .filter(has).map(escape).join(" · ");
    const comments = (Array.isArray(k.comments) ? k.comments : []).filter(isObject);
    body = (line ? `<p class="line">${line}</p>` : "") +
      (has(k.description) ? `<div class="body">${escape(k.description)}</div>` : "") +
      (comments.length ? `<h4>Comments</h4><ol class="comments">${comments.map((c) =>
        `<li><p class="by">${escape(c.author ?? "")} · ${escape(utc(c.createdAt))}</p><div class="body">${escape(c.body ?? "")}</div></li>`).join("")}</ol>` : "");
  }
  return `<section class="box linear"><div class="box-head"><h3>In Linear</h3>${link}</div>${body}</section>`;
}

// How often app.js reads the open card's agent's terminal again, so that a
// change in its tab shows within 10 seconds.
export const SCREEN_MS = 5000;

// What the agent is doing, after "Its agent is", as `task screen` gives it
// in seen, the word card_seen gives (cli/lib/agents.sh).
const SEEN = new Map([
  ["idle", "idle"], ["done", "done with its turn"], ["working", "working"], ["blocked", "blocked, waiting on you"],
  ["error", "stopped on an error"],
]);

// The form that types the human's message into the agent's tab, through
// app.js's tell and /api/tell, built as a question's box for the human's
// own words is: its textarea, #tell-text, Send, #tell-send, Retry, #retry,
// and what became of the message sent last, #tell-said, which app.js fills
// (tellOf). It is in the terminal's box, under the screen (SCREEN_BOX),
// drawn hidden, and app.js's drawScreen shows it only while the box shows a
// screen: so not while no agent runs in the card's tab, nor while the
// server refused the screen, as it does for a device that is not the Mac's
// own, which it refuses a message too. Retry, drawn hidden too, types
// continue into the agent's tab the same way, and drawScreen shows it only
// while the screen shows and says the agent stopped on an error, after
// which Claude Code waits at its prompt for a message to try again.
const TELL_FORM = '<form class="words tell" id="tell" hidden>' +
  '<textarea name="message" id="tell-text" rows="2" aria-label="A message to its agent" placeholder="A message to its agent, as if typed in its tab"></textarea>' +
  '<button type="submit" class="answer" id="tell-send">Send</button>' +
  '<button type="button" class="answer" id="retry" hidden>Retry</button><div id="tell-said"></div></form>';

// The box of the agent's terminal in a card's view, which cardView draws
// empty, whatever the screen, so that the view's HTML does not change as the
// screen does. app.js's drawScreen fills it, and fills it again at each
// read: what is said of the terminal in #screen-said, and the screen in the
// <pre> #screen-text, as text, which it shows once there is one, with the
// form under it that sends the agent a message (TELL_FORM). So the <pre>
// stays the same element from one read to the next, scrolled sideways as
// far as it was, nothing else in the view is drawn again for a read, and
// what is typed in the form is left as it was.
const SCREEN_BOX = '<section class="box terminal"><h3>Its terminal</h3><div id="screen-said"></div>' +
  `<pre class="screen" id="screen-text" hidden></pre>${TELL_FORM}</section>`;

// The terminal's part of the view of a card another machine has, `machine`,
// in place of SCREEN_BOX: the page's server never passes on a read of its
// terminal, or a message to its agent, Retry's included, which answer the
// Mac's own login alone (server.mjs), so they show on that machine's own
// page.
const elsewhereBox = (machine) => '<section class="box terminal"><h3>Its terminal</h3>' +
  `<p class="note elsewhere">Its terminal, the box that messages its agent and Retry show on ${escape(machine)}'s own page.</p></section>`;

// What the open card's agent's terminal shows, as /api/screen gives it from
// `task screen --json`, `screen` as app.js keeps it, {state: "read" |
// "failed" | "refused", data, at, error}, or null until the first read has
// ended, and `now` the time how long ago it was read is told from, as the
// two parts of the terminal's box (SCREEN_BOX): {said, text}. `said` is the
// HTML above the screen, and `text` the screen as text, for the <pre> that
// scrolls sideways within itself, or null for none. It is the screen under
// what the agent is doing and how long ago it was read; or that its agent is
// not running, with no screen, when no agent runs in its tab; or, for a
// request the server refused, as it does for a device that is not the Mac's
// own, the server's why alone, with no screen. A read that failed says what
// was said, over the screen read last, which says how long ago that was.
export function screenOf(screen, now = Date.now()) {
  if (!screen) return { said: '<p class="note">Reading its terminal…</p>', text: null };
  if (screen.state === "refused") return { said: said(screen.error), text: null };
  const s = isObject(screen.data) ? screen.data : null;
  let head = screen.state === "failed" ? said(screen.error) : "";
  if (s && typeof s.text === "string") {
    const read = ago(screen.at, now);
    head += `<p class="note">Its agent is ${escape(SEEN.get(s.seen) ?? "doing what Herdr cannot tell")}` +
      `${read ? ` · read ${escape(read)}` : ""}</p>`;
    return { said: head, text: s.text };
  }
  if (s) head += '<p class="note">Its agent is not running, so it has no terminal to show.</p>';
  return { said: head, text: null };
}

// What became of the human's message to the open card's agent, `told` as
// app.js keeps it, {state: "sending" | "sent" | "failed", text, error}, or
// null before one is sent, as the form under its terminal shows it
// (TELL_FORM): {said, sending}. `said` is the HTML under Send: that it is
// being sent, that it was sent, with its text, or what ocnus or the server
// said when it was not, the message being kept in the box then to send
// again. `sending` is true while it is being sent, when Send takes no tap.
export function tellOf(told) {
  if (!told) return { said: "", sending: false };
  if (told.state === "sending") return { said: '<p class="note">Sending…</p>', sending: true };
  if (told.state === "sent") return { said: `<p class="note sent">✓ Sent: ${escape(told.text)}</p>`, sending: false };
  return { said: said(told.error), sending: false };
}

// The parts of a card's view, `at` {space, card}, in order, each [name,
// HTML]: back, ← Needs you, which goes back to the questions; head, the card, with where
// it stands as its row in the list says, `row`, or null; screen, the box of
// its agent's terminal (SCREEN_BOX), which app.js fills, or for a card
// another machine has that the page reads, `at` {machine, space, card}, that
// its terminal, the box that messages its agent and Retry show on that
// machine's own page (elsewhereBox), the head naming the machine; brief, its brief;
// did, what its agent did; and linear, its text from Linear. `detail` is what
// /api/card gave, and `brief` what /api/brief gave, each as app.js keeps it,
// {state: "reading" | "read" | "failed", data, error}, or null before it is
// asked for, and `now` the time the brief's age is told from, each read from
// that machine for a card another machine has (app.js). Opened without its
// machine, a card another machine holds (awayOf, or merged's held), `away`,
// has back, head, with its space and ID alone, and away, which machine holds
// it, and nothing more, and so does an open card no machine holds that only
// other machines list (merged's held), whose away says which machines list
// it, and a card opened with a machine the page does not read, {machine,
// unread: true}, whose away says so. app.js puts in
// the page again only the parts that changed, so that the head, whose time
// changes at each read of the log while an agent works, or the brief, whose
// age changes each minute, is drawn again alone, and the terminal's box, and
// what is tapped or selected in another part, are left as they are.
export function cardParts(at, row, detail, brief, now = Date.now(), away = new Map()) {
  const back = ["back", '<button type="button" class="answer back" data-back="">← Needs you</button>'];
  const from = has(at.machine) ? at.machine : null;
  const where = `<p class="where">${from ? `<span class="machine">${escape(from)}</span> ` : ""}` +
    `<span class="space">${escape(at.space)}</span> <span class="id">${escape(at.card)}</span></p>`;
  const held = from ? null : away?.get(`${at.space}/${up(at.card)}`);
  if (held) {
    const on = Array.isArray(held.listed) ? held.listed.map(String) : [];
    const says = held.machine === null
      ? `No machine holds ${up(at.card)}, and only ${on.join(" and ")} ${on.length === 1 ? "lists" : "list"} it, so this machine leaves it alone.`
      : held.unread
        ? `This page does not read ${held.machine}, so ${up(at.card)}'s view shows on ${held.machine}'s own page.`
        : held.released
        ? `${held.machine} has released ${up(at.card)} in Linear, and it has not been picked up here, so this machine leaves it alone.`
        : `${held.machine} holds ${up(at.card)} in Linear, so this machine leaves it alone.`;
    return [back, ["head", `<header class="card-head">${where}</header>`], ["away", `<p class="note away">${escape(says)}</p>`]];
  }
  const linear = partOf(detail, "linear").data;
  const title = has(linear?.title) ? linear.title : row?.title ?? "";
  return [
    back,
    ["head", `<header class="card-head">${where}${title ? `<h2 class="card-title">${escape(title)}</h2>` : ""}` +
      `${row ? `<p class="line">${lineOf(row)}</p>` : ""}</header>`],
    ["screen", from ? elsewhereBox(from) : SCREEN_BOX],
    ["brief", briefOf(brief, now)],
    ["did", didOf(detail)],
    ["linear", linearOf(detail)],
  ];
}

// A card's view as HTML, from its parts as cardParts gives them: each part
// in an element of its own, #view-<name>, which app.js puts the part in
// again alone when it changes, and which lays out nothing (.view-part, in
// style.css), so that the parts are laid out as if it were not there.
export function partsView(parts) {
  return `<div class="opened">${parts.map(([name, html]) => `<div class="view-part" id="view-${name}">${html}</div>`).join("")}</div>`;
}

// A card's view as HTML, as cardParts and partsView make it, from what
// cardParts takes.
export function cardView(at, row, detail, brief, now = Date.now(), away = new Map()) {
  return partsView(cardParts(at, row, detail, brief, now, away));
}

// --- the other machines' pages -----------------------------------------------

// How often app.js reads the other machines again, so that a page that
// starts or stops serving on one shows within a minute.
export const MACHINES_MS = 30000;

// The address of another machine's page, as `ocnus web machines` gives it:
// https at its name on the tailnet, and nothing after the slash. Nothing else
// becomes a link, such as a javascript: or an http:// address.
const PAGE_URL = /^https:\/\/[a-z0-9-]+(\.[a-z0-9-]+)*\/$/;

// The buttons beside the machine's name at the top of the page, one for each
// other machine whose ocnus page has been found on the tailnet, from what
// /api/machines gives, `machines` {machines: [{machine, url, serving}]},
// ordered by name, and none for the page's own, `machine`. A machine whose
// page serves is a link to it, in the same tab. One whose page does not is
// its name, dimmed, with "not serving" under it, and no link, so that a tap
// on it opens nothing. Empty when there is no other machine.
export function machineLinks(machines, machine) {
  const all = isObject(machines) && Array.isArray(machines.machines) ? machines.machines : [];
  return all
    .filter((m) => isObject(m) && has(m.machine) && m.machine !== machine)
    .sort((a, b) => (a.machine < b.machine ? -1 : a.machine > b.machine ? 1 : 0))
    .map((m) => {
      const name = `<span class="machine-name">${escape(m.machine)}</span>`;
      if (m.serving !== true) return `<span class="machine-link off">${name}<span class="machine-off">not serving</span></span>`;
      if (typeof m.url !== "string" || !PAGE_URL.test(m.url)) return `<span class="machine-link">${name}</span>`;
      return `<a class="machine-link" href="${escape(m.url)}">${name}</a>`;
    })
    .join("");
}

// --- this machine's strip -----------------------------------------------------

// How often app.js reads this machine's strip again, as it reads the
// questions.
export const HOST_MS = 5000;

// One run's row, as the Test runs section draws it in Herdr
// (herdr/mods/test-runs/main.js), in the words `tests ls` says it in: its
// name, its card or its folder's, what it is doing, with its mark after it,
// how long ago it started, its wait for a turn included, and the processors
// it holds, with what the mark means as the row's title.
function testRun(r) {
  return `<li class="test-run"${has(r.tip) ? ` title="${escape(r.tip)}"` : ""}>` +
    `<span class="name">${escape(r.name)}</span> <span class="doing">${escape(r.doing)}</span>` +
    `${has(r.mark) ? ` <span class="mark">${escape(r.mark)}</span>` : ""}` +
    ` <span class="age">${escape(r.age)} ago</span> <span class="holds">${escape(r.holds)} processors</span></li>`;
}

// The pressures macOS has, which Herdr's Memory section colours green,
// yellow and red: style.css gives each class its colour, and pressure-unknown
// is muted, as Herdr draws a reading whose pressure it cannot name.
const PRESSURES = new Set(["normal", "warning", "critical"]);

// One figure of the strip: what it is, then its value, which wraps as one.
const figure = (what, value, kind = "") =>
  `<span class="figure${kind ? ` ${kind}` : ""}"><span class="what">${escape(what)}</span> ${escape(value)}</span>`;

// A part of the strip that could not be read, and why.
const figureProblem = (what, why) => `<span class="figure-problem">Could not read the ${escape(what)}: ${escape(why)}</span>`;

// A part of /api/host's reading: "read" when it is a reading, with the
// numbers given, "error" with why when it is {error}, and "none" when it is
// neither.
function hostPart(part, ...numbers) {
  if (isObject(part) && has(part.error)) return { state: "error", why: part.error };
  if (isObject(part) && numbers.every((n) => Number.isFinite(part[n]))) return { state: "read" };
  return { state: "none", why: "the page's server did not give it." };
}

// The CPU and memory figures of a strip, as Herdr's CPU and Memory sections
// write them, with the same code, the two mods' reading.js, `cpu` and
// `memory`, which the server serves as /cpu.js and /memory.js: CPU and the
// share in use, then MEM and memory used out of the Mac's total, coloured by
// the pressure, then what the claude processes hold and the swap in use, in
// GB. A part that could not be read says so, and why, in its place: once for
// both, when both could not be read for the same reason. Nothing when the
// reading has neither part.
function hostFigures(host, cpu, memory) {
  if (!isObject(host) || (!("cpu" in host) && !("memory" in host))) return "";
  const c = hostPart(host.cpu, "user", "sys");
  const m = hostPart(host.memory, "total", "used");
  const parts = [];
  if (c.state !== "read" && m.state !== "read" && c.why === m.why) {
    parts.push(figureProblem("CPU or the memory", c.why));
  } else {
    parts.push(c.state === "read" ? figure("CPU", `${cpu.inUse(host.cpu)}%`) : figureProblem("CPU", c.why));
    if (m.state === "read") {
      const r = host.memory;
      const pressure = PRESSURES.has(r.pressure) ? r.pressure : "unknown";
      parts.push(figure("MEM", `${memory.gb(r.used)} ${memory.outOf(r.total)}`, `pressure-${pressure}`),
        figure("claude", memory.gb(r.claude)), figure("swap", memory.gb(r.swap)));
    } else {
      parts.push(figureProblem("memory", m.why));
    }
  }
  return `<p class="host-figures">${parts.join(" ")}</p>`;
}

// A machine's strip, the main pane's view of this machine, from what
// /api/host gives, `host` {machine, cpu, memory, tests}. It names the
// reading's machine only when that is not the page's own, `machine`, as
// /api/machine gives it, or null before it is read, since the top of the
// page names that one already: so a strip of another machine's can go under
// this one. Then its CPU and memory figures (hostFigures), written with
// `cpu` and `memory`, the CPU and Memory mods' reading.js. Then one line of
// its test runs, from `tests ls --json`: how many are going and how
// many wait for a turn, with how `ocnus tests` is set, share or queue, or
// tests ls's note when none is going. A run is waiting while its state is
// wait, and going in any other: share, jobs, turn or fast. The line is a
// button, which app.js opens and folds, and `open` shows a row for each run
// under it, in the order tests ls gives them, which is the order they
// started. With no run going there is nothing to open, so it takes no tap.
// When the test runs could not be read, the line says so, and why, in
// place of the button.
export function hostStrip(host, machine, open = false, cpu = null, memory = null) {
  const named = has(host?.machine) && has(machine) && host.machine !== machine
    ? `<p class="host-name">${escape(host.machine)}</p>` : "";
  const figures = hostFigures(host, cpu, memory);
  const tests = host?.tests;
  const runs = isObject(tests) && Array.isArray(tests.runs) ? tests.runs.filter(isObject) : null;
  if (!runs) {
    const why = isObject(tests) && has(tests.error) ? tests.error : "ocnus did not give them.";
    return `${named}${figures}<p class="tests-problem">Could not read the test runs: ${escape(why)}</p>`;
  }
  const waiting = runs.filter((r) => r.state === "wait").length;
  const said = runs.length ? `Tests: ${runs.length - waiting} going, ${waiting} waiting` : has(tests.note) ? tests.note : "No test runs going";
  const line = has(tests.tests) ? `${said} · ${tests.tests}` : said;
  return [
    named,
    figures,
    `<button type="button" class="tests-line" data-tests="" aria-expanded="${Boolean(open && runs.length)}"${runs.length ? "" : " disabled"}>`,
    `${escape(line)}</button>`,
    open && runs.length ? `<ol class="test-runs">${runs.map(testRun).join("")}</ol>` : "",
  ].join("");
}

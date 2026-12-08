// The web page's own code: it reads the questions from the server every
// ASKS_MS and the cards' titles every CARDS_MS, and draws them with view.js.
// Each read starts ASKS_MS after the last one started, or at once when it
// took longer, and at once when the page shows again, as when the phone is
// woken, so a question asked or answered anywhere shows within 10 seconds.
// A read that fails leaves the list as it was, and says why above it.
//
// A click on a question's button or row, or Send under its own words, posts
// the answer to the server, which runs `ocnus task answer` (server.mjs), as
// the Needs you mod runs it. Each question has its own state, by keyOf:
// from the click it shows the choice as sending and takes no second answer;
// once ocnus has taken it, ✓ Sent and the choice, until ocnus no longer
// lists the question; and when ocnus refused it, or it could not be sent,
// what was said, with its buttons, rows or box back. The questions are read
// again as soon as an answer has ended.
//
// Merge and allow from now on are hard to take back, so their buttons send
// nothing: each opens a confirm in place of the question's buttons, which
// names what it covers (view.js). Confirm there sends the answer with
// "confirmed": true, which the server needs for either, and Cancel puts the
// buttons back and sends nothing.
import { ASKS_MS, CARDS_MS, gone, heading, list, titlesOf } from "./view.js";

// Every request to /api/ carries it, or the server refuses it (server.mjs).
const HEADERS = { "X-Ocnus-Web": "1" };

let asks = null;
let titles = new Map();
let problem = null;
let readAt = null;
let timer = null;
let busy = false;
let again = false; // read again once the read under way ends
let shown = null; // the list's HTML as it was last put in the page
// What became of each answer given, by keyOf: {state: "sending" | "sent" |
// "failed", label, said}.
const given = new Map();
// The own words typed in each question's box and not sent yet, by keyOf, so
// that a redraw keeps them.
const drafts = new Map();
// The answer whose confirm is open for each question, by keyOf: merge or
// allow from now on, until it is confirmed or cancelled.
const confirming = new Map();

// What the server answers at path, as JSON, or an Error with what it said.
async function read(path, init = {}) {
  let r;
  try {
    r = await fetch(path, { ...init, headers: { ...HEADERS, ...init.headers }, cache: "no-store" });
  } catch (e) {
    throw new Error(`could not reach the page's server: ${e?.message ?? e}`);
  }
  const body = await r.json().catch(() => null);
  if (!r.ok) throw new Error(body?.error ?? `the server answered ${r.status}.`);
  return body;
}

// The key of a question's article in the page, as keyOf gives it.
const keyOfArticle = (a) => `${a.dataset.space}/${a.dataset.card}/${a.dataset.question}`;

// The list, put in the page only when it has changed, so that a box being
// typed in is left alone. When it has, each box gets its own words back, and
// the one being typed in its caret.
function drawList() {
  const html = list(asks, titles, given, confirming);
  if (html === shown) return;
  const el = document.getElementById("list");
  const active = document.activeElement;
  const typing = active instanceof HTMLTextAreaElement && el.contains(active)
    ? { key: keyOfArticle(active.closest("article")), start: active.selectionStart, end: active.selectionEnd } : null;
  el.innerHTML = html;
  shown = html;
  for (const box of el.querySelectorAll("textarea")) {
    const key = keyOfArticle(box.closest("article"));
    box.value = drafts.get(key) ?? "";
    if (typing?.key === key) {
      box.focus();
      box.setSelectionRange(typing.start, typing.end);
    }
  }
}

function draw() {
  document.getElementById("heading").textContent = asks ? heading(asks) : "Needs you";
  document.getElementById("status").textContent = problem
    ? `Could not read the questions: ${problem}`
    : readAt ? `Read at ${readAt.toLocaleTimeString()}` : "Reading…";
  document.getElementById("status").className = problem ? "problem" : "";
  if (asks) drawList();
}

// A question ocnus no longer lists, in a space whose questions it read, takes
// what became of its answer, and its own words, with it (view.js's gone). One
// still being sent keeps it until its answer has ended, and so does each
// question of a space ocnus could not list this time, which may still wait.
function forget() {
  for (const key of gone(asks, given.keys())) if (given.get(key).state !== "sending") given.delete(key);
  for (const key of gone(asks, drafts.keys())) drafts.delete(key);
  for (const key of gone(asks, confirming.keys())) confirming.delete(key);
}

async function readAsks() {
  if (busy) {
    again = true;
    return;
  }
  busy = true;
  clearTimeout(timer);
  const start = Date.now();
  try {
    asks = await read("/api/asks");
    problem = null;
    readAt = new Date();
    forget();
  } catch (e) {
    problem = e?.message ?? String(e);
  } finally {
    busy = false;
  }
  draw();
  if (again) {
    again = false;
    timer = setTimeout(readAsks, 0);
  } else {
    timer = setTimeout(readAsks, Math.max(0, ASKS_MS - (Date.now() - start)));
  }
}

async function readTitles() {
  try {
    titles = titlesOf(await read("/api/cards"));
    draw();
  } catch {
    // The list shows without titles, or with the last ones read.
  }
  setTimeout(readTitles, CARDS_MS);
}

// Answer the question of the article with the answer, shown as label, by
// posting it to /api/answer, with "confirmed": true when it comes from a
// confirm. A question being sent, or sent, takes no second answer.
async function answer(article, value, label, confirmed = false) {
  const key = keyOfArticle(article);
  const was = given.get(key)?.state;
  if (was === "sending" || was === "sent") return;
  confirming.delete(key);
  given.set(key, { state: "sending", label });
  draw();
  try {
    await read("/api/answer", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        space: article.dataset.space, card: article.dataset.card, question: article.dataset.question, answer: value,
        ...(confirmed ? { confirmed: true } : {}),
      }),
    });
    given.set(key, { state: "sent", label });
    drafts.delete(key);
  } catch (e) {
    given.set(key, { state: "failed", label, said: e?.message ?? String(e) });
  }
  draw();
  readAsks();
}

const listEl = document.getElementById("list");
// A button that answers sends its answer, and one of a confirm's Confirm
// sends it confirmed. Merge and Allow from now on open their confirm, and
// Cancel closes it, each sending nothing.
listEl.addEventListener("click", (e) => {
  const button = e.target.closest("button[data-answer], button[data-confirm], button[data-cancel]");
  const article = button?.closest("article");
  if (!article) return;
  if (button.dataset.confirm !== undefined) {
    confirming.set(keyOfArticle(article), button.dataset.confirm);
    draw();
  } else if (button.dataset.cancel !== undefined) {
    confirming.delete(keyOfArticle(article));
    draw();
  } else {
    answer(article, button.dataset.answer, button.dataset.label, button.dataset.confirmed === "true");
  }
});
listEl.addEventListener("submit", (e) => {
  e.preventDefault();
  const article = e.target.closest("article");
  const words = String(e.target.elements.words?.value ?? "").trim();
  if (article && words) answer(article, words, words);
});
listEl.addEventListener("input", (e) => {
  const article = e.target.closest("article");
  if (e.target instanceof HTMLTextAreaElement && article) drafts.set(keyOfArticle(article), e.target.value);
});

document.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "visible") readAsks();
});

readAsks();
readTitles();

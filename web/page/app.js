// The web page's own code: it reads the questions from the server every
// ASKS_MS and the cards' titles every CARDS_MS, and draws them with view.js.
// Each read starts ASKS_MS after the last one started, or at once when it
// took longer, and at once when the page shows again, as when the phone is
// woken, so a question asked or answered anywhere shows within 10 seconds.
// A read that fails leaves the list as it was, and says why above it.
import { ASKS_MS, CARDS_MS, heading, list, titlesOf } from "./view.js";

// Every request to /api/ carries it, or the server refuses it (server.mjs).
const HEADERS = { "X-Ocnus-Web": "1" };

let asks = null;
let titles = new Map();
let problem = null;
let readAt = null;
let timer = null;
let busy = false;

// What the server answers at path, as JSON, or an Error with what it said.
async function read(path) {
  const r = await fetch(path, { headers: HEADERS, cache: "no-store" });
  const body = await r.json().catch(() => null);
  if (!r.ok) throw new Error(body?.error ?? `the server answered ${r.status}.`);
  return body;
}

function draw() {
  document.getElementById("heading").textContent = asks ? heading(asks) : "Needs you";
  document.getElementById("status").textContent = problem
    ? `Could not read the questions: ${problem}`
    : readAt ? `Read at ${readAt.toLocaleTimeString()}` : "Reading…";
  document.getElementById("status").className = problem ? "problem" : "";
  if (asks) document.getElementById("list").innerHTML = list(asks, titles);
}

async function readAsks() {
  if (busy) return;
  busy = true;
  clearTimeout(timer);
  const start = Date.now();
  try {
    asks = await read("/api/asks");
    problem = null;
    readAt = new Date();
  } catch (e) {
    problem = e?.message ?? String(e);
  } finally {
    busy = false;
  }
  draw();
  timer = setTimeout(readAsks, Math.max(0, ASKS_MS - (Date.now() - start)));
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

document.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "visible") readAsks();
});

readAsks();
readTitles();

// The mark of the card list on the row of a card on this machine's test fast
// track. It is apart from main.js, and imports nothing, so that the tests can
// run it with node (test/handoff-cards.sh), as order.js, search.js and
// machines.js are. So it uses only what any JavaScript has: nothing of
// Herdr's, and nothing of node's.
//
// main.js reads `ocnus tests fast --json` on each look, every 2 seconds, as
// the Test runs mod reads `tests ls --json`, and passes what shape() and
// board() give through markFast() before a search narrows it, so that the
// mark is in Agents, Linear and Machines, and on the Dashboard, from one
// place. The list is this machine's, "fast" in its settings file, so a card
// another machine holds is marked when it is on this machine's list, and its
// tooltip says the mark does not tell whether that machine has it on its own.
// While test runs share the processors, the fast track changes nothing, so
// the mark is dimmed, and its tooltip says so. When the list can't be read,
// as from an ocnus too old to give it, no row is marked.

// The mark's words, which a search finds, as it finds the rest of what a row
// shows (search.js).
const MARK = "fast track";

// What `tests fast --json` printed, parsed, as `{ cards, share }`: the IDs on
// the fast track in upper case, and whether test runs share the processors,
// which they do unless the setting is queue, as test/run.sh reads it. Null
// when it has no list of cards, as an old ocnus's usage text or what is not
// JSON at all, so that nothing is marked.
export function fastOf(got) {
  if (!got || typeof got !== "object" || !Array.isArray(got.fast)) return null;
  return { cards: got.fast.filter((c) => typeof c === "string" && c !== "").map((c) => c.toUpperCase()),
    share: got.tests !== "queue" };
}

// The machine that holds the row `r`'s card and has not released it, as
// main.js's awayRow gives its pick, or null.
function holder(r) {
  const p = r?.pick;
  return p && p.released !== true && typeof p.machine === "string" && p.machine !== "" ? p.machine : null;
}

// What the mark on the row `r` says when its pointer rests on it, from the
// fast track `fast`: what the fast track does for the card, that the list is
// this machine's on a card another machine holds, that it changes nothing
// while test runs share, and the command that takes the card off it.
function tipOf(r, fast) {
  const id = r.id;
  const parts = [`${id} is on this machine's test fast track: a test run in its task that names areas skips the queue.`];
  const by = holder(r);
  if (by) {
    parts.push(`The list is this machine's, so this does not say whether ${by}, which holds ${id}, has it on its fast track.`);
  }
  if (fast.share) parts.push("Test runs share the processors now, so the fast track changes nothing until: ocnus tests queue.");
  parts.push(`Take it off with: ocnus tests fast ${id} off`);
  return parts.join(" ");
}

// Whether the row `r` is a card's: a card's row or a parent's, and not a
// machine's head, No machine, No parent card or a line about a space.
const isCard = (r) => typeof r?.id === "string" && r.id !== "" && !r.loose && !r.note && !r.machine;

// The rows `rows` of a view, with the row of every card on the fast track
// `fast` marked: `fast` as its words, `fastTip`, what its tooltip says, and
// `fastDim` while test runs share. IDs match whatever their case. Every other
// row is the one given, and with no fast track, as when it can't be read, the
// rows are given back as they are. The rows given are left as they were.
export function markFast(rows, fast) {
  const list = Array.isArray(rows) ? rows : [];
  if (!fast || !Array.isArray(fast.cards) || fast.cards.length === 0) return list;
  const on = new Set(fast.cards.map((c) => String(c).toUpperCase()));
  return list.map((r) => (isCard(r) && on.has(r.id.toUpperCase())
    ? { ...r, fast: MARK, fastTip: tipOf(r, fast), fastDim: fast.share === true }
    : r));
}

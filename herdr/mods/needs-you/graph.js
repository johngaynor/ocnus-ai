// The graph Needs you shows in a space while no question waits: the space's
// cards in flight, and the Todo cards that wait on them, in one lane for each
// machine that holds a card. main.js draws it from what graphOf() gives,
// placing each lane and each card where it says. It imports nothing, and
// reads nothing of the process it runs in, so that node runs it in the tests
// (test/needs-you.sh), as Herdr does.
//
// It works from what `ocnus task ls <space> --json` prints: `machine`, this
// machine's name, and `statuses`, each with its `type` and its `cards`, each
// card with its `id`, `title`, `holder` (`machine`, `released`, `step`) and
// `blockedBy` (each with its `id` and `status.type`).
//   - A machine holds a card while its holder has not released it, the rule
//     of holderOf() in the card list's machines.js, copied here, since a mod
//     imports only its own files.
//   - A card is in flight when it has a holder, held or released, or its
//     status's type is `started`.
//   - The graph shows the cards in flight, and the cards in a status of type
//     `unstarted` with an open blocker, one not `completed` or `canceled`,
//     in flight. With the Backlog control on, the option `backlog`, it also
//     shows the cards not in flight in a status of type `backlog` or
//     `triage`, each marked faint.
//   - A card goes in the lane of the machine that holds it. A card no
//     machine holds that has not started goes in the lane of the machine
//     that holds its first open blocker, this machine's first. A faint card
//     with no open blocker goes in Incoming. Every other card goes in No
//     machine.
//   - The lanes come top to bottom: this machine's, always, even with no
//     card, then the other machines' by name, then No machine, when it has
//     a card, then Incoming, when it has a card. With no name for this
//     machine, the machines come by name.
//   - In a lane, a card's layer is one more than its deepest open blocker in
//     that lane, so that the cards that wait sit below what they wait on.
//     Each layer starts a row of its own, its cards in flight first, then by
//     ID, the highest number first, as the card list has them, at most
//     PER_ROW to a row, and more wrap onto another row.
//   - Each card has its place: x and w in percent of the graph's width, and
//     y and h in px from the graph's top, so that main.js can place it, as
//     trace.js places its bars, and the arrows of a later card can join two.

// What a lane's header and a card take, in px.
export const HEAD_PX = 26;
export const NODE_PX = 48;
const ROW_GAP_PX = 6;
const LANE_PAD_PX = 6;
const LANE_GAP_PX = 10;
// How many cards a row holds, so that the graph fits the column's width.
const PER_ROW = 2;
// The lane of the cards no machine holds, and its title.
export const NO_MACHINE = "No machine";
// The lane of the faint cards that wait on nothing, and its title.
export const INCOMING = "Incoming";

const CLOSED = new Set(["completed", "canceled"]);
// The types of status whose cards the Backlog control adds.
const INCOMING_TYPES = new Set(["backlog", "triage"]);
// The key of the Incoming lane among the machines' names.
const IN = Symbol(INCOMING);

// The machine that holds the card `k`, as `task ls` gives its holder, or null
// when none does: no holder, or one that has released it.
export function holderOf(k) {
  const h = k?.holder;
  return h && typeof h.machine === "string" && h.machine !== "" && h.released !== true ? h.machine : null;
}

// Whether the card `k`, in a status of type `type`, is in flight: it has a
// holder, held or released, or it has started.
export function inFlight(k, type) {
  const h = k?.holder;
  return Boolean(h && typeof h.machine === "string" && h.machine !== "") || type === "started";
}

// A card ID's team key and number.
function idParts(id) {
  const text = String(id ?? "").toUpperCase();
  const m = text.match(/^(.*)-([0-9]+)$/);
  return m ? [m[1], Number(m[2])] : [text, 0];
}
// By team key, the highest first, then by number, the highest first.
function cardOrder(a, b) {
  const [ka, na] = idParts(a.id);
  const [kb, nb] = idParts(b.id);
  if (ka !== kb) return ka < kb ? 1 : -1;
  return nb - na;
}

// The graph of `listing`, as `task ls <space> --json` prints it, with `me`,
// this machine's name, or null, and `backlog`, whether the Backlog control
// is on, off by default:
//   { lanes: [{ machine, title, word, count, y, h }], nodes: [{ id, title,
//     step, started, flight, faint, lane, layer, row, col, x, w, y, h }], h }
// A lane's machine is null for No machine and for Incoming, its word "this
// machine" for this machine's, and its count how many of its cards show. A
// node's lane is the index of its lane, its step the holder's step or null,
// started whether its status's type is `started`, and faint whether the
// Backlog control added it. The listing is left as it is.
export function graphOf(listing, { me = null, backlog = false } = {}) {
  const cards = new Map();
  for (const s of Array.isArray(listing?.statuses) ? listing.statuses : []) {
    for (const k of Array.isArray(s?.cards) ? s.cards : []) {
      if (typeof k?.id !== "string" || k.id === "") continue;
      const id = k.id.toUpperCase();
      if (!cards.has(id)) cards.set(id, { k, id, type: String(s.type ?? "") });
    }
  }
  const flying = new Set([...cards.values()].filter((c) => inFlight(c.k, c.type)).map((c) => c.id));
  // The open blockers of a card, by ID, in the order Linear gives them.
  const blockers = (c) => (Array.isArray(c.k.blockedBy) ? c.k.blockedBy : [])
    .filter((b) => typeof b?.id === "string" && !CLOSED.has(b.status?.type))
    .map((b) => b.id.toUpperCase());
  // The cards the Backlog control adds, by ID.
  const faint = new Set(backlog === true
    ? [...cards.values()].filter((c) => !flying.has(c.id) && INCOMING_TYPES.has(c.type)).map((c) => c.id)
    : []);
  const shown = [...cards.values()].filter((c) => flying.has(c.id) || faint.has(c.id)
    || (c.type === "unstarted" && blockers(c).some((b) => flying.has(b))));

  // Each card's lane, by its machine's name, or null for No machine, or IN
  // for Incoming.
  const laneOf = new Map();
  for (const c of shown) {
    let m = holderOf(c.k);
    if (m === null && c.type !== "started") {
      const held = blockers(c).map((b) => (cards.has(b) ? holderOf(cards.get(b).k) : null)).filter((x) => x !== null);
      m = held.includes(me) ? me : held[0] ?? null;
      if (m === null && faint.has(c.id) && blockers(c).length === 0) m = IN;
    }
    laneOf.set(c.id, m);
  }
  const machines = [...new Set([...laneOf.values()].filter((m) => typeof m === "string" && m !== me))].sort();
  const names = [...(typeof me === "string" && me !== "" ? [me] : []), ...machines];
  if ([...laneOf.values()].includes(null)) names.push(null);
  if ([...laneOf.values()].includes(IN)) names.push(IN);

  // A card's layer: one more than its deepest open blocker in its lane.
  const layers = new Map();
  const layerOf = (c, seen) => {
    if (layers.has(c.id)) return layers.get(c.id);
    let deepest = -1;
    for (const b of blockers(c)) {
      if (seen.has(b) || !laneOf.has(b) || laneOf.get(b) !== laneOf.get(c.id)) continue;
      deepest = Math.max(deepest, layerOf(cards.get(b), new Set([...seen, b])));
    }
    layers.set(c.id, deepest + 1);
    return deepest + 1;
  };
  for (const c of shown) layerOf(c, new Set([c.id]));

  const lanes = [];
  const nodes = [];
  let y = 0;
  for (const name of names) {
    const mine = shown.filter((c) => laneOf.get(c.id) === name);
    const lane = lanes.length;
    let row = 0;
    const depths = [...new Set(mine.map((c) => layers.get(c.id)))].sort((a, b) => a - b);
    for (const layer of depths) {
      const at = mine.filter((c) => layers.get(c.id) === layer)
        .sort((a, b) => (flying.has(b.id) - flying.has(a.id)) || cardOrder(a, b));
      at.forEach((c, i) => {
        const r = row + Math.floor(i / PER_ROW);
        const col = i % PER_ROW;
        const h = c.k.holder;
        nodes.push({
          id: c.k.id, title: typeof c.k.title === "string" ? c.k.title : "",
          step: h && typeof h.step === "string" && h.step !== "" ? h.step : null,
          started: c.type === "started", flight: flying.has(c.id), faint: faint.has(c.id),
          lane, layer, row: r, col,
          x: (col * 100) / PER_ROW, w: 100 / PER_ROW,
          y: y + HEAD_PX + r * (NODE_PX + ROW_GAP_PX), h: NODE_PX,
        });
      });
      row += Math.ceil(at.length / PER_ROW);
    }
    const h = HEAD_PX + row * (NODE_PX + ROW_GAP_PX) + LANE_PAD_PX;
    lanes.push({
      machine: typeof name === "string" ? name : null, title: name === IN ? INCOMING : name ?? NO_MACHINE,
      word: name !== null && name === me ? "this machine" : "",
      count: mine.length, y, h,
    });
    y += h + LANE_GAP_PX;
  }
  return { lanes, nodes, h: lanes.length ? y - LANE_GAP_PX : 0 };
}

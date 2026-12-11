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
//   - With the Scope control on This machine, the option `scope` set to
//     `mine`, only this machine's lane shows, and Incoming: the cards of
//     the other machines' lanes and of No machine do not show, so that a
//     blocker among them of a card that shows is a stub, as below. With
//     no name for this machine, every lane shows, as with `all`, the
//     default.
//   - The lanes come top to bottom: this machine's, always, even with no
//     card, then the other machines' by name, then No machine, when it has
//     a card, then Incoming, when it has a card. With no name for this
//     machine, the machines come by name.
//   - In a lane, a card's layer is one more than its deepest open blocker in
//     that lane, so that the cards that wait sit below what they wait on.
//     Each layer starts a row of its own, its cards in flight first, then by
//     ID, the highest number first, as the card list has them, at most
//     PER_ROW to a row, and more wrap onto another row.
//   - Each card has its place: x and w in percent of the width the cards
//     take, the graph's less its gutter, and y and h in px from the graph's
//     top, so that main.js can place it, as trace.js places its bars.
//   - An open blocker of a shown card that the graph does not show, such as
//     a Backlog card with the Backlog control off or a card of another
//     team, is a stub, a faint node, so that no arrow points at nothing: in
//     a strip at the top of the lane of the first card it blocks, with its
//     ID, and its machine when one holds it.
//   - Each open blocker of a shown card has an edge to it, from the blocker's
//     node or its stub. An edge from the row right above, in the same
//     lane and column, drops straight down, from the bottom of the blocker
//     to the top of the card. Every other edge, across lanes, past a layer
//     or between columns, runs out of the blocker's right side into the
//     gutter on the graph's right, on a track of its own, then along to the
//     card and into its right side, so that no edge crosses a card. Where a
//     card sits beside it on its right, it goes through the gap between the
//     two and the gap between the rows, above or below.
//   - An edge is its segments, each across or down, and its head, the tip
//     of its arrow and which way it points. A place across is [p, d]: p
//     percent of the width the cards take, and d px on from there, since the
//     cards' places are in percent and the gaps between them in px.
//   - A click on a card this machine holds opens its agent, as a click on
//     its row in the card list does, and resumes it first when it is parked,
//     as `ocnus task log <space> --json` says (clickOf). Every other card,
//     and every stub, has no click.

// What a lane's header, a card and a stub take, in px.
export const HEAD_PX = 26;
export const NODE_PX = 48;
export const STUB_PX = 24;
// The room main.js leaves round each card's border in its place, in px, so
// that an edge meets the border.
export const PAD_PX = 6;
// Where an edge leaves a card and where it comes in, in px from its top: a
// second edge into one card comes in ENTRY_STEP_PX lower, and so on, closer
// together when more come in, so that each comes in ENTRY_END_PX or more
// above the card's bottom.
const EXIT_PX = 16;
const ENTRY_PX = 30;
const ENTRY_STEP_PX = 5;
const ENTRY_END_PX = 4;
// The gutter's tracks: TRACK_PX apart, the first at the cards' right edge,
// with GUTTER_END_PX after the last, and the gutter at most GUTTER_MAX_PX
// wide, the tracks closer together when there are more.
const TRACK_PX = 6;
const GUTTER_END_PX = 6;
const GUTTER_MAX_PX = 60;
// Where, from the gap between two cards in a row, an edge goes down to the
// gap between the rows: out on the right of it, in on the left.
const LANE_OUT_PX = 3;
// How far apart the edges that run along one gap between rows are: each
// has a line of its own there, and the gap grows by CHANNEL_PX for each
// edge after the first.
const CHANNEL_PX = 4;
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
// this machine's name, or null, `backlog`, whether the Backlog control is
// on, off by default, and `scope`, the Scope control's choice, `mine` for
// this machine's lane and Incoming alone, or `all`, the default:
//   { lanes: [{ machine, title, word, count, y, h }], nodes: [{ id, title,
//     step, started, flight, faint, stub, machine, lane, layer, row, col,
//     x, w, y, h }], edges: [{ from, to, drop, track, segs: [{ x1, y1, x2,
//     y2 }], head: { x, y, dir } }], gutter, h }
// A lane's machine is null for No machine and for Incoming, its word "this
// machine" for this machine's, and its count how many of its cards show,
// stubs aside. A node's lane is the index of its lane, its step the holder's
// step or null, started whether its status's type is `started`, and faint
// whether the Backlog control added it. A stub, the faint node of a blocker
// the graph does not otherwise show, has stub true, its layer -1 and its
// machine the one that holds it, or null.
// An edge goes from a blocker's ID to the ID of the card it blocks; drop
// says it drops straight down, and track is its gutter track, or null. Each
// of its segments runs across or down from (x1, y1) to (x2, y2), x1 and x2
// each [p, d] as above, and its head's tip is at (x, y), pointing "down" or
// "left". gutter is how wide the gutter is, in px: 0 with no edge in it, so
// that the cards take the graph's width. The listing is left as it is.
export function graphOf(listing, { me = null, backlog = false, scope = "all" } = {}) {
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
  let shown = [...cards.values()].filter((c) => flying.has(c.id) || faint.has(c.id)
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
  // With the Scope control on This machine, the cards of every other lane
  // but Incoming are not shown.
  if (scope === "mine" && typeof me === "string" && me !== "") {
    shown = shown.filter((c) => laneOf.get(c.id) === me || laneOf.get(c.id) === IN);
    for (const id of [...laneOf.keys()]) if (laneOf.get(id) !== me && laneOf.get(id) !== IN) laneOf.delete(id);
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

  // The stubs: each open blocker of a shown card that is not shown itself,
  // in the lane of the first card it blocks, lane by lane.
  const stubIn = new Map();
  for (const name of names) {
    for (const c of shown) {
      if (laneOf.get(c.id) !== name) continue;
      for (const b of blockers(c)) if (!laneOf.has(b) && !stubIn.has(b)) stubIn.set(b, name);
    }
  }

  // Each lane's nodes by row and column, the stubs' strip first, then each
  // layer's rows; place() then gives the lanes and the nodes their places
  // down, with the edges.
  const lanes = [];
  const nodes = [];
  const rowsOf = [];
  for (const name of names) {
    const mine = shown.filter((c) => laneOf.get(c.id) === name);
    const lane = lanes.length;
    const rows = [];
    // The strip of stubs, by ID, the highest number first.
    const stubs = [...stubIn].filter(([, m]) => m === name).map(([b]) => ({ id: b }))
      .sort(cardOrder);
    stubs.forEach(({ id }, i) => {
      const col = i % PER_ROW;
      const k = cards.get(id)?.k;
      nodes.push({
        id: k?.id ?? id, title: typeof k?.title === "string" ? k.title : "",
        step: null, started: false, flight: false, faint: false, stub: true, machine: k ? holderOf(k) : null,
        lane, layer: -1, row: rows.length + Math.floor(i / PER_ROW), col,
        x: (col * 100) / PER_ROW, w: 100 / PER_ROW, y: 0, h: STUB_PX,
      });
    });
    for (let i = 0; i < Math.ceil(stubs.length / PER_ROW); i++) rows.push(STUB_PX);
    const depths = [...new Set(mine.map((c) => layers.get(c.id)))].sort((a, b) => a - b);
    for (const layer of depths) {
      const at = mine.filter((c) => layers.get(c.id) === layer)
        .sort((a, b) => (flying.has(b.id) - flying.has(a.id)) || cardOrder(a, b));
      at.forEach((c, i) => {
        const col = i % PER_ROW;
        const h = c.k.holder;
        nodes.push({
          id: c.k.id, title: typeof c.k.title === "string" ? c.k.title : "",
          step: h && typeof h.step === "string" && h.step !== "" ? h.step : null,
          started: c.type === "started", flight: flying.has(c.id), faint: faint.has(c.id), stub: false,
          machine: holderOf(c.k), lane, layer, row: rows.length + Math.floor(i / PER_ROW), col,
          x: (col * 100) / PER_ROW, w: 100 / PER_ROW, y: 0, h: NODE_PX,
        });
      });
      for (let i = 0; i < Math.ceil(at.length / PER_ROW); i++) rows.push(NODE_PX);
    }
    lanes.push({
      machine: typeof name === "string" ? name : null, title: name === IN ? INCOMING : name ?? NO_MACHINE,
      word: name !== null && name === me ? "this machine" : "",
      count: mine.length, y: 0, h: 0,
    });
    rowsOf.push(rows);
  }
  const { edges, gutter, h } = place(lanes, rowsOf, nodes,
    (n) => (n.stub ? [] : blockers(cards.get(n.id.toUpperCase()))));
  return { lanes, nodes, edges, gutter, h };
}

// Gives each of `lanes` and `nodes`, as graphOf() has them, its place down,
// with the height of each lane's rows in `rowsOf`, and works out the edges
// between the nodes, from each node's open blockers, by ID, as `blockersOf`
// gives them. Gives the edges, how wide the gutter is and how tall the
// graph is. A gap between two rows of a lane, or above its first row or
// below its last, holds a line for each edge that runs along it, out of a
// card with another beside it or into one, and grows for the second and
// each one after, so that no two edges share a line there.
function place(lanes, rowsOf, nodes, blockersOf) {
  const byId = new Map(nodes.map((n) => [n.id.toUpperCase(), n]));
  // Whether a node has another beside it on its right, in its row.
  const beside = (n) => nodes.some((o) => o.lane === n.lane && o.row === n.row && o.col > n.col);
  const right = (n) => n.x + n.w;
  // The edges, and the ones that run along each gap, by lane and the row
  // under the gap: rowsOf[lane].length for the gap under the last row.
  const all = [];
  const gaps = new Map();
  const along = (lane, row, e) => {
    const key = `${lane}/${row}`;
    if (!gaps.has(key)) gaps.set(key, []);
    gaps.get(key).push(e);
  };
  const into = new Map();
  for (const n of nodes) {
    for (const b of new Set(blockersOf(n))) {
      const f = byId.get(b);
      if (!f || f === n) continue;
      if (f.lane === n.lane && f.col === n.col && n.row === f.row + 1) {
        all.push({ f, n, drop: true });
        continue;
      }
      const e = { f, n, drop: false, k: into.get(n) ?? 0 };
      into.set(n, e.k + 1);
      if (beside(f)) along(f.lane, f.row + 1, e);
      if (beside(n)) along(n.lane, n.row, e);
      all.push(e);
    }
  }
  // The places down: each gap's lines, then the row under it.
  const lineAt = new Map();
  let y = 0;
  lanes.forEach((lane, l) => {
    lane.y = y;
    const rows = rowsOf[l];
    const tops = [];
    let above = y + HEAD_PX - ROW_GAP_PX;
    for (let r = 0; r <= rows.length; r++) {
      const runs = gaps.get(`${l}/${r}`) ?? [];
      runs.forEach((e, i) => lineAt.set(`${l}/${r}/${all.indexOf(e)}`, above + ROW_GAP_PX / 2 + i * CHANNEL_PX));
      const room = ROW_GAP_PX + Math.max(0, runs.length - 1) * CHANNEL_PX;
      if (r === rows.length) {
        lane.h = above + room + LANE_PAD_PX - y;
        break;
      }
      tops.push(above + room);
      above = tops[r] + rows[r];
    }
    for (const n of nodes) if (n.lane === l) n.y = tops[n.row];
    y += lane.h + LANE_GAP_PX;
  });
  const line = (lane, row, e) => lineAt.get(`${lane}/${row}/${all.indexOf(e)}`);
  // Where each edge through the gutter leaves its blocker and comes in.
  const through = all.filter((e) => !e.drop);
  for (const e of through) {
    const { f, n } = e;
    const c = into.get(n);
    const step = c > 1 ? Math.min(ENTRY_STEP_PX, (n.h - ENTRY_PX - ENTRY_END_PX) / (c - 1)) : 0;
    e.out = f.y + (f.stub ? f.h / 2 : EXIT_PX);
    e.inn = n.y + ENTRY_PX + e.k * step;
  }
  // Each edge through the gutter has a track of its own, the shortest
  // nearest the cards, so that fewer cross.
  const order = through.map((e, i) => i)
    .sort((a, b) => Math.abs(through[a].inn - through[a].out) - Math.abs(through[b].inn - through[b].out) || a - b);
  const t = through.length;
  const step = t > 1 ? Math.min(TRACK_PX, (GUTTER_MAX_PX - GUTTER_END_PX) / (t - 1)) : TRACK_PX;
  const gutter = t ? (t - 1) * step + GUTTER_END_PX : 0;
  const edges = all.filter((e) => e.drop).map(({ f, n }) => {
    const x = [n.x + n.w / 2, 0];
    return { from: f.id, to: n.id, drop: true, track: null,
      segs: [{ x1: x, y1: f.y + f.h, x2: x, y2: n.y }], head: { x, y: n.y, dir: "down" } };
  });
  order.forEach((i, track) => {
    const e = through[i];
    const { f, n, out, inn } = e;
    const gx = [100, track * step];
    const pts = [[[right(f), -PAD_PX], out]];
    if (beside(f)) {
      const below = line(f.lane, f.row + 1, e);
      pts.push([[right(f), LANE_OUT_PX], out], [[right(f), LANE_OUT_PX], below], [gx, below]);
    } else pts.push([gx, out]);
    if (beside(n)) {
      const above = line(n.lane, n.row, e);
      pts.push([gx, above], [[right(n), -LANE_OUT_PX], above], [[right(n), -LANE_OUT_PX], inn]);
    } else pts.push([gx, inn]);
    pts.push([[right(n), -PAD_PX], inn]);
    edges.push({ from: f.id, to: n.id, drop: false, track, segs: segsOf(pts), head: { x: [right(n), -PAD_PX], y: inn, dir: "left" } });
  });
  // In the order of the nodes they go to, then of their blockers.
  const at = new Map(nodes.map((n, i) => [n.id, i]));
  edges.sort((a, b) => at.get(a.to) - at.get(b.to) || at.get(a.from) - at.get(b.from));
  return { edges, gutter, h: lanes.length ? y - LANE_GAP_PX : 0 };
}

// A place across before another: by percent, then by px.
function before(a, b) {
  return a[0] !== b[0] ? a[0] < b[0] : a[1] < b[1];
}

// The segments of a path through `pts`, each [[p, d], y], each with its
// lesser end first, and none of no length.
function segsOf(pts) {
  const segs = [];
  for (let i = 1; i < pts.length; i++) {
    let [[xa, ya], [xb, yb]] = [pts[i - 1], pts[i]];
    if (xa[0] === xb[0] && xa[1] === xb[1] && ya === yb) continue;
    if (before(xb, xa) || ya > yb) [[xa, ya], [xb, yb]] = [[xb, yb], [xa, ya]];
    segs.push({ x1: xa, y1: ya, x2: xb, y2: yb });
  }
  return segs;
}

// What a click on the card `n`, a node graphOf() gives, does, from `agents`,
// the cards `ocnus task log <space> --json` lists, each with its `card`,
// `running` and `parked`, as the card list reads them, and `me`, this
// machine's name: "resume" for a card this machine holds that is parked,
// which is resumed and then opened, "open" for one whose agent is running,
// which opens it, and null for every other card: another machine's, one no
// machine holds, one of this machine's with no agent here, and a stub.
export function clickOf(n, agents, me) {
  if (typeof me !== "string" || me === "" || n?.stub === true || n?.machine !== me || !Array.isArray(agents)) return null;
  const id = String(n.id ?? "").toUpperCase();
  const a = agents.find((c) => String(c?.card ?? "").toUpperCase() === id);
  if (a?.parked === true) return "resume";
  if (a?.running === true) return "open";
  return null;
}

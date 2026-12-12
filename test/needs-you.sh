# Tests for the graph the Needs you mod (herdr/mods/needs-you) shows in a
# space while no question waits: the space's cards in flight, and the Todo
# cards that wait on them, in a lane for each machine. Which cards show, in
# which lane, and where each goes, are worked out in graph.js, which imports
# nothing, so node runs it here. What main.js draws and when it reads the
# cards are read from its source, in test/asks.sh, since only Herdr can run
# it. Sourced by test/run.sh.

# node, which runs graph.js: the binary of the one on the PATH the run starts
# with, as test/memory.sh finds it. setup narrows the PATH to /usr/bin and
# /bin, where node rarely is. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# graph_js <checks>: what node prints for the checks, which are JavaScript
# run after graph.js as one module, so they call what it exports by name,
# with `card` and `listing` to build a `task ls --json` listing from short
# rows. Fails, saying why, when there is no node or no graph.js.
#   card(id, type, holder, blockers, title): holder is null, a machine's
#     name, or "-<name>" for a holder that has released it, at the step
#     build; blockers is a list of "<ID>" or "<ID>:<status type>", started
#     when no type is given.
#   listing(me, cards): the listing, its statuses in the order the cards
#     first name their types.
graph_js() {
  local f=$ROOT/herdr/mods/needs-you/graph.js
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run graph.js"; return 1; }
  [ -f "$f" ] || { echo "there is no herdr/mods/needs-you/graph.js"; return 1; }
  { cat "$f"; cat <<'EOF'
const card = (id, type, holder = null, blockers = [], title = `${id} title`) => ({ type, k: {
  id, title,
  holder: holder === null ? null : { machine: holder.replace(/^-/, ""), released: holder.startsWith("-"), step: "build" },
  blockedBy: blockers.map((b) => ({ id: b.split(":")[0], status: { type: b.split(":")[1] ?? "started" } })),
} });
const listing = (me, cards) => {
  const statuses = [];
  for (const c of cards) {
    let s = statuses.find((x) => x.type === c.type);
    if (!s) statuses.push(s = { name: c.type, type: c.type, cards: [] });
    s.cards.push(c.k);
  }
  return { machine: me, statuses };
};
EOF
  printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# --- the lanes ----------------------------------------------------------------

# The graph has a lane for each machine that holds a card: this machine's
# first, marked this machine, even when it holds no card, then the others
# by name, then No machine, last and only when it has a card. Each lane says
# how many of its cards show. A card a machine has released, or that no
# machine holds and has started, goes in No machine. A Todo card no machine
# holds goes in the lane of the machine that holds its first open blocker,
# this machine's first, and in No machine when no machine holds one. With
# no name for this machine, the machines come by name, and none is marked.
# The lanes stack top to bottom, each below the last, and the graph is as
# tall as they are, so that it reads in the column's width with no sideways
# scrolling.
case_graph_lanes() {
  local out want
  out=$(graph_js '
const show = (g) => g.lanes.map((l, i) => `${l.title}${l.word ? `(${l.word})` : ""}:${l.count}[` +
  g.nodes.filter((n) => n.lane === i).map((n) => n.id).join(" ") + "]").join(" ") || "none";
const rows = [
  ["me holds none", "mac-m", [card("A-1", "started", "mac-b")]],
  ["two others", "mac-m", [card("A-1", "started", "mac-c"), card("A-2", "started", "mac-b"), card("A-3", "started", "mac-m")]],
  ["released", "mac-m", [card("A-1", "started", "-mac-b"), card("A-2", "unstarted", "-mac-m")]],
  ["no one holds", "mac-m", [card("A-1", "started"), card("A-2", "started", "mac-m")]],
  ["waits on b", "mac-m", [card("A-1", "started", "mac-b"), card("A-2", "unstarted", null, ["A-1"])]],
  ["waits on me first", "mac-m", [card("A-1", "started", "mac-b"), card("A-3", "started", "mac-m"),
    card("A-2", "unstarted", null, ["A-1", "A-3"])]],
  ["waits on no machine", "mac-m", [card("A-1", "started"), card("A-2", "unstarted", null, ["A-1"])]],
  ["no name", null, [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-b"), card("A-3", "started")]],
  ["nothing", "mac-m", []],
];
for (const [name, me, cards] of rows) console.log(`${name}: ${show(graphOf(listing(me, cards), { me }))}`);
const g = graphOf(listing("mac-m", [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-b"),
  card("A-3", "started", "mac-b"), card("A-4", "started", "mac-b")]), { me: "mac-m" });
const stacked = g.lanes.every((l, i) => i === 0 ? l.y === 0 : l.y > g.lanes[i - 1].y + g.lanes[i - 1].h);
const inside = g.nodes.every((n) => n.x >= 0 && n.x + n.w <= 100 && n.y >= g.lanes[n.lane].y + HEAD_PX
  && n.y + n.h <= g.lanes[n.lane].y + g.lanes[n.lane].h);
const last = g.lanes[g.lanes.length - 1];
console.log("stacked:", stacked, "inside:", inside, "tall:", g.h === last.y + last.h);
console.log("empty:", graphOf(listing("mac-m", []), { me: null }).h, JSON.stringify(graphOf(null).lanes));') ||
    { fail "$out"; return; }
  want='me holds none: mac-m(this machine):0[] mac-b:1[A-1]
two others: mac-m(this machine):1[A-3] mac-b:1[A-2] mac-c:1[A-1]
released: mac-m(this machine):0[] No machine:2[A-2 A-1]
no one holds: mac-m(this machine):1[A-2] No machine:1[A-1]
waits on b: mac-m(this machine):0[] mac-b:2[A-1 A-2]
waits on me first: mac-m(this machine):2[A-3 A-2] mac-b:1[A-1]
waits on no machine: mac-m(this machine):0[] No machine:2[A-1 A-2]
no name: mac-b:1[A-2] mac-m:1[A-1] No machine:1[A-3]
nothing: mac-m(this machine):0[]
stacked: true inside: true tall: true
empty: 0 []'
  [ "$out" = "$want" ] || fail "graph.js did not put the cards in their lanes as it should. It gave:
$out
and not:
$want"
}

# --- the cards ----------------------------------------------------------------

# The graph shows the cards in flight, those with a holder, held or
# released, or whose status has started, and the Todo cards with an open
# blocker in flight. A Backlog card, a Todo card that waits on nothing in
# flight, and a Todo card whose only blocker in flight is done or canceled
# do not show. Each card has its ID, its title, its step, from its holder,
# or none, and whether its status has started. In a lane, a card's layer is
# one more than its deepest open blocker in that lane, so a card that waits
# sits below what it waits on, each layer on rows of its own, its cards in
# flight first, then by ID, the highest number first, at most two to a row,
# side by side, and more on the next row. graph.js imports nothing and
# reads nothing of the process it runs in, so that node runs it as Herdr
# does, and leaves the listing as it was.
case_graph_nodes() {
  local out want
  out=$(graph_js '
const show = (g) => g.nodes.map((n) => `${n.id}@${n.lane}/${n.layer}/${n.row}/${n.col}` +
  `${n.step ? `:${n.step}` : ""}${n.started ? ":started" : ""}${n.flight ? "" : ":waits"}`).join(" ") || "none";
const rows = [
  ["which show", [card("A-1", "backlog"), card("A-2", "unstarted"), card("A-3", "unstarted", null, ["A-9:completed"]),
    card("A-4", "started"), card("A-5", "unstarted", null, ["A-4"]), card("A-6", "unstarted", null, ["A-2:unstarted"]),
    card("A-7", "unstarted", "mac-m"), card("A-8", "backlog", "-mac-b")]],
  ["a chain", [card("A-3", "unstarted", null, ["A-2:unstarted"]), card("A-2", "unstarted", "mac-m", ["A-1"]),
    card("A-1", "started", "mac-m")]],
  ["in flight first", [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-m"),
    card("A-5", "unstarted", null, ["A-1"]), card("A-3", "unstarted", "mac-m", ["A-1"]), card("A-4", "unstarted", null, ["A-2"])]],
  ["three in a row", [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-m"), card("A-3", "started", "mac-m")]],
  ["a loop", [card("A-1", "unstarted", "mac-m", ["A-2:unstarted"]), card("A-2", "unstarted", "mac-m", ["A-1:unstarted"])]],
];
for (const [name, cards] of rows) console.log(`${name}: ${show(graphOf(listing("mac-m", cards), { me: "mac-m" }))}`);
const l = listing("mac-m", [card("A-1", "started", "mac-m", [], "Orders")]);
const kept = JSON.stringify(l);
const n = graphOf(l, { me: "mac-m" }).nodes[0];
console.log("title:", n.title, "place:", n.x, n.w, n.y, n.h, "kept:", JSON.stringify(l) === kept);
const w = graphOf(listing("mac-m", [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-m"),
  card("A-3", "started", "mac-m")]), { me: "mac-m" }).nodes;
console.log("rows:", w.map((n) => `${n.x}%,${n.y}`).join(" "));') || { fail "$out"; return; }
  want='which show: A-7@0/0/0/0:build A-8@1/0/0/0:build A-4@1/0/0/1:started A-5@1/1/1/0:waits
a chain: A-1@0/0/0/0:build:started A-2@0/1/1/0:build A-3@0/2/2/0:waits
in flight first: A-2@0/0/0/0:build:started A-1@0/0/0/1:build:started A-3@0/1/1/0:build A-5@0/1/1/1:waits A-4@0/1/2/0:waits
three in a row: A-3@0/0/0/0:build:started A-2@0/0/0/1:build:started A-1@0/0/1/0:build:started
a loop: A-2@0/0/0/0:build A-1@0/1/1/0:build
title: Orders place: 0 50 26 48 kept: true
rows: 0%,26 50%,26 0%,80'
  [ "$out" = "$want" ] || fail "graph.js did not show the cards, or place them, as it should. It gave:
$out
and not:
$want"
  ! grep -qE '^import |require\(|process\.' <<<"$(grep -v '^ *//' "$ROOT/herdr/mods/needs-you/graph.js")" ||
    fail "graph.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
}

# --- the Backlog control ------------------------------------------------------

# The Backlog control is off by default: graphOf() given no backlog, or
# backlog false, shows no card in a status of type backlog or triage unless
# it is in flight. With backlog on it adds each such card, marked faint. A
# faint card goes in the lane of the machine that holds its first open
# blocker, this machine's first; with no open blocker, in Incoming, a lane
# that comes after No machine; and when no machine holds an open blocker of
# it, in No machine. Its layer follows the same rule as any card's, so it
# sits below what it waits on in its lane. A Backlog card a machine holds is
# in flight, so it shows either way, and is not faint.
case_graph_backlog() {
  local out want
  out=$(graph_js '
const show = (g) => g.lanes.map((l, i) => `${l.title}:${l.count}[` + g.nodes.filter((n) => n.lane === i)
  .map((n) => `${n.id}${n.faint ? "*" : ""}/${n.layer}`).join(" ") + "]").join(" ") || "none";
const few = [card("A-1", "started", "mac-m"), card("A-2", "backlog"), card("A-3", "triage", null, ["A-1"]),
  card("A-4", "backlog", "mac-b"), card("A-5", "unstarted")];
const many = [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-b"), card("A-3", "started"),
  card("A-6", "backlog", null, ["A-1"]), card("A-7", "backlog", null, ["A-2"]), card("A-8", "triage"),
  card("A-9", "backlog", null, ["A-3"]), card("A-10", "backlog", null, ["A-2", "A-1"]),
  card("A-11", "triage", null, ["A-1:completed"]), card("A-12", "backlog", null, ["A-8:triage"])];
const rows = [
  ["by default", few, { me: "mac-m" }],
  ["off", few, { me: "mac-m", backlog: false }],
  ["on", few, { me: "mac-m", backlog: true }],
  ["lanes off", many, { me: "mac-m", backlog: false }],
  ["lanes on", many, { me: "mac-m", backlog: true }],
];
for (const [name, cards, opts] of rows) {
  const g = graphOf(listing("mac-m", cards), opts);
  console.log(`${name}: ${show(g)}${g.nodes.every((n) => typeof n.faint === "boolean") ? "" : " (faint not a boolean)"}`);
}') || { fail "$out"; return; }
  want='by default: mac-m:1[A-1/0] mac-b:1[A-4/0]
off: mac-m:1[A-1/0] mac-b:1[A-4/0]
on: mac-m:2[A-1/0 A-3*/1] mac-b:1[A-4/0] Incoming:1[A-2*/0]
lanes off: mac-m:1[A-1/0] mac-b:1[A-2/0] No machine:1[A-3/0]
lanes on: mac-m:3[A-1/0 A-10*/1 A-6*/1] mac-b:2[A-2/0 A-7*/1] No machine:3[A-3/0 A-12*/0 A-9*/1] Incoming:2[A-11*/0 A-8*/0]'
  [ "$out" = "$want" ] || fail "graph.js did not add the Backlog and Triage cards, or place them, as it should. It gave:
$out
and not:
$want"
}

# --- the arrows ---------------------------------------------------------------

# Each open blocker of a shown card has an edge to it, within a lane and
# across lanes, and a blocker that is done or canceled has none. An edge
# from the row right above, in the same lane and column, drops straight
# down; every other edge, past a layer, across lanes or to the other
# column, runs through the gutter on the right, on a track of its own,
# through the gap beside a card that has another on its right. With no
# open blocker among the shown cards there is no edge and no gutter, and
# the cards are where they were before there were arrows. A blocker the
# graph does not otherwise show, a Backlog card with the Backlog control
# off or a card of another team, is a stub, a faint node in a strip at the
# top of the lane of the first card it blocks, with its edge from there, so
# that no arrow points at nothing; with the control on, a Backlog blocker is
# a card the control added, with its edge, and no stub.
# Each edge's segments join end to end, from the blocker's border to its
# head, at the border of the card it blocks, and none of them crosses a
# card, at a width the cards could take. No two edges share a stretch of
# line, across or down, unless they leave the same card or come into the
# same one, so that no line reads as a blocker that is not one: each edge
# through the gap between two rows has a line of its own there, the gap
# widening for a second one, and no two heads fall on one place, however
# many edges come into one card.
case_graph_edges() {
  local out want
  out=$(graph_js '
const show = (g) => g.nodes.map((n) => `${n.id}${n.stub ? "~" : n.faint ? "*" : ""}@${n.lane}/${n.row}/${n.col}`).join(" ") + " |" +
  (g.edges.map((e) => ` ${e.from}>${e.to}:${e.drop ? "drop" : `t${e.track}`}`).join("") || " none") + ` | ${g.gutter}`;
const rows = [
  ["a drop", [card("A-1", "started", "mac-m"), card("A-2", "unstarted", "mac-m", ["A-1"])]],
  ["past a layer and across lanes", [card("A-1", "started", "mac-m"), card("A-2", "unstarted", "mac-m", ["A-1"]),
    card("A-3", "unstarted", "mac-m", ["A-2:unstarted", "A-1"]), card("B-1", "started", "mac-b", ["A-1"])]],
  ["beside", [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-m"), card("A-3", "unstarted", null, ["A-2"]),
    card("A-4", "unstarted", null, ["A-2"]), card("B-2", "started", "mac-b", ["A-2"]), card("B-1", "started", "mac-b")]],
  ["done or canceled", [card("A-1", "started", "mac-m"), card("A-3", "started", "mac-m"),
    card("A-2", "unstarted", "mac-m", ["A-1:completed", "A-3:canceled"])]],
  ["nothing blocks", [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-m"), card("A-3", "started", "mac-m"),
    card("B-1", "started", "mac-b")]],
  ["unshown", [card("A-9", "backlog"), card("A-2", "unstarted", "mac-m", ["A-9:backlog"]),
    card("B-1", "started", "mac-b", ["X-1:unstarted", "A-9:backlog"])]],
  ["unshown, Backlog on", [card("A-9", "backlog"), card("A-2", "unstarted", "mac-m", ["A-9:backlog"]),
    card("B-1", "started", "mac-b", ["X-1:unstarted", "A-9:backlog"])], { backlog: true }],
  ["one gap, three edges", [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-m"),
    card("A-3", "unstarted", null, ["A-1"]), card("A-4", "unstarted", null, ["A-1", "B-1"]),
    card("B-1", "started", "mac-b"), card("B-2", "started", "mac-b", ["A-2"])]],
  ["five into one", [card("A-1", "started", "mac-m", ["B-1", "B-2", "B-3", "B-4", "B-5"]), card("B-1", "started", "mac-b"),
    card("B-2", "started", "mac-b"), card("B-3", "started", "mac-b"), card("B-4", "started", "mac-b"),
    card("B-5", "started", "mac-b")]],
];
// At a width of 300px for the cards, where an [p, d] place falls.
const X = ([p, d]) => (p * 300) / 100 + d;
const same = (a, b) => a[0] === b[0] && a[1] === b[1];
let joined = true, crosses = [], tracks = true, shared = [], heads = [];
// Whether two segments lie on one line and share a stretch of it.
const overlap = (a, b) => {
  const [al, ar, bl, br] = [X(a.x1), X(a.x2), X(b.x1), X(b.x2)];
  if (a.y1 === a.y2 && b.y1 === b.y2 && a.y1 === b.y1) return Math.max(al, bl) < Math.min(ar, br);
  if (al === ar && bl === br && al === bl) return Math.max(a.y1, b.y1) < Math.min(a.y2, b.y2);
  return false;
};
for (const [name, cards, opts] of rows) {
  const g = graphOf(listing("mac-m", cards), { me: "mac-m", ...opts });
  console.log(`${name}: ${show(g)}`);
  const at = new Map(g.nodes.map((n) => [n.id, n]));
  const gx = new Set();
  for (const e of g.edges) {
    const f = at.get(e.from), n = at.get(e.to);
    // The path, each end as [x px, y], from the blocker to the head.
    const ends = e.segs.map((s) => [[X(s.x1), s.y1], [X(s.x2), s.y2]]);
    const start = e.drop ? [X([f.x + f.w / 2, 0]), f.y + f.h] : [X([f.x + f.w, -PAD_PX]), null];
    let here = ends[0].find((p) => p[0] === start[0] && (start[1] === null ? p[1] > f.y && p[1] < f.y + f.h : p[1] === start[1]));
    for (const [a, b] of ends) {
      if (!here) break;
      here = same(a, here) ? b : same(b, here) ? a : null;
    }
    const tip = [X(e.head.x), e.head.y];
    const border = e.head.dir === "down" ? tip[1] === n.y && same(e.head.x, [n.x + n.w / 2, 0])
      : e.head.dir === "left" && same(e.head.x, [n.x + n.w, -PAD_PX]) && tip[1] > n.y && tip[1] < n.y + n.h;
    if (!here || !same(here, tip) || !border) { joined = false; console.log(`not joined: ${name} ${e.from}>${e.to}`); }
    for (const s of e.segs) {
      const [l, r, t, b] = [X(s.x1), X(s.x2), s.y1, s.y2];
      for (const m of g.nodes) {
        const [L, R, T, B] = [X([m.x, PAD_PX]), X([m.x + m.w, -PAD_PX]), m.y, m.y + m.h];
        if (Math.max(l, L) < Math.min(r, R) || (l === r && l > L && l < R)) {
          if (Math.max(t, T) < Math.min(b, B) || (t === b && t > T && t < B)) crosses.push(`${name} ${e.from}>${e.to} ${m.id}`);
        }
      }
    }
    for (const o of g.edges) {
      if (o === e || o.from === e.from || o.to === e.to || `${o.from}>${o.to}` < `${e.from}>${e.to}`) continue;
      if (e.segs.some((s) => o.segs.some((t) => overlap(s, t)))) shared.push(`${name} ${e.from}>${e.to} ${o.from}>${o.to}`);
    }
    if (g.edges.some((o) => o !== e && X(o.head.x) === tip[0] && o.head.y === tip[1])) heads.push(`${name} ${e.from}>${e.to}`);
    if (!e.drop) {
      const x = X(e.segs.find((s) => same(s.x1, s.x2) && s.x1[0] === 100).x1);
      if (gx.has(x) || x < 300 || x >= 300 + g.gutter) tracks = false;
      gx.add(x);
    }
  }
}
console.log("joined:", joined, "crosses:", crosses.join(", ") || "none", "tracks:", tracks,
  "shared:", shared.join(", ") || "none", "heads on one place:", heads.join(", ") || "none");
const q = graphOf(listing("mac-m", rows[4][1]), { me: "mac-m" });
console.log("places:", q.nodes.map((n) => `${n.x}%,${n.y},${n.h}`).join(" "), "h:", q.h);
const w = graphOf(listing("mac-m", rows[7][1]), { me: "mac-m" });
const [a2, a4] = ["A-2", "A-4"].map((id) => w.nodes.find((n) => n.id === id));
console.log("gap for three:", a4.y - (a2.y + a2.h), "heads into A-1:",
  graphOf(listing("mac-m", rows[8][1]), { me: "mac-m" }).edges.map((e) => e.head.y).join(" "));
const u = graphOf(listing("mac-m", rows[5][1]), { me: "mac-m" });
console.log("stubs:", u.nodes.filter((n) => n.stub).map((n) => `${n.id} "${n.title}" ${n.machine} ${n.y},${n.h}`).join("; "),
  "counts:", u.lanes.map((l) => l.count).join(" "));') || { fail "$out"; return; }
  want='a drop: A-1@0/0/0 A-2@0/1/0 | A-1>A-2:drop | 0
past a layer and across lanes: A-1@0/0/0 A-2@0/1/0 A-3@0/2/0 B-1@1/0/0 | A-1>A-2:drop A-1>A-3:t0 A-2>A-3:drop A-1>B-1:t1 | 12
beside: A-2@0/0/0 A-1@0/0/1 A-4@0/1/0 A-3@0/1/1 B-2@1/0/0 B-1@1/0/1 | A-2>A-4:drop A-2>A-3:t0 A-2>B-2:t1 | 12
done or canceled: A-3@0/0/0 A-2@0/0/1 A-1@0/1/0 | none | 0
nothing blocks: A-3@0/0/0 A-2@0/0/1 A-1@0/1/0 B-1@1/0/0 | none | 0
unshown: A-9~@0/0/0 A-2@0/1/0 X-1~@1/0/0 B-1@1/1/0 | A-9>A-2:drop A-9>B-1:t0 X-1>B-1:drop | 6
unshown, Backlog on: A-2@0/0/0 X-1~@1/0/0 B-1@1/1/0 A-9*@2/0/0 | A-9>A-2:t1 X-1>B-1:drop A-9>B-1:t0 | 12
one gap, three edges: A-2@0/0/0 A-1@0/0/1 A-4@0/1/0 A-3@0/1/1 B-2@1/0/0 B-1@1/0/1 | A-1>A-4:t0 B-1>A-4:t1 A-1>A-3:drop A-2>B-2:t2 | 18
five into one: A-1@0/0/0 B-5@1/0/0 B-4@1/0/1 B-3@1/1/0 B-2@1/1/1 B-1@1/2/0 | B-5>A-1:t0 B-4>A-1:t1 B-3>A-1:t2 B-2>A-1:t3 B-1>A-1:t4 | 30
joined: true crosses: none tracks: true shared: none heads on one place: none
places: 0%,26,48 50%,26,48 0%,80,48 0%,176,48 h: 236
gap for three: 14 heads into A-1: 70 66.5 63 59.5 56
stubs: A-9 "A-9 title" null 26,24; X-1 "" null 152,24 counts: 1 1'
  [ "$out" = "$want" ] || fail "graph.js did not give the edges, or the stubs, as it should. It gave:
$out
and not:
$want"
}

# --- the Scope control --------------------------------------------------------

# The Scope control shows all machines by default: graphOf() given no scope,
# or scope all, has every lane. With scope mine it keeps this machine's lane,
# even when this machine holds no card, and Incoming, when the Backlog
# control has put a card there, and drops the other machines' lanes and No
# machine. A blocker of a kept card that is then not shown, because another
# machine holds it or no machine does, is a stub, a faint node at the top of
# this machine's lane, with its machine, or none, and its edge to the card
# it blocks. With no name for this machine, scope mine cannot tell which
# lane is its own, and every lane shows.
case_graph_scope() {
  local out want
  out=$(graph_js '
const show = (g) => g.lanes.map((l, i) => `${l.title}:${l.count}[` + g.nodes.filter((n) => n.lane === i)
  .map((n) => `${n.id}${n.stub ? `~${n.machine ?? "none"}` : n.faint ? "*" : ""}`).join(" ") + "]").join(" ") +
  " |" + (g.edges.map((e) => ` ${e.from}>${e.to}`).join("") || " none");
const cards = [card("A-1", "started", "mac-m"), card("A-2", "unstarted", "mac-m", ["A-1", "B-1"]),
  card("A-4", "unstarted", "mac-m", ["C-1"]), card("B-1", "started", "mac-b"), card("B-2", "unstarted", "mac-b", ["A-1"]),
  card("C-1", "started"), card("A-5", "backlog"), card("A-6", "backlog", null, ["A-1"]), card("B-3", "triage", null, ["B-1"])];
const none = [card("B-1", "started", "mac-b"), card("C-1", "started"), card("A-5", "backlog")];
const rows = [
  ["by default", "mac-m", cards, {}],
  ["all, Backlog off", "mac-m", cards, { scope: "all" }],
  ["all, Backlog on", "mac-m", cards, { scope: "all", backlog: true }],
  ["mine, Backlog off", "mac-m", cards, { scope: "mine" }],
  ["mine, Backlog on", "mac-m", cards, { scope: "mine", backlog: true }],
  ["mine, holds none", "mac-m", none, { scope: "mine" }],
  ["mine, holds none, Backlog on", "mac-m", none, { scope: "mine", backlog: true }],
  ["held elsewhere", "mac-m", [card("A-1", "unstarted", "mac-m", ["B-1"]), card("B-1", "started", "mac-b")], { scope: "mine" }],
  ["held by none", "mac-m", [card("A-1", "unstarted", "mac-m", ["C-1"]), card("C-1", "started")], { scope: "mine" }],
  ["mine, no name", null, [card("A-1", "started", "mac-m"), card("B-1", "started", "mac-b")], { scope: "mine" }],
];
for (const [name, me, cs, opts] of rows) console.log(`${name}: ${show(graphOf(listing(me, cs), { me, ...opts }))}`);') ||
    { fail "$out"; return; }
  want='by default: mac-m:3[A-4 A-1 A-2] mac-b:2[B-2 B-1] No machine:1[C-1] | C-1>A-4 A-1>A-2 B-1>A-2 A-1>B-2
all, Backlog off: mac-m:3[A-4 A-1 A-2] mac-b:2[B-2 B-1] No machine:1[C-1] | C-1>A-4 A-1>A-2 B-1>A-2 A-1>B-2
all, Backlog on: mac-m:4[A-4 A-1 A-2 A-6*] mac-b:3[B-2 B-1 B-3*] No machine:1[C-1] Incoming:1[A-5*] | C-1>A-4 A-1>A-2 B-1>A-2 A-1>A-6 A-1>B-2 B-1>B-3
mine, Backlog off: mac-m:3[C-1~none B-1~mac-b A-4 A-1 A-2] | C-1>A-4 B-1>A-2 A-1>A-2
mine, Backlog on: mac-m:4[C-1~none B-1~mac-b A-4 A-1 A-2 A-6*] Incoming:1[A-5*] | C-1>A-4 B-1>A-2 A-1>A-2 A-1>A-6
mine, holds none: mac-m:0[] | none
mine, holds none, Backlog on: mac-m:0[] Incoming:1[A-5*] | none
held elsewhere: mac-m:1[B-1~mac-b A-1] | B-1>A-1
held by none: mac-m:1[C-1~none A-1] | C-1>A-1
mine, no name: mac-b:1[B-1] mac-m:1[A-1] | none'
  [ "$out" = "$want" ] || fail "graph.js did not narrow the graph to this machine, or show its blockers held elsewhere, as it should. It gave:
$out
and not:
$want"
}

# --- the clicks ---------------------------------------------------------------

# A click on a card opens its agent only for a card this machine holds:
# open for one whose agent is running, as `task log <space> --json` says,
# and resume for one that is parked, which a parked card gets even while
# running is set. Every other card has no click: another machine's, though
# its agent runs here, one this machine has released, one no machine holds,
# one of this machine's with no agent here, any card when this machine has
# no name, any card when the agents have not been read, and a stub, the
# faint node of a blocker the graph does not otherwise show.
case_graph_clicks() {
  local out want
  out=$(graph_js '
const agents = [{ card: "A-1", running: true, parked: false }, { card: "a-2", running: false, parked: true },
  { card: "A-3", running: true, parked: true }, { card: "A-4", running: true }, { card: "A-5", running: true },
  { card: "A-6", running: true }, { card: "A-8", running: false, parked: false }];
const g = graphOf(listing("mac-m", [card("A-1", "started", "mac-m"), card("A-2", "started", "mac-m"),
  card("A-3", "started", "mac-m"), card("A-4", "started", "mac-b"), card("A-5", "started", "-mac-m"),
  card("A-6", "started"), card("A-7", "started", "mac-m"), card("A-8", "started", "mac-m")]), { me: "mac-m" });
const show = (a, me) => g.nodes.map((n) => `${n.id}:${clickOf(n, a, me) ?? "none"}`).sort().join(" ");
console.log("mac-m:", show(agents, "mac-m"));
console.log("no name:", show(agents, null));
console.log("not read:", show(null, "mac-m"));
console.log("stub:", clickOf({ id: "A-9", stub: true, machine: "mac-m" }, [{ card: "A-9", running: true }], "mac-m") ?? "none");') ||
    { fail "$out"; return; }
  want='mac-m: A-1:open A-2:resume A-3:resume A-4:none A-5:none A-6:none A-7:none A-8:none
no name: A-1:none A-2:none A-3:none A-4:none A-5:none A-6:none A-7:none A-8:none
not read: A-1:none A-2:none A-3:none A-4:none A-5:none A-6:none A-7:none A-8:none
stub: none'
  [ "$out" = "$want" ] || fail "clickOf() did not give each card the click it should. It gave:
$out
and not:
$want"
}

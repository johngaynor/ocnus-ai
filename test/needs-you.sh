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

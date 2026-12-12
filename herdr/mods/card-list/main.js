// The card list: the cards of the ocnus space that is showing in Herdr, in
// the middle column of the vibe layout, in three views. Agents lists the cards
// that are running, and the parked ones, which wait on the human with no
// agent running and a session ocnus can continue, the ones that need the
// human first, with a card that is built on another such card, as a stacked
// slice is on the slice below it, under that card's row and further in.
// Linear lists every open card of the space's teams under its parent card.
// Machines lists the same cards under the machine that holds each, as `task
// ls` gives each card's holder, with the cards no machine holds apart, under
// No machine, as machines.js puts them. Each machine's row, and No machine's,
// has its count of cards in brackets after its name, as `mac-a (3)`, and No
// machine shows whenever a card is listed, as `No machine (0)` when a
// machine holds every one. There a parent card has Linear's row of a parent,
// with how many of its sub-issues have merged, and the sub-issues held under
// the same row are under it, each with its place, as in Linear, while a
// sub-issue whose parent is elsewhere names its parent under its title.
//
// Which ocnus space a Herdr space is, which cards are open and how each one
// stands are the ocnus command's to say. `ocnus space ls --json` names the
// space, and `ocnus task ls <space> --json` lists its open cards, each with
// its title, its status in Linear, its parent, its place among the parent's
// sub-issues, whether it is held and its stack, which a slice's row in
// Linear says under its title. `ocnus task log <space> --json` gives each
// card with hand-offs the step it stands on, whether it is running or
// parked, its word, the word's mark, its need, the card it is built on,
// whether its agent is out of date, how long it has been so and what its
// agents have used in all, and the steps in order, with its counts. This mod
// joins the two by card ID and draws them. It holds no rules about steps,
// agents or hand-offs: which cards are running or parked, each one's word
// and colour, the order of need, the card each is built on and whether its
// agent is out of date all arrive from the command. order.js puts the rows
// of Agents in order from them, a stack together, and says how far in each
// row starts.
//
// A search box at the top of the list, beside the toggle, with what the
// view lists as its placeholder, narrows the view that shows to the cards
// that match it, as each key is typed. Both views share its text, which
// stays when the other view or another space shows, and Herdr starts with
// it empty. search.js says which rows a search shows, a matching card with
// the rows that place it, and marks the ones that match, which are drawn
// with a border. The list narrows what it draws each time, so it holds as
// the list updates, and the toggle's counts stay as they were. Escape in the
// box, or its ×, empties it.
//
// The row of a card on this machine's test fast track has a `fast track`
// mark after its title, in every view and on the Dashboard, from `ocnus
// tests fast --json`, which the list reads on each look, every 2 seconds, as
// the Test runs mod reads `tests ls --json`. fast.js marks the rows, before a
// search narrows them, so that a search for the mark finds them. The mark's
// tooltip names the command that takes the card off, and it is dimmed while
// test runs share the processors, when the fast track changes nothing. When
// the list can't be read, no row is marked.
//
// A click on a running card's row sets Herdr's shared value `ocnus.open` to
// that card, which the opened agent shows on the right of the layout, and the
// row is drawn selected while that value names it. A click on a parked card's
// row runs `ocnus task resume <space> <card>` first, which opens its tab and
// continues its agent's session there, and sets `ocnus.open` once ocnus says
// it has, or shows a notification with what ocnus said when it could not. A
// card not approved yet has Start, which runs `ocnus task new <space> <card>`
// as the Cards panel's Start does. A card that another machine has released
// in Linear, as `task ls` says with its holder and the list's machine, has
// Pick up in Start's place, which runs `ocnus task pickup <space> <card>`,
// and one another machine holds has Take, which asks first, Take from
// <machine>?, and only on a second click runs it with --take. A row of Agents
// whose card the log says can be closed has Close, which runs `ocnus task
// close <space> <card> --detach` to put its agent's session away, and reads
// Closing… while a close waits for the card. The row of a running card whose
// agent the log says is out of date, as it started before its phase's profile
// last changed, says so under its title, with the command that starts it
// afresh, `ocnus task restart <space> <card>`.
//
// While the Dashboard shows, a Herdr space of its own whose folder `ocnus
// space ls --json` gives under the key dashboard, the list has every space:
// `ocnus task ls --all --json` and `ocnus task log --all --json` give each
// space's part, which is drawn under a line with its name by the code that
// draws one space (shape). Agents leaves out a space with no card running
// or parked, and Linear has every space, with why its cards could not be
// listed for a space that `task ls` could not list. Machines is one list of
// every space's cards, each row with its space before its ID, so that a
// machine's cards from every space come together under its head, with why
// a space's cards could not be listed above them. The toggle's counts for
// Agents and Linear are the sums, and Machines counts each machine once,
// however many spaces it holds cards in.
// Start, Pick up, Take and Close act in the card's own space, and Start runs
// `task new` with --no-focus, so that Herdr keeps showing the Dashboard, as
// Pick up and Take run `task pickup`, and as a parked card is resumed. A
// click on a running or parked card's row there sets `ocnus.open` too, and
// then shows the card's own space, where the opened agent shows it, as a
// click on that space in the Ocnus spaces panel does: with the commands
// show.js gives, a copy of that panel's own, for the Herdr space at its
// folder, or once `ocnus space open` has opened it when Herdr has none. No
// other click leaves the Dashboard, and no row there is drawn selected.
import { View, div, svg } from "gpui-kit";
import { v_flex, h_flex, InputState, Input } from "gpui-base";
import { exec, spaces, panes, terminals, notify, theme, window, checking, appHome, shared, setShared, run, layout } from "herdr";
import { idOrder, agentOrder } from "./order.js";
import { narrowAgents, narrowLinear, narrowMachines } from "./search.js";
import { fastOf, markFast } from "./fast.js";
import { machineRows, machineCount, holderOf, parentLine } from "./machines.js";
import { commands, opened } from "./show.js";

// How often to see whether another space is showing, or Herdr's tabs in it
// have changed. A change in them is read at once, so an agent's change of
// state shows within this and a read.
const LOOK_MS = 2000;
const LOG_MS = 6000; // how often to read the log again, for a card's move to another step
const CARDS_MS = 60000; // how often to read the cards again, for a change in Linear
const TIMEOUT_MS = 10000;
const LIST_TIMEOUT_MS = 30000; // task ls waits up to 20s on Linear
const START_TIMEOUT_MS = 60000;
// task resume opens the card's tab, as task new does.
const RESUME_TIMEOUT_MS = 60000;
// task close --detach puts a session away at once, or leaves the wait to
// herdr-core, and gives each agent it ends 30 seconds to exit.
const CLOSE_TIMEOUT_MS = 120000;
// task pickup reads the card in Linear, makes a research or build card's
// task again from origin, writes Linear and reads it back, then opens the
// card's tab, as task new does.
const PICKUP_TIMEOUT_MS = 120000;
// How long Take waits for its second click, reading Take from <machine>?,
// before it reads Take again.
const TAKE_MS = 5000;
// How long after `space open` has answered a click on the Dashboard looks,
// among Herdr's spaces, for the space it opened, to show it: a few frames,
// as the Ocnus spaces panel waits for the same reason (see show.js).
const DRAWN_MS = 100;
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/card-list";
// Who this mod's runs of ocnus send their Linear requests as, which `ocnus
// linear usage` counts them under (OCNUS_CALLER, see guide/linear-requests.md),
// and dashboard for its read of every space's cards, which the Dashboard
// shows. Herdr's exec takes no environment, so ocnus runs through env, which
// sets it.
const CALLER = "card-list";
const DASHBOARD_CALLER = "dashboard";
const ENV = "/usr/bin/env";
// The shared value that names the card whose agent is open on the right of
// the layout: { space, card }.
const OPEN = "ocnus.open";
const SPINNER = "mods/workspace-chrome/spinner.svg";
const NOT_A_SPACE = "The shown space is not an ocnus space.";
const NO_SPACES = "No ocnus spaces yet. Make one with the + in the Ocnus spaces panel.";
const OLD_CLI = "This ocnus is too old for the card list. Run: ocnus update";
const READING = "Reading…";
const NONE_RUNNING = "No card is running.";
const NONE_OPEN = "No open card.";
const NO_MATCH = "No card matches the search.";
// The statuses of a card not started yet, by their type in Linear: those
// before its team's first not-started status. A card there is not approved
// yet unless task ls's waits says it is, as a team's map can keep an
// approved card in Backlog.
const NOT_STARTED = new Set(["triage", "backlog"]);
// Where a held card stands once it is approved: with its work not started,
// as `task start` holds it. A held card not approved yet has reached no
// step. Whether it is approved is task ls's waits, not its status, which a
// team's map can put an unapproved card in or keep an approved one out of.
const HELD_AT = "start";
// How wide Pick up or Take may grow, as Take from <machine>? does: a longer
// machine's name is cut short.
const PICK_MAX_PX = 200;
// How much further in a row of Agents starts for each level of its depth,
// as order.js gives it: a level for each card its row is drawn under.
const STACK_PX = 20;
const VIEWS = { agents: "running now · needs you first", linear: "every open card · by parent",
  machines: "every open card · by machine" };

// The colour of each mark, as the Step counts section colours its dots: red
// for a card that is stuck, amber for one that needs the human, green for
// one that is ready to merge and blue for one whose agent is working.
const colors = (t) => ({ stuck: t.ansi1, "needs-human": t.ansi3, ready: t.ansi2, working: t.ansi4 });

// `herdr-app check` draws the mod once, with nothing read, which would show
// one line and none of the rows. It is given these to draw instead: both
// views, one under the other, then each line that stands in place of the
// rows, so that a mistake in any of them fails the check. The log gives
// every word and mark, its cards out of the order of need, a running card
// that the cards do not list, a row with tokens and rows without, a row that
// can be closed and one whose close waits, a stack of three running cards,
// ABC-17 built on ABC-12 and that on ABC-9, ABC-15, built on a card that is
// not running, whose agent is out of date, ABC-31, whose agent can't be
// read, and ABC-23, parked, which is not running and has a row, ABC-16,
// parked too, whose pr step waits for the pull requests of ABC-15, the slice
// below, in one repo and ABC-12 in another, ABC-30, on research, the first step, and ABC-32, Delegating,
// whose agent's label is on the line under its title. The cards
// give a card being started, a held card in Todo and one in Backlog, which
// is not approved yet, an approved card in grey, one a team's map keeps in
// Backlog, which has no Start, a running parent, a parent with no agent that
// is not in the list, a stack of two slices, the lower one that can be
// merged now, and cards with no parent.
// This machine is mac-a: of the cards another machine has in Linear, one
// mac-b released, with Pick up, one mac-b holds, with Take, one mac-c
// holds whose Take waits on its second click, one a machine with a long
// name holds, which its word cuts short, and one mac-a holds itself,
// which has no button. Pick up and Take while their pickup runs are drawn
// alone, after the lines, since in a row they would have every other Pick up
// and Take wait. Machines has the same cards under mac-a, this machine, then
// mac-b and mac-c, and the rest, ABC-26, which mac-b released, among them,
// under No machine, each name with its count. There ABC-33, a parent mac-a
// holds, has a parent's row, with its slice ABC-34, which mac-a holds too,
// under it at 2/3, and its slice ABC-35, which mac-b holds, under mac-b,
// with the line naming ABC-33. Under No machine, ABC-30 has its slices
// under it, in their places, the slices of ABC-8, which is not listed, each
// name it, and ABC-36, whose sub-issues have all merged, so that it has
// none open, has a parent's row reading 5/5 merged, from its own counts, as
// `task ls --json` gives each listed parent's. Then Machines again, of only
// the cards a machine holds, which draws No machine (0) with no card under
// it. Every view is marked from SAMPLE_FAST, with test runs queued: a
// running card, ABC-14, one mac-b holds, ABC-27, a running parent, ABC-30,
// and on the Dashboard SHOP-2. Then Linear once more with test runs shared,
// under a space of its own, so that the dimmed mark is drawn.
const SAMPLE_STEPS = ["research", "define", "plan", "breakdown", "start", "refresh", "build", "review", "pr"];
const SAMPLE_LOG = {
  steps: SAMPLE_STEPS,
  cards: [
    { card: "ABC-12", stand: "build", running: true, below: "ABC-9", word: "Working", mark: "working", need: 3,
      for: "14m 02s", agent: null, tokens: { total: 1800000, short: "1.8M" } },
    { card: "ABC-17", stand: "build", running: true, below: "ABC-12", word: "Stuck", mark: "stuck", need: 0, for: "1h 02m",
      agent: { state: "stopped", label: "agent stopped without handing off", for: "12m 30s" }, tokens: { total: 900000, short: "900k" } },
    { card: "ABC-9", stand: "pr", running: true, word: "Merge?", mark: "ready", need: 2, for: "1h 10m",
      agent: null, tokens: { total: 1200000, short: "1.2M" } },
    { card: "ABC-15", stand: "review", running: true, below: "ABC-19", word: "Permission", mark: "needs-human", need: 1,
      for: "20m 00s", agent: { state: "blocked", kind: "permission", label: "agent waiting on a permission prompt", for: "1m 10s" },
      tokens: null, outdated: true },
    { card: "ABC-31", stand: "build", running: true, word: "Stuck", mark: "stuck", need: 0, for: "35m 10s",
      agent: { state: "unread", label: "agent can't be read: look in its tab, or end what runs there, then run: ocnus task resume sample ABC-31",
        for: "35m 10s" }, tokens: { total: 410000, short: "410k" }, close: false, closing: false,
      unread: "agent can't be read: look in its tab, or end what runs there, then run: ocnus task resume sample ABC-31" },
    { card: "ABC-22", stand: "breakdown", running: true, word: "Approve?", mark: "needs-human", need: 1, for: "3m 05s",
      agent: null, tokens: { total: 640000, short: "640k" } },
    { card: "ABC-14", stand: "plan", running: true, word: "Asking", mark: "needs-human", need: 1, for: "6m 40s",
      agent: null, tokens: { total: 520000, short: "520k" }, close: true, closing: false },
    { card: "ABC-23", stand: "review", running: false, parked: true, word: "Asking", mark: "needs-human", need: 1,
      for: "2h 10m", agent: null, tokens: { total: 2300000, short: "2.3M" }, close: false, closing: false },
    { card: "ABC-16", stand: "pr", running: false, parked: true, below: "ABC-15", word: "Waiting", mark: "working", need: 3,
      waits: "ABC-15's pull request in api and ABC-12's in web", for: "12m 20s", agent: null, tokens: { total: 1500000, short: "1.5M" }, close: false, closing: false },
    { card: "ABC-32", stand: "review", running: true, word: "Delegating", mark: "working", need: 3, for: "25m 10s",
      label: "running ocnus-defects", agent: { state: "delegating", label: "running ocnus-defects", for: "3m 00s" },
      tokens: { total: 1100000, short: "1.1M" } },
    { card: "ABC-30", stand: "research", running: true, word: "Working", mark: "working", need: 3, for: "2m 00s",
      agent: null, tokens: { total: 0, short: "0" }, close: true, closing: true },
    { card: "ABC-5", stand: "pr", running: true, word: "Working", mark: "working", need: 3, for: "40s", agent: null, tokens: null },
    { card: "ABC-19", stand: "pr", running: false, word: "Merge?", mark: "needs-human", need: 2, for: "2h 00m", agent: null, tokens: null },
    { card: "ABC-11", stand: "start", running: false, word: null, mark: null, need: null, for: "1d 02h", agent: null, tokens: null },
    { card: "ABC-13", stand: "start", running: false, word: null, mark: null, need: null, for: "3d 04h", agent: null, tokens: null },
    { card: "ABC-25", stand: "start", running: false, word: null, mark: null, need: null, for: "5h 20m", agent: null, tokens: null },
  ],
};
const SAMPLE_PARENT = { id: "ABC-30", title: "Vibe layout in Herdr", subIssues: 4, done: 0 };
const SAMPLE_OTHER = { id: "ABC-8", title: "Sidebar polish", subIssues: 3, done: 1 };
const SAMPLE_NEST = { id: "ABC-33", title: "Machines nests slices", subIssues: 3, done: 1 };
const sampleCard = (id, title, more = {}) => ({ id, title, url: "", parent: null, place: null, children: null, waits: false,
  held: false, waitsOn: [], holder: null, stack: null, ...more });
// A parent's own counts, as `task ls --json` gives them in the parent's
// children, from the parent `p` as its sub-issues give it.
const sampleChildren = (p) => ({ children: { subIssues: p.subIssues, done: p.done } });
const sampleHolder = (machine, released, step) => ({ machine, released, at: "2026-12-08T09:30:00.000Z", step });
const SAMPLE_CARDS = {
  space: "sample",
  machine: "mac-a",
  statuses: [
    { name: "Backlog", type: "backlog", cards: [
      sampleCard("ABC-20", "Board keyboard nav"),
      sampleCard("ABC-21", "Toast when an agent blocks", { parent: SAMPLE_PARENT, place: 4 }),
      sampleCard("ABC-22", "Held cards show their blockers", { parent: SAMPLE_PARENT, place: 3 }),
      sampleCard("ABC-25", "Approved cards keep their place", { waits: true }),
      sampleCard("ABC-24", "Blocked cards say why", { held: true, waitsOn: [{ id: "ABC-9", title: "Space colors", status: { name: "In Review", type: "started" } }] }),
      sampleCard("ABC-26", "Hand a card over", { holder: sampleHolder("mac-b", true, "plan") }),
    ] },
    { name: "Todo", type: "unstarted", cards: [
      sampleCard("ABC-11", "Space marks on the rail", { waits: true, held: true, waitsOn: [{ id: "ABC-9", title: "Space colors", status: { name: "In Review", type: "started" } }] }),
      sampleCard("ABC-13", "Idle section remembers fold"),
    ] },
    { name: "In Progress", type: "started", cards: [
      sampleCard("ABC-30", "Vibe layout in Herdr", sampleChildren(SAMPLE_PARENT)),
      sampleCard("ABC-15", "Brainstorm pane per space", { parent: SAMPLE_PARENT, place: 1 }),
      sampleCard("ABC-16", "Agent board mod", { parent: SAMPLE_PARENT, place: 2 }),
      sampleCard("ABC-12", "Steps timeline for each card", { parent: SAMPLE_OTHER, place: 2,
        stack: { below: "ABC-9", inGitHubStack: null, changeComing: true, canMerge: false } }),
      sampleCard("ABC-17", "Retry failed Linear sync"),
      sampleCard("ABC-31", "Say when an agent can't be read"),
      sampleCard("ABC-32", "Show an agent that waits on its subagents"),
      sampleCard("ABC-14", "Coach price snapshot importer"),
      sampleCard("ABC-23", "Resume a parked card"),
      sampleCard("ABC-27", "Export the hand-off log", { holder: sampleHolder("mac-b", false, "build") }),
      sampleCard("ABC-28", "Card list sort order", { holder: sampleHolder("mac-c", false, "review") }),
      sampleCard("ABC-31", "Machine with a long name", { holder: sampleHolder("john-mbp-m1-upstairs-studio", false, "plan") }),
      sampleCard("ABC-29", "Machine names in Linear", { holder: sampleHolder("mac-a", false, "build") }),
      sampleCard("ABC-33", "Machines nests slices", { ...sampleChildren(SAMPLE_NEST), holder: sampleHolder("mac-a", false, "build") }),
      sampleCard("ABC-36", "Card list sorts by machine", { children: { subIssues: 5, done: 5 } }),
      sampleCard("ABC-34", "Nest a slice under its parent", { parent: SAMPLE_NEST, place: 2,
        holder: sampleHolder("mac-a", false, "review") }),
      sampleCard("ABC-35", "Name a parent held elsewhere", { parent: SAMPLE_NEST, place: 3,
        holder: sampleHolder("mac-b", false, "build") }),
    ] },
    { name: "In Review", type: "started", cards: [
      sampleCard("ABC-9", "Space colors in the sidebar", { parent: SAMPLE_OTHER, place: 1,
        stack: { below: null, inGitHubStack: true, changeComing: false, canMerge: true } }),
      sampleCard("ABC-19", "Pin an agent", { parent: SAMPLE_OTHER, place: 3 }),
    ] },
  ],
};
const SAMPLE_STARTING = "sample/ABC-21";
const SAMPLE_TAKING = "sample/ABC-28";
const SAMPLE_PICKS = [
  { id: "ABC-26", pick: { machine: "mac-b", released: true, at: "2026-12-08 09:30 UTC" } },
  { id: "ABC-27", pick: { machine: "mac-b", released: false, at: "2026-12-08 09:30 UTC" } },
];
const SAMPLE_OPEN = { space: "sample", card: "ABC-14" };
const SAMPLE_FAST = { cards: ["ABC-14", "ABC-27", "ABC-30", "SHOP-2"], share: false };
// Below them, the views of the Dashboard, with three spaces: the first with
// a running card that can be closed and a card to start; the second with a
// card of its own, running; and the
// third, whose cards cannot be listed, as `task ls --all` says for a space
// with no team. Their names are not the sample's, so no row's id is another's.
// Of the first two, mac-a, this machine, holds the running cards, and mac-b
// holds a card of each, with Take, so that Machines has each machine's
// cards from both spaces under its one head, each row with its space. mac-a
// holds shop's SHOP-8 too, and its slice SHOP-9, so that Machines draws the
// parent's row with its space, and the slice under it.
const SAMPLE_BOARD = [
  { name: "shop", folder: "/sample/shop" },
  { name: "site", folder: "/sample/site" },
  { name: "notes", folder: "/sample/notes" },
];
const SAMPLE_GIFTS = { id: "SHOP-8", title: "Gift cards", subIssues: 2, done: 1 };
const SAMPLE_ALL_CARDS = { parts: [
  { space: "shop", machine: "mac-a", statuses: [
    { name: "Backlog", type: "backlog", cards: [sampleCard("SHOP-4", "Export orders as CSV")] },
    { name: "In Progress", type: "started", cards: [
      sampleCard("SHOP-2", "Notes the customer sees", { holder: sampleHolder("mac-a", false, "build") }),
      sampleCard("SHOP-6", "Refunds by email", { holder: sampleHolder("mac-b", false, "review") }),
      sampleCard("SHOP-8", "Gift cards", { ...sampleChildren(SAMPLE_GIFTS), holder: sampleHolder("mac-a", false, "build") }),
      sampleCard("SHOP-9", "Gift card balance", { parent: SAMPLE_GIFTS, place: 2,
        holder: sampleHolder("mac-a", false, "build") }),
    ] },
  ] },
  { space: "site", machine: "mac-a", statuses: [
    { name: "In Review", type: "started", cards: [
      sampleCard("WEB-7", "Pricing page in two formats", { holder: sampleHolder("mac-a", false, "pr") }),
      sampleCard("WEB-9", "Footer links", { holder: sampleHolder("mac-b", false, "build") }),
    ] },
  ] },
  { space: "notes", error: "space 'notes' has no Linear team, so there are no cards to list. Set it with: ocnus space team notes <team key>, like: ocnus space team notes ABC" },
] };
const SAMPLE_ALL_LOG = { parts: [
  { space: "shop", steps: SAMPLE_STEPS, cards: [
    { card: "SHOP-2", stand: "build", running: true, word: "Working", mark: "working", need: 3, for: "8m 10s",
      agent: null, tokens: { total: 410000, short: "410k" }, close: true, closing: false },
  ] },
  { space: "site", steps: SAMPLE_STEPS, cards: [
    { card: "WEB-7", stand: "pr", running: true, word: "Merge?", mark: "ready", need: 2, for: "25m 00s", agent: null, tokens: null },
  ] },
  { space: "notes", steps: SAMPLE_STEPS, cards: [] },
] };
const SAMPLE_LINES = [
  { line: READING }, { line: NOT_A_SPACE }, { line: OLD_CLI, error: true }, { line: NONE_RUNNING }, { line: NONE_OPEN },
  { line: "no Linear key saved. Run: ocnus linear key", error: true }, { line: NO_MATCH },
];
// Under the lines, the views searched, and the Dashboard's, each with a
// header that has the search and its ×. In Agents, "space" matches ABC-9,
// at the bottom of the stack of three, and ABC-15, alone; in Linear, ABC-15
// among the sub-issues of ABC-30 and ABC-9 among those of ABC-8, and ABC-11
// alone under No parent card; in Machines, under No machine, ABC-15 with its
// parent ABC-30 and that parent's other sub-issues, and ABC-11 and ABC-9
// alone. On the Dashboard, "customer" matches SHOP-2, and leaves out the site and
// notes spaces, and shop's SHOP-4, and in Machines, SHOP-2 shows under
// mac-a with the rest of what mac-a holds, WEB-7, and SHOP-8 with SHOP-9
// under it.
// Machines is drawn under spaces named for it, so that no row's id is the
// same as the row's of the same card in Linear.
const SAMPLE_QUERY = "space";
const SAMPLE_BOARD_QUERY = "customer";

function parse(text) {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

// What a failed command said, without the name it starts its errors with.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "");
// The key of the card `id` of `space`: of the card being started or closed,
// and of a close among the closes done. Two spaces' cards can have one ID.
const cardKey = (space, id) => `${space}/${id}`;
// An ocnus from before --json answers with its usage line, not JSON, and
// one from before the list of cards asks which card.
const failure = (r, what) => {
  const text = said(r);
  return text.startsWith("usage:") || text.startsWith("which card?") ? OLD_CLI : text || `${what} failed`;
};

// What this mod reads of what `task log --json` gives for one space: its
// cards that have hand-offs, with the steps in order, or null when it is not
// that. An ocnus from before the card list gives the cards without running.
function logOf(got) {
  if (!Array.isArray(got?.cards) || !Array.isArray(got?.counts)) return null;
  if (got.cards.some((c) => typeof c?.running !== "boolean")) return null;
  return { cards: got.cards, steps: got.counts.map((c) => c?.step).filter((s) => typeof s === "string") };
}

// The shown space's folder, when that space is on this computer: the only
// place an ocnus space can be.
function shownFolder() {
  const space = spaces().find((s) => s.active);
  return space && !space.machine ? space.folder : null;
}

// What Herdr shows of the tabs in the spaces whose folder is one of
// `folders`, on this computer: each tab's id and name, and each of its
// terminals' status and app. `task log` works out from these which cards are
// running and how each one's agent is doing, so a change in them is read at
// once. A pane's status has no word for hc's error, so each terminal's own
// word, from terminals(), is in it too.
function herdrSees(folders) {
  if (folders.length === 0) return "";
  const word = new Map(terminals().map((t) => [t.address, t.status ?? null]));
  const tabs = new Set();
  const seen = [];
  for (const space of spaces()) {
    if (space.machine || !folders.includes(space.folder)) continue;
    for (const tab of space.tabs) {
      tabs.add(tab.id);
      seen.push([tab.id, tab.name]);
    }
  }
  for (const p of panes()) {
    if (p.terminal && tabs.has(p.tab)) seen.push([p.tab, p.terminal, p.status, p.app, word.get(p.terminal) ?? null]);
  }
  return JSON.stringify(seen);
}

// Runs Herdr's commands, each [name, args], in the order given, as the Ocnus
// spaces panel's show() does. Nothing is awaited between two, so Herdr draws
// no frame between them (see show.js).
function runAll(list) {
  for (const [name, args] of list) run(name, args);
}

// What its agents have used, as "640k tok", from the figures `task log`
// gives the card: nothing for a card with none, never 0.
function tokens(c) {
  const t = c?.tokens;
  return t && Number(t.total) > 0 && t.short ? `${t.short} tok` : null;
}

// The row of a running or parked card: its ID and title, with the line
// about its parent when `withParent`, whether its agent is out of date, the
// label of an agent that can't be read, which says what the human can do,
// the label the log gives it to show under its title, as "running
// ocnus-defects" for a Delegating card, whose time is the row's, and its
// steps, word, time and tokens, as the log gives them, and for a card whose
// pr step waits for the pull request of the slice below, Waiting, the pull
// requests the log says it waits on, as `waiting on ABC-15's pull request`,
// or `waiting on ABC-15's pull request in api and ABC-12's in web` where its
// repos sit on different slices, under its title. `k` is the card as `task ls` lists it, or null. A parked card's row
// resumes it before it opens it (openRow).
function runningRow(c, k, steps, withParent) {
  return {
    id: c.card, title: k?.title ?? "", parent: withParent && k ? parentLine(k) : null, outdated: c.outdated === true,
    unread: typeof c.unread === "string" ? c.unread : null,
    label: typeof c.label === "string" && c.label ? c.label : null,
    waiting: typeof c.waits === "string" && c.waits ? `waiting on ${c.waits}` : null,
    steps, at: steps.indexOf(c.stand), box: c.mark ?? null, tip: c.stand ?? "",
    word: c.word ?? "", tone: c.mark ?? null,
    time: c.agent?.for ?? c.for ?? "", tok: tokens(c), opens: true, resumes: c.parked === true,
  };
}

// What a card's row in Linear says of its stack, as `task ls` gives it: the
// slice it is built on, whether its pull request is in a stack on GitHub, a
// change below on its way up, and that it can be merged now, as one line,
// with `mergeNow` when it can. A card in no stack has no line.
function stackLine(k) {
  const s = k?.stack;
  if (!s || typeof s !== "object") return { stack: null, mergeNow: false };
  const parts = [];
  if (typeof s.below === "string" && s.below) parts.push(`built on ${s.below}`);
  if (s.inGitHubStack === true) parts.push("in a stack on GitHub");
  else if (s.inGitHubStack === false) parts.push("not in a stack on GitHub");
  if (s.changeComing === true) parts.push("a change on its way up");
  if (s.canMerge === true) parts.push("can be merged now");
  return { stack: parts.length ? parts.join(" · ") : null, mergeNow: s.canMerge === true };
}

// When a machine last wrote a card's ocnus attachment in Linear, as `task
// ls` gives it, to the minute, as "2026-12-08 14:02 UTC".
function whenWritten(at) {
  return typeof at === "string" && at.length >= 16 ? `${at.slice(0, 10)} ${at.slice(11, 16)} UTC` : "a time Linear did not say";
}

// The row `row` of a card that another machine has in Linear, as `task ls`
// gives its holder `h`: its steps at the step of its newest hand-off,
// Released, for one that machine has released, or the machine's name, for
// one it holds, with `held`, the line under its title that names the
// machine whole and the step, as `held by mac-b at build`, since the word's
// cell cuts a long name short, and `pick`, which draws Pick up or Take in
// place of Start, with the machine and when it last wrote the card's
// attachment.
function awayRow(row, h, steps) {
  const released = h.released === true;
  const step = typeof h.step === "string" ? h.step : "";
  return { ...row, at: steps.indexOf(step), box: null, tip: step, word: released ? "Released" : h.machine, tone: null,
    held: released ? null : `held by ${h.machine}${step ? ` at ${step}` : ""}`,
    pick: { machine: h.machine, released, at: whenWritten(h.at) } };
}

// The row of a card in Linear, under its parent's row: `k` as `task ls`
// lists it, with its status, `c` as the log gives it, or null for a card
// with no hand-offs, `place` its place among its parent's sub-issues,
// undefined for a card with no parent, and `me` this machine's name, as
// `task ls` gives it, or null.
// The first that fits: a running or parked card's row; Released, with Pick
// up, or the machine's name, with Take, for a card whose holder is another
// machine, whatever its status, that machine's (awayRow); Held, with what
// it waits on and no Start, whatever its status, its steps at HELD_AT once it
// is approved, as its waits says, and none reached before; Not
// started, with Start, for a card of a status of NOT_STARTED that nothing
// holds and that its waits does not say is approved, since Start would
// write an approved card up again; else its steps and its word, or its
// status in Linear in grey when it has none.
// Each has its stack's line under its title, when it is in one.
function linearRow(k, c, steps, place, me) {
  if (c?.running === true || c?.parked === true) return { ...runningRow(c, k, steps, false), place, ...stackLine(k) };
  const row = { id: k.id, title: k.title ?? "", parent: null, place, steps, time: null, tok: null, opens: false,
    ...stackLine(k) };
  const h = k.holder;
  if (h && typeof h.machine === "string" && h.machine !== me) return awayRow(row, h, steps);
  if (k.held === true) {
    const waits = (Array.isArray(k.waitsOn) ? k.waitsOn : []).map((w) => w?.id).filter(Boolean);
    const approved = k.waits === true;
    return { ...row, at: approved ? steps.indexOf(HELD_AT) : -1, box: null, tip: approved ? HELD_AT : "", word: "Held",
      tone: null, waits: waits.length ? `waits on ${waits.join(", ")}` : null };
  }
  if (NOT_STARTED.has(k.status?.type) && k.waits !== true) {
    return { ...row, at: -1, box: null, tip: "", word: "Not started", tone: null, start: true };
  }
  return { ...row, at: c ? steps.indexOf(c.stand) : -1, box: c?.word ? c.mark ?? null : null, tip: c?.stand ?? "",
    word: c?.word ?? k.status?.name ?? "", tone: c?.word ? c.mark ?? null : null };
}

// The cards that are running or parked, as the log says, in the order of
// need, and then by ID, so that a row moves only when its word changes, with
// a card that is built on another such card under it, as order.js gives
// them: every running or parked card has a row, so the toggle counts them
// all. A row's depth is how many levels in it starts, and its on the ID of
// the card its card is built on when that card has no row to draw it under,
// as one that has merged or is neither running nor parked, else null. A
// card that `task ls` does not list, as every card when it failed, has no
// title and no line about its parent.
// A row here, and only here, has Close when the log says its card can be
// closed, which reads Closing… while the log says a close waits for it.
function agentRows(log, listed) {
  return agentOrder(log.cards).map(({ c, depth, on }) => ({
    ...runningRow(c, listed.get(c.card.toUpperCase()) ?? null, log.steps, true),
    close: c.close === true, closing: c.closing === true, depth, on }));
}

// The cards the log `log` gives, by their IDs in upper case.
function loggedOf(log) {
  return new Map(log.cards.filter((c) => typeof c?.card === "string").map((c) => [c.card.toUpperCase(), c]));
}

// A parent card's row, in Linear and in Machines: `p` is the parent as its
// sub-issues give it, with its ID, its title, how many sub-issues it has and
// how many of them are done, and `c` the parent as the log gives it, or null.
// The row is its ID, its title, its word when it is running or parked or "no
// agent", and how many of its sub-issues have merged, as `1/4 merged`. A
// click opens its agent when it is running or parked, as a card's does.
function parentRow(p, c) {
  const live = c?.running === true || c?.parked === true;
  return { head: true, id: p.id, title: p.title ?? "", word: live ? c.word ?? "" : "no agent",
    tone: live ? c.mark ?? null : null, merged: `${p.done ?? 0}/${p.subIssues ?? 0} merged`, opens: live,
    resumes: c?.parked === true };
}

// The cards `task ls` listed, each under its parent's row: the parents by ID,
// the highest number first, each card by its place, then the cards with no
// parent under a line of their own. A parent's row is the one parentRow()
// gives. A card that is a parent heads its own group alone.
// `me` is this machine's name, as `task ls` gives it, or null.
function linearRows(cards, log, me) {
  const logged = loggedOf(log);
  const heads = new Set(cards.filter((k) => k.parent?.id).map((k) => String(k.parent.id).toUpperCase()));
  const groups = new Map();
  const loose = [];
  for (const k of cards) {
    if (heads.has(k.id.toUpperCase())) continue;
    if (!k.parent?.id) {
      loose.push(k);
      continue;
    }
    const id = String(k.parent.id).toUpperCase();
    if (!groups.has(id)) groups.set(id, { parent: k.parent, kids: [] });
    groups.get(id).kids.push(k);
  }
  const rows = [];
  for (const [id, g] of [...groups].sort((a, b) => idOrder(b[0], a[0]))) {
    rows.push(parentRow(g.parent, logged.get(id) ?? null));
    g.kids.sort((a, b) => (a.place ?? Infinity) - (b.place ?? Infinity) || idOrder(a.id, b.id));
    // A sub-issue's row has no line about its parent, so its of, the parent's
    // ID and title, is what a search finds it by (search.js).
    const of = `${g.parent.id} ${g.parent.title ?? ""}`.trim();
    for (const k of g.kids) {
      const place = `${k.place ?? "?"}/${g.parent.subIssues ?? "?"}`;
      rows.push({ ...linearRow(k, logged.get(k.id.toUpperCase()) ?? null, log.steps, place, me), of });
    }
  }
  if (loose.length) {
    rows.push({ loose: true, text: "No parent card" });
    for (const k of loose.sort((a, b) => idOrder(b.id, a.id))) {
      rows.push(linearRow(k, logged.get(k.id.toUpperCase()) ?? null, log.steps, undefined, me));
    }
  }
  return rows;
}

// Machines' rows of the open cards `cards`, as `task ls` lists them, each
// with its space on the Dashboard: a head for each machine that holds a
// card, with its count, followed by the cards it holds, then No machine,
// with its count, and the cards no machine holds, as machines.js gives them,
// whenever any card is listed. Each card's row is the one
// Linear draws it with (linearRow), and a parent card's the one Linear
// draws its parent's with (parentRow), with the sub-issues under it with
// their places and the line about its parent on any other sub-issue, as
// machines.js adds them. Each row has its space, when its card has one,
// which row() and head() draw before its ID. `logFor` gives the log of a
// card's space, and `me` is this machine's name, as `task ls` gives it, or
// null.
function machinesRows(cards, logFor, me) {
  const seen = new Map();
  const logged = (log) => {
    if (!seen.has(log)) seen.set(log, loggedOf(log));
    return seen.get(log);
  };
  const inSpace = (k, row) => (typeof k.space === "string" ? { ...row, space: k.space } : row);
  return machineRows(cards, me, (k) => {
    const log = logFor(k);
    return inSpace(k, linearRow(k, logged(log).get(k.id.toUpperCase()) ?? null, log.steps, undefined, me));
  }, (k, p) => inSpace(k, parentRow(p, logged(logFor(k)).get(k.id.toUpperCase()) ?? null)));
}

// The open cards that `task ls` lists for one space, `got`, each with its
// status.
function openCards(got) {
  const cards = [];
  for (const s of got?.statuses ?? []) {
    for (const k of s?.cards ?? []) {
      if (typeof k?.id === "string") cards.push({ ...k, status: { name: s.name, type: s.type } });
    }
  }
  return cards;
}

// What each view shows of the space in `folder`, from what was read for it:
// `found`, the space, or why it is not known; `got`, its cards as `task ls`
// lists them, with this machine's name, or what it said; and `log`, what
// `task log` gives, or what it said. Each view is { rows } or { line }, the
// one line that stands in their place, and counts are what each side of the
// toggle shows: how many cards are running, how many are open in Linear,
// and how many machines hold an open card in Machines, without No machine,
// as machines.js counts them, or null when they are not known. Machines
// stands as Linear does, with the same line when Linear has one, so No
// machine shows only where Machines has rows: never where the cards could
// not be read, nor where no card is open.
function shape(folder, found, got, log) {
  const line = (text, error = false) => ({ line: text, error });
  const counts = { agents: null, linear: null, machines: null };
  const all = (v) => ({ agents: v, linear: v, machines: v });
  if (folder === null || (found && !found.space && !found.error)) {
    return { space: null, counts, ...all(line(NOT_A_SPACE)) };
  }
  if (!found) return { space: null, counts, ...all(line(READING)) };
  if (found.error) return { space: null, counts, ...all(line(found.error, true)) };
  const cards = openCards(got);
  const listed = new Map(cards.map((k) => [k.id.toUpperCase(), k]));
  if (got?.statuses) {
    counts.linear = cards.length;
    counts.machines = machineCount(cards);
  }
  let agents;
  if (!log) agents = line(READING);
  else if (log.error) agents = line(log.error, true);
  else {
    const rows = agentRows(log, listed);
    counts.agents = rows.length;
    agents = rows.length ? { rows } : line(NONE_RUNNING);
  }
  let linear;
  if (!got) linear = line(READING);
  else if (got.error) linear = line(got.error, true);
  else if (!log) linear = line(READING);
  else if (log.error) linear = line(log.error, true);
  else {
    const rows = linearRows(cards, log, typeof got.machine === "string" ? got.machine : null);
    linear = rows.length ? { rows } : line(NONE_OPEN);
  }
  const machines = linear.rows
    ? { rows: machinesRows(cards, () => log, typeof got.machine === "string" ? got.machine : null) }
    : linear;
  return { space: found.space, counts, agents, linear, machines };
}

// What each view shows on the Dashboard, from what was read for every
// space: `listed`, the spaces `space ls` lists, each with its name and
// folder; `got`, what `task ls --all` gave, { parts } or what it said; and
// `log`, what `task log --all` gave, the same way. Each space's part is what
// shape() gives for that space alone, from its own part of each, or what a
// read that failed as a whole said, and a view is { parts }, each with the
// space's name and its rows or its one line, or { line } in place of them
// all. Agents leaves out a space with no card running, and says so in one
// line when no space has one. Machines is not in parts: it is { rows }, one
// list of every space's open cards, each with its space, so that each
// machine's cards from every space come under one head, after a line for
// each space whose cards could not be listed, which says why. The toggle's
// counts for Agents and Linear are the sums of the spaces' counts that are
// known, and Machines counts the machines that hold an open card in any
// space whose count is known, each machine once, however many spaces it
// holds cards in, so it is no sum.
function board(listed, got, log) {
  const line = (text, error = false) => ({ line: text, error });
  const counts = { agents: null, linear: null, machines: null };
  if (listed.length === 0) {
    return { space: null, counts, agents: line(NO_SPACES), linear: line(NO_SPACES), machines: line(NO_SPACES) };
  }
  const mine = (read, name) => (read?.parts ? read.parts.find((p) => p?.space === name) ?? null : read);
  const each = listed.map((s) => ({ space: s.name, ...shape(s.folder, { space: s.name }, mine(got, s.name), mine(log, s.name)) }));
  for (const name of ["agents", "linear"]) {
    const known = each.map((s) => s.counts[name]).filter((n) => n !== null);
    if (known.length) counts[name] = known.reduce((a, b) => a + b, 0);
  }
  const counted = each.filter((s) => s.counts.machines !== null);
  if (counted.length) counts.machines = machineCount(counted.flatMap((s) => openCards(mine(got, s.space))));
  // In place of every space's part: a read not done yet, or one that failed
  // as a whole.
  const whole = (read) => (!read ? line(READING) : read.error ? line(read.error, true) : null);
  const running = each.filter((s) => s.agents.rows || s.agents.error).map((s) => ({ space: s.space, ...s.agents }));
  const agents = whole(log) ?? (running.length ? { parts: running } : line(NONE_RUNNING));
  const linear = whole(got) ?? whole(log) ?? { parts: each.map((s) => ({ space: s.space, ...s.linear })) };
  let machines = whole(got) ?? whole(log);
  if (!machines) {
    const notes = each.filter((s) => s.linear.error).map((s) => ({ note: `${s.space}: ${s.linear.line}`, error: true }));
    const cards = [];
    const logs = new Map();
    let me = null;
    for (const s of each) {
      if (!s.linear.rows) continue;
      const part = mine(got, s.space);
      if (me === null && typeof part.machine === "string") me = part.machine;
      logs.set(s.space, mine(log, s.space));
      for (const k of openCards(part)) cards.push({ ...k, space: s.space });
    }
    const rows = [...notes, ...machinesRows(cards, (k) => logs.get(k.space), me)];
    machines = rows.length ? { rows } : line(NONE_OPEN);
  }
  return { space: null, counts, agents, linear, machines };
}

// What shape() or board() gives, `s`, narrowed to the search `query`, as
// search.js narrows each view's rows: a space's own rows, or on the Dashboard
// each space's, where a space left with no row, or with only its one line,
// is left out. Machines is narrowed by narrowMachines, and on the Dashboard
// as one list, whose lines for the spaces whose cards could not be listed
// come before its first head, so that a search leaves them out. NO_MATCH
// stands in place of the rows when no card is left. A
// view that is one line already stays as it is, and so do the counts. An
// empty search changes nothing.
function searched(s, query) {
  if (String(query ?? "").trim() === "") return s;
  const narrow = { agents: narrowAgents, linear: narrowLinear, machines: narrowMachines };
  const out = { ...s };
  for (const name of Object.keys(narrow)) {
    const v = s[name];
    if (v.rows) {
      const rows = narrow[name](v.rows, query);
      out[name] = rows.length ? { rows } : { line: NO_MATCH, error: false };
    } else if (v.parts) {
      const parts = v.parts.filter((p) => p.rows).map((p) => ({ ...p, rows: narrow[name](p.rows, query) }))
        .filter((p) => p.rows.length);
      out[name] = parts.length ? { parts } : { line: NO_MATCH, error: false };
    }
  }
  return out;
}

// What shape() or board() gives, `s`, with the row of each card on the fast
// track `fast` marked, as fast.js marks each view's rows: a space's own rows,
// or on the Dashboard each space's. A view that is one line stays as it is,
// and so do the counts. With no fast track, nothing is marked.
function marked(s, fast) {
  const out = { ...s };
  for (const name of ["agents", "linear", "machines"]) {
    const v = s[name];
    if (v?.rows) out[name] = { ...v, rows: markFast(v.rows, fast) };
    else if (v?.parts) out[name] = { ...v, parts: v.parts.map((p) => (p.rows ? { ...p, rows: markFast(p.rows, fast) } : p)) };
  }
  return out;
}

export default class CardList extends View {
  init(_props, cx) {
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.view = "agents"; // the view that shows, until the human picks another
    // The folder of the shown space that the space below was looked up for,
    // and what was found: { space } with its name or null, or { error }, or
    // for the Dashboard's folder, { dashboard }, every space with its name
    // and folder.
    this.folder = undefined;
    this.found = null;
    // Its cards, as `task ls` lists them: { statuses } or { error }, or on
    // the Dashboard, { parts }, each space's, or { error }.
    this.got = null;
    this.cardsAt = 0;
    this.cardsBusy = false;
    // What `task log` gives: { cards, steps } or { error }, or on the
    // Dashboard, { parts }, each space's, or { error }, for the folder
    // logFor, and what Herdr showed of the space's tabs then.
    this.log = null;
    this.logFor = undefined;
    this.logAt = 0;
    this.logBusy = false;
    this.logAgain = false; // read again as soon as the read under way is done
    this.seen = null;
    // The cards on this machine's test fast track, as fast.js reads `tests
    // fast --json`: { cards, share }, or null when it can't be read.
    this.fast = null;
    this.fastBusy = false;
    this.starting = null; // the card whose `task new` is running, by its key (cardKey)
    this.closing = null; // the card whose `task close` is running, by its key
    this.resuming = null; // the card whose `task resume` is running, by its key
    // The card whose `task pickup` is running, from Pick up or Take, by its
    // key, and the card whose Take waits on its second click, the sample's
    // under check, with when it was first clicked.
    this.picking = null;
    this.taking = checking() ? SAMPLE_TAKING : null;
    this.takingAt = 0;
    this.opening = null; // the space whose `space open` is running, from a click on the Dashboard
    // Each close that `task close` did, by space and card (cardKey): { id,
    // at, again }, with when it was done and whether it was the run once
    // more, until a read of the log after it shows how it ended (closeEnded).
    this.closes = new Map();
    this.drawn = null; // what the last redraw showed, to redraw only on a change
    // The search, which both views share, empty as Herdr starts, and a box
    // for each view, since each has its own placeholder, what the view lists,
    // and a box's placeholder cannot change. search() keeps their text the
    // same. They are made before checking() returns, so that check draws
    // them. Escape is read round the box, with this handle.
    this.query = "";
    this.boxes = {};
    for (const name of Object.keys(VIEWS)) {
      const box = InputState.new({ placeholder: VIEWS[name] });
      box.on("change", (_e, cx) => this.search(box.value(), cx));
      this.boxes[name] = box;
    }
    this.handle = cx.focus_handle();
    if (checking()) return;
    cx.timer.every(LOOK_MS, (cx) => this.look(cx));
    this.look(cx);
  }

  // Runs the ocnus command. With `fallback`, a command that cannot run is
  // tried again as the copy this mod is linked from (Herdr may have been
  // started without the user's PATH). Only the readings ask for that: they
  // only read, and the cards have been listed before there is a card to
  // start. A start never does, because its failure may be a timeout with the
  // first run still opening the tab.
  async ocnus(args, { fallback = false, timeout = TIMEOUT_MS } = {}) {
    // ocnus, through env, as the caller, or dashboard for task ls --all. env
    // exits 127 when it finds no such command, and 126 when it cannot run it,
    // saying so, where exec would have rejected for the command itself: so
    // does this.
    const caller = args[0] === "task" && args[1] === "ls" && args[2] === "--all" ? DASHBOARD_CALLER : CALLER;
    const viaEnv = async (cmd) => {
      const r = await exec(ENV, [`OCNUS_CALLER=${caller}`, cmd, ...args], { timeout });
      if ((r.code === 126 || r.code === 127) && r.stderr.startsWith("env: ")) throw new Error(r.stderr.trim());
      return r;
    };
    try {
      return await viaEnv(this.cmd);
    } catch (e) {
      if (!fallback || this.cmd !== "ocnus") throw e;
      const link = await exec("readlink", [`${appHome()}/mods/card-list`]);
      const at = link.stdout.trim();
      if (link.code !== 0 || !at.endsWith(LINKED_AT)) throw e;
      this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return viaEnv(this.cmd);
    }
  }

  // Read the cards again when another space is showing, or when they are a
  // minute old, the log as `lookLog` says, and the fast track each time.
  // When ocnus could not list the spaces, they are tried again as often as
  // the log is read. Nothing is read while nobody can see the window.
  look(cx) {
    if (window()?.visible === false) return;
    const every = this.found?.error ? LOG_MS : CARDS_MS;
    if (shownFolder() !== this.folder || Date.now() - this.cardsAt >= every) this.readCards(cx);
    this.lookLog(cx);
    this.readFast(cx);
  }

  // Read the cards on this machine's test fast track, with whether test runs
  // share, from `tests fast --json`, one read at a time, then redraw, which
  // draws only on a change. When it fails, or gives no list, as an ocnus too
  // old to have the fast track, there is none, and no row is marked.
  readFast(cx) {
    if (this.fastBusy) return;
    this.fastBusy = true;
    cx.spawn(async (cx) => {
      let fast = null;
      try {
        const r = await this.ocnus(["tests", "fast", "--json"], { fallback: true });
        fast = r.code === 0 ? fastOf(parse(r.stdout)) : null;
      } catch {
        fast = null;
      }
      this.fast = fast;
      this.fastBusy = false;
      this.redraw(cx);
    });
  }

  // Look up the ocnus space of the shown folder, then read its log at once,
  // and its cards, which wait on Linear, or every space's on the Dashboard.
  readCards(cx) {
    if (this.cardsBusy) return;
    this.cardsBusy = true;
    const folder = shownFolder();
    cx.spawn(async (cx) => {
      const found = await this.find(folder);
      if (folder !== this.folder) this.got = null;
      this.folder = folder;
      this.found = found;
      this.logAgain = true;
      this.lookLog(cx);
      this.redraw(cx);
      const got = found.dashboard ? await this.readList(null) : found.space ? await this.readList(found.space) : null;
      if (folder === this.folder) this.got = got;
      this.cardsAt = Date.now();
      this.cardsBusy = false;
      this.redraw(cx);
      // A space chosen while this was being read is read now, not at the
      // next look.
      if (shownFolder() !== this.folder) this.readCards(cx);
    });
  }

  // Read the log again when Herdr's tabs in the shown space have changed, or
  // on the Dashboard in any space's, when it is 6 seconds old, and after the
  // space is looked up. There is nothing to read until the shown folder's
  // space, or that it is the Dashboard's, is known. On the Dashboard, `space`
  // is null, for the log of every space.
  lookLog(cx) {
    if (this.logBusy) return;
    const folder = shownFolder();
    const found = folder === this.folder ? this.found : null;
    if (!found?.space && !found?.dashboard) return;
    const space = found.dashboard ? null : found.space;
    const seen = herdrSees(found.dashboard ? found.dashboard.map((s) => s.folder) : [folder]);
    if (!this.logAgain && folder === this.logFor && seen === this.seen && Date.now() - this.logAt < LOG_MS) return;
    this.logBusy = true;
    this.logAgain = false;
    cx.spawn(async (cx) => {
      const at = Date.now();
      const log = await this.readLog(space);
      this.log = log;
      this.logFor = folder;
      this.seen = seen;
      this.logAt = Date.now();
      this.logBusy = false;
      this.redraw(cx);
      if (log.parts) for (const p of log.parts) this.closeEnded(p.space, p, at, cx);
      else this.closeEnded(space, log, at, cx);
      if (this.logAgain) this.lookLog(cx);
    });
  }

  // A redraw of a mod redraws the whole window, so only when what the list
  // shows has changed.
  redraw(cx) {
    const drawn = JSON.stringify(this.shown());
    if (drawn === this.drawn) return;
    this.drawn = drawn;
    cx.notify();
  }

  // What both views show of the space that is showing, or on the Dashboard
  // of every space, from what was read for it, with the cards on the fast
  // track marked.
  shown() {
    const folder = shownFolder();
    const mine = folder === this.folder;
    const log = folder === this.logFor ? this.log : null;
    if (mine && this.found?.dashboard) return marked(board(this.found.dashboard, this.got, log), this.fast);
    return marked(shape(folder, mine ? this.found : null, mine ? this.got : null, log), this.fast);
  }

  // Whether the Dashboard shows, as the shown folder was last looked up.
  onDashboard() {
    return shownFolder() === this.folder && Boolean(this.found?.dashboard);
  }

  // The ocnus space whose folder is `folder`: { space } with its name, or
  // null when it is none, or { error } when ocnus cannot list the spaces. For
  // the Dashboard's folder, { space: null, dashboard }, with every space's
  // name and folder, which its cards' tabs are found by.
  async find(folder) {
    if (folder === null) return { space: null };
    try {
      const r = await this.ocnus(["space", "ls", "--json"], { fallback: true });
      const got = r.code === 0 ? parse(r.stdout) : null;
      const listed = got?.spaces;
      if (!Array.isArray(listed)) return { error: r.code === 0 ? OLD_CLI : failure(r, "ocnus space ls") };
      if (got.dashboard?.folder === folder) {
        return { space: null, dashboard: listed.map((s) => ({ name: String(s?.name ?? ""), folder: s?.folder ?? null })) };
      }
      return { space: listed.find((s) => s.folder === folder)?.name ?? null };
    } catch (e) {
      return { error: `Could not run ocnus: ${e?.message ?? e}` };
    }
  }

  // The space's open cards, under their statuses, with this machine's name,
  // which tells the cards another machine holds, or what `task ls` said.
  // With null, every space's, for the Dashboard: { parts }, a part for each
  // space, { space, statuses, machine } or { space, error } with what `task
  // ls --all` says for a space it could not list.
  async readList(space) {
    try {
      if (space === null) {
        const r = await this.ocnus(["task", "ls", "--all", "--json"], { fallback: true, timeout: LIST_TIMEOUT_MS });
        const all = r.code === 0 ? parse(r.stdout)?.spaces : null;
        if (!Array.isArray(all)) return { error: r.code === 0 ? OLD_CLI : failure(r, "ocnus task ls --all") };
        return { parts: all.map((p) => Array.isArray(p?.statuses)
          ? { space: p.space, statuses: p.statuses, machine: p.machine ?? null }
          : { space: String(p?.space ?? ""), error: p?.error || "ocnus task ls failed" }) };
      }
      const r = await this.ocnus(["task", "ls", space, "--json"], { fallback: true, timeout: LIST_TIMEOUT_MS });
      const list = r.code === 0 ? parse(r.stdout) : null;
      if (Array.isArray(list?.statuses)) return { statuses: list.statuses, machine: list.machine ?? null };
      return { error: r.code === 0 ? OLD_CLI : failure(r, "ocnus task ls") };
    } catch (e) {
      return { error: `Could not run ocnus: ${e?.message ?? e}` };
    }
  }

  // The space's cards that have hand-offs, as `task log` gives them, with
  // the steps in order, or what it said. With null, every space's, for the
  // Dashboard: { parts }, a part for each space, the same with its space,
  // or { space, error } with what `task log --all` says for a space it could
  // not read.
  async readLog(space) {
    const all = space === null;
    try {
      const r = await this.ocnus(all ? ["task", "log", "--all", "--json"] : ["task", "log", space, "--json"], { fallback: true });
      const got = r.code === 0 ? parse(r.stdout) : null;
      if (all && Array.isArray(got?.spaces)) {
        return { parts: got.spaces.map((p) => ({ space: String(p?.space ?? ""),
          ...(p?.error ? { error: p.error } : logOf(p) ?? { error: OLD_CLI }) })) };
      }
      const log = all ? null : logOf(got);
      return log ?? { error: r.code === 0 ? OLD_CLI : failure(r, all ? "ocnus task log --all" : "ocnus task log") };
    } catch (e) {
      return { error: `Could not run ocnus: ${e?.message ?? e}` };
    }
  }

  // Runs `task new` for a card, in its own space, one at a time, as the
  // Cards panel's Start does. On the Dashboard it runs it with --no-focus,
  // which opens the card's tab without Herdr showing it, so that the
  // Dashboard stays. Once it is done, the log is read again: the card's tab
  // is open, and its row a running one.
  start(space, id, cx) {
    if (this.starting) return;
    this.starting = cardKey(space, id);
    const stay = this.onDashboard() ? ["--no-focus"] : [];
    cx.notify();
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["task", "new", space, id, ...stay], { timeout: START_TIMEOUT_MS });
        if (r.code !== 0) failed = said(r) || "ocnus task new failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      if (failed !== null) notify({ title: `Could not start ${id}`, body: failed, level: "error" });
      this.starting = null;
      cx.notify();
      this.logAgain = true;
      this.lookLog(cx);
    });
  }

  // A click on Pick up, which picks the card up at once, or on Take: its
  // first click asks, and turns the button into Take from <machine>? for
  // TAKE_MS, and only a second click in that time takes the card.
  pickClick(space, r, cx) {
    const key = cardKey(space, r.id);
    if (!r.pick.released && (this.taking !== key || Date.now() - this.takingAt >= TAKE_MS)) {
      const at = Date.now();
      this.taking = key;
      this.takingAt = at;
      cx.timer.after(TAKE_MS, (cx) => {
        if (this.taking !== key || this.takingAt !== at) return;
        this.taking = null;
        cx.notify();
      });
      cx.notify();
      return;
    }
    this.taking = null;
    this.pickUp(space, r.id, !r.pick.released, cx);
  }

  // Runs `task pickup` for a card, with --take for one another machine holds
  // and has not released, in its own space, one card at a time, as start()
  // runs task new, with no fallback, since one that timed out may have
  // opened the tab. On the Dashboard it runs it with --no-focus, so that the
  // Dashboard stays. When it fails, a notification shows what ocnus said.
  // Once it is done, the log is read again, and the cards at the next look:
  // the card's tab is open, its row a running one, and Linear has it held
  // by this machine.
  pickUp(space, id, take, cx) {
    if (this.picking) return;
    this.picking = cardKey(space, id);
    const stay = this.onDashboard() ? ["--no-focus"] : [];
    cx.notify();
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["task", "pickup", space, id, ...(take ? ["--take"] : []), ...stay],
          { timeout: PICKUP_TIMEOUT_MS });
        if (r.code !== 0) failed = said(r) || "ocnus task pickup failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      if (failed !== null) notify({ title: `Could not ${take ? "take" : "pick up"} ${id}`, body: failed, level: "error" });
      this.picking = null;
      this.cardsAt = 0;
      cx.notify();
      this.logAgain = true;
      this.lookLog(cx);
    });
  }

  // Runs `task close --detach` for a card, one at a time, as start() runs
  // task new. It puts the card's agent session away at once when the agent's
  // turn has ended, or leaves herdr-core to wait for the turn to end, however
  // long it lasts. When it fails, a notification shows what ocnus said. Once
  // it is done, the log is read again: the card's row has gone, or stays
  // without Close once the card is parked, as a card that waits on the human
  // is, or reads Closing… while its close waits. A close that worked is kept
  // until a read after it shows how it ended (closeEnded), and `again` marks
  // the run once more that this may lead to.
  closeCard(space, id, cx, again = false) {
    if (this.closing) return;
    this.closing = cardKey(space, id);
    cx.notify();
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["task", "close", space, id, "--detach"], { timeout: CLOSE_TIMEOUT_MS });
        if (r.code !== 0) failed = said(r) || "ocnus task close failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      if (failed !== null) notify({ title: `Could not close ${id}`, body: failed, level: "error" });
      else this.closes.set(cardKey(space, id), { id, at: Date.now(), again });
      this.closing = null;
      cx.notify();
      this.logAgain = true;
      this.lookLog(cx);
    });
  }

  // What a read of the log of `space`, begun at `at`, shows of each close
  // done before it began. One whose card the log says a close still waits
  // for is left to herdr-core. Any other is let go, but when the card can
  // still be closed, its session was left open, as when the agent did not
  // exit once its turn ended, and Close runs once more, so that what stops
  // it shows in ocnus's words. The close of that run is let go however it
  // ends. A close let go no longer makes its button read Closing…, which
  // what the list shows does not say, so it is redrawn.
  closeEnded(space, log, at, cx) {
    if (!Array.isArray(log?.cards)) return;
    let gone = false;
    for (const [key, { id, at: done, again }] of this.closes) {
      if (key !== cardKey(space, id) || at < done) continue;
      const c = log.cards.find((k) => typeof k?.card === "string" && k.card.toUpperCase() === id.toUpperCase());
      if (c?.closing === true) continue;
      if (c?.close === true && !again) {
        if (this.closing) continue;
        this.closes.delete(key);
        this.closeCard(space, id, cx, true);
      } else {
        this.closes.delete(key);
        gone = true;
      }
    }
    if (gone) cx.notify();
  }

  // A click on a row that opens its card's agent: a parked card's resumes
  // the card first (resumeAgent), and any other's opens its agent at once
  // (openAgent).
  openRow(space, r, cx) {
    if (r.resumes) this.resumeAgent(space, r.id, cx);
    else this.openAgent(space, r.id, cx);
  }

  // A click on a parked card's row: runs `task resume` for it, in its own
  // space, one card at a time, as start() runs task new, with no fallback,
  // since one that timed out may have opened the tab. On the Dashboard it
  // runs it with --no-focus, which opens the card's tab without Herdr
  // showing it, so that the Dashboard stays until openAgent() shows the
  // card's space. Once ocnus says it has resumed the card, its agent opens
  // as a running card's does (openAgent). When it fails, a notification
  // shows what ocnus said, and nothing opens. Either way the log is read
  // again: the card's tab is open, and its row a running one.
  resumeAgent(space, id, cx) {
    if (this.resuming) return;
    this.resuming = cardKey(space, id);
    const stay = this.onDashboard() ? ["--no-focus"] : [];
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["task", "resume", space, id, ...stay], { timeout: RESUME_TIMEOUT_MS });
        if (r.code !== 0) failed = said(r) || "ocnus task resume failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.resuming = null;
      if (failed !== null) notify({ title: `Could not resume ${id}`, body: failed, level: "error" });
      else this.openAgent(space, id, cx);
      cx.notify();
      this.logAgain = true;
      this.lookLog(cx);
    });
  }

  // A click on a running card's row, or on a parked card's once it has
  // resumed: sets Herdr's shared value ocnus.open to the card, which the
  // opened agent shows on the right of the layout. On the Dashboard it then
  // shows the card's own space, since the opened agent shows a card only of
  // the space that is showing.
  openAgent(space, id, cx) {
    const dashboard = this.onDashboard();
    setShared(OPEN, { space, card: id });
    if (dashboard) this.showSpace(space, cx);
  }

  // Shows the ocnus space `name`, from the Dashboard, as a click on it in the
  // Ocnus spaces panel does (pick() there): with the commands show.js gives
  // for the Herdr space at its folder, or, when Herdr has none, once `ocnus
  // space open` has opened it with no error, with those opened() gives,
  // after DRAWN_MS. One space opens at a time. When it cannot be opened, a
  // notification shows what ocnus said, and the Dashboard stays.
  showSpace(name, cx) {
    const folder = this.found?.dashboard?.find((s) => s.name === name)?.folder ?? null;
    const open = folder === null ? null : spaces().find((s) => !s.machine && s.folder === folder);
    if (open) {
      runAll(commands(layout(), open));
      return;
    }
    if (this.opening) return;
    this.opening = name;
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["space", "open", name]);
        if (r.code !== 0) failed = said(r) || "ocnus space open failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      if (failed !== null) notify({ title: `Could not open ${name}`, body: failed, level: "error" });
      else cx.timer.after(DRAWN_MS, () => runAll(opened(layout(), spaces(), folder)));
      this.opening = null;
    });
  }

  // Show the view `name`, agents, linear or machines.
  pick(name, cx) {
    if (this.view === name) return;
    this.view = name;
    cx.notify();
  }

  // Sets the search to `text`, as typed in either view's box, or "" to
  // empty it, and puts the same text in the other box, so that it stays when
  // the other view shows. The list is drawn again, narrowed to it. A box
  // whose text is already `text` is left as it is, so that a change it gives
  // for being set does not set the other again.
  search(text, cx) {
    this.query = text;
    for (const box of Object.values(this.boxes)) if (box.value() !== text) box.set_value(text);
    cx.notify();
  }

  // The toggle, each side with its count, as shape() and board() give them:
  // how many cards Agents and Linear have, and how many machines hold one in
  // Machines. Then the search box of the view that shows, with what that view
  // lists as its placeholder while it is empty, and × to empty it while
  // `query`, the search, is not. Escape in the box empties it too.
  header(view, counts, query, t) {
    const side = (name, label, n) => h_flex().id(`card-list-${name}`).flex_none().h(26).px(12).gap(6).items_center()
      .rounded(7).text_size(12.5).font_semibold()
      .when(view === name, (el) => el.bg(t.selected).text_color(t.foreground))
      .when(view !== name, (el) => el.text_color(t.muted).cursor_pointer().hover((s) => s.bg(t.hover))
        .on_click((_e, cx) => this.pick(name, cx)))
      .child(label)
      .when(n !== null, (el) => el.child(div().font_normal().text_color(t.dim).child(String(n))));
    return h_flex().h(48).flex_none().px(16).gap(10).items_center()
      .child(h_flex().flex_none().p(2).gap(2).rounded(9).border_1().border_color(t.border).bg(t.chrome)
        .child(side("agents", "Agents", counts.agents))
        .child(side("linear", "Linear", counts.linear))
        .child(side("machines", "Machines", counts.machines)))
      .child(h_flex().id("card-list-search").flex_1().min_w(0).h(30).pr(4).gap(4).items_center().rounded(8)
        .border_1().border_color(t.input).bg(t.background)
        .track_focus(this.handle)
        .on_key_down((e, cx) => {
          if (e.key !== "escape" || this.query === "") return;
          cx.stop_propagation();
          this.search("", cx);
        })
        .child(Input.new(this.boxes[view]).flex_1().min_w(0).h(28).px(8).text_size(12).text_color(t.foreground))
        .when(query !== "", (el) => el.child(div().id("card-list-clear").size(22).flex_none().flex().items_center()
          .justify_center().rounded(6).text_color(t.dim).cursor_pointer().tooltip("Clear the search")
          .hover((s) => s.bg(t.hover).text_color(t.foreground))
          .on_click((_e, cx) => this.search("", cx))
          .child("×"))));
  }

  // The boxes of a card's steps, one for each step the log names, nine in
  // all, from research to pr: those before the step it stands on as done,
  // that step's in the colour of the card's mark, or in grey with none, and
  // the rest empty, with the step's name in the tooltip. A card that stands
  // on no step has empty boxes and no tooltip.
  bar(key, r, t) {
    const now = colors(t)[r.box] ?? t.muted;
    return h_flex().id(`${key}-steps`).flex_none().gap(3).items_center()
      .when(Boolean(r.tip), (el) => el.tooltip(r.tip))
      .children(r.steps.map((_s, i) => div().flex_none().w(10).h(4).rounded(2)
        .bg(i < r.at ? t.dim : i === r.at ? now : t.border)));
  }

  // Start, for a card not approved yet. One card starts at a time: it reads
  // Starting… while its `task new` runs, and the others wait.
  startButton(space, id, starting, t) {
    const mine = starting === cardKey(space, id);
    const waiting = Boolean(starting) && !mine;
    return h_flex().id(`card-list-start-${space}-${id}`).h(24).flex_none().px(10).gap(5).items_center().rounded(7)
      .border_1().border_color(t.input).bg(t.raised).text_size(11.5).text_color(t.foreground)
      .when(mine, (el) => el.text_color(t.muted)
        .child(svg(SPINNER).size(10).flex_none().text_color(t.working).spin(900)))
      .when(waiting, (el) => el.opacity(0.45))
      .when(!mine && !waiting, (el) => el.cursor_pointer().tooltip(`Start ${id}: open its tab with the agent running`)
        .hover((s) => s.bg(t.hover)).on_click((_e, cx) => this.start(space, id, cx)))
      .child(mine ? "Starting…" : "Start");
  }

  // Pick up, on a row of Linear whose card another machine has released,
  // and Take, on one another machine holds, in Start's place. One card is
  // picked up at a time: it reads Picking up… or Taking… while its `task
  // pickup` runs, and the others wait. Take reads Take from <machine>? while
  // it waits on its second click (pickClick), cut short for a long name.
  // Its tooltip names the machine and when it last wrote the card's
  // attachment in Linear. `mine` says whether its card's pickup runs.
  pickButton(space, r, t, mine = this.picking === cardKey(space, r.id)) {
    const key = cardKey(space, r.id);
    const p = r.pick;
    const waiting = Boolean(this.picking) && !mine;
    const asking = !p.released && this.taking === key;
    const label = mine ? (p.released ? "Picking up…" : "Taking…")
      : p.released ? "Pick up" : asking ? `Take from ${p.machine}?` : "Take";
    const tip = p.released
      ? `Released by ${p.machine} at ${p.at}. Pick up ${r.id}: hold it on this machine and open its tab with a fresh agent`
      : asking ? `Click again to take ${r.id} from ${p.machine}: what ${p.machine} did after ${p.at} stays there`
      : `Held by ${p.machine}, which last wrote it at ${p.at} and has not released it. Take ${r.id} from ${p.machine}, as from a machine that is lost: click twice`;
    return h_flex().id(`card-list-pick-${space}-${r.id}`).h(24).flex_none().max_w(PICK_MAX_PX).px(10).gap(5).items_center()
      .rounded(7).border_1().border_color(asking ? t.ansi3 : t.input).bg(t.raised).text_size(11.5).text_color(t.foreground)
      .when(mine, (el) => el.text_color(t.muted)
        .child(svg(SPINNER).size(10).flex_none().text_color(t.working).spin(900)))
      .when(waiting, (el) => el.opacity(0.45))
      .when(!mine && !waiting, (el) => el.cursor_pointer().tooltip(tip)
        .hover((s) => s.bg(t.hover)).on_click((_e, cx) => this.pickClick(space, r, cx)))
      .child(div().min_w(0).truncate().child(label));
  }

  // Close, on a row of Agents whose card can be closed. One card closes at a
  // time: it reads Closing…, with no click, while its `task close` runs,
  // until a read of the log after it shows how it ended, and while the log
  // says a close waits for the card in herdr-core, and the others wait. Its
  // click is its own, so that it does not open the card's agent too, as a
  // click on the row does.
  closeButton(space, r, t) {
    const busy = this.closing === cardKey(space, r.id) || r.closing || this.closes.has(cardKey(space, r.id));
    const waiting = Boolean(this.closing) && !busy;
    const press = (_e, cx) => {
      cx.stop_propagation();
      this.closeCard(space, r.id, cx);
    };
    return h_flex().id(`card-list-close-${space}-${r.id}`).h(24).flex_none().px(10).gap(5).items_center().rounded(7)
      .border_1().border_color(t.input).bg(t.raised).text_size(11.5).text_color(t.foreground)
      .when(busy, (el) => el.text_color(t.muted)
        .child(svg(SPINNER).size(10).flex_none().text_color(t.working).spin(900)))
      .when(waiting, (el) => el.opacity(0.45))
      .when(!busy && !waiting, (el) => el.cursor_pointer().hover((s) => s.bg(t.hover)).on_click(press)
        .tooltip(`Close ${r.id}: end its agent's session with /exit, then close its tab`))
      .child(busy ? "Closing…" : "Close");
  }

  // The mark on the row of a card on the fast track, after its title, with
  // what fast.js says in its tooltip, and dimmed while test runs share, when
  // the fast track changes nothing. `key` is its row's id.
  fastMark(key, r, t) {
    return div().id(`${key}-fast`).flex_none().px(5).rounded(4).border_1().border_color(t.ansi5).text_size(10.5)
      .text_color(t.ansi5).tooltip(r.fastTip)
      .when(Boolean(r.fastDim), (el) => el.opacity(0.45))
      .child(r.fast);
  }

  // A card's row: its place under its parent in Linear and Machines, then
  // its space in Machines on the Dashboard, its ID, its title and, in
  // Agents, the line under it, or in Linear and Machines the line that
  // names the machine that holds it and its step there, for a card another
  // machine holds, and its stack's line, green when it can be merged now,
  // its steps, its word, Close when its card can be closed, and at the end
  // its time and tokens, Start, Pick up or Take, or what it waits on, which
  // `wide` makes room for in Linear, and which Take from <machine>? may grow
  // past. In Agents, the row of a card
  // drawn under the card it is built on starts further in, by its depth, and
  // is in all else the row it would be alone. The line under the title
  // starts with the label of its card's agent when it can't be read, which
  // says what the human can do, or the label the log gives the card, as
  // `running ocnus-defects` for a Delegating card, then `out of date: ocnus
  // task restart <space> <card>` when its card's agent is out of date, then
  // the pull requests it waits on, as `waiting on ABC-15's pull request`,
  // then the card it is built on when its row is not under that card's, as
  // `on ABC-9`, then the line about its parent. Only a running or parked
  // card's row has a click, which opens its agent, a parked card's once it
  // has resumed it (openRow), and it is drawn selected while its agent is
  // the one open. A parked card's row has no Close: the log gives it none. A
  // row that matches the search has a border in the accent colour
  // (search.js), which the rows shown with it do not. A card on the fast
  // track has its mark after its title, which is cut short first.
  row(r, key, space, open, starting, wide, t) {
    const word = colors(t)[r.tone] ?? t.dim;
    const end = v_flex().w(wide ? 96 : 60).flex_none().items_end().justify_center().text_size(11.5).text_color(t.dim);
    const under = [r.unread, r.label, r.outdated ? `out of date: ocnus task restart ${space} ${r.id}` : null, r.waiting ?? null,
      r.on ? `on ${r.on}` : null, r.parent].filter(Boolean).join(" · ");
    return h_flex().id(key).flex_none().min_h(36).px(10).py(4).gap(10).items_center().rounded(8)
      .when(Boolean(r.hit), (el) => el.border_1().border_color(t.accent))
      .when(r.depth > 0, (el) => el.pl(10 + STACK_PX * r.depth))
      .when(r.opens && open, (el) => el.bg(t.selected))
      .when(r.opens && !open, (el) => el.cursor_pointer().hover((s) => s.bg(t.hover)))
      .when(r.opens, (el) => el.on_click((_e, cx) => this.openRow(space, r, cx)))
      .when(r.place !== undefined, (el) => el.child(div().w(30).flex_none().text_size(11).text_color(t.muted).child(r.place)))
      .when(Boolean(r.space), (el) => el.child(div().w(52).flex_none().truncate().text_size(11).text_color(t.muted)
        .child(r.space)))
      .child(div().w(58).flex_none().truncate().text_size(11.5).text_color(t.dim).child(r.id))
      .child(v_flex().flex_1().min_w(0)
        .child(h_flex().min_w(0).gap(6).items_center()
          .child(div().min_w(0).truncate().text_color(r.opens ? t.foreground : t.muted).child(r.title))
          .when(Boolean(r.fast), (el) => el.child(this.fastMark(key, r, t))))
        .when(Boolean(r.held), (el) => el.child(div().truncate().text_size(11).text_color(t.dim).child(r.held)))
        .when(under !== "", (el) => el.child(div().truncate().text_size(11).text_color(t.dim).child(under)))
        .when(Boolean(r.stack), (el) => el.child(div().truncate().text_size(11)
          .text_color(r.mergeNow ? t.ansi2 : t.dim).child(r.stack))))
      .child(this.bar(key, r, t))
      .child(div().w(84).flex_none().truncate().text_size(12).text_color(word)
        .when(Boolean(r.tone), (el) => el.font_semibold()).child(r.word))
      .when(r.close, (el) => el.child(this.closeButton(space, r, t)))
      .child(r.pick
        ? h_flex().min_w(wide ? 96 : 60).flex_none().justify_end().child(this.pickButton(space, r, t))
        : r.start
        ? end.child(this.startButton(space, r.id, starting, t))
        : end
          .when(Boolean(r.waits), (el) => el.child(div().w_full().text_right().truncate().text_size(11).child(r.waits)))
          .when(Boolean(r.time), (el) => el.child(div().child(r.time)))
          .when(Boolean(r.tok), (el) => el.child(div().text_size(10.5).child(r.tok))));
  }

  // A parent card's row: its space in Machines on the Dashboard, as a card's
  // row has it, its ID, its title, its word when it is running or parked or
  // "no agent", and how many of its sub-issues have merged. It has no steps
  // and no Start. When it is running or parked, a click opens its agent, as a
  // card's row does (openRow). It has the border of a row that matches the
  // search when it does, and the fast track's mark after its title when it
  // is on it.
  head(r, key, space, open, t) {
    const word = colors(t)[r.tone] ?? t.dim;
    return h_flex().id(key).flex_none().min_h(32).mt(6).px(10).gap(10).items_center().rounded(8)
      .when(Boolean(r.hit), (el) => el.border_1().border_color(t.accent))
      .when(r.opens && open, (el) => el.bg(t.selected))
      .when(r.opens && !open, (el) => el.cursor_pointer().hover((s) => s.bg(t.hover)))
      .when(r.opens, (el) => el.on_click((_e, cx) => this.openRow(space, r, cx)))
      .when(Boolean(r.space), (el) => el.child(div().w(52).flex_none().truncate().text_size(11).text_color(t.muted)
        .child(r.space)))
      .child(div().w(58).flex_none().truncate().text_size(11.5).text_color(t.dim).child(r.id))
      .child(h_flex().flex_1().min_w(0).gap(6).items_center()
        .child(div().min_w(0).truncate().font_semibold().text_color(t.foreground).child(r.title))
        .when(Boolean(r.fast), (el) => el.child(this.fastMark(key, r, t))))
      .child(h_flex().flex_none().gap(6).items_center().text_size(11.5)
        .child(div().text_color(word).when(Boolean(r.tone), (el) => el.font_semibold()).child(r.word))
        .child(div().text_color(t.dim).child(`· ${r.merged}`)));
  }

  // A machine's head row in Machines, and No machine's: its name, then how
  // many cards it holds in brackets right after it, as `mac-a (3)`, in the
  // name's size, colour and weight, and kept whole when a long name is cut
  // short, then `this machine` at the row's end when it is this one. It has
  // no click. It has the border of a row that matches the search when it
  // does.
  machineHead(r, key, t) {
    return h_flex().id(key).flex_none().min_h(32).mt(6).px(10).gap(10).items_center().rounded(8)
      .when(Boolean(r.hit), (el) => el.border_1().border_color(t.accent))
      .child(h_flex().flex_1().min_w(0).gap(4).items_center().font_semibold().text_color(t.foreground)
        .child(div().min_w(0).truncate().child(r.title))
        .child(div().flex_none().child(`(${r.count})`)))
      .when(Boolean(r.word), (el) => el.child(div().flex_none().text_size(11.5).text_color(t.accent).child(r.word)));
  }

  // A view's rows, of the space `space`, or of each row's own space where it
  // has one, as in Machines on the Dashboard, a parent's row too, for its id,
  // its click and its buttons. `view` and the space make each row's id its
  // own, `opened` is the card whose agent is open, which only a row of
  // `space` can be, and `starting` the card being started. A row of Linear
  // or Machines has room for Pick up, Take and what a card waits on. A loose row with a count,
  // Machines' No machine, is drawn as a machine's row is, and one without,
  // Linear's No parent card, as a smaller, dim line.
  items(rows, view, space, opened, starting, t) {
    const open = (id) => opened?.space === space && opened?.card === id;
    return rows.map((r) => {
      if (r.note) return this.line({ line: r.note, error: r.error }, t);
      if (r.loose && r.count !== undefined) return this.machineHead(r, `${view}-none-${space}`, t);
      if (r.loose) return div().flex_none().px(10).pt(14).pb(4).text_size(11.5).text_color(t.dim).child(r.text);
      if (r.machine) return this.machineHead(r, `${view}-head-${space}-${r.machine}`, t);
      const at = r.space ?? space;
      if (r.head) return this.head(r, `${view}-head-${at}-${r.id}`, at, open(r.id), t);
      return this.row(r, `${view}-${at}-${r.id}`, at, open(r.id), starting, view !== "agents", t);
    });
  }

  // A view on the Dashboard: each space's rows, or its one line, under a
  // line with the space's name, as the space's own list draws them, but that
  // no row is drawn selected. A click on a running card's row shows its
  // space (openAgent). `view` is agents or linear.
  parts(v, view, starting, t) {
    return v.parts.flatMap((p, i) => [
      div().flex_none().px(10).pt(i ? 16 : 6).pb(2).text_size(12).font_semibold().text_color(t.muted).truncate().child(p.space),
      ...(p.rows ? this.items(p.rows, view, p.space, null, starting, t) : [this.line(p, t)]),
    ]);
  }

  // The one line that stands in place of a view's rows.
  line(v, t) {
    return div().flex_none().px(10).py(6).text_size(12.5).text_color(v.error ? t.blocked : t.dim).whitespace_normal()
      .child(v.line);
  }

  render() {
    const t = theme();
    const box = () => v_flex().size_full().min_h(0).bg(t.background).text_size(13).text_color(t.foreground);
    const rows = (items) => v_flex().id("card-list-rows").flex_1().min_h(0).px(10).pb(10).overflow_y_scrollbar()
      .children(items);
    if (checking()) {
      const s = marked(shape("sample", { space: "sample" }, SAMPLE_CARDS, SAMPLE_LOG), SAMPLE_FAST);
      // The sample's cards that a machine holds, alone, so that Machines
      // draws No machine (0).
      const held = marked(shape("sample", { space: "sample" }, { ...SAMPLE_CARDS, statuses: SAMPLE_CARDS.statuses
        .map((st) => ({ ...st, cards: st.cards.filter((k) => holderOf(k) !== null) })) }, SAMPLE_LOG), SAMPLE_FAST);
      const b = marked(board(SAMPLE_BOARD, SAMPLE_ALL_CARDS, SAMPLE_ALL_LOG), SAMPLE_FAST);
      // The sample's Linear with test runs shared, so that the mark is dimmed.
      const shared = marked(shape("sample", { space: "sample" }, SAMPLE_CARDS, SAMPLE_LOG), { ...SAMPLE_FAST, share: true });
      // Searched, the sample's views under the space found, and the
      // Dashboard's spaces each under its name and found, so that no row's
      // id is another's. The second header has the × of a search.
      const q = searched(s, SAMPLE_QUERY);
      const qb = searched(b, SAMPLE_BOARD_QUERY);
      const found = (v, view) => (v.parts
        ? this.parts({ parts: v.parts.map((p) => ({ ...p, space: `${p.space} found` })) }, view, SAMPLE_STARTING, t)
        : [this.line(v, t)]);
      // Machines' rows, each with its own space named for `as`, under the
      // space `space`.
      const byMachine = (rows, space, as) => this.items(rows.map((r) => (r.space ? { ...r, space: `${r.space} ${as}` } : r)),
        "machines", space, SAMPLE_OPEN, SAMPLE_STARTING, t);
      return box()
        .child(this.header("agents", s.counts, "", t))
        .child(this.header("linear", s.counts, SAMPLE_QUERY, t))
        .child(rows([
          ...this.items(s.agents.rows, "agents", "sample", SAMPLE_OPEN, SAMPLE_STARTING, t),
          ...this.items(s.linear.rows, "linear", "sample", SAMPLE_OPEN, SAMPLE_STARTING, t),
          ...byMachine(s.machines.rows, "sample by machine", ""),
          ...byMachine(held.machines.rows, "held by machine", ""),
          ...this.items(shared.linear.rows, "linear", "shared", SAMPLE_OPEN, SAMPLE_STARTING, t),
          ...SAMPLE_LINES.map((v) => this.line(v, t)),
          ...SAMPLE_PICKS.map((r) => this.pickButton("picking", r, t, true)),
          ...this.parts(b.agents, "agents", SAMPLE_STARTING, t),
          ...this.parts(b.linear, "linear", SAMPLE_STARTING, t),
          ...byMachine(b.machines.rows, "all", "by machine"),
          ...this.items(q.agents.rows, "agents", "found", SAMPLE_OPEN, SAMPLE_STARTING, t),
          ...this.items(q.linear.rows, "linear", "found", SAMPLE_OPEN, SAMPLE_STARTING, t),
          ...found(qb.agents, "agents"),
          ...found(qb.linear, "linear"),
          ...byMachine(q.machines.rows, "found by machine", ""),
          ...byMachine(qb.machines.rows, "all found", "found by machine"),
        ]));
    }
    // What the views show, narrowed to the search each time the list is
    // drawn, so that the search holds as what was read changes.
    const s = searched(this.shown(), this.query);
    const v = s[this.view];
    const opened = shared(OPEN);
    return box()
      .child(this.header(this.view, s.counts, this.query, t))
      .child(rows(v.rows
        ? this.items(v.rows, this.view, s.space, opened && typeof opened === "object" ? opened : null, this.starting, t)
        : v.parts ? this.parts(v, this.view, this.starting, t) : [this.line(v, t)]));
  }
}

// Needs you: the questions that wait on the human in the ocnus space that is
// showing, most urgent first, each answered with a click. It fills the right
// column of the vibe layout.
//
// What waits, and what answers it, are the ocnus command's to say:
// `ocnus task asks <space> --json` lists each question with its card, its
// kind, the step its agent is at, how long it has waited, its text and its
// options, and `ocnus task answer <space> <card> <question> <option>`
// answers one, with no one typing in the agent's tab. This mod draws the list
// and runs that command, and holds no rules about questions: which questions
// wait, what kind each is and whether an answer was taken all arrive from the
// command. The one thing it orders is the merges, which it moves after the
// rest. The cards' titles come from `ocnus task ls <space> --json`.
//
// While no question waits in a space, it shows the graph of the space's
// cards in place of the lone Nothing needs you.: the cards in flight, and
// the Todo cards that wait on them, in one lane for each machine that holds
// a card, this machine's first, as graph.js works them out from the same
// read of `task ls`, which it then reads every 40 seconds, so that a
// hand-off, a new blocker or a merged card shows within a minute. When that
// read fails, Nothing needs you. shows with what `task ls` said under it.
// The Dashboard keeps its one line. A click on a card this machine holds
// opens its agent, as a click on its row in the card list does: a running
// card's at once, by setting ocnus.open (open), and a parked card's once
// `ocnus task resume <space> <card>` has resumed it (resumeCard), or, when
// it could not, a notification says what ocnus said and nothing opens.
// Which of the space's cards run here, and which are parked, is ocnus's to
// say, in `ocnus task log <space> --json`, which it reads while the graph
// shows every 6 seconds and at once when Herdr's tabs change (readAgents),
// on its own, so that the questions never wait on it. Every other card has
// no click (clickOf, in graph.js).
//
// Above the lanes, the Backlog control, Off · On, off by default, adds the
// space's cards in Backlog and Triage, drawn fainter: each in the lane of
// the machine that holds what it waits on, or in a lane of its own,
// Incoming, when it waits on nothing. Beside it, the Scope control, This
// machine · All machines, on All machines until This machine is picked,
// narrows the graph to this machine's lane and Incoming, each blocker of
// theirs held elsewhere a faint node at the top of the lane. Each choice is
// kept for each space, between starts of Herdr, in localStorage under
// "graph" (loadGraph).
//
// A merge also says what its card cost. `task asks` gives the merge, in
// used, its card's total as `ocnus task log <space>` words it, such as 1.2M
// tokens, ≈$3.10 at API prices, and this draws that text as it is, after
// `This card used`. A merge whose card ocnus has no figures for has no such
// text, and shows no line: the labels, and whether there is a cost at all,
// are ocnus's to say.
//
// A permission prompt, an approval and a merge show their options as buttons
// in a row, and a merge has an Open PR button for each of its open pull
// requests, which opens it in the browser and answers nothing. An agent's own
// list of options is a stack of numbered rows, the last of them the row
// `task asks` gives the question as dismiss, Something else / dismiss, which
// turns down every option: it answers the question with that text as any
// row answers with its own, and the agent then waits for the human in its
// chat. A question with no such row, as the one ocnus's watch asks about a
// card a canceled card holds, which has no agent to wait, ends with
// Something else instead, which answers nothing: it sets Herdr's shared
// value ocnus.open to the card, and the opened agent shows the card it
// names. So does each entry's "Brief me & open →". For a question whose card
// is parked, as `task asks` says, waiting on the human with no agent running
// and a session ocnus can continue, it runs `ocnus task resume <space>
// <card>` first, which opens the card's tab and continues its agent's
// session there, and sets ocnus.open once ocnus says it has. When it could
// not, the question shows what ocnus said, as a refused answer does. A row
// or a button, the dismiss row among them, answers a parked card as any
// other, and `task answer` resumes it with the answer.
//
// While ocnus.open names a card of the space that is showing, as the card
// list's click on a running or parked card sets it, this mod draws that
// card's opened agent in place of the list (opened.js): its header, its
// brief, its conversation, which is the agent's own terminal, its Trace
// (trace.js), and its Terminal, which is that terminal over the whole tab,
// with no question box over it, whatever waits (fold.js).
// For it, this reads `ocnus task log <space> <card> --json` every 6 seconds
// and at once when Herdr's tabs change, and `ocnus task brief <space> <card>
// --json` when the card is opened, and with --refresh only when the human
// asks for a new one. Where the card sits among slices, which shows under its
// brief, is `ocnus linear place <card> --json`, read from Linear when the
// card is opened and again on Refresh, on its own, so that it never waits on
// the model call a brief is. A question of the open card shows in its
// conversation as its entry does in the list, drawn by the same function,
// entry(). Esc, out of the agent's terminal, and "← Needs you" go back to the
// list, by clearing ocnus.open.
//
// Its question box and its brief each have Minimize, which shrinks them to one
// line, so that the conversation under them gets the room, and Expand, which
// shows them whole again. A new question opens the box again (fold.js), and
// both are open each time a card is opened: what is minimized is kept for the
// open card alone. While the open card's questions wait and its agent is not
// running, as `task asks` says, parked or not, its terminal has no agent in
// it: the box stands alone (fold.js), in place of the terminal, whose window
// closes, and takes the whole of Conversation, whole and with no Minimize.
// Once the agent runs again, the terminal comes back under the box. Terminal
// still shows the tab's own shell then, while the tab is open.
//
// While the Dashboard shows, a Herdr space of its own whose folder `ocnus
// space ls --json` gives under the key dashboard, the list has every space's
// questions, from `ocnus task asks --all --json`, each space's under a line
// with its name, in the order ordered() gives them, and the cards' titles
// from `ocnus task ls --all --json`. A space with none is left out, and one
// whose questions could not be listed says why under its name. The heading
// counts them all. An answer goes to the question's own space, and the
// Dashboard stays, as it does for the dismiss row. An entry there has
// "Brief me & open →", and the watch's question Something else, which set
// ocnus.open as they do in a space, and then show the card's own space,
// where the opened agent shows it, as a click on that space in the Ocnus
// spaces panel does: with the commands show.js gives, a copy of that
// panel's own, for the Herdr space at its folder, or once `ocnus space open`
// has opened it when Herdr has none. No other click leaves the Dashboard.
import { View, div, svg } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { exec, spaces, panes, terminals, theme, window, checking, appHome, shared, setShared, nextCommand, run, layout, notify } from "herdr";
import { opened, place, shut, nextCard, pullName } from "./opened.js";
import { commands, opened as spaceOpened } from "./show.js";
import { stillFolded, standsAlone, tabTerminal } from "./fold.js";
import { graphOf, clickOf, HEAD_PX, PAD_PX } from "./graph.js";

// How often to see whether another space is showing, or Herdr's tabs in it
// have changed. A change in them is read at once, so a question shows within
// this and a read.
const LOOK_MS = 1000;
const ASKS_MS = 4000; // how often to read the questions again
// A look comes about every LOOK_MS, a little early or late, so the questions
// are read again at the fourth look after the last read began, counted from
// its start: a read that waits ASKS_MS from its end comes every 5 seconds.
const DUE_MS = ASKS_MS - LOOK_MS / 2;
const TITLES_MS = 60000; // how often to read the spaces and the cards' titles again
// How often to read the cards again while the graph shows, counted from the
// start of the last read, so that a change shows within a minute even when
// task ls waits its full 20 seconds on Linear.
const GRAPH_MS = 40000;
const TIMEOUT_MS = 10000;
const LIST_TIMEOUT_MS = 30000; // task ls waits up to 20s on Linear
// task answer waits up to 30s for an agent to end its turn and 15s for it to
// start on the answer, and a merge asks GitHub.
const ANSWER_TIMEOUT_MS = 120000;
// task resume opens the card's tab, as task new does.
const RESUME_TIMEOUT_MS = 60000;
// How long after `space open` has answered a click on the Dashboard looks,
// among Herdr's spaces, for the space it opened, to show it: a few frames,
// as the Ocnus spaces panel waits for the same reason (see show.js).
const DRAWN_MS = 100;
// The shared value that names the card whose agent is open, as {space, card}.
const OPEN = "ocnus.open";
const LOG_MS = 6000; // how often to read the open card's log again
// A read of the open card's log is due at the sixth look after the last one
// began, as the questions' is at the fourth.
const LOG_DUE_MS = LOG_MS - LOOK_MS / 2;
// A new brief is a model call, which takes a while.
const BRIEF_TIMEOUT_MS = 180000;
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/needs-you";
// Who this mod's runs of ocnus send their Linear requests as, which `ocnus
// linear usage` counts them under (OCNUS_CALLER, see guide/linear-requests.md),
// and dashboard for its read of every space's cards, which the Dashboard
// shows. Herdr's exec takes no environment, so ocnus runs through env, which
// sets it.
const CALLER = "needs-you";
const DASHBOARD_CALLER = "dashboard";
const ENV = "/usr/bin/env";
const SPINNER = "mods/workspace-chrome/spinner.svg";
// The heads of the graph's arrows, Herdr's own chevrons, ARROW_PX square.
const ARROW_DOWN = "mods/workspace-chrome/chevron-down.svg";
const ARROW_LEFT = "mods/workspace-chrome/chevron-left.svg";
const ARROW_PX = 14;

// The lines that stand in place of the questions.
const NOT_A_SPACE = "This space is not an ocnus space.";
const OLD_CLI = "This ocnus cannot list the questions. Run: ocnus update";
const NOTHING = "Nothing needs you.";
// How faint the graph draws a card the Backlog control added, and the stub
// of a blocker it does not otherwise show.
const FAINT = 0.45;
// What the graph says in place of the cards when `task ls` printed no list.
const NO_LISTING = "ocnus task ls gave no list of the cards.";
// What the opened agent says with an ocnus from before it.
const OLD_LOG = "This ocnus cannot open an agent. Run: ocnus update";
const OLD_BRIEF = "This ocnus cannot make a brief. Run: ocnus update";
const OLD_SLICES = "This ocnus cannot list the slices. Run: ocnus update";

// The word each kind of question shows with.
const WORDS = new Map([["permission", "Permission"], ["approval", "Approve?"], ["choice", "Asking"], ["merge", "Merge?"]]);
// The kinds whose options are buttons. Any other kind's are rows.
const HAS_BUTTONS = new Set(["permission", "approval", "merge"]);
// What the options of a permission prompt and of a merge read on their
// buttons. Any other option of theirs has no button. An approval's options
// read as ocnus gives them, with a capital.
const BUTTONS = new Map([
  ["permission", new Map([["allow", "Yes"], ["refuse", "No"], ["allow from now on", "Yes, and don't ask again"]])],
  ["merge", new Map([["merge", "Merge"], ["a change you want made", "Ask for changes"]])],
]);
// The last row of a question's own options when ocnus gives it no dismiss
// row, as for the watch's question, which opens the agent.
const SOMETHING_ELSE = "Something else";
// The link under each question, which opens its agent, and what a question
// shows it was clicked with when the parked card it resumes first could not
// be resumed.
const OPEN_LINK = "Brief me & open →";
// What the titles were read for on the Dashboard, in place of a space's
// name: every space. No space can be called it.
const ALL = Symbol("every space");

// `herdr-app check` draws the mod once, with no space showing, which would
// draw one line of text and none of the questions. It is given these to draw
// instead, so a mistake in an entry fails the check: a question of each kind,
// given out of order, with the merge first; a permission prompt with two
// options and one with three; a merge with two pull requests and what its
// card cost, and a merge whose card has no figures; choices that end with
// the dismiss row ocnus gives, one of them with an own last option
// Something else, which it takes the place of; the watch's question, which
// has no dismiss row and so ends with Something else; a choice whose card
// is parked, which its Brief me & open → resumes; a choice whose agent is
// not running and cannot be resumed, so it is not parked either; one being
// sent, one sent and one refused; and a card with no title. It draws each
// line under them too, and under them the opened agent: ABC-4, asking at
// plan after a wait of hours on its approval, on Conversation with its brief
// and on Trace with a brief being made; ABC-9, merged, with no brief, on
// Conversation and then on Trace with its log no longer read; ABC-1,
// researched and now waiting on its merge, on Conversation, where its entry
// says what the card cost; ABC-4 again, with its question box and its brief
// minimized, each to one line; and the cards whose questions stand alone,
// in place of the terminal, as the whole of Conversation: ABC-17, parked,
// with its tab still holding its own shell and its box minimized before,
// which shows whole, and with its tab closed, and ABC-18, which cannot be
// resumed. Then Terminal, the terminal alone over the whole tab: ABC-4,
// asking with its agent running; ABC-17, parked, with its tab's own shell,
// and with its tab closed; and ABC-9, merged. Under each brief is where its
// card sits among slices: ABC-4, the second of three slices, under its
// brief and under one being made; ABC-9,
// with no brief, why that could not be read, and then a card with neither a
// parent nor slices; and ABC-1, with two slices of its own, one with a
// title long enough to be cut short. Between the lines and the
// opened agent it draws the Dashboard's list: two spaces' questions, each
// under its name, one of them sent and a choice with its dismiss row, a
// space with none, which is left out, and one whose questions could not be
// listed. Under the lines it draws the graph of a space with no question:
// this machine, mac-mini, with a chain of three, ABC-30 in flight, ABC-31,
// a Todo card it holds, and ABC-32, waiting on it, and with ABC-33, a Todo
// card no machine holds, waiting on ABC-30; mac-studio, with a card in
// review, one whose title is cut short, and ABC-42, a Todo card it holds;
// and No machine, with a card mac-studio released and a started card no
// machine holds. The graph has the Backlog control on, so it also draws,
// fainter, ABC-60, a Backlog card that waits on ABC-31, in mac-mini's lane,
// ABC-63, a Backlog card that waits on the started card no machine holds,
// in No machine, and ABC-62, a Triage card that waits on nothing, in
// Incoming. Its arrows: ABC-30 to ABC-31 and ABC-31 to ABC-32 drop straight
// down, ABC-30 to ABC-32 skips a layer and ABC-30 to ABC-33 goes to the
// other column, both through the gutter, and ABC-31 to ABC-42 crosses
// lanes, out through the gap beside ABC-33, as ABC-40 to ABC-42 changes
// column in mac-studio's lane. ABC-61, a Todo card that waits on nothing in
// flight, is not drawn as a card, but ABC-33 waits on it, so it is a stub
// at the top of mac-mini's lane, as OPS-7, a card of another team that
// ABC-51 waits on, is at the top of No machine's. ABC-35, a Todo card
// mac-mini holds, waits on ABC-40, in mac-studio's lane, and on ABC-51, in
// No machine. Of mac-mini's cards, ABC-30 is running, and opens with a
// click, ABC-31 is parked, and resumes first, and ABC-34 has no agent here,
// and no click, as no card of another machine, or of no machine, and no
// stub, has. Then it draws the same space with the Scope control on This
// machine: mac-mini's lane and Incoming alone, ABC-40, which mac-studio
// holds, and ABC-51, which no machine holds, each a stub at the top of
// mac-mini's lane, beside ABC-61, with its arrow to ABC-35. Then it draws a
// space where no card blocks another, its cards in their lanes with no
// arrows, and the graph's face for a read of the cards that failed.
const SAMPLE = {
  space: "demo",
  questions: [
    { id: "41", card: "ABC-1", kind: "merge", step: "pr", seconds: 7300,
      text: "Merge https://github.com/acme/api/pull/7 and https://github.com/acme/web/pull/3. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead.",
      summary: "Opened both pull requests and moved ABC-1 to In Review.",
      options: ["merge", "a change you want made", "stop here"],
      pulls: ["https://github.com/acme/api/pull/7", "https://github.com/acme/web/pull/3"],
      used: { tokens: { total: 1201010, input: 10, output: 1000, cache_read: 1200000, cache_write: 0, cache_share: 1,
          short: "1.2M", text: "1.2M in (100% from cache), 1k out" },
        cost: { usd: 3.1, spent: 0, kind: "api-prices", text: "≈$3.10 at API prices" }, partial: false,
        text: "1.2M tokens, ≈$3.10 at API prices" } },
    { id: "pa1b2c3d4", card: "ABC-2", kind: "permission", step: "review", seconds: 30,
      text: "Allow Bash to run: npm test -- orders", summary: null, options: ["allow", "refuse", "allow from now on"] },
    { id: "43", card: "ABC-3", kind: "approval", step: "breakdown", seconds: 200,
      text: "Approve ABC-3 as specified, planned and broken down, and start its build phase?",
      summary: "One piece: one mod and one command.",
      options: ["approve", "change breakdown", "change plan", "change specification"] },
    { id: "44", card: "ABC-4", kind: "choice", step: "plan", seconds: 360,
      text: "Prices arrive in USD, GBP and EUR. How should the importer store them?", summary: null,
      options: ["store each price in its own currency", "convert each to USD as it comes in",
        "keep the price as it came and a USD column beside it, so that the charts stay simple and nothing is lost",
        "something else"], dismiss: "Something else / dismiss" },
    { id: "pe5f6a7b8", card: "ABC-5", kind: "permission", step: null, seconds: 90000,
      text: "Allow Edit on the file: /repo/app.ts", summary: null, options: ["allow", "refuse"] },
    { id: "46", card: "ABC-6", kind: "choice", step: "pr", seconds: 600,
      text: "https://github.com/acme/web/pull/8 is in conflict with main in app.ts. Keep both exports?",
      summary: "The tests fail after the merge of main.", options: ["keep both exports", "keep main's", "stop here"],
      dismiss: "Something else / dismiss" },
    { id: "47", card: "ABC-7", kind: "approval", step: "breakdown", seconds: 4000,
      text: "Approve ABC-7 as specified, planned and broken down, and start its build phase?", summary: null,
      options: ["approve", "change breakdown", "change plan", "change specification"] },
    { id: "p0c1d2e3f", card: "ABC-8", kind: "permission", step: "build", seconds: 15,
      text: "Allow Bash to run: git push", summary: null, options: ["allow", "refuse"] },
    { id: "48", card: "ABC-17", kind: "choice", step: "review", seconds: 7800,
      text: "The review found the export slow on large orders. Fix it in this card, or in a card of its own?",
      summary: "Every Done when item is met; one Important finding.", options: ["fix it here", "a card of its own"],
      dismiss: "Something else / dismiss", running: false, parked: true },
    { id: "49", card: "ABC-18", kind: "choice", step: "review", seconds: 5400,
      text: "The importer's tests need a database. Start one in Docker, or run them against the shared staging database?",
      summary: "Every Done when item is shown but the importer's, whose tests cannot run without a database.",
      dismiss: "Something else / dismiss",
      options: ["start one in Docker", "use the staging database", "stop here"], running: false, parked: false },
    { id: "51", card: "ABC-16", kind: "choice", step: "start", seconds: 2400,
      text: "ABC-15, which blocks ABC-16, was canceled, so ABC-16 cannot start while that relation stays. What should happen to ABC-16?",
      summary: "ABC-14 has merged, but ocnus's watch did not start ABC-16: ABC-15, in Canceled, still blocks it. Recorded by ocnus's watch.",
      options: ["remove the relation in Linear, then start ABC-16 with: ocnus task start demo ABC-16", "cancel ABC-16 in Linear"],
      dismiss: null },
    { id: "50", card: "ABC-10", kind: "merge", step: "pr", seconds: 1500,
      text: "Merge https://github.com/acme/web/pull/9. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead.",
      summary: "Opened the pull request and moved ABC-10 to In Review.",
      options: ["merge", "a change you want made", "stop here"],
      pulls: ["https://github.com/acme/web/pull/9"], used: null },
  ],
  titles: {
    "ABC-1": "Export orders as CSV",
    "ABC-2": "Orders page filters",
    "ABC-3": "Held cards show their blockers",
    "ABC-4": "Coach price snapshot importer",
    "ABC-6": "Retry a failed Linear sync",
    "ABC-7": "Space colours in the sidebar",
    "ABC-8": "Push the release notes",
    "ABC-9": "Approve means start",
    "ABC-10": "Archive merged cards",
    "ABC-16": "Coupons at checkout",
    "ABC-17": "Export orders as CSV, quickly",
    "ABC-18": "Import the coaches' past prices",
  },
  answers: {
    "demo/ABC-6/46": { state: "sending", label: "keep both exports" },
    "demo/ABC-7/47": { state: "sent", label: "Approve" },
    "demo/ABC-8/p0c1d2e3f": { state: "failed", label: "Yes",
      said: "ABC-8's permission prompt p0c1d2e3f no longer waits: its terminal, t8, is no longer at a prompt, so it was answered in the tab. Nothing was sent." },
    "site/WEB-7/pf1e2d3c4": { state: "sent", label: "Yes" },
  },
  // The Dashboard's list, as `task asks --all --json` gives it, and the
  // titles `task ls --all --json` gives, by space.
  board: [
    { space: "shop", questions: [
      { id: "61", card: "SHOP-2", kind: "merge", step: "pr", seconds: 900,
        text: "Merge https://github.com/acme/shop/pull/4. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead.",
        summary: null, options: ["merge", "a change you want made", "stop here"],
        pulls: ["https://github.com/acme/shop/pull/4"], used: null },
      { id: "62", card: "SHOP-5", kind: "choice", step: "define", seconds: 120,
        text: "Should the export include cancelled orders?", summary: null, options: ["yes, marked as cancelled", "no"],
        dismiss: "Something else / dismiss" },
    ] },
    { space: "quiet", questions: [] },
    { space: "site", questions: [
      { id: "pf1e2d3c4", card: "WEB-7", kind: "permission", step: "build", seconds: 45,
        text: "Allow Bash to run: npm run build", summary: null, options: ["allow", "refuse"] },
    ] },
    { space: "notes", error: "could not read the hand-offs in /Users/me/.config/ocnus/handoffs.db. It may not be ocnus's store." },
  ],
  boardTitles: {
    shop: { "SHOP-2": "Notes the customer sees", "SHOP-5": "Export orders as CSV" },
    site: { "WEB-7": "Pricing page in two formats" },
  },
  graph: {
    listing: { space: "demo", machine: "mac-mini", statuses: [
      { name: "Triage", type: "triage", cards: [
        { id: "ABC-62", title: "A customer's report, not yet looked at", blockedBy: [], holder: null },
      ] },
      { name: "Backlog", type: "backlog", cards: [
        { id: "ABC-60", title: "Refunds to store credit", holder: null,
          blockedBy: [{ id: "ABC-31", status: { name: "Todo", type: "unstarted" } }] },
        { id: "ABC-63", title: "Gift cards at checkout", holder: null,
          blockedBy: [{ id: "ABC-51", status: { name: "In Progress", type: "started" } }] },
      ] },
      { name: "Todo", type: "unstarted", cards: [
        { id: "ABC-31", title: "Refunds for a part of an order", holder: { machine: "mac-mini", released: false, step: "breakdown" },
          blockedBy: [{ id: "ABC-30", status: { name: "In Progress", type: "started" } }] },
        { id: "ABC-32", title: "Refunds show on the customer's receipt", holder: null,
          blockedBy: [{ id: "ABC-31", status: { name: "Todo", type: "unstarted" } },
            { id: "ABC-30", status: { name: "In Progress", type: "started" } }] },
        { id: "ABC-33", title: "Email the customer when an order ships", holder: null,
          blockedBy: [{ id: "ABC-30", status: { name: "In Progress", type: "started" } },
            { id: "ABC-12", status: { name: "Done", type: "completed" } },
            { id: "ABC-61", status: { name: "Todo", type: "unstarted" } }] },
        { id: "ABC-42", title: "Import orders from a warehouse's CSV",
          holder: { machine: "mac-studio", released: false, step: "refresh" },
          blockedBy: [{ id: "ABC-40", status: { name: "In Review", type: "started" } },
            { id: "ABC-31", status: { name: "Todo", type: "unstarted" } }] },
        { id: "ABC-61", title: "Waits on nothing in flight, so not in the graph", holder: null, blockedBy: [] },
        { id: "ABC-35", title: "Refunds through the warehouse's CSV", holder: { machine: "mac-mini", released: false, step: "start" },
          blockedBy: [{ id: "ABC-40", status: { name: "In Review", type: "started" } },
            { id: "ABC-51", status: { name: "In Progress", type: "started" } }] },
      ] },
      { name: "In Progress", type: "started", cards: [
        { id: "ABC-30", title: "Orders split across two warehouses", holder: { machine: "mac-mini", released: false, step: "build" },
          blockedBy: [] },
        { id: "ABC-34", title: "Held here, with no agent here", holder: { machine: "mac-mini", released: false, step: "review" },
          blockedBy: [] },
        { id: "ABC-41", title: "A title long enough that the graph has to cut it short at the edge of its card",
          holder: { machine: "mac-studio", released: false, step: "review" }, blockedBy: [] },
        { id: "ABC-50", title: "Released for another machine", holder: { machine: "mac-studio", released: true, step: "build" },
          blockedBy: [] },
        { id: "ABC-51", title: "Started in Linear, with no task", holder: null,
          blockedBy: [{ id: "OPS-7", status: { name: "In Progress", type: "started" } }] },
      ] },
      { name: "In Review", type: "started", cards: [
        { id: "ABC-40", title: "Export orders as CSV", holder: { machine: "mac-studio", released: false, step: "pr" }, blockedBy: [] },
      ] },
    ] },
    quiet: { space: "demo", machine: "mac-mini", statuses: [
      { name: "In Progress", type: "started", cards: [
        { id: "ABC-70", title: "Gift cards at the checkout", holder: { machine: "mac-mini", released: false, step: "build" },
          blockedBy: [] },
        { id: "ABC-71", title: "A size guide on each product", holder: { machine: "mac-mini", released: false, step: "review" },
          blockedBy: [] },
        { id: "ABC-72", title: "Orders by region", holder: { machine: "mac-studio", released: false, step: "pr" }, blockedBy: [] },
      ] },
    ] },
    // What `task log demo --json` lists of them: the cards with an agent on
    // this machine, running or parked.
    agents: [
      { card: "ABC-30", running: true, parked: false },
      { card: "ABC-31", running: false, parked: true },
    ],
    error: "could not reach Linear (curl: (6) Could not resolve host: api.linear.app). Check the network, then run this again.",
  },
  opened: [
    { card: "ABC-4", log: "asking", tab: "conversation", brief: "made", slices: "slice" },
    { card: "ABC-4", log: "asking", tab: "trace", making: true, slices: "slice" },
    { card: "ABC-9", log: "merged", tab: "conversation", why: "There is no session of ABC-9's agents to brief.",
      slicesWhy: "could not reach Linear (curl: (6) Could not resolve host: api.linear.app). Check the network, then run this again." },
    { card: "ABC-9", log: "merged", tab: "trace", why: "There is no session of ABC-9's agents to brief.",
      error: "could not read the hand-offs in /Users/me/.config/ocnus/handoffs.db. It may not be ocnus's store.",
      slices: "neither" },
    { card: "ABC-1", log: "merging", tab: "conversation", brief: "merging", slices: "own" },
    { card: "ABC-4", log: "asking", tab: "conversation", brief: "made", slices: "slice", folded: true, briefFolded: true },
    { card: "ABC-17", log: "parked", tab: "conversation", folded: true },
    { card: "ABC-17", log: "closed", tab: "conversation" },
    { card: "ABC-18", log: "closed", tab: "conversation", why: "There is no session of ABC-18's agents to brief." },
    { card: "ABC-4", log: "asking", tab: "terminal", brief: "made", slices: "slice" },
    { card: "ABC-17", log: "parked", tab: "terminal" },
    { card: "ABC-17", log: "closed", tab: "terminal" },
    { card: "ABC-9", log: "merged", tab: "terminal", why: "There is no session of ABC-9's agents to brief.", slices: "neither" },
  ],
  briefs: {
    made: { space: "demo", card: "ABC-4", phase: "write-up", at: "2026-01-01T12:50:00Z", kept: false,
      task: "ABC-4: the importer stores the coaches' prices, which arrive in three currencies.",
      so_far: "Specified and planned. At breakdown you asked for another plan, and plan ran again.",
      now: "Asking you how the importer should store prices in USD, GBP and EUR.", why: null },
    merging: { space: "demo", card: "ABC-1", phase: "build", at: "2026-01-01T22:10:00Z", kept: false,
      task: "ABC-1: a manager downloads the orders on screen as CSV, from the API and a button in the web app.",
      so_far: "Built, reviewed and put up as two pull requests, which passed every check.",
      now: "Waiting on you to merge acme/api#7 and acme/web#3.", why: null },
  },
  // Where each opened card sits among slices, as `linear place --json` gives
  // it, by the name opened gives it.
  places: {
    slice: { card: "ABC-4", parent: { id: "ABC-12", title: "Coach prices" }, lists: [
      { line: "Slice 2 of 3 of ABC-12 Coach prices", slices: [
        { id: "ABC-11", title: "Read the coaches' prices", status: { name: "Done", type: "completed" }, current: false },
        { id: "ABC-4", title: "Coach price snapshot importer", status: { name: "Backlog", type: "backlog" }, current: true },
        { id: "ABC-13", title: "Chart the prices", status: { name: "Backlog", type: "backlog" }, current: false },
      ] },
    ] },
    own: { card: "ABC-1", parent: null, lists: [
      { line: "2 slices", slices: [
        { id: "ABC-14", title: "Export the orders from the API", status: { name: "In Review", type: "started" },
          current: false },
        { id: "ABC-15", title: "A Download CSV button on the orders page, beside its filters, which a manager alone sees",
          status: { name: "In Review", type: "started" }, current: false },
      ] },
    ] },
    neither: { card: "ABC-9", parent: null, lists: [] },
  },
  logs: {
    asking: { stand: "plan", word: "Asking", mark: "needs-human", terminal: "t4", pulls: [],
      trace: { run: 2, seconds: 14259, took: "3h 57m", waited: 12900, waited_for: "3h 35m", open: true, steps: [
        { step: "research", state: "not logged", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "define", state: "done", seconds: 50, took: "50s", waited: 0, waited_for: "0s", flags: false, passes: [
          { start: "2026-01-01T09:00:00Z", end: "2026-01-01T09:00:50Z", clock: "09:00", seconds: 50, took: "50s",
            waited: 0, waited_for: "0s", offset: 0, open: false,
            stretches: [{ kind: "work", seconds: 50, offset: 0, open: false }],
            handoffs: [{ clock: "09:00", label: "define done",
              summary: "Wrote the Specification: why, three Done when items and what is out of scope." }] }] },
        { step: "plan", state: "now", seconds: 3404, took: "56m 44s", waited: 2100, waited_for: "35m 00s", flags: true, passes: [
          { start: "2026-01-01T09:00:50Z", end: "2026-01-01T09:02:34Z", clock: "09:00", seconds: 104, took: "1m 44s",
            waited: 0, waited_for: "0s", offset: 50, open: false,
            stretches: [{ kind: "work", seconds: 104, offset: 50, open: false }],
            handoffs: [{ clock: "09:02", label: "plan done", summary: "Planned it: the importer, one table and its tests.",
              flags: "The importer has no tests yet, so the plan adds its first." }] },
          { start: "2026-01-01T12:02:39Z", end: "2026-01-01T12:57:39Z", clock: "12:02", seconds: 3300, took: "55m 00s",
            waited: 2100, waited_for: "35m 00s", offset: 10959, open: true,
            stretches: [{ kind: "work", seconds: 1200, offset: 10959, open: false },
              { kind: "wait", seconds: 2100, offset: 12159, open: true }],
            handoffs: [{ clock: "12:22", label: "plan asked a question",
              question: "Prices arrive in USD, GBP and EUR. How should the importer store them?",
              options: "store each price in its own currency | convert each to USD as it comes in | something else" }] }] },
        { step: "breakdown", state: "done", seconds: 10805, took: "3h 00m", waited: 10800, waited_for: "3h 00m", flags: false, passes: [
          { start: "2026-01-01T09:02:34Z", end: "2026-01-01T12:02:39Z", clock: "09:02", seconds: 10805, took: "3h 00m",
            waited: 10800, waited_for: "3h 00m", offset: 154, open: false,
            stretches: [{ kind: "work", seconds: 5, offset: 154, open: false },
              { kind: "wait", seconds: 10800, offset: 159, open: false }],
            handoffs: [{ clock: "09:02", label: "breakdown asked a question", summary: "One piece.",
              question: "Approve ABC-4 as specified, planned and broken down, and start its build phase?",
              options: "approve | change breakdown | change plan | change specification" },
              { clock: "12:02", label: "answered", answer: "change plan" }] }] },
        { step: "start", state: "not reached", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "refresh", state: "not reached", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "build", state: "not reached", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "review", state: "not reached", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "pr", state: "not reached", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
      ] } },
    merged: { stand: null, word: "Merged", mark: null, terminal: null, pulls: ["https://github.com/acme/web/pull/12"],
      trace: { run: 1, seconds: 1428, took: "23m 48s", waited: 62, waited_for: "1m 02s", open: false, steps: [
        { step: "research", state: "not logged", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "define", state: "not logged", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "plan", state: "not logged", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "breakdown", state: "not logged", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "start", state: "done", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [
          { start: "2026-01-01T21:47:00Z", end: "2026-01-01T21:47:00Z", clock: "21:47", seconds: 0, took: "0s",
            waited: 0, waited_for: "0s", offset: 0, open: false, stretches: [],
            handoffs: [{ clock: "21:47", label: "start done" }] }] },
        { step: "refresh", state: "done", seconds: 90, took: "1m 30s", waited: 0, waited_for: "0s", flags: false, passes: [
          { start: "2026-01-01T21:47:00Z", end: "2026-01-01T21:48:30Z", clock: "21:47", seconds: 90, took: "1m 30s",
            waited: 0, waited_for: "0s", offset: 0, open: false,
            stretches: [{ kind: "work", seconds: 90, offset: 0, open: false }],
            handoffs: [{ clock: "21:48", label: "refresh done",
              summary: "The Plan was written at 21:12. Nothing has merged into main since, so the Plan stands." }] }] },
        { step: "build", state: "done", seconds: 1145, took: "19m 05s", waited: 0, waited_for: "0s", flags: true, passes: [
          { start: "2026-01-01T21:48:30Z", end: "2026-01-01T22:07:35Z", clock: "21:48", seconds: 1145, took: "19m 05s",
            waited: 0, waited_for: "0s", offset: 90, open: false,
            stretches: [{ kind: "work", seconds: 1145, offset: 90, open: false }],
            handoffs: [{ clock: "22:07", label: "build done", summary: "Built in one commit; all 887 test cases pass.",
              flags: "The card query was tried only against the stand-in curl." }] }] },
        { step: "review", state: "done", seconds: 85, took: "1m 25s", waited: 0, waited_for: "0s", flags: false, passes: [
          { start: "2026-01-01T22:07:35Z", end: "2026-01-01T22:09:00Z", clock: "22:07", seconds: 85, took: "1m 25s",
            waited: 0, waited_for: "0s", offset: 1235, open: false,
            stretches: [{ kind: "work", seconds: 85, offset: 1235, open: false }],
            handoffs: [{ clock: "22:09", label: "review done", summary: "Both Done when items are met, and the tests pass." }] }] },
        { step: "pr", state: "done", seconds: 108, took: "1m 48s", waited: 62, waited_for: "1m 02s", flags: false, passes: [
          { start: "2026-01-01T22:09:00Z", end: "2026-01-01T22:10:48Z", clock: "22:09", seconds: 108, took: "1m 48s",
            waited: 62, waited_for: "1m 02s", offset: 1320, open: false,
            stretches: [{ kind: "work", seconds: 46, offset: 1320, open: false },
              { kind: "wait", seconds: 62, offset: 1366, open: false },
              { kind: "work", seconds: 0, offset: 1428, open: false }],
            handoffs: [{ clock: "22:09", label: "pr asked a question",
              summary: "Opened PR #12 into main and moved ABC-9 to In Review.",
              question: "Merge https://github.com/acme/web/pull/12.", options: "merged | a change you want made | stop here" },
              { clock: "22:10", label: "answered", answer: "merged on GitHub, seen by the watch" },
              { clock: "22:10", label: "pr done",
                summary: "Merged on GitHub: https://github.com/acme/web/pull/12. Recorded by ocnus's watch." }] }] },
      ] } },
    merging: { stand: "pr", word: "Merge?", mark: "ready", terminal: "t1",
      pulls: ["https://github.com/acme/api/pull/7", "https://github.com/acme/web/pull/3"],
      trace: { run: 1, seconds: 9390, took: "2h 36m", waited: 7300, waited_for: "2h 01m", open: true, steps: [
        { step: "research", state: "done", seconds: 240, took: "4m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "define", state: "done", seconds: 60, took: "1m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "plan", state: "done", seconds: 300, took: "5m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "breakdown", state: "done", seconds: 30, took: "30s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "start", state: "done", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "refresh", state: "done", seconds: 60, took: "1m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "build", state: "done", seconds: 1200, took: "20m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "review", state: "done", seconds: 120, took: "2m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "pr", state: "now", seconds: 7380, took: "2h 03m", waited: 7300, waited_for: "2h 01m", flags: false, passes: [] },
      ] } },
    // A card asking at review with no agent running: its tab holds its own
    // shell, whose terminal task log gives, and then it has no tab, as when
    // its tab was closed.
    parked: { stand: "review", word: "Asking", mark: "needs-human", terminal: "t17", pulls: [],
      trace: { run: 1, seconds: 9400, took: "2h 36m", waited: 7800, waited_for: "2h 10m", open: true, steps: [
        { step: "research", state: "not logged", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "define", state: "done", seconds: 60, took: "1m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "plan", state: "done", seconds: 240, took: "4m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "breakdown", state: "done", seconds: 20, took: "20s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "start", state: "done", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "refresh", state: "done", seconds: 60, took: "1m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "build", state: "done", seconds: 1100, took: "18m 20s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "review", state: "now", seconds: 7920, took: "2h 12m", waited: 7800, waited_for: "2h 10m", flags: true, passes: [] },
        { step: "pr", state: "not reached", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
      ] } },
    closed: { stand: "review", word: "Asking", mark: "needs-human", terminal: null, pulls: [],
      trace: { run: 1, seconds: 9400, took: "2h 36m", waited: 7800, waited_for: "2h 10m", open: true, steps: [
        { step: "research", state: "not logged", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "define", state: "done", seconds: 60, took: "1m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "plan", state: "done", seconds: 240, took: "4m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "breakdown", state: "done", seconds: 20, took: "20s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "start", state: "done", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "refresh", state: "done", seconds: 60, took: "1m 00s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "build", state: "done", seconds: 1100, took: "18m 20s", waited: 0, waited_for: "0s", flags: false, passes: [] },
        { step: "review", state: "now", seconds: 7920, took: "2h 12m", waited: 7800, waited_for: "2h 10m", flags: true, passes: [] },
        { step: "pr", state: "not reached", seconds: 0, took: "0s", waited: 0, waited_for: "0s", flags: false, passes: [] },
      ] } },
  },
};

function parse(text) {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

// The graph's controls for each space, kept between starts of Herdr in
// localStorage under "graph": { <space>: { backlog, scope } }. A space with
// no entry has Backlog off and shows all machines.
function loadGraph() {
  try {
    const all = JSON.parse(localStorage.getItem("graph") ?? "{}");
    if (!all || typeof all !== "object" || Array.isArray(all)) return {};
    return Object.fromEntries(Object.entries(all).filter(([, v]) => v && typeof v === "object" && !Array.isArray(v)));
  } catch {
    return {};
  }
}
function saveGraph(all) {
  try {
    localStorage.setItem("graph", JSON.stringify(all));
  } catch {
    // Not kept: the choice holds until Herdr starts again.
  }
}

// The graph of `listing`, as `task ls <space> --json` printed it, as
// graphOf() gives it with this machine's name as the listing gives it, the
// Backlog control set to `backlog` and the Scope control to `scope`, with
// what a click on each of its cards does, as its click (clickOf), from
// `agents`, the cards `task log <space> --json` listed, or null before they
// have been read, when no card has a click.
function clickable(listing, agents, backlog = false, scope = "all") {
  const me = typeof listing.machine === "string" ? listing.machine : null;
  const g = graphOf(listing, { me, backlog, scope });
  return { ...g, nodes: g.nodes.map((n) => ({ ...n, click: clickOf(n, agents, me) })) };
}

// What a failed command said, without the name it starts its errors with.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "");
// An ocnus from before `task asks` answers with its usage line, not JSON.
const failure = (r, what) => {
  const text = said(r);
  return text.startsWith("usage:") ? OLD_CLI : text || `${what} failed`;
};

// The shown space's folder, when that space is on this computer: the only
// place an ocnus space can be.
function shownFolder() {
  const space = spaces().find((s) => s.active);
  return space && !space.machine ? space.folder : null;
}

// What Herdr shows of the tabs in the spaces whose folder is one of
// `folders`, on this computer: each tab's id and name, and each of its
// terminals' status and app. An agent that asks, or is answered in its tab,
// changes these, so a change in them is read at once. A pane's status has no
// word for hc's error, so each terminal's own word, from terminals(), is in
// it too.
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

// Most urgent first: the questions in ocnus's order, oldest first, with the
// merges moved after the rest. Nothing else is put out of ocnus's order.
const ordered = (questions) => [
  ...questions.filter((q) => q.kind !== "merge"),
  ...questions.filter((q) => q.kind === "merge"),
];

// What became of a click is kept by the question: its space, its card and
// its id.
const keyOf = (space, q) => `${space}/${q.card}/${q.id}`;

// The questions of `card` among `questions`, in their order, and the IDs of
// such a list, which a minimized question box keeps (fold.js).
const ofCard = (questions, card) =>
  (questions ?? []).filter((q) => String(q.card ?? "").toUpperCase() === card.toUpperCase());
const idsOf = (questions) => questions.map((q) => String(q.id ?? ""));

// The colour of a question's kind, on its entry and on a minimized box's line.
const kindColor = (q, t) => (q.kind === "merge" ? t.done : t.blocked);

// How long a question has waited, from its seconds: in whole minutes, then
// whole hours, then whole days.
function waited(seconds) {
  const s = Math.max(0, Math.floor(Number(seconds) || 0));
  if (s < 60) return "<1m";
  if (s < 3600) return `${Math.floor(s / 60)}m`;
  if (s < 86400) return `${Math.floor(s / 3600)}h`;
  return `${Math.floor(s / 86400)}d`;
}

// A question's options, as ocnus gives them.
const optionsOf = (q) => (Array.isArray(q.options) ? q.options.filter((o) => typeof o === "string") : []);

// The buttons of a permission prompt, an approval or a merge: [label, option]
// for each option that has one, in the order ocnus gives them.
function choices(q) {
  const options = optionsOf(q);
  if (q.kind === "approval") return options.map((o) => [o.charAt(0).toUpperCase() + o.slice(1), o]);
  const names = BUTTONS.get(q.kind);
  return names ? options.filter((o) => names.has(o)).map((o) => [names.get(o), o]) : [];
}

// An agent's own options, for its rows, in its order. An own last option
// that reads Something else, in any case, is left out: the last row, the
// dismiss row or Something else, takes its place.
function ownOptions(q) {
  const options = optionsOf(q);
  const last = options[options.length - 1];
  return last?.trim().toLowerCase() === SOMETHING_ELSE.toLowerCase() ? options.slice(0, -1) : options;
}

export default class NeedsYou extends View {
  init(_props, cx) {
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.listed = null; // the spaces ocnus listed last
    this.dashboard = null; // the Dashboard's folder, as ocnus listed it last
    this.listedAt = 0;
    this.key = null; // the folder that the questions on hand were read for
    this.space = null; // the ocnus space the shown Herdr space is, or null
    this.questions = null; // the questions read last, in ocnus's order
    // On the Dashboard, each space's part of what was read last, in the
    // order ocnus lists the spaces: { space, questions } or { space, error }.
    this.board = null;
    this.error = null;
    this.busy = false;
    this.readAt = 0;
    this.seen = null; // what Herdr showed of the space's tabs when they were read
    this.again = false; // read again at the next look, as once an answer has ended
    this.drawn = null; // what the last redraw showed, to redraw only on a change
    // The titles of the open cards of the space titlesFor, by card ID, or
    // with titlesFor ALL, of every space's, by space (titlesOf).
    this.titles = new Map();
    this.titlesFor = null;
    this.titlesAt = 0; // when the last read of them began
    this.titlesBusy = false;
    // What `task ls <space> --json` printed for the space titlesFor, which
    // the graph is drawn from, or null; and what it said when it could not
    // list the cards, or null.
    this.listing = null;
    this.listingWhy = null;
    // The graph's controls for each space, as loadGraph() keeps them.
    this.graphs = loadGraph();
    // The cards `task log <space> --json` listed for the space agentsFor,
    // each with whether it is running or parked here, for the graph's
    // clicks, or null; when the last read of them began; and what Herdr
    // showed of the space's tabs then.
    this.agents = null;
    this.agentsFor = null;
    this.agentsAt = 0;
    this.agentsSeen = null;
    this.agentsBusy = false;
    // What became of each click, by question (keyOf): sending, sent, or
    // failed with what ocnus said. Kept until ocnus no longer lists the
    // question.
    this.answers = new Map();
    this.opening = null; // the space whose `space open` is running, from a click on the Dashboard
    // The card whose `task resume` is running: a question's, by its key
    // (keyOf), or a card's of the graph, as space/card.
    this.resuming = null;
    // The opened agent: the card that what follows was read for, as
    // space/card, or null with none open.
    this.openKey = null;
    this.openTitle = null; // the title the list had for it, kept while it is open
    this.log = null; // its JSON from task log, read last
    this.logError = null; // what task log said when it could not read it
    this.logBusy = false;
    this.logFor = null; // the card the last read of a log was for
    this.logAt = 0; // when that read began
    this.logSeen = null; // what Herdr showed of the space's tabs then
    this.brief = null; // its brief from task brief
    this.briefWhy = null; // why there is none
    this.briefBusy = false;
    this.briefFor = null; // the card the last brief was asked for
    this.slices = null; // where it sits among slices, from linear place
    this.slicesWhy = null; // what linear place said when it could not say
    this.slicesBusy = false;
    this.slicesFor = null; // the card the last read of them was for
    this.tab = "conversation"; // or "trace" or "terminal"
    this.chosen = null; // the step chosen in the Trace, or null for the latest
    // Its question box minimized: the IDs of the questions it held then, or
    // null while it is open (fold.js). And whether its brief is minimized.
    // Neither is kept for a card once another opens.
    this.folded = null;
    this.briefFolded = false;
    // The slot as last laid out, in window px, with the layout it was laid
    // out in, and the terminal's window over it (opened.js). Conversation and
    // Terminal draw the same slot.
    this.slot = null;
    this.windowId = null;
    this.windowKey = null;
    // The keyboard: the mod takes it when a card is opened and on a click in
    // it, and Esc then goes back to the list.
    this.handle = cx.focus_handle();
    if (checking()) return;
    cx.timer.every(LOOK_MS, (cx) => this.look(cx));
    // pane.go gives this copy the keyboard with "focus" ("focusable" in
    // mod.json).
    cx.spawn(async (cx) => {
      for (;;) {
        let command;
        try {
          command = await nextCommand();
        } catch {
          return;
        }
        if (command === "focus") this.handle.focus();
        cx.notify();
      }
    });
    this.look(cx);
  }

  // Runs the ocnus command. With `fallback`, a command that cannot run is
  // tried again as the copy this mod is linked from (Herdr may have been
  // started without the user's PATH). Only the readings ask for that: they
  // only read, and they have run before there is a question to answer. An
  // answer never does, because its failure may be a timeout with the first
  // run still answering.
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
      const link = await exec("readlink", [`${appHome()}/mods/needs-you`]);
      const at = link.stdout.trim();
      if (link.code !== 0 || !at.endsWith(LINKED_AT)) throw e;
      this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return viaEnv(this.cmd);
    }
  }

  // Read the questions again when another space is showing, when Herdr's
  // tabs in it have changed, or on the Dashboard in any space's, once an
  // answer has ended, and every 4 seconds: so is a read that failed, which is
  // tried again. A Herdr space that is not an ocnus space is looked up again
  // only as often as the spaces are listed. Nothing is read while nobody can
  // see the window. On the Dashboard, every space's questions are read at
  // once, with `task asks --all`.
  look(cx) {
    if (window()?.visible === false) return;
    this.lookTitles(cx);
    this.readAgents(cx);
    this.lookOpen(cx);
    if (this.busy) return;
    const folder = shownFolder();
    const key = folder ?? "";
    const seen = herdrSees(this.foldersOf(folder));
    const stale = this.space || this.board || this.error
      ? this.again || Date.now() - this.readAt >= DUE_MS || seen !== this.seen
      : Date.now() - this.readAt >= TITLES_MS;
    if (key === this.key && !stale) return;
    this.busy = true;
    this.again = false;
    const started = Date.now();
    cx.spawn(async (cx) => {
      let space = null;
      let questions = null;
      let board = null;
      let error = null;
      try {
        if (folder !== null && (!this.listed || key !== this.key || Date.now() - this.listedAt >= TITLES_MS)) {
          const r = await this.ocnus(["space", "ls", "--json"], { fallback: true });
          const got = r.code === 0 ? parse(r.stdout) : null;
          if (Array.isArray(got?.spaces)) {
            this.listed = got.spaces;
            this.dashboard = typeof got.dashboard?.folder === "string" ? got.dashboard.folder : null;
            this.listedAt = Date.now();
          } else {
            error = r.code === 0 ? OLD_CLI : failure(r, "ocnus space ls");
          }
        }
        if (folder !== null && !error && folder === this.dashboard) {
          const r = await this.ocnus(["task", "asks", "--all", "--json"], { fallback: true });
          const all = r.code === 0 ? parse(r.stdout)?.spaces : null;
          if (Array.isArray(all)) {
            board = all.map((p) => Array.isArray(p?.questions)
              ? { space: String(p.space ?? ""), questions: p.questions.filter((q) => q !== null && typeof q === "object") }
              : { space: String(p?.space ?? ""), error: p?.error || "ocnus task asks failed" });
          } else {
            error = r.code === 0 ? OLD_CLI : failure(r, "ocnus task asks --all");
          }
        } else if (folder !== null && !error) {
          space = (this.listed ?? []).find((s) => s.folder === folder)?.name ?? null;
        }
        if (space) {
          const r = await this.ocnus(["task", "asks", space, "--json"], { fallback: true });
          const got = r.code === 0 ? parse(r.stdout) : null;
          if (Array.isArray(got?.questions)) questions = got.questions.filter((q) => q !== null && typeof q === "object");
          else error = r.code === 0 ? OLD_CLI : failure(r, "ocnus task asks");
        }
      } catch (e) {
        error = `Could not run ocnus: ${e?.message ?? e}`;
      }
      // A question ocnus no longer lists takes what became of its click with
      // it. One still being sent keeps it until its answer has ended. On the
      // Dashboard, each space's questions do so for that space.
      const read = space && questions ? [{ space, questions }] : (board ?? []).filter((p) => p.questions);
      for (const p of read) {
        const listed = new Set(p.questions.map((q) => keyOf(p.space, q)));
        for (const [k, a] of this.answers) {
          if (k.startsWith(`${p.space}/`) && a.state !== "sending" && !listed.has(k)) this.answers.delete(k);
        }
      }
      this.key = key;
      this.space = space;
      this.questions = questions;
      this.board = board;
      this.error = error;
      this.readAt = started;
      this.seen = seen;
      this.busy = false;
      this.redraw(cx);
      this.lookTitles(cx);
      // A space chosen, or an answer ended, while this was being read is
      // read now, not at the next look.
      if ((shownFolder() ?? "") !== key || this.again) this.look(cx);
    });
  }

  // The folders whose tabs are watched for the shown folder: its own, or on
  // the Dashboard every space's, as ocnus listed them last.
  foldersOf(folder) {
    if (folder === null) return [];
    return folder === this.dashboard ? (this.listed ?? []).map((s) => s.folder) : [folder];
  }

  // Read the cards' titles when another space shows and every minute, on
  // their own: `task ls` asks Linear, which may be slow or out of reach, and
  // the questions never wait for it. They are read only for the space that
  // is showing, or on the Dashboard for every space, once its questions have
  // been. The same read gives the graph its cards, so while the graph shows
  // it is read every GRAPH_MS instead, each counted from the last read's
  // start.
  lookTitles(cx) {
    const space = this.board ? ALL : this.space;
    if (this.titlesBusy || !space || (shownFolder() ?? "") !== this.key) return;
    const every = this.graphShows() ? GRAPH_MS : TITLES_MS;
    if (space === this.titlesFor && Date.now() - this.titlesAt < every) return;
    this.titlesBusy = true;
    const started = Date.now();
    cx.spawn(async (cx) => {
      const { titles, listing, why } = await this.readTitles(space === ALL ? null : space);
      // A read that failed leaves the titles the space's last read gave.
      if (titles || space !== this.titlesFor) this.titles = titles ?? new Map();
      this.listing = listing;
      this.listingWhy = why;
      this.titlesFor = space;
      this.titlesAt = started;
      this.titlesBusy = false;
      this.redraw(cx);
    });
  }

  // Whether the graph shows: in a space whose questions have been read, with
  // none waiting and no card's agent open.
  graphShows() {
    return Boolean(this.space) && !this.board && !this.error && Array.isArray(this.questions)
      && this.questions.length === 0 && (shownFolder() ?? "") === this.key && !this.openCard();
  }

  // What `task ls` gave, as { titles, listing, why }: the titles of the
  // space's open cards, by ID, or null when `task ls` cannot list them, with
  // the whole of what it printed, for the graph, or what it said when it
  // failed. With null, every space's titles, for the Dashboard, by space,
  // from `task ls --all`: a space it could not list has none, and there is
  // no listing.
  async readTitles(space) {
    const byId = (statuses) => {
      const titles = new Map();
      for (const s of Array.isArray(statuses) ? statuses : []) {
        for (const c of Array.isArray(s?.cards) ? s.cards : []) {
          if (typeof c?.id === "string" && typeof c.title === "string") titles.set(c.id.toUpperCase(), c.title);
        }
      }
      return titles;
    };
    const none = { titles: null, listing: null, why: null };
    try {
      if (space === null) {
        const r = await this.ocnus(["task", "ls", "--all", "--json"], { fallback: true, timeout: LIST_TIMEOUT_MS });
        const all = r.code === 0 ? parse(r.stdout)?.spaces : null;
        if (!Array.isArray(all)) return none;
        return { ...none, titles: new Map(all.map((p) => [String(p?.space ?? ""), byId(p?.statuses)])) };
      }
      const r = await this.ocnus(["task", "ls", space, "--json"], { fallback: true, timeout: LIST_TIMEOUT_MS });
      const got = r.code === 0 ? parse(r.stdout) : null;
      if (Array.isArray(got?.statuses)) return { titles: byId(got.statuses), listing: got, why: null };
      return { ...none, why: r.code === 0 ? NO_LISTING : failure(r, "ocnus task ls") };
    } catch (e) {
      return { ...none, why: `Could not run ocnus: ${e?.message ?? e}` };
    }
  }

  // The titles of the cards of `space`, by card ID, as they were read last:
  // for that space alone, or on the Dashboard for every space.
  titlesOf(space) {
    if (this.titlesFor === ALL) return this.titles.get(space) ?? new Map();
    return this.titlesFor === space ? this.titles : new Map();
  }

  // Reads which of the space's cards have an agent here, running or parked,
  // with `task log <space> --json`, the read the card list makes, for the
  // graph's clicks (clickOf): while the graph shows, 6 seconds after the
  // last read began, and at once when Herdr's tabs in the space change, as
  // they do when an agent ends or a card is resumed. It runs on its own, so
  // that the questions never wait on it. A read that fails keeps what the
  // space's last read gave.
  readAgents(cx) {
    if (this.agentsBusy || !this.graphShows()) return;
    const space = this.space;
    const seen = herdrSees(this.foldersOf(shownFolder()));
    if (this.agentsFor === space && seen === this.agentsSeen && Date.now() - this.agentsAt < LOG_DUE_MS) return;
    this.agentsBusy = true;
    const started = Date.now();
    cx.spawn(async (cx) => {
      let agents = null;
      try {
        const r = await this.ocnus(["task", "log", space, "--json"], { fallback: true });
        const got = r.code === 0 ? parse(r.stdout) : null;
        if (Array.isArray(got?.cards)) agents = got.cards;
      } catch {
        // The clicks stay as the last read left them, until the next read.
      }
      this.agentsBusy = false;
      this.agentsAt = started;
      this.agentsSeen = seen;
      if (agents || space !== this.agentsFor) this.agents = agents;
      this.agentsFor = space;
      this.redraw(cx);
    });
  }

  // What `task ls` printed for `space`, as it was read last, or null, and
  // what it said when it could not list the space's cards, or null.
  listingOf(space) {
    return this.titlesFor === space ? this.listing : null;
  }
  listingWhyOf(space) {
    return this.titlesFor === space ? this.listingWhy : null;
  }

  // The graph of the cards of `space`, from what `task ls` printed last, with
  // this machine's name as it gives it and the space's Backlog and Scope
  // controls, and what a click on each card does, from what `task log`
  // printed last (clickable), or null before the cards have been read.
  cardsGraph(space) {
    const listing = this.listingOf(space);
    if (!listing) return null;
    return clickable(listing, this.agentsFor === space ? this.agents : null, this.backlogOf(space), this.scopeOf(space));
  }

  // The graph's controls of `space`, as graph() draws them: what each is set
  // to, and what a click on its other side does.
  controlsOf(space) {
    return {
      backlog: this.backlogOf(space), scope: this.scopeOf(space),
      onBacklog: (on, cx) => this.setBacklog(space, on, cx),
      onScope: (scope, cx) => this.setScope(space, scope, cx),
    };
  }

  // Whether the Backlog control of `space` is on: off until it is turned on.
  backlogOf(space) {
    return this.graphs[space]?.backlog === true;
  }

  // Turns the Backlog control of `space` on or off, keeps the choice between
  // starts of Herdr, and draws the graph again with it.
  setBacklog(space, on, cx) {
    this.graphs = { ...this.graphs, [space]: { ...this.graphs[space], backlog: on === true } };
    saveGraph(this.graphs);
    this.redraw(cx);
  }

  // The Scope control of `space`: "mine" for this machine's lane and
  // Incoming alone, or "all", all machines, until This machine is picked.
  scopeOf(space) {
    return this.graphs[space]?.scope === "mine" ? "mine" : "all";
  }

  // Sets the Scope control of `space`, keeps the choice between starts of
  // Herdr, beside the Backlog control's, and draws the graph again with it.
  setScope(space, scope, cx) {
    this.graphs = { ...this.graphs, [space]: { ...this.graphs[space], scope: scope === "mine" ? "mine" : "all" } };
    saveGraph(this.graphs);
    this.redraw(cx);
  }

  // The card that Herdr's shared value ocnus.open names, as {space, card},
  // while it is a card of the ocnus space that is showing; null otherwise, so
  // a card of another space is closed.
  openCard() {
    const o = shared(OPEN);
    if (!o || typeof o !== "object" || typeof o.card !== "string" || o.card === "") return null;
    if (!this.space || o.space !== this.space || (shownFolder() ?? "") !== this.key) return null;
    return { space: o.space, card: o.card };
  }

  // For the open card, at each look: when another card opens, forget what
  // was read of the last one, ask for the new one's brief and, apart from
  // it, where it sits among slices, and take the keyboard, so that Esc goes
  // back until the human clicks in its terminal. Then read its log when a
  // read is due, and put the terminal's window where it goes, or close it.
  lookOpen(cx) {
    const open = this.openCard();
    const key = open ? `${open.space}/${open.card}` : null;
    if (key !== this.openKey) {
      this.openKey = key;
      this.openTitle = null;
      this.log = null;
      this.logError = null;
      this.brief = null;
      this.briefWhy = null;
      this.briefFor = null;
      this.slices = null;
      this.slicesWhy = null;
      this.slicesFor = null;
      this.tab = "conversation";
      this.chosen = null;
      this.folded = null;
      this.briefFolded = false;
      if (open) {
        try {
          this.handle.focus();
        } catch {
          // Not now: a click in the mod takes it.
        }
      }
      cx.notify();
    }
    if (open) {
      const title = this.titlesOf(open.space).get(open.card.toUpperCase());
      if (title !== undefined && title !== this.openTitle) {
        this.openTitle = title;
        cx.notify();
      }
      if (!this.briefBusy && this.briefFor !== key) this.readBrief(open, false, cx);
      if (!this.slicesBusy && this.slicesFor !== key) this.readSlices(open, cx);
      this.readLog(open, cx);
      // A question the box did not hold when it was minimized opens it for
      // good, so that it stays open if that question goes.
      if (this.folded !== null && !stillFolded(this.folded, idsOf(ofCard(this.questions, open.card)))) {
        this.folded = null;
        cx.notify();
      }
    }
    place(this);
  }

  // Reads the open card's log with `task log`, at once when the card is
  // opened, 6 seconds after the last read began, and at once when Herdr's
  // tabs in the space change, as they do when its agent asks or goes on. A
  // read that fails keeps the log read last, and says why.
  readLog(open, cx) {
    if (this.logBusy) return;
    const key = `${open.space}/${open.card}`;
    const seen = herdrSees(this.foldersOf(shownFolder()));
    if (this.logFor === key && seen === this.logSeen && Date.now() - this.logAt < LOG_DUE_MS) return;
    this.logBusy = true;
    this.logFor = key;
    const started = Date.now();
    cx.spawn(async (cx) => {
      let log = null;
      let error = null;
      try {
        const r = await this.ocnus(["task", "log", open.space, open.card, "--json"], { fallback: true });
        const got = r.code === 0 ? parse(r.stdout) : null;
        if (got && typeof got === "object" && "trace" in got) log = got;
        else error = r.code === 0 ? OLD_LOG : said(r) || "ocnus task log failed";
      } catch (e) {
        error = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.logBusy = false;
      this.logAt = started;
      this.logSeen = seen;
      // What was read for a card no longer open is dropped.
      if (this.openKey !== key) return;
      const was = JSON.stringify([this.log, this.logError]);
      if (log) this.log = log;
      this.logError = error;
      if (JSON.stringify([this.log, this.logError]) !== was) cx.notify();
    });
  }

  // Reads the open card's brief with `task brief`: when the card is opened,
  // and with --refresh only from Refresh. A new brief is a model call made on
  // a copy of the agent's session, so the agent keeps going, and the rest of
  // the opened agent can be used while it is made. With none, it says why.
  readBrief(open, refresh, cx) {
    if (this.briefBusy) return;
    const key = `${open.space}/${open.card}`;
    this.briefBusy = true;
    this.briefFor = key;
    cx.notify();
    cx.spawn(async (cx) => {
      let brief = null;
      let why = null;
      try {
        const r = await this.ocnus(refresh
          ? ["task", "brief", open.space, open.card, "--json", "--refresh"]
          : ["task", "brief", open.space, open.card, "--json"], { timeout: BRIEF_TIMEOUT_MS });
        const got = parse(r.stdout);
        if (r.code === 0 && got && typeof got === "object" && typeof got.task === "string") brief = got;
        else if (typeof got?.why === "string" && got.why !== "") why = got.why;
        else why = said(r).startsWith("usage:") ? OLD_BRIEF : said(r) || "ocnus task brief failed";
      } catch (e) {
        why = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.briefBusy = false;
      if (this.openKey === key) {
        this.brief = brief;
        this.briefWhy = why;
      }
      cx.notify();
    });
  }

  // Reads where the open card sits among slices with `linear place`: when
  // the card is opened, and again from Refresh. It asks Linear, not the
  // model, and on its own, so the slices show while a brief is being made
  // and when none can be made. A read that fails says why in their place, so
  // a slice never looks like a card with no parent.
  readSlices(open, cx) {
    if (this.slicesBusy) return;
    const key = `${open.space}/${open.card}`;
    this.slicesBusy = true;
    this.slicesFor = key;
    cx.spawn(async (cx) => {
      let slices = null;
      let why = null;
      try {
        const r = await this.ocnus(["linear", "place", open.card, "--json"], { fallback: true, timeout: LIST_TIMEOUT_MS });
        const got = r.code === 0 ? parse(r.stdout) : null;
        if (got && typeof got === "object" && Array.isArray(got.lists)) slices = got;
        else why = r.code === 0 || said(r).startsWith("usage:") ? OLD_SLICES : said(r) || "ocnus linear place failed";
      } catch (e) {
        why = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.slicesBusy = false;
      if (this.openKey === key) {
        this.slices = slices;
        this.slicesWhy = why;
      }
      cx.notify();
    });
  }

  // Refresh: a new brief of the open card, and where it sits among slices
  // read again.
  refreshBrief(cx) {
    const open = this.openCard();
    if (!open || this.openKey !== `${open.space}/${open.card}`) return;
    this.readBrief(open, true, cx);
    this.readSlices(open, cx);
  }

  // The terminal the tab showing shows, as tabTerminal() in fold.js says:
  // Conversation's while the card's questions do not stand alone, Terminal's
  // whatever they are, and none on Trace.
  terminal() {
    const open = this.openCard();
    if (!open || this.openKey !== `${open.space}/${open.card}`) return null;
    return tabTerminal(this.tab, this.log?.terminal, ofCard(this.questions, open.card));
  }

  // The slot, on Conversation or Terminal, has been laid out: its size, in window px, and the
  // layout it was laid out in. The terminal's window goes over it.
  slotSized(size, _cx) {
    this.slot = { width: size.width, height: size.height, layout: shared("layout") };
    place(this);
  }

  // Back to Needs you, as "← Needs you" and Esc go: clears ocnus.open. The
  // question box and the brief open again, so the card starts open when it
  // is opened again, even before the next look.
  back(cx) {
    this.folded = null;
    this.briefFolded = false;
    setShared(OPEN, null);
    shut(this);
    cx.notify();
  }

  // Next needing you: opens the card of the entry after the open card's,
  // with its question box and its brief open, as back() leaves them.
  openNext(card, cx) {
    if (!this.space || !card) return;
    this.folded = null;
    this.briefFolded = false;
    setShared(OPEN, { space: this.space, card });
    shut(this);
    cx.notify();
  }

  // Conversation, Trace or Terminal. The terminal's window shows on
  // Conversation and Terminal, over the slot, and on neither while no
  // terminal is given for it (tabTerminal() in fold.js).
  show(tab, cx) {
    this.tab = tab === "trace" || tab === "terminal" ? tab : "conversation";
    place(this);
    cx.notify();
  }

  // A step clicked in the Trace, whose detail shows under the rows.
  choose(step, cx) {
    this.chosen = step;
    cx.notify();
  }

  // Minimize, on a question of the open card: its box shrinks to one line,
  // keeping the IDs of the questions it holds now, so that a new one opens
  // it again (fold.js).
  foldQuestions(cx) {
    const open = this.openCard();
    if (!open || this.openKey !== `${open.space}/${open.card}`) return;
    this.folded = idsOf(ofCard(this.questions, open.card));
    cx.notify();
  }

  // Expand, on a minimized box's line: the whole box shows again.
  unfoldQuestions(cx) {
    this.folded = null;
    cx.notify();
  }

  // Minimize or Expand on the brief: its heading alone, or the whole brief.
  foldBrief(on, cx) {
    this.briefFolded = on === true;
    cx.notify();
  }

  // When Herdr closes this copy, the terminal's window goes with it.
  close() {
    shut(this);
  }

  // What the opened agent draws of the open card (opened.js): what was read
  // of it, nothing until the first read for it, and its questions as the
  // list draws them, by the same function. Its question box is minimized
  // while it holds no question it did not hold when it was minimized, to the
  // line of the first of them, and its brief while it was minimized: only
  // for the card they were minimized on. While its questions stand alone
  // (fold.js), the box is never minimized, and its entries have no Minimize.
  openedOf(open, questions, titles, answers, t) {
    const mine = this.openKey === `${open.space}/${open.card}`;
    const listed = ordered(questions);
    const own = ofCard(listed, open.card);
    const alone = standsAlone(own);
    const folded = mine && !alone && own.length > 0 && stillFolded(this.folded, idsOf(own));
    return {
      space: open.space,
      card: open.card,
      title: mine && this.openTitle !== null ? this.openTitle : titles.get(open.card.toUpperCase()) ?? null,
      log: mine ? this.log : null,
      error: mine ? this.logError : null,
      brief: mine ? this.brief : null,
      why: mine ? this.briefWhy : null,
      making: mine && this.briefBusy && this.briefFor === this.openKey,
      slices: mine ? this.slices : null,
      slicesWhy: mine ? this.slicesWhy : null,
      entries: own.map((q) => this.entry(open.space, q, titles.get(String(q.card ?? "").toUpperCase()) ?? null,
        answers.get(keyOf(open.space, q)) ?? null, t, true, !alone)),
      folded,
      line: folded ? this.entryLine(own[0], t) : null,
      alone,
      briefFolded: mine && this.briefFolded,
      next: nextCard(listed, open.card),
      tab: mine ? this.tab : "conversation",
      chosen: mine ? this.chosen : null,
      measure: true,
    };
  }

  // A redraw of a mod redraws the whole window, so only when what it draws
  // has changed. How long a question has waited is drawn in whole minutes.
  // Whether its agent is running decides whether the opened agent shows the
  // terminal under it.
  redraw(cx) {
    const shown = (space, questions) => (questions ?? []).map((q) =>
      [q.id, q.card, q.kind, q.step, waited(q.seconds), q.text, q.summary, q.options, q.dismiss ?? null, q.pulls,
        q.used?.text ?? null, q.running ?? null,
        this.titlesOf(space).get(String(q.card ?? "").toUpperCase()) ?? null]);
    const drawn = JSON.stringify([this.key, this.space, this.error, this.board
      ? this.board.map((p) => [p.space, p.error ?? null, shown(p.space, p.questions)])
      : shown(this.space, this.questions), this.listingWhyOf(this.space), this.backlogOf(this.space),
      this.scopeOf(this.space), this.cardsGraph(this.space)]);
    if (drawn !== this.drawn) {
      this.drawn = drawn;
      cx.notify();
    }
  }

  // Answers a question with one of its options, by `task answer`, with no
  // fallback, as the Cards panel's Start runs `task new`: one that timed out
  // may have answered. From the click the question shows the choice and takes
  // no second answer. Exit 0 is ocnus saying the answer was taken, which
  // shows as ✓ Sent; anything else puts the buttons or rows back, under what
  // ocnus said. Each question has its own state, so one being sent holds no
  // other. The questions are read again as soon as it has ended.
  answer(space, q, option, label, cx) {
    const key = keyOf(space, q);
    const was = this.answers.get(key)?.state;
    if (was === "sending" || was === "sent") return;
    this.answers.set(key, { state: "sending", label });
    cx.notify();
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["task", "answer", space, q.card, q.id, option], { timeout: ANSWER_TIMEOUT_MS });
        if (r.code !== 0) failed = said(r) || "ocnus task answer failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.answers.set(key, failed === null ? { state: "sent", label } : { state: "failed", label, said: failed });
      this.again = true;
      cx.notify();
      this.look(cx);
    });
  }

  // "Brief me & open →": opens the card's agent on its conversation, where
  // the human answers in their own words, by setting Herdr's shared value
  // ocnus.open to the card, which the opened agent shows. It answers
  // nothing. Something else, the last row of a question with no dismiss row,
  // as the watch's, calls it too. A parked card, whose agent is
  // not running, as `task asks` says, is resumed first, and opened only once
  // ocnus says it has resumed it (resume). On the Dashboard it then shows the
  // card's own space, since the opened agent shows a card only of the space
  // that is showing.
  open(space, q, cx) {
    if (q.parked === true) {
      this.resume(space, q, cx);
      return;
    }
    const dashboard = this.onDashboard();
    setShared(OPEN, { space, card: q.card });
    if (dashboard) this.showSpace(space, cx);
  }

  // Resumes the parked card of a question with `task resume`, in the
  // question's own space, one card at a time, with no fallback, as answer()
  // runs task answer: one that timed out may have opened the tab. On the
  // Dashboard it runs it with --no-focus, which opens the card's tab without
  // Herdr showing it, so that the Dashboard stays until open() shows the
  // card's space. Once ocnus says it has resumed the card, it opens the
  // card's agent as for any other (open), with the question no longer
  // marked parked. When it fails, the question shows what ocnus said, with
  // its buttons or rows, as a refused answer does, and nothing opens. Either
  // way the questions are read again as soon as it has ended.
  resume(space, q, cx) {
    if (this.resuming) return;
    const key = keyOf(space, q);
    this.resuming = key;
    const stay = this.onDashboard() ? ["--no-focus"] : [];
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["task", "resume", space, q.card, ...stay], { timeout: RESUME_TIMEOUT_MS });
        if (r.code !== 0) failed = said(r) || "ocnus task resume failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.resuming = null;
      if (failed !== null) this.answers.set(key, { state: "failed", label: OPEN_LINK, said: failed });
      else {
        if (this.answers.get(key)?.state === "failed") this.answers.delete(key);
        this.open(space, { ...q, parked: false }, cx);
      }
      this.again = true;
      cx.notify();
      this.look(cx);
    });
  }

  // A click on a parked card of this machine in the graph: resumes it with
  // `task resume <space> <card>`, one card at a time, as resume() does for a
  // question's, with no fallback, since one that timed out may have opened
  // the tab. Once ocnus says it has resumed the card, its agent opens as a
  // running card's does (open). When it fails, a notification shows what
  // ocnus said, as the card list's resumeAgent() does, and nothing opens.
  // Either way the agents are read again at the next look.
  resumeCard(card, cx) {
    if (this.resuming) return;
    const space = this.space;
    this.resuming = `${space}/${card}`;
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["task", "resume", space, card], { timeout: RESUME_TIMEOUT_MS });
        if (r.code !== 0) failed = said(r) || "ocnus task resume failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.resuming = null;
      if (failed !== null) notify({ title: `Could not resume ${card}`, body: failed, level: "error" });
      else this.open(space, { card }, cx);
      this.agentsAt = 0;
      cx.notify();
      this.look(cx);
    });
  }

  // Whether the Dashboard shows, as the shown folder was last read.
  onDashboard() {
    const folder = shownFolder();
    return folder !== null && folder === this.key && folder === this.dashboard;
  }

  // Shows the ocnus space `name`, from the Dashboard, as a click on it in the
  // Ocnus spaces panel does (pick() there): with the commands show.js gives
  // for the Herdr space at its folder, or, when Herdr has none, once `ocnus
  // space open` has opened it with no error, with those spaceOpened() gives,
  // after DRAWN_MS. One space opens at a time. When it cannot be opened, a
  // notification shows what ocnus said, and the Dashboard stays.
  showSpace(name, cx) {
    const folder = (this.listed ?? []).find((s) => s.name === name)?.folder ?? null;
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
      else cx.timer.after(DRAWN_MS, () => runAll(spaceOpened(layout(), spaces(), folder)));
      this.opening = null;
    });
  }

  render() {
    const t = theme();
    const sample = checking();
    const space = sample ? SAMPLE.space : this.space;
    // Until the space that is showing has been read, nothing is drawn for it.
    const fresh = sample || (shownFolder() ?? "") === this.key;
    const questions = sample ? SAMPLE.questions : fresh && !this.error ? this.questions : null;
    const board = sample ? null : fresh && !this.error ? this.board : null;
    const titles = sample ? new Map(Object.entries(SAMPLE.titles)) : this.titlesOf(space);
    const answers = sample ? new Map(Object.entries(SAMPLE.answers)) : this.answers;
    // The opened agent, in place of the list, while a card of the space
    // showing is open.
    const open = sample ? null : this.openCard();
    if (open) return this.root(t, opened(this, this.openedOf(open, questions ?? [], titles, answers, t), t));
    const entries = () => ordered(questions).map((q) => this.entry(space, q,
      titles.get(String(q.card ?? "").toUpperCase()) ?? null, answers.get(keyOf(space, q)) ?? null, t));
    // The one line that stands in place of the questions.
    const line = (text, color) => div().py(4).text_size(12.5).text_color(color).whitespace_normal().child(text);
    let items;
    if (sample) {
      const boardTitles = (s) => new Map(Object.entries(SAMPLE.boardTitles[s] ?? {}));
      items = [...entries(), line(NOT_A_SPACE, t.dim), line(OLD_CLI, t.blocked), line(NOTHING, t.dim),
        ...this.graph(clickable(SAMPLE.graph.listing, SAMPLE.graph.agents, true), null, line, t,
          { backlog: true, scope: "all" }),
        ...this.graph(clickable(SAMPLE.graph.listing, SAMPLE.graph.agents, true, "mine"), null, line, t,
          { backlog: true, scope: "mine" }, "mine"),
        ...this.graph(clickable(SAMPLE.graph.quiet, null), null, line, t, {}, "quiet"),
        ...this.graph(null, SAMPLE.graph.error, line, t),
        ...this.boardItems(SAMPLE.board, boardTitles, answers, line, t), ...this.samples(titles, answers, t)];
    } else if (!fresh) items = [line("Reading…", t.dim)];
    else if (this.error) items = [line(this.error, t.blocked)];
    else if (board) items = this.boardItems(board, (s) => this.titlesOf(s), answers, line, t);
    else if (!space) items = [line(NOT_A_SPACE, t.dim)];
    else if (!questions?.length) items = this.graph(this.cardsGraph(space), this.listingWhyOf(space), line, t,
      this.controlsOf(space));
    else items = entries();
    // How many questions wait: in the space, or on the Dashboard in every space.
    const waiting = board ? board.reduce((n, p) => n + (p.questions?.length ?? 0), 0) : questions?.length ?? 0;
    const heading = board || (space && Array.isArray(questions)) ? `Needs you · ${waiting}` : "Needs you";
    return this.root(t, v_flex().size_full().min_h(0)
      .child(h_flex().h(46).flex_none().px(20).items_center().border_b(1).border_color(t.border)
        .child(div().text_size(14).font_semibold().text_color(waiting ? t.blocked : t.muted).child(heading)))
      .child(v_flex().id("needs-you-list").flex_1().min_h(0).px(20).py(16).gap(12)
        .overflow_y_scrollbar().mode("always").children(items)));
  }

  // What shows in a space while no question waits: the graph `g` of its
  // cards, as graphOf() in graph.js gives it, under its controls, as
  // controlRow() draws `controls`, each lane a band with its header, each
  // card placed where it says, a card the Backlog control added drawn
  // fainter, a stub, a faint node, for each blocker the graph does not
  // otherwise show, and an arrow from each blocker to each card it blocks,
  // its segments 1px lines and its head a chevron; or, when `task ls` could
  // not list the cards, Nothing needs you. and what it said, `why`; or
  // Nothing needs you. alone until the cards have been read. The cards and
  // the arrows sit in a layer that leaves the gutter on its right,
  // `g.gutter` px, for the arrows' tracks. `name` starts each id, so that
  // the sample can draw more than one graph. A card whose click is open
  // opens its agent (open), one whose click is resume resumes it first
  // (resumeCard), and one with none, a stub among them, has no click and no
  // hover.
  graph(g, why, line, t, controls = {}, name = "graph") {
    if (why) return [line(NOTHING, t.dim), line(why, t.blocked)];
    if (!g) return [line(NOTHING, t.dim)];
    const lanes = g.lanes.map((lane, i) => div().id(`${name}-lane-${i}`).absolute().left(0).w_full()
      .top(lane.y).h(lane.h).rounded(10).bg(t.surface).border_1().border_color(t.border)
      .child(h_flex().h(HEAD_PX).px(10).gap(6).items_center().text_size(11.5)
        .child(div().flex_1().min_w(0).truncate().font_semibold().text_color(t.muted).child(lane.title))
        .when(lane.word !== "", (el) => el.child(div().flex_none().text_color(t.dim).child(lane.word)))
        .child(div().flex_none().text_color(t.dim).child(String(lane.count)))));
    const nodes = g.nodes.filter((n) => !n.stub).map((n) => div().id(`${name}-card-${n.id}`).absolute()
      .left(`${n.x.toFixed(3)}%`).w(`${n.w.toFixed(3)}%`).top(n.y).h(n.h).px(PAD_PX)
      .when(n.faint, (el) => el.opacity(FAINT))
      .when(n.click !== null, (el) => el.cursor_pointer().hover((s) => s.opacity(0.85))
        .on_click((_e, cx) => (n.click === "resume" ? this.resumeCard(n.id, cx) : this.open(this.space, { card: n.id }, cx))))
      .child(v_flex().size_full().px(8).py(5).gap(2).rounded(8).bg(t.background).border_1()
        .border_color(n.flight ? t.working + "88" : t.border)
        .child(h_flex().gap(6).items_center().text_size(11.5)
          .child(div().flex_none().font_medium().text_color(n.flight ? t.foreground : t.muted).child(n.id))
          .child(div().flex_1().min_w(0).truncate().text_color(t.muted).child(n.step ?? ""))
          .when(n.started, (el) => el.child(div().flex_none().text_color(t.done).child("started"))))
        .child(div().id(`${name}-title-${n.id}`).w_full().truncate().text_size(12)
          .text_color(n.flight ? t.foreground : t.dim).tooltip(n.title).child(n.title))));
    // A stub: the blocker's ID, and its machine when one holds it.
    const stubs = g.nodes.filter((n) => n.stub).map((n) => div().id(`${name}-stub-${n.id}`).absolute()
      .left(`${n.x.toFixed(3)}%`).w(`${n.w.toFixed(3)}%`).top(n.y).h(n.h).px(PAD_PX).opacity(FAINT)
      .child(h_flex().size_full().px(8).gap(6).items_center().rounded(8).border_1().border_color(t.border)
        .text_size(11.5).tooltip(n.title || n.id)
        .child(div().flex_none().font_medium().text_color(t.muted).child(n.id))
        .child(div().flex_1().min_w(0).truncate().text_color(t.dim).child(n.machine ?? ""))));
    // A segment runs from x1 to x2, each [p, d]: the outer div spans the
    // percents, and the line in it is moved on by the px.
    const at = (p) => `${p.toFixed(3)}%`;
    const segs = g.edges.flatMap((e) => e.segs.map((s) => div().absolute().left(at(s.x1[0])).right(at(100 - s.x2[0]))
      .top(s.y1).h(s.y2 - s.y1 + 1)
      .child(div().absolute().top(0).h_full().left(s.x1[1]).right(-s.x2[1] - 1).bg(t.muted))));
    // The head's chevron, placed so that its point is the edge's tip.
    const heads = g.edges.map((e) => {
      const { x, y, dir } = e.head;
      const down = dir === "down";
      return div().absolute().left(at(x[0])).w(0).top(down ? y - ARROW_PX * 0.625 : y - ARROW_PX / 2).h(ARROW_PX)
        .child(svg(down ? ARROW_DOWN : ARROW_LEFT).absolute().top(0)
          .left(down ? x[1] - ARROW_PX / 2 : x[1] - ARROW_PX * 0.375).size(ARROW_PX).text_color(t.muted));
    });
    return [this.controlRow(controls, t, name),
      div().id(`needs-you-${name}`).flex_none().w_full().relative().h(g.h).children(lanes)
        .child(div().absolute().top(0).left(0).right(g.gutter).h(g.h).children(segs).children(stubs).children(nodes).children(heads))];
  }

  // The graph's controls, in a row above its lanes, wrapping when the column
  // is narrow: Backlog, then Off · On, set to `controls.backlog`, and Scope,
  // then This machine · All machines, set to `controls.scope`, each with the
  // side it is set to marked. A click on the other side of Backlog calls
  // onBacklog(on, cx), and of Scope onScope(scope, cx); with no such
  // function, as in the sample, neither side can be clicked. `name` starts
  // each id, as in graph().
  controlRow({ backlog = false, scope = "all", onBacklog = null, onScope = null }, t, name = "graph") {
    const toggle = (key, title, sides, now, pick) => h_flex().id(`${name}-${key}`).flex_none().gap(8).items_center()
      .child(div().flex_none().text_color(t.muted).child(title))
      .child(h_flex().h(24).flex_none().p(2).gap(2).rounded(5).border_1().border_color(t.input).bg(t.raised)
        .children(sides.map(([value, label]) => div().id(`${name}-${key}-${typeof value === "boolean" ? (value ? "on" : "off") : value}`)
          .flex_none().h_full().px(10).flex().items_center().rounded(3).text_color(value === now ? t.foreground : t.muted)
          .when(value === now, (el) => el.bg(t.selected))
          .when(value !== now && pick !== null, (el) => el.cursor_pointer()
            .hover((h) => h.bg(t.hover).text_color(t.foreground)).on_click((_e, cx) => pick(value, cx)))
          .child(label))));
    return h_flex().id(`${name}-controls`).flex_none().flex_wrap().gap_x(16).gap_y(6).items_center().text_size(12)
      .child(toggle("backlog", "Backlog", [[false, "Off"], [true, "On"]], backlog === true, onBacklog))
      .child(toggle("scope", "Scope", [["mine", "This machine"], ["all", "All machines"]], scope === "mine" ? "mine" : "all", onScope));
  }

  // The list on the Dashboard: each space's questions, most urgent first as
  // ordered() gives them, under a line with the space's name, or what `task
  // asks --all` said for a space whose questions it could not list. A space
  // with none is left out, and when none waits anywhere, one line says so.
  // An entry here is drawn as in the question's own space, and its "Brief me
  // & open →", and the watch's Something else, show that space (open).
  // `titlesOf` gives a space's titles, by card ID.
  boardItems(board, titlesOf, answers, line, t) {
    const items = [];
    for (const p of board) {
      if (!p.error && !p.questions.length) continue;
      items.push(div().flex_none().pt(items.length ? 8 : 0).text_size(12).font_semibold().text_color(t.muted)
        .truncate().child(p.space));
      if (p.error) {
        items.push(line(p.error, t.blocked));
        continue;
      }
      const titles = titlesOf(p.space);
      for (const q of ordered(p.questions)) {
        items.push(this.entry(p.space, q, titles.get(String(q.card ?? "").toUpperCase()) ?? null,
          answers.get(keyOf(p.space, q)) ?? null, t));
      }
    }
    return items.length ? items : [line(NOTHING, t.dim)];
  }

  // The mod's root, round the list or the opened agent. It takes the
  // keyboard on a click, and Esc there goes back from an opened agent to the
  // list. Esc in the agent's terminal goes to the agent: the terminal's
  // window has the keyboard then, not this.
  root(t, body) {
    return v_flex().id("needs-you").size_full().min_h(0).bg(t.background).text_size(13).text_color(t.foreground)
      .track_focus(this.handle)
      .on_key_down((e, cx) => {
        if (e.key !== "escape" || !this.openCard()) return;
        cx.stop_propagation();
        this.back(cx);
      })
      .on_mouse_down("left", () => this.handle.focus())
      .child(body);
  }

  // The sample's opened agents, which `herdr-app check` draws under the
  // list, each in a box of its own as the right column would hold it.
  samples(titles, answers, t) {
    const listed = ordered(SAMPLE.questions);
    return SAMPLE.opened.map((s, i) => {
      const own = listed.filter((q) => q.card === s.card);
      const alone = standsAlone(own);
      const folded = s.folded === true && !alone;
      return div().id(`sample-opened-${i}`).flex_none().h(680).rounded(10)
        .border_1().border_color(t.border).child(opened(this, {
          space: SAMPLE.space,
          card: s.card,
          title: titles.get(s.card) ?? null,
          log: SAMPLE.logs[s.log] ?? null,
          error: s.error ?? null,
          brief: s.brief ? SAMPLE.briefs[s.brief] : null,
          why: s.why ?? null,
          making: s.making === true,
          slices: s.slices ? SAMPLE.places[s.slices] : null,
          slicesWhy: s.slicesWhy ?? null,
          entries: own.map((q) => this.entry(SAMPLE.space, q,
            titles.get(q.card) ?? null, answers.get(keyOf(SAMPLE.space, q)) ?? null, t, true, !alone)),
          folded,
          line: folded ? this.entryLine(own[0], t) : null,
          alone,
          briefFolded: s.briefFolded === true,
          next: nextCard(listed, s.card),
          tab: s.tab,
          chosen: s.chosen ?? null,
          measure: false,
        }, t));
    });
  }

  // A question: its card's ID and title, the step its agent is at, how long
  // it has waited and its kind's word, then its text and any summary, and
  // for a merge what its card cost, then its buttons or rows, or what became
  // of a click on them, and "Brief me & open →", which opens the card's
  // agent. `title` is null for a card `task ls` did not list. `st` is what
  // became of a click, or null. The list and the opened agent both draw a
  // question with this, the opened agent with `inOpened`, which leaves out
  // the link to itself and puts Minimize at the end of the header row, for
  // every kind, which shrinks the box to one line (entryLine()), unless
  // `foldable` is false, as it is while the box stands alone, with no
  // terminal to give the room to.
  entry(space, q, title, st, t, inOpened = false, foldable = inOpened) {
    const color = kindColor(q, t);
    const taken = st?.state === "sending" || st?.state === "sent";
    const when = [q.step, waited(q.seconds)].filter(Boolean).join(" · ");
    // What a merge's card cost, in ocnus's words, or nothing: only a merge
    // has used, and its text only while ocnus has the card's figures.
    const used = typeof q.used?.text === "string" ? q.used.text : "";
    return v_flex().id(`ask-${q.id}`).flex_none().gap(10).px(14).py(12).rounded(10)
      .bg(t.surface).border_1().border_color(color + "55")
      .child(h_flex().gap(8).items_center()
        .child(div().flex_none().text_size(11.5).text_color(t.dim).child(String(q.card ?? "")))
        .child(div().id(`ask-title-${q.id}`).flex_1().min_w(0).truncate().font_medium().tooltip(title ?? "")
          .child(title ?? ""))
        .child(div().flex_none().text_size(11.5).text_color(t.muted).child(when))
        .child(div().flex_none().text_size(11.5).font_semibold().text_color(color)
          .child(WORDS.get(q.kind) ?? String(q.kind ?? "")))
        .when(foldable, (el) => el.child(this.textLink(`ask-${q.id}-minimize`, "Minimize", t, (_e, cx) => this.foldQuestions(cx)))))
      .child(div().whitespace_normal().child(String(q.text ?? "")))
      .when(Boolean(q.summary), (el) => el.child(div().text_size(12).text_color(t.muted).whitespace_normal()
        .child(String(q.summary))))
      .when(used !== "", (el) => el.child(div().text_size(12).text_color(t.muted).whitespace_normal()
        .child(`This card used ${used}.`)))
      .when(st?.state === "failed", (el) => el.child(div().text_size(12).text_color(t.blocked).whitespace_normal()
        .child(st.said)))
      .when(!taken, (el) => el.child(HAS_BUTTONS.has(q.kind) ? this.buttons(space, q, t) : this.rows(space, q, t)))
      .when(taken, (el) => el.child(this.status(st, t)))
      .when(!inOpened, (el) => el.child(this.openLink(space, q, t)));
  }

  // The opened agent's question box minimized to one line, from its first
  // question: its card's ID, its kind's word in its entry's colour, its text
  // cut to one line, whole on hover, and Expand, which shows the whole box
  // again.
  entryLine(q, t) {
    const text = String(q.text ?? "").replace(/\s+/g, " ").trim();
    return h_flex().px(20).py(10).gap(8).items_center()
      .child(div().flex_none().text_size(11.5).text_color(t.dim).child(String(q.card ?? "")))
      .child(div().flex_none().text_size(11.5).font_semibold().text_color(kindColor(q, t))
        .child(WORDS.get(q.kind) ?? String(q.kind ?? "")))
      .child(div().id("opened-line-text").flex_1().min_w(0).truncate().text_size(12.5).tooltip(text).child(text))
      .child(this.textLink("opened-expand", "Expand", t, (_e, cx) => this.unfoldQuestions(cx)));
  }

  // A link in the opened agent's question box, Minimize or Expand, drawn as
  // the opened agent draws Refresh.
  textLink(id, label, t, action) {
    return div().id(id).flex_none().text_size(12).text_color(t.muted).cursor_pointer()
      .hover((s) => s.opacity(0.8)).on_click(action).child(label);
  }

  // "Brief me & open →": opens the card's agent by setting ocnus.open, and
  // on the Dashboard shows its space (open). It answers nothing.
  openLink(space, q, t) {
    return h_flex().justify_end().child(div().id(`ask-${q.id}-open`).flex_none().text_size(12).text_color(t.muted)
      .cursor_pointer().hover((s) => s.opacity(0.8)).on_click((_e, cx) => this.open(space, q, cx)).child(OPEN_LINK));
  }

  // A permission prompt's, an approval's or a merge's options as buttons in a
  // row, the first standing out, then a merge's Open PR buttons.
  buttons(space, q, t) {
    const pulls = q.kind === "merge" && Array.isArray(q.pulls) ? q.pulls.filter((u) => typeof u === "string") : [];
    return h_flex().flex_wrap().gap(8).items_center()
      .children(choices(q).map(([label, option], i) => this.button(`ask-${q.id}-${i}`, label, i === 0, t,
        (_e, cx) => this.answer(space, q, option, label, cx))))
      .children(pulls.map((url, i) => this.pull(`ask-${q.id}-pull-${i}`, url, t)));
  }

  button(id, label, primary, t, action) {
    return h_flex().id(id).h(32).flex_none().px(12).items_center().rounded(8).border_1()
      .border_color(primary ? t.solid : t.input).bg(primary ? t.solid : t.raised)
      .text_color(primary ? t.solid_foreground : t.foreground).text_size(12.5).font_medium()
      .cursor_pointer().hover((s) => s.opacity(0.88)).on_click(action).child(label);
  }

  // An Open PR button, named by its pull request's repo and number. It opens
  // the pull request in the browser, answers nothing and runs no command.
  pull(id, url, t) {
    return this.button(id, `Open ${pullName(url)} ↗`, false, t, (_e, cx) => {
      try {
        cx.open_url(url);
      } catch {
        // Not a link the system opens.
      }
    });
  }

  // An agent's own options as a stack of rows, in its order, each with its
  // number and the option as the agent wrote it, on as many lines as it
  // needs; then, numbered after them, the dismiss row ocnus gives the
  // question, in ocnus's words, which answers with them as any row answers
  // with its option; or, for a question ocnus gives none, Something else,
  // which opens the agent.
  rows(space, q, t) {
    const options = ownOptions(q);
    const dismiss = typeof q.dismiss === "string" && q.dismiss !== "";
    return v_flex().gap(6)
      .children(options.map((o, i) => this.row(`ask-${q.id}-${i}`, i + 1, o, t,
        (_e, cx) => this.answer(space, q, o, o, cx))))
      .child(dismiss
        ? this.row(`ask-${q.id}-else`, options.length + 1, q.dismiss, t, (_e, cx) => this.answer(space, q, q.dismiss, q.dismiss, cx))
        : this.row(`ask-${q.id}-else`, options.length + 1, SOMETHING_ELSE, t, (_e, cx) => this.open(space, q, cx)));
  }

  row(id, n, text, t, action) {
    return h_flex().id(id).w_full().min_h(40).px(10).py(8).gap(10).items_start().rounded(8)
      .border_1().border_color(t.border).bg(t.background).cursor_pointer()
      .hover((s) => s.bg(t.hover)).on_click(action)
      .child(div().size(22).flex_none().rounded(6).bg(t.raised).flex().items_center().justify_center()
        .text_size(11.5).text_color(t.muted).child(String(n)))
      .child(div().flex_1().min_w(0).pt(2).whitespace_normal().child(text));
  }

  // What became of a click: the choice beside a spinner while it is sent,
  // then ✓ Sent and the choice once ocnus says the answer was taken.
  status(st, t) {
    if (st.state === "sending") {
      return h_flex().gap(8).items_center().text_size(12.5).text_color(t.muted)
        .child(svg(SPINNER).size(12).flex_none().text_color(t.working).spin(900))
        .child(div().flex_1().min_w(0).whitespace_normal().child(`Sending: ${st.label}`));
    }
    return div().text_size(12.5).text_color(t.done).whitespace_normal().child(`✓ Sent: ${st.label}`);
  }
}

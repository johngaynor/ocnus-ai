// The open Linear cards of the ocnus space that is showing in Herdr,
// under their statuses, with a button on each card that starts it.
//
// Which ocnus space a Herdr space is, and which cards are open, are the
// ocnus command's to say: `ocnus space ls --json` and
// `ocnus task ls <space> --json`. This mod draws what they answer and
// holds no rules about spaces or Linear. A card's button runs
// `ocnus task new <space> <card>`, which opens the card's tab in the
// space with the agent running in it. A card whose agent is stuck or has
// stopped, or whose pull requests have no agent to wake or nothing watching
// them, as `ocnus task log <space> --json` says, has a mark, with what
// that command says in its tooltip. One whose agent waits on subagents it
// runs in the background has none: it is working.
//
// A click on a status opens or closes its group.
//
// While the Dashboard shows, a Herdr space of its own whose folder `ocnus
// space ls --json` gives under the key dashboard, the panel has every space:
// what `ocnus task ls --all --json` lists, each space's part under a line
// with its name, drawn with the code that draws one space, and each card's
// agent from `ocnus task log --all --json`. A space whose cards cannot be
// listed says why in its own part, and the rest show. Start starts a card in
// its own space, with --no-focus, so that Herdr keeps showing the Dashboard,
// and Open shows the card's tab there.
import { View, div, svg } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { exec, spaces, panes, terminals, run, notify, theme, layout, window, checking, appHome } from "herdr";

// How often to see whether another space is showing, or Herdr's tabs in it
// have changed. A change in them is read at once, so an agent's state shows
// within this and a read.
const LOOK_MS = 1000;
const REFRESH_MS = 60000; // how often to read the cards again
const AGENTS_MS = 6000; // how often to read what each card's agent is doing again
const TIMEOUT_MS = 10000;
const LIST_TIMEOUT_MS = 30000; // task ls waits up to 20s on Linear
const START_TIMEOUT_MS = 60000;
const ROW = 30;
const RAIL_CELL = 32;
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/cards";
// Who this mod's runs of ocnus send their Linear requests as, which `ocnus
// linear usage` counts them under (OCNUS_CALLER, see guide/linear-requests.md),
// and dashboard for its read of every space's cards, which the Dashboard
// shows. Herdr's exec takes no environment, so ocnus runs through env, which
// sets it.
const CALLER = "cards";
const DASHBOARD_CALLER = "dashboard";
const ENV = "/usr/bin/env";
const NOT_A_SPACE = "The shown space is not an ocnus space.";
const DASHBOARD = "Dashboard";
const NO_SPACES = "No ocnus spaces yet. Make one with the + in the Ocnus spaces panel.";
const OLD_CLI = "This ocnus cannot list a space's cards. Run: ocnus update";
const CHEVRON = "mods/workspace-chrome/chevron";
const SPINNER = "mods/workspace-chrome/spinner.svg";

// `herdr-app check` draws the mod once, with no space showing, which would
// draw one line of text and none of the rows. It is given the Dashboard to
// draw instead, with three spaces. The first has an open group, a closed
// one, an empty one, a card being started, a card whose tab is open, whose
// agent is waiting on a permission prompt, one whose agent waits on a
// subagent it runs in the background, which has no mark, three whose
// pull requests wait on the human with their tabs closed: one closed without
// merging, one in conflict, and one that nothing is watching, and one whose
// pull request's checks are still running, which has no mark either. The second has
// a card of its own, and the third's cards cannot be listed.
const SAMPLE = {
  dashboard: true,
  parts: [{
    space: "sample",
    folder: "/sample/sample",
    statuses: [
      { name: "Triage", type: "triage", cards: [] },
      { name: "Backlog", type: "backlog", cards: [
        { id: "ABC-1", title: "A card", url: "" },
        { id: "ABC-2", title: "A card being started", url: "" },
      ] },
      { name: "Todo", type: "unstarted", cards: [{ id: "ABC-3", title: "A card in a closed group", url: "" }] },
      { name: "In Progress", type: "started", cards: [
        { id: "ABC-4", title: "A card with its tab open", url: "" },
        { id: "ABC-8", title: "A card whose agent waits on a subagent", url: "" },
      ] },
      { name: "In Review", type: "started", cards: [
        { id: "ABC-5", title: "A card whose pull request was closed", url: "" },
        { id: "ABC-6", title: "A card whose pull request is in conflict", url: "" },
        { id: "ABC-7", title: "A card whose pull requests nothing is watching", url: "" },
        { id: "ABC-9", title: "A card whose checks are running", url: "" },
      ] },
    ],
  }, {
    space: "other",
    folder: "/sample/other",
    statuses: [{ name: "Todo", type: "unstarted", cards: [{ id: "XYZ-1", title: "A card in another space", url: "" }] }],
  }, {
    space: "notes",
    error: "space 'notes' has no Linear team, so there are no cards to list. Set it with: ocnus space team notes <team key>, like: ocnus space team notes ABC",
  }],
};
const SAMPLE_STARTING = "sample/ABC-2";
const SAMPLE_CLOSED = new Set(["sample/Todo"]);
const SAMPLE_TABS = new Map([["/sample/sample", new Map([
  ["ABC-4", { space: { id: "s", active: false }, tab: { id: "t", active: true } }],
  ["ABC-8", { space: { id: "s", active: false }, tab: { id: "t8", active: false } }],
])]]);
const SAMPLE_AGENTS = new Map([
  ["sample/ABC-4", { state: "blocked", kind: "permission", tab: "ABC-4", label: "agent waiting on a permission prompt", for: "1m 10s", seconds: 70, pulls: [] }],
  ["sample/ABC-5", { state: "closed", kind: null, tab: null, label: "acme/api#7 closed without merging, no agent running", for: "3h 10m", seconds: 11400,
    pulls: ["https://github.com/acme/api/pull/7"] }],
  ["sample/ABC-6", { state: "conflict", kind: null, tab: null, label: "acme/api#8, acme/web#3 in conflict, no agent running", for: "1d 02h", seconds: 93600,
    pulls: ["https://github.com/acme/api/pull/8", "https://github.com/acme/web/pull/3"] }],
  ["sample/ABC-7", { state: "unwatched", kind: null, tab: null, label: "nothing watching its pull requests: ocnus's watch not running", for: "40m 05s", seconds: 2405, pulls: [] }],
  ["sample/ABC-8", { state: "delegating", kind: null, tab: "abc-8-a-card", label: "running ocnus-defects", for: "3m 00s", seconds: 180, pulls: [] }],
  ["sample/ABC-9", { state: "checking", kind: null, tab: null, label: "acme/api#9: checks running", for: "4m 30s", seconds: 270,
    pulls: ["https://github.com/acme/api/pull/9"] }],
]);

// Whether what `task log` says about a card's agent marks it: any state
// but delegating, an agent that waits on subagents it runs in the
// background, which is working, retrying, an agent that hit an error, or
// looks hung, that ocnus's watch has a retry of to come, which the watch is
// seeing to, and checking, a pull request whose checks are still running,
// which is no stall.
const stuck = (agent) => Boolean(agent) && agent.state !== "delegating" && agent.state !== "retrying" && agent.state !== "checking";

function find(node, id) {
  if (node?.id === id) return node;
  for (const child of node?.children ?? []) {
    const found = find(child, id);
    if (found) return found;
  }
  return null;
}

// The sidebar's rail goes by its width, as in Herdr's own lists.
const narrow = () => (find(layout(), "sidebar")?.size?.px ?? Infinity) < 160;

function parse(text) {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

// What a failed command said, without the name it starts its errors with.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "");
// An ocnus from before `task ls` answers with its usage line, not JSON.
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
// terminals' status and app. `task log` works out each card's agent from
// these, so a change in them is read at once. A pane's status has no word for
// hc's error, so each terminal's own word, from terminals(), is in it too.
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

// The tabs `task new` has opened in the Herdr spaces of the ocnus space
// in `folder`, by card: it names each one after its card.
function cardTabs(folder) {
  const tabs = new Map();
  for (const space of spaces()) {
    if (space.machine || space.folder !== folder) continue;
    for (const tab of space.tabs) {
      const id = tab.name.toUpperCase();
      // The shown space's tab wins over another space of the same folder.
      if (!tabs.has(id) || space.active) tabs.set(id, { space, tab });
    }
  }
  return tabs;
}

// The parts of what a read got: each space's, on the Dashboard, or the one
// space's. Each is { space, folder, statuses } or { space, error }.
const partsOf = (got) => (got?.parts ? got.parts : got?.statuses ? [got] : []);

// The folders of the spaces whose cards a read got.
const foldersOf = (got) => partsOf(got).filter((p) => p.statuses && p.folder).map((p) => p.folder);

// Which groups are closed: "<space>/<status>", kept between starts.
function loadClosed() {
  try {
    const list = JSON.parse(localStorage.getItem("closed") ?? "[]");
    return new Set(Array.isArray(list) ? list : []);
  } catch {
    return new Set();
  }
}

export default class Cards extends View {
  init(_props, cx) {
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.closed = loadClosed();
    // What the last listing said for each shown folder: { space, folder,
    // statuses } or { error }, or for the Dashboard's, { dashboard, parts },
    // a part for each space. A space shown again draws its last answer while
    // it is read again.
    this.lists = new Map();
    this.key = undefined; // the folder the last listing was read for
    this.readAt = 0;
    this.busy = false;
    this.starting = null; // the card whose `task new` is running, as "<space>/<card>"
    // What `task log` says about each card's agent, for each shown folder:
    // a Map of "<space>/<card ID>" to its agent, for each card that has
    // something to say.
    this.agents = new Map();
    this.agentsSeen = null; // the folder, and what Herdr showed of it, when it was read
    this.agentsAt = 0;
    this.agentsBusy = false;
    this.agentsAgain = false; // read again as soon as the read under way is done
    this.agentsDrawn = null; // the marks the last read drew, to redraw only on a change
    if (checking()) return;
    cx.timer.every(LOOK_MS, (cx) => this.look(cx));
    this.refresh(cx);
  }

  // Runs the ocnus command. With `fallback`, a command that cannot run is
  // tried again as the copy this mod is linked from (Herdr may have been
  // started without the user's PATH). Only the readings ask for that: they
  // only read, and the listing has answered before there is a card to start.
  // A start never does, because its failure may be a timeout with the first
  // run still opening the tab.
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
      const link = await exec("readlink", [`${appHome()}/mods/cards`]);
      const at = link.stdout.trim();
      if (link.code !== 0 || !at.endsWith(LINKED_AT)) throw e;
      this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return viaEnv(this.cmd);
    }
  }

  // Read again when another space is showing, or the cards on hand are a
  // minute old, and read what each card's agent is doing as `lookAgents`
  // says. Nothing is read while nobody can see the window.
  look(cx) {
    if (window()?.visible === false) return;
    if (!this.busy && (shownFolder() !== this.key || Date.now() - this.readAt >= REFRESH_MS)) this.refresh(cx);
    this.lookAgents(cx);
  }

  refresh(cx) {
    if (this.busy) return;
    this.busy = true;
    const folder = shownFolder();
    cx.spawn(async (cx) => {
      cx.notify(); // the refresh button turns while the cards are read
      const got = await this.read(folder);
      this.lists.set(folder, got);
      this.key = folder;
      this.readAt = Date.now();
      this.busy = false;
      cx.notify();
      // The cards may have changed, so what their agents are doing is read
      // again too.
      this.agentsAgain = true;
      this.lookAgents(cx);
    });
  }

  // Read what each card's agent is doing again when Herdr's tabs in the
  // shown space have changed, or on the Dashboard in any space's, when it is
  // 6 seconds old, and after the cards are read. There is nothing to read
  // until the cards are listed.
  lookAgents(cx) {
    if (this.agentsBusy) return;
    const folder = shownFolder();
    const got = this.lists.get(folder);
    if (!got?.statuses && !got?.parts) return;
    const seen = JSON.stringify([folder, herdrSees(foldersOf(got))]);
    if (!this.agentsAgain && seen === this.agentsSeen && Date.now() - this.agentsAt < AGENTS_MS) return;
    this.agentsBusy = true;
    this.agentsAgain = false;
    cx.spawn(async (cx) => {
      const agents = await this.readAgents(got.parts ? null : got.space);
      this.agents.set(folder, agents);
      this.agentsSeen = seen;
      this.agentsAt = Date.now();
      this.agentsBusy = false;
      // A redraw of a mod redraws the whole window, so only when a mark has
      // changed.
      const drawn = JSON.stringify([folder, [...agents].map(([id, a]) => [id, a.label])]);
      if (drawn !== this.agentsDrawn) {
        this.agentsDrawn = drawn;
        cx.notify();
      }
      if (this.agentsAgain) this.lookAgents(cx);
    });
  }

  // What `task log` says about each card's agent in the space, or with
  // null, in every space, for the Dashboard, by "<space>/<card ID>": only the
  // cards that have something to say. When it cannot say, no card is marked,
  // and on the Dashboard, no card of a space it cannot say for.
  async readAgents(space) {
    const agents = new Map();
    try {
      const all = space === null;
      const r = await this.ocnus(all ? ["task", "log", "--all", "--json"] : ["task", "log", space, "--json"], { fallback: true });
      const got = r.code === 0 ? parse(r.stdout) : null;
      const parts = all ? got?.spaces : [{ space, cards: got?.cards }];
      for (const p of Array.isArray(parts) ? parts : []) {
        for (const c of Array.isArray(p?.cards) ? p.cards : []) {
          if (c?.agent && typeof c.card === "string") agents.set(`${p.space}/${c.card.toUpperCase()}`, c.agent);
        }
      }
    } catch {
      // Nothing to mark.
    }
    return agents;
  }

  // The ocnus space whose folder is `folder`, and its open cards, or every
  // space's when `folder` is the Dashboard's.
  async read(folder) {
    if (folder === null) return { space: null };
    try {
      const r = await this.ocnus(["space", "ls", "--json"], { fallback: true });
      const got = r.code === 0 ? parse(r.stdout) : null;
      const listed = got?.spaces;
      if (!Array.isArray(listed)) return { error: r.code === 0 ? OLD_CLI : failure(r, "ocnus space ls") };
      if (got.dashboard?.folder === folder) return await this.readAll(listed);
      const space = listed.find((s) => s.folder === folder);
      if (!space) return { space: null };
      const c = await this.ocnus(["task", "ls", space.name, "--json"], { timeout: LIST_TIMEOUT_MS });
      const list = c.code === 0 ? parse(c.stdout) : null;
      if (Array.isArray(list?.statuses)) return { space: space.name, folder, statuses: list.statuses };
      return { space: space.name, error: c.code === 0 ? OLD_CLI : failure(c, "ocnus task ls") };
    } catch (e) {
      return { error: `Could not run ocnus: ${e?.message ?? e}` };
    }
  }

  // Every space's open cards, for the Dashboard: a part for each space, as
  // `task ls --all --json` lists them, with the space's folder, which its
  // cards' tabs are found by. `listed`: the spaces `space ls` listed.
  async readAll(listed) {
    const c = await this.ocnus(["task", "ls", "--all", "--json"], { timeout: LIST_TIMEOUT_MS });
    const all = c.code === 0 ? parse(c.stdout)?.spaces : null;
    if (!Array.isArray(all)) return { dashboard: true, error: c.code === 0 ? OLD_CLI : failure(c, "ocnus task ls --all") };
    const folders = new Map(listed.map((s) => [s.name, s.folder]));
    const parts = all.map((p) => Array.isArray(p?.statuses)
      ? { space: p.space, folder: folders.get(p.space) ?? null, statuses: p.statuses }
      : { space: p?.space ?? "", error: p?.error || "ocnus task ls failed" });
    return { dashboard: true, parts };
  }

  // Runs `task new` for a card, in its own space, one at a time. On the
  // Dashboard it runs it with --no-focus, which opens the card's tab without
  // Herdr showing it, so that the Dashboard stays.
  start(space, card, cx) {
    if (this.starting) return;
    this.starting = `${space}/${card.id}`;
    const stay = this.lists.get(shownFolder())?.dashboard ? ["--no-focus"] : [];
    cx.notify();
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["task", "new", space, card.id, ...stay], { timeout: START_TIMEOUT_MS });
        if (r.code !== 0) failed = said(r) || "ocnus task new failed";
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      if (failed !== null) notify({ title: `Could not start ${card.id}`, body: failed, level: "error" });
      this.starting = null;
      cx.notify();
    });
  }

  // Shows the card's tab, in its space.
  show(open) {
    if (!open.space.active) run("space.select", { id: open.space.id });
    run("tab.select", { id: open.tab.id });
  }

  // What a click on a card does: show its tab, or start it.
  act(space, card, open, cx) {
    if (open) this.show(open);
    else this.start(space, card, cx);
  }

  toggle(key, cx) {
    if (this.closed.has(key)) this.closed.delete(key);
    else this.closed.add(key);
    localStorage.setItem("closed", JSON.stringify([...this.closed]));
    cx.notify();
  }

  // A status's header row: its name and how many cards it has.
  header(space, s, i, closed, t) {
    const n = (s.cards ?? []).length;
    return h_flex().id(`status-${space}-${i}`).h(26).flex_none().mt(i ? 4 : 0).px(8).gap(7).items_center().rounded(7)
      .text_size(11).text_color(t.dim).cursor_pointer().hover((el) => el.bg(t.hover))
      .on_click((_e, cx) => this.toggle(`${space}/${s.name}`, cx))
      .child(div().flex_1().min_w(0).truncate().child(s.name))
      .child(div().flex_none().child(String(n)))
      .child(svg(`${CHEVRON}-${closed ? "right" : "down"}.svg`).size(11).flex_none());
  }

  // A card: its ID, its title and its button, with a mark before the button
  // when its agent is stuck or has stopped, but not when it waits on
  // subagents it runs in the background, which is working (delegating), nor
  // when ocnus's watch has a retry of its error, or its hang, to come
  // (retrying).
  // `open`: its tab, or null. `starting`: the card being started, if any.
  // `agent`: what `task log` says about its agent, or null.
  row(space, card, open, starting, agent, t) {
    const on = Boolean(open?.space.active && open.tab.active);
    const mine = starting === `${space}/${card.id}`;
    const waiting = Boolean(starting) && !mine && !open; // another card is starting
    const label = open ? "Open" : mine ? "Starting…" : "Start";
    const tip = open ? `Show the tab of ${card.id}` : `Start ${card.id}: open its tab with the agent running`;
    const button = h_flex().id(`card-go-${space}-${card.id}`).h(22).flex_none().px(8).gap(5).items_center().rounded(6)
      .border_1().border_color(t.input).bg(t.raised).text_size(11.5).text_color(t.foreground)
      .when(mine, (el) => el.text_color(t.muted)
        .child(svg(SPINNER).size(10).flex_none().text_color(t.working).spin(900)))
      .when(waiting, (el) => el.opacity(0.45))
      .when(!mine && !waiting, (el) => el.cursor_pointer().tooltip(tip).hover((s) => s.bg(t.hover))
        .on_click((_e, cx) => this.act(space, card, open, cx)))
      .child(label);
    return h_flex().id(`card-${space}-${card.id}`).h(ROW).flex_none().px(8).gap(8).items_center().rounded(8)
      .when(on, (el) => el.bg(t.selected))
      .when(!on, (el) => el.hover((s) => s.bg(t.hover)))
      .child(div().flex_none().text_size(11.5).text_color(t.dim).child(card.id))
      .child(div().id(`card-title-${space}-${card.id}`).flex_1().min_w(0).truncate().tooltip(card.title ?? "")
        .text_color(open ? t.foreground : t.muted).child(card.title ?? ""))
      .when(stuck(agent), (el) => el.child(this.mark(space, card, agent, t)))
      .child(button);
  }

  // What `task log` says a card's agent is doing, when it is stuck or has
  // stopped: a mark, with its words in the tooltip.
  mark(space, card, agent, t) {
    return div().id(`card-agent-${space}-${card.id}`).size(14).flex_none().rounded(4).bg(t.blocked + "26")
      .flex().items_center().justify_center().text_size(10.5).font_bold().text_color(t.blocked)
      .tooltip(agent.label ?? "").child("!");
  }

  // On the sidebar's rail: the card's number, in the colour of the mark when
  // its agent is stuck or has stopped, but not when it waits on subagents
  // it runs in the background (delegating), ocnus's watch has a retry of
  // its error, or its hang, to come (retrying) or its checks still run
  // (checking), with what `task log` says in its
  // tooltip. A click does what its button would.
  compact(space, card, open, starting, agent, t) {
    const on = Boolean(open?.space.active && open.tab.active);
    const mine = starting === `${space}/${card.id}`;
    const said = agent ? `${agent.label ?? ""}\n` : "";
    const tip = `${card.id}: ${card.title ?? ""}\n${said}${open ? "Click to show its tab" : mine ? "Starting…" : "Click to start it"}`;
    return h_flex().flex_none().justify_center().child(
      h_flex().id(`card-${space}-${card.id}`).w(RAIL_CELL).h(26).rounded(6).items_center().justify_center()
        .text_size(11).tooltip(tip)
        .when(on, (el) => el.bg(t.selected))
        .when(!on, (el) => el.hover((s) => s.bg(t.hover)))
        .on_click((_e, cx) => this.act(space, card, open, cx))
        .child(mine
          ? svg(SPINNER).size(11).text_color(t.working).spin(900)
          : div().text_color(stuck(agent) ? t.blocked : open ? t.foreground : t.dim).child(card.id.split("-").pop())));
  }

  // A space's part of the list, into `items`: its statuses, each with its
  // cards, or for a space whose cards could not be listed, why, which is in
  // its part alone. On the Dashboard, `named` puts a line with the space's
  // name above it. The one space shown is drawn with this too.
  part(items, p, named, at, t) {
    const { collapsed, closed, starting, tabs, agents, note } = at;
    if (named) {
      items.push(collapsed
        ? h_flex().flex_none().pt(6).justify_center().child(div().id(`space-${p.space}`).w(RAIL_CELL)
          .text_size(10.5).text_color(t.dim).text_center().tooltip(p.space).child((p.space[0] ?? "?").toUpperCase()))
        : div().flex_none().px(8).pt(items.length ? 12 : 2).pb(4).text_size(11.5).font_medium()
          .text_color(t.muted).truncate().child(p.space));
    }
    if (p.error) {
      // On the rail there is no room for the words: a mark, with them in its tooltip.
      items.push(collapsed
        ? h_flex().flex_none().justify_center().child(div().id(`cards-error-${p.space}`).w(RAIL_CELL).h(26)
          .flex().items_center().justify_center().text_color(t.blocked).tooltip(p.error).child("!"))
        : note(p.error, t.blocked));
      return;
    }
    const open = tabs(p.folder);
    p.statuses.forEach((s, i) => {
      const shut = closed.has(`${p.space}/${s.name}`);
      if (!collapsed) items.push(this.header(p.space, s, i, shut, t));
      if (shut) return;
      for (const card of s.cards ?? []) {
        const tab = open.get(card.id.toUpperCase()) ?? null;
        const agent = agents.get(`${p.space}/${card.id.toUpperCase()}`) ?? null;
        items.push(collapsed
          ? this.compact(p.space, card, tab, starting, agent, t)
          : this.row(p.space, card, tab, starting, agent, t));
      }
    });
  }

  render() {
    const t = theme();
    const collapsed = narrow();
    const sample = checking();
    const folder = sample ? "sample" : shownFolder();
    const got = sample ? SAMPLE : this.lists.get(folder) ?? null;
    const note = (text, color) =>
      div().px(8).py(6).text_size(12).text_color(color).whitespace_normal().child(text);
    const at = {
      collapsed,
      closed: sample ? SAMPLE_CLOSED : this.closed,
      starting: sample ? SAMPLE_STARTING : this.starting,
      // The tabs `task new` opened for the cards of the space in a folder.
      tabs: (f) => (sample ? SAMPLE_TABS.get(f) ?? new Map() : f ? cardTabs(f) : new Map()),
      agents: sample ? SAMPLE_AGENTS : this.agents.get(folder) ?? new Map(),
      note,
    };
    const items = [];
    if (!got) {
      if (!collapsed) items.push(note(folder === null ? NOT_A_SPACE : "Loading…", t.dim));
    } else if (got.error) {
      // On the rail there is no room for the words: a mark, with them in its tooltip.
      items.push(collapsed
        ? h_flex().flex_none().justify_center().child(div().id("cards-error").w(RAIL_CELL).h(26)
          .flex().items_center().justify_center().text_color(t.blocked).tooltip(got.error).child("!"))
        : note(got.error, t.blocked));
    } else if (got.parts) {
      if (got.parts.length === 0 && !collapsed) items.push(note(NO_SPACES, t.dim));
      for (const p of got.parts) this.part(items, p, true, at, t);
    } else if (!got.space) {
      if (!collapsed) items.push(note(NOT_A_SPACE, t.dim));
    } else {
      this.part(items, got, false, at, t);
    }
    const spin = !sample && this.busy;
    return v_flex().size_full().min_h(0).bg(t.chrome).text_size(13)
      .child(h_flex().h(31).flex_none().pl(16).pr(10).gap(6).items_center().justify_between()
        .text_size(11.5).text_color(t.dim)
        .when(collapsed, (el) => el.pl(0).pr(0).justify_center())
        .when(!collapsed, (el) => el.child(div().flex_none().child("Cards"))
          .child(div().flex_1().min_w(0).truncate().text_right().child(got?.dashboard ? DASHBOARD : got?.space ?? "")))
        .child(div().id("cards-refresh").size(26).flex_none().flex().items_center().justify_center()
          .rounded(6).tooltip("Read the cards again")
          .hover((s) => s.bg(t.hover).text_color(t.foreground))
          .on_click((_e, cx) => this.refresh(cx))
          .child(spin
            ? svg("mods/cards/refresh.svg").size(13).spin(900)
            : svg("mods/cards/refresh.svg").size(13))))
      .child(v_flex().id("card-list").flex_1().min_h(0).px(collapsed ? 0 : 8).pb(14)
        .overflow_y_scrollbar().mode("always").children(items));
  }
}

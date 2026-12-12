// The steps of the card whose tab is selected: what each step of its write-up
// did, how long it took, and how long it waited on the human. With no card's
// tab selected, the space's cards that have hand-offs, newest first, with
// where each stands. A click on a card shows its steps, even when its tab is
// closed.
//
// All of that is worked out by `ocnus task log <space> [<card>] --json`.
// This mod draws the views that command returns and holds no rules about
// hand-offs: every label and every length of time arrives as text.
//
// A step is one line. A click on it opens what the step said. When
// `task log` says a card's agent is stuck or has stopped, or that a pull
// request of the card's has no agent to wake or nothing is watching them,
// that shows in place of where the card stands in the list, and on a line
// after its steps, standing out. So does what subagents an agent waits on
// while they run in the background, which does not stand out.
//
// While the Dashboard shows, a Herdr space of its own whose folder `ocnus
// space ls --json` gives under the key dashboard, the list has every space's
// cards, from `ocnus task log --all --json`, each space's under a line with
// its name. A card picked from it keeps its space, whose `task log <space>
// <card> --json` gives its steps.
import { View, div } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { exec, spaces, panes, terminals, theme, layout, window, checking, appHome } from "herdr";

// How often to see whether another card is selected, or Herdr's tabs have
// changed. A change in them is read at once, so an agent's state shows within
// this and a read.
const LOOK_MS = 2000;
const REREAD_MS = 6000; // how often to read what is shown again
const SPACES_MS = 60000; // spaces change rarely
const TIMEOUT_MS = 10000;
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/steps";
// A tab is a card's when it is named as `ocnus task new` names it.
const CARD = /^[A-Za-z][A-Za-z0-9]*-[0-9]+$/;

// `herdr-app check` draws the mod once, with no card selected, which would
// show one line of text and none of the rows. It is given these to draw, all
// of them open, so a mistake in a row fails the check: the Dashboard's list
// of cards, of two spaces and one that could not be read, and a card's
// steps, with the way back from one to the other. Their agents are one
// blocked, one whose pull requests nothing is watching, one that waits on a
// subagent it runs in the background, and one whose pull request is in
// conflict with no agent running.
const SAMPLE_CARDS = {
  spaces: [{
    space: "demo",
    cards: [
      { card: "ABC-4", state: "waiting on the human", waiting: "waiting on the human for 1h 20m", for: "1h 20m",
        agent: { state: "unwatched", kind: null, tab: null, label: "nothing watching its pull requests: herdr-core not running", for: "1h 20m", seconds: 4800, pulls: [] } },
      { card: "ABC-3", state: "waiting on the human", waiting: "waiting on the human for 2m 05s", for: "2m 05s" },
      { card: "ABC-2", state: "build done, then review", waiting: null, for: "12m 30s",
        agent: { state: "blocked", kind: "permission", tab: "abc-2-a-card", label: "agent waiting on a permission prompt", for: "1m 10s", seconds: 70, pulls: [] } },
      { card: "ABC-1", state: "plan done, then breakdown", waiting: null, for: "3d 04h" },
    ],
  }, {
    space: "other",
    cards: [
      { card: "XYZ-2", state: "build done, then review", waiting: null, for: "25m 10s",
        agent: { state: "delegating", kind: null, tab: "xyz-2-a-card", label: "running ocnus-defects", for: "3m 00s", seconds: 180, pulls: [] } },
      { card: "XYZ-1", state: "define done, then plan", waiting: null, for: "5m 10s" },
    ],
  }, {
    space: "notes",
    error: "could not read the hand-offs in the store. It may not be ocnus's store.",
  }],
};
const SAMPLE = {
  run: 1,
  state: "waiting on the human",
  waiting: "waiting on the human for 2m 05s",
  agent: { state: "conflict", kind: null, tab: null, label: "acme/api#7 in conflict, no agent running", for: "2m 05s", seconds: 125,
    pulls: ["https://github.com/acme/api/pull/7"] },
  steps: [
    { run: 1, at: "a", clock: "10:00", kind: "start", label: "started", took: "", short: "" },
    { run: 1, at: "b", clock: "10:00", kind: "step", label: "define done", took: "50s", short: "50s", summary: "A summary.", flags: "A flag." },
    { run: 1, at: "c", clock: "10:09", kind: "wait", label: "answered", took: "waited 7m 04s", short: "7m 04s", answer: "approve" },
    { run: 1, at: "d", clock: "10:17", kind: "step", label: "plan done", took: "7m 24s, includes waiting on the human", short: "7m 24s" },
    { run: 1, at: "e", clock: "10:17", kind: "step", label: "breakdown asked a question", took: "5s", short: "5s", question: "Approve?", waiting: "waiting on the human for 2m 05s" },
  ],
};

// Whether what `task log` says about a card's agent stands out: any state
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

// The Dashboard's folder from what `space ls --json` printed, or null from
// an ocnus that has no Dashboard.
function dashboardOf(text) {
  const folder = parse(text)?.dashboard?.folder;
  return typeof folder === "string" ? folder : null;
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

// What a view draws. Every read counts a card's seconds and an agent's on,
// and only the times drawn from them count.
function drawnOf(view) {
  if (!view) return view;
  if (Array.isArray(view.spaces)) return { ...view, spaces: view.spaces.map((p) => (Array.isArray(p?.cards) ? drawnOf(p) : p)) };
  const agent = (a) => (a ? { ...a, seconds: null } : a);
  if (Array.isArray(view.cards)) return { ...view, cards: view.cards.map(({ seconds, ...c }) => ({ ...c, agent: agent(c.agent) })) };
  return { ...view, agent: agent(view.agent) };
}

// What a failed command said, without the name it starts its errors with.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "");

const OLD_CLI = "This ocnus is too old for the Steps panel. Run: ocnus update";
const DASHBOARD = "Dashboard";
// An ocnus from before --json answers with its usage line, not JSON, and
// one from before the list of cards asks which card.
const failure = (r, what) => {
  const text = said(r);
  return text.startsWith("usage:") || text.startsWith("which card?") ? OLD_CLI : text || `${what} failed`;
};

// What is selected on this computer: the shown space's folder, the card its
// shown tab is for, if it is a card's tab, and which tab that is.
function selected() {
  const space = spaces().find((s) => s.active && !s.machine) ?? null;
  const tab = space?.tabs.find((t) => t.active) ?? null;
  const card = tab && CARD.test(tab.name) ? tab.name.toUpperCase() : null;
  return { folder: space?.folder ?? null, card, tab: `${space?.id ?? ""}\n${tab?.id ?? ""}` };
}

export default class Steps extends View {
  init(_props, cx) {
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.listed = null; // the spaces ocnus listed last
    this.dashboard = null; // the Dashboard's folder, as ocnus listed it last
    this.listedAt = 0;
    this.key = null; // what the view on hand was read for
    this.space = null; // the ocnus space the shown Herdr space is, or null
    this.dash = false; // whether the shown Herdr space is the Dashboard
    // A card chosen from the list, its space, and the tab it was chosen in.
    this.picked = null;
    this.view = null; // a card's steps, or the list of cards, or every space's lists
    this.error = null;
    this.busy = false;
    this.readAt = 0;
    this.seen = null; // what Herdr showed of the space's tabs when it was read
    this.drawn = null; // what the last redraw showed, to redraw only on a change
    this.open = null; // the step whose lines are showing, by its time
    if (checking()) return;
    cx.timer.every(LOOK_MS, (cx) => this.look(cx));
    this.look(cx);
  }

  // Runs the ocnus command. One that cannot run is tried again as the
  // copy this mod is linked from: Herdr may have been started without the
  // user's PATH. Everything this mod runs only reads, so twice is safe.
  async ocnus(args) {
    try {
      return await exec(this.cmd, args, { timeout: TIMEOUT_MS });
    } catch (e) {
      if (this.cmd !== "ocnus") throw e;
      const link = await exec("readlink", [`${appHome()}/mods/steps`]);
      const at = link.stdout.trim();
      if (link.code !== 0 || !at.endsWith(LINKED_AT)) throw e;
      this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return exec(this.cmd, args, { timeout: TIMEOUT_MS });
    }
  }

  // What the panel shows: the card of the selected tab; else the card chosen
  // from the list; else the list. A card chosen from the list is let go as
  // soon as another tab is seen selected, so coming back to that tab shows
  // the list. The panel is drawn again whenever a tab is selected. On the
  // Dashboard, no tab is a card's, and a card chosen from the list keeps its
  // space, which is in what is shown.
  shown() {
    const now = selected();
    const dash = now.folder !== null && now.folder === this.dashboard;
    const tabCard = dash ? null : now.card;
    if (this.picked && (tabCard || this.picked.tab !== now.tab)) this.picked = null;
    const card = tabCard ?? this.picked?.card ?? null;
    const space = tabCard ? null : this.picked?.space ?? null;
    return { folder: now.folder, card, space, picked: Boolean(this.picked), key: `${now.folder ?? ""}\n${space ?? ""}\n${card ?? ""}` };
  }

  // Show a card chosen from the list, with its space, or the list again with
  // null.
  pick(card, space, cx) {
    this.picked = card ? { card, space, tab: selected().tab } : null;
    this.open = null;
    cx.notify();
    this.look(cx);
  }

  // Read again when something else is to be shown, when Herdr's tabs in the
  // space have changed, or when what is on hand is stale. Nothing is read
  // while nobody can see the panel, and a space that is not an ocnus
  // space has nothing to read again.
  look(cx) {
    if (this.busy || window()?.visible === false || narrow()) return;
    const now = this.shown();
    // On the Dashboard, every space's tabs.
    const folders = this.dash && now.folder === this.dashboard ? (this.listed ?? []).map((s) => s.folder) : [now.folder].filter(Boolean);
    const seen = herdrSees(folders);
    const stale = (Boolean(this.space) || this.dash) && (Date.now() - this.readAt >= REREAD_MS || seen !== this.seen);
    if (now.key === this.key && !stale) return;
    this.busy = true;
    cx.spawn(async (cx) => {
      let space = null;
      let dash = false;
      let view = null;
      let error = null;
      try {
        if (!this.listed || Date.now() - this.listedAt > SPACES_MS) {
          const r = await this.ocnus(["space", "ls", "--json"]);
          const list = r.code === 0 ? parse(r.stdout)?.spaces : null;
          if (Array.isArray(list)) {
            this.listed = list;
            this.dashboard = dashboardOf(r.stdout);
            this.listedAt = Date.now();
          } else {
            error = r.code === 0 ? OLD_CLI : failure(r, "ocnus space ls");
          }
        }
        dash = now.folder !== null && now.folder === this.dashboard;
        space = (this.listed ?? []).find((s) => s.folder === now.folder)?.name ?? null;
        if (!error && dash && now.card && now.space) {
          // A card chosen from the Dashboard's list, in its own space.
          const r = await this.ocnus(["task", "log", now.space, now.card, "--json"]);
          const got = r.code === 0 ? parse(r.stdout) : null;
          if (got && Array.isArray(got.steps)) view = got;
          else error = r.code === 0 ? OLD_CLI : failure(r, "ocnus task log");
        } else if (!error && dash) {
          const r = await this.ocnus(["task", "log", "--all", "--json"]);
          const got = r.code === 0 ? parse(r.stdout) : null;
          if (got && Array.isArray(got.spaces)) view = got;
          else error = r.code === 0 ? OLD_CLI : failure(r, "ocnus task log --all");
        } else if (!error && space) {
          const card = now.card ? [now.card] : [];
          const r = await this.ocnus(["task", "log", space, ...card, "--json"]);
          const got = r.code === 0 ? parse(r.stdout) : null;
          if (got && Array.isArray(now.card ? got.steps : got.cards)) view = got;
          else error = r.code === 0 ? OLD_CLI : failure(r, "ocnus task log");
        }
      } catch (e) {
        error = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.key = now.key;
      this.space = space;
      this.dash = dash;
      this.view = view;
      this.error = error;
      this.readAt = Date.now();
      this.seen = seen;
      this.busy = false;
      // A redraw of a mod redraws the whole window, so only when what it
      // shows has changed.
      const drawn = JSON.stringify([now.key, space, dash, drawnOf(view), error]);
      if (drawn !== this.drawn) {
        this.drawn = drawn;
        cx.notify();
      }
      // A card chosen while this was being read is read now, not at the
      // next look.
      if (this.shown().key !== now.key) this.look(cx);
    });
  }

  // One card of the list: its ID and how long it has stood where it is,
  // then where that is. When `task log` says what its agent is doing, that is
  // shown in their place. A card waiting on the human stands out, and so does
  // one whose agent is stuck, but not one whose agent waits on subagents it
  // runs in the background, which is working (delegating), nor one whose
  // error, or hang, ocnus's watch has a retry of to come (retrying), nor one
  // whose checks still run (checking), which is no stall. A click shows its
  // steps. `space`: the card's space, on the Dashboard, or null.
  card(c, i, t, space = null) {
    const agent = c.agent ?? null;
    const out = Boolean(c.waiting || stuck(agent));
    return v_flex().id(space ? `card-${space}-${i}` : `card-${i}`).flex_none().px(8).py(4).gap(1).rounded(8)
      .hover((el) => el.bg(t.hover))
      .on_click((_e, cx) => this.pick(c.card, space, cx))
      .child(h_flex().gap(8).items_center()
        .child(div().flex_1().min_w(0).truncate().text_color(t.foreground).child(c.card ?? ""))
        .child(div().flex_none().text_size(11.5).text_color(out ? t.blocked : t.dim)
          .child((agent ? agent.for : c.for) ?? "")))
      .child(div().text_size(11.5).text_color(out ? t.blocked : t.muted).whitespace_normal()
        .child((agent ? agent.label : c.state) ?? ""));
  }

  // What the card's agent is doing now, when `task log` says: a line after
  // its steps, as `task log` ends a card's log with `now:`. It stands out
  // when the agent is stuck or has stopped, but not when it waits on
  // subagents it runs in the background (delegating), ocnus's watch has a
  // retry of its error, or its hang, to come (retrying) or its checks still
  // run (checking).
  now(agent, t) {
    const out = stuck(agent);
    return h_flex().id("now").flex_none().px(8).py(4).gap(8).items_center()
      .child(div().w(38).flex_none().text_size(11.5).text_color(t.dim).child("now"))
      .child(div().flex_1().min_w(0).whitespace_normal().text_color(out ? t.blocked : t.foreground).child(agent.label ?? ""))
      .child(div().flex_none().text_size(11.5).text_color(out ? t.blocked : t.dim).child(agent.for ?? ""));
  }

  // The way from a card chosen from the list back to the list.
  back(t) {
    return div().id("back").flex_none().px(8).py(4).rounded(8).text_size(11.5).text_color(t.dim)
      .hover((el) => el.bg(t.hover))
      .on_click((_e, cx) => this.pick(null, null, cx))
      .child("‹ All cards");
  }

  // One hand-off, on one line: its clock, its label and the time alone. A
  // click opens the rest of what the view says about it. `s` is a step of the
  // view, and its kind says whether it is a wait.
  row(s, i, t, open) {
    const wait = s.kind === "wait";
    const start = s.kind === "start";
    // An ocnus from before `short` gives the whole of `took` here.
    const short = s.short ?? s.took ?? "";
    const full = s.took && s.took !== short ? s.took : null;
    const lines = [full, s.question, s.answer, s.reason, s.summary, s.flags ? `Flags: ${s.flags}` : null]
      .filter(Boolean);
    const small = (text, color) =>
      div().pl(46).pr(4).text_size(11.5).text_color(color).whitespace_normal().child(text);
    return v_flex().id(`step-${i}`).flex_none().px(8).py(4).gap(2).rounded(8)
      .hover((el) => el.bg(t.hover))
      .on_click((_e, cx) => {
        this.open = this.open === s.at ? null : s.at;
        cx.notify();
      })
      .child(h_flex().gap(8).items_center()
        .child(div().w(38).flex_none().text_size(11.5).text_color(t.dim).child(s.clock ?? ""))
        .child(div().flex_1().min_w(0).truncate()
          .text_color(wait ? t.blocked : start ? t.muted : t.foreground).child(s.label ?? ""))
        .child(div().flex_none().text_size(11.5).text_color(wait ? t.blocked : t.dim).child(short)))
      // A question still waiting shows whether or not the step is open.
      .when(Boolean(s.waiting), (el) => el.child(small(s.waiting, t.blocked)))
      .when(open, (el) => el.children(lines.map((text) => small(text, t.muted))));
  }

  render() {
    const t = theme();
    const now = this.shown();
    if (narrow()) return v_flex().size_full().bg(t.chrome);
    const sample = checking();
    const read = now.key === this.key;
    const view = sample ? SAMPLE : this.view;
    const list = sample ? SAMPLE_CARDS : this.view;
    const note = (text, color) =>
      div().px(8).py(6).text_size(12).text_color(color).whitespace_normal().child(text);
    const items = [];
    // The latest run only: a card written up twice keeps both in its log.
    const steps = (view?.steps ?? []).filter((s) => s.run === view.run);
    const cards = list?.cards ?? [];
    // On the Dashboard, each space's cards under a line with its name, and a
    // space that could not be read with why. A space with no cards is left
    // out, as `task log --all` leaves it out.
    const everySpace = () => {
      const parts = (list?.spaces ?? []).filter((p) => p.error || (p.cards ?? []).length > 0);
      if (parts.length === 0) items.push(note("No hand-offs recorded in any space yet.", t.dim));
      for (const p of parts) {
        items.push(div().flex_none().px(8).pt(items.length ? 12 : 2).pb(2).text_size(11.5).font_medium()
          .text_color(t.muted).truncate().child(p.space ?? ""));
        if (p.error) items.push(note(p.error, t.blocked));
        else p.cards.forEach((c, i) => items.push(this.card(c, i, t, p.space)));
      }
    };
    const rows = () => {
      // Where the card stands, as the view words it.
      if (view.state) items.push(note(view.state, view.waiting ? t.blocked : t.dim));
      steps.forEach((s, i) => items.push(this.row(s, i, t, sample || this.open === s.at)));
      if (view.agent) items.push(this.now(view.agent, t));
    };
    // A card chosen from the list always has the way back, even while it
    // loads or when it could not be read.
    if (sample || now.picked) items.push(this.back(t));
    if (sample) {
      everySpace();
      rows();
    } else if (!read) items.push(note("Loading…", t.dim));
    else if (this.error) items.push(note(this.error, t.blocked));
    else if (this.dash && !now.card) everySpace();
    else if (!this.space && !this.dash) items.push(note("This space is not an ocnus space.", t.dim));
    else if (now.card) {
      if (steps.length === 0) items.push(note(`No hand-offs recorded for ${now.card} yet.`, t.dim));
      else rows();
    } else if (cards.length === 0) items.push(note("No hand-offs recorded in this space yet.", t.dim));
    else cards.forEach((c, i) => items.push(this.card(c, i, t)));
    return v_flex().size_full().min_h(0).bg(t.chrome).text_size(13)
      .child(h_flex().h(31).flex_none().pl(16).pr(14).items_center().justify_between()
        .text_size(11.5).text_color(t.dim)
        .child("Steps")
        .child(div().child(now.card ?? (read ? (this.dash ? DASHBOARD : this.space) : null) ?? "")))
      .child(v_flex().id("step-list").flex_1().min_h(0).px(8).pb(14)
        .overflow_y_scrollbar().mode("always").children(items));
  }
}

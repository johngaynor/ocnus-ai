// The chats of the ocnus space that is showing: Claude chats of the space's
// own, outside the card flow, of three kinds. Its Brainstorm chats are where
// the human thinks out loud and has ideas made into Linear cards, its
// Orchestrate chats say what is stuck in the space and why, and make and
// change cards as a Brainstorm chat does, and its Admin chats have every
// tool and no permission prompts, for work that does not fit the card flow.
// A space always has one or more of each kind, each its own conversation.
// The vibe layout places this mod as the header of its chat place, over a
// block that shows one terminal, Herdr's agent block, whose id is
// brainstorm-chat.
//
// Its header line has three pills, Brainstorm, Orchestrate and Admin, in
// place of its title, each with how many of its chats are open, then a line
// saying what the picked kind may do. Under it is the picked kind's row of
// chats. A click on a pill shows that kind's row, at the chat of that kind
// that showed last. Which pills there are, which one is picked from the answers,
// their counts and the line, and the line on a layout with no block for the
// chat, are worked out in pills.js, which imports nothing, so that the tests
// can run it.
//
// Which terminals are the space's chats of a kind, in the order of their
// tabs, and the name of each, is worked out by `ocnus brainstorm <space>
// --json` for the Brainstorm chats, `ocnus orchestrate <space> --json` for
// the Orchestrate chats and `ocnus admin <space> --json` for the Admin
// chats, which find them in herdr-core, or start one there when none of the
// kind is running, each in a tab of its own in the space: the agent block
// shows only a terminal the app shows in a tab. This mod runs each of them
// for the space that is showing, and draws the picked kind's chats as a row
// of tabs under its header line, each with its name and an ×, then +. A
// chat's name is brainstorm: new, orchestrate: new or admin: new, until it
// has been written to, then its kind, brainstorm:, orchestrate: or admin:,
// and what it is about, which an ask brings, so the header redraws when a name changes. +
// runs the picked kind's command with --new, which starts another chat of
// that kind, × with --close and the chat's ID, which ends that chat for
// good, and a click on a tab, or on a pill, with --show and its chat's ID.
//
// While the Dashboard shows, a Herdr space of its own whose folder `ocnus
// space ls --json` gives under the key dashboard, the place has the
// Dashboard's own chats of every kind, which are no space's, under the same
// three pills: the mod runs `ocnus brainstorm --dashboard`, `ocnus
// orchestrate --dashboard` and `ocnus admin --dashboard` where it runs each
// command for a space, with
// --new, --close and --show too, keeps which chat of each kind shows, and
// which pill is picked, under a key of the Dashboard's own, DASHBOARD, and
// its header names the Dashboard where it names a space, then says what the
// Dashboard's chats are, whichever pill is picked, since its Brainstorm
// chats start no card. Each of those chats runs in a tab of the Dashboard's
// Herdr space, so the block showing one keeps the Dashboard shown.
//
// It keeps each chat's Herdr tab named as the chat is, which Herdr's tab bar
// shows, and Herdr mobile under the space's name, so that the chats are told
// apart from the cards' agents and from each other there too: a tab whose
// name is not its chat's, as when the chat has just taken its topic or
// someone has named the tab by hand, is renamed with tab.rename.
//
// Which chat of each kind shows, and which pill is picked, is the commands'
// answer too, which ocnus keeps for each space, so that they are the same
// after Herdr is quit and opened again, or the machine restarts: the chat
// clicked last; after +, the new chat; once the chat that shows has ended,
// the tab beside it, to its right or else to its left; or else the first.
// The pill picked is the kind of the chat clicked last, which each answer
// says as picked. A click shows its chat, or its pill's row, at once, and an
// answer asked for before it does not undo it: until one asked for after
// it, the mod keeps its own pick, by the same rules. The mod has the agent
// block show the picked kind's chat that shows, with agent.focus, and shows
// the block only while it shows that chat, so that the place never shows a
// card's agent. The header shows the space's line only then too: until the
// block shows the chat it says the chat is opening, and once REREAD_MS has
// passed without it, why. It holds no rule of ocnus's: which terminals are
// the chats, the name of each, which one shows, and which pill is picked, is
// the commands' answer.
//
// On a layout with no brainstorm-chat block, it draws its header alone, with
// a line saying the chat shows on each of the vibe and hive layouts that is
// one of Herdr's layouts, or that this layout has no place for the chat,
// where neither is, as on a machine whose install left both out. It takes the
// names of the layouts from layouts(), and runs none of the commands nor any
// Herdr command.
import { View, div } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { exec, run, spaces, panes, terminals, focused, theme, layout, layouts, window, checking, appHome } from "herdr";
import { KINDS, picked, pills, about, elsewhere } from "./pills.js";

// How often to see whether another space is shown, or a chat has ended,
// and to have the block show the chat. Each Herdr command is run at most once
// in this time, for the same arguments.
const LOOK_MS = 2000;
const REREAD_MS = 6000; // how often to ask for the chats again
const SPACES_MS = 60000; // spaces change rarely
const TIMEOUT_MS = 10000;
// How long + and × may take: + starts a chat, and × gives an idle one 5
// seconds to exit, then starts one when it closed the last.
const ACTION_TIMEOUT_MS = 30000;
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/brainstorm";
// The block that shows the chat.
const CHAT = "brainstorm-chat";
// The height of the row of tabs under the header line, which has the rest of
// the block: 36 of the 80 pixels the vibe layout gives it.
const TABS_PX = 36;
// How wide a tab's name is drawn at most, before it is cut short.
const NAME_PX = 160;
// No color: the border of a tab that is not marked, so that the column's
// background shows through, as it does behind the whole header.
const CLEAR = "#00000000";
// What the header says of the Dashboard's chats, after its name, whichever
// pill is picked: about() in pills.js says a Brainstorm chat starts cards,
// which the Dashboard's never does. A space's line is about(), which says
// what the picked kind may do.
const ABOUT = "Claude · not in the card flow";
const NOT_OURS = "This space is not an ocnus space.";
// What this.space is while the Dashboard shows, which is the key its chats
// go by here and what the header names them by. No space can be called it,
// since a space's name is in lower case.
const DASHBOARD = "Dashboard";
// The argument of `ocnus brainstorm`, `ocnus orchestrate` and `ocnus admin`
// that says whose
// chats to act on: the space's name, or --dashboard for the Dashboard's.
const whose = (space) => (space === DASHBOARD ? "--dashboard" : space);
// The key the chat of a kind that shows in a space is kept under.
const at = (kind, space) => `${kind} ${space}`;
const LOADING = "Loading…";
// What the header says while the block does not show the chat it was given:
// that the chat is opening, and once REREAD_MS has passed so, why. Either no
// pane of Herdr's holds the chat's terminal, or one does and the agent block
// does not show it.
const OPENING = "Opening the chat…";
const NO_TAB = (t) => `Herdr has not put the chat, ${t}, in a tab of this space. To see it: hc attach ${t}`;
const NOT_SHOWN = (t) => `Herdr's agent block does not show the chat, ${t}. To see it: hc attach ${t}`;

// `herdr-app check` draws the mod once, with nothing read. It is given this
// to draw: a space's chats of each kind, two Brainstorm chats, one with a
// topic and one with none yet, an Orchestrate chat with a topic and an
// Admin chat with none yet, the first of each kind showing, and the names
// of Herdr's layouts on a machine with vibe and hive, on one with vibe
// alone, on one with hive alone and on one with neither. checked() draws the header with each pill
// picked in turn, then the Dashboard's, with its Orchestrate pill picked,
// then the header alone, as on a layout with no block for the chat, on each
// of those machines.
const SAMPLE = {
  space: "demo",
  layouts: [["main", "default", "hive", "vibe"], ["main", "default", "vibe"], ["main", "default", "hive"], ["main", "default", "showcase"]],
  chats: {
    brainstorm: [
      { id: "ch1", terminal: "t1", name: "brainstorm: card naming" },
      { id: "ch2", terminal: "t2", name: "brainstorm: new" },
    ],
    orchestrate: [{ id: "ch3", terminal: "t3", name: "orchestrate: what is stuck" }],
    admin: [{ id: "ch4", terminal: "t4", name: "admin: new" }],
  },
};

function find(node, id) {
  if (node?.id === id) return node;
  for (const child of node?.children ?? []) {
    const found = find(child, id);
    if (found) return found;
  }
  return null;
}

function parse(text) {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

// The chats an answer of `ocnus brainstorm`, `orchestrate` or `admin` lists, in
// the order of their tabs, each with its ID, terminal and name, or null when
// it is not such an answer.
function chatsOf(got) {
  const list = got?.chats;
  const has = (v) => typeof v === "string" && v !== "";
  return Array.isArray(list) && list.every((c) => has(c?.id) && has(c?.terminal) && has(c?.name)) ? list : null;
}

// The ID of the chat an answer says shows, or null when it names none.
function showingOf(got) {
  const id = got?.showing;
  return typeof id === "string" && id !== "" ? id : null;
}

// What a failed command said, without the name it starts its errors with,
// on one line.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "").replace(/\s+/g, " ");

const OLD_CLI = "This ocnus is too old for these chats. Run: ocnus update";
// An ocnus from before `brainstorm`, `orchestrate` or `admin` answers with
// its help, not JSON.
const failure = (r, what) => {
  const text = said(r);
  return text.startsWith("set up and maintain") || text.startsWith("usage:") ? OLD_CLI : text || `${what} failed`;
};

// What a run of a kind's command answered: the chats it lists, or null, why
// it failed, or null, the chat it says shows, and the answer itself, whose
// picked says whether its kind's pill is picked.
function answerOf(r, what) {
  const got = r.code === 0 ? parse(r.stdout) : null;
  const chats = chatsOf(got);
  return { chats, error: chats ? null : r.code === 0 ? OLD_CLI : failure(r, what), showing: showingOf(got), got: chats ? got : null };
}

// The folder of the space that is showing on this computer, or null.
function selected() {
  return spaces().find((s) => s.active && !s.machine)?.folder ?? null;
}

// Whether herdr-core runs the terminal, live.
function herdrSees(terminal) {
  return terminals().some((t) => t.address === terminal && (t.state ?? "live") === "live");
}

// The Herdr tab on this computer that the terminal is in: the one its
// herdr.tab label names, as the names mod finds it, or null.
function tabOf(terminal) {
  const id = terminals().find((t) => t.address === terminal)?.labels?.["herdr.tab"];
  if (!id) return null;
  for (const space of spaces()) {
    if (space.machine) continue;
    const tab = space.tabs.find((t) => t.id === id);
    if (tab) return tab;
  }
  return null;
}

export default class Brainstorm extends View {
  init(_props, cx) {
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.listed = null; // the spaces ocnus listed last
    this.dashboard = null; // the Dashboard's folder, as ocnus listed it last
    this.listedAt = 0;
    this.folder = undefined; // the folder the chats on hand were asked for
    this.space = null; // the ocnus space that folder is, DASHBOARD for the Dashboard's, or null
    this.kind = KINDS[0]; // the kind of chat whose pill is picked, whose row shows
    this.lists = Object.fromEntries(KINDS.map((k) => [k, []])); // its chats of each kind, in the order of their tabs, less those closed here
    this.pill = new Map(); // for each space, and the Dashboard, the kind whose pill is picked here
    this.picked = new Map(); // for each kind of each space, and the Dashboard, the ID of the chat of that kind that shows here
    this.closed = new Set(); // the IDs of the chats closed here, never drawn again
    this.chat = null; // the terminal of the chat that shows
    this.seen = new Set(); // the chats' terminals Herdr has listed live
    this.waiting = null; // since when the block has not shown the chat given, or null
    this.errors = Object.fromEntries(KINDS.map((k) => [k, null])); // why each kind has no chats to draw, or null
    this.busy = false; // whether the chats are being asked for
    this.adding = false; // whether + is starting a chat
    this.acting = 0; // how many +, × and clicks on a tab or a pill are running or waiting
    this.turn = Promise.resolve(); // the last of them, which the next waits for
    this.asks = 0; // each ask for the chats, and each click, numbered in turn
    this.acted = 0; // the number of the last + or ×
    this.clicked = 0; // the number of the last click, on a tab, a pill, + or ×
    this.told = 0; // the number of the last click ocnus has answered
    this.readAt = 0;
    this.asked = new Map(); // each Herdr command run, by its arguments, and when
    this.drawn = null; // what the header last drew, to redraw only on a change
    if (checking()) return;
    cx.timer.every(LOOK_MS, (cx) => this.look(cx));
    this.look(cx);
  }

  // The chats of the kind whose pill is picked, which the row of tabs shows.
  get chats() {
    return this.lists[this.kind] ?? [];
  }

  // Every chat of the space, of each kind.
  all() {
    return KINDS.flatMap((k) => this.lists[k]);
  }

  // Whether the chats on hand are the shown space's: an ocnus space's, read
  // for the folder that shows now. The pills, the tabs, + and × act on a
  // click only then, so that a click while another space's chats are being
  // read acts on nothing, never on the space shown before.
  here() {
    return this.space !== null && this.folder === selected();
  }

  // Runs the ocnus command. One that cannot run is tried again as the
  // copy this mod is linked from: Herdr may have been started without the
  // user's PATH. A command that could not run did nothing, and `brainstorm`,
  // `orchestrate` and `admin` start a chat only where none of the kind runs, as
  // herdr-core lets one live terminal hold the chat's name, so running one
  // twice starts no second chat. + and × are never run twice: they act on
  // chats this command listed, so it has run, and one that failed to answer
  // may have done its work.
  async ocnus(args) {
    const action = args.includes("--new") || args.includes("--close");
    const timeout = action ? ACTION_TIMEOUT_MS : TIMEOUT_MS;
    try {
      return await exec(this.cmd, args, { timeout });
    } catch (e) {
      if (this.cmd !== "ocnus" || action) throw e;
      const link = await exec("readlink", [`${appHome()}/mods/brainstorm`]);
      const at = link.stdout.trim();
      if (link.code !== 0 || !at.endsWith(LINKED_AT)) throw e;
      this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return exec(this.cmd, args, { timeout });
    }
  }

  // Run a Herdr command, but not again within LOOK_MS with the same
  // arguments: Herdr redraws the mod at each change of its terminals and focus,
  // before a command it was given has shown.
  ask(command, args) {
    const key = `${command} ${JSON.stringify(args)}`;
    if (Date.now() - (this.asked.get(key) ?? 0) < LOOK_MS) return;
    this.asked.set(key, Date.now());
    try {
      run(command, args);
    } catch {
      // A command Herdr refuses is asked again at the next look.
    }
  }

  // Have the block show the chat that shows, and nothing else. When the agent
  // block shows another terminal, it is given the chat's. The block is shown
  // once it shows the chat, and hidden whenever it does not: while the
  // space's chats are being asked for, once the chat has ended, and in a
  // space with none. Nothing is run on a layout without the block. For the
  // header, it notes since when the block has not shown the chat given: since
  // the chat was given, or since the block came back with the layout. For
  // look(), it notes each of the chats' terminals Herdr lists live.
  //
  // It names each chat's Herdr tab as the chat is, whenever they differ, so
  // the tab takes the chat's topic at the ask that brings it, and a name given
  // by hand is put back: each chat of the space, of any kind, whichever
  // pill is picked. A tab that holds two chats is named after the first, so
  // that the two never rename it in turn: each rename writes the layout
  // every Herdr client shares.
  sync() {
    const block = find(layout(), CHAT);
    if (!block) {
      this.waiting = null;
      return;
    }
    const here = this.folder === selected();
    const named = new Set();
    for (const c of here ? this.all() : []) {
      if (herdrSees(c.terminal)) this.seen.add(c.terminal);
      const tab = tabOf(c.terminal);
      if (!tab || named.has(tab.id)) continue;
      named.add(tab.id);
      if (tab.name !== c.name) this.ask("tab.rename", { id: tab.id, name: c.name });
    }
    const given = here ? this.chat : null;
    let chat = given;
    if (chat && !herdrSees(chat)) chat = null;
    const showing = focused()?.agent ?? null;
    if (chat && showing !== chat) this.ask("agent.focus", { terminal: chat });
    const show = chat !== null && showing === chat;
    if (show && block.hidden) this.ask("layout.show", { id: CHAT });
    else if (!show && !block.hidden) this.ask("layout.hide", { id: CHAT });
    if (show || !given) this.waiting = null;
    else if (this.waiting === null) this.waiting = Date.now();
  }

  // Whether the block shows the chat that shows, of the space that is
  // showing, as sync() has it show the block.
  shows() {
    const chat = this.folder === selected() ? this.chat : null;
    return chat !== null && herdrSees(chat) && focused()?.agent === chat;
  }

  // What the header says of the chat that shows, after the pills: the
  // space's name, then what the picked kind may do, or for the Dashboard's
  // chats, its name, then what they are.
  about() {
    return this.space === DASHBOARD ? `${this.space} · ${ABOUT}` : about(this.space, this.kind);
  }

  // What the header says beside the pills, and whether it says why there is
  // no chat to show. The space's
  // line shows only while the block shows its chat, so never over an empty
  // place. Why the picked kind has no chats is said while its pill is.
  line() {
    if (checking()) return [about(SAMPLE.space, KINDS[0]), false];
    if (!find(layout(), CHAT)) return [elsewhere(layouts()), false];
    if (this.folder !== selected()) return [LOADING, false];
    if (this.errors[this.kind]) return [this.errors[this.kind], true];
    if (!this.space) return [NOT_OURS, false];
    if (!this.chat) return [LOADING, false];
    if (this.shows()) return [this.about(), false];
    if (this.waiting === null || Date.now() - this.waiting < REREAD_MS) return [OPENING, false];
    if (!panes().some((p) => p.terminal === this.chat)) return [NO_TAB(this.chat), true];
    return [NOT_SHOWN(this.chat), true];
  }

  // The pills the header draws, each with its kind, what it says, its count
  // and whether it is picked, for a space and for the Dashboard alike. A
  // space whose chats are not known, as before they are read, on a layout
  // with no block for the chat, or in a space that is not ocnus's, has the
  // pills, with no counts.
  pills() {
    if (checking()) return pills(SAMPLE.chats, KINDS[0]);
    return pills(this.here() ? this.lists : {}, this.kind);
  }

  // What the header draws: what line() says, the pills, and the ID and name
  // of each chat in its row of tabs, while the row is the space's.
  drawing() {
    return [...this.line(), this.pills(), this.here() ? this.chats.map((c) => [c.id, c.name]) : []];
  }

  // Redraw the header when what it draws has changed: its line, as once
  // REREAD_MS has passed without the chat, a pill's count, or a chat's name,
  // as when the chat takes its topic's at an ask, none of which a change of
  // Herdr's redraws it for. A redraw of a mod redraws the whole window, so
  // only then.
  redraw(cx) {
    if (JSON.stringify(this.drawing()) !== this.drawn) cx.notify();
  }

  // Take the chats of a kind of the space an answer listed, less those
  // closed here, and pick the one of that kind that shows: the one the
  // answer says shows, when it is given and listed; or else the one that
  // showed, while it is listed; once it has ended, the tab that was beside
  // it, to its right or else to its left; or else the first tab.
  take(kind, space, chats, showing = null) {
    const before = space === this.space ? this.lists[kind] : [];
    const list = chats.filter((c) => !this.closed.has(c.id));
    const listed = (c) => list.some((l) => l.id === c.id);
    const key = at(kind, space);
    const was = list.some((c) => c.id === showing) ? showing : this.picked.get(key);
    const i = before.findIndex((c) => c.id === was);
    let id = list.some((c) => c.id === was) ? was : null;
    if (id === null && i >= 0) {
      id = (before.slice(i + 1).find(listed) ?? before.slice(0, i).reverse().find(listed))?.id ?? null;
    }
    id ??= list[0]?.id ?? null;
    if (id === null) this.picked.delete(key);
    else this.picked.set(key, id);
    this.lists[kind] = list;
  }

  // Have the block show the chat of the picked kind that shows, or none.
  settle() {
    const id = this.picked.get(at(this.kind, this.space));
    this.show(this.chats.find((c) => c.id === id)?.terminal ?? null);
  }

  // Have the chat in this terminal, or none, be the one the block shows. A
  // chat newly shown is opening, and is focused at once.
  show(terminal) {
    if (terminal !== this.chat) {
      this.waiting = null;
      this.asked.clear();
    }
    this.chat = terminal;
    this.seen = new Set([...this.seen].filter((t) => this.all().some((c) => c.terminal === t)));
  }

  // Number a click, on a tab, a pill, + or ×, so that no answer asked for
  // before it undoes it: + and × change the chats, so an answer asked for
  // before one is not taken, and which chat an answer says shows, and which
  // pill it says is picked, are taken only when nothing was clicked since it
  // was asked for.
  click(action) {
    this.clicked = ++this.asks;
    if (action) this.acted = this.clicked;
    return this.clicked;
  }

  // A click on a pill: its kind's row shows, at once, at the chat of that
  // kind that showed last, and ocnus is told, with --show and that chat, in
  // the background, so that its pill is still the one picked when Herdr is
  // opened again. A kind with no chat to show has its row shown alone.
  choose(kind, cx) {
    const space = this.space;
    if (!this.here() || kind === this.kind || !KINDS.includes(kind)) return;
    const n = this.click(false);
    this.pill.set(space, kind);
    this.kind = kind;
    this.settle();
    this.sync();
    cx.notify();
    const id = this.picked.get(at(kind, space));
    if (!id) {
      this.told = Math.max(this.told, n);
      return;
    }
    cx.spawn(async (cx) => {
      const got = await this.act([kind, whose(space), "--show", id, "--json"], `ocnus ${kind} --show`);
      this.done(cx, n, kind, space, got, this.lists[kind]);
    });
  }

  // A click on a tab: its chat shows, at once, and ocnus is told, with
  // --show, in the background, so that it is still the one that shows when
  // Herdr is opened again.
  pick(id, cx) {
    const space = this.space;
    const kind = this.kind;
    if (!this.here() || !this.chats.some((c) => c.id === id)) return;
    const n = this.click(false);
    this.picked.set(at(kind, space), id);
    this.take(kind, space, this.chats);
    this.settle();
    this.sync();
    cx.notify();
    cx.spawn(async (cx) => {
      const got = await this.act([kind, whose(space), "--show", id, "--json"], `ocnus ${kind} --show`);
      this.done(cx, n, kind, space, got, this.lists[kind]);
    });
  }

  // +: start another chat of the picked kind, which ocnus says shows once it
  // is listed. A click while one is starting does nothing.
  add(cx) {
    const space = this.space;
    const kind = this.kind;
    if (!this.here() || this.adding) return;
    const before = this.chats;
    this.adding = true;
    const n = this.click(true);
    cx.notify();
    cx.spawn(async (cx) => {
      const got = await this.act([kind, whose(space), "--new", "--json"], `ocnus ${kind} --new`);
      this.adding = false;
      this.done(cx, n, kind, space, got, before);
    });
  }

  // ×: end the space's chat of the picked kind with this ID, for good. Its
  // tab is not drawn again, and when it is the chat that shows, the tab
  // beside it shows, at once. A chat that does not end is drawn again, and
  // why is said.
  close(id, cx) {
    const space = this.space;
    const kind = this.kind;
    if (!this.here()) return;
    const before = this.chats;
    const n = this.click(true);
    this.closed.add(id);
    this.take(kind, space, before);
    this.settle();
    this.sync();
    cx.notify();
    cx.spawn(async (cx) => {
      const got = await this.act([kind, whose(space), "--close", id, "--json"], `ocnus ${kind} --close`);
      if (!got.chats) this.closed.delete(id);
      this.done(cx, n, kind, space, got, before);
    });
  }

  // Run +, × or a click's --show once the one clicked before it has answered,
  // so that ocnus has them in the order they were clicked, and read its
  // answer: the chats it lists and the one that shows, or why it failed.
  async act(args, what) {
    this.acting += 1;
    const before = this.turn;
    let next;
    this.turn = new Promise((resolve) => (next = resolve));
    try {
      await before;
      return answerOf(await this.ocnus(args), what);
    } catch (e) {
      return { chats: null, error: `Could not run ocnus: ${e?.message ?? e}`, showing: null, got: null };
    } finally {
      this.acting -= 1;
      next();
    }
  }

  // Take what +, × or a click's --show answered for its kind, unless a + or
  // × was clicked since, or another space shows now, and which chat it says
  // shows only when nothing was clicked since. When it failed, the chats are
  // as they were before the click, less those closed, and the header says
  // why, while that kind's pill is picked, until the chats are asked for
  // again.
  done(cx, n, kind, space, got, before) {
    this.told = Math.max(this.told, n);
    if (n >= this.acted && space === this.space) {
      this.take(kind, space, got.chats ?? before, n === this.clicked ? got.showing : null);
      this.readAt = Date.now();
      this.errors[kind] = got.error;
      this.settle();
    }
    this.sync();
    cx.notify();
  }

  // Ask for the chats of each kind of the space that is showing, when
  // another space is shown, every REREAD_MS after, and at once when Herdr no
  // longer lists one of them as live, so that a chat that has ended is no
  // longer drawn, and one is started again once none of its kind is left.
  // While the Dashboard shows, they are the Dashboard's own chats, of each
  // kind: the shown folder is the one ocnus listed under dashboard. Nothing
  // is run on a layout without the block, until ocnus has answered each
  // click, or while nobody can see the window. An answer asked for before a
  // + or × is not taken: it would draw a closed chat again, or leave out a
  // new one. Nor is which chat one asked for before a click says shows, nor
  // which pill it says is picked: it would undo the click.
  look(cx) {
    if (!find(layout(), CHAT)) return;
    this.sync();
    this.redraw(cx);
    if (this.busy || this.acting > 0 || this.told < this.clicked || window()?.visible === false) return;
    const folder = selected();
    const gone = this.all().some((c) => this.seen.has(c.terminal) && !herdrSees(c.terminal));
    const errors = KINDS.some((k) => this.errors[k] !== null);
    const stale = (Boolean(this.space) || errors) && (Date.now() - this.readAt >= REREAD_MS || gone);
    if (folder === this.folder && !stale) return;
    this.busy = true;
    const n = ++this.asks;
    cx.spawn(async (cx) => {
      let space = null;
      let error = null;
      const answers = {};
      try {
        if (!this.listed || Date.now() - this.listedAt > SPACES_MS) {
          const r = await this.ocnus(["space", "ls", "--json"]);
          const got = r.code === 0 ? parse(r.stdout) : null;
          const list = got?.spaces;
          if (Array.isArray(list)) {
            this.listed = list;
            this.dashboard = typeof got.dashboard?.folder === "string" ? got.dashboard.folder : null;
            this.listedAt = Date.now();
          } else {
            error = r.code === 0 ? OLD_CLI : failure(r, "ocnus space ls");
          }
        }
        space = folder !== null && folder === this.dashboard
          ? DASHBOARD
          : (this.listed ?? []).find((s) => s.folder === folder)?.name ?? null;
        for (const kind of !error && space ? KINDS : []) {
          answers[kind] = answerOf(await this.ocnus([kind, whose(space), "--json"]), `ocnus ${kind}`);
        }
      } catch (e) {
        error = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.busy = false;
      if (n < this.acted) return;
      for (const kind of KINDS) {
        const got = answers[kind];
        if (got?.chats) this.take(kind, space, got.chats, n > this.clicked ? got.showing : null);
        else this.lists[kind] = [];
        this.errors[kind] = error ?? got?.error ?? null;
      }
      // The pill picked: the space's own here, or the Dashboard's, which an
      // answer asked for after the last click moves to the kind it says is
      // picked.
      const now = this.pill.get(space) ?? null;
      const pill = !space ? KINDS[0] : n > this.clicked
        ? picked(Object.fromEntries(KINDS.map((k) => [k, answers[k]?.got])), now)
        : now ?? KINDS[0];
      if (space) this.pill.set(space, pill);
      this.folder = folder;
      this.space = space;
      this.kind = pill;
      this.readAt = Date.now();
      this.settle();
      this.sync();
      this.redraw(cx);
      // A space shown while this was being asked for is asked for now, not
      // at the next look.
      if (selected() !== folder) this.look(cx);
    });
  }

  // The pills: one for each kind, with what it says and how many of its
  // chats are open, the one picked filled as the design has it, each a click
  // that shows its kind's row.
  pillRow(t, shown) {
    const pill = (p) => h_flex().id(`brainstorm-pill-${p.kind}`).flex_none().items_center().gap(6).px(12).py(3)
      .rounded_full().border_1().border_color(p.on ? t.foreground : t.border)
      .when(p.on, (el) => el.bg(t.foreground))
      .text_size(12.5).font_semibold().text_color(p.on ? t.background : t.muted)
      .cursor_pointer().on_click((_e, cx) => this.choose(p.kind, cx))
      .child(p.label)
      .when(p.count !== null, (el) => el.child(div().font_medium().opacity(0.6).child(String(p.count))));
    return h_flex().id("brainstorm-pills").flex_none().gap(6).items_center().children(shown.map(pill));
  }

  // The row of tabs under the header line: one for each chat, with its name,
  // cut short, and an ×, the one that shows marked as the opened agent's
  // Conversation tab is, in a strip that scrolls across, then +, after the
  // strip so that it stays in view.
  tabs(t, chats, on, adds) {
    const tab = (c) => h_flex().id(`brainstorm-tab-${c.id}`).flex_none().h_full().gap(6).items_center()
      .text_size(12.5).font_medium().text_color(c.id === on ? t.foreground : t.muted)
      .border_b(2).border_color(c.id === on ? t.foreground : CLEAR)
      .cursor_pointer().on_click((_e, cx) => this.pick(c.id, cx))
      .child(div().max_w(NAME_PX).truncate().child(c.name))
      .child(div().id(`brainstorm-close-${c.id}`).flex_none().px(2).text_color(t.dim).cursor_pointer()
        .hover((s) => s.text_color(t.foreground))
        .on_click((_e, cx) => {
          cx.stop_propagation();
          this.close(c.id, cx);
        })
        .child("×"));
    return h_flex().flex_none().h(TABS_PX).min_w(0).pl(20).pr(16).gap(12).items_center()
      .child(h_flex().id("brainstorm-tabs").flex_1().min_w(0).h_full().gap(18).items_center()
        .overflow_x_scroll().children(chats.map(tab)))
      .when(adds, (el) => el.child(div().id("brainstorm-new").flex_none().px(6).text_size(16)
        .text_color(this.adding ? t.dim : t.muted).cursor_pointer().hover((s) => s.text_color(t.foreground))
        .on_click((_e, cx) => this.add(cx)).child("+")));
  }

  // The header line, its pills, then the line, in the color that says
  // whether it says why there is no chat.
  header(t, line, why, shown) {
    const color = why ? t.blocked : t.dim;
    // No background of its own: the column's shows through, as in the design.
    return v_flex().size_full().min_w(0).border_b(1).border_color(t.border)
      .child(h_flex().flex_1().min_h(0).min_w(0).pl(20).pr(16).gap(10).items_center()
        .child(this.pillRow(t, shown))
        .child(div().flex_1().min_w(0).truncate().text_size(12).text_color(color).child(line)));
  }

  // What `herdr-app check` draws: the header with each pill picked in turn,
  // over that kind's row of chats, from SAMPLE, then the Dashboard's, with
  // its Orchestrate pill picked and its own line, then the header alone, as
  // on a layout with no block for the chat, with its pills and no counts, on
  // each machine of SAMPLE's layouts, with vibe and hive, with each alone and
  // with neither, so that each face is in the spec and a mistake in any fails
  // the check.
  checked(t) {
    const face = (line, kind) => this.header(t, line, false, pills(SAMPLE.chats, kind))
      .child(this.tabs(t, SAMPLE.chats[kind], SAMPLE.chats[kind][0].id, true));
    return v_flex().size_full().min_w(0)
      .children(KINDS.map((kind) => face(about(SAMPLE.space, kind), kind)))
      .child(face(`${DASHBOARD} · ${ABOUT}`, "orchestrate"))
      .children(SAMPLE.layouts.map((names) => this.header(t, elsewhere(names), false, pills({}, KINDS[0]))));
  }

  // The header: the pills, then the space, or the Dashboard, and what the
  // picked kind may do, or why there is no chat to show, and
  // under it the row of the picked kind's chats. Herdr redraws it at each
  // change of its spaces, terminals and focus, so the block follows the chat
  // at once. On a layout with no block for the chat, it is the header line
  // alone.
  render() {
    const t = theme();
    if (checking()) return this.checked(t);
    this.sync();
    const drawing = this.drawing();
    const [line, why, shown] = drawing;
    this.drawn = JSON.stringify(drawing);
    const block = this.header(t, line, why, shown);
    if (!find(layout(), CHAT)) return block;
    const here = this.here();
    return block.child(this.tabs(t, here ? this.chats : [], this.picked.get(at(this.kind, this.space)), here));
  }
}

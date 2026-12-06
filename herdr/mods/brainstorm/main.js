// The Brainstorm chats of the ocnus space that is showing: Claude chats of
// the space's own, outside the card flow, where the human thinks out loud and
// has ideas made into Linear cards. A space has one or more, each its own
// conversation. The vibe layout places this mod as the header of its
// Brainstorm place, over a block that shows one terminal, Herdr's agent
// block, whose id is brainstorm-chat.
//
// Which terminals are the space's chats, in the order of their tabs, and the
// name of each, is worked out by `ocnus brainstorm <space> --json`, which
// finds them in herdr-core, or starts one there when none is running, each in
// a tab of its own in the space: the agent block shows only a terminal the
// app shows in a tab. This mod runs it for the space that is showing, and
// draws the chats as a row of tabs under its header line, each with its name
// and an ×, then +. A chat's name is brainstorm: new until it has been
// written to, then brainstorm: and what it is about, which an ask brings, so
// the header redraws when a name changes. + runs it with --new, which starts
// another chat, × with --close and the chat's ID, which ends that chat for
// good, and a click on a tab with --show and its chat's ID.
//
// While the Dashboard shows, a Herdr space of its own whose folder `ocnus
// space ls --json` gives under the key dashboard, the place has the
// Dashboard's own chats, which are no space's: the mod runs `ocnus
// brainstorm --dashboard` where it runs `ocnus brainstorm <space>`, with
// --new, --close and --show too, keeps which chat shows under a key of the
// Dashboard's own, DASHBOARD, and its header names the Dashboard where it
// names a space. Each of those chats runs in a tab of the Dashboard's Herdr
// space, so the block showing one keeps the Dashboard shown.
//
// It keeps each chat's Herdr tab named as the chat is, which Herdr's tab bar
// shows, and Herdr mobile under the space's name, so that the chats are told
// apart from the cards' agents there too: a tab whose name is not its chat's,
// as when the chat has just taken its topic or someone has named the tab by
// hand, is renamed with tab.rename.
//
// Which chat shows is the command's answer too, which ocnus keeps for each
// space, so that it is the same after Herdr is quit and opened again, or the
// machine restarts: the chat clicked last; after +, the new chat; once the
// chat that shows has ended, the tab beside it, to its right or else to its
// left; or else the first. A click shows its chat at once, and an answer
// asked for before it does not undo it: until one asked for after it, the
// mod keeps its own pick, by the same rules. The mod has the agent block
// show that chat, with agent.focus, and shows the block only while it shows
// that chat, so that the place never shows a card's agent. The header shows
// the space's line only then too: until the block shows the chat it says the
// chat is opening, and once REREAD_MS has passed without it, why. It holds no
// rule of ocnus's: which terminals are the chats, the name of each, and
// which one shows, is the command's answer.
//
// On a layout with no brainstorm-chat block, it draws its header alone, with
// a line saying the chat shows on the vibe layout, and runs neither the
// command nor any Herdr command.
import { View, div } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { exec, run, spaces, panes, terminals, focused, theme, layout, window, checking, appHome } from "herdr";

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
// What the header says of a space's chat, after the space's name.
const ABOUT = "Claude · not in the card flow";
const NOT_OURS = "This space is not an ocnus space.";
// What this.space is while the Dashboard shows, which is the key its chats
// go by here and what the header names them by. No space can be called it,
// since a space's name is in lower case.
const DASHBOARD = "Dashboard";
// The argument of `ocnus brainstorm` that says whose chats to act on: the
// space's name, or --dashboard for the Dashboard's.
const whose = (space) => (space === DASHBOARD ? "--dashboard" : space);
const ELSEWHERE = "The chat shows on the vibe layout.";
const LOADING = "Loading…";
// What the header says while the block does not show the chat it was given:
// that the chat is opening, and once REREAD_MS has passed so, why. Either no
// pane of Herdr's holds the chat's terminal, or one does and the agent block
// does not show it.
const OPENING = "Opening the chat…";
const NO_TAB = (t) => `Herdr has not put the chat, ${t}, in a tab of this space. To see it: hc attach ${t}`;
const NOT_SHOWN = (t) => `Herdr's agent block does not show the chat, ${t}. To see it: hc attach ${t}`;

// `herdr-app check` draws the mod once, with nothing read. It is given this,
// a space's two chats, one with a topic and one with none yet, to draw, the
// first showing.
const SAMPLE = {
  space: "demo",
  chats: [
    { id: "ch1", terminal: "t1", name: "brainstorm: card naming" },
    { id: "ch2", terminal: "t2", name: "brainstorm: new" },
  ],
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

// The chats an answer of `ocnus brainstorm` lists, in the order of their
// tabs, each with its ID, terminal and name, or null when it is not such an
// answer.
function chatsOf(got) {
  const list = got?.chats;
  const has = (v) => typeof v === "string" && v !== "";
  return Array.isArray(list) && list.every((c) => has(c?.id) && has(c?.terminal) && has(c?.name)) ? list : null;
}

// The ID of the chat an answer of `ocnus brainstorm` says shows, or null when
// it names none.
function showingOf(got) {
  const id = got?.showing;
  return typeof id === "string" && id !== "" ? id : null;
}

// What a failed command said, without the name it starts its errors with,
// on one line.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "").replace(/\s+/g, " ");

const OLD_CLI = "This ocnus is too old for the Brainstorm chat. Run: ocnus update";
// An ocnus from before `brainstorm` answers with its help, not JSON.
const failure = (r, what) => {
  const text = said(r);
  return text.startsWith("set up and maintain") || text.startsWith("usage:") ? OLD_CLI : text || `${what} failed`;
};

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
    this.chats = []; // its chats, in the order of their tabs, less those closed here
    this.picked = new Map(); // for each space, and the Dashboard, the ID of the chat that shows here
    this.closed = new Set(); // the IDs of the chats closed here, never drawn again
    this.chat = null; // the terminal of the chat that shows
    this.seen = new Set(); // the chats' terminals Herdr has listed live
    this.waiting = null; // since when the block has not shown the chat given, or null
    this.error = null;
    this.busy = false; // whether the chats are being asked for
    this.adding = false; // whether + is starting a chat
    this.acting = 0; // how many +, × and clicks on a tab are running or waiting
    this.turn = Promise.resolve(); // the last of them, which the next waits for
    this.asks = 0; // each ask for the chats, and each click, numbered in turn
    this.acted = 0; // the number of the last + or ×
    this.clicked = 0; // the number of the last click, on a tab, + or ×
    this.told = 0; // the number of the last click ocnus has answered
    this.readAt = 0;
    this.asked = new Map(); // each Herdr command run, by its arguments, and when
    this.drawn = null; // what the header last drew, to redraw only on a change
    if (checking()) return;
    cx.timer.every(LOOK_MS, (cx) => this.look(cx));
    this.look(cx);
  }

  // Runs the ocnus command. One that cannot run is tried again as the
  // copy this mod is linked from: Herdr may have been started without the
  // user's PATH. A command that could not run did nothing, and `brainstorm`
  // starts a chat only where none runs, as herdr-core lets one live terminal
  // hold the chat's name, so running it twice starts no second chat. + and ×
  // are never run twice: they act on chats this command listed, so it has
  // run, and one that failed to answer may have done its work.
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
  // by hand is put back. A tab that holds two chats is named after the first,
  // so that the two never rename it in turn: each rename writes the layout
  // every Herdr client shares.
  sync() {
    const block = find(layout(), CHAT);
    if (!block) {
      this.waiting = null;
      return;
    }
    const here = this.folder === selected();
    const named = new Set();
    for (const c of here ? this.chats : []) {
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

  // What the header says after "Brainstorm", and whether it says why there is
  // no chat to show. The space's line shows only while the block shows its
  // chat, so never over an empty place.
  line() {
    if (checking()) return [`${SAMPLE.space} · ${ABOUT}`, false];
    if (!find(layout(), CHAT)) return [ELSEWHERE, false];
    if (this.folder !== selected()) return [LOADING, false];
    if (this.error) return [this.error, true];
    if (!this.space) return [NOT_OURS, false];
    if (!this.chat) return [LOADING, false];
    if (this.shows()) return [`${this.space} · ${ABOUT}`, false];
    if (this.waiting === null || Date.now() - this.waiting < REREAD_MS) return [OPENING, false];
    if (!panes().some((p) => p.terminal === this.chat)) return [NO_TAB(this.chat), true];
    return [NOT_SHOWN(this.chat), true];
  }

  // What the header draws: what line() says, and the ID and name of each chat
  // in its row of tabs, while the row is the space's.
  drawing() {
    const here = this.space !== null && this.folder === selected();
    return [...this.line(), here ? this.chats.map((c) => [c.id, c.name]) : []];
  }

  // Redraw the header when what it draws has changed: its line, as once
  // REREAD_MS has passed without the chat, or a chat's name, as when the chat
  // takes its topic's at an ask, neither of which a change of Herdr's
  // redraws it for. A redraw of a mod redraws the whole window, so only then.
  redraw(cx) {
    if (JSON.stringify(this.drawing()) !== this.drawn) cx.notify();
  }

  // Take the chats of the space an answer listed, less those closed here,
  // and pick the one that shows: the one the answer says shows, when it is
  // given and listed; or else the one that showed, while it is listed; once
  // it has ended, the tab that was beside it, to its right or else to its
  // left; or else the first tab.
  take(space, chats, showing = null) {
    const before = space === this.space ? this.chats : [];
    const list = chats.filter((c) => !this.closed.has(c.id));
    const listed = (c) => list.some((l) => l.id === c.id);
    const was = list.some((c) => c.id === showing) ? showing : this.picked.get(space);
    const at = before.findIndex((c) => c.id === was);
    let id = list.some((c) => c.id === was) ? was : null;
    if (id === null && at >= 0) {
      id = (before.slice(at + 1).find(listed) ?? before.slice(0, at).reverse().find(listed))?.id ?? null;
    }
    id ??= list[0]?.id ?? null;
    if (id === null) this.picked.delete(space);
    else this.picked.set(space, id);
    this.chats = list;
    this.show(list.find((c) => c.id === id)?.terminal ?? null);
  }

  // No chats to draw, as when the command failed, or the space is not
  // ocnus's. Which chat showed is kept, for when they are listed again.
  drop() {
    this.chats = [];
    this.show(null);
  }

  // Have the chat in this terminal, or none, be the one the block shows. A
  // chat newly shown is opening, and is focused at once.
  show(terminal) {
    if (terminal !== this.chat) {
      this.waiting = null;
      this.asked.clear();
    }
    this.chat = terminal;
    this.seen = new Set([...this.seen].filter((t) => this.chats.some((c) => c.terminal === t)));
  }

  // Number a click, on a tab, + or ×, so that no answer asked for before it
  // undoes it: + and × change the chats, so an answer asked for before one
  // is not taken, and which chat an answer says shows is taken only when
  // nothing was clicked since it was asked for.
  click(action) {
    this.clicked = ++this.asks;
    if (action) this.acted = this.clicked;
    return this.clicked;
  }

  // A click on a tab: its chat shows, at once, and ocnus is told, with
  // --show, in the background, so that it is still the one that shows when
  // Herdr is opened again.
  pick(id, cx) {
    const space = this.space;
    if (!space || !this.chats.some((c) => c.id === id)) return;
    const n = this.click(false);
    this.picked.set(space, id);
    this.take(space, this.chats);
    this.sync();
    cx.notify();
    cx.spawn(async (cx) => {
      const [chats, error, showing] = await this.act(["brainstorm", whose(space), "--show", id, "--json"], "ocnus brainstorm --show");
      this.done(cx, n, space, chats, error, this.chats, showing);
    });
  }

  // +: start another chat of the space, which ocnus says shows once it is
  // listed. A click while one is starting does nothing.
  add(cx) {
    const space = this.space;
    if (!space || this.adding) return;
    const before = this.chats;
    this.adding = true;
    const n = this.click(true);
    cx.notify();
    cx.spawn(async (cx) => {
      const [chats, error, showing] = await this.act(["brainstorm", whose(space), "--new", "--json"], "ocnus brainstorm --new");
      this.adding = false;
      this.done(cx, n, space, chats, error, before, showing);
    });
  }

  // ×: end the space's chat with this ID, for good. Its tab is not drawn
  // again, and when it is the chat that shows, the tab beside it shows, at
  // once. A chat that does not end is drawn again, and why is said.
  close(id, cx) {
    const space = this.space;
    if (!space) return;
    const before = this.chats;
    const n = this.click(true);
    this.closed.add(id);
    this.take(space, before);
    this.sync();
    cx.notify();
    cx.spawn(async (cx) => {
      const [chats, error, showing] = await this.act(["brainstorm", whose(space), "--close", id, "--json"], "ocnus brainstorm --close");
      if (!chats) this.closed.delete(id);
      this.done(cx, n, space, chats, error, before, showing);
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
      const r = await this.ocnus(args);
      const got = r.code === 0 ? parse(r.stdout) : null;
      const chats = chatsOf(got);
      return [chats, chats ? null : r.code === 0 ? OLD_CLI : failure(r, what), showingOf(got)];
    } catch (e) {
      return [null, `Could not run ocnus: ${e?.message ?? e}`, null];
    } finally {
      this.acting -= 1;
      next();
    }
  }

  // Take what +, × or a click's --show answered, unless a + or × was clicked
  // since, or another space shows now, and which chat it says shows only
  // when nothing was clicked since. When it failed, the chats are as they
  // were before the click, less those closed, and the header says why, until
  // the chats are asked for again.
  done(cx, n, space, chats, error, before, showing) {
    this.told = Math.max(this.told, n);
    if (n >= this.acted && space === this.space) {
      this.take(space, chats ?? before, n === this.clicked ? showing : null);
      this.readAt = Date.now();
      this.error = error;
    }
    this.sync();
    cx.notify();
  }

  // Ask for the chats of the space that is showing, when another space is
  // shown, every REREAD_MS after, and at once when Herdr no longer lists one
  // of them as live, so that a chat that has ended is no longer drawn, and
  // one is started again once none is left. While the Dashboard shows, they
  // are the Dashboard's own: the shown folder is the one ocnus listed under
  // dashboard. Nothing is run on a layout without the block, until ocnus has
  // answered each click, or while nobody can see the window. An answer asked
  // for before a + or × is not taken: it would draw a closed chat again, or
  // leave out a new one. Nor is which chat one asked for before a click says
  // shows: it would undo the click.
  look(cx) {
    if (!find(layout(), CHAT)) return;
    this.sync();
    this.redraw(cx);
    if (this.busy || this.acting > 0 || this.told < this.clicked || window()?.visible === false) return;
    const folder = selected();
    const gone = this.chats.some((c) => this.seen.has(c.terminal) && !herdrSees(c.terminal));
    const stale = (Boolean(this.space) || this.error !== null) && (Date.now() - this.readAt >= REREAD_MS || gone);
    if (folder === this.folder && !stale) return;
    this.busy = true;
    const n = ++this.asks;
    cx.spawn(async (cx) => {
      let space = null;
      let chats = null;
      let showing = null;
      let error = null;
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
        if (!error && space) {
          const r = await this.ocnus(["brainstorm", whose(space), "--json"]);
          const got = r.code === 0 ? parse(r.stdout) : null;
          chats = chatsOf(got);
          showing = showingOf(got);
          if (!chats) error = r.code === 0 ? OLD_CLI : failure(r, "ocnus brainstorm");
        }
      } catch (e) {
        error = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.busy = false;
      if (n < this.acted) return;
      if (chats) this.take(space, chats, n > this.clicked ? showing : null);
      else this.drop();
      this.folder = folder;
      this.space = space;
      this.error = error;
      this.readAt = Date.now();
      this.sync();
      this.redraw(cx);
      // A space shown while this was being asked for is asked for now, not
      // at the next look.
      if (selected() !== folder) this.look(cx);
    });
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

  // The header: "Brainstorm", then the space and what its chat is, or why
  // there is no chat to show, and under it the row of the space's chats.
  // Herdr redraws it at each change of its spaces, terminals and focus, so
  // the block follows the chat at once. On a layout with no block for the
  // chat, it is the header line alone.
  render() {
    const t = theme();
    if (!checking()) this.sync();
    const drawing = this.drawing();
    const [line, why] = drawing;
    this.drawn = JSON.stringify(drawing);
    const color = why ? t.blocked : t.dim;
    // No background of its own: the column's shows through, as in the design.
    const block = v_flex().size_full().min_w(0).border_b(1).border_color(t.border)
      .child(h_flex().flex_1().min_h(0).min_w(0).pl(20).pr(16).gap(10).items_center()
        .child(div().flex_none().text_size(14).font_semibold().text_color(t.foreground).child("Brainstorm"))
        .child(div().flex_1().min_w(0).truncate().text_size(12).text_color(color).child(line)));
    if (checking()) return block.child(this.tabs(t, SAMPLE.chats, SAMPLE.chats[0].id, true));
    if (!find(layout(), CHAT)) return block;
    const here = this.folder === selected() && this.space !== null;
    return block.child(this.tabs(t, here ? this.chats : [], this.picked.get(this.space), here));
  }
}

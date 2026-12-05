// The Brainstorm chat of the ocnus space that is showing: a Claude chat of
// the space's own, outside the card flow, where the human thinks out loud and
// has ideas made into Linear cards. The vibe layout places this mod as the
// header of its Brainstorm place, over a block that shows one terminal,
// Herdr's agent block, whose id is brainstorm-chat.
//
// Which terminal is the space's chat is worked out by `ocnus brainstorm
// <space> --json`, which finds the chat in herdr-core, or starts it there when
// none is running, in the space's tab named Brainstorm: the agent block shows
// only a terminal the app shows in a tab. This mod runs it for the space that
// is showing, has the agent block show that terminal, with agent.focus, and
// shows the block only while it shows the chat, so that the place never shows
// a card's agent. The header shows the space's line only then too: until the
// block shows the chat it says the chat is opening, and once REREAD_MS has
// passed without it, why. It holds no rule of ocnus's: which terminal is the
// chat is the command's answer.
//
// On a layout with no brainstorm-chat block, it draws its header alone, with
// a line saying the chat shows on the vibe layout, and runs neither the
// command nor any Herdr command.
import { View, div } from "gpui-kit";
import { h_flex } from "gpui-base";
import { exec, run, spaces, panes, terminals, focused, theme, layout, window, checking, appHome } from "herdr";

// How often to see whether another space is shown, or the chat has ended,
// and to have the block show the chat. Each Herdr command is run at most once
// in this time, for the same arguments.
const LOOK_MS = 2000;
const REREAD_MS = 6000; // how often to ask for the chat again
const SPACES_MS = 60000; // spaces change rarely
const TIMEOUT_MS = 10000;
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/brainstorm";
// The block that shows the chat.
const CHAT = "brainstorm-chat";
// What the header says of a space's chat, after the space's name.
const ABOUT = "Claude · not in the card flow";
const NOT_OURS = "This space is not an ocnus space.";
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
// a space's chat, to draw.
const SAMPLE = { space: "demo", terminal: "t1", started: false };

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

export default class Brainstorm extends View {
  init(_props, cx) {
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.listed = null; // the spaces ocnus listed last
    this.listedAt = 0;
    this.folder = undefined; // the folder the chat on hand was asked for
    this.space = null; // the ocnus space that folder is, or null
    this.chat = null; // the terminal of its chat
    this.seen = false; // whether Herdr has listed that terminal live
    this.waiting = null; // since when the block has not shown the chat given, or null
    this.error = null;
    this.busy = false;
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
  // hold the chat's name, so running it twice starts no second chat.
  async ocnus(args) {
    try {
      return await exec(this.cmd, args, { timeout: TIMEOUT_MS });
    } catch (e) {
      if (this.cmd !== "ocnus") throw e;
      const link = await exec("readlink", [`${appHome()}/mods/brainstorm`]);
      const at = link.stdout.trim();
      if (link.code !== 0 || !at.endsWith(LINKED_AT)) throw e;
      this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return exec(this.cmd, args, { timeout: TIMEOUT_MS });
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

  // Have the block show the space's chat, and nothing else. When the agent
  // block shows another terminal, it is given the chat's. The block is shown
  // once it shows the chat, and hidden whenever it does not: while the
  // space's chat is being asked for, once it has ended, and in a space with
  // none. Nothing is run on a layout without the block. For the header, it
  // notes since when the block has not shown the chat given: since the chat
  // was given, or since the block came back with the layout.
  sync() {
    const block = find(layout(), CHAT);
    if (!block) {
      this.waiting = null;
      return;
    }
    const given = this.folder === selected() ? this.chat : null;
    let chat = given;
    if (chat && herdrSees(chat)) this.seen = true;
    else chat = null;
    const showing = focused()?.agent ?? null;
    if (chat && showing !== chat) this.ask("agent.focus", { terminal: chat });
    const show = chat !== null && showing === chat;
    if (show && block.hidden) this.ask("layout.show", { id: CHAT });
    else if (!show && !block.hidden) this.ask("layout.hide", { id: CHAT });
    if (show || !given) this.waiting = null;
    else if (this.waiting === null) this.waiting = Date.now();
  }

  // Whether the block shows the chat of the space that is showing, as sync()
  // has it show the block.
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

  // Redraw the header when what it says has changed, as once REREAD_MS has
  // passed without the chat, which no change of Herdr's redraws it for. A
  // redraw of a mod redraws the whole window, so only then.
  redraw(cx) {
    if (JSON.stringify(this.line()) !== this.drawn) cx.notify();
  }

  // Ask for the chat of the space that is showing, when another space is
  // shown, every REREAD_MS after, and at once when Herdr no longer lists the
  // chat as live, so that a chat that has ended is started again. Nothing is
  // run on a layout without the block, or while nobody can see the window.
  look(cx) {
    if (!find(layout(), CHAT)) return;
    this.sync();
    this.redraw(cx);
    if (this.busy || window()?.visible === false) return;
    const folder = selected();
    const gone = this.seen && this.chat !== null && !herdrSees(this.chat);
    const stale = (Boolean(this.space) || this.error !== null) && (Date.now() - this.readAt >= REREAD_MS || gone);
    if (folder === this.folder && !stale) return;
    this.busy = true;
    cx.spawn(async (cx) => {
      let space = null;
      let chat = null;
      let error = null;
      try {
        if (!this.listed || Date.now() - this.listedAt > SPACES_MS) {
          const r = await this.ocnus(["space", "ls", "--json"]);
          const list = r.code === 0 ? parse(r.stdout)?.spaces : null;
          if (Array.isArray(list)) {
            this.listed = list;
            this.listedAt = Date.now();
          } else {
            error = r.code === 0 ? OLD_CLI : failure(r, "ocnus space ls");
          }
        }
        space = (this.listed ?? []).find((s) => s.folder === folder)?.name ?? null;
        if (!error && space) {
          const r = await this.ocnus(["brainstorm", space, "--json"]);
          const got = r.code === 0 ? parse(r.stdout) : null;
          if (typeof got?.terminal === "string" && got.terminal !== "") chat = got.terminal;
          else error = r.code === 0 ? OLD_CLI : failure(r, "ocnus brainstorm");
        }
      } catch (e) {
        error = `Could not run ocnus: ${e?.message ?? e}`;
      }
      if (chat !== this.chat) {
        this.seen = false;
        this.waiting = null;
      }
      this.folder = folder;
      this.space = space;
      this.chat = chat;
      this.error = error;
      this.readAt = Date.now();
      this.busy = false;
      this.sync();
      this.redraw(cx);
      // A space shown while this was being asked for is asked for now, not
      // at the next look.
      if (selected() !== folder) this.look(cx);
    });
  }

  // The header: "Brainstorm", then the space and what its chat is, or why
  // there is no chat to show. Herdr redraws it at each change of its spaces,
  // terminals and focus, so the block follows the chat at once.
  render() {
    const t = theme();
    if (!checking()) this.sync();
    const [line, why] = this.line();
    this.drawn = JSON.stringify([line, why]);
    const color = why ? t.blocked : t.dim;
    // No background of its own: the column's shows through, as in the design.
    return h_flex().size_full().min_w(0).pl(20).pr(16).gap(10).items_center()
      .border_b(1).border_color(t.border)
      .child(div().flex_none().text_size(14).font_semibold().text_color(t.foreground).child("Brainstorm"))
      .child(div().flex_1().min_w(0).truncate().text_size(12).text_color(color).child(line));
  }
}

// The Web section: whether `ocnus web` is serving its page on this machine,
// at what address, with Start while it is off, and Stop, Open and Copy link
// while it serves. It sits right above Step counts in the sidebar, and is
// as small as Usage. The page is the machine's, not a space's, so the
// section reads no space and shows the same in every space and on the
// Dashboard.
//
// All of it is worked out by ocnus: `ocnus web status --json` says whether
// the page serves and at what address, however it was started, in a
// terminal too, `ocnus web start` serves it in the background and `ocnus
// web stop` ends it. This mod draws what they say and holds no rules about
// the page. It reads every few seconds while the window can be seen, and at
// once after a click, so a page started or stopped anywhere shows here.
import { View, div } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { exec, theme, window, checking, appHome, layout } from "herdr";

// How often the section reads whether the page serves. The read is one
// small file, so it is cheap, and a page started in a terminal shows
// within this.
const READ_MS = 5000;
const TIMEOUT_MS = 10000;
// `web start` waits up to 20s for the page, and 2s more to see that the
// serve holds; `web stop` waits up to 10s for it to end.
const ACT_MS = 30000;
// How long Copy link reads Copied once it has copied.
const COPIED_MS = 1500;
// The mod, as a layout's block names it.
const MOD = "web";
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/web";

const OLD_CLI = "This ocnus is too old for Web. Run: ocnus update";

// `herdr-app check` draws the mod once, with nothing read. It is given this
// to draw, so a mistake in any face fails the check: the page serving, off,
// off after a start that failed, starting, and the rail.
const SAMPLE = { serving: true, url: "https://mac.example-tailnet.ts.net/", port: 4317 };
const SAMPLE_OFF = { serving: false, url: null, port: null };
const SAMPLE_FAILED = "Tailscale is not running, so ocnus web served nothing. Start it, sign in, then run ocnus web again.";

function parse(text) {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

// What a failed command said, without the name it starts its errors with.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "");

// An ocnus from before `web status` or `web start` answers with the usage
// of `web`, which does not name it, and one from before `web` with its
// help.
const failure = (r, command) => {
  const text = said(r);
  if (text.startsWith("set up and maintain")) return OLD_CLI;
  if (text.startsWith("usage:") && !text.includes(`ocnus web ${command}`)) return OLD_CLI;
  return text || `ocnus web ${command} failed`;
};

// The line a failure shows: its last, which says why, as when `web start`
// prints what the run it started said before it. The whole is in the
// line's tooltip.
const lastLine = (text) => text.split("\n").filter((l) => l.trim()).pop()?.replace(/^ocnus: /, "") ?? text;

// The first node of the layout that passes the test, or null.
function find(node, test) {
  if (!node || typeof node !== "object") return null;
  if (test(node)) return node;
  for (const child of Array.isArray(node.children) ? node.children : []) {
    const found = find(child, test);
    if (found) return found;
  }
  return null;
}

// The sidebar's rail goes by its width, as in Herdr's own lists.
const narrow = () => (find(layout(), (n) => n.id === "sidebar")?.size?.px ?? Infinity) < 160;

export default class Web extends View {
  init(_props, cx) {
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.view = null; // what `web status --json` answered last
    this.error = null; // why it could not be read, in ocnus's words
    this.loaded = false; // whether a read has ended yet
    this.busy = false; // a read is running
    this.again = false; // read again once the read running ends
    this.acting = null; // "start" or "stop" while one runs
    this.failed = null; // what the last start or stop said, when it failed: { serving, text }
    this.copied = false; // Copy link has just copied
    this.drawn = null; // what the last redraw showed, to redraw only on a change
    if (checking()) return;
    cx.timer.every(READ_MS, (cx) => this.look(cx));
    this.look(cx);
  }

  // Runs the ocnus command. One that cannot run is tried again as the
  // copy this mod is linked from: Herdr may have been started without the
  // user's PATH. An exec that throws never ran the command, so a start or a
  // stop tried again is still run once.
  async ocnus(args, timeout = TIMEOUT_MS) {
    const tried = this.cmd;
    try {
      return await exec(tried, args, { timeout });
    } catch (e) {
      if (tried !== "ocnus") throw e;
      const link = await exec("readlink", [`${appHome()}/mods/${MOD}`]);
      const to = link.stdout.trim();
      if (link.code !== 0 || !to.endsWith(LINKED_AT)) throw e;
      this.cmd = `${to.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return exec(this.cmd, args, { timeout });
    }
  }

  // Read whether the page serves again, unless nobody can see the window.
  // A read asked for while one runs follows it.
  look(cx, now = false) {
    if (!now && window()?.visible === false) return;
    if (this.busy) {
      this.again = this.again || now;
      return;
    }
    this.busy = true;
    cx.spawn(async (cx) => {
      let view = null;
      let error = null;
      try {
        const r = await this.ocnus(["web", "status", "--json"]);
        const got = r.code === 0 ? parse(r.stdout) : null;
        if (got && typeof got === "object" && typeof got.serving === "boolean") view = got;
        else error = r.code === 0 ? OLD_CLI : failure(r, "status");
      } catch (e) {
        error = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.view = view;
      this.error = error;
      this.loaded = true;
      this.busy = false;
      // What a start or stop said holds only while the page is as it was
      // then: once it serves, or has stopped, from here or anywhere, it is
      // dropped.
      if (this.failed && view && view.serving !== this.failed.serving) this.failed = null;
      this.redraw(cx);
      if (this.again) {
        this.again = false;
        this.look(cx, true);
      }
    });
  }

  // A redraw of a mod redraws the whole window, so only when what it shows
  // has changed.
  redraw(cx, always = false) {
    const drawn = JSON.stringify([this.view, this.error, this.loaded, this.acting, this.failed, this.copied]);
    if (always || drawn !== this.drawn) {
      this.drawn = drawn;
      cx.notify();
    }
  }

  // Start or Stop: runs `web start` or `web stop`, and reads at once when it
  // ends. One that fails shows what ocnus said, with its button back.
  act(command, cx) {
    if (this.acting) return;
    this.acting = command;
    this.failed = null;
    this.redraw(cx);
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const args = command === "start" ? ["web", "start"] : ["web", "stop"];
        const r = await this.ocnus(args, ACT_MS);
        if (r.code !== 0) failed = failure(r, command);
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.failed = failed === null ? null : { serving: command === "stop", text: failed };
      this.acting = null;
      this.redraw(cx);
      this.look(cx, true);
    });
  }

  // Open: the page, in the Mac's default browser.
  open(url) {
    return (_e, cx) => {
      try {
        cx.open_url(url);
      } catch {
        // Not a link the system opens.
      }
    };
  }

  // Copy link: the page's tailnet address, on the clipboard, then Copied
  // for a moment.
  copy(url) {
    return (_e, cx) => {
      cx.write_to_clipboard(url);
      this.copied = true;
      this.redraw(cx);
      cx.timer.after(COPIED_MS, (cx) => {
        this.copied = false;
        this.redraw(cx);
      });
    };
  }

  // A small button. With no click it is dimmed, as while a start or stop
  // runs.
  button(id, label, tip, click, t) {
    return h_flex().id(id).h(18).flex_none().px(8).items_center().rounded(5)
      .border_1().border_color(t.input).bg(t.raised).text_size(11).text_color(t.foreground)
      .when(Boolean(click), (el) => el.cursor_pointer().tooltip(tip).hover((s) => s.bg(t.hover)).on_click(click))
      .when(!click, (el) => el.text_color(t.muted).opacity(0.6))
      .child(label);
  }

  // The dot's colour and the word beside it.
  state(s, t) {
    if (s.acting === "start") return { color: t.ansi3, word: "Starting…" };
    if (s.acting === "stop") return { color: t.ansi3, word: "Stopping…" };
    if (!s.loaded) return { color: t.dim, word: "Reading…" };
    if (s.error || !s.view) return { color: t.blocked, word: "Unknown" };
    return s.view.serving ? { color: t.ansi2, word: "Serving" } : { color: t.dim, word: "Off" };
  }

  // The section: Web, the dot and Serving or Off on its first line; the
  // address, or what went wrong, on the second; and the buttons on the
  // third.
  //   s  what to draw: { view, error, loaded, acting, failed, copied }
  section(s, key, t, live) {
    const { color, word } = this.state(s, t);
    const serving = Boolean(s.view?.serving);
    const url = serving && typeof s.view.url === "string" ? s.view.url : null;
    const failed = s.failed && s.view && s.failed.serving === serving ? s.failed.text : null;
    const line = (id, text, color, tip) => div().id(`${key}-${id}`).min_w(0).text_size(11).text_color(color).truncate()
      .when(Boolean(tip), (el) => el.tooltip(tip)).child(text);
    let middle = null;
    if (s.loaded && s.error) middle = line("error", lastLine(s.error), t.blocked, s.error);
    else if (failed) middle = line("failed", lastLine(failed), t.blocked, failed);
    else if (url) middle = line("url", url, t.foreground, url);
    const click = (f) => (live && !s.acting ? f : null);
    let buttons = [];
    if (s.loaded && !s.error && s.view) {
      buttons = serving
        ? [
          this.button(`${key}-stop`, s.acting === "stop" ? "Stopping…" : "Stop", "Stop serving the page",
            click((_e, cx) => this.act("stop", cx)), t),
          ...(url ? [
            this.button(`${key}-open`, "Open", `Open ${url} in the browser`, click(this.open(url)), t),
            this.button(`${key}-copy`, s.copied ? "Copied" : "Copy link", `Copy ${url}`, click(this.copy(url)), t),
          ] : []),
        ]
        : [this.button(`${key}-start`, s.acting === "start" ? "Starting…" : "Start",
          "Serve the page to the devices on your tailnet, in the background",
          click((_e, cx) => this.act("start", cx)), t)];
    }
    // A line height of its own, so that its three lines fit the 64px the
    // layout gives it, as small as Usage, whatever the default is.
    return v_flex().id(key).size_full().px(14).py(6).gap(2).justify_center().line_height(1.25).overflow_hidden()
      .bg(t.chrome).border_t(1).border_color(t.border)
      .child(h_flex().flex_none().gap(6).items_center().text_size(11)
        .child(div().flex_none().text_color(t.muted).child("Web"))
        .child(div().id(`${key}-dot`).flex_none().size(6).rounded(3).bg(color))
        .child(div().id(`${key}-state`).flex_none().text_color(serving ? t.foreground : t.dim).child(word)))
      .when(Boolean(middle), (el) => el.child(middle))
      .when(buttons.length > 0, (el) => el.child(h_flex().flex_none().gap(6).items_center().children(buttons)));
  }

  // On the sidebar's rail there is no room for the words: the dot alone,
  // with them in its tooltip.
  rail(s, key, t) {
    const { color, word } = this.state(s, t);
    const url = s.view?.serving && typeof s.view.url === "string" ? ` at ${s.view.url}` : "";
    const tip = s.loaded && s.error ? `Web: ${s.error}` : `Web: ${word}${url}`;
    return v_flex().id(key).size_full().py(6).overflow_hidden().items_center().justify_center()
      .bg(t.chrome).border_t(1).border_color(t.border)
      .child(div().id(`${key}-dot`).size(8).rounded(4).bg(color).tooltip(tip));
  }

  // What `herdr-app check` draws: each face once, so that a mistake in any
  // of them fails the check.
  checked(t) {
    const face = (s, key) => div().h(64).flex_none().child(this.section(
      { view: null, error: null, loaded: true, acting: null, failed: null, copied: false, ...s }, key, t, true));
    return v_flex().size_full()
      .child(face({ view: SAMPLE }, "web-serving"))
      .child(face({ view: SAMPLE, copied: true }, "web-copied"))
      .child(face({ view: SAMPLE, acting: "stop" }, "web-stopping"))
      .child(face({ view: SAMPLE_OFF }, "web-off"))
      .child(face({ view: SAMPLE_OFF, acting: "start" }, "web-starting"))
      .child(face({ view: SAMPLE_OFF, failed: { serving: false, text: SAMPLE_FAILED } }, "web-failed"))
      .child(face({ view: null, error: OLD_CLI }, "web-old"))
      .child(face({ loaded: false }, "web-reading"))
      .child(div().w(44).h(64).flex_none().child(this.rail(
        { view: SAMPLE, error: null, loaded: true, acting: null }, "web-rail", t)));
  }

  render() {
    const t = theme();
    if (checking()) return this.checked(t);
    const s = { view: this.view, error: this.error, loaded: this.loaded, acting: this.acting, failed: this.failed, copied: this.copied };
    return narrow() ? this.rail(s, MOD, t) : this.section(s, MOD, t, true);
  }
}

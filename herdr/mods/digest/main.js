// The Shipped section: one line in the sidebar, under Test runs, that says
// how many cards shipped today in every space, and the popup a click on it
// opens, which shows a day's digest: each card that shipped that day, with
// its title, its space and a link to each of its pull requests. The popup
// opens on today, and ‹ and › at its top step back and forward a day, ›
// stopping at today. One mod, two faces: the popup is the same mod again,
// with props { popup: true }, as the settings button opens its own.
//
// All of it is worked out by `ocnus task digest --all [<day>] --json`, which
// reads the hand-offs and asks Linear for the titles. This mod draws what
// that command returns and holds no rules about what shipped: which cards a
// day holds, their order, their titles and why those could not be read,
// their pull requests, and a sliced card's last slice all arrive from it.
// Which day comes before and after another, and how each is labelled, is
// worked out in days.js, which the tests run with node. The line reads
// once a minute while the window can be seen, and the popup reads as it
// opens and at each step.
import { View, div } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { exec, theme, props, openOverlay, checking, appHome, layout, window } from "herdr";
import { before, forward, isDay, label } from "./days.js";

const TIMEOUT_MS = 30000;
// How often the line looks whether it is time to read, which costs no
// command, and how often it reads.
const LOOK_MS = 5000;
const READ_MS = 60000;
// The mod, as a layout's block names it.
const MOD = "digest";
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/digest";
// Who this mod's runs of ocnus send their Linear requests as, which `ocnus
// linear usage` counts them under (OCNUS_CALLER, see guide/linear-requests.md).
// Herdr's exec takes no environment, so ocnus runs through env, which sets it.
const CALLER = MOD;
const ENV = "/usr/bin/env";
// The popup: wide enough for a card's ID, a title and its space on one
// line, and tall enough for about nine cards before it scrolls.
const WIDTH = 420;
const HEIGHT = 460;
const ROW = 28;

const OLD_CLI = "This ocnus is too old for Shipped. Run: ocnus update";

// `herdr-app check` draws the mod once, with nothing read. It is given this
// to draw, so a mistake in any face fails the check: today with a card in
// each shape the command gives, a past day, a day with nothing shipped, and
// a day whose titles Linear did not give.
const SAMPLE_TODAY = "2026-12-08";
const SAMPLE = {
  spaces: ["ocnus", "shop"], day: SAMPLE_TODAY, titles: null,
  cards: [
    { space: "ocnus", card: "LAB-131", title: "Notify the customer of a new note", merged: "2026-12-08T21:20:00Z",
      pulls: ["https://github.com/acme/api/pull/214"], last_slice: null },
    { space: "shop", card: "ABC-122", title: "Export orders as CSV, with the same filters and range as on screen", merged: "2026-12-08T15:41:00Z",
      pulls: ["https://github.com/acme/api/pull/212", "https://github.com/acme/web/pull/88", "https://gitlab.com/acme/sub/app/-/merge_requests/12"], last_slice: null },
    { space: "shop", card: "ABC-120", title: "Notes the customer sees", merged: "2026-12-08T11:02:00Z", pulls: [], last_slice: "ABC-124" },
    { space: "ocnus", card: "LAB-118", title: "A card merged with no pull request named", merged: "2026-12-08T09:30:00Z", pulls: [], last_slice: null },
  ],
};
const SAMPLE_PAST = {
  spaces: ["ocnus", "shop"], day: "2026-12-07", titles: null,
  cards: [{ space: "shop", card: "ABC-117", title: "Show the order's notes", merged: "2026-12-07T16:00:00Z",
    pulls: ["https://github.com/acme/web/pull/86"], last_slice: null }],
};
const SAMPLE_EMPTY = { spaces: ["ocnus", "shop"], day: "2026-12-05", titles: null, cards: [] };
const SAMPLE_UNTITLED = {
  spaces: ["ocnus", "shop"], day: "2026-12-04", titles: "no Linear key is saved, so ocnus cannot read Linear",
  cards: [
    { space: "shop", card: "ABC-115", title: null, merged: "2026-12-04T12:00:00Z", pulls: ["https://github.com/acme/api/pull/207"], last_slice: null },
    { space: "ocnus", card: "LAB-110", title: null, merged: "2026-12-04T10:00:00Z", pulls: [], last_slice: "LAB-112" },
  ],
};

function parse(text) {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

// What a failed command said, without the name it starts its errors with.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "");

// An ocnus from before `task digest` answers with the usage of `task`,
// which does not name it, and one from before `task` with its help.
const failure = (r) => {
  const text = said(r);
  if (text.startsWith("set up and maintain")) return OLD_CLI;
  if (text.startsWith("usage:") && !text.includes("task digest")) return OLD_CLI;
  return text || "ocnus task digest failed";
};

// A pull request by its repo and number, as acme/api#7, or a merge request
// on GitLab by its project's full path and number, as group/sub/project!12,
// as Needs you names them. Each link says which host it is on, so no
// setting is read.
function pullName(url) {
  const gl = url.match(/^https?:\/\/[^/]+\/(.+?)\/-\/merge_requests\/(\d+)/);
  if (gl) return `${gl[1]}!${gl[2]}`;
  const m = url.match(/^https?:\/\/[^/]+\/(.+?)\/pull\/(\d+)/);
  return m ? `${m[1]}#${m[2]}` : url;
}

// A pull request's link, named by its repo and number. A click opens that
// pull request in the browser, and runs no command.
function pullLink(id, url, t) {
  return div().id(id).flex_none().text_size(12).text_color(t.accent).cursor_pointer().tooltip(url)
    .hover((s) => s.opacity(0.8))
    .on_click((_e, cx) => {
      try {
        cx.open_url(url);
      } catch {
        // Not a link the system opens.
      }
    })
    .child(`${pullName(url)} ↗`);
}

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

const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;

export default class Digest extends View {
  init(_props, cx) {
    const given = props() ?? {};
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.popup = Boolean(given.popup);
    this.view = null; // what `task digest --all --json` answered last
    this.error = null; // what went wrong reading it, in ocnus's words
    this.loaded = false; // whether a read has ended yet
    this.busy = false; // a read is running
    this.readAt = 0; // when the line's last read started
    this.drawn = null; // what the line showed last, to redraw only on a change
    this.day = null; // the day the popup shows, once it is known
    this.today = null; // today, as the command said when asked for no day
    this.seq = 0; // the popup's latest read: an older one's answer is dropped
    if (checking()) return;
    if (this.popup) {
      this.read(null, cx);
      return;
    }
    cx.timer.every(LOOK_MS, (cx) => this.look(cx));
    this.refresh(cx);
  }

  // Runs the ocnus command. One that cannot run is tried again as the
  // copy this mod is linked from: Herdr may have been started without the
  // user's PATH. `task digest` only reads, so twice is safe.
  async ocnus(args) {
    // ocnus, through env, as the caller. env exits 127 when it finds no such
    // command, and 126 when it cannot run it, saying so, where exec would have
    // rejected for the command itself: so does this.
    const viaEnv = async (cmd) => {
      const r = await exec(ENV, [`OCNUS_CALLER=${CALLER}`, cmd, ...args], { timeout: TIMEOUT_MS });
      if ((r.code === 126 || r.code === 127) && r.stderr.startsWith("env: ")) throw new Error(r.stderr.trim());
      return r;
    };
    const tried = this.cmd;
    try {
      return await viaEnv(tried);
    } catch (e) {
      if (tried !== "ocnus") throw e;
      const link = await exec("readlink", [`${appHome()}/mods/${MOD}`]);
      const to = link.stdout.trim();
      if (link.code !== 0 || !to.endsWith(LINKED_AT)) throw e;
      this.cmd = `${to.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return viaEnv(this.cmd);
    }
  }

  // The digest of day, or of today when day is null, as { view, error }.
  async ask(day) {
    try {
      const r = await this.ocnus(["task", "digest", "--all", ...(day ? [day] : []), "--json"]);
      const got = r.code === 0 ? parse(r.stdout) : null;
      if (got && typeof got === "object" && Array.isArray(got.cards) && isDay(got.day)) return { view: got, error: null };
      return { view: null, error: r.code === 0 ? OLD_CLI : failure(r) };
    } catch (e) {
      return { view: null, error: `Could not run ocnus: ${e?.message ?? e}` };
    }
  }

  // The line's look, every LOOK_MS: it reads again once READ_MS has gone by
  // since its last read, unless a read is running or nobody can see the
  // window.
  look(cx) {
    if (this.busy || window()?.visible === false) return;
    if (Date.now() - this.readAt < READ_MS) return;
    this.refresh(cx);
  }

  // The line reads today's digest, and draws again when what it shows has
  // changed: a redraw of a mod redraws the whole window.
  refresh(cx) {
    if (this.busy) return;
    this.busy = true;
    this.readAt = Date.now();
    cx.spawn(async (cx) => {
      const got = await this.ask(null);
      this.view = got.view;
      this.error = got.error;
      this.loaded = true;
      this.busy = false;
      const drawn = JSON.stringify([this.view?.day, this.view?.cards.length, this.error]);
      if (drawn !== this.drawn) {
        this.drawn = drawn;
        cx.notify();
      }
    });
  }

  // The popup reads the digest of day, or of today when day is null, which
  // tells it which day today is. Only the latest read is drawn, so a quick
  // run of steps shows the day it ends on.
  read(day, cx) {
    const seq = ++this.seq;
    this.busy = true;
    cx.spawn(async (cx) => {
      const got = await this.ask(day);
      if (seq !== this.seq) return;
      this.busy = false;
      this.loaded = true;
      this.view = got.view;
      this.error = got.error;
      if (got.view) {
        this.day = got.view.day;
        if (day === null) this.today = got.view.day;
      }
      cx.notify();
    });
  }

  // Steps the popup to the day to, and reads it.
  step(to, cx) {
    if (!to) return;
    this.day = to;
    this.view = null;
    this.error = null;
    this.read(to, cx);
    cx.notify();
  }

  open() {
    openOverlay({ mod: MOD, kind: "popup", width: WIDTH, height: HEIGHT, props: { popup: true } });
  }

  // The line in the sidebar: Shipped today, and how many cards, with the
  // same line above it as the sections over it. A click opens the popup.
  //   s  what to draw: { view, error, loaded }
  line(s, key, t) {
    const count = s.view?.cards.length ?? 0;
    let middle = div().flex_1();
    if (!s.loaded) middle = div().flex_1().min_w(0).truncate().text_color(t.dim).child("Reading…");
    else if (s.error) middle = div().id(`${key}-error`).flex_1().min_w(0).text_color(t.blocked).truncate().tooltip(s.error).child(s.error);
    return v_flex().id(key).size_full().px(14).py(6).line_height(1.25).overflow_hidden()
      .text_size(11).bg(t.chrome).border_t(1).border_color(t.border)
      .cursor_pointer().hover((h) => h.bg(t.hover)).tooltip("What shipped, day by day")
      .on_click(() => this.open())
      .child(h_flex().flex_none().gap(6).items_center()
        .child(div().flex_none().text_color(t.muted).child(s.error ? "Shipped" : "Shipped today"))
        .when(s.loaded && !s.error, (el) => el
          .child(div().flex_none().text_color(t.dim).child("·"))
          .child(div().id(`${key}-count`).flex_none().text_color(count ? t.foreground : t.dim).child(String(count))))
        .child(middle)
        .child(div().flex_none().text_color(t.dim).child("›")));
  }

  // On the sidebar's rail there is no room for the words: how many cards
  // shipped today, or a mark when they cannot be read, with the words in
  // its tooltip. A click opens the popup.
  rail(s, key, t) {
    const count = s.view?.cards.length ?? 0;
    const words = s.loaded ? `${plural(count, "card", "cards")} shipped today` : "Reading…";
    return v_flex().id(key).size_full().py(6).line_height(1.25).overflow_hidden().items_center()
      .text_size(11).bg(t.chrome).border_t(1).border_color(t.border)
      .cursor_pointer().hover((h) => h.bg(t.hover)).on_click(() => this.open())
      .child(s.error
        ? div().id(`${key}-error`).text_color(t.blocked).tooltip(s.error).child("!")
        : div().id(`${key}-count`).text_color(count ? t.foreground : t.dim).tooltip(words).child(s.loaded ? String(count) : "…"));
  }

  // ‹ or ›: a click steps to the day to, or, with no day to step to, it is
  // dimmed and does nothing.
  arrow(id, glyph, to, tip, t) {
    return div().id(id).w(24).h(22).flex_none().flex().items_center().justify_center().rounded(4).text_size(15)
      .when(Boolean(to), (el) => el.text_color(t.muted).cursor_pointer().tooltip(tip)
        .hover((h) => h.bg(t.hover).text_color(t.foreground))
        .on_click((_e, cx) => this.step(to, cx)))
      .when(!to, (el) => el.text_color(t.dim).opacity(0.4))
      .child(glyph);
  }

  // A card that shipped: its ID, its title and its space, then a link to
  // each of its pull requests, or, for a sliced card, the slice whose merge
  // made it count, since each slice has a line of its own.
  card(c, i, key, t) {
    const pulls = Array.isArray(c.pulls) ? c.pulls.filter((u) => typeof u === "string") : [];
    const title = typeof c.title === "string" ? c.title : "";
    const none = c.last_slice ? `its last slice merged: ${c.last_slice}` : "no pull request named";
    return v_flex().id(`${key}-card-${i}`).flex_none().px(8).py(5).gap(3)
      .child(h_flex().gap(8).items_center()
        .child(div().flex_none().text_size(11.5).text_color(t.dim).child(String(c.card ?? "")))
        .child(div().id(`${key}-title-${i}`).flex_1().min_w(0).truncate().text_color(t.foreground)
          .when(Boolean(title), (el) => el.tooltip(title)).child(title))
        .child(div().flex_none().text_size(11).text_color(t.dim).child(String(c.space ?? ""))))
      .child(h_flex().flex_wrap().gap(10).items_center()
        .children(pulls.length
          ? pulls.map((url, j) => pullLink(`${key}-pull-${i}-${j}`, url, t))
          : [div().text_size(11.5).text_color(t.dim).child(none)]));
  }

  // The popup: the day, with ‹ and › either side, then each card that
  // shipped on it, newest merge first, as the command lists them, or that
  // nothing shipped; and, when Linear did not give the titles, why.
  //   s  what to draw: { day, today, view, error, busy }
  sheet(s, key) {
    const t = theme();
    const day = s.day ?? s.view?.day ?? null;
    const cards = s.view?.cards ?? [];
    const name = day ? label(day, s.today) : "Today";
    const back = day ? before(day) : null;
    const next = forward(day, s.today);
    const header = h_flex().h(ROW).flex_none().px(4).gap(6).items_center()
      .child(this.arrow(`${key}-back`, "‹", back, "The day before", t))
      .child(h_flex().flex_1().min_w(0).gap(6).items_center()
        .child(div().flex_none().font_medium().text_color(t.foreground).child(name))
        .when(Boolean(day) && name !== day, (el) => el.child(div().flex_none().text_size(11).text_color(t.dim).child(day))))
      .child(div().flex_none().text_size(11).text_color(t.dim)
        .child(s.busy ? "Reading…" : s.view ? plural(cards.length, "card", "cards") : ""))
      .child(this.arrow(`${key}-forward`, "›", next, "The day after", t));
    const items = [];
    if (s.error) {
      items.push(v_flex().id(`${key}-error`).px(8).py(6).gap(4).text_size(11.5).text_color(t.blocked)
        .children(s.error.split("\n").map((line) => div().whitespace_normal().child(line))));
    } else if (!s.view) {
      items.push(div().px(8).py(6).text_color(t.dim).child("Reading…"));
    } else if (!cards.length) {
      items.push(div().id(`${key}-none`).px(8).py(6).text_color(t.muted).child(`Nothing shipped on ${s.view.day}.`));
    } else {
      cards.forEach((c, i) => items.push(this.card(c, i, key, t)));
    }
    return v_flex().size_full().min_h(0).p(4).bg(t.popover).text_size(12)
      .child(header)
      .child(div().h(1).flex_none().mx(4).my(2).bg(t.border))
      .child(v_flex().id(`${key}-body`).flex_1().min_h(0).gap(1).overflow_y_scrollbar().children(items))
      .when(Boolean(s.view?.titles) && cards.length > 0, (el) => el
        .child(div().id(`${key}-titles`).flex_none().px(8).py(4).text_size(11).text_color(t.dim).whitespace_normal()
          .child(`Titles are not shown: ${s.view.titles}.`)));
  }

  // What `herdr-app check` draws: each face once, so that a mistake in any
  // of them fails the check. The line with cards shipped today, with none,
  // reading and failed, and the rail; then the popup on today, on
  // yesterday, on a day with nothing shipped, on a day whose titles were not
  // read, reading, and failed.
  checked(t) {
    const line = (s, key) => div().h(27).flex_none().child(this.line(s, key, t));
    const sheet = (s, key) => div().w(WIDTH).h(HEIGHT).flex_none().child(this.sheet({ today: SAMPLE_TODAY, busy: false, error: null, ...s }, key));
    return v_flex().size_full()
      .child(line({ view: SAMPLE, error: null, loaded: true }, "digest-line"))
      .child(line({ view: { ...SAMPLE_EMPTY, day: SAMPLE_TODAY }, error: null, loaded: true }, "digest-line-none"))
      .child(line({ view: null, error: null, loaded: false }, "digest-line-reading"))
      .child(line({ view: null, error: OLD_CLI, loaded: true }, "digest-line-failed"))
      .child(div().w(44).h(27).flex_none().child(this.rail({ view: SAMPLE, error: null, loaded: true }, "digest-rail", t)))
      .child(sheet({ day: SAMPLE_TODAY, view: SAMPLE }, "digest-today"))
      .child(sheet({ day: SAMPLE_PAST.day, view: SAMPLE_PAST }, "digest-past"))
      .child(sheet({ day: SAMPLE_EMPTY.day, view: SAMPLE_EMPTY }, "digest-empty"))
      .child(sheet({ day: SAMPLE_UNTITLED.day, view: SAMPLE_UNTITLED }, "digest-untitled"))
      .child(sheet({ day: "2026-12-03", view: null, busy: true }, "digest-reading"))
      .child(sheet({ day: null, view: null, error: "A sample of what ocnus says when it cannot read the hand-offs." }, "digest-failed"));
  }

  render() {
    const t = theme();
    if (checking()) return this.checked(t);
    if (this.popup) {
      return this.sheet({ day: this.day, today: this.today, view: this.view, error: this.error, busy: this.busy }, "digest-popup");
    }
    const s = { view: this.view, error: this.error, loaded: this.loaded };
    return narrow() ? this.rail(s, "digest", t) : this.line(s, "digest", t);
  }
}

// Ocnus's settings: a cog at the right end of the tab bar, and the popup
// it opens, which shows them and changes them. One mod, three faces: the
// popup is the same mod again, with props { menu: true }, and the strip is
// the same mod again, with props { strip: true }. On vibe, which has no tab
// bar, the mod is the strip: the rest of the banner strip, at the top of the
// right column, right of the Ocnus banner. Where it has room, the strip
// shows a row for each profile, its model and effort a click away, and the
// cog at its right end opens the popup with the settings alone. Where it has
// more, it shows the rows and a chip for each setting, each a click from its
// other value, and no cog. Where it has less, it shows the cog alone, which
// opens the whole popup. Which of the three it shows is worked out in
// fit.js, from the strip's width, which the tests run with node.
//
// The popup shows the model and effort each of ocnus's agent profiles
// runs on, then the breakdown approval, the rebuild approval, whether the
// watch starts blocked cards, archiving, how the test runs use the processors, which account
// the agents run on, whether a slice starts on the slice below's pull
// request, whether the host is recorded and what `ocnus update`
// installs, then whether auto merge is on in each space. What the profiles are,
// what each is set to, and which models and efforts there are to choose
// from, are the ocnus command's to say: `ocnus profile ls --json`. A
// change is made with `ocnus profile set <profile> <model|effort>
// <value>`, which refuses a value it does not take. Each of the other nine
// is read with its own command's --json and set with that command, as
// SETTINGS lists. Auto merge is set for each space, not for the machine: the
// spaces are listed with `ocnus space ls --json`, and each one's is read with
// `ocnus space automerge <name> --json` and set with that command, from the
// entry spaces.js makes for it in SETTINGS' shape. On a wide strip it is the
// tenth chip, which toggles with one space, and with several shows how many
// have it on and opens a popup with a row for each. This mod draws what ocnus
// answers and holds no rules of its own: it reads no file, so it and the
// command cannot disagree.
//
// Each change, made from any copy, adds one to the shared value STAMP. The
// strip reads again when it sees a new one, and every 30 seconds while the
// window can be seen, so it shows a change made from a popup at once, and
// one made with the command soon after.
import { View, div, svg } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { exec, theme, props, openOverlay, closeOverlay, checking, appHome, settings, shared, setShared, window, notify } from "herdr";
import { STRIP, ROWS, GRID, GRID_TALL, tall, need, face } from "./fit.js";
import { automergeSetting, mergeChip, shownSpaces } from "./spaces.js";

const TIMEOUT_MS = 10000;
// How often the strip looks for a new STAMP, which costs no command, and
// how often it reads again with no new one.
const LOOK_MS = 1000;
const READ_MS = 30000;
// The shared value each change adds one to.
const STAMP = "agent-settings";
// The shared value that holds how many spaces the last read listed, which
// sizes the popup as it opens, since a popup cannot grow once it is open.
const SPACES = "agent-settings-spaces";
const ROW = 28;
const DIVIDER = 9; // the line between the profiles and the settings, with its margins
const ERROR_LINE = 36; // one line of what ocnus said, with its margin and padding
const WIDTH = 330;
// Tall enough to show the header, the four profiles, the divider, the
// nine settings and the rows of as many spaces as shownSpaces() makes room
// for, `spaces`, without scrolling, with one line of error below them:
// fourteen rows and the spaces', the 1px gap between each two of the body's
// children, fifteen with no space, and the popup's padding, 4px at the top
// and at the bottom. With more spaces than it has room for, the body scrolls.
const HEIGHT = (spaces) => (14 + spaces) * ROW + DIVIDER + (14 + spaces) * 1 + ERROR_LINE + 2 * 4;
// The popup with the choices for one of a profile's values, as a click on
// its box in the strip opens it: the header and a row for each choice, the
// gaps, one line of error and the padding. It is narrower, as its rows are.
const PICK_WIDTH = 200;
const pickHeight = (count) => (1 + count) * ROW + count * 1 + ERROR_LINE + 2 * 4;
// The popup with each space's auto merge alone, as a click on the Auto merge
// chip opens it with several spaces: the header and the rows of `spaces`
// spaces, the gaps, one line of error and the padding.
const MERGE_HEIGHT = (spaces) => (1 + spaces) * ROW + spaces * 1 + ERROR_LINE + 2 * 4;
// The width of a setting's two values, which share it evenly: wide enough
// for "subscription".
const SWITCH = 168;
// How this mod's own link into the repo that ships it ends.
const LINKED_AT = "/herdr/mods/agent-settings";
const OLD_CLI = "This ocnus cannot show its settings in Herdr. Run: ocnus update";

// The settings below the profiles. Each is read with its command's --json,
// and value() takes what it is set to from that JSON. A setting has two
// values, and a click on the one not set runs its command, given timeout
// milliseconds when the setting has one, and TIMEOUT_MS when not. On a wide
// strip, each is a chip, named chip, which shows the value it is set to:
// its short label where it has one, and its label where it has not.
const SETTINGS = [
  {
    key: "approval",
    name: "Breakdown approval",
    chip: "Breakdown",
    hint: "Whether breakdown asks you to approve each card. Off, it approves a card it has no doubt about and starts its build phase",
    read: ["approval", "--json"],
    value: (got) => got?.approval?.breakdown,
    values: [
      { is: true, label: "on", set: ["approval", "--breakdown", "on"] },
      { is: false, label: "off", set: ["approval", "--breakdown", "off"] },
    ],
  },
  {
    key: "rebuild",
    name: "Rebuild approval",
    chip: "Rebuild",
    hint: "Whether the review step asks you before it sends the work back to the build step a second and a third time. Off, it sends the work back without asking, but still asks you before a fourth time",
    read: ["approval", "--json"],
    value: (got) => got?.approval?.rebuild,
    values: [
      { is: true, label: "on", set: ["approval", "--rebuild", "on"] },
      { is: false, label: "off", set: ["approval", "--rebuild", "off"] },
    ],
  },
  {
    key: "chain",
    name: "Start blocked cards",
    chip: "Chain",
    hint: "Whether ocnus's watch starts each card once the cards that block it are done. Off, a card task start held waits in Todo until you start it",
    read: ["chain", "--json"],
    value: (got) => got?.chain,
    values: [
      { is: true, label: "on", set: ["chain", "on"] },
      { is: false, label: "off", set: ["chain", "off"] },
    ],
  },
  {
    key: "archive",
    name: "Archiving",
    chip: "Archiving",
    hint: "Whether recording a card's merge archives it in Linear, and every other closed card of the space's teams",
    read: ["linear", "archive", "--json"],
    value: (got) => got?.archive,
    values: [
      { is: true, label: "on", set: ["linear", "archive", "on"] },
      { is: false, label: "off", set: ["linear", "archive", "off"] },
    ],
  },
  {
    key: "tests",
    name: "Test runs",
    chip: "Tests",
    hint: "Whether the runs of ocnus's own tests on this machine share its processors, or go one at a time",
    read: ["tests", "--json"],
    value: (got) => got?.tests,
    values: [
      { is: "share", label: "share", set: ["tests", "share"] },
      { is: "queue", label: "queue", set: ["tests", "queue"] },
    ],
  },
  {
    key: "billing",
    name: "Billing",
    chip: "Billing",
    hint: "Which account the agents task new and task build start run on: your Claude subscription, or the Anthropic API key saved with ocnus billing key",
    read: ["billing", "--json"],
    value: (got) => got?.billing,
    values: [
      { is: "subscription", label: "subscription", short: "sub", set: ["billing", "subscription"] },
      { is: "api", label: "API key", short: "API", set: ["billing", "api"] },
    ],
  },
  {
    key: "stack",
    name: "Stack slices",
    chip: "Stacking",
    hint: "Whether a slice starts once the slice below it has passed its review step, on that slice's branch. Off, a slice waits for the slice below it to merge",
    read: ["stack", "--json"],
    value: (got) => got?.stack,
    values: [
      { is: true, label: "on", set: ["stack", "on"] },
      { is: false, label: "off", set: ["stack", "off"] },
    ],
  },
  {
    key: "host",
    name: "Host recording",
    chip: "Host",
    hint: "Whether ocnus records how hard this machine works, and each test run, while its agents are open, for ocnus host report. Turning it off deletes every reading",
    read: ["host", "--json"],
    value: (got) => got?.host,
    values: [
      { is: "on", label: "on", set: ["host", "on"] },
      { is: "off", label: "off", set: ["host", "off"] },
    ],
    // host off waits up to 10 seconds for a running recorder to stop.
    timeout: 30000,
  },
  {
    key: "channel",
    name: "Update channel",
    chip: "Channel",
    hint: "What ocnus update installs on a machine installed through npm: the latest release, or the latest merge build, which every push to main publishes. A clone pulls with git, whatever it says",
    read: ["channel", "--json"],
    value: (got) => got?.channel,
    values: [
      { is: "release", label: "release", short: "rel", set: ["channel", "release"] },
      { is: "next", label: "next", set: ["channel", "next"] },
    ],
  },
];

// The popup with the settings alone, as the cog opens it on a strip that
// shows the profiles: the header, a row for each setting and one for each of
// `spaces` spaces, the 1px gap between each two of the body's children, one
// line of error and the popup's padding.
const SETTINGS_HEIGHT = (spaces) => (1 + SETTINGS.length + spaces) * ROW + (SETTINGS.length + spaces) * 1 + ERROR_LINE + 2 * 4;

// `herdr-app check` draws the mod once, with no ocnus to ask. It draws
// the button, the popup's list, its choices, the settings and the spaces'
// auto merge from these instead.
const SAMPLE = {
  profiles: [
    { name: "write-up", model: "opus", effort: "xhigh", for: "task new" },
    { name: "build", model: "sonnet", effort: "high", for: "task build" },
    { name: "reviewer", model: "claude-opus-5-5", effort: "xhigh", for: "the ocnus-reviewer subagent" },
    { name: "verifier", model: "opus", effort: "max", for: "the ocnus-verifier subagent" },
  ],
  models: ["fable", "opus", "sonnet", "haiku"],
  efforts: ["low", "medium", "high", "xhigh", "max"],
  spaces: ["ocnus", "shop", "web"],
  values: {
    approval: true, rebuild: true, chain: true, archive: false, tests: "share", billing: "subscription", stack: false, host: "off", channel: "release",
    "automerge:ocnus": true, "automerge:shop": false, "automerge:web": false,
  },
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
// An ocnus from before `profile`, or `approval`, answers with its help
// text, not JSON, and one from before `tests --json` refuses the --json.
const failure = (r, what) => {
  const text = said(r);
  return text.startsWith("usage:") || text.startsWith("set up and maintain") || text.startsWith("'--json' is not")
    ? OLD_CLI : text || `${what} failed`;
};

// The choices for a profile's model or effort: ocnus's list, and for a
// model the profile's own when it is a full name the list does not have.
function choices(list, profile, field) {
  if (field === "effort") return list.efforts ?? [];
  const models = [...(list.models ?? [])];
  if (profile.model && !models.includes(profile.model)) models.push(profile.model);
  return models;
}

export default class AgentSettings extends View {
  init(_props, cx) {
    const given = props() ?? {};
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.list = null; // what `profile ls --json` answered
    this.values = {}; // what each setting is set to, by its key, each space's auto merge among them; none when its read failed
    this.spaces = null; // an entry for each space `space ls --json` listed, as automergeSetting() makes it; null until then, or when it failed
    this.error = null; // what went wrong last, in ocnus's words
    this.unlisted = null; // what the last read of the profiles said, when it failed
    this.busy = false; // a read or a change is running
    this.changing = false; // a change of a setting is running, which the strip's chips dim for
    this.drawn = null; // what was read, as last drawn, to redraw only on a change
    // A popup the strip opened for one of a profile's values, as
    // { profile, field }: it shows that value's choices alone, and closes
    // once one is picked.
    const pick = given.menu && given.picking;
    this.picker = Boolean(pick?.profile);
    this.picking = this.picker ? { profile: String(pick.profile), field: pick.field === "effort" ? "effort" : "model" } : null; // { profile, field } whose choices are shown
    this.only = given.menu && (given.only === "settings" || given.only === "automerge") ? given.only : null; // the popup the cog opens on a strip that shows the profiles, or the Auto merge chip with several spaces
    this.overlay = given.overlay ?? null; // the popup this copy is, to close
    this.width = null; // the strip's width in the layout's px, as last laid out
    this.seen = null; // the STAMP the strip last read at
    this.readAt = 0; // when the strip's last read started
    if (checking()) return;
    if (given.menu) {
      this.refresh(cx);
      return;
    }
    if (!given.strip) return;
    this.seen = shared(STAMP) ?? null;
    cx.timer.every(LOOK_MS, (cx) => this.look(cx));
    this.refresh(cx);
  }

  // Runs the ocnus command, stopping it after timeout milliseconds. One that
  // cannot start is tried again as the copy this mod is linked from: Herdr
  // may have been started without the user's PATH, so the first run never
  // happened. The reads run side by side, so each goes by the command it
  // tried, not by this.cmd, which another may have changed since.
  async ocnus(args, timeout = TIMEOUT_MS) {
    const tried = this.cmd;
    try {
      return await exec(tried, args, { timeout });
    } catch (e) {
      if (tried !== "ocnus") throw e;
      const link = await exec("readlink", [`${appHome()}/mods/agent-settings`]);
      const at = link.stdout.trim();
      if (link.code !== 0 || !at.endsWith(LINKED_AT)) throw e;
      this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return exec(this.cmd, args, { timeout });
    }
  }

  // Reads the profiles, the settings and the spaces, all at the same time,
  // then each space's auto merge, all at the same time. Keeps what each
  // answered; a setting whose read failed has no value until the next read,
  // and so has a space's auto merge, and the spaces are null when ocnus
  // could not list them. Keeps how many spaces it listed in the shared
  // value SPACES, for the next popup's height, setting it only when it
  // changes, since that redraws every mod. Returns what went wrong, each
  // message once, or null.
  async read() {
    const [profiles, listed, ...reads] = await Promise.all([
      this.ask(["profile", "ls", "--json"], (got) => (Array.isArray(got?.profiles) ? got : undefined)),
      this.ask(["space", "ls", "--json"], (got) => (Array.isArray(got?.spaces)
        ? got.spaces.map((one) => one?.name).filter((name) => typeof name === "string" && name !== "") : undefined)),
      ...SETTINGS.map((setting) => this.ask(setting.read, setting.value)),
    ]);
    if (profiles.got !== undefined) this.list = profiles.got;
    this.unlisted = profiles.error ?? null;
    SETTINGS.forEach((setting, i) => { this.values[setting.key] = reads[i].got; });
    const spaces = listed.got === undefined ? null : listed.got.map(automergeSetting);
    const merges = await Promise.all((spaces ?? []).map((setting) => this.ask(setting.read, setting.value)));
    for (const key of Object.keys(this.values)) if (key.startsWith("automerge:")) delete this.values[key];
    (spaces ?? []).forEach((setting, i) => { this.values[setting.key] = merges[i].got; });
    this.spaces = spaces;
    if (spaces && shared(SPACES) !== spaces.length) setShared(SPACES, spaces.length);
    const errors = [...new Set([profiles, listed, ...reads, ...merges].map((a) => a.error).filter(Boolean))];
    return errors.length ? errors.join("\n") : null;
  }

  // Runs one read, and answers { got }, what take() finds in the JSON it
  // printed, or { error }, in ocnus's words.
  async ask(args, take) {
    try {
      const r = await this.ocnus(args);
      const got = r.code === 0 ? take(parse(r.stdout)) : undefined;
      if (got !== undefined) return { got };
      return { error: r.code === 0 ? OLD_CLI : failure(r, `ocnus ${args.join(" ")}`) };
    } catch (e) {
      return { error: `Could not run ocnus: ${e?.message ?? e}` };
    }
  }

  refresh(cx) {
    if (this.busy) return;
    this.busy = true;
    this.readAt = Date.now();
    cx.spawn(async (cx) => {
      this.error = await this.read();
      this.busy = false;
      this.redraw(cx);
    });
  }

  // Draws again, unless what was read is what was drawn last: a redraw of a
  // mod redraws the whole window, and the strip reads every 30 seconds.
  redraw(cx) {
    const drawn = JSON.stringify([this.list, this.values, this.error, this.unlisted, this.spaces?.map((one) => one.space) ?? null]);
    if (drawn === this.drawn) return;
    this.drawn = drawn;
    cx.notify();
  }

  // The strip's look, every LOOK_MS: it reads again when a change was made
  // since its last read, from any copy, or when READ_MS has gone by, unless
  // a read is running or nobody can see the window.
  look(cx) {
    if (this.busy || window()?.visible === false) return;
    const stamp = shared(STAMP) ?? null;
    if (stamp === this.seen && Date.now() - this.readAt < READ_MS) return;
    this.seen = stamp;
    this.refresh(cx);
  }

  // A change was made: every copy that reads, the strip among them, sees a
  // new STAMP and reads again.
  changed() {
    setShared(STAMP, (Number(shared(STAMP)) || 0) + 1);
  }

  // Sets one value with ocnus, then reads the profiles and the settings
  // again, so what is shown is what the file now holds. A popup the strip
  // opened for the value closes instead, once the value is set, or at once
  // when it is set to it already, and the strip reads it.
  set(profile, field, value, cx) {
    if (!this.picker) this.picking = null;
    if (this.busy || profile[field] === value) {
      if (this.picker && !this.busy) closeOverlay(this.overlay);
      else cx.notify();
      return;
    }
    this.busy = true;
    cx.notify();
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(["profile", "set", profile.name, field, value]);
        if (r.code !== 0) failed = failure(r, "ocnus profile set");
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      if (!failed) this.changed();
      if (!failed && this.picker) {
        this.busy = false;
        closeOverlay(this.overlay);
        return;
      }
      const unread = await this.read();
      this.error = failed ?? unread;
      this.busy = false;
      this.drawn = null;
      this.redraw(cx);
    });
  }

  // Sets a setting to one of its values with its command, given the
  // setting's own timeout when it has one, then reads everything again, as
  // set() does, so what is shown is what ocnus now says. What ocnus refuses
  // from the strip's chips shows in a notification, in its words, since the
  // strip has no room for the popup's line of error.
  toggle(setting, to, cx) {
    if (this.busy || this.values[setting.key] === undefined || this.values[setting.key] === to.is) return;
    this.busy = true;
    this.changing = true;
    cx.notify();
    cx.spawn(async (cx) => {
      let failed = null;
      try {
        const r = await this.ocnus(to.set, setting.timeout);
        if (r.code !== 0) failed = failure(r, `ocnus ${to.set.join(" ")}`);
      } catch (e) {
        failed = `Could not run ocnus: ${e?.message ?? e}`;
      }
      if (!failed) this.changed();
      if (failed && props()?.strip) notify({ title: "Ocnus settings", body: failed, level: "error" });
      const unread = await this.read();
      this.error = failed ?? unread;
      this.busy = false;
      this.changing = false;
      this.drawn = null;
      this.redraw(cx);
    });
  }

  render() {
    if (checking()) {
      // Every face, so that a check draws each of them once: the tab bar's
      // button; the strip with the profiles and the chips, with no space,
      // with one, with three, with one of three unread, and with two
      // settings unread and the spaces unlisted, with the profiles, with the
      // cog alone, and with what ocnus said when it could not read them; the
      // popup, with a refusal, with a profile's choices and a read going on,
      // with the rebuild approval and the tests setting unread, with three
      // spaces, one unread, with the settings alone, as the strip opens it
      // for one value, and with the spaces alone, as the Auto merge chip
      // opens it.
      const { rebuild: _rebuild, tests: _unread, ...some } = SAMPLE.values;
      const { "automerge:web": _web, ...spaceUnread } = SAMPLE.values;
      const one = SAMPLE.spaces.slice(0, 1).map(automergeSetting);
      const three = SAMPLE.spaces.map(automergeSetting);
      const strip = (s, shown, key) => div().w(need(shown) + 40).h(121).flex_none().child(this.strip(s, shown, key));
      const popup = (s, key, high = HEIGHT(shownSpaces(s.spaces?.length ?? 0))) => div().w(WIDTH).h(high).flex_none().child(this.menu(s, key));
      return v_flex().size_full()
        .child(div().h(42).child(this.bar()))
        .child(strip({ list: SAMPLE, values: SAMPLE.values, spaces: [], busy: false, error: null }, "wide", "strip-wide"))
        .child(strip({ list: SAMPLE, values: SAMPLE.values, spaces: one, busy: false, error: null }, "wide", "strip-one"))
        .child(strip({ list: SAMPLE, values: SAMPLE.values, spaces: three, busy: false, error: null }, "wide", "strip-spaces"))
        .child(strip({ list: SAMPLE, values: spaceUnread, spaces: three, busy: false, error: null }, "wide", "strip-space-unread"))
        .child(strip({ list: SAMPLE, values: some, spaces: null, busy: false, error: null }, "wide", "strip-unread"))
        .child(strip({ list: SAMPLE, error: null }, "medium", "strip"))
        .child(strip({ list: SAMPLE, error: null }, "narrow", "strip-narrow"))
        .child(strip({ list: null, error: "A sample of what ocnus says when it cannot read the profiles." }, "medium", "strip-error"))
        .child(strip({ list: null, error: null }, "medium", "strip-reading"))
        .child(popup({ list: SAMPLE, values: SAMPLE.values, error: "A sample of what ocnus says when it refuses.\nAnd a second thing it said.", picking: null, busy: false }, "rows"))
        .child(popup({ list: SAMPLE, values: SAMPLE.values, error: null, picking: { profile: "reviewer", field: "model" }, busy: true }, "pick"))
        .child(popup({ list: SAMPLE, values: some, error: null, picking: null, busy: true }, "busy"))
        .child(popup({ list: SAMPLE, values: spaceUnread, spaces: three, error: null, picking: null, busy: false }, "spaces"))
        .child(popup({ list: SAMPLE, values: SAMPLE.values, error: null, picking: null, busy: false, only: "settings" }, "settings"))
        .child(popup({ list: SAMPLE, values: SAMPLE.values, error: "A sample of a refusal.", picking: { profile: "build", field: "effort" }, busy: false, picker: true }, "picker"))
        .child(popup({ list: SAMPLE, values: SAMPLE.values, spaces: three, error: null, picking: null, busy: false, only: "automerge" }, "automerge", MERGE_HEIGHT(3)));
    }
    const given = props() ?? {};
    if (given.menu) return this.menu(this, "menu");
    if (given.strip) return this.strip({ list: this.list, values: this.values, busy: this.changing, error: this.unlisted, spaces: this.spaces }, face(this.width), "strip");
    return this.bar();
  }

  // The tab bar's end, on default: the button at its right, drawn as the tab
  // bar is.
  bar() {
    const t = theme();
    return h_flex().size_full().px(10).items_center().justify_end().bg(t.chrome).border_b(1).border_color(t.border)
      .child(this.button());
  }

  // The button, at the right end of the tab bar, drawn as the tab bar is: a
  // cog, which takes the colour of the text around it. On vibe's banner
  // strip it is drawn the same, at the strip's right end, in the middle of
  // its height, at the width fit.js counts it.
  button() {
    const t = theme();
    return h_flex().id("agent-settings").h(26).px(8).gap(6).flex_none().items_center().rounded(6)
      .when(Boolean(props()?.strip), (el) => el.w(STRIP.cog).justify_center())
      .text_size(12).text_color(t.muted).tooltip("Open ocnus's settings")
      .accessibility_label("Open ocnus's settings")
      .hover((s) => s.bg(t.hover).text_color(t.foreground))
      .on_click(() => openOverlay(this.popup()))
      .child(svg("mods/agent-settings/cog.svg").size(14).flex_none())
      .child(div().text_color(t.dim).child("▾"));
  }

  // The popup the cog opens: every row, or on a strip that shows the
  // profiles, the settings alone, since the profiles are in the strip. A
  // strip that shows the chips too has no cog. Either has room for the rows
  // of as many spaces as the last read of any copy listed, as SPACES holds,
  // or of one before any has read.
  popup() {
    const spaces = shownSpaces(shared(SPACES));
    if (props()?.strip && face(this.width) === "medium") {
      return { mod: "agent-settings", kind: "popup", width: WIDTH, height: SETTINGS_HEIGHT(spaces), props: { menu: true, only: "settings" } };
    }
    return { mod: "agent-settings", kind: "popup", width: WIDTH, height: HEIGHT(spaces), props: { menu: true } };
  }

  // The banner strip's face, on vibe: the rest of the strip, right of the
  // Ocnus banner, on the same chrome with the same line under it, so that the
  // strip reads as one bar. Medium is a line after the banner, a row for each
  // profile and the cog at the right end; wide is medium's line and rows,
  // then a second line and a chip for each setting, and no cog; narrow is the
  // cog alone. The strip's width, which picks the face, is measured here:
  // Herdr gives it in window px, which the zoom turns into the layout's.
  //   s      what to draw: { list, values, busy, error, spaces }, where
  //          values is what each setting is set to, by its key, busy is true
  //          while a change of one is running, error is what ocnus said when
  //          it could not read the profiles, and spaces is each space's entry,
  //          as automergeSetting() makes it, or null when ocnus could not
  //          list them
  //   shown  the face, as fit.js's face() gives it
  //   key    what the ids in it start with
  strip(s, shown, key) {
    const t = theme();
    const profiles = s.list?.profiles ?? [];
    const medium = shown === "medium";
    const wide = shown === "wide";
    // In place of the rows: what ocnus said, on one line, whole on hover, or
    // that the first read is going on.
    let rows = v_flex().w(ROWS).flex_none().gap(STRIP.rowGap).children(profiles.map((p) => this.stripRow(p, key, t)));
    if (s.error) {
      const line = s.error.split("\n").join(" ");
      rows = div().id(`${key}-error`).w(ROWS).flex_none().truncate().text_color(t.blocked).tooltip(s.error).child(line);
    } else if (!s.list) {
      rows = div().w(ROWS).flex_none().truncate().text_color(t.dim).child("Reading…");
    }
    return h_flex().id(`${key}-root`).size_full().pr(STRIP.end).items_center().overflow_hidden()
      .text_size(12).bg(t.chrome).border_b(1).border_color(t.border)
      .on_size_change((size, cx) => {
        const width = size.width / (Number(settings().zoom) || 1);
        const was = face(this.width);
        this.width = width;
        if (face(width) !== was) cx.notify();
      })
      .when(medium || wide, (el) => el
        .child(div().w(STRIP.line).h(tall(Math.max(1, profiles.length))).flex_none().bg(t.border))
        .child(div().w(STRIP.margin).flex_none())
        .child(rows)
        .child(div().w(STRIP.margin).flex_none()))
      .when(wide, (el) => el
        .child(div().w(STRIP.line).h(GRID_TALL).flex_none().bg(t.border))
        .child(div().w(STRIP.margin).flex_none())
        .child(this.grid(s, key, t)))
      .child(div().flex_1())
      .when(!wide, (el) => el.child(this.button()));
  }

  // The chips, on a wide strip: one for each setting, in SETTINGS' order,
  // then the Auto merge chip, unless there is no space, in rows of
  // STRIP.columns.
  grid(s, key, t) {
    const chips = SETTINGS.map((setting) => this.chip(setting, s.values?.[setting.key], s.busy, key, t));
    const merge = mergeChip(Array.isArray(s.spaces) ? s.spaces.map((one) => ({ name: one.space, value: s.values?.[one.key] })) : null);
    if (merge) chips.push(this.mergeChipOf(merge, s, key, t));
    const rows = Math.ceil(chips.length / STRIP.columns);
    return v_flex().w(GRID).h(GRID_TALL).flex_none().gap(STRIP.chipGap)
      .children(Array.from({ length: rows }, (_, i) => h_flex().flex_none().gap(STRIP.chipGap)
        .children(chips.slice(i * STRIP.columns, (i + 1) * STRIP.columns))));
  }

  // A setting's chip: its short name, then the value it is set to, marked as
  // the popup marks it, and what the setting does on hover, as in the popup.
  // A click sets it to its other value. With no value, when ocnus could not
  // read it, it shows "—", dimmed, and cannot be clicked; while a change is
  // going on, none can.
  chip(setting, current, busy, key, t) {
    const now = setting.values.find((v) => v.is === current);
    const other = setting.values.find((v) => v.is !== current);
    const known = Boolean(now);
    return h_flex().id(`${key}-chip-${setting.key}`).w(STRIP.chip).h(STRIP.chipRow).flex_none().px(STRIP.chipPad).gap(STRIP.chipInGap)
      .items_center().rounded(5).border_1().border_color(t.input).bg(t.raised).text_size(11)
      .tooltip(setting.hint)
      .when(busy || !known, (el) => el.opacity(0.5))
      .when(known && !busy, (el) => el.cursor_pointer().hover((h) => h.bg(t.hover))
        .on_click((_e, cx) => this.toggle(setting, other, cx)))
      .child(div().flex_1().min_w(0).truncate().text_color(t.muted).child(setting.chip))
      .child(div().flex_none().px(STRIP.valuePad).rounded(3).text_color(t.foreground)
        .when(known, (el) => el.bg(t.selected))
        .child(known ? now.short ?? now.label : "—"));
  }

  // The Auto merge chip, drawn as a setting's chip is, from what mergeChip()
  // made of the spaces: its name, then on or off for one space, how many have
  // it on for several, or "—" when that cannot be told, which is dimmed, as
  // is every chip while a change is going on. A click does what mergeChip()
  // says, unless a change is going on.
  mergeChipOf(merge, s, key, t) {
    return h_flex().id(`${key}-chip-automerge`).w(STRIP.chip).h(STRIP.chipRow).flex_none().px(STRIP.chipPad).gap(STRIP.chipInGap)
      .items_center().rounded(5).border_1().border_color(t.input).bg(t.raised).text_size(11)
      .tooltip(merge.hint)
      .when(s.busy || !merge.known, (el) => el.opacity(0.5))
      .when(Boolean(merge.click) && !s.busy, (el) => el.cursor_pointer().hover((h) => h.bg(t.hover))
        .on_click((_e, cx) => this.mergeClick(merge, s.spaces, cx)))
      .child(div().flex_1().min_w(0).truncate().text_color(t.muted).child(merge.chip))
      .child(div().flex_none().px(STRIP.valuePad).rounded(3).text_color(t.foreground)
        .when(merge.known, (el) => el.bg(t.selected))
        .child(merge.shows));
  }

  // A click on the Auto merge chip: with one space, sets it to its other
  // value, as a setting's chip does, and says what ocnus refuses in a
  // notification; with several, opens the popup with a row for each space
  // at the pointer, tall enough for their rows, up to shownSpaces()' cap.
  mergeClick(merge, spaces, cx) {
    if (merge.click === "toggle") {
      this.toggle(spaces[0], spaces[0].values.find((v) => v.is === merge.to), cx);
      return;
    }
    if (merge.click !== "popup") return;
    openOverlay({
      mod: "agent-settings", kind: "popup", width: WIDTH, height: MERGE_HEIGHT(shownSpaces(spaces.length)),
      props: { menu: true, only: "automerge" },
    });
  }

  // A profile's row in the strip: its name, with what starts on it on
  // hover, then its model and its effort, each a box that opens the popup
  // with its choices.
  stripRow(p, key, t) {
    return h_flex().id(`${key}-${p.name}`).h(STRIP.row).flex_none().gap(STRIP.gap).items_center()
      .child(div().id(`${key}-${p.name}-name`).w(STRIP.name).flex_none().truncate().text_color(t.foreground)
        .tooltip(p.for ? `Runs ${p.for}` : p.name).child(p.name))
      .child(this.box(p, "model", STRIP.model, STRIP.row, false, key, t, () => this.pick(p, "model")))
      .child(this.box(p, "effort", STRIP.effort, STRIP.row, false, key, t, () => this.pick(p, "effort")));
  }

  // Opens the popup at the pointer, which is on the box clicked, with the
  // choices for one of a profile's values.
  pick(p, field) {
    const count = choices(this.list ?? {}, p, field).length;
    openOverlay({
      mod: "agent-settings", kind: "popup", width: PICK_WIDTH, height: pickHeight(count),
      props: { menu: true, picking: { profile: p.name, field } },
    });
  }

  // The popup: a row for each profile, then one for each setting and one
  // for each space, the settings and the spaces alone, the spaces alone, or
  // the choices for one of a profile's values.
  //   s     what to draw: { list, values, spaces, error, picking, busy, only,
  //         picker }, where spaces is each space's entry, as
  //         automergeSetting() makes it, only is "settings" for the
  //         settings and the spaces alone, and "automerge" for the spaces
  //         alone, and picker is true when the strip opened it for one value
  //   key   what the ids in it start with
  menu(s, key) {
    const t = theme();
    const profiles = s.list?.profiles ?? [];
    const picked = s.picking && profiles.find((p) => p.name === s.picking.profile);
    const alone = s.only === "settings";
    const merges = s.only === "automerge";
    const title = picked ? `${picked.name}: ${s.picking.field}` : merges ? "Auto merge" : "Ocnus settings";
    const header = h_flex().h(ROW).flex_none().px(8).gap(8).items_center()
      .when(Boolean(picked) && !s.picker, (el) => el.child(div().id(`${key}-back`).flex_none().px(4).rounded(4)
        .text_color(t.muted).cursor_pointer().hover((h) => h.bg(t.hover).text_color(t.foreground))
        .on_click((_e, cx) => { this.picking = null; cx.notify(); })
        .child("‹")))
      .child(div().flex_1().min_w(0).truncate().text_color(t.foreground).font_medium().child(title))
      .child(div().flex_none().text_size(11).text_color(t.dim)
        .child(s.busy ? "Saving…" : picked || alone || merges ? "" : "model · effort"));
    const items = [];
    if (picked) {
      const current = picked[s.picking.field];
      for (const value of choices(s.list, picked, s.picking.field)) {
        const on = value === current;
        items.push(h_flex().id(`${key}-choice-${value}`).h(ROW).flex_none().px(8).gap(8).items_center().rounded(4)
          .cursor_pointer().hover((h) => h.bg(t.hover))
          .on_click((_e, cx) => this.set(picked, s.picking.field, value, cx))
          .child(div().w(12).flex_none().text_color(t.accent).child(on ? "✓" : ""))
          .child(div().flex_1().min_w(0).truncate().text_color(on ? t.foreground : t.muted).child(value)));
      }
    } else if (!s.list && !s.error) {
      items.push(div().px(8).py(6).text_color(t.dim).child("Loading…"));
    } else if (s.picker) {
      // Opened for one value, which ocnus could not list: what it said, below.
    } else {
      if (!alone && !merges) {
        for (const p of profiles) items.push(this.row(p, s.busy, key, t));
        items.push(div().h(1).flex_none().mx(8).my(4).bg(t.border));
      }
      if (!merges) for (const setting of SETTINGS) items.push(this.settingRow(setting, s.values?.[setting.key], s.busy, key, t));
      for (const setting of s.spaces ?? []) items.push(this.settingRow(setting, s.values?.[setting.key], s.busy, key, t));
    }
    if (s.error) {
      items.push(v_flex().id(`${key}-error`).mt(6).px(8).py(4).gap(4).text_size(11.5).text_color(t.blocked)
        .children(s.error.split("\n").map((line) => div().whitespace_normal().child(line))));
    }
    return v_flex().size_full().min_h(0).p(4).bg(t.popover).text_size(12)
      .child(header)
      .child(v_flex().id(`${key}-body`).flex_1().min_h(0).gap(1).overflow_y_scrollbar().children(items));
  }

  // A profile's row: its name, and its model and effort, each a button that
  // shows the choices for it.
  row(p, busy, key, t) {
    const open = (field) => (_e, cx) => { this.picking = { profile: p.name, field }; cx.notify(); };
    return h_flex().id(`${key}-${p.name}`).h(ROW).flex_none().px(8).gap(6).items_center()
      .child(div().id(`${key}-${p.name}-name`).flex_1().min_w(0).truncate().text_color(t.foreground)
        .tooltip(p.for ? `Runs ${p.for}` : p.name).child(p.name))
      .child(this.box(p, "model", 128, 22, busy, key, t, open("model")))
      .child(this.box(p, "effort", 74, 22, busy, key, t, open("effort")));
  }

  // The box of one of a profile's values, in the popup or in the strip: the
  // value, then a ▾, which a click opens the choices of, unless a change is
  // going on.
  box(p, field, width, height, busy, key, t, open) {
    return h_flex().id(`${key}-${p.name}-${field}`).w(width).h(height).flex_none().px(7)
      .items_center().rounded(5).border_1().border_color(t.input).bg(t.raised).text_color(t.foreground)
      .when(busy, (el) => el.opacity(0.5))
      .when(!busy, (el) => el.cursor_pointer().hover((h) => h.bg(t.hover)).on_click(open))
      .child(div().flex_1().min_w(0).truncate().child(p[field]))
      .child(div().flex_none().text_color(t.dim).child("▾"));
  }

  // A setting's row: its name, which says what it does on hover, and its two
  // values side by side, the one it is set to marked. A click on the other
  // sets it. With no value, when ocnus could not read it, neither is
  // marked and neither can be clicked.
  settingRow(setting, current, busy, key, t) {
    const known = current !== undefined;
    const choice = (v) => {
      const on = known && v.is === current;
      return div().id(`${key}-${setting.key}-${v.label}`).flex_1().h_full().flex().items_center().justify_center()
        .rounded(3).text_color(on ? t.foreground : t.muted)
        .when(on, (el) => el.bg(t.selected))
        .when(known && !on && !busy, (el) => el.cursor_pointer().hover((h) => h.bg(t.hover).text_color(t.foreground))
          .on_click((_e, cx) => this.toggle(setting, v, cx)))
        .child(v.label);
    };
    return h_flex().id(`${key}-${setting.key}`).h(ROW).flex_none().px(8).gap(6).items_center()
      .child(div().id(`${key}-${setting.key}-name`).flex_1().min_w(0).truncate().text_color(t.foreground)
        .tooltip(setting.hint).child(setting.name))
      .child(h_flex().w(SWITCH).h(22).flex_none().p(2).gap(2).rounded(5).border_1().border_color(t.input).bg(t.raised)
        .when(busy || !known, (el) => el.opacity(0.5))
        .children(setting.values.map(choice)));
  }
}

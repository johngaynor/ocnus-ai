// The gym: every agent running in Herdr, in any space, as a pixel-art lifter
// on one open gym floor, ported from agent-gym (gaynor-agent/agent-gym,
// mods/agent-gym, at 1af39a2). The gym layout places it, and showcase does.
//
// It reads Herdr's agents(), the ocnus labels of their terminals from
// terminals(), and the questions that wait on you from `ocnus task asks --all
// --json`, the one command it runs, and writes nothing. It is look only:
// nothing on it can be clicked. Who lifts, who waits on you, who is done and
// where each lifter stands is worked out in lifters.js, which the tests run
// with node. None of it needs agent-gym's hooks.

import { View, div } from "gpui-kit";
import { agents, appHome, checking, exec, terminals, window as appWindow } from "herdr";
import { C } from "./kit.js";
import { liftersOf, labelsOf, waitingOf } from "./lifters.js";
import { floor3d, CORE, newGym3dState } from "./floor.js";
import { META } from "./gym3d-data.js";

// How often the clock looks whether the floor has changed by itself: a lift
// frame turning, or a car or a lifter moving on as it arrives. It redraws
// only then, since every redraw of a mod redraws the whole window: a floor
// where nobody lifts or arrives is redrawn only when agents() changes, which
// Herdr redraws a mod for by itself.
const TICK_MS = 200;

// How often the questions are read again, at the most: a lifter shows a
// question within this, and within a tick of an agent's status changing.
const READ_MS = 3000;
const TIMEOUT_MS = 10000;
// Where this mod is linked from in an ocnus checkout, for the PATH fallback.
const LINKED_AT = "/herdr/mods/gym";

// What a failed command said, without the name it starts its errors with.
const said = (r) => (r.stderr || r.stdout).trim().replace(/^ocnus: /, "");
// An ocnus from before `task asks --all --json` answers with its usage line.
const OLD_CLI = "This ocnus is too old for the gym's questions. Run: ocnus update";
const failure = (r) => {
  const text = said(r);
  return text.startsWith("usage:") ? OLD_CLI : text || "ocnus task asks failed";
};
const parse = (text) => {
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
};

// Each agent's address and status, to read the questions again at once when
// one changes.
const statusesOf = (list) => JSON.stringify((Array.isArray(list) ? list : []).map((a) => [a?.address, a?.status]));

// What `herdr-app check` draws, so that the mod-check skill's spec diff shows
// the floor: a lifter in each state, on a card and on none, every machine
// taken, every lobby seat taken, and three more waiting outside. Every third
// lifter is on a card, and two of the cards have a question waiting.
const SAMPLE_STATUS = ["working", "blocked", "done", "idle"];
const SAMPLE_AGENTS = Array.from({ length: META.stations.length + META.seats.length + 3 }, (_, i) => ({
  address: `sample-${i + 1}`,
  status: SAMPLE_STATUS[i % SAMPLE_STATUS.length],
}));
const SAMPLE_LABELS = new Map(
  SAMPLE_AGENTS.filter((_, i) => i % 3 === 0).map((a, k) => [a.address, { "ocnus.space": "sample", "ocnus.card": `LAB-${101 + k}` }]),
);
const SAMPLE = liftersOf(SAMPLE_AGENTS, SAMPLE_LABELS, new Set(["sample/LAB-101", "sample/LAB-104"]));
// And the line a failed read of the questions shows at the floor's foot.
const SAMPLE_ERROR = "Could not run ocnus: a sample of the line a failed read shows";

export default class Gym extends View {
  init(_p, cx) {
    this.g3 = newGym3dState();
    this.size = { width: 1280, height: 800 };
    this.cmd = "ocnus"; // the one on PATH, until that cannot start
    this.waiting = new Set(); // the cards with a question waiting, as space/card, from the last read that worked
    this.error = null; // what ocnus said when the last read failed
    this.busy = false;
    this.readAt = 0;
    this.statuses = null; // each agent's status when the questions were read
    if (checking()) return;
    // Only while the window is shown, and only once the floor has changed.
    cx.timer.every(TICK_MS, (cx) => {
      if (appWindow()?.visible === false) return;
      this.look(cx);
      if (Date.now() >= this.g3.next) cx.notify();
    });
    this.look(cx);
  }

  // Runs the ocnus command, as the Needs you mod's ocnus() does. One that
  // cannot run is tried again as the copy this mod is linked from: Herdr may
  // have been started without the user's PATH. It only reads, so twice is safe.
  async ocnus(args) {
    try {
      return await exec(this.cmd, args, { timeout: TIMEOUT_MS });
    } catch (e) {
      if (this.cmd !== "ocnus") throw e;
      const link = await exec("readlink", [`${appHome()}/mods/gym`]);
      const at = link.stdout.trim();
      if (link.code !== 0 || !at.endsWith(LINKED_AT)) throw e;
      this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;
      return exec(this.cmd, args, { timeout: TIMEOUT_MS });
    }
  }

  // Read the questions that wait on you again, every READ_MS, and at once
  // when an agent's status has changed, but only while the window is shown
  // and no read is going. A read that fails keeps the last one that worked,
  // and the floor says what ocnus said at its foot. A redraw of a mod redraws
  // the whole window, so the floor is redrawn only when what it read changed.
  look(cx) {
    if (this.busy || appWindow()?.visible === false) return;
    const statuses = statusesOf(agents());
    if (statuses === this.statuses && Date.now() - this.readAt < READ_MS) return;
    this.busy = true;
    this.statuses = statuses;
    cx.spawn(async (cx) => {
      let waiting = this.waiting;
      let error = null;
      try {
        const r = await this.ocnus(["task", "asks", "--all", "--json"]);
        const got = r.code === 0 ? waitingOf(parse(r.stdout)) : null;
        if (got) waiting = got;
        else error = r.code === 0 ? OLD_CLI : failure(r);
      } catch (e) {
        error = `Could not run ocnus: ${e?.message ?? e}`;
      }
      this.readAt = Date.now();
      this.busy = false;
      const changed = error !== this.error || [...waiting].sort().join(" ") !== [...this.waiting].sort().join(" ");
      this.waiting = waiting;
      this.error = error;
      if (changed) cx.notify();
    });
  }

  render() {
    const sample = checking();
    const lifters = sample ? SAMPLE : liftersOf(agents(), labelsOf(terminals()), this.waiting);
    const fw = Math.max(1, this.size.width);
    const fh = Math.max(1, this.size.height);
    // The scale that shows the building and the street whole; the city around them fills the rest.
    const S = Math.max(1, Math.min(fw / CORE.w, fh / CORE.h));
    return div()
      .id("root")
      .size_full()
      .bg(C.window)
      .overflow_hidden()
      .on_size_change((size, cx) => {
        this.size = size;
        cx.notify();
      })
      .child(floor3d(S, lifters, { now: sample ? 0 : Date.now(), g3: this.g3, sample, error: sample ? SAMPLE_ERROR : this.error }, fw, fh));
  }
}

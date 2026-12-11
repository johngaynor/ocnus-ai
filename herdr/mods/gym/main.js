// The gym: every agent running in Herdr, in any space, as a pixel-art lifter
// on one open gym floor, ported from agent-gym (gaynor-agent/agent-gym,
// mods/agent-gym, at 1af39a2). The gym layout places it, and showcase does.
//
// It reads Herdr's agents() alone, runs no command and writes nothing. It is
// look only: nothing on it can be clicked. Who lifts and where each lifter
// stands is worked out in lifters.js, which the tests run with node.

import { View, div } from "gpui-kit";
import { agents, checking, window as appWindow } from "herdr";
import { C } from "./kit.js";
import { liftersOf } from "./lifters.js";
import { floor3d, CORE, newGym3dState } from "./floor.js";
import { META } from "./gym3d-data.js";

// How often the clock looks whether the floor has changed by itself: a lift
// frame turning, or a car or a lifter moving on as it arrives. It redraws
// only then, since every redraw of a mod redraws the whole window: a floor
// where nobody lifts or arrives is redrawn only when agents() changes, which
// Herdr redraws a mod for by itself.
const TICK_MS = 200;

// What `herdr-app check` draws, so that the mod-check skill's spec diff shows
// the floor: lifters working and standing, every machine taken, every lobby
// seat taken, and three more waiting outside.
const SAMPLE = Array.from({ length: META.stations.length + META.seats.length + 3 }, (_, i) => ({
  address: `sample-${i + 1}`,
  working: i % 3 !== 2,
}));

export default class Gym extends View {
  init(_p, cx) {
    this.g3 = newGym3dState();
    this.size = { width: 1280, height: 800 };
    if (checking()) return;
    // Only while the window is shown, and only once the floor has changed.
    cx.timer.every(TICK_MS, (cx) => {
      if (appWindow()?.visible === false) return;
      if (Date.now() >= this.g3.next) cx.notify();
    });
  }

  render() {
    const sample = checking();
    const lifters = sample ? SAMPLE : liftersOf(agents());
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
      .child(floor3d(S, lifters, { now: sample ? 0 : Date.now(), g3: this.g3, sample }, fw, fh));
  }
}

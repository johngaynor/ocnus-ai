// Live memory use, drawn as a scrolling history like the CPU mod's, which it
// sits above: memory used out of the Mac's total, a bar a reading whose
// colour is macOS's memory pressure, what the claude processes hold, and the
// swap in use. While macOS's file-event daemon, fseventsd, holds more than a
// GB, a warning that says so, and how to free it, takes the place of the
// figures and the history, which is too narrow for it alone.
//
// macOS only. It reads what macOS's own sysctl, vm_stat and ps print, and
// the claude processes' footprints, which it asks the kernel for through
// perl, and nothing that the host's recorder keeps, so it shows the same
// whether recording is on or off. What fseventsd holds it reads with top,
// every 30 seconds, since perl may not read a root process's footprint.
// What a reading is worked out from, and how, is in reading.js, which the
// tests run with node.
import { View, div } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { exec, theme, window, checking, settings } from "herdr";
import { GB, claudePids, reading, share, gb, outOf, fseventsdPid, topBytes, warning } from "./reading.js";

const SAMPLE_MS = 2000; // one reading every two seconds
const TIMEOUT_MS = 10000;
const BAR = 3; // px per reading
const GAP = 1;
const KEEP = 600; // readings kept, enough for a very wide panel
const HEIGHT = 64; // the block's own, as the layout gives it
// top costs about 0.6 s of CPU, against a few milliseconds for a reading, so
// what fseventsd holds is read once every 30 seconds, which still warns
// within a minute of it passing a GB.
const TOP_MS = 30000;

// `herdr-app check` draws the mod once, and a reading there would run
// macOS's tools for nothing. It draws these instead: a reading at each
// pressure, so that a bar of each colour is drawn.
const SAMPLE = [
  { total: 16 * GB, used: 9.4 * GB, pressure: "normal", swap: 0, claude: 3.3 * GB },
  { total: 16 * GB, used: 13.1 * GB, pressure: "warning", swap: 1.5 * GB, claude: 4.2 * GB },
  { total: 16 * GB, used: 15.2 * GB, pressure: "critical", swap: 6 * GB, claude: 4.4 * GB },
];
// And what a runaway fseventsd holds, so that the warning is drawn too.
const FSEVENTSD_SAMPLE = 20.1 * GB;

// What a tool printed, or nothing when it could not be run or took too long.
// reading.js then says which tool gave no reading, in a line short enough to
// show whole, which Herdr's own words for a tool that is not there are not.
const printed = (run) => run.then((r) => r.stdout, () => "");

// What perl runs, given the claude pids, to read each one's physical
// footprint, the figure Activity Monitor's Memory column shows, which holds
// what macOS has compressed or swapped out of it. It asks the kernel with
// the proc_info syscall (336) for the pid's resource usage
// (PROC_INFO_CALL_PIDRUSAGE, 9) in its first form (RUSAGE_INFO_V0, 0): 96
// bytes, a 16-byte uuid, then ten unsigned 64-bit counts, of which
// ri_phys_footprint is the eighth. It prints `<pid> <bytes>` for each pid it
// could read, and nothing for one that has ended or that it may not read,
// such as another user's. One perl for all of them costs a few milliseconds
// of CPU, where top or footprint would cost a third of a second or more.
const FOOTPRINT = String.raw`for (@ARGV) { my $b = "\0" x 96; print "$_ ", unpack("Q", substr($b, 72, 8)), "\n" if syscall(336, 9, $_ + 0, 0, 0, $b, 0) == 0 }`;

export default class Memory extends View {
  init(_props, cx) {
    this.samples = [];
    this.busy = false;
    this.error = null;
    this.graph = { width: 240, height: 40 };
    // fseventsd's pid, from the last ps, what it holds, in bytes, or null
    // while that is not known, and whether top is reading it now.
    this.pid = null;
    this.fseventsd = null;
    this.watching = false;
    if (checking()) return;
    cx.timer.every(SAMPLE_MS, (cx) => this.sample(cx));
    cx.timer.every(TOP_MS, (cx) => this.watch(cx));
    this.sample(cx);
  }

  sample(cx) {
    // Skip while a reading is in flight or nobody can see the window.
    if (this.busy || window()?.visible === false) return;
    this.busy = true;
    cx.spawn(async (cx) => {
      try {
        const [sysctl, vmStat, ps] = await Promise.all([
          printed(exec("/usr/sbin/sysctl", ["hw.memsize", "kern.memorystatus_vm_pressure_level", "vm.swapusage"], { timeout: TIMEOUT_MS })),
          printed(exec("/usr/bin/vm_stat", [], { timeout: TIMEOUT_MS })),
          printed(exec("/bin/ps", ["-axc", "-o", "pid=,comm="], { timeout: TIMEOUT_MS })),
        ]);
        this.pid = fseventsdPid(ps);
        // With no claude process, there is no footprint to read.
        const pids = claudePids(ps);
        const footprints = pids.length
          ? await printed(exec("/usr/bin/perl", ["-e", FOOTPRINT, ...pids], { timeout: TIMEOUT_MS }))
          : "";
        const r = reading(sysctl, vmStat, ps, footprints);
        if (r.reason) {
          this.error = r.reason;
        } else {
          this.samples.push(r);
          if (this.samples.length > KEEP) this.samples.shift();
          this.error = null;
        }
      } catch (e) {
        this.error = String(e?.message ?? e);
      }
      this.busy = false;
      cx.notify();
    });
  }

  // Read what fseventsd holds with top, the one tool that reads a root
  // process's footprint without root: its MEM, compressed memory included.
  // Skip while top is still reading or nobody can see the window. With no
  // fseventsd in the last ps, what it holds is not known.
  watch(cx) {
    if (this.watching || window()?.visible === false) return;
    const pid = this.pid;
    if (pid == null) {
      this.fseventsd = null;
      cx.notify();
      return;
    }
    this.watching = true;
    cx.spawn(async (cx) => {
      const top = await printed(exec("/usr/bin/top", ["-l", "1", "-pid", pid, "-stats", "pid,mem"], { timeout: TIMEOUT_MS }));
      this.fseventsd = topBytes(top, pid);
      this.watching = false;
      cx.notify();
    });
  }

  render() {
    if (checking()) {
      // Each face, so that a check draws each of them once: the figures
      // beside a bar of each colour, the line that takes the figures' place
      // when there is no reading, and the warning that takes the place of
      // both while fseventsd has run away.
      return v_flex().size_full()
        .child(div().h(HEIGHT).child(this.face(SAMPLE, null, null, "sample")))
        .child(div().h(HEIGHT).child(this.face([], "no reading from sysctl", null, "none")))
        .child(div().h(HEIGHT).child(this.face(SAMPLE, null, FSEVENTSD_SAMPLE, "runaway")));
    }
    return this.face(this.samples, this.error, this.fseventsd, "memory");
  }

  // The readout, and the history beside it, or the warning in their place.
  //   samples     the readings to draw, the newest last
  //   error       why there is no reading now, or null
  //   fseventsd   what fseventsd holds, in bytes, or null
  //   key         what the ids in it start with
  face(samples, error, fseventsd, key) {
    const t = theme();
    // Activity Monitor's colours for memory pressure. A reading whose
    // pressure could not be read has none of them.
    const colors = { normal: t.ansi2, warning: t.ansi3, critical: t.ansi1 };
    // With no reading now, the last one's figures would be stale.
    const last = error ? null : samples.at(-1);

    const fit = Math.max(1, Math.floor(this.graph.width / (BAR + GAP)));
    const shown = samples.slice(-fit);
    const h = Math.max(1, this.graph.height);

    const readout = v_flex().flex_none().w(132).gap(2).justify_center()
      .child(h_flex().gap(8).items_end()
        .child(div().text_size(11).text_color(t.muted).child("MEM"))
        .child(div().text_size(20).font_semibold().text_color(t.foreground).child(last ? gb(last.used) : "–"))
        .when(Boolean(last), (el) => el.child(div().text_size(11).text_color(t.muted).child(outOf(last.total)))))
      .child(error
        ? div().text_size(11).text_color(t.blocked).truncate().child(error)
        : h_flex().gap(10).text_size(11).text_color(t.muted)
            .child(div().child(last ? `claude ${gb(last.claude)}` : "claude"))
            .child(div().child(last ? `swap ${gb(last.swap)}` : "swap")));

    const bars = h_flex().id(`${key}-graph`).flex_1().h_full().min_w(0).overflow_hidden()
      .items_end().justify_end().gap(GAP).rounded(4).bg(t.surface)
      .on_size_change((size, cx) => {
        const zoom = Number(settings().zoom) || 1;
        this.graph = { width: size.width / zoom, height: size.height / zoom };
        cx.notify();
      })
      .children(shown.map((s) =>
        div().flex_none().w(BAR).h(Math.round(share(s) * h)).bg(colors[s.pressure] ?? t.muted)));

    // While fseventsd has run away, what it holds and the command that frees
    // it, in the warning colour, take the place of the readout and the
    // history: beside the readout, the history is too narrow for them.
    const lines = warning(fseventsd);
    const warned = lines && v_flex().id(`${key}-fseventsd`).flex_1().h_full().min_w(0).justify_center().gap(2)
      .text_size(11).text_color(t.ansi3)
      .children(lines.map((line) => div().child(line)));

    return h_flex().size_full().px(14).py(8).gap(12).items_center()
      .bg(t.chrome).border_t(1).border_color(t.border)
      .when(!lines, (el) => el.child(readout))
      .child(warned || bars);
  }
}

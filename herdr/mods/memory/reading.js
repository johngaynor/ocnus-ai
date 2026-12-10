// The Memory mod's arithmetic: from what macOS's tools print to a reading,
// and from a reading to what main.js draws of it. It is apart from main.js,
// and imports nothing, so that the tests can run it with node
// (test/memory.sh), and so that the web page's server and the page itself
// work their figures out with this same code (web/host.mjs). So it uses only
// what any JavaScript has: nothing of Herdr's, and nothing of node's.

export const GB = 1024 ** 3;
// What `sysctl kern.memorystatus_vm_pressure_level` prints. macOS has these
// three levels and no other.
const PRESSURE = { 1: "normal", 2: "warning", 4: "critical" };
// The units `sysctl vm.swapusage` writes an amount in, in bytes.
const UNIT = { K: 1024, M: 1024 ** 2, G: GB };
// The counts of vm_stat's that memory used is worked out from, each by the
// name its line starts with.
const COUNTS = ["Anonymous pages", "Pages purgeable", "Pages wired down", "Pages occupied by compressor"];

// One of vm_stat's counts, in pages, or null when it has no line for it.
function pages(vmStat, name) {
  const m = vmStat.match(new RegExp(`^${name}:\\s+(\\d+)\\.?\\s*$`, "m"));
  return m ? Number(m[1]) : null;
}

// Each line of a text that starts with a pid, as [pid, the rest]: the pid as
// it is written, then the rest of the line. ps writes each process's pid,
// then its command's name, which can hold spaces, and main.js's perl read
// writes a pid, then its footprint in bytes.
const byPid = (text) =>
  text.split("\n").map((line) => line.match(/^\s*(\d+)\s+(.*?)\s*$/)).filter(Boolean).map((m) => [m[1], m[2]]);

// The pids of the processes whose command is exactly claude, as ps writes
// them, from what `ps -axc -o pid=,comm=` prints. ps names an agent claude
// where top names it by its version, such as 2.1.337, which is why the
// agents are found here and their footprints matched to them by pid.
export const claudePids = (ps = "") =>
  byPid(ps).filter(([, command]) => command === "claude").map(([pid]) => pid);

// What perl runs, given the claude pids, to read each one's physical
// footprint, the figure Activity Monitor's Memory column shows, which holds
// what macOS has compressed or swapped out of it. main.js runs it, and so
// does the web page's server (web/host.mjs). It asks the kernel with the
// proc_info syscall (336) for the pid's resource usage
// (PROC_INFO_CALL_PIDRUSAGE, 9) in its first form (RUSAGE_INFO_V0, 0): 96
// bytes, a 16-byte uuid, then ten unsigned 64-bit counts, of which
// ri_phys_footprint is the eighth. It prints `<pid> <bytes>` for each pid it
// could read, and nothing for one that has ended or that it may not read,
// such as another user's. One perl for all of them costs a few milliseconds
// of CPU, where top or footprint would cost a third of a second or more.
export const FOOTPRINT = String.raw`for (@ARGV) { my $b = "\0" x 96; print "$_ ", unpack("Q", substr($b, 72, 8)), "\n" if syscall(336, 9, $_ + 0, 0, 0, $b, 0) == 0 }`;

// The reading that the four tools' output gives:
//   sysctl       what sysctl prints for hw.memsize, vm.swapusage and
//                kern.memorystatus_vm_pressure_level, each after its name
//   vmStat       what vm_stat prints
//   ps           what `ps -axc -o pid=,comm=` prints: each process's pid,
//                then its command's name
//   footprints   what main.js's perl read prints for the claude pids:
//                `<pid> <bytes>`, each one's physical footprint, for each
//                pid it could read
// It is { total, used, pressure, swap, claude }: bytes, but for the
// pressure, which is "normal", "warning" or "critical".
//
// Memory used is counted as Activity Monitor's Memory Used counts it, which
// is how the host's recorder counts mem_used_mb (cli/lib/host.sh): the
// anonymous pages less the purgeable ones, plus the wired ones and those the
// compressor occupies. claude is the sum of the physical footprints of every
// process whose command is exactly claude, which is what Activity Monitor's
// Memory column shows for each: what it holds in RAM, and what macOS has
// compressed or swapped out of it too, so that it does not shrink as memory
// pressure rises. It is 0 when ps lists no claude process, and null when ps
// listed nothing or no claude pid's footprint could be read. A pid with no
// footprint, as one that ended between ps and perl, adds nothing.
//
// Without the Mac's total or memory used there is nothing to draw, so the
// reading is { reason } instead: one short line that says which tool gave
// none. Any other value that cannot be read is null, and the rest of the
// reading is kept.
export function reading(sysctl = "", vmStat = "", ps = "", footprints = "") {
  const total = Number(sysctl.match(/^hw\.memsize:\s*(\d+)\s*$/m)?.[1] ?? 0);
  if (!(total > 0)) return { reason: "no reading from sysctl" };

  const page = Number(vmStat.match(/page size of (\d+) bytes/)?.[1] ?? 0);
  const counts = COUNTS.map((name) => pages(vmStat, name));
  if (!(page > 0) || counts.includes(null)) return { reason: "no reading from vm_stat" };
  const [anonymous, purgeable, wired, compressor] = counts;

  const level = sysctl.match(/^kern\.memorystatus_vm_pressure_level:\s*(\d+)\s*$/m)?.[1];
  const swap = sysctl.match(/^vm\.swapusage:.*\bused = (\d+(?:\.\d+)?)([KMG])/m);

  // ps lists every process, so one that lists none did not run. With claude
  // processes listed and no footprint read for any of them, what they hold
  // is not known either.
  const listed = byPid(ps).length > 0;
  const pids = new Set(claudePids(ps));
  let read = 0;
  let held = 0;
  for (const [pid, bytes] of byPid(footprints)) {
    if (!pids.has(pid) || !/^\d+$/.test(bytes)) continue;
    read += 1;
    held += Number(bytes);
  }

  return {
    total,
    used: (anonymous - purgeable + wired + compressor) * page,
    pressure: PRESSURE[level] ?? null,
    swap: swap ? Math.round(Number(swap[1]) * UNIT[swap[2]]) : null,
    claude: !listed || (pids.size > 0 && read === 0) ? null : held,
  };
}

// The share of the Mac's memory in use, which is how high a reading's bar
// is: from 0 to 1, whatever the counts say.
export const share = (r) => Math.min(1, Math.max(0, r.used / r.total));

// An amount of memory as the readout writes it, in GB to one decimal: 9.4.
// None at all is 0, so that no claude process, or no swap in use, reads as
// none and not as 0.0, which is an amount too small to show. One that could
// not be read is –.
export function gb(bytes) {
  if (bytes == null) return "–";
  return bytes === 0 ? "0" : (bytes / GB).toFixed(1);
}

// The Mac's total as the readout writes it after memory used: / 16 GB. A
// whole number of GB has no decimal.
export const outOf = (total) => `/ ${Math.round((total / GB) * 10) / 10} GB`;

// --- fseventsd ---------------------------------------------------------------
//
// macOS's file-event daemon, fseventsd, has a fault that heavy file churn,
// such as ocnus's test runs, sets off: from then on it leaks memory for each
// new path that changes, until it is restarted. So the mod reads what it
// holds, and warns once that is more than a GB.

// The pid of fseventsd, as ps writes it, from what `ps -axc -o pid=,comm=`
// prints, or null when ps lists none.
export const fseventsdPid = (ps = "") =>
  byPid(ps).find(([, command]) => command === "fseventsd")?.[0] ?? null;

// The units top writes MEM in, in bytes.
const MEM_UNIT = { B: 1, K: 1024, M: 1024 ** 2, G: GB };

// What the process holds, in bytes, from what
// `top -l 1 -pid <pid> -stats pid,mem` prints: its line under top's header,
// the pid and then MEM, the physical footprint, compressed memory included,
// as 5520K, 1025M or 3.2G, with a + or - after it when top saw it grow or
// shrink. null when top printed no such line for the pid, or no amount.
export function topBytes(top = "", pid = null) {
  if (pid == null) return null;
  const line = byPid(top).find(([p]) => p === String(pid));
  const m = line?.[1].match(/^(\d+(?:\.\d+)?)([BKMG])[+-]?$/);
  return m ? Math.round(Number(m[1]) * MEM_UNIT[m[2]]) : null;
}

// Whether fseventsd has run away: it holds more than a GB. A healthy one
// holds a few MB.
export const runaway = (bytes) => bytes != null && bytes > GB;

// The two lines the mod draws in its history's place while fseventsd has run
// away: what it holds, in GB to one decimal, and the command that frees it.
// null while it has not, or while what it holds is not known.
export const warning = (bytes) =>
  runaway(bytes) ? [`fseventsd holds ${(bytes / GB).toFixed(1)} GB`, "free it: sudo killall fseventsd"] : null;

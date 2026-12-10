// The CPU mod's arithmetic: from what top prints to a reading, and from a
// reading to the figure main.js draws of it. It is apart from main.js, and
// imports nothing, as the Memory mod's reading.js does, so that the web
// page's server and the page itself work its figures out with this same
// code (web/host.mjs). So it uses only what any JavaScript has: nothing of
// Herdr's, and nothing of node's.

// The reading in what `top -l 2 -n 0 -s 1` prints, from its last
// "CPU usage" line: { user, sys }, each the share of the CPU in use, in per
// cent, or null when top printed no such line. top's first sample averages
// since boot; the second covers the last second, which is why it is the
// last line that counts.
export function cpuUsage(top = "") {
  const line = top.split("\n").filter((l) => l.startsWith("CPU usage:")).at(-1);
  const m = line?.match(/([\d.]+)% user, ([\d.]+)% sys/);
  return m ? { user: Number(m[1]), sys: Number(m[2]) } : null;
}

// The share of the CPU in use, as the readout writes it before its %: user
// and sys together, to a whole number.
export const inUse = (r) => Math.round(r.user + r.sys);

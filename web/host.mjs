// This machine's CPU and memory, for the strip under its name at the top of
// ocnus web's page (server.mjs's /api/host), worked out as Herdr's CPU and
// Memory sections work them out, with the same code. It runs the macOS tools
// the two mods' main.js run, by the same full paths and with the same
// arguments, with no shell, and works the readings out with the mods' own
// reading.js, herdr/mods/cpu/reading.js and herdr/mods/memory/reading.js,
// which the server also serves to the page, as /cpu.js and /memory.js, to
// write the figures with. It does not read what fseventsd holds, which the
// Memory mod warns of.
//
// The two reading.js files import nothing, and are .js files in a repo whose
// package.json may say no "type", which Node before 20.19 or 22.7 will not
// import as a module, and a later one warns of (see the note at the top of
// server.mjs). So they are imported through a data: URL, as the module their
// text is, once, and kept.

import { execFile } from "node:child_process";
import { readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const MODS = join(dirname(fileURLToPath(import.meta.url)), "..", "herdr", "mods");
// The two mods' reading.js, which the server serves as /cpu.js and
// /memory.js.
export const CPU_FILE = join(MODS, "cpu", "reading.js");
export const MEMORY_FILE = join(MODS, "memory", "reading.js");
// As long as each mod gives each tool.
const TIMEOUT_MS = 10000;
const MAX_BYTES = 16 * 1024 * 1024;

// A mod's reading.js, as a module.
async function load(file) {
  const text = await readFile(file, "utf8");
  return import(`data:text/javascript;base64,${Buffer.from(text).toString("base64")}`);
}

// The two modules once they are loaded, or the load under way. A load that
// failed is tried again at the next reading.
let modules = null;
function both() {
  if (!modules) {
    modules = Promise.all([load(CPU_FILE), load(MEMORY_FILE)]);
    modules.catch(() => {
      modules = null;
    });
  }
  return modules;
}

// What a tool prints, run with no shell for at most `timeout` ms: its
// stdout, or an error that says, in a short line, why it gave none.
export function runTool(path, args, { timeout }) {
  return new Promise((resolve, reject) => {
    try {
      execFile(path, args, { timeout, maxBuffer: MAX_BYTES, encoding: "utf8" }, (err, stdout) => {
        if (!err) return resolve(stdout);
        if (err.code === "ENOENT") return reject(new Error(`there is no ${path}`));
        if (err.killed) return reject(new Error(`${path} did not answer within ${timeout / 1000}s`));
        return reject(new Error(`${path} failed`));
      });
    } catch (e) {
      reject(new Error(`${path} could not be run: ${e?.message ?? e}`));
    }
  });
}

// This machine's readings, as {cpu, memory}: the CPU, {user, sys} as the CPU
// mod's cpuUsage reads it from top, and the memory, the Memory mod's
// reading() of what sysctl, vm_stat, ps and perl print, each {error} with why
// in place of a reading it could not give, as each mod says it. `run` runs a
// tool, as runTool does, and gives what it prints. A tool that could not be
// run counts as one that printed nothing, as in the Memory mod, but top,
// whose error is the CPU's, as in the CPU mod.
export async function readHost(run = runTool) {
  let cpuMod;
  let memoryMod;
  try {
    [cpuMod, memoryMod] = await both();
  } catch (e) {
    const error = `the CPU and Memory mods' reading.js could not be loaded: ${e?.message ?? e}`;
    return { cpu: { error }, memory: { error } };
  }
  const [cpu, memory] = await Promise.all([readCpu(run, cpuMod), readMemory(run, memoryMod)]);
  return { cpu, memory };
}

// The CPU, as the CPU mod reads it.
async function readCpu(run, { cpuUsage }) {
  try {
    // top's first sample averages since boot; the second covers the last second.
    const top = await run("/usr/bin/top", ["-l", "2", "-n", "0", "-s", "1"], { timeout: TIMEOUT_MS });
    return cpuUsage(top) ?? { error: "no CPU reading from top" };
  } catch (e) {
    return { error: String(e?.message ?? e) };
  }
}

// The memory, as the Memory mod reads it.
async function readMemory(run, { FOOTPRINT, claudePids, reading }) {
  const printed = (p) => Promise.resolve(p).then((stdout) => String(stdout ?? ""), () => "");
  try {
    const [sysctl, vmStat, ps] = await Promise.all([
      printed(run("/usr/sbin/sysctl", ["hw.memsize", "kern.memorystatus_vm_pressure_level", "vm.swapusage"], { timeout: TIMEOUT_MS })),
      printed(run("/usr/bin/vm_stat", [], { timeout: TIMEOUT_MS })),
      printed(run("/bin/ps", ["-axc", "-o", "pid=,comm="], { timeout: TIMEOUT_MS })),
    ]);
    // With no claude process, there is no footprint to read.
    const pids = claudePids(ps);
    const footprints = pids.length
      ? await printed(run("/usr/bin/perl", ["-e", FOOTPRINT, ...pids], { timeout: TIMEOUT_MS }))
      : "";
    const r = reading(sysctl, vmStat, ps, footprints);
    return r.reason ? { error: r.reason } : r;
  } catch (e) {
    return { error: String(e?.message ?? e) };
  }
}

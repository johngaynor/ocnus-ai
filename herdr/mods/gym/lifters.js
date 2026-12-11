// Who is on the gym floor and where each one stands. It is apart from main.js
// and floor.js, and imports nothing, so that the tests can run it with node
// (test/gym.sh). So it uses only what any JavaScript has: nothing of Herdr's,
// and nothing of node's.
//
// Every terminal Herdr's agents() lists is a lifter, in any space: agents on
// cards, Brainstorm and Orchestrate chats, and agents started by hand. The
// floor is one open floor, with no areas by loop, space or task: a new lifter
// takes the first free machine, in the order the gym's data lists them, and
// keeps it while agents() lists its terminal. Once every machine is taken, the
// next ones wait in the lobby, and any the lobby has no seat for are counted
// outside. A lifter waiting in the lobby takes a machine as soon as one is
// free, before any lifter that comes after it.
//
// Each lifter has a state, which the floor shows: it lifts (working), waits
// on you with the "needs a spot" bubble (waiting), shows the check once it
// has finished (done), or stands still with no mark (standing). An agent on
// a card, which its terminal's ocnus.card label names, waits on you while
// `ocnus task asks` lists a question for its card; one with no card, while
// Herdr says it is blocked, as on a permission prompt.

/** A string's FNV-1a hash, as agent-gym's data.js gives it: picks each lifter's look. */
export function hash(s) {
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619);
  return h >>> 0;
}

// A label's value, when it is a name: a string that is not empty, as the
// names mod reads them.
const label = (labels, key) => {
  const value = labels?.[key];
  return typeof value === "string" && value !== "" ? value : null;
};

/** The labels of each terminal terminals() lists, by its address: a Map that
 *  liftersOf reads each agent's ocnus.space and ocnus.card from. */
export function labelsOf(terminals) {
  const out = new Map();
  if (!Array.isArray(terminals)) return out;
  for (const t of terminals) {
    if (t && typeof t.address === "string" && t.labels && typeof t.labels === "object") out.set(t.address, t.labels);
  }
  return out;
}

/** The cards that have a question waiting on you, as `space/card`, from what
 *  `ocnus task asks --all --json` prints, parsed: each space's questions,
 *  leaving out a space whose questions could not be listed. Null for anything
 *  that is not that answer, so that the floor keeps its last read. */
export function waitingOf(answer) {
  if (!answer || !Array.isArray(answer.spaces)) return null;
  const out = new Set();
  for (const part of answer.spaces) {
    if (!part || typeof part.space !== "string" || !Array.isArray(part.questions)) continue;
    for (const q of part.questions) if (q && typeof q.card === "string" && q.card) out.add(`${part.space}/${q.card}`);
  }
  return out;
}

/** The lifter for one of agents()'s entries: its terminal's address; its
 *  state, as the comment at the top says; whether it lifts, which floor.js
 *  and nextChange read, true only while its state is working; and its card,
 *  the ocnus.card label of its terminal in `labels` (what labelsOf gives), or
 *  null with none. `waiting` is what waitingOf gives. Null for an entry with
 *  no address. */
export function lifterOf(agent, labels = new Map(), waiting = new Set()) {
  if (!agent || typeof agent.address !== "string" || agent.address === "") return null;
  const own = labels instanceof Map ? labels.get(agent.address) : null;
  const card = label(own, "ocnus.card");
  const space = label(own, "ocnus.space");
  const status = agent.status;
  let state;
  if (card ? waiting instanceof Set && !!space && waiting.has(`${space}/${card}`) : status === "blocked") state = "waiting";
  else if (status === "working") state = "working";
  else if (status === "done" || status === "idle") state = "done";
  else state = "standing";
  return { address: agent.address, working: state === "working", state, card };
}

/** The lifters for what agents() gives, in its order, each address once, with
 *  the labels and the cards waiting that lifterOf reads. Anything that is not
 *  a list gives none. */
export function liftersOf(list, labels, waiting) {
  if (!Array.isArray(list)) return [];
  const seen = new Set();
  const out = [];
  for (const a of list) {
    const l = lifterOf(a, labels, waiting);
    if (!l || seen.has(l.address)) continue;
    seen.add(l.address);
    out.push(l);
  }
  return out;
}

/** What the billboard counts: how many lifters lift and how many wait on
 *  you, of every lifter on the floor, in the lobby and outside. */
export function counts(lifters) {
  let working = 0;
  let waiting = 0;
  for (const l of Array.isArray(lifters) ? lifters : []) {
    if (l?.state === "working") working++;
    else if (l?.state === "waiting") waiting++;
  }
  return { working, waiting };
}

/** Where each lifter stands, kept from one draw to the next, and when the
 *  floor next changes by itself, as nextChange gives it. */
export function newState() {
  return { slots: new Map(), seen: new Map(), ready: false, next: Infinity };
}

/** Gives every lifter a spot, keeping the one it has: a machine (i, its index in
 *  the stations), a lobby seat ({ i, lobby: true }), or none. Lifters agents()
 *  no longer lists give theirs up. Returns the lifters with no spot, which wait
 *  outside, in their order. */
export function seat(state, lifters, stationCount, seatCount) {
  const slots = state.slots;
  const live = new Set(lifters.map((l) => l.address));
  for (const k of [...slots.keys()]) if (!live.has(k)) slots.delete(k);
  const machines = new Set();
  const chairs = new Set();
  for (const s of slots.values()) (s.lobby ? chairs : machines).add(s.i);
  const firstFree = (taken, count) => {
    for (let i = 0; i < count; i++) if (!taken.has(i)) return i;
    return -1;
  };
  // The lobby first, since it came first, then the new ones.
  const waiting = lifters.filter((l) => slots.get(l.address)?.lobby);
  const fresh = lifters.filter((l) => !slots.has(l.address));
  for (const l of [...waiting, ...fresh]) {
    const i = firstFree(machines, stationCount);
    if (i < 0) break;
    const had = slots.get(l.address);
    if (had) chairs.delete(had.i);
    slots.set(l.address, { i });
    machines.add(i);
  }
  const outside = [];
  for (const l of fresh) {
    if (slots.has(l.address)) continue;
    const i = firstFree(chairs, seatCount);
    if (i < 0) { outside.push(l); continue; }
    slots.set(l.address, { i, lobby: true });
    chairs.add(i);
  }
  return outside;
}

/** The turfs, the stations agent-gym gave its research loop (push-ups,
 *  kettlebells, pull-ups), whose only art is the purple shirt. */
export const isTurf = (station) => !!station && station.loop === "research";

/** The shirt a lifter wears at a station: "r" on a turf, the neutral "n" anywhere else. */
export const shirtOf = (station) => (isTurf(station) ? "r" : "n");

/** The look of a lifter, one of the six faces the art has. */
export const lookOf = (address) => hash(address) % 6;

// A lift is two frames, each LIFT_MS long, and each lifter is a little out of
// step with the others, by one of seven offsets its address picks.
const LIFT_MS = 600;
const liftStep = (address) => (hash(address) % 7) * 0.13;

/** The frame of the lift, 0 or 1, that a working lifter shows at `now`, in ms. */
export function liftFrame(address, now) {
  return Math.floor(now / LIFT_MS + liftStep(address)) % 2;
}

/** When the floor next changes by itself, in ms, for the lifters drawn at
 *  `now`: `now` itself while one arrives, since the car and the walk move on
 *  every tick; else the soonest time a working lifter's lift frame turns; and
 *  Infinity when none works and none arrives, so that nothing is redrawn until
 *  agents() changes. Each is { address, working, arriving }. */
export function nextChange(drawn, now) {
  let next = Infinity;
  for (const d of drawn) {
    if (d.arriving) return now;
    if (!d.working) continue;
    const c = liftStep(d.address);
    next = Math.min(next, (Math.floor(now / LIFT_MS + c) + 1 - c) * LIFT_MS);
  }
  return next;
}

const LOOKS = [0, 1, 2, 3, 4, 5];
const POSES = ["w0", "w1", "i"];
const FACES = ["x", "-x", "y", "-y"];

/** The bubbles a lifter shows above it: "needs a spot" while it waits on you,
 *  and the check once it is done. agent-gym draws them 7 x 8 art pixels at the
 *  bubble mark of the lifter's spot, so the gym's data has no offsets for them. */
export const BUBBLES = { waiting: "bubble-blocked", done: "bubble-done" };

/** The name of every sprite the floor can draw, from the gym's data, sorted:
 *  the building, the car and the door, each machine empty and with a lifter in
 *  its shirt, a lifter walking in each shirt, one sitting in the lobby, and
 *  the two bubbles. */
export function artNames(meta) {
  const names = new Set(["base", "car", "door-open", "door-closed", ...Object.values(BUBBLES)]);
  const shirts = new Set(["n"]);
  for (const s of meta.stations) {
    const kind = `${s.t}${s.face}`;
    const sk = shirtOf(s);
    shirts.add(sk);
    names.add(`st-${kind}-e`);
    for (const n of LOOKS) for (const p of POSES) names.add(`st-${kind}-${n}${sk}-${p}`);
  }
  for (const sk of shirts) for (const f of FACES) for (const n of LOOKS) for (const k of [0, 1]) names.add(`walk-${f}-${n}${sk}-${k}`);
  for (const n of LOOKS) for (const p of POSES) names.add(`seat-${n}n-${p}`);
  return [...names].sort();
}

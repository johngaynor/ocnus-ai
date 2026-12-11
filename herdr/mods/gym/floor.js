// The gym floor: an isometric gym drawn from the sprites in sprites3d/, from
// agent-gym's floor3d.js. Barbells along the back mirror wall, cardio on the
// back left, machines on the right, the turfs in the middle, the lobby and the
// front door in front, a street and a parking lot outside, a skyline behind.
//
// One open floor: each lifter holds the machine lifters.js gives it, whatever
// its space or card, and the lobby has eight seats. A new lifter arrives by car
// and walks in through the front door to its spot. It lifts while its agent is
// working, and stands at its machine otherwise. Nothing on it can be clicked.
//
// Positions are art pixels (480 x 320), each S x S screen pixels.

import { div, image } from "gpui-kit";
import { h_flex } from "gpui-base";
import { C, t, ASSETS } from "./kit.js";
import { seat, shirtOf, lookOf, liftFrame, nextChange, newState, artNames } from "./lifters.js";
import { META, SPR } from "./gym3d-data.js";

export const W3 = META.frame.W;
export const H3 = META.frame.H;
/** The gym itself, inside the frame: always shown whole; the city around it fills what space is left. */
export const CORE = META.core;

const P = (x, y, z = 0) => [META.frame.OX + (x - y) * 8, META.frame.OY + (x + y) * 4 - z];
const R = ([x, y]) => [Math.round(x), Math.round(y)];

// The arrival: a car pulls up, the lifter walks in. Seconds, and tiles a second.
const DRIVE = 2.2, PARK = 0.5, SPEED = 2.6;
const CAR_X = META.street.x + 0.8;

/** The path from the street to a spot, as grid points: in the door, up the corridor, along the aisle.
 *  `kind` is the lobby, or the part of the floor the machine stands in, which the gym's data names by
 *  agent-gym's loops: it says where the machine is, and nothing of who holds it. */
function pathTo(x, y, kind) {
  const d = META.door, w = META.walk;
  const start = [META.street.x + 0.6, d.y];
  const inside = [d.x - 2.3, d.y];
  if (kind === "lobby") return [start, inside, [x, d.y], [x, y]];
  if (kind === "pickup") return [start, inside, [w.corridor, d.y], [w.corridor, y], [x, y]];
  // The turfs: up the corridor, then in along the gap just in front of the station's row.
  if (kind === "research") return [start, inside, [w.corridor, d.y], [w.corridor, y + 1.5], [x, y + 1.5], [x, y]];
  return [start, inside, [w.corridor, d.y], [w.corridor, w.aisle], [x, w.aisle], [x, y]];
}
const lengthOf = (path) => path.slice(1).reduce((a, p, i) => a + Math.hypot(p[0] - path[i][0], p[1] - path[i][1]), 0);
function along(path, dist) {
  for (let i = 0; i + 1 < path.length; i++) {
    const [ax, ay] = path[i], [bx, by] = path[i + 1];
    const leg = Math.hypot(bx - ax, by - ay);
    if (dist <= leg) {
      const k = leg ? dist / leg : 0;
      return { x: ax + (bx - ax) * k, y: ay + (by - ay) * k, face: bx > ax ? "x" : bx < ax ? "-x" : by > ay ? "y" : "-y" };
    }
    dist -= leg;
  }
  return null;
}

/** Remembers, per gym, which spot each lifter holds and when each first showed up. */
export const newGym3dState = newState;

// The sprites the mod ships, which are the ones the floor can draw: a name
// outside them, or with no offsets in the gym's data, is not drawn.
const ART = new Set(artNames(META));

const img = (name, x, y) => {
  const [dx, dy, w, h] = SPR[name];
  return [x + dx, y + dy, w, h];
};
/** The sprite `name` with its anchor at art position (x, y), or null when the mod has no such sprite. */
const sprite = (S, name, x, y) => {
  if (!ART.has(name) || !SPR[name]) return null;
  const [l, t, w, h] = img(name, x, y);
  return image(`${ASSETS}/sprites3d/${name}.svg`).absolute().left(l * S).top(t * S).w(w * S).h(h * S).flex_none();
};

/** The floor filling fw x fh screen pixels: the frame at scale S, centred on the gym, cropped to fit.
 *  lifters: what liftersOf gives. o: { now, g3, sample }; sample lifters are always already in place. */
export function floor3d(S, lifters, o, fw, fh) {
  const now = o.now;
  const st = o.g3;
  // Lifters already here when the floor first draws don't arrive; later ones do.
  const live = new Set(lifters.map((l) => l.address));
  for (const k of [...st.seen.keys()]) if (!live.has(k)) st.seen.delete(k);
  for (const l of lifters) if (!st.seen.has(l.address)) st.seen.set(l.address, st.ready && !o.sample ? now : -Infinity);
  st.ready = true;
  const outside = seat(st, lifters, META.stations.length, META.seats.length);

  const items = []; // [depth, element]
  const drawn = []; // what nextChange reads: each lifter with a spot, working and arriving or not
  let car = null;
  let doorOpen = false;

  for (const l of lifters) {
    const s = st.slots.get(l.address);
    if (!s) continue;
    const spot = s.lobby ? META.seats[s.i] : META.stations[s.i];
    const lookN = lookOf(l.address);
    const sk = s.lobby ? "n" : shirtOf(spot);

    // Arriving: drive in, walk from the car to the spot.
    const path = pathTo(spot.x, spot.y, s.lobby ? "lobby" : spot.loop);
    const walkS = lengthOf(path) / SPEED;
    const since = (now - st.seen.get(l.address)) / 1000;
    const arriving = since < DRIVE + PARK + walkS;
    drawn.push({ address: l.address, working: l.working, arriving });
    if (arriving) {
      const stopY = META.door.y - 1.5;
      let carY = stopY;
      if (since < DRIVE) carY = stopY + 18 * (1 - since / DRIVE) ** 2;
      else if (since > DRIVE + PARK + 0.8) carY = stopY - 7 * (since - DRIVE - PARK - 0.8) ** 2;
      if (!car || since < car.since) car = { since, y: carY };
      if (since >= DRIVE + PARK) {
        const w = along(path, (since - DRIVE - PARK) * SPEED);
        if (w) {
          const [ax, ay] = R(P(w.x, w.y));
          const name = `walk-${w.face}-${lookN}${sk}-${Math.floor(now / 230) % 2}`;
          items.push([w.x + w.y, sprite(S, name, ax, ay)]);
          if (Math.abs(w.x - META.door.x) < 2.6 && Math.abs(w.y - META.door.y) < 1.5) doorOpen = true;
        }
      }
      if (!s.lobby) {
        const name = `st-${spot.t}${spot.face}-e`;
        items.push([spot.x + spot.y, sprite(S, name, ...spot.a)]);
      }
      continue;
    }

    // At the spot: lifting while working, standing otherwise.
    const pose = l.working ? `w${liftFrame(l.address, now)}` : "i";
    const name = s.lobby ? `seat-${lookN}${sk}-${pose}` : `st-${spot.t}${spot.face}-${lookN}${sk}-${pose}`;
    const [ax, ay] = spot.a;
    items.push([spot.x + spot.y + (s.lobby ? 0.5 : 0), sprite(S, name, ax, ay)]);
  }

  // Empty stations.
  const held = new Set([...st.slots.values()].filter((s) => !s.lobby).map((s) => s.i));
  META.stations.forEach((spot, i) => {
    if (held.has(i)) return;
    const name = `st-${spot.t}${spot.face}-e`;
    items.push([spot.x + spot.y, sprite(S, name, ...spot.a)]);
  });

  if (car) {
    const [ax, ay] = R(P(CAR_X, car.y));
    items.push([CAR_X + car.y + 1.5, sprite(S, "car", ax, ay)]);
  }
  const door = doorOpen ? "door-open" : "door-closed";
  items.push([META.door.x + META.door.y + 0.5, sprite(S, door, 0, 0)]);
  items.sort((a, b) => a[0] - b[0]);
  // When main.js redraws next: nothing is redrawn by the clock on a floor where nobody lifts or arrives.
  st.next = o.sample ? Infinity : nextChange(drawn, now);

  const left = Math.round(fw / 2 - (CORE.x + CORE.w / 2) * S);
  const top = Math.round(fh / 2 - (CORE.y + CORE.h / 2) * S);
  return div()
    .id("floor3d-view")
    .relative()
    .flex_none()
    .w(fw)
    .h(fh)
    .overflow_hidden()
    .bg("#070a14")
    .child(frame(S, left, top, items, outside));
}

function frame(S, left, top, items, outside) {
  const [ox, oy] = R(P(META.street.x + 1, META.door.y + 3));
  return div()
    .id("floor3d")
    .absolute()
    .left(left)
    .top(top)
    .w(W3 * S)
    .h(H3 * S)
    .children([sprite(S, "base", 0, 0)].filter(Boolean))
    .children(items.map((x) => x[1]).filter(Boolean))
    .when(outside.length > 0, (e) =>
      e.child(
        h_flex()
          .absolute()
          .left(ox * S)
          .top(oy * S)
          .px(1 * S)
          .bg("#0c0c0dcc")
          .child(t(`+${outside.length} waiting outside`, 3.2 * S, C.text2)),
      ),
    );
}

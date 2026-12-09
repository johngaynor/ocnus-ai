// The days the Shipped popup steps between: the day before and after a
// date, whether it is today, and how it is labelled. It is apart from
// main.js, and imports nothing, so that the tests can run it with node
// (test/digest.sh). So it uses only what any JavaScript has: nothing of
// Herdr's, and nothing of node's.
//
// A day is a local date as `ocnus task digest` takes it, YYYY-MM-DD, such
// as 2026-12-08. Today is the day the command said it was, so this file
// reads no clock. Days are counted in UTC, where every day is 24 hours, so
// a change of the clocks never skips or repeats one.

const DAY_MS = 24 * 60 * 60 * 1000;
const FORM = /^(\d{4})-(\d{2})-(\d{2})$/;

// The day as a time in UTC, its midnight, or null when it is not a day,
// such as 2026-02-30 or 2026-12-8.
function at(day) {
  const m = typeof day === "string" ? day.match(FORM) : null;
  if (!m) return null;
  const time = Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
  const d = new Date(time);
  if (d.getUTCFullYear() !== Number(m[1]) || d.getUTCMonth() !== Number(m[2]) - 1 || d.getUTCDate() !== Number(m[3])) return null;
  return time;
}

const two = (n) => String(n).padStart(2, "0");

// The day `by` days from day, or null when day is not a day.
function shift(day, by) {
  const time = at(day);
  if (time === null) return null;
  const d = new Date(time + by * DAY_MS);
  return `${d.getUTCFullYear()}-${two(d.getUTCMonth() + 1)}-${two(d.getUTCDate())}`;
}

// Whether day is a day, in the form the command takes.
export const isDay = (day) => at(day) !== null;

// The day before day, and the day after it: null when it is not a day.
export const before = (day) => shift(day, -1);
export const after = (day) => shift(day, 1);

// Whether day is today.
export const isToday = (day, today) => isDay(day) && day === today;

// The day › steps to from day: the one after it, or null at today or after
// it, so that the popup never asks for a day that has not started.
export function forward(day, today) {
  if (!isDay(day) || !isDay(today) || day >= today) return null;
  return after(day);
}

// How the popup names day: Today, Yesterday, or the day itself.
export function label(day, today) {
  if (isToday(day, today)) return "Today";
  if (isDay(day) && day === before(today)) return "Yesterday";
  return String(day ?? "");
}

// Auto merge in the settings mod: a setting of each space, where every other
// setting of the mod is one for the whole machine. It is apart from main.js,
// and imports nothing, so that the tests can run it with node
// (test/profile.sh). So it uses only what any JavaScript has: nothing of
// Herdr's, and nothing of node's.
//
// main.js lists the spaces with `ocnus space ls --json`, and makes an entry
// for each here, in the shape of an entry of its SETTINGS, so that the
// popup's rows, a click on a value and the strip's reads work for it as for
// any setting. Here too are what the strip's Auto merge chip shows and what a
// click on it does, and how many of the spaces' rows the popup's height has
// room for.

// The most spaces the popup's height has room for: past it, the popup's
// body scrolls.
export const SHOWN_SPACES = 6;

// The name of the Auto merge chip, on vibe's wide strip: short, as the other
// chips' names are, since "Auto merge" does not fit an 88px chip beside its
// value. Its hover says what it is.
const CHIP = "Merge";

// The entry of the space named: read with `ocnus space automerge <name>
// --json`, whose `automerge` is true or false, and set with `ocnus space
// automerge <name> on|off`. Its key is the space's own, so that two spaces
// never share a value. On the strip it is the Auto merge chip.
export function automergeSetting(name) {
  const space = String(name);
  return {
    key: `automerge:${space}`,
    space,
    name: `Auto merge · ${space}`,
    chip: CHIP,
    hint: `Auto merge in ${space}: whether ocnus's watch merges the pull requests of a card there itself, once every check on them has passed. Off, it waits for you to merge them`,
    read: ["space", "automerge", space, "--json"],
    value: (got) => got?.automerge,
    values: [
      { is: true, label: "on", set: ["space", "automerge", space, "on"] },
      { is: false, label: "off", set: ["space", "automerge", space, "off"] },
    ],
  };
}

// What the strip's Auto merge chip shows, from each space's name and value,
// as { name, value }, where value is true or false, or anything else when
// ocnus could not read it, or from null when ocnus could not list the
// spaces, or has not yet. Null, for no chip, when there is no space.
// Otherwise { chip, shows, known, click, to, hint }:
//   chip   the chip's name
//   shows  on or off for one space; how many have it on, of how many, as
//          1/3, for several; "—" when it cannot be told
//   known  whether shows is a value or a count, not "—"
//   click  "toggle" for one space whose value is known, which sets it to
//          `to`; "popup" for several, which opens a row for each, even with
//          one unread, so that the rest can be set; null when there is
//          nothing a click can do
//   hint   what the chip says on hover
export function mergeChip(spaces) {
  if (Array.isArray(spaces) && spaces.length === 0) return null;
  const said = (value) => (value === true || value === false ? value : undefined);
  if (!Array.isArray(spaces)) {
    return { chip: CHIP, shows: "—", known: false, click: null, to: undefined, hint: "Auto merge: whether ocnus's watch merges the pull requests of a card itself, in each space. ocnus could not list the spaces" };
  }
  if (spaces.length === 1) {
    const value = said(spaces[0]?.value);
    const known = value !== undefined;
    return {
      chip: CHIP,
      shows: known ? (value ? "on" : "off") : "—",
      known,
      click: known ? "toggle" : null,
      to: known ? !value : undefined,
      hint: automergeSetting(spaces[0]?.name ?? "").hint,
    };
  }
  const values = spaces.map((one) => said(one?.value));
  const known = values.every((value) => value !== undefined);
  return {
    chip: CHIP,
    shows: known ? `${values.filter(Boolean).length}/${values.length}` : "—",
    known,
    click: "popup",
    to: undefined,
    hint: "Auto merge: how many spaces have it on, of how many. In each, ocnus's watch merges the pull requests of a card itself, once every check on them has passed. A click shows a row for each space",
  };
}

// How many of the spaces' rows the popup's height has room for, from how
// many spaces there are: each, up to SHOWN_SPACES. One when the count is not
// known yet, as before anything has read the spaces.
export function shownSpaces(count) {
  const n = Number(count);
  if (count === null || count === undefined || count === "" || !Number.isFinite(n) || n < 0) return 1;
  return Math.min(Math.floor(n), SHOWN_SPACES);
}

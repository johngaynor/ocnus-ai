// Which layouts the Layout dropdown offers: every layout Herdr knows but the
// ones it hides. It is apart from main.js, and imports nothing, so that the
// tests can run it with node (test/layout-switch.sh). So it uses only what any
// JavaScript has: nothing of Herdr's, and nothing of node's.

// The layouts the dropdown leaves out: Herdr's stock win98 ("Herdr 98"),
// which is not part of ocnus. It is hidden here, not deleted, because Herdr
// writes its layout, mod and theme again on every start. Only these names are
// left out, so a layout the human makes is still offered.
export const HIDDEN = ["win98"];

// The layouts the dropdown offers, from Herdr's names as layouts() gives
// them: the same names in the same order, without the hidden ones. Anything
// that is not a list gives none.
export function shown(names) {
  return Array.isArray(names) ? names.filter((name) => !HIDDEN.includes(name)) : [];
}

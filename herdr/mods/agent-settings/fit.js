// Which face of the settings mod vibe's banner strip shows, by how wide the
// strip is. It is apart from main.js, and imports nothing, so that the tests
// can run it with node (test/profile.sh). So it uses only what any
// JavaScript has: nothing of Herdr's, and nothing of node's.
//
// The strip is the agent-settings block of vibe's banner strip, right of the
// Ocnus banner's. Wide shows the profiles' rows and a chip for each setting,
// medium the rows and the cog, and narrow the cog alone. main.js draws every part of a face at the width here, so what a
// face needs is the sum of its parts, and the cut-off between two faces
// comes from the widths drawn.

// The strip's sizes, in the layout's px, as main.js draws them: the line
// between the banner and the rows, and the room after it and before the
// cog; a profile's row, 20px tall with 2px between two of them, and in it
// the profile's name, the box of its model and the box of its effort, each
// box with its ▾, with a gap between each two; the cog's button, then the
// room after it at the strip's right end, as on default's tab bar; and on
// wide, in place of the cog, a chip for each setting, 88px wide and 24px
// tall, with 4px between two of them across and down, in a grid of 3
// columns and 4 rows, which has room for twelve. In a chip, a 1px border,
// then 3px of padding at each end, the chip's name, 2px, and the value, with
// 2px of padding each side of it.
export const STRIP = {
  line: 1,
  margin: 8,
  row: 20,
  rowGap: 2,
  name: 62,
  model: 112,
  effort: 70,
  gap: 6,
  cog: 44,
  end: 10,
  chip: 88,
  chipRow: 24,
  chipGap: 4,
  columns: 3,
  chipRows: 4,
  chipBorder: 1,
  chipPad: 3,
  chipInGap: 2,
  valuePad: 2,
};

// A profile's row, end to end.
export const ROWS = STRIP.name + STRIP.gap + STRIP.model + STRIP.gap + STRIP.effort;

// How tall this many rows are, one above another.
export const tall = (rows) => (rows > 0 ? rows * STRIP.row + (rows - 1) * STRIP.rowGap : 0);

// The grid of chips, side to side and top to bottom.
export const GRID = STRIP.columns * STRIP.chip + (STRIP.columns - 1) * STRIP.chipGap;
export const GRID_TALL = STRIP.chipRows * STRIP.chipRow + (STRIP.chipRows - 1) * STRIP.chipGap;

// The room a chip leaves its name beside a value this many px wide: the
// chip, less its border and its padding at each end, the gap after the name,
// and the value with its padding.
export const chipName = (value) =>
  STRIP.chip - 2 * STRIP.chipBorder - 2 * STRIP.chipPad - STRIP.chipInGap - (Number(value) + 2 * STRIP.valuePad);

// The faces, from the one that needs the least room to the one that needs
// the most.
export const FACES = ["narrow", "medium", "wide"];

// The least width a face needs, in the layout's px. Narrow is the cog and the
// room after it. Medium is the line, the room after it, the rows, the room
// before the cog, the cog and the room after it. Wide is the same up to the
// room after the rows, then a second line, the room after it, the grid of
// chips and the room at the right end. A face it does not know needs more
// than any strip has.
export function need(face) {
  const cog = STRIP.cog + STRIP.end;
  const rows = STRIP.line + STRIP.margin + ROWS + STRIP.margin;
  if (face === "narrow") return cog;
  if (face === "medium") return rows + cog;
  if (face === "wide") return rows + STRIP.line + STRIP.margin + GRID + STRIP.end;
  return Infinity;
}

// The face for a strip this wide, in the layout's px: the last of FACES whose
// need it meets. Narrow, when it meets none or its width is not known yet.
export function face(width) {
  const room = Number(width);
  let shown = FACES[0];
  for (const one of FACES) if (room >= need(one)) shown = one;
  return shown;
}

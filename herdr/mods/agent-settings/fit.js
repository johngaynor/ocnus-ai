// Which face of the settings mod vibe's banner strip shows, by how wide the
// strip is. It is apart from main.js, and imports nothing, so that the tests
// can run it with node (test/profile.sh). So it uses only what any
// JavaScript has: nothing of Herdr's, and nothing of node's.
//
// The strip is the agent-settings block of vibe's banner strip, right of the
// Ocnus banner's. Medium shows the profiles' rows and the cog, and narrow the
// cog alone. main.js draws every part of a face at the width here, so what a
// face needs is the sum of its parts, and the cut-off between two faces
// comes from the widths drawn.

// The strip's sizes, in the layout's px, as main.js draws them: the line
// between the banner and the rows, and the room after it and before the
// cog; a profile's row, 20px tall with 2px between two of them, and in it
// the profile's name, the box of its model and the box of its effort, each
// box with its ▾, with a gap between each two; and the cog's button, then
// the room after it at the strip's right end, as on default's tab bar.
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
};

// A profile's row, end to end.
export const ROWS = STRIP.name + STRIP.gap + STRIP.model + STRIP.gap + STRIP.effort;

// How tall this many rows are, one above another.
export const tall = (rows) => (rows > 0 ? rows * STRIP.row + (rows - 1) * STRIP.rowGap : 0);

// The faces, from the one that needs the least room to the one that needs
// the most.
export const FACES = ["narrow", "medium"];

// The least width a face needs, in the layout's px. Narrow is the cog and the
// room after it. Medium is the line, the room after it, the rows, the room
// before the cog, the cog and the room after it. A face it does not know
// needs more than any strip has.
export function need(face) {
  const cog = STRIP.cog + STRIP.end;
  if (face === "narrow") return cog;
  if (face === "medium") return STRIP.line + STRIP.margin + ROWS + STRIP.margin + cog;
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

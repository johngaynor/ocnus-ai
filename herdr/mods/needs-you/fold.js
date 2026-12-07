// When the opened agent's question box stays minimized. A click on Minimize
// keeps the IDs of the questions the box held then, and the box stays one
// line only while every question listed for the card now was among them: a
// new question opens it again, so a minimized box never hides a question the
// human has not seen. main.js draws the box by this, and opens it for good
// once this no longer holds. It imports nothing, so node runs it in the tests
// (test/handoff-opened.sh), as Herdr does.

// Whether the box stays minimized: `seen` is the IDs it held when it was
// minimized, or null while it is open, and `ids` the IDs of the card's
// questions listed now.
export function stillFolded(seen, ids) {
  return Array.isArray(seen) && Array.isArray(ids) && ids.every((id) => seen.includes(id));
}

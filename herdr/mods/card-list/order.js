// The order of the rows of Agents, the card list's view of the cards that
// are running or parked, and how far in each row starts. It is apart from
// main.js, and imports nothing, so that the tests can run it with node
// (test/handoff-cards.sh). So it uses only what any JavaScript has: nothing
// of Herdr's, and nothing of node's.
//
// The rows come in the order of need, as `ocnus task log <space> --json`
// gives each card its need, and then by ID, so that a row moves only when
// its word changes. A stack is kept together. With stacking on, a slice is
// built on the slice below it, which the log gives as the card's below, and
// its row is drawn under that card's, a level further in. So a stack lists
// the card the others are built on first, then each card built on it,
// whatever their words, and sits where the first of its cards would be in
// the order of need.

// A card ID's team key and number.
function idParts(id) {
  const text = String(id ?? "").toUpperCase();
  const m = text.match(/^(.*)-([0-9]+)$/);
  return m ? [m[1], Number(m[2])] : [text, 0];
}
// Card IDs in order: by team key, then by number, read as a number, so that
// ABC-9 comes before ABC-17.
export function idOrder(a, b) {
  const [ka, na] = idParts(a);
  const [kb, nb] = idParts(b);
  return ka < kb ? -1 : ka > kb ? 1 : na - nb;
}

// The running cards among the log's cards, and the parked ones, which wait
// on the human with no agent running and a session ocnus can continue, in
// the order of Agents' rows, each as { c, depth, on }: the card, how many
// levels in its row starts, and the ID of the card it is built on when its
// row is not under that card's, or null. A card that is running or parked
// has a row, and is called live here.
//   - A card is under the card its below names when that card is live too,
//     one level deeper than it.
//   - Any other card is at depth 0, and its on is the ID its below names, or
//     null with none: it is built on no card, or on one that is not live or
//     that the log does not have, as one that has merged.
//   - Each card at depth 0 heads a group, of itself and the cards under it.
//     Groups come in the order of their first card by need, then by ID. A
//     group lists its card at depth 0, then each card under it, followed by
//     the cards under that one, by ID where two are under the same card.
// Every live card comes once. Cards that name each other in a ring have
// no card that is under none, so the one of them with the lowest ID is at
// depth 0, and keeps its on. The cards given are left as they are.
export function agentOrder(cards) {
  const live = (Array.isArray(cards) ? cards : [])
    .filter((c) => (c?.running === true || c?.parked === true) && typeof c.card === "string")
    .sort((a, b) => (a.need ?? 9) - (b.need ?? 9) || idOrder(a.card, b.card));
  // The ID of the card that c is built on, as the log gives it, or null.
  const below = (c) => (typeof c.below === "string" && c.below ? c.below : null);
  const byId = new Map(live.map((c) => [c.card.toUpperCase(), c]));
  // The live card that c is under, or null. No card is under itself.
  const under = (c) => {
    const b = below(c) === null ? null : byId.get(below(c).toUpperCase()) ?? null;
    return b === c ? null : b;
  };
  // The cards under each card, in the order of their IDs.
  const over = new Map();
  for (const c of [...live].sort((a, b) => idOrder(a.card, b.card))) {
    const b = under(c);
    if (b) over.set(b, [...(over.get(b) ?? []), c]);
  }
  // The card at depth 0 of the group c is in: the one under none, or the one
  // with the lowest ID of a ring.
  const bottom = (c) => {
    const seen = new Set();
    let at = c;
    while (under(at) && !seen.has(at)) {
      seen.add(at);
      at = under(at);
    }
    if (!under(at)) return at;
    let low = at;
    for (let k = under(at); k !== at; k = under(k)) if (idOrder(k.card, low.card) < 0) low = k;
    return low;
  };
  const rows = [];
  const placed = new Set();
  const place = (c, depth) => {
    placed.add(c);
    rows.push({ c, depth, on: depth === 0 ? below(c) : null });
    for (const k of over.get(c) ?? []) if (!placed.has(k)) place(k, depth + 1);
  };
  for (const c of live) if (!placed.has(c)) place(bottom(c), 0);
  return rows;
}

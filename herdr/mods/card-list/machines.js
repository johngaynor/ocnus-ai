// The rows of Machines, the card list's view of the open cards under the
// machine that holds each. It is apart from main.js, and imports nothing, so
// that the tests can run it with node (test/handoff-cards.sh), as order.js
// and search.js are. So it uses only what any JavaScript has: nothing of
// Herdr's, and nothing of node's.
//
// A machine holds a card while `ocnus task ls --json` gives the card a
// holder that has not released it. The view has a head row for each machine
// that holds a card, this machine's first, then the others by name, each
// with its count of the cards it holds and followed by them, and then the
// row No machine, with its count of the rest and followed by them: the cards
// a machine has released, and those no machine holds. No machine shows
// whenever any card is listed, with a count of 0 and no card under it when a
// machine holds every one, so that an empty No machine can be told from a
// view that has not read it. The cards under a head, and under No machine,
// come by ID, the highest number first, as Linear's cards with no parent do.
// The Machines side of the toggle shows how many machines hold a card, as
// many as the view has heads, without No machine, which is not a machine.
//
// A sliced card shows as Linear shows it. A card that a listed card names
// as its parent has the row of a parent, as Linear draws it, with how many
// of its sub-issues have merged, whichever machines hold them, in its own
// place under the machine that holds it, or under No machine. So does a
// card that has sub-issues of its own, as `task ls --json` counts them in
// its children, though none of them is open, as a card whose sub-issues
// have all merged, whose row reads `5/5 merged` with nothing under it.
// Directly under a parent's row come its sub-issues held under the same row,
// by their places, each with its place, as `2/4`. A sub-issue whose parent
// sits under another row, or is not listed, as one that is not open, stays
// under the row that holds it, with the line about its parent, as `2/4 of
// LAB-30` and its title. A card that is a parent is never under another
// card, as in Linear, where it shows only as the head of its own sub-issues.
//
// On the Dashboard, the cards are every space's, each with its space, so
// that a machine's cards from every space come together under its head. Two
// cards of one ID, in two spaces, come in the order of their spaces' names.
// A machine that holds cards in two spaces has one head, and counts once. A
// sub-issue's parent is the card of that ID in the sub-issue's own space.

// A card ID's team key and number.
function idParts(id) {
  const text = String(id ?? "").toUpperCase();
  const m = text.match(/^(.*)-([0-9]+)$/);
  return m ? [m[1], Number(m[2])] : [text, 0];
}
// Cards in the order of their rows: by team key, the highest first, then by
// number, read as a number, the highest first, then by space.
function cardOrder(a, b) {
  const [ka, na] = idParts(a.id);
  const [kb, nb] = idParts(b.id);
  if (ka !== kb) return ka < kb ? 1 : -1;
  if (na !== nb) return nb - na;
  const sa = String(a.space ?? "");
  const sb = String(b.space ?? "");
  return sa < sb ? -1 : sa > sb ? 1 : 0;
}

// Which sub-issue of which parent card the card `k` is, as "2/4 of ABC-30"
// and the parent's title, or that it has none, as `task ls` gives its parent
// and its place among the parent's sub-issues.
export function parentLine(k) {
  const p = k.parent;
  if (!p?.id) return "no parent card";
  return `${k.place ?? "?"}/${p.subIssues ?? "?"} of ${p.id} ${p.title ?? ""}`.trim();
}

// The key of the card `id` in the space `space`, undefined but on the
// Dashboard, whatever the ID's casing: a sub-issue's parent is the card of
// its parent's ID in its own space.
const keyOf = (space, id) => `${space ?? ""}/${String(id).toUpperCase()}`;

// The machine that holds the card `k`, as `task ls` gives its holder, or
// null when none does: no holder, or one that has released it.
export function holderOf(k) {
  const h = k?.holder;
  return h && typeof h.machine === "string" && h.machine !== "" && h.released !== true ? h.machine : null;
}

// How many machines hold one of the open cards `cards`, as `task ls` lists
// them: as many as machineRows() gives heads for, each machine once,
// whatever space its cards are in, and 0 when no machine holds one. The
// cards given are left as they are.
export function machineCount(cards) {
  const list = (Array.isArray(cards) ? cards : []).filter((k) => typeof k?.id === "string");
  return new Set(list.map(holderOf).filter((m) => m !== null)).size;
}

// Machines' rows, from the open cards `cards`, as `task ls` lists them, each
// with its space on the Dashboard, and `me`, this machine's name, as `task
// ls` gives it, or null. `row` makes a card's row, as main.js draws it, and
// `head` a parent's, from its card and the parent as its sub-issues give it,
// or as its own children do, with its ID, title, sub-issues and how many are
// done.
//   - A head row for each machine that holds a card: { head, machine, title,
//     word, count }, with the machine's name as its title, so that a search
//     for it finds its cards, "this machine" as its word for this machine's,
//     and how many cards it holds as its count, a number, which main.js
//     draws after the name, as `mac-a (2)`. The count is not in the title,
//     which the search reads, so that a search for 2 finds no machine by it.
//   - Under it, the row of each card it holds, by ID. A card that a listed
//     card of its space names as its parent, or whose children count a
//     sub-issue, has the row `head` makes, with merged, how many of its
//     sub-issues have merged, as `1/4 merged`, from its children when it has
//     them, else from what its sub-issues say of it, and
//     right after it the rows of its sub-issues held under the same row, by
//     place, then by ID, each with its place, as `2/4`, and of, its
//     parent's ID and title, which a search finds it by (search.js). A card
//     with sub-issues is never one of them. Any other sub-issue's row has
//     parent, the line parentLine() gives, and its place stays undefined, so
//     that main.js draws no place on it.
//   - Then, when any card is listed, { loose, title, count } with No machine
//     as its title and how many cards no machine holds as its count, 0 when
//     a machine holds every one, and the row of each such card, as under a
//     machine's head. With no card listed, there are no rows, and no No
//     machine. A search keeps this row only when a card under it matches,
//     with each parent's row and the sub-issues under it whole when one of
//     them does, and the other cards that match, and its count as it is, of
//     all the cards no machine holds (search.js's narrowMachines).
// The cards given are left as they are.
export function machineRows(cards, me, row, head) {
  const list = (Array.isArray(cards) ? cards : []).filter((k) => typeof k?.id === "string");
  // The parents among the cards: each card a listed card names as its
  // parent, by its key, with the parent as that card gives it, and each card
  // whose children count a sub-issue, with its own counts in place of those,
  // so that a card whose sub-issues have all merged, which no listed card
  // names, is a parent too.
  const parents = new Map();
  for (const k of list) {
    if (k.parent?.id && !parents.has(keyOf(k.space, k.parent.id))) parents.set(keyOf(k.space, k.parent.id), k.parent);
  }
  for (const k of list) {
    const c = k.children;
    if (Number.isInteger(c?.subIssues) && c.subIssues > 0) {
      parents.set(keyOf(k.space, k.id), { id: k.id, title: k.title, subIssues: c.subIssues, done: c.done ?? 0 });
    }
  }
  const listed = new Map(list.map((k) => [keyOf(k.space, k.id), k]));
  // The parent card a sub-issue is drawn under: its parent's card when that
  // is listed and held under the same row, else null.
  const nestedUnder = (k) => {
    if (!k.parent?.id || parents.has(keyOf(k.space, k.id))) return null;
    const p = listed.get(keyOf(k.space, k.parent.id));
    return p && holderOf(p) === holderOf(k) ? p : null;
  };
  // The rows of the cards `mine`, which one row holds.
  const rowsOf = (mine) => {
    const kids = new Map();
    const top = [];
    for (const k of mine) {
      const p = nestedUnder(k);
      if (!p) top.push(k);
      else kids.set(p, [...(kids.get(p) ?? []), k]);
    }
    const out = [];
    for (const k of top.sort(cardOrder)) {
      const p = parents.get(keyOf(k.space, k.id));
      if (!p) {
        out.push(k.parent?.id ? { ...row(k), parent: parentLine(k) } : row(k));
        continue;
      }
      out.push({ ...head(k, p), merged: `${p.done ?? 0}/${p.subIssues ?? 0} merged` });
      const of = `${p.id} ${p.title ?? ""}`.trim();
      const placed = (kids.get(k) ?? []).sort((a, b) => (a.place ?? Infinity) - (b.place ?? Infinity) || cardOrder(b, a));
      for (const s of placed) out.push({ ...row(s), place: `${s.place ?? "?"}/${p.subIssues ?? "?"}`, of });
    }
    return out;
  };
  const held = new Map();
  const loose = [];
  for (const k of list) {
    const m = holderOf(k);
    if (m === null) loose.push(k);
    else held.set(m, [...(held.get(m) ?? []), k]);
  }
  const names = [...held.keys()].sort((a, b) => (a === me ? -1 : b === me ? 1 : a < b ? -1 : a > b ? 1 : 0));
  const rows = [];
  for (const name of names) {
    const mine = held.get(name);
    rows.push({ head: true, machine: name, title: name, word: name === me ? "this machine" : "", count: mine.length });
    rows.push(...rowsOf(mine));
  }
  if (list.length) {
    rows.push({ loose: true, title: "No machine", count: loose.length });
    rows.push(...rowsOf(loose));
  }
  return rows;
}

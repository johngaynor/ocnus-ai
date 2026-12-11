// The search of the card list: which of a view's rows a search shows, and
// which of them match it. It is apart from main.js, and imports nothing, so
// that the tests can run it with node (test/handoff-cards.sh), as order.js
// is. So it uses only what any JavaScript has: nothing of Herdr's, and
// nothing of node's.
//
// A row matches when the search, without the spaces round it and whatever
// its casing, is in any text the row shows of its card: its ID, its title,
// the line about its parent, or in Linear its place under its parent and
// the parent's ID and title, which its parent's row shows above it, the
// card it is built on, its stack's line, the machine that holds it and its
// step there, its word, what it waits on, as a Held card's line or a
// Waiting card's line under its title, its fast-track mark (fast.js), and
// on a parent's row how many of its sub-issues have merged. Its time and its
// tokens are left out: they change every few seconds, so a row would come
// and go as its clock ticked.
//
// A matching card shows with the rows round it that place it: in Agents,
// the rest of its stack, the cards it is built on and the ones built on it;
// in Linear, its parent's row and that parent's other sub-issues, or, for a
// card with no parent, the line No parent card, without the cards under it
// that do not match; in Machines, the machine that holds it with the rest of
// what that machine holds, or No machine, with only the cards under it that
// match, each with its parent's row and that parent's other sub-issues where
// it is drawn under them. Only a matching row has `hit`, which main.js draws.
// An empty search gives the rows back as they are, and a search no row
// matches gives none.

// The search as rows are matched against it.
const norm = (query) => String(query ?? "").trim().toLowerCase();

// The text of a row that a search is matched against, a field a line, so
// that a search cannot match across two of them.
function text(r) {
  return [r?.id, r?.title, r?.parent, r?.place, r?.of, r?.on ? `on ${r.on}` : null, r?.held, r?.stack, r?.word, r?.waits,
    r?.waiting, r?.fast, r?.merged].filter((v) => typeof v === "string" && v !== "").join("\n").toLowerCase();
}

// Whether the row `r` matches the search `query`. An empty search matches
// every row.
export function matches(r, query) {
  return text(r).includes(norm(query));
}

// The rows of `group` when one of them matches `query`, each that does with
// `hit`, or none.
function shown(group, query) {
  if (!group.some((r) => matches(r, query))) return [];
  return group.map((r) => (matches(r, query) ? { ...r, hit: true } : r));
}

// Agents' rows, as main.js makes them from order.js, narrowed to `query`:
// each stack, a row at depth 0 and the rows under it, whole when one of its
// rows matches.
export function narrowAgents(rows, query) {
  const list = Array.isArray(rows) ? rows : [];
  if (norm(query) === "") return list;
  const out = [];
  let stack = [];
  for (const r of list) {
    if (!(r?.depth > 0)) {
      out.push(...shown(stack, query));
      stack = [];
    }
    stack.push(r);
  }
  out.push(...shown(stack, query));
  return out;
}

// Linear's rows, as main.js makes them, narrowed to `query`: each parent's
// row with its sub-issues, whole when one of them matches, then the line
// No parent card, with only the cards under it that match, and only when
// one does.
export function narrowLinear(rows, query) {
  const list = Array.isArray(rows) ? rows : [];
  if (norm(query) === "") return list;
  const out = [];
  let group = [];
  let loose = null;
  const found = [];
  for (const r of list) {
    if (r?.loose) {
      loose = r;
    } else if (loose) {
      if (matches(r, query)) found.push({ ...r, hit: true });
    } else {
      if (r?.head) {
        out.push(...shown(group, query));
        group = [];
      }
      group.push(r);
    }
  }
  out.push(...shown(group, query));
  if (found.length) out.push(loose, ...found);
  return out;
}

// Machines' rows, as machines.js makes them, narrowed to `query`: each
// machine's head with the rows under it, whole when one of them matches,
// then No machine, with each card under it that matches, a parent's row with
// the sub-issues drawn under it, those with a place, whole when one of them
// matches, and only when one does. Rows before the first head, the lines on
// the Dashboard for the spaces whose cards could not be listed, match
// nothing, so a search leaves them out.
export function narrowMachines(rows, query) {
  const list = Array.isArray(rows) ? rows : [];
  if (norm(query) === "") return list;
  const out = [];
  let group = [];
  let loose = null;
  const found = [];
  let family = [];
  for (const r of list) {
    if (r?.loose) {
      out.push(...shown(group, query));
      group = [];
      loose = r;
    } else if (loose) {
      if (r?.place === undefined) {
        found.push(...shown(family, query));
        family = [];
      }
      family.push(r);
    } else {
      if (r?.machine) {
        out.push(...shown(group, query));
        group = [];
      }
      group.push(r);
    }
  }
  out.push(...shown(group, query));
  found.push(...shown(family, query));
  if (found.length) out.push(loose, ...found);
  return out;
}

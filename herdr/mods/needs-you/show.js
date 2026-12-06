// Which of Herdr's commands show a space from the Ocnus spaces panel, in the
// order to run them, and from the card list and Needs you when a click on
// the Dashboard opens a card's agent in its own space. A mod imports only
// from its own folder, so each of the three has this file, the same in each,
// as test/handoff-cards.sh checks. It is apart from main.js, and imports
// nothing, so that the tests can run it with node (test/space.sh). So it uses
// only what any JavaScript has: nothing of Herdr's, and nothing of node's.
//
// Why the Brainstorm block is hidden first. On a layout that has it, as vibe
// does, the block is Herdr's agent block, and shows a Brainstorm chat of the
// space that is showing. While an agent block shows, Herdr gives the keyboard
// to the terminal the block shows each time the focused pane changes, and at
// each frame it draws, the pane of the terminal that has the keyboard becomes
// the focused pane, which selects that pane's space. So space.select alone
// holds for one frame, and then the chat's space is back. With the block
// hidden, space.select moves the keyboard to the selected space, and the
// selection holds. The brainstorm mod then shows the block again, with a chat
// of the space that shows now, as it does whenever another space shows.
//
// The two commands have to reach Herdr together: it runs a mod's commands in
// the order they were sent, and draws no frame between two sent with nothing
// awaited between them, so the brainstorm mod cannot show the block again
// before the space is selected.

// The block that shows the Brainstorm chat, as the brainstorm mod and
// vibe.json name it.
export const CHAT = "brainstorm-chat";

function find(node, id) {
  if (node?.id === id) return node;
  for (const child of node?.children ?? []) {
    const found = find(child, id);
    if (found) return found;
  }
  return null;
}

// The commands that show a space Herdr has open, each as [name, args] for
// run(). layout is the layout as layout() gives it, and space the space as
// spaces() gives it. The block is hidden first when the layout has it, shown,
// and the space is not the one showing. Never on a layout without the block:
// Herdr refuses, with a toast, to hide a block the layout does not have.
export function commands(layout, space) {
  const block = find(layout, CHAT);
  const hide = block && !block.hidden && !space.active;
  return [...(hide ? [["layout.hide", { id: CHAT }]] : []), ["space.select", { id: space.id }]];
}

// The commands that show the space with this folder once `ocnus space open`
// has answered for it. Herdr shows a space it makes, and the block has the
// first one back at the next frame, the same way. So they are what commands()
// gives for the space on this computer with the folder, when Herdr does not
// show it, and none when Herdr shows it or has no such space.
export function opened(layout, spaces, folder) {
  const space = spaces.find((s) => !s.machine && s.folder === folder);
  return space && !space.active ? commands(layout, space) : [];
}

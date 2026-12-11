# The `ocnus-spaces` mod

The Ocnus spaces panel: every space in your config, open or not.
Click one to show it; `+` makes a new one.
On a layout with the block that shows the Brainstorm chat, as `vibe` has, the click hides that block before it shows the space.
While that block shows a chat, Herdr keeps showing the space of the terminal that has the keyboard, the chat's, so a space shown with the block still showing gives way to the first one at the next frame.
With the block hidden, the space stays, and the `brainstorm` mod shows the block again with a chat of that space (see [Tasks: the Brainstorm chat](../../../guide/tasks/the-brainstorm-chat.md)).
A space the click had to open is shown the same way, a moment after `ocnus space open` has answered.
It is not `spaces`, which is Herdr's own list of the spaces it has open.

## The Dashboard button

On every layout, `default`, `vibe`, `hive` and `showcase`, a button that says Dashboard sits above the panel's heading, as wide as the panel, and on the sidebar's rail a `D` does (see [The Dashboard](../the-dashboard.md)).
A click on it shows the Dashboard: the Herdr space at the folder `ocnus space ls --json` gives under the key `dashboard`, or, when Herdr has none open, the one `ocnus dashboard` makes, as a click on a space has `ocnus space open` make that space's.
It is shown the way a click shows a space, a moment after `ocnus dashboard` has answered when the command had to make it, so on `vibe` the Brainstorm chat's block is hidden first and the Dashboard stays.
The button is marked while Herdr shows the Dashboard, by that folder alone, so no space's row is marked then.

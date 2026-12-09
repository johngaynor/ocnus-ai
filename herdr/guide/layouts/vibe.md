# The `vibe` layout

Three columns side by side, each the window's full height, for steering every agent without reading code.
The left one is the sidebar, 268px wide as `default`'s is: Herdr's brand, the layout dropdown, the Ocnus spaces panel and, at its bottom, the Web section, the Step counts section, the Usage section, the Memory mod, the CPU mod, the Test runs section right under CPU and the Shipped section right under Test runs, stacked in that order with nothing between them.
The middle one is the card list, the `card-list` mod, which fills its place there (see [The card list](../mods/card-list.md#the-card-list)), above Brainstorm, and the right one is the banner strip over Needs you, the `needs-you` mod (see [Needs you](../mods/needs-you.md#needs-you)), which turns into the opened agent while one is open (see [The opened agent](../mods/needs-you.md#the-opened-agent)).
The banner strip is a row 121px tall, which stays at the top of the column while an agent is open under it: the Ocnus banner, the `ocnus-banner` mod, at its left, 190px wide (see [The `ocnus-banner` mod](../mods/ocnus-banner.md)), and the rest is the `agent-settings` mod's strip, with the settings button, the cog `default` has at the end of its tab bar, at its right end (see [The strip on `vibe`](../mods/agent-settings.md#the-strip-on-vibe)).
Where the column has room, the strip shows each profile's model and effort between the two, and the cog opens the eight settings alone; where it has not, the cog opens the same popup as on `default`.
Where it has more, from 754px, the strip shows a chip for each setting after them too, each a click from its other value, and no cog.
Brainstorm is the `brainstorm` mod's header, 80px, over `brainstorm-chat`, Herdr's agent block, `{ "agent": "focused" }`, which is hidden until the mod has it show one of the space's chats (see [Tasks: the Brainstorm chat](../../../guide/tasks/the-brainstorm-chat.md)).
The header is its line, with a pill for each kind of the space's chats, Brainstorm and Orchestrate, over a row of tabs, one for each of the picked kind's chats, with `+` after them, and the block shows the chat whose tab is marked (see [Tasks: the Orchestrate chat](../../../guide/tasks/the-orchestrate-chat.md)).
It shows no files, diffs or split terminals: it has no Files panel, no Changes panel, no tab bar and no block for a tab's terminals, shown or hidden, so code is only in the pull requests.
The settings button is on the banner strip, and Herdr's footer is still left out, so Herdr's own Settings opens by its key.
The `names` mod is beside the brand, in a block 1px wide.
`layouts/vibe.svg`, beside it, is its picture in Herdr's Settings: `ocnus install` and `ocnus update` link it, and `ocnus status` lists it, as they do a layout.

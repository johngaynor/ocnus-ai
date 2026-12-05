# The `vibe` layout

Three columns side by side, each the window's full height, for steering every agent without reading code.
The left one is the sidebar, 268px wide as `default`'s is: Herdr's brand, the layout dropdown, the Ocnus spaces panel and, at its bottom, the Step counts section, the Usage section, the Memory mod, the CPU mod and the Test runs section right under CPU, stacked in that order with nothing between them.
The middle one is the card list, the `card-list` mod, which fills its place there (see [The card list](../mods/card-list.md#the-card-list)), above Brainstorm, and the right one is Needs you, the `needs-you` mod (see [Needs you](../mods/needs-you.md#needs-you)), which turns into the opened agent while one is open (see [The opened agent](../mods/needs-you.md#the-opened-agent)).
Brainstorm is the `brainstorm` mod's header, 80px, over `brainstorm-chat`, Herdr's agent block, `{ "agent": "focused" }`, which is hidden until the mod has it show one of the space's chats (see [The Brainstorm chat](../../README.md#the-brainstorm-chat)).
The header is its line over a row of tabs, one for each of the space's chats, with `+` after them, and the block shows the chat whose tab is marked.
It shows no files, diffs or split terminals: it has no Files panel, no Changes panel, no tab bar and no block for a tab's terminals, shown or hidden, so code is only in the pull requests.
It has no settings button and no footer either: the settings button is on `default`, and Herdr's Settings still opens by its key.
The `names` mod is beside the brand, in a block 1px wide.
`layouts/vibe.svg`, beside it, is its picture in Herdr's Settings: `ocnus install` and `ocnus update` link it, and `ocnus status` lists it, as they do a layout.

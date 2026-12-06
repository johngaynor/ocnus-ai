# The `showcase` layout

For seeing each mod working before you choose what to put in a layout of your own: it places every mod ocnus ships, each in a block of its own that shows as soon as the layout opens, and each is the mod itself, on this machine's own data, as on `default`.
It is `default` with five changes: the card list, which `default` does not have, is a column of its own left of the terminals, 540px wide; Needs you, which `default` does not have either, is a column of its own right of them, 368px wide, under the Ocnus banner, 121px tall as on `vibe`; the Usage section, the Memory mod and the CPU mod leave the sidebar for a row along the bottom, under the terminals, which leaves the Test runs section right under the Step counts; `names` sits at the end of that row, where it draws a note saying that it draws nothing, and what it does; and the `brainstorm` mod's header is at the foot of the sidebar, above Herdr's footer.
The showcase has no block for the Brainstorm chat, so the header's line says the chat shows on `vibe`, and no chat is started there.
`npm test` fails, naming the mod, when a mod in `mods/` is not on it, so a card that adds a mod adds it here too.
